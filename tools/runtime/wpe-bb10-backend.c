/*
 * Minimal BB10 WPE backend.
 *
 * This satisfies libwpe's loader contract:
 *
 *   _wpe_loader_interface
 *   _wpe_renderer_host_interface
 *   _wpe_renderer_backend_egl_interface
 *   _wpe_renderer_backend_egl_target_interface
 *
 * It creates a private QNX Screen window for WPE's EGL renderer. The current
 * Gate 3C smoke only needs WebProcess to get a real native window/surface so
 * local HTML can run far enough to update the title.
 */

#include <EGL/egl.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include <unistd.h>
#include <screen/screen.h>

#define __WPE_H_INSIDE__
#define __WPE_EGL_H_INSIDE__
#include <wpe/wpe.h>
#include <wpe/wpe-egl.h>
#undef __WPE_EGL_H_INSIDE__
#undef __WPE_H_INSIDE__

#define BB10_BACKEND_RAM_PACING_MARKER "BB10_BACKEND_RAM_PACING_V2"
#define BB10_BACKEND_DIRECT_SCROLL_FENCE_MARKER "BB10_BACKEND_DIRECT_SCROLL_FENCE_V5"
#define BB10_BACKEND_SCROLL_STATE_V9_MARKER "BB10_BACKEND_SCROLL_STATE_V9"
#define BB10_BACKEND_SURFACE_ACK_V4_MARKER "BB10_BACKEND_SURFACE_ACK_V4"
#define BB10_BACKEND_SURFACE_EVIDENCE_V5_MARKER "BB10_BACKEND_SURFACE_EVIDENCE_V5"
#define BB10_BACKEND_MULTI_VIEW_CHROME_MARKER "BB10_BACKEND_MULTI_VIEW_CHROME_V2"
#define BB10_BACKEND_DEFAULT_PACING_FILE "/dev/shmem/bb10browser-pacing.txt"
#define BB10_RENDERER_HOST_CLIENT_MAX 16

typedef struct {
    int host_fds[BB10_RENDERER_HOST_CLIENT_MAX];
    unsigned int host_fd_count;
} BB10RendererHost;

typedef struct {
    int host_fd;
    EGLNativeDisplayType native_display;
    screen_context_t screen_context;
    void* egl_handle;
    void* glesv2_handle;
} BB10RendererBackendEGL;

typedef struct {
    struct wpe_renderer_backend_egl_target* target;
    int host_fd;
    int x;
    int y;
    uint32_t width;
    uint32_t height;
    EGLNativeWindowType native_window;
    screen_window_t screen_window;
    struct timespec last_frame_complete;
    struct timespec first_frame_complete;
    int have_first_frame;
    uint64_t frame_count;
    int min_frame_interval_ms;
    char pacing_file[128];
    int pacing_fd;
    int swap_interval_set;
    int swap_interval_attempts;
    int frame_started_direct;
    int frame_started_surface_ready;
    unsigned int frame_started_generation;
    screen_context_t screen_context;
    int defer_visibility;
    int window_visible;
    int visibility_state_fd;
    int64_t visibility_state_next_open_ms;
    char visibility_state_file[128];
    int initial_surface_ready;
    unsigned int initial_load_generation;
    int saw_surface_not_ready;
    struct timespec visibility_started;
    int surface_ack_fd;
    int64_t surface_ack_next_open_ms;
    unsigned int surface_ack_generation;
    unsigned int surface_evidence_generation;
    char surface_ack_file[128];
    int direct_scroll_active;
    struct timespec direct_scroll_started;
    struct timespec direct_scroll_last_frame;
    uint64_t direct_scroll_frames;
    int64_t direct_scroll_total_interval_ms;
    int64_t direct_scroll_max_gap_ms;
    uint64_t direct_scroll_fence_skips;
    uint64_t direct_scroll_fence_waits;
    uint64_t direct_scroll_frames_since_fence;
    int is_chrome;
} BB10RendererTargetEGL;

static void bb10_log(const char* format, ...)
{
    va_list args;

    fprintf(stderr, "bb10-wpe-backend: ");
    va_start(args, format);
    vfprintf(stderr, format, args);
    va_end(args);
    fprintf(stderr, "\n");
}

/* Normal backend milestones were useful during the original port, but they
 * now add formatting and child-log traffic on every session. Keep them behind
 * one opt-in diagnostic switch; bb10_log remains reserved for real failures. */
static int bb10_diagnostic_trace_enabled(void)
{
    static int enabled = -1;
    if (enabled < 0) {
        const char* value = getenv("BB10_WPE_DIAGNOSTIC_TRACE");
        enabled = value && value[0] == '1';
    }
    return enabled;
}

static void bb10_trace(const char* format, ...)
{
    va_list args;

    if (!bb10_diagnostic_trace_enabled())
        return;
    fprintf(stderr, "bb10-wpe-backend: ");
    va_start(args, format);
    vfprintf(stderr, format, args);
    va_end(args);
    fprintf(stderr, "\n");
}

static int bb10_env_int(const char* name, int fallback)
{
    const char* value = getenv(name);
    char* end = NULL;
    long parsed = 0;

    if (!value || !value[0])
        return fallback;

    parsed = strtol(value, &end, 10);
    if (end == value || parsed < 0 || parsed > 8192)
        return fallback;

    return (int)parsed;
}

static int64_t bb10_timespec_diff_ms(const struct timespec* start, const struct timespec* end)
{
    int64_t sec = (int64_t)end->tv_sec - (int64_t)start->tv_sec;
    int64_t nsec = (int64_t)end->tv_nsec - (int64_t)start->tv_nsec;
    return sec * 1000 + nsec / 1000000;
}

typedef struct {
    long long motion_ms;
    long long settle_until_ms;
    int load_ready;
    unsigned int generation;
    int surface_ready;
    unsigned int interaction_sequence;
    long long input_ms;
    long long move_ms;
    long long dispatch_ms;
    int interaction_kind;
    int scroll_transport;
    int fields;
    int is_v8;
    int is_v9;
} BB10ScrollState;

static int bb10_parse_scroll_state(const char* buffer, BB10ScrollState* state)
{
    unsigned int publication_begin = 0;
    unsigned int publication_end = 0;
    char trailing = '\0';
    int fields;

    if (!buffer || !state)
        return 0;
    memset(state, 0, sizeof(*state));

    if (!strncmp(buffer, "V9 ", 3)) {
        static unsigned int rejected_log_count;
        static int accepted_logged;

        fields = sscanf(buffer,
                "V9 %u %lld %lld %d %u %d %u %lld %lld %lld %d %d %u %c",
                &publication_begin, &state->motion_ms,
                &state->settle_until_ms, &state->load_ready,
                &state->generation, &state->surface_ready,
                &state->interaction_sequence, &state->input_ms,
                &state->move_ms, &state->dispatch_ms,
                &state->interaction_kind, &state->scroll_transport,
                &publication_end, &trailing);
        if (fields != 13 || !publication_begin ||
                publication_begin != publication_end ||
                state->motion_ms < 0 || state->settle_until_ms < 0 ||
                state->input_ms < 0 || state->move_ms < 0 ||
                state->dispatch_ms < 0 || state->scroll_transport < 0 ||
                state->scroll_transport > 2 ||
                (state->load_ready != 0 && state->load_ready != 1) ||
                (state->surface_ready != 0 && state->surface_ready != 1)) {
            if (bb10_diagnostic_trace_enabled() && rejected_log_count < 8) {
                rejected_log_count++;
                bb10_trace("scroll-state-v9 rejected fields=%d begin=%u end=%u transport=%d raw=%s",
                        fields, publication_begin, publication_end,
                        state->scroll_transport, buffer);
            }
            return 0;
        }
        if (bb10_diagnostic_trace_enabled() && !accepted_logged) {
            accepted_logged = 1;
            bb10_trace("scroll-state-v9 accepted publication=%u generation=%u load=%d surface=%d transport=%d",
                    publication_begin, state->generation, state->load_ready,
                    state->surface_ready, state->scroll_transport);
        }
        state->fields = fields;
        state->is_v8 = 1;
        state->is_v9 = 1;
        return 1;
    }

    if (!strncmp(buffer, "V8 ", 3)) {
        static unsigned int rejected_log_count;
        static int accepted_logged;

        fields = sscanf(buffer,
                "V8 %u %lld %lld %d %u %d %u %lld %lld %lld %d %u %c",
                &publication_begin, &state->motion_ms,
                &state->settle_until_ms, &state->load_ready,
                &state->generation, &state->surface_ready,
                &state->interaction_sequence, &state->input_ms,
                &state->move_ms, &state->dispatch_ms,
                &state->interaction_kind, &publication_end, &trailing);
        /* QNX libc does not assign %n.  The final whitespace-skipping %c
         * conversion stays absent for a valid record (twelve fields), but
         * becomes field thirteen when any non-whitespace suffix is present. */
        if (fields != 12 || !publication_begin ||
                publication_begin != publication_end ||
                state->motion_ms < 0 || state->settle_until_ms < 0 ||
                state->input_ms < 0 || state->move_ms < 0 ||
                state->dispatch_ms < 0 ||
                (state->load_ready != 0 && state->load_ready != 1) ||
                (state->surface_ready != 0 && state->surface_ready != 1)) {
            if (bb10_diagnostic_trace_enabled() && rejected_log_count < 8) {
                rejected_log_count++;
                bb10_trace("scroll-state-v8 rejected fields=%d begin=%u end=%u trailing=0x%02x motion=%lld settle=%lld load=%d generation=%u surface=%d input=%lld move=%lld dispatch=%lld raw=%s",
                        fields, publication_begin, publication_end,
                        (unsigned int)(unsigned char)trailing,
                        state->motion_ms, state->settle_until_ms,
                        state->load_ready, state->generation,
                        state->surface_ready, state->input_ms,
                        state->move_ms, state->dispatch_ms, buffer);
            }
            return 0;
        }
        if (bb10_diagnostic_trace_enabled() && !accepted_logged) {
            accepted_logged = 1;
            bb10_trace("scroll-state-v8 accepted publication=%u generation=%u load=%d surface=%d",
                    publication_begin, state->generation,
                    state->load_ready, state->surface_ready);
        }
        state->fields = fields;
        state->is_v8 = 1;
        /* V8 has no transport handshake. Fail open instead of treating an
         * old raw horizontal TouchEvent as a smooth-axis direct scroll. */
        state->scroll_transport = 0;
        return 1;
    }

    /* Rollback compatibility for the V5-V7 numeric publisher. V8 records
     * never enter this path, so accepting the historical partial field count
     * cannot mix a new publication prefix with an old suffix. */
    fields = sscanf(buffer, "%lld %lld %d %u %d", &state->motion_ms,
            &state->settle_until_ms, &state->load_ready,
            &state->generation, &state->surface_ready);
    if (fields < 1 || state->motion_ms < 0 ||
            (fields >= 2 && state->settle_until_ms < 0) ||
            (fields >= 3 && state->load_ready != 0 && state->load_ready != 1) ||
            (fields >= 5 && state->surface_ready != 0 && state->surface_ready != 1))
        return 0;
    state->fields = fields;
    return 1;
}

static int bb10_read_scroll_state_fd(int fd, BB10ScrollState* state)
{
    char buffer[256] = { 0 };
    char verify[256] = { 0 };
    ssize_t count;
    ssize_t verify_count;

    if (fd < 0 || !state)
        return 0;
    count = pread(fd, buffer, sizeof(buffer) - 1, 0);
    verify_count = pread(fd, verify, sizeof(verify) - 1, 0);
    if (count <= 0 || count != verify_count ||
            memcmp(buffer, verify, (size_t)count) != 0)
        return 0;
    buffer[count] = '\0';
    return bb10_parse_scroll_state(buffer, state);
}

static int bb10_read_load_state(BB10RendererTargetEGL* target,
        int* load_ready, int* surface_ready, unsigned int* generation)
{
    BB10ScrollState state;
    struct timespec timestamp;
    int64_t now_ms;

    if (!target || !load_ready || !surface_ready || !generation)
        return 0;
    if (clock_gettime(CLOCK_MONOTONIC, &timestamp) != 0)
        return 0;
    now_ms = (int64_t)timestamp.tv_sec * 1000 + timestamp.tv_nsec / 1000000;
    if (target->visibility_state_fd < 0 &&
            now_ms >= target->visibility_state_next_open_ms) {
        target->visibility_state_fd = target->visibility_state_file[0] ?
            open(target->visibility_state_file, O_RDONLY) : -1;
        if (target->visibility_state_fd < 0) {
            target->visibility_state_next_open_ms = now_ms + 1000;
            bb10_trace("visibility-state open pending path=%s errno=%d %s",
                    target->visibility_state_file[0] ?
                        target->visibility_state_file : "none",
                    errno, strerror(errno));
        }
    }
    if (target->visibility_state_fd < 0)
        return 0;
    if (!bb10_read_scroll_state_fd(target->visibility_state_fd, &state))
        return 0;
    if (!state.is_v8 && state.fields < 3)
        return 0;
    *load_ready = state.load_ready ? 1 : 0;
    *generation = state.is_v8 || state.fields >= 4 ? state.generation : 0;
    /* Four-field publishers predate the progressive-surface gate. Preserve
     * their load-finished behavior when paired with this newer backend. */
    *surface_ready = state.is_v8 || state.fields >= 5 ?
        (state.surface_ready ? 1 : 0) : *load_ready;
    return 1;
}

static int bb10_write_surface_record(BB10RendererTargetEGL* target,
        unsigned int generation, const struct timespec* now, char kind)
{
    char record[96];
    int length;
    int64_t now_ms;

    if (!target || !generation || !now ||
            (kind != 'P' && kind != 'V') ||
            !target->surface_ack_file[0])
        return 0;
    now_ms = (int64_t)now->tv_sec * 1000 + now->tv_nsec / 1000000;
    if (target->surface_ack_fd < 0 &&
            now_ms >= target->surface_ack_next_open_ms) {
        target->surface_ack_fd = open(target->surface_ack_file, O_WRONLY);
        if (target->surface_ack_fd < 0) {
            target->surface_ack_next_open_ms = now_ms + 1000;
            bb10_trace("surface-ack open pending path=%s errno=%d %s",
                    target->surface_ack_file, errno, strerror(errno));
            return 0;
        }
    }
    if (target->surface_ack_fd < 0)
        return 0;

    length = snprintf(record, sizeof(record), "V2 %c %u %llu %u\n",
            kind, generation, (unsigned long long)target->frame_count,
            generation);
    if (length <= 0 || length >= (int)sizeof(record) ||
            pwrite(target->surface_ack_fd, record, (size_t)length, 0) != length ||
            ftruncate(target->surface_ack_fd, (off_t)length) != 0) {
        int saved_errno = errno;
        close(target->surface_ack_fd);
        target->surface_ack_fd = -1;
        target->surface_ack_next_open_ms = now_ms + 1000;
        bb10_log("surface-record write failed kind=%c generation=%u errno=%d %s",
                kind, generation, saved_errno, strerror(saved_errno));
        return 0;
    }

    if (kind == 'V') {
        target->surface_ack_generation = generation;
        bb10_log("surface-ack generation=%u frame=%llu marker=%s",
                generation, (unsigned long long)target->frame_count,
                BB10_BACKEND_SURFACE_ACK_V4_MARKER);
    } else if (target->surface_evidence_generation != generation) {
        target->surface_evidence_generation = generation;
        bb10_log("surface-evidence generation=%u frame=%llu marker=%s",
                generation, (unsigned long long)target->frame_count,
                BB10_BACKEND_SURFACE_EVIDENCE_V5_MARKER);
    }
    return 1;
}

static int bb10_write_surface_ack(BB10RendererTargetEGL* target,
        unsigned int generation, const struct timespec* now)
{
    return bb10_write_surface_record(target, generation, now, 'V');
}

static int bb10_write_surface_evidence(BB10RendererTargetEGL* target,
        unsigned int generation, const struct timespec* now)
{
    return bb10_write_surface_record(target, generation, now, 'P');
}

static void bb10_renderer_target_maybe_show(BB10RendererTargetEGL* target,
        const struct timespec* now)
{
    int load_ready = 0;
    int surface_ready = 0;
    unsigned int generation = 0;
    int have_state;
    int show = 0;
    int rendered_ready;
    const char* reason = NULL;
    int64_t hidden_ms;

    if (!target || !now || !target->defer_visibility ||
            !target->screen_window)
        return;
    have_state = bb10_read_load_state(target, &load_ready, &surface_ready,
            &generation);
    /* The UI process can reveal a generation-checked completed frame without
     * waiting for another renderer callback. Reconcile that external Screen
     * change before the next navigation decision so surface_ready=0 still
     * hides the child fail-closed. */
    if (!target->window_visible) {
        int actual_visible = 0;
        if (screen_get_window_property_iv(target->screen_window,
                    SCREEN_PROPERTY_VISIBLE, &actual_visible) == 0 &&
                actual_visible) {
            target->window_visible = 1;
            bb10_log("deferred-visible externally-restored window=%p generation=%u marker=%s",
                    (void*)target->screen_window, generation,
                    BB10_BACKEND_SURFACE_EVIDENCE_V5_MARKER);
        }
    }
    rendered_ready = target->frame_started_surface_ready &&
        target->frame_started_generation == generation;
    if (have_state && !surface_ready) {
        /* A renderer target can survive a top-level navigation.  WebKit may
         * clear that already-visible child window to its uninitialised black
         * buffer before the new document has painted.  The native parent
         * cannot cover a Screen child, so hide the child again while the app
         * publishes surface_ready=0.  The white parent remains visible until
         * the document-start paint gate publishes a real ready frame. */
        if (target->window_visible) {
            int visible = 0;
            if (screen_set_window_property_iv(target->screen_window,
                        SCREEN_PROPERTY_VISIBLE, &visible) == 0) {
                if (target->screen_context)
                    screen_flush_context(target->screen_context, 0);
                target->window_visible = 0;
                target->visibility_started = *now;
                target->initial_load_generation = generation;
                bb10_log("deferred-visible hidden window=%p reason=navigation-surface-not-ready generation=%u frames=%llu",
                        (void*)target->screen_window, generation,
                        (unsigned long long)target->frame_count);
            } else {
                bb10_log("deferred-visible hide failed window=%p errno=%d %s",
                        (void*)target->screen_window, errno, strerror(errno));
            }
        }
        target->saw_surface_not_ready = 1;
        /* frame_rendered is completion evidence even while the Screen child
         * stays hidden. Publish only a same-generation frame. The UI consumes
         * it only after the page-owned double-rAF visual-ready gate, allowing
         * an already-finished skeleton frame to be revealed safely. */
        if (generation &&
                target->frame_started_generation == generation)
            bb10_write_surface_evidence(target, generation, now);
        return;
    }
    /* Readiness can be published after frame_will_render but before this
     * completion callback. Preserve that same-generation finished frame as
     * hidden evidence; the UI still performs the double-rAF gate and Screen
     * visibility readback before retiring its cover. */
    if (have_state && surface_ready && !rendered_ready && generation &&
            target->frame_started_generation == generation)
        bb10_write_surface_evidence(target, generation, now);
    if (target->window_visible) {
        if (have_state && surface_ready && rendered_ready && generation &&
                generation != target->surface_ack_generation)
            bb10_write_surface_ack(target, generation, now);
        return;
    }
    if (have_state && surface_ready && rendered_ready &&
            (target->saw_surface_not_ready ||
             generation >= target->initial_load_generation)) {
        show = 1;
        reason = "committed-renderable-frame";
    }
    hidden_ms = bb10_timespec_diff_ms(&target->visibility_started, now);
    /* Fall back only when the state channel is unavailable.  A valid
     * surface_ready=0 is an explicit instruction to retain the white parent,
     * not a timer that should expose a black child after twenty seconds. */
    if (!show && !have_state && !target->surface_ack_file[0] &&
            hidden_ms >= 20000) {
        show = 1;
        reason = "20s-no-state-fallback";
    }
    if (show) {
        int visible = 1;
        if (screen_set_window_property_iv(target->screen_window,
                    SCREEN_PROPERTY_VISIBLE, &visible) != 0) {
            bb10_log("deferred-visible failed window=%p errno=%d %s",
                    (void*)target->screen_window, errno, strerror(errno));
            return;
        }
        if (target->screen_context)
            screen_flush_context(target->screen_context, 0);
        target->window_visible = 1;
        bb10_log("deferred-visible shown window=%p reason=%s hidden_ms=%lld generation=%u initial_generation=%u load_ready=%d surface_ready=%d frames=%llu",
                (void*)target->screen_window, reason ? reason : "unknown",
                (long long)hidden_ms, generation,
                target->initial_load_generation, load_ready, surface_ready,
                (unsigned long long)target->frame_count);
        if (have_state && surface_ready && rendered_ready && generation)
            bb10_write_surface_ack(target, generation, now);
    }
}

/* Direct finger motion uploads no tiles in the paired WebCore smooth-first
 * patch. Sample the same RAM-only state so the old-driver glFinish fence can
 * remain enabled for paint/settle frames without imposing a periodic stall on
 * layer-only direct scrolling. */
static int bb10_direct_scroll_active(void)
{
    static int enabled = -1;
    static int state_fd = -2;
    static int cached_active;
    static long long cached_motion_ms;
    static int cached_scroll_transport;
    static int64_t last_check_ms;
    static int64_t next_open_ms;
    struct timespec timestamp;
    int64_t now_ms;
    BB10ScrollState state;

    if (enabled < 0) {
        const char* value = getenv("BB10_WPE_SMOOTH_FIRST");
        enabled = value && !strcmp(value, "1");
    }
    if (!enabled)
        return 0;
    if (clock_gettime(CLOCK_MONOTONIC, &timestamp) != 0)
        return 0;
    now_ms = (int64_t)timestamp.tv_sec * 1000 + timestamp.tv_nsec / 1000000;
    if (last_check_ms > 0 && now_ms - last_check_ms < 8)
        return cached_active;
    last_check_ms = now_ms;

    if (state_fd < 0 && now_ms >= next_open_ms) {
        const char* path = getenv("BB10_WPE_SCROLL_STATE_FILE");
        state_fd = path && path[0] ? open(path, O_RDONLY) : -1;
        if (state_fd < 0)
            next_open_ms = now_ms + 1000;
    }
    if (state_fd < 0) {
        cached_active = 0;
        return 0;
    }

    if (!bb10_read_scroll_state_fd(state_fd, &state)) {
        /* A concurrent fixed-slot publication can still be caught between
         * the paired reads. Keep the last raw timestamp for that transient
         * frame, but always recompute freshness so a broken writer cannot
         * pin direct mode indefinitely. */
        cached_active = cached_scroll_transport == 1 &&
            cached_motion_ms > 0 && now_ms >= cached_motion_ms &&
            now_ms - cached_motion_ms <= 100;
        return cached_active;
    }
    cached_motion_ms = state.motion_ms;
    cached_scroll_transport = state.scroll_transport;
    cached_active = cached_scroll_transport == 1 &&
        cached_motion_ms > 0 && now_ms >= cached_motion_ms &&
        now_ms - cached_motion_ms <= 100;
    return cached_active;
}

static void bb10_record_direct_scroll_frame(BB10RendererTargetEGL* target,
        int direct_active, int fence_skipped, int fence_waited,
        const struct timespec* now)
{
    int64_t gap_ms;

    if (!target || !now)
        return;
    if (direct_active) {
        if (!target->direct_scroll_active) {
            target->direct_scroll_active = 1;
            target->direct_scroll_started = *now;
            target->direct_scroll_last_frame = *now;
            target->direct_scroll_frames = 1;
            target->direct_scroll_total_interval_ms = 0;
            target->direct_scroll_max_gap_ms = 0;
            target->direct_scroll_fence_skips = fence_skipped ? 1 : 0;
            target->direct_scroll_fence_waits = fence_waited ? 1 : 0;
            return;
        }

        gap_ms = bb10_timespec_diff_ms(&target->direct_scroll_last_frame, now);
        if (gap_ms >= 0) {
            target->direct_scroll_total_interval_ms += gap_ms;
            if (gap_ms > target->direct_scroll_max_gap_ms)
                target->direct_scroll_max_gap_ms = gap_ms;
        }
        target->direct_scroll_last_frame = *now;
        target->direct_scroll_frames++;
        if (fence_skipped)
            target->direct_scroll_fence_skips++;
        if (fence_waited)
            target->direct_scroll_fence_waits++;
        return;
    }

    if (target->direct_scroll_active) {
        int64_t duration_ms = bb10_timespec_diff_ms(
                &target->direct_scroll_started, &target->direct_scroll_last_frame);
        int64_t average_interval_ms = target->direct_scroll_frames > 1 ?
            target->direct_scroll_total_interval_ms /
                (int64_t)(target->direct_scroll_frames - 1) : 0;
        int64_t fps_x10 = duration_ms > 0 && target->direct_scroll_frames > 1 ?
            (int64_t)(target->direct_scroll_frames - 1) * 10000 / duration_ms : 0;

        bb10_log("direct-scroll-telemetry frames=%llu duration_ms=%lld avg_interval_ms=%lld max_gap_ms=%lld fps_x10=%lld fence_skips=%llu bounded_fence_waits=%llu residual_frames=%llu",
                (unsigned long long)target->direct_scroll_frames,
                (long long)duration_ms,
                (long long)average_interval_ms,
                (long long)target->direct_scroll_max_gap_ms,
                (long long)fps_x10,
                (unsigned long long)target->direct_scroll_fence_skips,
                (unsigned long long)target->direct_scroll_fence_waits,
                (unsigned long long)target->direct_scroll_frames_since_fence);
        target->direct_scroll_active = 0;
    }
}

/* The pacing file lives in /dev/shmem and is rewritten by the UI process on
 * touch-down. Keep it open and sample it before every submitted frame: if the
 * previous deep-idle value is used even once, that one 100-600ms wait is
 * already visible as a missed/slow first scroll. */
static void bb10_renderer_target_refresh_pacing(BB10RendererTargetEGL* target)
{
    char buffer[16] = { 0 };
    char* end = NULL;
    long parsed;
    ssize_t count;

    if (!target)
        return;
    if (target->pacing_fd < 0)
        target->pacing_fd = open(target->pacing_file, O_RDONLY);
    if (target->pacing_fd < 0)
        return;

    count = pread(target->pacing_fd, buffer, sizeof(buffer) - 1, 0);
    if (count <= 0)
        return;
    parsed = strtol(buffer, &end, 10);
    if (end == buffer || parsed < 0 || parsed > 600 ||
            parsed == target->min_frame_interval_ms)
        return;

    target->min_frame_interval_ms = (int)parsed;
    bb10_trace("adaptive-pacing min_frame_ms=%d", target->min_frame_interval_ms);
}

/*
 * EGL swap-interval symbols are resolved lazily via dlsym(RTLD_DEFAULT, ...)
 * because libEGL is dlopened elsewhere with RTLD_GLOBAL. Function-pointer
 * typedefs keep the cast local and let us route through uintptr_t to avoid
 * -Werror pedantic object-to-function pointer cast warnings.
 */
typedef EGLDisplay (*bb10_egl_get_current_display_fn)(void);
typedef EGLBoolean (*bb10_egl_swap_interval_fn)(EGLDisplay, EGLint);

static void* bb10_renderer_host_create(void)
{
    BB10RendererHost* host = (BB10RendererHost*)calloc(1, sizeof(BB10RendererHost));
    unsigned int i;
    if (!host)
        return 0;

    for (i = 0; i < BB10_RENDERER_HOST_CLIENT_MAX; ++i)
        host->host_fds[i] = -1;
    return host;
}

static void bb10_renderer_host_destroy(void* data)
{
    BB10RendererHost* host = (BB10RendererHost*)data;
    unsigned int i;
    if (!host)
        return;

    for (i = 0; i < host->host_fd_count; ++i) {
        if (host->host_fds[i] >= 0)
            close(host->host_fds[i]);
    }
    free(host);
}

static int bb10_renderer_host_create_client(void* data)
{
    BB10RendererHost* host = (BB10RendererHost*)data;
    int fds[2] = { -1, -1 };

    if (!host)
        return -1;

    if (socketpair(AF_UNIX, SOCK_STREAM, 0, fds) != 0)
        return -1;

    /* A second WebView needs a second live renderer-host socket. Closing the
     * previous server endpoint here disconnected the Site View as soon as the
     * 720x50 Chrome View requested its client. Keep a bounded set; only an
     * abnormal sequence of more than 16 WebProcess reconnects evicts oldest. */
    if (host->host_fd_count >= BB10_RENDERER_HOST_CLIENT_MAX) {
        if (host->host_fds[0] >= 0)
            close(host->host_fds[0]);
        memmove(&host->host_fds[0], &host->host_fds[1],
                sizeof(host->host_fds[0]) * (BB10_RENDERER_HOST_CLIENT_MAX - 1));
        host->host_fd_count = BB10_RENDERER_HOST_CLIENT_MAX - 1;
    }
    host->host_fds[host->host_fd_count++] = fds[0];
    bb10_trace("renderer host client created count=%u marker=%s",
            host->host_fd_count, BB10_BACKEND_MULTI_VIEW_CHROME_MARKER);

    return fds[1];
}

static struct wpe_renderer_host_interface bb10_renderer_host_interface = {
    bb10_renderer_host_create,
    bb10_renderer_host_destroy,
    bb10_renderer_host_create_client,
    0,
    0,
    0,
    0,
};

static void* bb10_renderer_backend_egl_create(int host_fd)
{
    BB10RendererBackendEGL* backend = (BB10RendererBackendEGL*)calloc(1, sizeof(BB10RendererBackendEGL));
    if (!backend)
        return 0;

    backend->host_fd = host_fd;
    backend->native_display = EGL_DEFAULT_DISPLAY;
    backend->egl_handle = dlopen("libEGL.so.1", RTLD_NOW | RTLD_GLOBAL);
    if (backend->egl_handle)
        bb10_trace("dlopen libEGL.so.1 RTLD_GLOBAL ok handle=%p", backend->egl_handle);
    else
        bb10_log("dlopen libEGL.so.1 RTLD_GLOBAL failed error=%s", dlerror());

    backend->glesv2_handle = dlopen("libGLESv2.so.1", RTLD_NOW | RTLD_GLOBAL);
    if (backend->glesv2_handle)
        bb10_trace("dlopen libGLESv2.so.1 RTLD_GLOBAL ok handle=%p", backend->glesv2_handle);
    else
        bb10_log("dlopen libGLESv2.so.1 RTLD_GLOBAL failed error=%s", dlerror());

    if (screen_create_context(&backend->screen_context, SCREEN_APPLICATION_CONTEXT) != 0) {
        bb10_log("screen_create_context failed errno=%d %s", errno, strerror(errno));
        if (backend->glesv2_handle)
            dlclose(backend->glesv2_handle);
        if (backend->egl_handle)
            dlclose(backend->egl_handle);
        free(backend);
        return 0;
    }

    bb10_trace("renderer backend created host_fd=%d screen_context=%p native_display=%p",
            host_fd, (void*)backend->screen_context, (void*)backend->native_display);
    return backend;
}

static void bb10_renderer_backend_egl_destroy(void* data)
{
    BB10RendererBackendEGL* backend = (BB10RendererBackendEGL*)data;
    if (!backend)
        return;

    if (backend->screen_context)
        screen_destroy_context(backend->screen_context);
    if (backend->glesv2_handle)
        dlclose(backend->glesv2_handle);
    if (backend->egl_handle)
        dlclose(backend->egl_handle);
    bb10_trace("renderer backend destroyed host_fd=%d", backend->host_fd);
    free(backend);
}

static EGLNativeDisplayType bb10_renderer_backend_egl_get_native_display(void* data)
{
    BB10RendererBackendEGL* backend = (BB10RendererBackendEGL*)data;
    return backend ? backend->native_display : EGL_DEFAULT_DISPLAY;
}

static uint32_t bb10_renderer_backend_egl_get_platform(void* data)
{
    (void)data;
    return 0;
}

static struct wpe_renderer_backend_egl_interface bb10_renderer_backend_egl_interface = {
    bb10_renderer_backend_egl_create,
    bb10_renderer_backend_egl_destroy,
    bb10_renderer_backend_egl_get_native_display,
    bb10_renderer_backend_egl_get_platform,
    0,
    0,
    0,
};

static void* bb10_renderer_target_egl_create(struct wpe_renderer_backend_egl_target* target, int host_fd)
{
    BB10RendererTargetEGL* egl_target = (BB10RendererTargetEGL*)calloc(1, sizeof(BB10RendererTargetEGL));
    const char* requested_pacing_file = getenv("BB10_WPE_PACING_FILE");
    if (!egl_target)
        return 0;

    egl_target->target = target;
    egl_target->host_fd = host_fd;
    egl_target->native_window = (EGLNativeWindowType)0;
    egl_target->screen_window = NULL;
    egl_target->have_first_frame = 0;
    egl_target->frame_count = 0;
    egl_target->swap_interval_set = 0;
    egl_target->swap_interval_attempts = 0;
    egl_target->frame_started_surface_ready = 0;
    egl_target->frame_started_generation = 0;
    egl_target->pacing_fd = -1;
    egl_target->visibility_state_fd = -2;
    egl_target->visibility_state_next_open_ms = 0;
    egl_target->surface_ack_fd = -1;
    egl_target->surface_ack_next_open_ms = 0;
    egl_target->surface_ack_generation = 0;
    egl_target->surface_evidence_generation = 0;
    egl_target->defer_visibility =
        bb10_env_int("BB10_WPE_DEFER_WINDOW_VISIBILITY", 0) ? 1 : 0;
    {
        const char* state_file = getenv("BB10_WPE_SCROLL_STATE_FILE");
        snprintf(egl_target->visibility_state_file,
                sizeof(egl_target->visibility_state_file), "%s",
                state_file && state_file[0] ? state_file : "");
    }
    {
        const char* ack_file = getenv("BB10_WPE_SURFACE_ACK_FILE");
        snprintf(egl_target->surface_ack_file,
                sizeof(egl_target->surface_ack_file), "%s",
                ack_file && ack_file[0] ? ack_file : "");
    }

    snprintf(egl_target->pacing_file, sizeof(egl_target->pacing_file), "%s",
            requested_pacing_file && requested_pacing_file[0] ?
            requested_pacing_file : BB10_BACKEND_DEFAULT_PACING_FILE);

    egl_target->min_frame_interval_ms = bb10_env_int("BB10_WPE_MIN_FRAME_MS", 33);
    if (egl_target->min_frame_interval_ms < 0)
        egl_target->min_frame_interval_ms = 0;
    if (egl_target->min_frame_interval_ms > 600)
        egl_target->min_frame_interval_ms = 600;

    bb10_trace("renderer target created markers=%s,%s,%s,%s,%s,%s host_fd=%d target=%p min_frame_ms=%d pacing_file=%s surface_ack=%s",
            BB10_BACKEND_RAM_PACING_MARKER,
            BB10_BACKEND_DIRECT_SCROLL_FENCE_MARKER,
            BB10_BACKEND_SCROLL_STATE_V9_MARKER,
            BB10_BACKEND_SURFACE_ACK_V4_MARKER,
            BB10_BACKEND_SURFACE_EVIDENCE_V5_MARKER,
            BB10_BACKEND_MULTI_VIEW_CHROME_MARKER, host_fd, (void*)target,
            egl_target->min_frame_interval_ms, egl_target->pacing_file,
            egl_target->surface_ack_file[0] ?
                egl_target->surface_ack_file : "none");
    return egl_target;
}

static void bb10_renderer_target_clear_window(BB10RendererTargetEGL* target)
{
    if (!target)
        return;

    if (target->screen_window) {
        screen_destroy_window(target->screen_window);
        target->screen_window = NULL;
    }
    target->native_window = (EGLNativeWindowType)0;
}

static void bb10_renderer_target_egl_destroy(void* data)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    if (!target)
        return;

    bb10_renderer_target_clear_window(target);
    if (target->pacing_fd >= 0)
        close(target->pacing_fd);
    if (target->visibility_state_fd >= 0)
        close(target->visibility_state_fd);
    if (target->surface_ack_fd >= 0)
        close(target->surface_ack_fd);
    bb10_trace("renderer target destroyed host_fd=%d frames=%llu",
            target->host_fd, (unsigned long long)target->frame_count);
    free(target);
}

static void bb10_renderer_target_egl_initialize(void* data, void* backend_data, uint32_t width, uint32_t height)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    BB10RendererBackendEGL* backend = (BB10RendererBackendEGL*)backend_data;
    int format = SCREEN_FORMAT_RGBA8888;
    int transparency = SCREEN_TRANSPARENCY_SOURCE_OVER;
    int reference_color = 0;
    int usage = SCREEN_USAGE_OPENGL_ES2 | SCREEN_USAGE_ROTATION;
    int sensitivity = SCREEN_SENSITIVITY_NEVER;
    int size[2];
    int position[2];
    int source_size[2];
    int visible;
    int zorder = 50;
    char group_id[96];
    const char* requested_group = getenv("BB10_WPE_WINDOW_GROUP");
    const char* fallback_group = NULL;
    const char* window_id = "BB10Browser44-WPEView";
    const char* requested_hole_composition =
        getenv("BB10_WPE_QNX_HOLE_COMPOSITION");
    const char* hole_composition = "source-over";
    const char* fail_step = NULL;

    if (!target || !backend || !backend->screen_context)
        return;

    target->is_chrome = bb10_env_int("BB10_WPE_CHROME_SMOKE", 0) &&
        width == 720 && height == 50;
    if (target->is_chrome) {
        format = SCREEN_FORMAT_RGBX8888;
        target->x = 0;
        target->y = 0;
        target->defer_visibility = 0;
        target->visibility_state_file[0] = '\0';
        target->surface_ack_file[0] = '\0';
        zorder = 150;
        window_id = "BB10Browser44-ChromeView";
    } else {
        target->x = bb10_env_int("BB10_WPE_WEB_X", 0);
        target->y = bb10_env_int("BB10_WPE_WEB_Y", 80);
        width = (uint32_t)bb10_env_int("BB10_WPE_WEB_WIDTH", width ? (int)width : 720);
        height = (uint32_t)bb10_env_int("BB10_WPE_WEB_HEIGHT", height ? (int)height : 640);
    }
    if (width == 0)
        width = 720;
    if (height == 0)
        height = 640;

    target->width = width;
    target->height = height;
    target->screen_context = backend->screen_context;
    if (!target->is_chrome && requested_hole_composition &&
            !strcmp(requested_hole_composition, "source-color")) {
        transparency = SCREEN_TRANSPARENCY_SOURCE_COLOR;
        hole_composition = "source-color";
    }
    visible = target->defer_visibility ? 0 : 1;
    target->window_visible = visible;
    {
        int initial_load_ready = 0;
        target->initial_surface_ready = 0;
        target->initial_load_generation = 0;
        if (target->is_chrome)
            target->initial_surface_ready = 1;
        else
            bb10_read_load_state(target, &initial_load_ready,
                    &target->initial_surface_ready,
                    &target->initial_load_generation);
    }
    target->saw_surface_not_ready = !target->initial_surface_ready;
    clock_gettime(CLOCK_MONOTONIC, &target->visibility_started);

    bb10_renderer_target_clear_window(target);

    if (screen_create_window_type(&target->screen_window,
                backend->screen_context, SCREEN_CHILD_WINDOW) != 0) {
        bb10_log("screen_create_window_type child failed errno=%d %s", errno, strerror(errno));
        fail_step = "create-window";
        goto fail;
    }

    if (requested_group && requested_group[0]) {
        if (screen_join_window_group(target->screen_window, requested_group) != 0) {
            bb10_log("screen_join_window_group failed group=%s errno=%d %s",
                    requested_group, errno, strerror(errno));
            fail_step = "join-window-group";
            goto fail;
        } else {
            fallback_group = requested_group;
        }
    }

    if (!fallback_group) {
        snprintf(group_id, sizeof(group_id), "wpe-%ld", (long)getpid());
        if (screen_create_window_group(target->screen_window, group_id) != 0) {
            bb10_log("screen_create_window_group fallback failed group=%s errno=%d %s",
                    group_id, errno, strerror(errno));
            fail_step = "create-window-group";
            goto fail;
        }
        fallback_group = group_id;
    }

    if (screen_set_window_property_cv(target->screen_window, SCREEN_PROPERTY_ID_STRING,
                (int)strlen(window_id), window_id) != 0) {
        bb10_log("SCREEN_PROPERTY_ID_STRING failed errno=%d %s", errno, strerror(errno));
        fail_step = "id-string";
        goto fail;
    }

    if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_FORMAT, &format) != 0) {
        bb10_log("SCREEN_PROPERTY_FORMAT failed errno=%d %s", errno, strerror(errno));
        fail_step = "format";
        goto fail;
    }

    /* WebCore's external-hole-punch layer replaces the video rectangle with
     * transparent black. Preserve that alpha in the site surface so the QNX
     * hardware video child below it is visible while ordinary DOM and native
     * media controls remain above. The separate chrome surface stays RGBX. */
    if (!target->is_chrome &&
            transparency == SCREEN_TRANSPARENCY_SOURCE_COLOR &&
            screen_set_window_property_iv(target->screen_window,
                SCREEN_PROPERTY_REFERENCE_COLOR, &reference_color) != 0) {
        bb10_log("SCREEN_PROPERTY_REFERENCE_COLOR failed errno=%d %s",
                errno, strerror(errno));
        fail_step = "reference-color";
        goto fail;
    }
    if (!target->is_chrome &&
            screen_set_window_property_iv(target->screen_window,
                SCREEN_PROPERTY_TRANSPARENCY, &transparency) != 0) {
        bb10_log("SCREEN_PROPERTY_TRANSPARENCY failed errno=%d %s",
                errno, strerror(errno));
        fail_step = "transparency";
        goto fail;
    }

    if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_USAGE, &usage) != 0) {
        bb10_log("SCREEN_PROPERTY_USAGE failed errno=%d %s", errno, strerror(errno));
        fail_step = "usage";
        goto fail;
    }

    if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_SENSITIVITY, &sensitivity) != 0) {
        bb10_log("SCREEN_PROPERTY_SENSITIVITY failed errno=%d %s", errno, strerror(errno));
        fail_step = "sensitivity";
        goto fail;
    }

    /* b46: BB10_WPE_RENDER_DOWNSCALE=N renders the page into a 1/N-size
     * buffer and lets the screen compositor upscale it to the display rect.
     * The 2012 driver dies under full-resolution tile churn (upload failures
     * explode minutes after a heavy page settles); a half-resolution buffer
     * cuts the per-tile upload volume and the compositor's pixel load 4x —
     * the same strategy proven on this hardware by other WPE ports. WebKit
     * already lays the page out at the reduced size (the app shrinks the
     * view), so the BUFFER stays at view size; only the DISPLAYED rect
     * scales up. */
    {
        int scale_pct = target->is_chrome ? 100 :
            bb10_env_int("BB10_WPE_RENDER_SCALE_PCT", 100);
        int display_size[2];
        if (scale_pct < 100)
            scale_pct = 100;
        if (scale_pct > 400)
            scale_pct = 400;
        size[0] = (int)width;
        size[1] = (int)height;
        display_size[0] = target->is_chrome ? (int)width :
            bb10_env_int("BB10_WPE_DISPLAY_WIDTH",
                    (int)width * scale_pct / 100);
        display_size[1] = target->is_chrome ? (int)height :
            bb10_env_int("BB10_WPE_DISPLAY_HEIGHT",
                    (int)height * scale_pct / 100);
        if (display_size[0] <= 0)
            display_size[0] = (int)width * scale_pct / 100;
        if (display_size[1] <= 0)
            display_size[1] = (int)height * scale_pct / 100;
        if (scale_pct != 100)
            bb10_trace("render-scale pct=%d buffer=%ux%u display=%dx%d",
                    scale_pct, width, height, display_size[0], display_size[1]);
        source_size[0] = (int)width;
        source_size[1] = (int)height;
        position[0] = target->x;
        position[1] = target->y;
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_BUFFER_SIZE, size) != 0) {
            bb10_log("SCREEN_PROPERTY_BUFFER_SIZE failed %dx%d errno=%d %s",
                    size[0], size[1], errno, strerror(errno));
            fail_step = "buffer-size";
            goto fail;
        }
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_SOURCE_SIZE, source_size) != 0) {
            bb10_log("SCREEN_PROPERTY_SOURCE_SIZE failed %dx%d errno=%d %s",
                    source_size[0], source_size[1], errno, strerror(errno));
            fail_step = "source-size";
            goto fail;
        }
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_SIZE, display_size) != 0) {
            bb10_log("SCREEN_PROPERTY_SIZE failed %dx%d errno=%d %s",
                    display_size[0], display_size[1], errno, strerror(errno));
            fail_step = "window-size";
            goto fail;
        }
    }
    if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_POSITION, position) != 0) {
        bb10_log("SCREEN_PROPERTY_POSITION failed %d,%d errno=%d %s",
                position[0], position[1], errno, strerror(errno));
        fail_step = "position";
        goto fail;
    }
    if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_ZORDER, &zorder) != 0) {
        bb10_log("SCREEN_PROPERTY_ZORDER failed errno=%d %s", errno, strerror(errno));
        fail_step = "zorder";
        goto fail;
    }

    if (screen_create_window_buffers(target->screen_window, 2) != 0) {
        bb10_log("screen_create_window_buffers failed errno=%d %s", errno, strerror(errno));
        fail_step = "create-buffers";
        goto fail;
    }

    if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_VISIBLE, &visible) != 0) {
        bb10_log("SCREEN_PROPERTY_VISIBLE failed errno=%d %s", errno, strerror(errno));
        fail_step = "visible";
        goto fail;
    }

    target->native_window = (EGLNativeWindowType)target->screen_window;
    bb10_trace("GATE6_WEBVIEW_GEOMETRY role=%s position=%d,%d buffer=%dx%d source=%dx%d window=%dx%d group=%s",
            target->is_chrome ? "chrome" : "site",
            position[0], position[1], size[0], size[1],
            source_size[0], source_size[1], size[0], size[1], fallback_group);
    bb10_trace("GATE6_WINDOW_VISIBLE visible=%d zorder=%d window=%p native_window=%p",
            visible, zorder, (void*)target->screen_window, (void*)target->native_window);
    if (!target->is_chrome)
        bb10_trace("GATE10_NATIVE_MEDIA_SITE_COMPOSITION format=rgba8888 transparency=%s reference_color=%08x site_zorder=50 media_zorder=40 contract=BB10_WPE_NATIVE_MEDIA_UNDERLAY_E26_R1",
                hole_composition, reference_color);
    return;

fail:
    bb10_log("GATE6_WINDOW_INIT_FAIL step=%s window=%p errno=%d %s",
            fail_step ? fail_step : "unknown",
            (void*)target->screen_window,
            errno,
            strerror(errno));
    bb10_renderer_target_clear_window(target);
}

static EGLNativeWindowType bb10_renderer_target_egl_get_native_window(void* data)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    return target ? target->native_window : (EGLNativeWindowType)0;
}

static void bb10_renderer_target_egl_resize(void* data, uint32_t width, uint32_t height)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    int promoted_to_chrome = 0;
    if (!target)
        return;

    /* WebKit can initialise a second view with its transient 800x600 or the
     * process-wide Site geometry before it delivers the application's
     * dispatch_set_size(720, 50).  Classifying the role only in initialize()
     * therefore leaves the Chrome View stretched to 720x720 at Site z-order.
     * The exact 720x50 resize is the first reliable per-view signal, so latch
     * the Chrome role here and keep it for every later resize. */
    if (!target->is_chrome &&
            bb10_env_int("BB10_WPE_CHROME_SMOKE", 0) &&
            width == 720 && height == 50) {
        target->is_chrome = 1;
        target->defer_visibility = 0;
        target->initial_surface_ready = 1;
        target->saw_surface_not_ready = 0;
        if (target->visibility_state_fd >= 0) {
            close(target->visibility_state_fd);
            target->visibility_state_fd = -1;
        }
        if (target->surface_ack_fd >= 0) {
            close(target->surface_ack_fd);
            target->surface_ack_fd = -1;
        }
        target->visibility_state_file[0] = '\0';
        target->surface_ack_file[0] = '\0';
        promoted_to_chrome = 1;
    }

    if (target->is_chrome) {
        target->x = 0;
        target->y = 0;
        width = 720;
        height = 50;
    } else {
        target->x = bb10_env_int("BB10_WPE_WEB_X", target->x);
        target->y = bb10_env_int("BB10_WPE_WEB_Y", target->y);
    }
    width = width ? width : target->width;
    height = height ? height : target->height;
    if (width == 0)
        width = 720;
    if (height == 0)
        height = 640;

    /* Foreground activity restoration may conservatively reassert the view
     * size. Rewriting unchanged QNX Screen BUFFER_SIZE, SOURCE_SIZE and SIZE
     * properties schedules a resize/resample transaction and can stall a
     * retained 720x720 page after screen-off. Role promotion still runs
     * above; only a true no-op resize is skipped here. */
    if (!promoted_to_chrome && target->screen_window &&
            target->width == width && target->height == height) {
        bb10_trace("GATE6_WEBVIEW_RESIZE_SKIP role=%s target=%p size=%ux%u reason=unchanged",
                target->is_chrome ? "chrome" : "site", (void*)target,
                width, height);
        return;
    }

    target->width = width;
    target->height = height;
    if (target->screen_window) {
        int scale_pct = target->is_chrome ? 100 :
            bb10_env_int("BB10_WPE_RENDER_SCALE_PCT", 100);
        int size[2] = { (int)width, (int)height };
        int display_size[2];
        int source_size[2] = { (int)width, (int)height };
        int position[2] = { target->x, target->y };
        int chrome_zorder = 150;
        int chrome_visible = 1;
        const char* chrome_id = "BB10Browser44-ChromeView";
        if (scale_pct < 100)
            scale_pct = 100;
        if (scale_pct > 400)
            scale_pct = 400;
        display_size[0] = target->is_chrome ? (int)width :
            bb10_env_int("BB10_WPE_DISPLAY_WIDTH",
                    (int)width * scale_pct / 100);
        display_size[1] = target->is_chrome ? (int)height :
            bb10_env_int("BB10_WPE_DISPLAY_HEIGHT",
                    (int)height * scale_pct / 100);
        if (display_size[0] <= 0)
            display_size[0] = (int)width * scale_pct / 100;
        if (display_size[1] <= 0)
            display_size[1] = (int)height * scale_pct / 100;
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_BUFFER_SIZE, size) != 0)
            bb10_log("resize SCREEN_PROPERTY_BUFFER_SIZE failed %ux%u errno=%d %s",
                    width, height, errno, strerror(errno));
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_SOURCE_SIZE, source_size) != 0)
            bb10_log("resize SCREEN_PROPERTY_SOURCE_SIZE failed %ux%u errno=%d %s",
                    width, height, errno, strerror(errno));
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_SIZE, display_size) != 0)
            bb10_log("resize SCREEN_PROPERTY_SIZE failed %ux%u errno=%d %s",
                    width, height, errno, strerror(errno));
        if (screen_set_window_property_iv(target->screen_window, SCREEN_PROPERTY_POSITION, position) != 0)
            bb10_log("resize SCREEN_PROPERTY_POSITION failed %d,%d errno=%d %s",
                    position[0], position[1], errno, strerror(errno));
        if (target->is_chrome) {
            if (screen_set_window_property_iv(target->screen_window,
                        SCREEN_PROPERTY_ZORDER, &chrome_zorder) != 0)
                bb10_log("resize chrome zorder failed errno=%d %s",
                        errno, strerror(errno));
            if (screen_set_window_property_cv(target->screen_window,
                        SCREEN_PROPERTY_ID_STRING,
                        (int)strlen(chrome_id), chrome_id) != 0)
                bb10_log("resize chrome id failed errno=%d %s",
                        errno, strerror(errno));
            if (screen_set_window_property_iv(target->screen_window,
                        SCREEN_PROPERTY_VISIBLE, &chrome_visible) != 0)
                bb10_log("resize chrome visible failed errno=%d %s",
                        errno, strerror(errno));
            else
                target->window_visible = 1;
            if (target->screen_context)
                screen_flush_context(target->screen_context, 0);
        }
        bb10_trace("GATE6_WEBVIEW_RESIZE role=%s promoted=%d target=%p position=%d,%d buffer=%ux%u display=%dx%d render_pct=%d",
                target->is_chrome ? "chrome" : "site",
                promoted_to_chrome, (void*)target,
                position[0], position[1], width, height,
                display_size[0], display_size[1], scale_pct);
    }
}

static void bb10_renderer_target_egl_frame_will_render(void* data)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    void* get_display_sym = NULL;
    void* swap_interval_sym = NULL;
    bb10_egl_get_current_display_fn get_display = NULL;
    bb10_egl_swap_interval_fn swap_interval = NULL;
    EGLDisplay display = EGL_NO_DISPLAY;

    if (!target)
        return;

    /* BB10_BACKEND_DIRECT_SCROLL_FRAME_LATCH_V4: a heavy compositor paint
     * can outlive the 100ms motion freshness window. Latch direct state at
     * frame start so its completion does not accidentally re-enable glFinish
     * after the zero-upload direct-scroll path has already been selected. */
    target->frame_started_direct = target->is_chrome ? 0 :
        bb10_direct_scroll_active();
    {
        int load_ready = 0;
        int surface_ready = 0;
        unsigned int generation = 0;
        if (bb10_read_load_state(target, &load_ready, &surface_ready,
                    &generation)) {
            target->frame_started_surface_ready = surface_ready;
            target->frame_started_generation = generation;
        } else {
            target->frame_started_surface_ready = 0;
            target->frame_started_generation = 0;
        }
    }

    /* Pick up the app's 16ms touch wake before this frame is rendered and
     * before frame-complete can inherit a stale idle interval. */
    bb10_renderer_target_refresh_pacing(target);

    /* Enforce vsync once it is actually available. Early calls can happen
     * before the EGL display is current, so retry instead of permanently
     * disabling vsync after the first miss. */
    if (target->swap_interval_set)
        return;
    target->swap_interval_attempts++;

    get_display_sym = dlsym(RTLD_DEFAULT, "eglGetCurrentDisplay");
    swap_interval_sym = dlsym(RTLD_DEFAULT, "eglSwapInterval");
    if (!get_display_sym || !swap_interval_sym) {
        if (target->swap_interval_attempts == 1 || (target->swap_interval_attempts % 60) == 0)
            bb10_log("swap-interval: eglGetCurrentDisplay=%p eglSwapInterval=%p unavailable attempt=%d",
                    get_display_sym, swap_interval_sym, target->swap_interval_attempts);
        return;
    }

    get_display = (bb10_egl_get_current_display_fn)(uintptr_t)get_display_sym;
    swap_interval = (bb10_egl_swap_interval_fn)(uintptr_t)swap_interval_sym;

    display = get_display();
    if (display == EGL_NO_DISPLAY) {
        if (target->swap_interval_attempts == 1 || (target->swap_interval_attempts % 60) == 0)
            bb10_log("swap-interval: no current EGL display attempt=%d",
                    target->swap_interval_attempts);
        return;
    }

    if (swap_interval(display, 1) == EGL_TRUE) {
        target->swap_interval_set = 1;
        bb10_trace("swap-interval: eglSwapInterval(display=%p, 1) ok", (void*)display);
    } else if (target->swap_interval_attempts == 1 || (target->swap_interval_attempts % 60) == 0) {
        bb10_log("swap-interval: eglSwapInterval(display=%p, 1) failed attempt=%d",
                (void*)display, target->swap_interval_attempts);
    }
}

static void bb10_renderer_target_egl_frame_rendered(void* data)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    struct timespec now;
    int direct_scroll_active;
    int direct_scroll_fence_skipped = 0;
    int direct_scroll_fence_waited = 0;

    if (!target || !target->target)
        return;

    direct_scroll_active = !target->is_chrome &&
        (target->frame_started_direct || bb10_direct_scroll_active());
    target->frame_started_direct = 0;

    /* b50: completion-based backpressure. The 2012 driver's hang is
     * queue-depth sensitive — every removal of an accidental sync (frame
     * pacing, per-band upload checks) produced load-burst watchdog resets.
     * Force the compositor to wait until the GPU has fully executed this
     * frame before acking frame-complete, so at most one frame is ever in
     * flight. Rate then scales with real GPU speed instead of a timer.
     * BB10_WPE_GPU_FENCE=0 (gpu-fence.txt) disables. */
    {
        /* b54: BB10_WPE_GPU_FENCE is now an interval — 0 off, 1 every frame
         * (hard backpressure, lowest throughput), N every Nth frame. The
         * direct-scroll interval separately bounds the old Adreno queue while
         * avoiding a glFinish on every input-driven frame. */
        static int bb10_fence_interval = -1;
        static int bb10_direct_fence_interval = -1;
        static unsigned bb10_fence_counter;
        static void (*bb10_gl_finish)(void);
        if (bb10_fence_interval < 0) {
            bb10_fence_interval = bb10_env_int("BB10_WPE_GPU_FENCE", 1);
            if (bb10_fence_interval < 0)
                bb10_fence_interval = 0;
            if (bb10_fence_interval > 16)
                bb10_fence_interval = 16;
            bb10_direct_fence_interval =
                bb10_env_int("BB10_WPE_GPU_DIRECT_SCROLL_FENCE", 0);
            if (bb10_direct_fence_interval < 0)
                bb10_direct_fence_interval = 0;
            if (bb10_direct_fence_interval > 30)
                bb10_direct_fence_interval = 30;
            if (bb10_fence_interval || bb10_direct_fence_interval) {
                /* b51: RTLD_DEFAULT missed glFinish (WebKit reaches GL via
                 * the epoxy dispatcher, not global symbols). Open the driver
                 * library directly, same as the backend does at init. */
                bb10_gl_finish = (void (*)(void))(uintptr_t)dlsym(RTLD_DEFAULT, "glFinish");
                if (!bb10_gl_finish) {
                    void* gles = dlopen("libGLESv2.so.1", RTLD_NOW | RTLD_GLOBAL);
                    if (gles)
                        bb10_gl_finish = (void (*)(void))(uintptr_t)dlsym(gles, "glFinish");
                }
                bb10_trace("gpu-fence: interval=%d direct_scroll_interval=%d glFinish=%p",
                        bb10_fence_interval, bb10_direct_fence_interval,
                        (void*)(uintptr_t)bb10_gl_finish);
            } else {
                bb10_trace("gpu-fence: disabled by env");
            }
        }
        if (bb10_gl_finish) {
            int regular_fence_due = bb10_fence_interval &&
                (++bb10_fence_counter %
                    (unsigned)bb10_fence_interval) == 0;

            if (direct_scroll_active) {
                target->direct_scroll_frames_since_fence++;
                if (bb10_direct_fence_interval &&
                        target->direct_scroll_frames_since_fence >=
                            (uint64_t)bb10_direct_fence_interval) {
                    bb10_gl_finish();
                    target->direct_scroll_frames_since_fence = 0;
                    direct_scroll_fence_waited = 1;
                } else if (regular_fence_due) {
                    direct_scroll_fence_skipped = 1;
                }
            } else if ((bb10_direct_fence_interval &&
                            target->direct_scroll_frames_since_fence) ||
                    regular_fence_due) {
                bb10_gl_finish();
                target->direct_scroll_frames_since_fence = 0;
            }
        }
    }

    clock_gettime(CLOCK_MONOTONIC, &now);
    bb10_record_direct_scroll_frame(target, direct_scroll_active,
            direct_scroll_fence_skipped, direct_scroll_fence_waited, &now);

    /* The UI may update pacing while this frame is being rendered. Re-read
     * before sleeping so a touch never pays the old idle/deep-idle delay. */
    bb10_renderer_target_refresh_pacing(target);

    if (!target->have_first_frame) {
        target->first_frame_complete = now;
        target->have_first_frame = 1;
    } else if (target->min_frame_interval_ms > 0) {
        /* b40: the configured pacing was logged but never enforced — traces
         * show sustained ~25ms frames (40fps) even on an idle page, doubling
         * the GPU/driver load this old SoC has to absorb around the clock.
         * A bounded sleep here delays only the frame-complete ack, which is
         * the pacing point; it is not the old unbounded fsync stall. */
        int64_t since_last_ms =
            bb10_timespec_diff_ms(&target->last_frame_complete, &now);
        if (since_last_ms >= 0 && since_last_ms < target->min_frame_interval_ms) {
            int64_t sleep_ms = target->min_frame_interval_ms - since_last_ms;
            /* b49: the 8ms cap suggested by the audit effectively disabled
             * the 20fps throttle (50ms debt could never be paid) and b48
             * died seconds into the naver first-paint storm at full frame
             * rate. The full pacing sleep is load-bearing on this driver:
             * b44/b45 survived entire loads with it. Restore it.
             * b71: cap raised to 600 so the app's deep-idle band (500ms,
             * against the quiet idle killer) actually takes effect. */
            if (sleep_ms > 600)
                sleep_ms = 600;
            while (sleep_ms > 0) {
                int64_t slice_ms = sleep_ms > 8 ? 8 : sleep_ms;
                usleep((useconds_t)(slice_ms * 1000));
                clock_gettime(CLOCK_MONOTONIC, &now);
                bb10_renderer_target_refresh_pacing(target);
                since_last_ms =
                    bb10_timespec_diff_ms(&target->last_frame_complete, &now);
                if (since_last_ms < 0 ||
                        since_last_ms >= target->min_frame_interval_ms)
                    break;
                sleep_ms = target->min_frame_interval_ms - since_last_ms;
            }
        }
    }
    target->last_frame_complete = now;
    target->frame_count++;
    bb10_renderer_target_maybe_show(target, &now);

    /* Keep one low-rate trace in child stderr. b78 routes that stream to RAM;
     * the former duplicate backend-trace.log flash write was a vm_pageio
     * trigger with no additional diagnostic value. */
    if (target->frame_count == 1 || (target->frame_count % 90) == 0) {
        int64_t elapsed_since_first =
            bb10_timespec_diff_ms(&target->first_frame_complete, &now);
        char line[160];
        int len = snprintf(line, sizeof(line),
                "frame=%llu interval_ms=%d elapsed_since_first_ms=%lld\n",
                (unsigned long long)target->frame_count,
                target->min_frame_interval_ms,
                (long long)elapsed_since_first);

        if (len > 0) {
            /* Strip trailing newline for the child stderr log line. */
            if (line[len - 1] == '\n')
                line[len - 1] = '\0';
            bb10_trace("backend-trace %s", line);
        }
    }

    wpe_renderer_backend_egl_target_dispatch_frame_complete(target->target);
}

static void bb10_renderer_target_egl_deinitialize(void* data)
{
    BB10RendererTargetEGL* target = (BB10RendererTargetEGL*)data;
    if (!target)
        return;

    bb10_renderer_target_clear_window(target);
    target->width = 0;
    target->height = 0;
    bb10_trace("renderer target deinitialized host_fd=%d", target->host_fd);
}

static struct wpe_renderer_backend_egl_target_interface bb10_renderer_backend_egl_target_interface = {
    bb10_renderer_target_egl_create,
    bb10_renderer_target_egl_destroy,
    bb10_renderer_target_egl_initialize,
    bb10_renderer_target_egl_get_native_window,
    bb10_renderer_target_egl_resize,
    bb10_renderer_target_egl_frame_will_render,
    bb10_renderer_target_egl_frame_rendered,
    bb10_renderer_target_egl_deinitialize,
    0,
    0,
    0,
};

static void* bb10_wpe_load_object(const char* object_name)
{
    if (!object_name)
        return 0;

    if (strcmp(object_name, "_wpe_renderer_host_interface") == 0)
        return &bb10_renderer_host_interface;
    if (strcmp(object_name, "_wpe_renderer_backend_egl_interface") == 0)
        return &bb10_renderer_backend_egl_interface;
    if (strcmp(object_name, "_wpe_renderer_backend_egl_target_interface") == 0)
        return &bb10_renderer_backend_egl_target_interface;

    return 0;
}

struct wpe_loader_interface _wpe_loader_interface = {
    bb10_wpe_load_object,
    0,
    0,
    0,
    0,
};
