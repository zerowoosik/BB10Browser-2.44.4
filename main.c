/*
 * BB10Browser44 WPE 2.44.4 Core Native shell.
 *
 * This is intentionally still a small Core Native Screen + EGL/GLES2 app.
 * The first porting gate is JavaScriptCore on QNX ARM32; this shell proves the
 * native window, event loop, input path, and text/status rendering that WPE will
 * eventually need.
 */

#include <bps/bps.h>
#include <bps/event.h>
#include <bps/navigator.h>
#include <bps/navigator_invoke.h>
#include <bps/virtualkeyboard.h>
#include <bps/screen.h>
#include <screen/screen.h>

#include <EGL/egl.h>
#include <GLES2/gl2.h>

#include <glib-object.h>

#include <ctype.h>
#include <dirent.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <locale.h>
#include <limits.h>
#include <math.h>
#include <signal.h>
#include <stdbool.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <sys/keycodes.h>
#include <sys/types.h>
#include <time.h>
#include <ucontext.h>
#include <unistd.h>

#include "bbutil.h"
#include "hangul.h"

#ifndef BB10_BUILD_DIAGNOSTICS
#define BB10_BUILD_DIAGNOSTICS 0
#endif

#define APP_NAME "BB10Browser44"
#define APP_VERSION "b141-e1-runtime-r1"
#define JSC_STATUS_LEN 192
#define WPE_STATUS_LEN 256
#define BROWSER_URL_LEN 384
#define BROWSER_HOME_QUERY_LEN 192
#define BROWSER_STATUS_LEN 256
#define BROWSER_TITLE_LEN 160
#define LOG_DIR "/accounts/1000/shared/misc/BB10Browser44"
#define SHARED_SETTINGS_FILE LOG_DIR "/settings.conf"
#define SANDBOX_SETTINGS_FILE "app/native/data/settings.conf"
#define SETTINGS_MAX_BYTES (64 * 1024)
#define DEBUG_LOG_FILE LOG_DIR "/debug.log"
#define STDERR_LOG_FILE LOG_DIR "/stderr.log"
#define TOUCH_LOG_FILE LOG_DIR "/touch.log"
#define START_URL_FILE LOG_DIR "/start-url.txt"
#define MODE_FILE LOG_DIR "/mode.txt"
#define UA_FILE LOG_DIR "/ua.txt"
#define LANGUAGE_FILE LOG_DIR "/language.txt"
#define AUTO_REMOTE_FILE LOG_DIR "/auto-remote.txt"
#define DOM_PROBE_FILE LOG_DIR "/dom-probe.txt"
#define STARTUP_SMOKE_FILE LOG_DIR "/startup-smoke.txt"
#define APP_DIAGNOSTICS_FILE LOG_DIR "/app-diagnostics.txt"
#define STARTUP_TIMING_FILE LOG_DIR "/startup-timing.txt"
#define COVER_FCP_FILE LOG_DIR "/cover-fcp.txt"
#define KEEP_AWAKE_FILE LOG_DIR "/keep-awake.txt"
#define TILE_COALESCE_FILE LOG_DIR "/tile-coalesce.txt"
#define ALLOW_HEAVY_JS_FILE LOG_DIR "/allow-heavy-js.txt"
#define MEM_GUARD_FILE LOG_DIR "/mem-guard.txt"
#define SANDBOX_START_URL_FILE "data/start-url.txt"
#define SANDBOX_MODE_FILE "data/mode.txt"
#define SANDBOX_UA_FILE "data/ua.txt"
#define SANDBOX_LANGUAGE_FILE "data/language.txt"
#define SANDBOX_AUTO_REMOTE_FILE "data/auto-remote.txt"
#define SANDBOX_DOM_PROBE_FILE "data/dom-probe.txt"
#define SANDBOX_STARTUP_SMOKE_FILE "data/startup-smoke.txt"
#define SANDBOX_APP_DIAGNOSTICS_FILE "data/app-diagnostics.txt"
#define SANDBOX_STARTUP_TIMING_FILE "data/startup-timing.txt"
#define SANDBOX_COVER_FCP_FILE "data/cover-fcp.txt"
#define SANDBOX_KEEP_AWAKE_FILE "data/keep-awake.txt"
#define SANDBOX_TILE_COALESCE_FILE "data/tile-coalesce.txt"
#define SANDBOX_ALLOW_HEAVY_JS_FILE "data/allow-heavy-js.txt"
#define SANDBOX_MEM_GUARD_FILE "data/mem-guard.txt"
#define TEST_AUTO_START_URL_FILE LOG_DIR "/test-auto-start-url.txt"
#define SANDBOX_TEST_AUTO_START_URL_FILE "data/test-auto-start-url.txt"
#define SHARED_CA_CERT_FILE LOG_DIR "/cacert.pem"
#define SANDBOX_LOG_DIR "data/logs"
#define SANDBOX_DEBUG_LOG_FILE SANDBOX_LOG_DIR "/debug.log"
#define STARTUP_TIMING_LOG_FILE "/dev/shmem/bb10browser44-timing.log"
#define LIVE_BENCHMARK_CONTROL_PREFIX "/dev/shmem/bb10browser44-live-control"
#define LIVE_BENCHMARK_ACK_PREFIX "/dev/shmem/bb10browser44-live-ack"
#define LIVE_BENCHMARK_PATH_LEN 128
#define LIVE_BENCHMARK_CONTROL_MAX_BYTES 1024
#define LIVE_BENCHMARK_POLL_MS 250
#define LIVE_BENCHMARK_TIMEOUT_MS 300000
#define LIVE_BENCHMARK_REPLACEMENT_TIMEOUT_MS 15000
#define INPUT_BRIDGE_SCRIPT_FILE "assets/input-bridge.js"
#define INPUT_BRIDGE_SCRIPT_MAX_BYTES 32768
#define INPUT_FOCUS_MESSAGE_HANDLER "bb10InputFocus"
#define BROWSER_INTEGRATION_SCRIPT_FILE "assets/browser-integration.js"
#define BROWSER_INTEGRATION_SCRIPT_MAX_BYTES 98304
#define CHROME_VIEW_HTML_FILE "assets/chrome-view.html"
#define CHROME_VIEW_HTML_MAX_BYTES 16384
#define CHROME_VIEW_WIDTH 720
#define CHROME_VIEW_HEIGHT 50
#define CHROME_VIEW_COLLAPSED_HEIGHT 32
#define CHROME_VIEW_ZORDER 150
#define NATIVE_CHROME_OVERLAY_HEIGHT 96
#define NATIVE_CHROME_OVERLAY_ZORDER 200
#define NATIVE_HOME_SEARCH_X 60
#define NATIVE_HOME_SEARCH_TOP 120
#define NATIVE_HOME_SEARCH_WIDTH 600
#define NATIVE_HOME_SEARCH_HEIGHT 64
#define NATIVE_HOME_BUTTON_LEFT_X 60
#define NATIVE_HOME_BUTTON_RIGHT_X 380
#define NATIVE_HOME_BUTTON_TOP 220
#define NATIVE_HOME_BUTTON_WIDTH 280
#define NATIVE_HOME_BUTTON_HEIGHT 70
#define NATIVE_HOME_BUTTON_ROW_GAP 20
#define NATIVE_HOME_BUTTON_COUNT 8
#define SLACK_CAPTCHA_PROBE_LOG_FILE "/dev/shmem/bb10browser44-slack-captcha.log"
#define SLACK_CAPTCHA_PROBE_FAST_SAMPLES 10
#define SLACK_CAPTCHA_PROBE_MAX_SAMPLES 120
#define SLACK_CAPTCHA_PROBE_FAST_INTERVAL_MS 2000
#define SLACK_CAPTCHA_PROBE_INTERVAL_MS 5000
#define SLACK_CAPTCHA_PROBE_REARM_DELAY_MS 250
#define SLACK_CAPTCHA_PROBE_REARM_THROTTLE_MS 1000
#define CONTENT_FILTER_RULES_FILE "assets/content-blocker.json"
#define CONTENT_FILTER_IDENTIFIER "bb10browser-general-20260713-83dea671"
#define WEBFONT_FILTER_RULES_FILE "assets/webfont-blocker.json"
#define WEBFONT_FILTER_IDENTIFIER "bb10browser-webfont-v2"
#define TELEGRAM_COLD_RETRY_FAULT_SAMPLE_MS 2000
#define TELEGRAM_COLD_RETRY_MONITOR_MS 5000
#define TELEGRAM_COLD_RETRY_HEALTHY_MONITOR_MS 15000
#define TELEGRAM_COLD_RETRY_MAX_SAMPLES 120
#define TELEGRAM_COLD_RETRY_STALL_SAMPLES 8
#define TELEGRAM_COLD_RETRY_WORKER_STALL_SAMPLES 2
#define TELEGRAM_COLD_RETRY_WORKER_PENDING_MIN 8
#define TELEGRAM_COLD_RETRY_WORKER_PENDING_AGE_MS 60000
#define TELEGRAM_COLD_RETRY_BOOTSTRAP_PENDING_MIN 3
#define TELEGRAM_COLD_RETRY_BOOTSTRAP_PENDING_AGE_MS 30000
#define TELEGRAM_COLD_RETRY_PROBE_TIMEOUT_MS 20000
#define TELEGRAM_COLD_RECOVERY_SETTLE_MS 2500
#define TELEGRAM_CACHE_CLEAR_TIMEOUT_MS 10000
#define WEBKIT_WEBSITE_DATA_DISK_CACHE_API2 (1u << 1)
#define WEBKIT_WEBSITE_DATA_DOM_CACHE_API2 (1u << 11)
#define TELEGRAM_WEBSITE_DATA_CACHE_TYPES_API2 \
    (WEBKIT_WEBSITE_DATA_DISK_CACHE_API2 | WEBKIT_WEBSITE_DATA_DOM_CACHE_API2)
/* BB10 exposes the real font repository below /base. The old /usr path made
 * the dedicated Hangul atlas fail and then rendered the DEL fallback glyph. */
#define BB10_INDICATOR_FONT "/base/usr/fonts/font_repository/monotype/malgun.ttf"

/* b78: where child (WebProcess/NetworkProcess) stdio logs live. Default RAM
 * (/dev/shmem) - flash-backed child logs kept feeding the devb-sdmmc
 * vm_pageio kernel bug even after b77 fixed the app-side storm.
 * child-log-dir.txt: "flash" restores data/logs, any other value = dir. */
static char g_child_log_dir[128] = "/dev/shmem";
#define WPE_PACING_PATH_LEN 128
static char g_wpe_pacing_file[WPE_PACING_PATH_LEN];
#define WPE_SCROLL_STATE_PATH_LEN 128
#define WPE_SCROLL_STATE_RECORD_SIZE 223
static char g_wpe_scroll_state_file[WPE_SCROLL_STATE_PATH_LEN];
static char g_wpe_scrollbar_state_file[WPE_SCROLL_STATE_PATH_LEN];
static int g_wpe_scroll_state_fd = -1;
#define WPE_KEYBOARD_STATE_PATH_LEN 128
#define WPE_KEYBOARD_SLOT_SIZE 128
#define WPE_KEYBOARD_STATE_RECORD_SIZE 384
#define WPE_KEYBOARD_INPUT_OFFSET 0
#define WPE_KEYBOARD_COMMIT_OFFSET 128
#define WPE_KEYBOARD_ACK_OFFSET 256
_Static_assert(WPE_KEYBOARD_STATE_RECORD_SIZE == WPE_KEYBOARD_SLOT_SIZE * 3,
        "E1 keyboard state must contain exactly three fixed slots");
_Static_assert(WPE_KEYBOARD_COMMIT_OFFSET == WPE_KEYBOARD_SLOT_SIZE &&
        WPE_KEYBOARD_ACK_OFFSET == WPE_KEYBOARD_SLOT_SIZE * 2,
        "E1 keyboard state offsets must match the engine contract");
static char g_wpe_keyboard_state_file[WPE_KEYBOARD_STATE_PATH_LEN];
static char g_wpe_keyboard_metrics_file[WPE_KEYBOARD_STATE_PATH_LEN];
static int g_wpe_keyboard_state_fd = -1;
static unsigned int g_wpe_keyboard_state_publication;
static bool g_e1_keyboard_observation_enabled;
static bool g_e1_keyboard_priority_enabled;
#define WPE_SURFACE_ACK_PATH_LEN 128
static char g_wpe_surface_ack_file[WPE_SURFACE_ACK_PATH_LEN];
static int g_wpe_surface_ack_fd = -1;
/* V9 RAM-state records carry this value at both ends and always occupy one
 * fixed 223-byte slot. The old variable-length pwrite()+ftruncate sequence
 * briefly exposed the previous record's suffix when a new record was
 * shorter, making valid direct-scroll publications fail their tail check. */
static unsigned int g_wpe_scroll_state_publication = 1;
static bool g_smooth_first_enabled = true;
static bool g_kinetic_scroll_enabled = false;
enum {
    BROWSER_SCROLL_INDICATOR_COMPOSITOR = 0,
    BROWSER_SCROLL_INDICATOR_WEBCORE,
    BROWSER_SCROLL_INDICATOR_LEGACY_JS,
};
static int g_scroll_indicator_mode = BROWSER_SCROLL_INDICATOR_COMPOSITOR;
/* Physical-input candidates stay rollback-only until they are exercised on
 * the Q20.  Their defaults exactly preserve the P1 winner. */
static int g_touch_tap_slop_px = 2;
static int g_touch_axis_decision_px = 24;
/* b58: with tap-slop=2 the very first post-slop sample decided the axis, so
 * 2-4px of finger noise locked vertical scrolls into the horizontal
 * TouchEvent path (measured on 2026-07-15: total=-4,2 -> horizontal). Defer
 * the axis decision until either a second sample arrives or one axis moved
 * at least this many pixels; the accumulated displacement is still replayed
 * from touch-down once the axis locks. 0 restores the old immediate lock. */
static int g_touch_axis_min_px = 3;
/* A true horizontal carousel must travel farther and dominate by 1.5x before
 * it can take ownership of the whole gesture. This prevents 6-9px of initial
 * X jitter from turning a long vertical drag into a native TouchEvent swipe. */
static int g_touch_horizontal_axis_min_px = 16;
static int g_touch_dispatch_ms = 16;
/* The optical trackpad produces smaller, burstier displacement samples than
 * touch. Keep its coalescing interval independent so it does not inherit a
 * full display-frame of avoidable latency. */
static int g_trackpad_dispatch_ms = 8;
/* End a trackpad phase promptly enough for WebCore's native kinetic history
 * to remain fresh. Sparse later Q20 packets interrupt the active curve and
 * begin a new phase, using inertia to bridge rather than expose the gap. */
static int g_trackpad_kinetic_idle_ms = 120;
/* Loading stalls may leave the resampler timeline behind. Keep one complete
 * 160ms WebCore capture window so the prompt 120ms PhaseEnded handoff retains
 * the physical stroke instead of replaying stale work. */
static int g_trackpad_capture_horizon_ms = 160;
/* Layer-only V6 holds the newest scene/tile work until this quiet interval.
 * 350ms is long enough to cover the final async-wheel callbacks without the
 * old 1400ms blank-page delay. scroll-settle-ms.txt remains a live knob. */
static int g_scroll_smooth_settle_ms = 350;
static bool g_touch_early_scroll_priority = false;
/* Interaction scheduling keeps the native event loop responsive while the
 * WebProcess is hydrating a page. The production default is enabled, with a
 * rollback key, while the measurement stream remains opt-in and RAM-only. */
static bool g_interaction_scheduling_enabled = true;
static bool g_interaction_metrics_enabled = false;
static bool g_keyboard_interaction_enabled = true;
static int g_keyboard_interaction_ms = 250;
#define INTERACTION_METRICS_PATH_LEN 128
static char g_interaction_metrics_file[INTERACTION_METRICS_PATH_LEN];
static int g_interaction_metrics_fd = -1;
static long long g_last_glib_pump_duration_ms;
static unsigned g_last_glib_pump_events;
/* A busy GLib/WebKit queue must not hide newly arriving BPS input behind a
 * large callback batch. When a main-loop slice reaches its wall-clock budget,
 * poll BPS again immediately before continuing the GLib backlog. */
static bool g_glib_main_loop_backlog;
static bool g_idle_prepaint_ready = false;
static unsigned int g_browser_navigation_generation;
#define BROWSER_DEFAULT_URL "https://m.naver.com/"
#define BROWSER_REMOTE_TEST_URL "https://m.naver.com/"
#define BROWSER_NAVER_FALLBACK_URL "https://www.naver.com/"
#define BROWSER_MOBILE_UA "Mozilla/5.0 (iPhone; CPU iPhone OS 16_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Mobile/15E148 Safari/604.1"
#define BROWSER_CHROMIUM_UA "Mozilla/5.0 (Linux; Android 10; K; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36"
#define BROWSER_LEGACY_BB10_UA "Mozilla/5.0 (BB10; Touch) AppleWebKit/537.10+ (KHTML, like Gecko) Version/10.3.3.3216 Mobile Safari/537.10+"
#define BROWSER_SLACK_UA "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.0 Safari/605.1.15"
#define BROWSER_UA_LEN 512
#define BROWSER_TOOLBAR_HEIGHT 80
/* Preserve the compact 36px summary and the existing 72px editor panel.
 * The old editor looked small because its actual controls were only 34x36;
 * use real 48x50 touch targets while keeping page zoom independent. */
#define BROWSER_TOP_TAB_HEIGHT 36
#define BROWSER_URL_EDIT_HEIGHT 72
#define BROWSER_TOP_TAB_ANIMATION_MS 112
#define BROWSER_TOP_TAB_FRAME_MS 16
#define BROWSER_CHROME_BUTTON_WIDTH 48
#define BROWSER_CHROME_BUTTON_HEIGHT 50
#define BROWSER_CHROME_BACK_X 4
#define BROWSER_CHROME_FORWARD_X 56
#define BROWSER_CHROME_RELOAD_X 108
#define BROWSER_CHROME_URL_X 160
/* Leave the final 70px for the Shift/Alt and A/Han status badges. */
#define BROWSER_CHROME_URL_RIGHT 650
#define BROWSER_DEFAULT_VIEW_WIDTH 720
#define BROWSER_DEFAULT_VIEW_HEIGHT 640
#define BROWSER_WEB_WINDOW_MAX 4
#define BROWSER_LOAD_TIMEOUT_MS 120000
#define BROWSER_DOM_PROBE_MAX 6
#define BROWSER_MEM_GUARD_DEFAULT_MB 300
/* Staged memory governor: keep usage inside a healthy band instead of letting
 * the page run until a hard cap kills it. */
#define BROWSER_GOV_CACHE_CLEAR_DEFAULT_MB 620
#define BROWSER_GOV_SUSPEND_DEFAULT_MB 560
#define BROWSER_GOV_RESUME_DEFAULT_MB 620
#define BROWSER_GOV_FOREGROUND_GRACE_DEFAULT_MS 30000
#define BROWSER_GOV_INTERACTION_GRACE_MS 15000
#define BROWSER_GOV_POST_LOAD_GRACE_MS 60000
#define BROWSER_GOV_EDITOR_IDLE_GRACE_MS 60000
#define BROWSER_GOV_CACHE_CLEAR_INTERVAL_MS 30000
#define BROWSER_RECOVER_WINDOW_MS 60000
#define BROWSER_RECOVER_MAX_PER_WINDOW 2
/* The current Q20 profile has been exercised with a 300MB hard guard. Values
 * below that remain clamped; higher values stay available as safety knobs. */
#define BROWSER_MEM_GUARD_MIN_MB 300
#define DEBUG_LOG_BUFFER_BYTES 32768
#define TOUCH_LOG_BUFFER_BYTES 8192
#define RUNTIME_LOG_FLUSH_INTERVAL_MS 5000
#define GLIB_ACTIVITY_LOG_INTERVAL_MS 5000
#define BROWSER_MAIN_LOOP_GLIB_BUDGET_DEFAULT_MS 6
/* b43: 1024 disabled WebKit's own trims entirely — the phone dies at the
 * system level long before a footprint reading approaches 1GB. 256MB puts
 * the conservative/strict trim thresholds where the runaway actually runs
 * (readings 70-140MB), so the engine self-regulates again. */
#define BROWSER_WEBPROC_MEM_LIMIT_MB 256
#define BROWSER_MEM_GUARD_RETRIP_MS 10000
#define BROWSER_MEM_GUARD_DEBOUNCE_MS 12000
#define BROWSER_MEM_GUARD_BUSY_DEBOUNCE_MS 30000
#define BROWSER_MEM_GUARD_EMERGENCY_MB 300

#ifndef KEYCODE_RETURN
#define KEYCODE_RETURN 13
#endif
#ifndef KEYCODE_BACKSPACE
#define KEYCODE_BACKSPACE 8
#endif
#ifndef KEYCODE_ESCAPE
#define KEYCODE_ESCAPE 27
#endif
#ifndef KEYCODE_MENU_ESCAPE
#define KEYCODE_MENU_ESCAPE 27
#endif
#ifndef KEYCODE_BB_ALT_KEY
#define KEYCODE_BB_ALT_KEY 0xF0E9
#endif
#define BB10_QNX_KEYCODE_RETURN 0xF00D
#define BB10_QNX_KEYCODE_BACKSPACE 0xF008
#define WPE_KEYSYM_RETURN 0xFF0D
#define WPE_KEYSYM_BACKSPACE 0xFF08

typedef void *JSClassRef;
typedef void *JSGlobalContextRef;
typedef void *JSContextRef;
typedef void *JSStringRef;
typedef void *JSValueRef;
typedef void *JSObjectRef;

typedef JSGlobalContextRef (*JSGlobalContextCreateFn)(JSClassRef globalObjectClass);
typedef void (*JSGlobalContextReleaseFn)(JSGlobalContextRef ctx);
typedef JSStringRef (*JSStringCreateWithUTF8CStringFn)(const char *string);
typedef size_t (*JSStringGetUTF8CStringFn)(JSStringRef string, char *buffer, size_t bufferSize);
typedef void (*JSStringReleaseFn)(JSStringRef string);
typedef JSValueRef (*JSEvaluateScriptFn)(JSContextRef ctx, JSStringRef script, JSObjectRef thisObject,
        JSStringRef sourceURL, int startingLineNumber, JSValueRef *exception);
typedef JSStringRef (*JSValueToStringCopyFn)(JSContextRef ctx, JSValueRef value, JSValueRef *exception);
typedef bool (*WPELoaderInitFn)(const char *impl_library_name);
typedef const char *(*WPELoaderGetLoadedImplementationLibraryNameFn)(void);
typedef int (*WPERendererHostCreateClientFn)(void);
typedef void *(*WPERendererBackendEGLCreateFn)(int host_fd);
typedef void (*WPERendererBackendEGLDestroyFn)(void *backend);
typedef EGLNativeDisplayType (*WPERendererBackendEGLGetNativeDisplayFn)(void *backend);
typedef void *(*WPERendererBackendEGLTargetCreateFn)(int host_fd);
typedef void (*WPERendererBackendEGLTargetDestroyFn)(void *target);
typedef void (*WPERendererBackendEGLTargetInitializeFn)(void *target, void *backend, uint32_t width, uint32_t height);
typedef EGLNativeWindowType (*WPERendererBackendEGLTargetGetNativeWindowFn)(void *target);
struct wpe_view_backend;
struct wpe_view_backend_interface;
struct wpe_input_pointer_event;
struct wpe_input_axis_event;
struct wpe_input_touch_event;
typedef void *(*WPEViewBackendCreateWithBackendInterfaceFn)(const struct wpe_view_backend_interface *interface, void *data);
typedef void (*WPEViewBackendDestroyFn)(void *backend);
typedef void (*WPEViewBackendDispatchSetSizeFn)(void *backend, uint32_t width, uint32_t height);
typedef void (*WPEViewBackendDispatchSetDeviceScaleFactorFn)(void *backend, float scale_factor);
typedef void (*WPEViewBackendAddActivityStateFn)(void *backend, uint32_t flags);
typedef void (*WPEViewBackendDispatchPointerEventFn)(void *backend, struct wpe_input_pointer_event *event);
typedef void (*WPEViewBackendDispatchAxisEventFn)(void *backend, struct wpe_input_axis_event *event);
typedef void (*WPEViewBackendDispatchTouchEventFn)(void *backend, struct wpe_input_touch_event *event);
struct wpe_input_keyboard_event {
    uint32_t time;
    uint32_t key_code;
    uint32_t hardware_key_code;
    bool pressed;
    uint32_t modifiers;
};
typedef void (*WPEViewBackendDispatchKeyboardEventFn)(void *backend, struct wpe_input_keyboard_event *event);
typedef void *(*WebKitWebViewBackendNewFn)(void *wpe_backend, void *notify, void *data);
typedef void *(*WebKitWebContextNewFn)(void);
typedef void (*WebKitWebContextSetTLSErrorsPolicyFn)(void *context, int policy);
typedef void *(*WebKitWebViewNewFn)(void *backend);
typedef void *(*WebKitWebViewNewWithContextFn)(void *backend, void *context);
typedef unsigned long (*WebKitWebViewGetTypeFn)(void);
typedef void (*WebKitWebViewLoadHTMLFn)(void *view, const char *content, const char *base_uri);
typedef void (*WebKitWebViewLoadURIFn)(void *view, const char *uri);
typedef void *(*WebKitNavigationPolicyDecisionGetNavigationActionFn)(void *decision);
typedef void *(*WebKitNavigationActionGetRequestFn)(void *action);
typedef const char *(*WebKitURIRequestGetURIFn)(void *request);
typedef void (*WebKitPolicyDecisionIgnoreFn)(void *decision);
typedef const char *(*WebKitWebViewGetTitleFn)(void *view);
typedef const char *(*WebKitWebViewGetURIFn)(void *view);
typedef double (*WebKitWebViewGetEstimatedLoadProgressFn)(void *view);
typedef void (*WebKitWebViewReloadFn)(void *view);
typedef void (*WebKitWebViewSetZoomLevelFn)(void *view, double zoom_level);
typedef void (*WebKitWebViewGoBackFn)(void *view);
typedef void (*WebKitWebViewGoForwardFn)(void *view);
typedef int (*WebKitWebViewCanGoBackFn)(void *view);
typedef int (*WebKitWebViewCanGoForwardFn)(void *view);
typedef void *(*WebKitWebViewGetSettingsFn)(void *view);
typedef void *(*WebKitWebViewGetUserContentManagerFn)(void *view);
typedef void *(*WebKitUserStyleSheetNewFn)(const char *source,
        int injected_frames, int level,
        const char *const *allow_list, const char *const *block_list);
typedef void (*WebKitUserStyleSheetUnrefFn)(void *style_sheet);
typedef void (*WebKitUserContentManagerAddStyleSheetFn)(void *manager, void *style_sheet);
typedef void *(*WebKitUserScriptNewFn)(const char *source,
        int injected_frames, int injection_time,
        const char *const *allow_list, const char *const *block_list);
typedef void (*WebKitUserScriptUnrefFn)(void *script);
typedef void (*WebKitUserContentManagerAddScriptFn)(void *manager, void *script);
typedef int (*WebKitUserContentManagerRegisterScriptMessageHandlerFn)(
        void *manager, const char *name, const char *world_name);
typedef void (*GAsyncReadyCallbackCompatFn)(void *source_object, void *result, void *user_data);
typedef void *(*WebKitUserContentFilterStoreNewFn)(const char *storage_path);
typedef void (*WebKitUserContentFilterStoreLoadFn)(void *store,
        const char *identifier, void *cancellable,
        GAsyncReadyCallbackCompatFn callback, void *user_data);
typedef void *(*WebKitUserContentFilterStoreLoadFinishFn)(void *store,
        void *result, GError **error);
typedef void (*WebKitUserContentFilterStoreSaveFromFileFn)(void *store,
        const char *identifier, void *file, void *cancellable,
        GAsyncReadyCallbackCompatFn callback, void *user_data);
typedef void *(*WebKitUserContentFilterStoreSaveFromFileFinishFn)(void *store,
        void *result, GError **error);
typedef void (*WebKitUserContentManagerAddFilterFn)(void *manager, void *filter);
typedef void (*WebKitUserContentFilterUnrefFn)(void *filter);
typedef void *(*GFileNewForPathFn)(const char *path);
typedef void (*WebKitSettingsSetUserAgentFn)(void *settings, const char *user_agent);
typedef void (*WebKitSettingsSetBoolFn)(void *settings, int enabled);
typedef void (*WebKitWebContextSetCacheModelFn)(void *context, int cache_model);
typedef void (*WebKitWebContextSetPreferredLanguagesFn)(void *context,
        const char *const *languages);
typedef void (*WebKitWebContextClearCacheFn)(void *context);
typedef void *(*WebKitWebContextGetWebsiteDataManagerFn)(void *context);
typedef void (*WebKitWebsiteDataManagerClearFn)(void *manager,
        unsigned int types, long long time_span, void *cancellable,
        GAsyncReadyCallbackCompatFn callback, void *user_data);
typedef int (*WebKitWebsiteDataManagerClearFinishFn)(void *manager,
        void *result, GError **error);
typedef void (*WebKitWebContextPrefetchDNSFn)(void *context, const char *hostname);
typedef void *(*WebKitWebViewGetNetworkSessionFn)(void *view);
typedef void *(*WebKitNetworkSessionNewFn)(const char *data_directory,
        const char *cache_directory);
typedef void *(*WebKitNetworkSessionGetCookieManagerFn)(void *session);
typedef void *(*WebKitNetworkSessionGetWebsiteDataManagerFn)(void *session);
typedef void (*WebKitNetworkSessionPrefetchDNSFn)(void *session, const char *hostname);
typedef void (*WebKitCookieManagerSetPersistentStorageFn)(void *manager,
        const char *filename, int storage_type);
typedef void (*WebKitWebViewTerminateWebProcessFn)(void *view);
typedef GType (*WebKitInputMethodContextGetTypeFn)(void);
typedef void (*WebKitWebViewSetInputMethodContextFn)(void *view, void *context);
typedef void *(*WebKitInputMethodUnderlineNewFn)(unsigned int start_offset,
        unsigned int end_offset);
typedef void *(*WebKitMemoryPressureSettingsNewFn)(void);
typedef void (*WebKitMemoryPressureSettingsFreeFn)(void *settings);
typedef void (*WebKitMemoryPressureSettingsSetMemoryLimitFn)(void *settings, unsigned int memory_limit_mb);
typedef void (*WebKitMemoryPressureSettingsSetDoubleFn)(void *settings, double value);
typedef unsigned long (*WebKitWebContextGetTypeFn)(void);
typedef void *(*GObjectNewFn)(unsigned long object_type, const char *first_property_name, ...);
typedef void (*WebKitWebViewRunJavascriptFn)(void *view, const char *script, void *cancellable,
        GAsyncReadyCallbackCompatFn callback, void *user_data);
typedef void *(*WebKitWebViewRunJavascriptFinishFn)(void *view, void *result, void **error);
typedef void (*WebKitWebViewEvaluateJavascriptFn)(void *view, const char *script,
        long length, const char *world_name, const char *source_uri,
        void *cancellable, GAsyncReadyCallbackCompatFn callback, void *user_data);
typedef void *(*WebKitWebViewEvaluateJavascriptFinishFn)(void *view,
        void *result, void **error);
typedef void *(*WebKitJavascriptResultGetJSValueFn)(void *javascript_result);
typedef void (*WebKitJavascriptResultUnrefFn)(void *javascript_result);
typedef char *(*JSCValueToStringFn)(void *value);
typedef int (*JSCValueIsNumberFn)(void *value);
typedef int32_t (*JSCValueToInt32Fn)(void *value);
typedef const char * const *(*WebKitFileChooserRequestGetMimeTypesFn)(void *request);
typedef int (*WebKitFileChooserRequestGetSelectMultipleFn)(void *request);
typedef void (*WebKitFileChooserRequestSelectFilesFn)(void *request,
        const char * const *files);
typedef void (*WebKitFileChooserRequestCancelFn)(void *request);
typedef int (*GMainContextIterationFn)(void *context, int may_block);
typedef unsigned long (*GSignalConnectDataFn)(void *instance, const char *detailed_signal,
        void *c_handler, void *data, void *destroy_data, int connect_flags);
typedef void (*GFreeFn)(void *mem);

typedef struct {
    unsigned int domain;
    int code;
    char *message;
} g_error_compat_t;

typedef int (*GetEntropyFn)(void *buffer, size_t length);
typedef ssize_t (*GetRandomFn)(void *buffer, size_t length, unsigned int flags);
typedef void (*Arc4RandomBufFn)(void *buffer, size_t length);

struct wpe_view_backend_interface {
    void *(*create)(void *data, struct wpe_view_backend *backend);
    void (*destroy)(void *data);
    void (*initialize)(void *data);
    int (*get_renderer_host_fd)(void *data);
    void (*_wpe_reserved0)(void);
    void (*_wpe_reserved1)(void);
    void (*_wpe_reserved2)(void);
    void (*_wpe_reserved3)(void);
};

enum {
    WPE_VIEW_ACTIVITY_STATE_VISIBLE = 1u << 0,
    WPE_VIEW_ACTIVITY_STATE_FOCUSED = 1u << 1,
    WPE_VIEW_ACTIVITY_STATE_IN_WINDOW = 1u << 2
};

enum wpe_input_pointer_modifier {
    WPE_INPUT_POINTER_MODIFIER_BUTTON1 = 1u << 20
};

enum wpe_input_pointer_event_type {
    WPE_INPUT_POINTER_EVENT_TYPE_NULL = 0,
    WPE_INPUT_POINTER_EVENT_TYPE_MOTION,
    WPE_INPUT_POINTER_EVENT_TYPE_BUTTON
};

struct wpe_input_pointer_event {
    enum wpe_input_pointer_event_type type;
    uint32_t time;
    int x;
    int y;
    uint32_t button;
    uint32_t state;
    uint32_t modifiers;
};

enum wpe_input_axis_event_type {
    WPE_INPUT_AXIS_EVENT_TYPE_NULL = 0,
    WPE_INPUT_AXIS_EVENT_TYPE_MOTION,
    WPE_INPUT_AXIS_EVENT_TYPE_MOTION_SMOOTH,
    WPE_INPUT_AXIS_EVENT_TYPE_MASK_2D = 1u << 16
};

struct wpe_input_axis_event {
    enum wpe_input_axis_event_type type;
    uint32_t time;
    int x;
    int y;
    uint32_t axis;
    int32_t value;
    uint32_t modifiers;
};

/* b57: precise 2D axis event — WebKit interprets these deltas as PIXELS
 * instead of wheel lines (~40px per unit), so scrolling tracks the finger. */
struct wpe_input_axis_2d_event {
    struct wpe_input_axis_event base;
    double x_axis;
    double y_axis;
};

enum wpe_input_touch_event_type {
    WPE_INPUT_TOUCH_EVENT_TYPE_NULL = 0,
    WPE_INPUT_TOUCH_EVENT_TYPE_DOWN,
    WPE_INPUT_TOUCH_EVENT_TYPE_MOTION,
    WPE_INPUT_TOUCH_EVENT_TYPE_UP
};

struct wpe_input_touch_event_raw {
    enum wpe_input_touch_event_type type;
    uint32_t time;
    int id;
    int32_t x;
    int32_t y;
};

struct wpe_input_touch_event {
    const struct wpe_input_touch_event_raw *touchpoints;
    uint64_t touchpoints_length;
    enum wpe_input_touch_event_type type;
    int32_t id;
    uint32_t time;
    uint32_t modifiers;
};

typedef struct {
    JSGlobalContextCreateFn global_context_create;
    JSGlobalContextReleaseFn global_context_release;
    JSStringCreateWithUTF8CStringFn string_create;
    JSStringGetUTF8CStringFn string_get_utf8;
    JSStringReleaseFn string_release;
    JSEvaluateScriptFn evaluate_script;
    JSValueToStringCopyFn value_to_string_copy;
} jsc_api_t;

typedef enum {
    PORT_GATE_NATIVE_SCREEN = 0,
    PORT_GATE_JSC,
    PORT_GATE_WPE,
    PORT_GATE_NETWORK,
    PORT_GATE_PRODUCT
} port_gate_t;

typedef enum {
    BROWSER_MODE_FULL_JS = 0,
    BROWSER_MODE_COMPAT_JS,
    BROWSER_MODE_SAFE_JS_OFF
} browser_mode_t;

typedef enum {
    BROWSER_TOUCH_AXIS_UNDECIDED = 0,
    BROWSER_TOUCH_AXIS_VERTICAL,
    BROWSER_TOUCH_AXIS_HORIZONTAL
} browser_touch_axis_t;

/* V9 publishes the actual input transport independently of optional
 * interaction diagnostics. Only smooth-axis motion may activate the
 * compositor's scroll-first/raster-quiescence path; raw TouchEvents must
 * remain fully renderable for JS carousels such as Naver's horizontal tabs. */
typedef enum {
    BROWSER_SCROLL_TRANSPORT_NONE = 0,
    BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS = 1,
    BROWSER_SCROLL_TRANSPORT_RAW_TOUCH = 2
} browser_scroll_transport_t;

typedef struct {
    int touches;
    int moves;
    int releases;
    int keys;
    int last_x;
    int last_y;
    int last_gl_y;
    int last_touch_id;
    int last_touch_type;
    int last_pressure;
    int screen_width;
    int screen_height;
    unsigned long frames;
    bool exit_requested;
    bool jsc_smoke_ok;
    bool jsc_smoke_ran;
    bool wpe_smoke_ok;
    bool wpe_smoke_ran;
    char jsc_status[JSC_STATUS_LEN];
    char wpe_status[WPE_STATUS_LEN];
    bool browser_ready;
    bool browser_home_visible;
    bool browser_home_search_editing;
    bool browser_native_touch_captured;
    int browser_native_touch_id;
    int browser_home_pressed_slot;
    bool browser_home_press_inside;
    int browser_home_press_touch_id;
    size_t browser_home_query_cursor;
    char browser_home_query[BROWSER_HOME_QUERY_LEN];
    bool url_editing;
    bool browser_url_select_all;
    size_t browser_url_cursor;
    bool browser_top_tab_visible;
    int browser_top_tab_reveal_px;
    int browser_top_tab_target_px;
    int browser_top_tab_animation_from_px;
    long long browser_top_tab_animation_started_ms;
    long long browser_top_tab_animation_last_frame_ms;
    bool browser_touch_chrome_direction_decided;
    int browser_webview_destination_y;
    int browser_webview_destination_height;
    bool browser_webview_destination_dirty;
    long long browser_webview_destination_retry_after_ms;
    long long browser_webview_reassert_due_ms;
    int browser_webview_reassert_pass;
    int browser_profile;
    int browser_view_width;
    int browser_view_height;
    unsigned int browser_loads;
    long long browser_load_started_ms;
    bool browser_load_in_progress;
    bool browser_load_timed_out;
    int browser_load_progress_pct;
    long long browser_last_progress_refresh_ms;
    bool browser_naver_fallback_attempted;
    bool browser_auto_safe_attempted;
    bool browser_mode_configured;
    bool browser_ua_configured;
    bool browser_touch_active;
    bool browser_touch_moved;
    browser_touch_axis_t browser_touch_axis;
    int browser_touch_axis_samples;
    bool browser_horizontal_touch_dispatched;
    int browser_horizontal_touch_id;
    bool browser_horizontal_motion_pending;
    int browser_horizontal_pending_x;
    int browser_horizontal_pending_y;
    uint32_t browser_horizontal_pending_time;
    long long browser_horizontal_last_dispatch_ms;
    unsigned int browser_horizontal_moves_dispatched;
    unsigned int browser_horizontal_moves_coalesced;
    bool browser_trackpad_scroll_active;
    long long browser_trackpad_last_motion_ms;
    long long browser_trackpad_last_step_ms;
    long long browser_trackpad_last_log_ms;
    int browser_trackpad_chrome_direction;
    int browser_trackpad_chrome_accum_y;
    double browser_trackpad_fraction_y;
    double browser_trackpad_velocity_y;
    int browser_touch_last_x;
    int browser_touch_last_y;
    long long browser_touch_start_ms;
    int browser_touch_start_x;
    int browser_touch_start_y;
    int browser_touch_start_screen_x;
    int browser_touch_start_screen_y;
    int browser_scroll_pending_x;
    int browser_scroll_pending_y;
    uint32_t browser_scroll_pending_time;
    uint32_t browser_axis_last_event_time;
    int browser_scroll_dispatch_x;
    int browser_scroll_dispatch_y;
    long long browser_scroll_last_dispatch_ms;
    browser_scroll_transport_t browser_scroll_transport;
    bool browser_smooth_axis_sequence_active;
    double browser_scroll_velocity_x;
    double browser_scroll_velocity_y;
    long long browser_scroll_velocity_sample_ms;
    bool browser_scroll_kinetic_active;
    long long browser_scroll_kinetic_started_ms;
    long long browser_scroll_kinetic_last_ms;
    double browser_scroll_kinetic_x;
    double browser_scroll_kinetic_y;
    double browser_scroll_fraction_x;
    double browser_scroll_fraction_y;
    unsigned int browser_interaction_sequence;
    int browser_interaction_kind;
    bool browser_interaction_metrics_active;
    long long browser_interaction_input_down_ms;
    long long browser_interaction_first_move_ms;
    long long browser_interaction_axis_lock_ms;
    long long browser_interaction_first_dispatch_ms;
    long long browser_interaction_first_dispatch_return_ms;
    bool browser_interaction_present_expected;
    long long browser_interaction_report_due_ms;
    long long browser_scroll_settle_until_ms;
    long long browser_main_loop_last_ms;
    long long browser_interaction_max_loop_gap_ms;
    long long browser_interaction_max_glib_ms;
    long long browser_interaction_max_loop_work_ms;
    unsigned int browser_interaction_max_glib_events;
    unsigned int browser_interaction_gap_over_33ms;
    unsigned int browser_interaction_gap_over_50ms;
    unsigned int browser_interaction_gap_over_100ms;
    bool browser_touch_slot_down[2];
    int browser_touch_slot_id[2];
    int browser_touch_slot_x[2];
    int browser_touch_slot_y[2];
    bool browser_pinch_active;
    bool browser_pinch_block_until_release;
    double browser_pinch_start_distance;
    int browser_pinch_start_magnify_pct;
    double browser_pinch_anchor_buffer_x;
    double browser_pinch_anchor_buffer_y;
    long long browser_pinch_last_apply_ms;
    int browser_screen_magnify_pct;
    int browser_screen_source_x;
    int browser_screen_source_y;
    int browser_screen_source_width;
    int browser_screen_source_height;
    screen_window_t browser_web_windows[BROWSER_WEB_WINDOW_MAX];
    unsigned char browser_web_window_geometry_failures[BROWSER_WEB_WINDOW_MAX];
    int browser_web_window_count;
    bool browser_navigator_active;
    long long browser_background_entered_ms;
    long long browser_foreground_resume_grace_until_ms;
    bool browser_foreground_input_wake_pending;
    long long browser_navigator_restore_due_ms;
    int browser_navigator_restore_pass;
    bool browser_page_suspended;
    bool browser_engine_parked;
    bool browser_editor_active;
    bool browser_editor_rich;
    long long browser_editor_last_activity_ms;
    long long browser_last_keyboard_ms;
    long long browser_keyboard_priority_until_ms;
    long long browser_governor_interaction_grace_until_ms;
    long long browser_last_cache_clear_ms;
    long long browser_last_memdump_ms;
    int browser_memdump_seq;
    long long browser_drain_anchor_ms;
    long long browser_drain_anchor_free_mb;
    long long browser_drain_hold_until_ms;
    long long browser_drain_stage1_ms;
    long long browser_drain_stage1_free_mb;
    int browser_drain_stage;
    long long browser_drain_ring_ms[8];
    long long browser_drain_ring_free[8];
    int browser_drain_ring_idx;
    bool browser_drain_policy_terminate;
    bool browser_drain_policy_suspend;
    long long browser_last_load_finish_ms;
    long long browser_perf_followup_due_ms;
    unsigned browser_post_load_probes;
    long long browser_telegram_retry_due_ms;
    unsigned browser_telegram_retry_generation;
    unsigned browser_telegram_retry_fault_checks;
    unsigned browser_telegram_retry_stall_checks;
    unsigned browser_telegram_retry_worker_stall_checks;
    unsigned browser_telegram_retry_samples;
    bool browser_telegram_retry_pending;
    long long browser_telegram_retry_pending_started_ms;
    bool browser_telegram_retry_attempted;
    bool browser_telegram_cache_clear_pending;
    long long browser_telegram_cache_clear_due_ms;
    unsigned browser_telegram_cache_clear_generation;
    bool browser_telegram_recovery_pending;
    long long browser_telegram_recovery_due_ms;
    char browser_telegram_recovery_url[BROWSER_URL_LEN];
    long long browser_slack_probe_due_ms;
    unsigned browser_slack_probe_generation;
    unsigned browser_slack_probe_samples;
    bool browser_slack_probe_pending;
    long long browser_slack_probe_last_rearm_ms;
    bool browser_repaint_nudge_pending;
    long long browser_poison_last_check_ms;
    bool browser_poison_declared;
    long long browser_last_touch_ms;
    bool browser_idle_paced;
    int browser_pacing_ms;
    bool browser_idle_hidden;
    int browser_poison_prev_fails;
    long long browser_storm_window_start_ms;
    int browser_storm_window_base;
    long long browser_storm_suspend_until_ms;
    int browser_storm_count;
    long long browser_vkb_resume_ms;
    bool browser_auto_recover;
    long long browser_recover_window_start_ms;
    int browser_recover_count;
    bool browser_load_committed;
    int browser_last_web_x;
    int browser_last_web_y;
    bool browser_last_web_point_valid;
    unsigned int browser_dom_probes;
    long long browser_last_dom_probe_ms;
    long long browser_last_heartbeat_ms;
    long long browser_last_memcheck_ms;
    long long browser_last_memlog_ms;
    long long browser_last_mem_guard_trip_ms;
    long long browser_mem_guard_low_since_ms;
    long long browser_mem_guard_lowest_mb;
    long long browser_prev_free_mb;
    int browser_mem_guard_mb;
    browser_mode_t browser_mode;
    char browser_ua[BROWSER_UA_LEN];
    char browser_url[BROWSER_URL_LEN];
    char browser_committed_url[BROWSER_URL_LEN];
    char browser_status[BROWSER_STATUS_LEN];
    char browser_title[BROWSER_TITLE_LEN];
    char last_event[32];
    port_gate_t gate;
} app_state_t;

static screen_context_t g_screen_context;
static screen_session_t g_trackpad_joystick_session;
static font_t *g_font;
static font_t *g_indicator_font;
static app_state_t g_state;
/* SIGTERM is the normal shutdown mechanism used by the rooted test tools.
 * The BB10 KGSL driver does not reliably reclaim abruptly orphaned EGL
 * contexts, so never route SIGTERM through the crash handler's _exit(). */
static volatile sig_atomic_t g_graceful_termination_signal;
static FILE *g_debug_log;
static FILE *g_touch_log;
/* Master production knob. Off suppresses app/touch logs and all optional
 * page-measurement JavaScript. Crash signal records remain available. */
static bool g_app_diagnostics_enabled;
static const char *g_app_diagnostics_source = "default-off";
/* P0 benchmark path: a few RAM-only, one-shot records that remain available
 * while the much heavier production diagnostics are disabled. */
static bool g_startup_timing_enabled;
static const char *g_startup_timing_source = "default-off";
static FILE *g_startup_timing_log;
static FILE *g_slack_captcha_probe_log;
/* Preserve every Slack/reCAPTCHA probe segment within one app process. A
 * successful CAPTCHA can navigate before the Windows runner copies the RAM
 * log; truncating on that commit used to erase the only success evidence. */
static bool g_slack_captcha_probe_session_started;
static long long g_process_started_ms;
static long long g_timing_navigation_started_ms;
/* Debug-only, opt-in navigation control for unattended performance runs.
 * Commands and acknowledgements stay in RAM and contain only a sanitized
 * origin. Release builds force this setting off with the diagnostic profile. */
#if BB10_BUILD_DIAGNOSTICS
static bool g_live_benchmark_enabled;
static bool g_live_benchmark_initialized;
static bool g_live_benchmark_ack_error_reported;
static long long g_live_benchmark_last_poll_ms;
static unsigned int g_live_benchmark_last_sequence;
static unsigned int g_live_benchmark_active_sequence;
static unsigned int g_live_benchmark_active_generation;
static bool g_live_benchmark_start_observed;
static bool g_live_benchmark_replacement_allowed;
static long long g_live_benchmark_replacement_deadline_ms;
static const char *g_live_benchmark_pending_terminal_state;
static const char *g_live_benchmark_pending_terminal_reason;
static unsigned int g_live_benchmark_pending_terminal_generation;
static long long g_live_benchmark_pending_terminal_ms;
static long long g_live_benchmark_accepted_ms;
static ino_t g_live_benchmark_control_inode;
static off_t g_live_benchmark_control_size = -1;
static time_t g_live_benchmark_control_mtime;
static char g_live_benchmark_control_file[LIVE_BENCHMARK_PATH_LEN];
static char g_live_benchmark_ack_file[LIVE_BENCHMARK_PATH_LEN];
static char g_live_benchmark_requested_origin[BROWSER_URL_LEN];
static char g_live_benchmark_observed_origin[BROWSER_URL_LEN];
static const char *g_live_benchmark_profile =
    "clean-e3-baseline1000-full-v2";
#endif
/* A visible KEEP_AWAKE Screen window prevents the device display from
 * entering its normal five-minute idle timeout. Closing/backgrounding the
 * app restores system policy because the property belongs to this window. */
static bool g_keep_awake_enabled = true;
static const char *g_keep_awake_source = "default-on";
static char g_debug_log_buffer[DEBUG_LOG_BUFFER_BYTES];
static char g_touch_log_buffer[TOUCH_LOG_BUFFER_BYTES];
static bool g_debug_log_dirty;
static bool g_touch_log_dirty;
static long long g_touch_move_last_log_ms;
static long long g_runtime_log_last_flush_ms;
static int g_crash_shared_fd = -1;
static int g_crash_sandbox_fd = -1;
static const char *g_runtime_debug_log_path;
static bool g_native_overlay_dirty = true;
static int g_native_overlay_alpha = 255;
/* Keep the opaque native cover only for startup/recovery. A lightweight,
 * independent FCP probe retires it without enabling the diagnostic suite. */
static bool g_loading_cover_visible = true;
/* Once useful content has been exposed, normal navigations retain the old
 * surface until the replacement child has committed a renderable frame. */
static bool g_loading_cover_retired;
static bool g_loading_cover_failed;
static bool g_loading_surface_ready;
/* Readiness only gives the backend permission to expose the renderer. Keep
 * the native white cover until that backend acknowledges a completed frame
 * for this exact navigation generation. */
static bool g_loading_cover_retire_pending;
static unsigned int g_loading_cover_retire_navigation_generation;
static unsigned int g_loading_cover_retire_cover_generation;
static long long g_loading_cover_retire_started_ms;
static long long g_loading_cover_retire_last_repaint_ms;
static unsigned int g_loading_cover_retire_repaint_count;
static long g_loading_cover_retire_paint_signal;
static char g_loading_cover_retire_reason[48];
static bool g_loading_cover_fcp_enabled = true;
/* White-cover each main-frame transition, then expose the new document at
 * commit. A document-start white bootstrap prevents the child surface from
 * flashing black while normal page content paints progressively. */
static bool g_progressive_white_loading_enabled = true;
/* Address chrome must never wait for the site's WebProcess main thread.  The
 * app owns input and a dedicated Screen/GLES sibling child owns presentation.
 * The former native attempt drew into the application group parent, which is
 * structurally below WPE's child window and therefore could not be visible. */
static bool g_web_address_bar_enabled = false;
static long long g_address_bar_probe_due_ms;
static bool g_loading_paint_probe_pending;
static long long g_loading_cover_started_ms;
static long long g_loading_paint_last_probe_ms;
static int g_loading_paint_probe_interval_ms = 500;
static unsigned int g_loading_cover_generation;
static bool g_native_surface_check_pending = true;
static unsigned long long g_native_loop_count;
static unsigned long long g_native_overlay_swap_count;
static unsigned long long g_native_overlay_skip_count;
static long long g_native_overlay_last_stats_ms;
static long long g_native_chrome_input_started_ms;
static int g_startup_progress_pct = 8;
static GLuint g_progress_circle_texture;
static GLuint g_app_icon_texture;
static GLuint g_chrome_icon_textures[3];
static int g_app_icon_width;
static int g_app_icon_height;
static float g_app_icon_tex_x;
static float g_app_icon_tex_y;

typedef struct {
    const char *name;
    const char *url;
    float accent_r;
    float accent_g;
    float accent_b;
} native_home_site_t;

static const native_home_site_t g_native_home_sites[NATIVE_HOME_BUTTON_COUNT] = {
    { "NAVER", "https://m.naver.com/", 0.01f, 0.78f, 0.35f },
    { "Telegram", "https://web.telegram.org/k/", 0.13f, 0.62f, 0.89f },
    { "YouTube", "https://m.youtube.com/", 1.0f, 0.0f, 0.0f },
    { NULL, NULL, 0.82f, 0.84f, 0.87f },
    { NULL, NULL, 0.82f, 0.84f, 0.87f },
    { NULL, NULL, 0.82f, 0.84f, 0.87f },
    { NULL, NULL, 0.82f, 0.84f, 0.87f },
    { NULL, NULL, 0.82f, 0.84f, 0.87f }
};
static void *g_wpe_library_handle;
static void *g_wpe_core_handle;
static void *g_glib_handle;
static void *g_gobject_handle;
static GSignalConnectDataFn g_signal_connect_data_fn;
static void *g_wpe_view_backend;
static void *g_webkit_view_backend;
static void *g_webkit_context;
static void *g_webkit_view;
static void *g_chrome_wpe_view_backend;
static void *g_chrome_webkit_view_backend;
static void *g_chrome_webkit_view;
static bool g_webkit_shutdown_started;
static bool g_chrome_view_smoke_enabled = false;
static bool g_chrome_view_active;
static bool g_chrome_view_ready;
static screen_window_t g_chrome_screen_window;
static bool g_chrome_toolbar_visible;
static bool g_chrome_touch_captured;
static bool g_chrome_touch_moved;
static bool g_chrome_touch_opened_toolbar;
static int g_chrome_touch_id = -1;
static int g_chrome_touch_start_x;
static int g_chrome_touch_start_y;
static void browser_restore_chrome_window(const char *reason);
static GMainContextIterationFn g_main_context_iteration_fn;
static WebKitWebContextClearCacheFn g_webkit_web_context_clear_cache_fn;
static WebKitWebContextGetWebsiteDataManagerFn
    g_webkit_web_context_get_website_data_manager_fn;
static WebKitWebsiteDataManagerClearFn g_webkit_website_data_manager_clear_fn;
static WebKitWebsiteDataManagerClearFinishFn
    g_webkit_website_data_manager_clear_finish_fn;
static WebKitWebContextPrefetchDNSFn g_webkit_web_context_prefetch_dns_fn;
static WebKitWebContextSetPreferredLanguagesFn
    g_webkit_web_context_set_preferred_languages_fn;
static WebKitWebViewGetNetworkSessionFn
    g_webkit_web_view_get_network_session_fn;
static WebKitNetworkSessionNewFn g_webkit_network_session_new_fn;
static WebKitNetworkSessionGetCookieManagerFn
    g_webkit_network_session_get_cookie_manager_fn;
static WebKitNetworkSessionGetWebsiteDataManagerFn
    g_webkit_network_session_get_website_data_manager_fn;
static WebKitNetworkSessionPrefetchDNSFn g_webkit_network_session_prefetch_dns_fn;
static WebKitCookieManagerSetPersistentStorageFn
    g_webkit_cookie_manager_set_persistent_storage_fn;
static void *g_webkit_network_session;
static void *g_webkit_requested_network_session;
static WPEViewBackendAddActivityStateFn g_wpe_view_backend_add_activity_state_fn;
static WPEViewBackendAddActivityStateFn g_wpe_view_backend_remove_activity_state_fn;
static WPEViewBackendDispatchSetSizeFn g_wpe_view_backend_dispatch_set_size_fn;
static WPEViewBackendDispatchSetDeviceScaleFactorFn
    g_wpe_view_backend_dispatch_set_device_scale_factor_fn;
static WPEViewBackendDispatchPointerEventFn g_wpe_view_backend_dispatch_pointer_event_fn;
static WPEViewBackendDispatchAxisEventFn g_wpe_view_backend_dispatch_axis_event_fn;
static WPEViewBackendDispatchTouchEventFn g_wpe_view_backend_dispatch_touch_event_fn;
static WPEViewBackendDispatchKeyboardEventFn g_wpe_view_backend_dispatch_keyboard_event_fn;
static WebKitWebViewLoadHTMLFn g_webkit_web_view_load_html_fn;
static WebKitWebViewLoadURIFn g_webkit_web_view_load_uri_fn;
static WebKitNavigationPolicyDecisionGetNavigationActionFn
    g_webkit_navigation_policy_decision_get_navigation_action_fn;
static WebKitNavigationActionGetRequestFn g_webkit_navigation_action_get_request_fn;
static WebKitURIRequestGetURIFn g_webkit_uri_request_get_uri_fn;
static WebKitPolicyDecisionIgnoreFn g_webkit_policy_decision_ignore_fn;
static WebKitWebViewGetTitleFn g_webkit_web_view_get_title_fn;
static WebKitWebViewGetURIFn g_webkit_web_view_get_uri_fn;
static WebKitWebViewGetEstimatedLoadProgressFn
    g_webkit_web_view_get_estimated_load_progress_fn;
static WebKitWebViewReloadFn g_webkit_web_view_reload_fn;
static WebKitWebViewSetZoomLevelFn g_webkit_web_view_set_zoom_level_fn;
static WebKitWebViewGoBackFn g_webkit_web_view_go_back_fn;
static WebKitWebViewGoForwardFn g_webkit_web_view_go_forward_fn;
static WebKitWebViewCanGoBackFn g_webkit_web_view_can_go_back_fn;
static WebKitWebViewCanGoForwardFn g_webkit_web_view_can_go_forward_fn;
static WebKitWebViewGetSettingsFn g_webkit_web_view_get_settings_fn;
static WebKitWebViewGetUserContentManagerFn g_webkit_web_view_get_user_content_manager_fn;
static WebKitUserStyleSheetNewFn g_webkit_user_style_sheet_new_fn;
static WebKitUserStyleSheetUnrefFn g_webkit_user_style_sheet_unref_fn;
static WebKitUserContentManagerAddStyleSheetFn
    g_webkit_user_content_manager_add_style_sheet_fn;
static WebKitUserScriptNewFn g_webkit_user_script_new_fn;
static WebKitUserScriptUnrefFn g_webkit_user_script_unref_fn;
static WebKitUserContentManagerAddScriptFn g_webkit_user_content_manager_add_script_fn;
static WebKitUserContentManagerRegisterScriptMessageHandlerFn
    g_webkit_user_content_manager_register_script_message_handler_fn;
static WebKitUserContentFilterStoreNewFn g_webkit_user_content_filter_store_new_fn;
static WebKitUserContentFilterStoreLoadFn g_webkit_user_content_filter_store_load_fn;
static WebKitUserContentFilterStoreLoadFinishFn
    g_webkit_user_content_filter_store_load_finish_fn;
static WebKitUserContentFilterStoreSaveFromFileFn
    g_webkit_user_content_filter_store_save_from_file_fn;
static WebKitUserContentFilterStoreSaveFromFileFinishFn
    g_webkit_user_content_filter_store_save_from_file_finish_fn;
static WebKitUserContentManagerAddFilterFn g_webkit_user_content_manager_add_filter_fn;
static WebKitUserContentFilterUnrefFn g_webkit_user_content_filter_unref_fn;
static GFileNewForPathFn g_file_new_for_path_fn;
static WebKitSettingsSetUserAgentFn g_webkit_settings_set_user_agent_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_javascript_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_javascript_can_open_windows_automatically_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_webgl_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_webaudio_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_media_stream_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_mediasource_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_accelerated_2d_canvas_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_html5_database_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_html5_local_storage_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_offline_web_application_cache_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_page_cache_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_developer_extras_fn;
static WebKitSettingsSetBoolFn g_webkit_settings_set_enable_write_console_messages_to_stdout_fn;
static WebKitWebContextSetCacheModelFn g_webkit_web_context_set_cache_model_fn;
static WebKitWebViewTerminateWebProcessFn g_webkit_web_view_terminate_web_process_fn;
static WebKitInputMethodContextGetTypeFn g_webkit_input_method_context_get_type_fn;
static WebKitWebViewSetInputMethodContextFn g_webkit_web_view_set_input_method_context_fn;
static WebKitInputMethodUnderlineNewFn g_webkit_input_method_underline_new_fn;
static WebKitWebViewRunJavascriptFn g_webkit_web_view_run_javascript_fn;
static WebKitWebViewRunJavascriptFinishFn g_webkit_web_view_run_javascript_finish_fn;
static WebKitWebViewEvaluateJavascriptFn g_webkit_web_view_evaluate_javascript_fn;
static WebKitWebViewEvaluateJavascriptFinishFn
    g_webkit_web_view_evaluate_javascript_finish_fn;
static WebKitJavascriptResultGetJSValueFn g_webkit_javascript_result_get_js_value_fn;
static WebKitJavascriptResultUnrefFn g_webkit_javascript_result_unref_fn;
static JSCValueToStringFn g_jsc_value_to_string_fn;
static JSCValueIsNumberFn g_jsc_value_is_number_fn;
static JSCValueToInt32Fn g_jsc_value_to_int32_fn;
static WebKitFileChooserRequestGetMimeTypesFn
    g_webkit_file_chooser_request_get_mime_types_fn;
static WebKitFileChooserRequestGetSelectMultipleFn
    g_webkit_file_chooser_request_get_select_multiple_fn;
static WebKitFileChooserRequestSelectFilesFn
    g_webkit_file_chooser_request_select_files_fn;
static WebKitFileChooserRequestCancelFn g_webkit_file_chooser_request_cancel_fn;
static void *g_webkit_file_chooser_request;
static void *g_native_input_context;
static bool g_native_input_context_focused;
static GQuark g_native_input_context_data_quark;
static unsigned int g_input_bridge_sequence;
static GFreeFn g_g_free_fn;
static bool g_browser_dom_probe_pending;
static bool g_slack_captcha_probe_enabled;
static const char *g_slack_captcha_probe_source = "default-off";
static char *g_packaged_settings_contents;
static bool g_packaged_settings_loaded;
static bool g_browser_use_webkit_default_ua;
static char g_browser_dom_probe_reason[64];
static WPERendererHostCreateClientFn g_wpe_renderer_host_create_client_fn;

typedef struct {
    char preedit_utf8[16];
    bool preedit_enabled;
    bool preedit_started;
} bb10_native_input_context_data_t;

/* Public WebKitInputMethodContextClass layout in WebKit 2.40. The parent type
 * and all functions are still resolved from the packaged WPE DSO at runtime;
 * this compatibility view only supplies the documented virtual methods for
 * our small app-side input method subclass. */
typedef struct {
    GObjectClass parent_class;
    void (*preedit_started)(void *context);
    void (*preedit_changed)(void *context);
    void (*preedit_finished)(void *context);
    void (*committed)(void *context, const char *text);
    gboolean (*delete_surrounding)(void *context, int offset, guint n_chars);
    void (*set_enable_preedit)(void *context, gboolean enabled);
    void (*get_preedit)(void *context, gchar **text, GList **underlines,
            guint *cursor_offset);
    gboolean (*filter_key_event)(void *context, void *key_event);
    void (*notify_focus_in)(void *context);
    void (*notify_focus_out)(void *context);
    void (*notify_cursor_area)(void *context, int x, int y, int width, int height);
    void (*notify_surrounding)(void *context, const char *text, guint length,
            guint cursor_index, guint selection_index);
    void (*reset)(void *context);
    void *reserved[8];
} webkit_input_method_context_class_compat_t;

typedef struct {
    int renderer_fd;
    uint32_t width;
    uint32_t height;
} wpe_html_smoke_state_t;

static wpe_html_smoke_state_t g_wpe_html_smoke = {
    -1,
    0,
    0
};
static wpe_html_smoke_state_t g_chrome_html_smoke = {
    -1,
    CHROME_VIEW_WIDTH,
    CHROME_VIEW_HEIGHT
};

static long long now_ms(void);
static void app_log(const char *format, ...);
static void flush_runtime_logs_if_due(bool force);
static int clamp_int(int value, int minimum, int maximum);
static void slack_captcha_probe_log(const char *format, ...);
static void startup_timing_log(const char *format, ...);
static void pump_glib_main_context(const char *reason, unsigned passes);
static bool browser_interaction_priority_active(const app_state_t *state,
        long long now);
static void browser_setup_native_input_context(void);
static void browser_chrome_sync(void);

static char *crash_append_text(char *out, const char *text)
{
    while (*text) {
        *out++ = *text++;
    }
    return out;
}

static char *crash_append_hex32(char *out, uintptr_t value)
{
    static const char digits[] = "0123456789abcdef";
    int shift;

    for (shift = 28; shift >= 0; shift -= 4) {
        *out++ = digits[(value >> shift) & 0xfu];
    }
    return out;
}

static char *crash_append_dec3(char *out, unsigned value)
{
    if (value > 999) {
        value = 999;
    }
    *out++ = (char)('0' + ((value / 100) % 10));
    *out++ = (char)('0' + ((value / 10) % 10));
    *out++ = (char)('0' + (value % 10));
    return out;
}

static void crash_signal_handler(int signal_number, siginfo_t *info, void *context)
{
    if (signal_number == SIGTERM || signal_number == SIGINT) {
        char termination_line[64];
        char *termination_out = termination_line;

        g_graceful_termination_signal = signal_number;
        termination_out = crash_append_text(termination_out,
                "APP TERMINATION_SIGNAL signal=");
        termination_out = crash_append_dec3(termination_out,
                signal_number >= 0 ? (unsigned)signal_number : 0);
        *termination_out++ = '\n';
        if (g_crash_shared_fd >= 0) {
            write(g_crash_shared_fd, termination_line,
                    (size_t)(termination_out - termination_line));
        }
        if (g_crash_sandbox_fd >= 0) {
            write(g_crash_sandbox_fd, termination_line,
                    (size_t)(termination_out - termination_line));
        }
        return;
    }

    char line[768];
    char *out = line;
    uintptr_t fault_address = info ? (uintptr_t)info->si_addr : 0;
    uintptr_t pc = 0;
    uintptr_t lr = 0;
    uintptr_t sp = 0;
    uintptr_t fp7 = 0;
    uintptr_t fp11 = 0;
    unsigned code = info ? (unsigned)info->si_code : 0;
    ucontext_t *ucontext = (ucontext_t *)context;

#if defined(__ARM__)
    if (ucontext) {
        pc = ucontext->uc_mcontext.cpu.gpr[ARM_REG_PC];
        lr = ucontext->uc_mcontext.cpu.gpr[ARM_REG_LR];
        sp = ucontext->uc_mcontext.cpu.gpr[ARM_REG_SP];
        fp7 = ucontext->uc_mcontext.cpu.gpr[7];
        fp11 = ucontext->uc_mcontext.cpu.gpr[11];
    }
#endif

    out = crash_append_text(out, "APP CRASH_SIGNAL signal=");
    out = crash_append_dec3(out, signal_number >= 0 ? (unsigned)signal_number : 0);
    out = crash_append_text(out, " code=0x");
    out = crash_append_hex32(out, code);
    out = crash_append_text(out, " addr=0x");
    out = crash_append_hex32(out, fault_address);
    out = crash_append_text(out, " pc=0x");
    out = crash_append_hex32(out, pc);
    out = crash_append_text(out, " lr=0x");
    out = crash_append_hex32(out, lr);
    out = crash_append_text(out, " sp=0x");
    out = crash_append_hex32(out, sp);
    out = crash_append_text(out, " fp7=0x");
    out = crash_append_hex32(out, fp7);
    out = crash_append_text(out, " fp11=0x");
    out = crash_append_hex32(out, fp11);
    if (sp && !(sp & (sizeof(uintptr_t) - 1))) {
        const volatile uintptr_t *stack_words = (const volatile uintptr_t *)sp;
        unsigned i;

        out = crash_append_text(out, " stack=");
        for (i = 0; i < 48; ++i) {
            if (i) {
                *out++ = ',';
            }
            out = crash_append_hex32(out, stack_words[i]);
        }
    }
    *out++ = '\n';

    if (g_crash_shared_fd >= 0) {
        write(g_crash_shared_fd, line, (size_t)(out - line));
    }
    if (g_crash_sandbox_fd >= 0) {
        write(g_crash_sandbox_fd, line, (size_t)(out - line));
    }

    /* b77: only async-signal-safe write calls here. The old handler opened
     * files, formatted timestamps, and copied 64KB tails with lseek/read. */
    _exit(128 + signal_number);
}

static void install_crash_signal_handlers(void)
{
    static const int fatal_signals[] = {
        SIGABRT, SIGBUS, SIGFPE, SIGHUP, SIGILL,
        SIGQUIT, SIGSEGV, SIGTRAP
    };
    struct sigaction action;
    size_t i;

    memset(&action, 0, sizeof(action));
    sigemptyset(&action.sa_mask);
    action.sa_sigaction = crash_signal_handler;
    action.sa_flags = SA_SIGINFO | SA_RESETHAND;

    for (i = 0; i < sizeof(fatal_signals) / sizeof(fatal_signals[0]); ++i) {
        sigaction(fatal_signals[i], &action, NULL);
    }

    /* A second TERM may arrive while the bounded WebKit quiesce is running.
     * Do not reset these handlers after the first request or that second
     * signal would bypass EGL teardown. */
    action.sa_flags = SA_SIGINFO;
    sigaction(SIGINT, &action, NULL);
    sigaction(SIGTERM, &action, NULL);
}

/* b132: four launch-time aborts (raise(SIGTRAP) out of _g_log_abort, all in
 * the Release flavor) left no message anywhere - g_error() prints only to
 * stderr and aborts before any buffered log flush, and Release did not even
 * redirect stderr. Mirror every GLib warning-or-worse into the always-open
 * crash sinks so the next abort names its call site. This is not signal
 * context: the structured writer runs before _g_log_abort raises. */
static GLogWriterOutput app_glib_log_writer(GLogLevelFlags log_level,
        const GLogField *fields, gsize n_fields, gpointer user_data)
{
    (void)user_data;

    if (log_level & (G_LOG_LEVEL_ERROR | G_LOG_LEVEL_CRITICAL |
                G_LOG_LEVEL_WARNING)) {
        /* Unbounded warning mirroring could turn a warning storm into flash
         * wear; fatals must never be dropped. Races on the budget between
         * logging threads only cost a few extra lines. */
        static int warning_budget = 32;
        bool fatal = (log_level &
                (G_LOG_LEVEL_ERROR | G_LOG_FLAG_FATAL)) != 0;
        bool warning_only = (log_level & G_LOG_LEVEL_WARNING) != 0 &&
                (log_level &
                        (G_LOG_LEVEL_ERROR | G_LOG_LEVEL_CRITICAL)) == 0;
        const char *message = NULL;
        const char *domain = NULL;
        int message_len = 0;
        int domain_len = 0;
        gsize i;

        for (i = 0; i < n_fields; ++i) {
            const char *value = (const char *)fields[i].value;

            if (!value) {
                continue;
            }
            if (strcmp(fields[i].key, "MESSAGE") == 0) {
                message = value;
                message_len = fields[i].length < 0 ? (int)strlen(value)
                        : (int)fields[i].length;
            } else if (strcmp(fields[i].key, "GLIB_DOMAIN") == 0) {
                domain = value;
                domain_len = fields[i].length < 0 ? (int)strlen(value)
                        : (int)fields[i].length;
            }
        }
        if (!message) {
            message = "-";
            message_len = 1;
        }
        if (!domain) {
            domain = "-";
            domain_len = 1;
        }
        if (message_len > 380) {
            message_len = 380;
        }
        if (domain_len > 64) {
            domain_len = 64;
        }
        if (!warning_only || warning_budget-- > 0) {
            char line[512];
            int len = snprintf(line, sizeof(line),
                    "APP GLIB_%s domain=%.*s message=%.*s\n",
                    fatal ? "FATAL" :
                    (log_level & G_LOG_LEVEL_CRITICAL) ? "CRITICAL" :
                    "WARNING",
                    domain_len, domain, message_len, message);

            if (len > 0) {
                if (len > (int)sizeof(line) - 1) {
                    len = (int)sizeof(line) - 1;
                }
                if (g_crash_shared_fd >= 0) {
                    write(g_crash_shared_fd, line, (size_t)len);
                    if (fatal) {
                        fsync(g_crash_shared_fd);
                    }
                }
                if (g_crash_sandbox_fd >= 0) {
                    write(g_crash_sandbox_fd, line, (size_t)len);
                    if (fatal) {
                        fsync(g_crash_sandbox_fd);
                    }
                }
            }
            if (g_app_diagnostics_enabled && !fatal) {
                app_log("GLIB_LOG level=0x%x domain=%.*s message=%.*s",
                        (unsigned)log_level, domain_len, domain,
                        message_len, message);
            }
        }
    }
    return g_log_writer_default(log_level, fields, n_fields, user_data);
}

static long long now_ms(void)
{
    struct timespec ts;

    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        return 0;
    }

    return ((long long)ts.tv_sec * 1000LL) + ((long long)ts.tv_nsec / 1000000LL);
}

static bool consume_graceful_termination(const char *stage)
{
    sig_atomic_t signal_number = g_graceful_termination_signal;

    if (!signal_number) {
        return false;
    }
    g_graceful_termination_signal = 0;
    g_state.exit_requested = true;
    app_log("GATE0_GRACEFUL_TERMINATION signal=%d stage=%s",
            (int)signal_number, stage ? stage : "unknown");
    flush_runtime_logs_if_due(true);
    return true;
}

static void startup_timing_log(const char *format, ...)
{
    va_list args;
    long long now;

    if (!g_startup_timing_enabled || !g_startup_timing_log || !format) {
        return;
    }
    now = now_ms();
    fprintf(g_startup_timing_log, "t_ms=%lld process_ms=%lld ", now,
            g_process_started_ms > 0 ? now - g_process_started_ms : -1);
    va_start(args, format);
    vfprintf(g_startup_timing_log, format, args);
    va_end(args);
    fputc('\n', g_startup_timing_log);
    /* /dev/shmem is RAM-backed. Flush each sparse record so a remote runner
     * can collect a completed navigation without enabling persistent logs. */
    fflush(g_startup_timing_log);
}

static int mkdir_if_needed(const char *path)
{
    if (mkdir(path, 0777) == 0 || errno == EEXIST) {
        return 0;
    }

    return -1;
}

static bool format_buffer(char *buffer, size_t buffer_size,
        const char *format, ...)
{
    va_list args;
    int written;

    if (!buffer || buffer_size == 0 || !format) {
        return false;
    }
    va_start(args, format);
    written = vsnprintf(buffer, buffer_size, format, args);
    va_end(args);
    if (written < 0 || (size_t)written >= buffer_size) {
        buffer[0] = '\0';
        return false;
    }
    return true;
}

static int copy_file_contents(const char *source_path, const char *dest_path)
{
    char buffer[4096];
    int in_fd;
    int out_fd;
    ssize_t bytes_read;

    in_fd = open(source_path, O_RDONLY);
    if (in_fd < 0) {
        return -1;
    }

    out_fd = open(dest_path, O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (out_fd < 0) {
        int saved_errno = errno;
        close(in_fd);
        errno = saved_errno;
        return -1;
    }

    while ((bytes_read = read(in_fd, buffer, sizeof(buffer))) > 0) {
        ssize_t written = 0;
        while (written < bytes_read) {
            ssize_t rc = write(out_fd, buffer + written, (size_t)(bytes_read - written));
            if (rc < 0) {
                int saved_errno = errno;
                close(out_fd);
                close(in_fd);
                errno = saved_errno;
                return -1;
            }
            written += rc;
        }
    }

    if (bytes_read < 0) {
        int saved_errno = errno;
        close(out_fd);
        close(in_fd);
        errno = saved_errno;
        return -1;
    }

    close(out_fd);
    close(in_fd);
    return 0;
}

static void trim_ascii_text(char *text)
{
    char *start = text;
    char *end;

    if (!text) {
        return;
    }

    while (*start == ' ' || *start == '\t' || *start == '\r' || *start == '\n') {
        start++;
    }

    if (start != text) {
        memmove(text, start, strlen(start) + 1);
    }

    end = text + strlen(text);
    while (end > text && (end[-1] == ' ' || end[-1] == '\t' ||
                end[-1] == '\r' || end[-1] == '\n')) {
        end--;
    }
    *end = '\0';
}

static bool read_text_file_trimmed(const char *path, char *output, size_t output_size)
{
    ssize_t bytes_read;
    int fd;

    if (!path || !output || output_size == 0) {
        return false;
    }

    output[0] = '\0';
    fd = open(path, O_RDONLY);
    if (fd < 0) {
        return false;
    }

    bytes_read = read(fd, output, output_size - 1);
    close(fd);
    if (bytes_read <= 0) {
        output[0] = '\0';
        return false;
    }

    output[bytes_read] = '\0';
    trim_ascii_text(output);
    return output[0] != '\0';
}

static char *read_text_file_allocated(const char *path, size_t max_bytes,
        size_t *length_out)
{
    char *buffer;
    size_t total = 0;
    ssize_t bytes_read;
    int fd;

    if (length_out) {
        *length_out = 0;
    }
    if (!path || max_bytes == 0) {
        return NULL;
    }
    fd = open(path, O_RDONLY);
    if (fd < 0) {
        return NULL;
    }
    buffer = (char *)malloc(max_bytes + 1);
    if (!buffer) {
        close(fd);
        return NULL;
    }
    while (total < max_bytes) {
        bytes_read = read(fd, buffer + total, max_bytes - total);
        if (bytes_read < 0) {
            free(buffer);
            close(fd);
            return NULL;
        }
        if (bytes_read == 0) {
            break;
        }
        total += (size_t)bytes_read;
    }
    close(fd);
    if (total == 0 || total == max_bytes) {
        free(buffer);
        errno = total == max_bytes ? EFBIG : EINVAL;
        return NULL;
    }
    buffer[total] = '\0';
    if (length_out) {
        *length_out = total;
    }
    return buffer;
}

/* Keep optional compatibility code in the packaged source while removing
 * inactive sections before WebKit parses the document-start user script.
 * The integration asset is injected into every new document, so stripping a
 * dormant multi-kilobyte feature is materially cheaper than a runtime guard
 * inside JavaScript: a guard still makes JSC parse the whole function body. */
static size_t strip_script_section(char *script, const char *begin_marker,
        const char *end_marker)
{
    char *begin;
    char *end;
    size_t removed;

    if (!script || !begin_marker || !end_marker)
        return 0;
    begin = strstr(script, begin_marker);
    if (!begin)
        return 0;
    end = strstr(begin, end_marker);
    if (!end || end <= begin)
        return 0;
    removed = (size_t)(end - begin);
    memmove(begin, end, strlen(end) + 1);
    return removed;
}

typedef struct {
    bool initialized;
    bool present;
    char path[256];
    char *contents;
    time_t mtime;
    time_t ctime;
    off_t size;
    ino_t inode;
} consolidated_settings_t;

static consolidated_settings_t g_consolidated_settings;

static void clear_consolidated_settings(void)
{
    free(g_consolidated_settings.contents);
    memset(&g_consolidated_settings, 0, sizeof(g_consolidated_settings));
}

static void refresh_consolidated_settings(void)
{
    const char *selected_path = NULL;
    struct stat metadata;
    char *contents;

    if (stat(SHARED_SETTINGS_FILE, &metadata) == 0 && S_ISREG(metadata.st_mode))
        selected_path = SHARED_SETTINGS_FILE;
    else if (stat(SANDBOX_SETTINGS_FILE, &metadata) == 0 && S_ISREG(metadata.st_mode))
        selected_path = SANDBOX_SETTINGS_FILE;

    if (!selected_path) {
        if (!g_consolidated_settings.initialized || g_consolidated_settings.present) {
            clear_consolidated_settings();
            g_consolidated_settings.initialized = true;
        }
        return;
    }

    if (g_consolidated_settings.initialized &&
            g_consolidated_settings.present &&
            strcmp(g_consolidated_settings.path, selected_path) == 0 &&
            g_consolidated_settings.mtime == metadata.st_mtime &&
            g_consolidated_settings.ctime == metadata.st_ctime &&
            g_consolidated_settings.size == metadata.st_size &&
            g_consolidated_settings.inode == metadata.st_ino)
        return;

    contents = read_text_file_allocated(selected_path, SETTINGS_MAX_BYTES, NULL);
    clear_consolidated_settings();
    g_consolidated_settings.initialized = true;
    g_consolidated_settings.present = true;
    g_consolidated_settings.mtime = metadata.st_mtime;
    g_consolidated_settings.ctime = metadata.st_ctime;
    g_consolidated_settings.size = metadata.st_size;
    g_consolidated_settings.inode = metadata.st_ino;
    snprintf(g_consolidated_settings.path,
            sizeof(g_consolidated_settings.path), "%s", selected_path);
    g_consolidated_settings.contents = contents;
}

static bool config_key_from_path(const char *path, char *key, size_t key_size)
{
    const char *base;
    size_t length;
    size_t index;

    if (!path || !key || key_size == 0)
        return false;
    base = strrchr(path, '/');
    base = base ? base + 1 : path;
    length = strlen(base);
    if (length > 4 && strcmp(base + length - 4, ".txt") == 0)
        length -= 4;
    if (length == 0 || length >= key_size)
        return false;
    for (index = 0; index < length; index++) {
        unsigned char character = (unsigned char)base[index];
        if (!isalnum(character) && character != '-' && character != '_' &&
                character != '.')
            return false;
    }
    memcpy(key, base, length);
    key[length] = '\0';
    return true;
}

static bool settings_contents_lookup(const char *contents, const char *key,
        char *output, size_t output_size)
{
    const char *cursor;
    size_t key_length;
    bool found = false;

    if (!contents || !key || !output || output_size == 0)
        return false;

    key_length = strlen(key);
    cursor = contents;
    output[0] = '\0';
    while (*cursor) {
        const char *line_end = strchr(cursor, '\n');
        const char *line_limit = line_end ? line_end : cursor + strlen(cursor);
        const char *line_start = cursor;
        const char *separator;
        const char *key_end;
        const char *value_start;
        const char *value_end;
        size_t value_length;

        while (line_start < line_limit &&
                (*line_start == ' ' || *line_start == '\t' ||
                 *line_start == '\r'))
            line_start++;
        if (line_start == line_limit || *line_start == '#' ||
                *line_start == ';')
            goto next_line;

        separator = memchr(line_start, '=', (size_t)(line_limit - line_start));
        if (!separator)
            goto next_line;
        key_end = separator;
        while (key_end > line_start &&
                (key_end[-1] == ' ' || key_end[-1] == '\t' ||
                 key_end[-1] == '\r'))
            key_end--;
        if ((size_t)(key_end - line_start) != key_length ||
                memcmp(line_start, key, key_length) != 0)
            goto next_line;

        value_start = separator + 1;
        while (value_start < line_limit &&
                (*value_start == ' ' || *value_start == '\t' ||
                 *value_start == '\r'))
            value_start++;
        value_end = line_limit;
        while (value_end > value_start &&
                (value_end[-1] == ' ' || value_end[-1] == '\t' ||
                 value_end[-1] == '\r'))
            value_end--;
        value_length = (size_t)(value_end - value_start);
        if (!value_length)
            goto next_line;
        if (value_length >= output_size) {
            output[0] = '\0';
            errno = EOVERFLOW;
            return false;
        }
        memcpy(output, value_start, value_length);
        output[value_length] = '\0';
        found = true;

next_line:
        if (!line_end)
            break;
        cursor = line_end + 1;
    }
    if (!found)
        output[0] = '\0';
    return found;
}

static bool consolidated_settings_lookup(const char *key,
        char *output, size_t output_size)
{
    return settings_contents_lookup(g_consolidated_settings.contents, key,
            output, output_size);
}

/* The shared consolidated file is an override layer, not a replacement for
 * every packaged default. Load the immutable BAR copy once and use it only
 * when neither the shared consolidated key nor its legacy per-key file is
 * present. This preserves existing user overrides while making newly added
 * app-only knobs effective after an upgrade. */
static bool packaged_settings_lookup(const char *key,
        char *output, size_t output_size)
{
    if (!g_packaged_settings_loaded) {
        g_packaged_settings_loaded = true;
        g_packaged_settings_contents = read_text_file_allocated(
                SANDBOX_SETTINGS_FILE, SETTINGS_MAX_BYTES, NULL);
    }
    return settings_contents_lookup(g_packaged_settings_contents, key,
            output, output_size);
}

/* Release owns the quiet policy so a shared settings.conf left behind by a
 * Debug experiment cannot enable production diagnostics. Debug contains the
 * diagnostic code, but follows the ordinary config precedence and therefore
 * stays quiet unless a test explicitly opts in. Standalone experiments such
 * as gl-repro, nettle-benchmark and startup-smoke are intentionally outside
 * this list because they replace or delay normal browsing. */
static bool build_diagnostic_profile_lookup(const char *key,
        char *output, size_t output_size, const char **source_path)
{
    static const char *const diagnostic_keys[] = {
        "app-diagnostics",
        "diagnostic-trace",
        /* Full DOM serialization and outerHTML dumping are intentionally not
         * implied by the Debug flavor.  They can block the WebProcess main
         * thread for hundreds of milliseconds and therefore invalidate an
         * input-latency run.  Keep the explicit dom-probe knob available. */
        "interaction-metrics",
        "jsc-compile-report",
        "keyboard-metrics",
        "live-benchmark-control",
        "memory-pressure-trace",
        "mimalloc-collect",
        "network-trace",
        "performance-probe",
        "sampling-profiler",
        "slack-captcha-probe",
        "startup-timing",
        "webcore-phase-telemetry",
        "webkit-ipc-trace"
    };
    size_t i;

    if (!key || !key[0] || !output || output_size == 0)
        return false;
    if (BB10_BUILD_DIAGNOSTICS)
        return false;
    for (i = 0; i < sizeof(diagnostic_keys) / sizeof(diagnostic_keys[0]); ++i) {
        if (strcmp(key, diagnostic_keys[i]) != 0)
            continue;
        snprintf(output, output_size, "off");
        if (source_path)
            *source_path = "build-release-quiet";
        return true;
    }
    return false;
}

static bool read_config_text(const char *shared_path,
        const char *sandbox_path,
        char *output,
        size_t output_size,
        const char **source_path)
{
    char key[96];
    int shared_errno;

    if (source_path) {
        *source_path = NULL;
    }
    key[0] = '\0';

    config_key_from_path(shared_path ? shared_path : sandbox_path,
            key, sizeof(key));
    if (build_diagnostic_profile_lookup(key, output, output_size, source_path))
        return true;

    refresh_consolidated_settings();
    if (g_consolidated_settings.present) {
        if (key[0] && consolidated_settings_lookup(key, output, output_size)) {
            if (source_path)
                *source_path = g_consolidated_settings.path;
            return true;
        }

        /* If the selected consolidated layer is the shared file, preserve the
         * documented per-key precedence before falling back to the BAR. */
        if (strcmp(g_consolidated_settings.path, SHARED_SETTINGS_FILE) == 0) {
            if (read_text_file_trimmed(shared_path, output, output_size)) {
                if (source_path)
                    *source_path = shared_path;
                return true;
            }
            if (key[0] && packaged_settings_lookup(key, output, output_size)) {
                if (source_path)
                    *source_path = SANDBOX_SETTINGS_FILE;
                return true;
            }
            if (read_text_file_trimmed(sandbox_path, output, output_size)) {
                if (source_path)
                    *source_path = sandbox_path;
                return true;
            }
        }
        errno = ENOENT;
        return false;
    }

    if (read_text_file_trimmed(shared_path, output, output_size)) {
        if (source_path) {
            *source_path = shared_path;
        }
        return true;
    }

    shared_errno = errno;
    if (read_text_file_trimmed(sandbox_path, output, output_size)) {
        if (source_path) {
            *source_path = sandbox_path;
        }
        return true;
    }

    errno = shared_errno;
    return false;
}

static bool path_is_directory(const char *path)
{
    struct stat metadata;

    return path && stat(path, &metadata) == 0 && S_ISDIR(metadata.st_mode);
}

static bool small_file_contains_ascii(const char *path, const char *needle)
{
    unsigned char buffer[1024];
    size_t needle_length;
    ssize_t bytes_read;
    int fd;
    size_t offset;

    if (!path || !needle || !needle[0])
        return false;
    needle_length = strlen(needle);
    if (needle_length > sizeof(buffer))
        return false;
    fd = open(path, O_RDONLY);
    if (fd < 0)
        return false;
    bytes_read = read(fd, buffer, sizeof(buffer));
    close(fd);
    if (bytes_read < 0 || (size_t)bytes_read < needle_length)
        return false;
    for (offset = 0; offset + needle_length <= (size_t)bytes_read; ++offset) {
        if (memcmp(buffer + offset, needle, needle_length) == 0)
            return true;
    }
    return false;
}

/* Telegram K still probes its version-7 `tweb` database before mounting the
 * authentication UI. On WPE 2.44/QNX an already-migrated legacy database can
 * leave that open request pending forever; Telegram's own 10-second watchdog
 * then reads a not-yet-initialized transaction binding and aborts startup.
 *
 * The current schema lives in tweb-common and tweb-account-N. Preserve those
 * databases and quarantine only the legacy directory, atomically, before any
 * WebKit process exists. Require both current account-1 and common databases
 * in auto mode so an old-only profile is never discarded before migration.
 * The quarantined directory remains in the app sandbox for manual rollback.
 */
static bool browser_quarantine_telegram_legacy_indexeddb(void)
{
    static const char *const legacy_hash =
        "A9F83BAB68FDC2194B23C9BF49B1C797A09206692804B85FF7A5BA4E37FF830F";
    static const char *const common_hash =
        "2F74BB00C3C886B88DF60A54C4554BAA6E6492F9508E7456881FAE37E3A0A680";
    static const char *const account1_hash =
        "C924EDC537904525A14A8753A73555BE18AFF12E81CA8E8D58ADC14A25C317F8";
    const char *home = getenv("HOME");
    const char *configured_source = NULL;
    const char *source = "default-auto";
    char mode[24];
    char storage_root[1024];
    char client_path[1024];
    char origin_dir[1024];
    char origin_file[1024];
    char indexeddb_dir[1024];
    char legacy_path[1024];
    char common_path[1024];
    char account1_path[1024];
    char quarantine_dir[1024];
    char quarantine_path[1024];
    DIR *clients = NULL;
    struct dirent *client_entry;
    bool force = false;
    bool used_app_root_home_layout = false;
    bool quarantined = false;

    snprintf(mode, sizeof(mode), "auto");
    if (!read_config_text(LOG_DIR "/telegram-legacy-idb-cleanup.txt",
                "data/telegram-legacy-idb-cleanup.txt",
                mode, sizeof(mode), &configured_source) || !mode[0]) {
        snprintf(mode, sizeof(mode), "auto");
    } else {
        source = configured_source ? configured_source : "config";
    }
    if (strcasecmp(mode, "off") == 0 || !strcmp(mode, "0") ||
            strcasecmp(mode, "disabled") == 0) {
        app_log("GATE5_TELEGRAM_IDB_LEGACY action=disabled source=%s",
                source);
        return false;
    }
    if (strcasecmp(mode, "force") == 0)
        force = true;
    else if (strcasecmp(mode, "auto") != 0 &&
            strcasecmp(mode, "on") != 0 && strcmp(mode, "1") != 0) {
        app_log("GATE5_TELEGRAM_IDB_LEGACY invalid=%s fallback=auto source=%s",
                mode, source);
        snprintf(mode, sizeof(mode), "auto");
    }
    if (!home || !home[0] ||
            !format_buffer(storage_root, sizeof(storage_root),
                "%s/.local/share/wpe/storage", home)) {
        app_log("GATE5_TELEGRAM_IDB_LEGACY action=skip reason=home-or-path source=%s",
                source);
        return false;
    }
    clients = opendir(storage_root);
    /* BB10 Navigator sets HOME to the package data directory. Keep a fallback
     * for launchers that instead expose the package appdata root, but never
     * assume that an extra /data component is always required. */
    if (!clients && format_buffer(storage_root, sizeof(storage_root),
                "%s/data/.local/share/wpe/storage", home)) {
        clients = opendir(storage_root);
        used_app_root_home_layout = clients != NULL;
    }
    if (!clients) {
        app_log("GATE5_TELEGRAM_IDB_LEGACY action=skip reason=storage-missing path=%s errno=%d",
                storage_root, errno);
        return false;
    }
    app_log("GATE5_TELEGRAM_IDB_LEGACY action=scan path=%s home_layout=%s source=%s",
            storage_root,
            used_app_root_home_layout ? "appdata-root" : "data-root",
            source);
    while ((client_entry = readdir(clients)) != NULL) {
        DIR *origins;
        struct dirent *origin_entry;

        if (!strcmp(client_entry->d_name, ".") ||
                !strcmp(client_entry->d_name, ".."))
            continue;
        if (!format_buffer(client_path, sizeof(client_path), "%s/%s",
                    storage_root, client_entry->d_name) ||
                !path_is_directory(client_path))
            continue;
        origins = opendir(client_path);
        if (!origins)
            continue;
        while ((origin_entry = readdir(origins)) != NULL) {
            bool has_current_schema;

            if (!strcmp(origin_entry->d_name, ".") ||
                    !strcmp(origin_entry->d_name, ".."))
                continue;
            if (!format_buffer(origin_dir, sizeof(origin_dir), "%s/%s",
                        client_path, origin_entry->d_name) ||
                    !path_is_directory(origin_dir) ||
                    !format_buffer(origin_file, sizeof(origin_file),
                        "%s/origin", origin_dir) ||
                    !small_file_contains_ascii(origin_file,
                        "web.telegram.org") ||
                    !format_buffer(indexeddb_dir, sizeof(indexeddb_dir),
                        "%s/IndexedDB", origin_dir) ||
                    !format_buffer(legacy_path, sizeof(legacy_path), "%s/%s",
                        indexeddb_dir, legacy_hash) ||
                    !path_is_directory(legacy_path))
                continue;
            if (!format_buffer(common_path, sizeof(common_path), "%s/%s",
                        indexeddb_dir, common_hash) ||
                    !format_buffer(account1_path, sizeof(account1_path), "%s/%s",
                        indexeddb_dir, account1_hash))
                continue;
            has_current_schema = path_is_directory(common_path) &&
                path_is_directory(account1_path);
            if (!has_current_schema && !force) {
                app_log("GATE5_TELEGRAM_IDB_LEGACY action=preserve reason=current-schema-incomplete origin=%s source=%s",
                        origin_dir, source);
                continue;
            }
            if (!format_buffer(quarantine_dir, sizeof(quarantine_dir),
                        "%s/LegacyIndexedDBQuarantine", origin_dir) ||
                    (mkdir(quarantine_dir, 0777) != 0 && errno != EEXIST) ||
                    !format_buffer(quarantine_path, sizeof(quarantine_path),
                        "%s/tweb-%s-%lld-%ld", quarantine_dir, legacy_hash,
                        (long long)time(NULL), (long)getpid())) {
                app_log("GATE5_TELEGRAM_IDB_LEGACY action=error stage=quarantine-path origin=%s errno=%d",
                        origin_dir, errno);
                continue;
            }
            if (rename(legacy_path, quarantine_path) == 0) {
                sync();
                quarantined = true;
                app_log("GATE5_TELEGRAM_IDB_LEGACY action=quarantined current_schema=%d source=%s from=%s to=%s",
                        has_current_schema ? 1 : 0, source,
                        legacy_path, quarantine_path);
            } else {
                app_log("GATE5_TELEGRAM_IDB_LEGACY action=error stage=rename errno=%d from=%s to=%s",
                        errno, legacy_path, quarantine_path);
            }
        }
        closedir(origins);
    }
    closedir(clients);
    if (!quarantined)
        app_log("GATE5_TELEGRAM_IDB_LEGACY action=none source=%s", source);
    return quarantined;
}

/* b80: frame pacing is cross-process control traffic, not durable user data.
 * Keep it in QNX shared RAM so WebProcess polling never reaches devb-sdmmc. */
static bool write_wpe_pacing_file(int target_ms, const char *reason)
{
    FILE *file;

    if (!g_wpe_pacing_file[0]) {
        app_log("GATE9_PACING_RAM_WRITE_FAIL reason=%s target_ms=%d error=path-unset",
                reason ? reason : "unknown", target_ms);
        return false;
    }

    file = fopen(g_wpe_pacing_file, "w");
    if (!file) {
        app_log("GATE9_PACING_RAM_WRITE_FAIL reason=%s target_ms=%d path=%s errno=%d %s",
                reason ? reason : "unknown", target_ms, g_wpe_pacing_file,
                errno, strerror(errno));
        return false;
    }
    fprintf(file, "%d\n", target_ms);
    fclose(file);
    app_log("GATE9_PACING_RAM_WRITE reason=%s target_ms=%d path=%s",
            reason ? reason : "unknown", target_ms, g_wpe_pacing_file);
    return true;
}

static void log_line(FILE *file, const char *tag, const char *format, va_list args)
{
    if (!file) {
        return;
    }

    fprintf(file, "[%lld] %s ", now_ms(), tag);
    vfprintf(file, format, args);
    fputc('\n', file);
    if (file == g_debug_log) {
        g_debug_log_dirty = true;
    } else if (file == g_touch_log) {
        g_touch_log_dirty = true;
    }
    /* b77: never fsync per log line. The b76 death produced 2,516 io-blk
     * lseek errors from the browser PID, drove devb-sdmmc to 32.73% CPU,
     * then trapped the kernel in vm_pageio. Full buffering plus a five-second
     * fflush ceiling keeps evidence without forcing each diagnostic line
     * through the flash/page-I/O path. */
}

static void flush_runtime_logs_if_due(bool force)
{
    long long now = now_ms();

    if (!force && g_runtime_log_last_flush_ms > 0 &&
            now - g_runtime_log_last_flush_ms < RUNTIME_LOG_FLUSH_INTERVAL_MS) {
        return;
    }
    if (g_debug_log && g_debug_log_dirty) {
        fflush(g_debug_log);
        g_debug_log_dirty = false;
    }
    if (g_touch_log && g_touch_log_dirty) {
        fflush(g_touch_log);
        g_touch_log_dirty = false;
    }
    g_runtime_log_last_flush_ms = now;
}

/* On QNX, stat("/proc") reports system free memory in st_size. */
static long long device_free_memory_mb(void)
{
    struct stat st;

    if (stat("/proc", &st) != 0) {
        return -1;
    }

    return (long long)st.st_size / (1024LL * 1024LL);
}

static void app_log(const char *format, ...)
{
    va_list args;
    va_list shared_args;
    va_list stderr_args;

    if (!g_app_diagnostics_enabled) {
        return;
    }
    va_start(args, format);
    va_copy(shared_args, args);
    va_copy(stderr_args, args);
    /* b77: the shared file is the one canonical runtime log. The previous
     * sandbox mirror doubled all flash writes; crash handling still copies
     * a fixed signal record into the sandbox only when it is needed. */
    log_line(g_debug_log, "APP", format, shared_args);
    if (!g_debug_log) {
        fprintf(stderr, "APP: ");
        vfprintf(stderr, format, stderr_args);
        fputc('\n', stderr);
    }
    va_end(stderr_args);
    va_end(shared_args);
    va_end(args);
}

static void touch_log(const char *format, ...)
{
    va_list args;

    if (!g_app_diagnostics_enabled) {
        return;
    }
    va_start(args, format);
    log_line(g_touch_log, "TOUCH", format, args);
    va_end(args);
}

static void reset_wpe_child_logs(void)
{
    /* b78: child logs may live in g_child_log_dir (default /dev/shmem) or,
     * historically, on flash - the live names must be cleared so stale
     * sessions never confuse the poisoned/storm detectors. b132: rotate
     * instead of unlink so a child that died before the previous run
     * crashed still has its last words available post-mortem. */
    static const char *const names[] = {
        "wpe-child-0-9.stdout.log",
        "wpe-child-0-9.stderr.log",
        "wpe-child-1-12.stdout.log",
        "wpe-child-1-12.stderr.log",
        NULL
    };
    const char *const *name;
    char path[256];
    char previous[280];

    for (name = names; *name; ++name) {
        snprintf(path, sizeof(path), "%s/%s", g_child_log_dir, *name);
        snprintf(previous, sizeof(previous), "%s.previous", path);
        if (rename(path, previous) == 0) {
            app_log("wpe child log rotated path=%s", path);
        }
        snprintf(path, sizeof(path), SANDBOX_LOG_DIR "/%s", *name);
        snprintf(previous, sizeof(previous), "%s.previous", path);
        if (rename(path, previous) == 0) {
            app_log("wpe child log rotated path=%s", path);
        }
    }
}

/*
 * Navigator may launch a rooted application with one or more standard
 * descriptors closed.  WebKit's GLib child-process launcher expects 0, 1 and
 * 2 to be valid; otherwise the first NetworkProcess spawn fails with EBADF.
 * Fill only missing descriptors with /dev/null before opening any log file so
 * a newly opened descriptor can never be mistaken for a disposable duplicate.
 */
static unsigned int ensure_standard_descriptors(void)
{
    static const int flags[] = { O_RDONLY, O_WRONLY, O_WRONLY };
    unsigned int repaired = 0;
    int target;

    for (target = STDIN_FILENO; target <= STDERR_FILENO; ++target) {
        int replacement;

        if (fcntl(target, F_GETFD) >= 0 || errno != EBADF)
            continue;
        replacement = open("/dev/null", flags[target]);
        if (replacement < 0)
            continue;
        if (replacement != target) {
            if (dup2(replacement, target) < 0) {
                close(replacement);
                continue;
            }
            close(replacement);
        }
        repaired |= 1u << (unsigned int)target;
    }
    return repaired;
}

static void open_app_logs(void)
{
    char cwd[512];
    const char *home = getenv("HOME");
    FILE *sandbox_marker = NULL;
    bool shared_log_opened = false;
    int shared_log_errno = 0;
    int stderr_fd = -1;
    unsigned int repaired_standard_descriptors =
            ensure_standard_descriptors();

    /* In production-off mode open only the async-signal-safe crash sinks.
     * Normal app stderr, debug.log FILE buffering and touch.log stay closed,
     * so routine navigation and input cause no persistent log I/O. */
    if (!g_app_diagnostics_enabled) {
        int release_stderr_fd;

        mkdir_if_needed("/accounts/1000/shared/misc");
        mkdir_if_needed(LOG_DIR);
        mkdir_if_needed("data");
        mkdir_if_needed(SANDBOX_LOG_DIR);
        g_crash_shared_fd = open(DEBUG_LOG_FILE,
                O_WRONLY | O_CREAT | O_APPEND, 0666);
        g_crash_sandbox_fd = open(SANDBOX_DEBUG_LOG_FILE,
                O_WRONLY | O_CREAT | O_APPEND, 0666);
        /* b132: engine fatals print their only copy to stderr, and the four
         * SIGTRAP launch aborts died with stderr still on /dev/null. Keep one
         * rotated generation in the sandbox; engine stderr output is rare
         * enough that this adds no routine flash I/O. */
        rename(SANDBOX_LOG_DIR "/stderr.log",
                SANDBOX_LOG_DIR "/stderr.log.previous");
        release_stderr_fd = open(SANDBOX_LOG_DIR "/stderr.log",
                O_WRONLY | O_CREAT | O_TRUNC, 0666);
        if (release_stderr_fd >= 0) {
            if (release_stderr_fd != STDERR_FILENO) {
                dup2(release_stderr_fd, STDERR_FILENO);
                close(release_stderr_fd);
            }
        }
        return;
    }

    mkdir_if_needed("/accounts/1000/shared/misc");
    if (mkdir_if_needed(LOG_DIR) != 0) {
        fprintf(stderr, "APP: failed to create log dir %s: %s\n", LOG_DIR, strerror(errno));
    }
    /* b132: the truncate-on-open lost the g_error text of a crashed run the
     * moment the next run started. Keep exactly one previous generation. */
    rename(STDERR_LOG_FILE, STDERR_LOG_FILE ".previous");
    stderr_fd = open(STDERR_LOG_FILE,
            O_WRONLY | O_CREAT | O_TRUNC, 0666);
    if (stderr_fd >= 0) {
        if (stderr_fd != STDERR_FILENO) {
            if (dup2(stderr_fd, STDERR_FILENO) < 0)
                fprintf(stderr, "APP: dup2 stderr failed: %s\n",
                        strerror(errno));
            close(stderr_fd);
        }
    }
    mkdir_if_needed("data");
    mkdir_if_needed(SANDBOX_LOG_DIR);

    g_debug_log = fopen(DEBUG_LOG_FILE, "a");
    if (!g_debug_log) {
        shared_log_errno = errno;
        fprintf(stderr, "APP: failed to open %s: %s\n", DEBUG_LOG_FILE, strerror(errno));
    } else {
        shared_log_opened = true;
        g_runtime_debug_log_path = DEBUG_LOG_FILE;
    }

    /* b80: a root-created shared folder once had mode 2755 on Q5, so the
     * app silently lost its only persistent runtime log. Keep exactly one
     * buffered flash log, but fall back to appdata when shared creation is
     * denied. Never truncate the fallback with the normal marker file. */
    if (!g_debug_log) {
        g_debug_log = fopen(SANDBOX_DEBUG_LOG_FILE, "a");
        if (!g_debug_log) {
            fprintf(stderr, "APP: failed to open fallback %s: %s\n",
                    SANDBOX_DEBUG_LOG_FILE, strerror(errno));
        } else {
            g_runtime_debug_log_path = SANDBOX_DEBUG_LOG_FILE;
            fprintf(stderr, "APP: using sandbox runtime log fallback %s\n",
                    SANDBOX_DEBUG_LOG_FILE);
        }
    }
    if (g_debug_log) {
        setvbuf(g_debug_log, g_debug_log_buffer, _IOFBF,
                sizeof(g_debug_log_buffer));
    }
    g_crash_shared_fd = open(DEBUG_LOG_FILE,
            O_WRONLY | O_CREAT | O_APPEND, 0666);

    if (shared_log_opened) {
        sandbox_marker = fopen(SANDBOX_DEBUG_LOG_FILE, "w");
        if (sandbox_marker) {
            fputs("b80 runtime log: /accounts/1000/shared/misc/BB10browser/debug.log\n",
                    sandbox_marker);
            fclose(sandbox_marker);
        } else {
            fprintf(stderr, "APP: failed to write %s marker: %s\n",
                    SANDBOX_DEBUG_LOG_FILE, strerror(errno));
        }
    }
    g_crash_sandbox_fd = open(SANDBOX_DEBUG_LOG_FILE,
            O_WRONLY | O_CREAT | O_APPEND, 0666);

    g_touch_log = fopen(TOUCH_LOG_FILE, "a");
    if (!g_touch_log) {
        fprintf(stderr, "APP: failed to open %s: %s\n", TOUCH_LOG_FILE, strerror(errno));
    } else {
        setvbuf(g_touch_log, g_touch_log_buffer, _IOFBF,
                sizeof(g_touch_log_buffer));
    }

    if (!getcwd(cwd, sizeof(cwd))) {
        snprintf(cwd, sizeof(cwd), "unknown:%s", strerror(errno));
    }
    app_log("log opened app=%s version=%s runtime_log=%s shared_dir=%s shared_errno=%d sandbox_log=%s cwd=%s home=%s",
            APP_NAME, APP_VERSION,
            g_runtime_debug_log_path ? g_runtime_debug_log_path : "none",
            LOG_DIR, shared_log_errno, SANDBOX_DEBUG_LOG_FILE,
            cwd, home ? home : "unset");
    app_log("GATE18_STANDARD_FDS repaired_mask=0x%x stdin=%d stdout=%d stderr=%d",
            repaired_standard_descriptors,
            fcntl(STDIN_FILENO, F_GETFD) >= 0,
            fcntl(STDOUT_FILENO, F_GETFD) >= 0,
            fcntl(STDERR_FILENO, F_GETFD) >= 0);
}

static void log_path_probe(const char *label, const char *path)
{
    struct stat st;
    int stat_rc;
    int stat_errno;
    int access_rc;
    int access_errno;

    errno = 0;
    memset(&st, 0, sizeof(st));
    stat_rc = stat(path, &st);
    stat_errno = errno;

    errno = 0;
    access_rc = access(path, X_OK);
    access_errno = errno;

    app_log("path probe %s path=%s stat=%d errno=%d mode=%lo size=%lld access_x=%d errno=%d",
            label,
            path,
            stat_rc,
            stat_errno,
            (unsigned long)st.st_mode,
            (long long)st.st_size,
            access_rc,
            access_errno);
}

static unsigned int byte_checksum(const unsigned char *buffer, size_t size)
{
    unsigned int checksum = 0;
    size_t i;

    for (i = 0; i < size; ++i) {
        checksum = (checksum * 33u) ^ buffer[i];
    }

    return checksum;
}

static void probe_random_device_path(const char *path)
{
    unsigned char buffer[32];
    int fd;
    ssize_t bytes_read;
    int saved_errno;

    log_path_probe(path, path);

    memset(buffer, 0, sizeof(buffer));
    errno = 0;
    fd = open(path, O_RDONLY | O_NONBLOCK);
    saved_errno = errno;
    if (fd < 0) {
        app_log("rng probe open path=%s fd=%d errno=%d", path, fd, saved_errno);
        return;
    }

    errno = 0;
    bytes_read = read(fd, buffer, sizeof(buffer));
    saved_errno = errno;
    app_log("rng probe read path=%s fd=%d rc=%d errno=%d checksum=%08x",
            path,
            fd,
            (int)bytes_read,
            saved_errno,
            bytes_read > 0 ? byte_checksum(buffer, (size_t)bytes_read) : 0u);
    close(fd);
}

static void probe_random_api(void)
{
    unsigned char buffer[32];
    GetEntropyFn getentropy_fn;
    GetRandomFn getrandom_fn;
    Arc4RandomBufFn arc4random_buf_fn;
    int rc;
    int saved_errno;

    app_log("rng probe start");
    probe_random_device_path("/dev/urandom");
    probe_random_device_path("/dev/random");
    probe_random_device_path("/dev/srandom");

    memset(buffer, 0, sizeof(buffer));
    getentropy_fn = (GetEntropyFn)dlsym(RTLD_DEFAULT, "getentropy");
    if (getentropy_fn) {
        errno = 0;
        rc = getentropy_fn(buffer, sizeof(buffer));
        saved_errno = errno;
        app_log("rng probe getentropy symbol=%p rc=%d errno=%d checksum=%08x",
                (void *)getentropy_fn,
                rc,
                saved_errno,
                rc == 0 ? byte_checksum(buffer, sizeof(buffer)) : 0u);
    } else {
        app_log("rng probe getentropy symbol missing");
    }

    memset(buffer, 0, sizeof(buffer));
    getrandom_fn = (GetRandomFn)dlsym(RTLD_DEFAULT, "getrandom");
    if (getrandom_fn) {
        errno = 0;
        rc = (int)getrandom_fn(buffer, sizeof(buffer), 0);
        saved_errno = errno;
        app_log("rng probe getrandom symbol=%p rc=%d errno=%d checksum=%08x",
                (void *)getrandom_fn,
                rc,
                saved_errno,
                rc > 0 ? byte_checksum(buffer, (size_t)rc) : 0u);
    } else {
        app_log("rng probe getrandom symbol missing");
    }

    memset(buffer, 0, sizeof(buffer));
    arc4random_buf_fn = (Arc4RandomBufFn)dlsym(RTLD_DEFAULT, "arc4random_buf");
    if (arc4random_buf_fn) {
        arc4random_buf_fn(buffer, sizeof(buffer));
        app_log("rng probe arc4random_buf symbol=%p checksum=%08x",
                (void *)arc4random_buf_fn,
                byte_checksum(buffer, sizeof(buffer)));
    } else {
        app_log("rng probe arc4random_buf symbol missing");
    }
    app_log("rng probe end");
}

static void ensure_runtime_symlink(const char *link_path, const char *target_path)
{
    int rc;
    int saved_errno;

    errno = 0;
    rc = unlink(link_path);
    saved_errno = errno;
    if (rc != 0 && saved_errno == EISDIR) {
        errno = 0;
        rc = rmdir(link_path);
        saved_errno = errno;
    }

    errno = 0;
    rc = symlink(target_path, link_path);
    saved_errno = errno;
    if (rc == 0 || saved_errno == EEXIST) {
        app_log("runtime symlink link=%s target=%s rc=%d errno=%d", link_path, target_path, rc, saved_errno);
    } else {
        app_log("runtime symlink failed link=%s target=%s rc=%d errno=%d", link_path, target_path, rc, saved_errno);
    }
    log_path_probe(link_path, link_path);
}

static const char *package_name_from_home(const char *home)
{
    static char package_name[256];
    const char *slash;
    size_t length;

    if (!home || !home[0]) {
        return NULL;
    }

    length = strlen(home);
    if (length > 5 && strcmp(home + length - 5, "/data") == 0) {
        const char *end = home + length - 5;
        const char *start = end;

        while (start > home && start[-1] != '/') {
            start--;
        }

        if (end > start) {
            size_t package_length = (size_t)(end - start);
            if (package_length >= sizeof(package_name)) {
                package_length = sizeof(package_name) - 1;
            }
            memcpy(package_name, start, package_length);
            package_name[package_length] = '\0';
            return package_name;
        }
    }

    slash = strrchr(home, '/');
    if (!slash || !slash[1]) {
        return home;
    }

    return slash + 1;
}

/* b46: render at 1/N resolution and let screen upscale the webview window.
 * Full-resolution tile churn poisons the 2012 GL driver minutes after a
 * heavy page settles (upload-fail storm -> reset); quarter pixel volume is
 * the mitigation proven on this hardware. render-downscale.txt overrides. */
/* b56: percent render zoom — 100 native, 150 = 1.5x bigger UI, 200 = 2x.
 * The page renders smaller and screen upscales the webview: bigger elements
 * and less GPU pixel load in one knob. render-downscale.txt accepts a legacy
 * factor (1-4) or a percent (100-400). */
/* Native-resolution profile. With fullscreen-after-load enabled the WebKit
 * child is created at 720x720 from startup; the legacy 720x640 fallback stays
 * file-overridable. Page zoom remains an independent setting. */
static int g_render_scale_pct = 100;
static float g_device_scale_factor = 1.0f;
/* The startup cover no longer draws the legacy toolbar. This knob retains the
 * proven 720x640 compatibility fallback without changing the default 720x720
 * WebKit surface. */
static bool g_fullscreen_after_load_enabled = true;
static bool g_webview_fullscreen_active = false;
/* Internal-scroll web apps keep fixed headers/composers inside a 720px
 * viewport. Translating the Site View for compact chrome clips their bottom
 * edge, so those hosts use native chrome as an overlay instead. */
static bool g_webapp_overlay_chrome_enabled = true;
/* V12 uses both Krait cores, while a separate admission cap prevents the
 * threaded painting FIFO from growing without bound. */
static int g_nicosia_painting_threads = 2;
static int g_nicosia_painting_outstanding_cap = 2;
/* b62: DOM probe/dump is debug-only now; off unless dom-probe.txt=on. */
static bool g_browser_dom_debug_enabled = false;
/* b76: production startup skips the standalone diagnostics that duplicate
 * work done by the real WebView. startup-smoke.txt=on restores them. */
static bool g_startup_smoke_enabled = false;
/* b74: zoom applied at gate5, kept for forced-repaint nudges. */
static int g_browser_zoom_pct = 150;
/* b93: Term49-compatible Shift+Space two-beolsik input and persistent A/한
 * toolbar status. The feature is app-side and can be disabled without touching
 * WPE using hangul-input.txt=off. */
static bool g_hangul_input_feature_enabled = true;
static bool g_keyboard_shift_active;
static bool g_keyboard_alt_active;
static char g_browser_language[16] = "ko-KR";
static char g_browser_language_env[64] = "ko_KR:ko:en_US:en";
/* b93: document-start touch feedback is on by default and can be disabled for
 * compatibility tests with touch-highlight.txt=off. */
static bool g_touch_highlight_enabled = true;
/* b116: pinch zoom crops/scales the already-rendered Screen buffer. It never
 * changes WebKit page zoom while the fingers move. pinch-zoom.txt=off is the
 * rollback. */
static bool g_pinch_zoom_enabled = true;
/* b22: Q20 optical trackpad displacement is translated into the same
 * coalesced smooth-pixel axis path used by touch scrolling. */
static bool g_trackpad_scroll_enabled = true;
static int g_trackpad_scroll_scale_pct = 100;
/* b82: keep the persistent website data manager (cookies/localStorage), but
 * default the remote-resource cache to DOCUMENT_VIEWER. This prevents the
 * ~55MB WebKitCache population from overlapping WPE code paging and Screen
 * work in the vm_pageio@301 reset window. cache-model=1 restores the public
 * WEB_BROWSER policy (internally PrimaryWebBrowser); 2 selects the public
 * DOCUMENT_BROWSER policy. */
static int g_browser_cache_model = 0;
static const char *g_browser_cache_model_source = "default";
static bool g_browser_ram_http_cache_active;
static char g_browser_ram_http_cache_path[192];
static bool g_browser_dns_prefetch_done = false;
static const char *browser_cache_model_name(int model);
static bool browser_text_is_true(const char *text);
static bool browser_url_uses_internal_scroll_web_app(const char *url);
static void browser_reset_internal_webapp_scrollbar(const char *url,
        const char *reason);
static void browser_force_repaint(const char *reason);
static int browser_governor_suspend_mb(void);
static void configure_native_keep_awake(void);
static void browser_reset_screen_magnifier(app_state_t *state, const char *reason);
static void browser_publish_scroll_motion(long long motion_ms);
static void browser_publish_scroll_metadata(void);
static void browser_stop_kinetic_scroll(app_state_t *state, bool publish_idle);
static void browser_flush_pending_scroll(app_state_t *state, bool force);
static bool browser_flush_pending_horizontal_touch(app_state_t *state,
        bool force);
static bool browser_end_raw_touch_sequence(app_state_t *state, int web_x,
        int web_y, uint32_t event_time);
static void browser_end_input_streams(app_state_t *state, bool settle,
        const char *reason);
static void browser_abandon_input_streams(app_state_t *state,
        const char *reason);
static bool browser_trackpad_scroll_enabled(void);
static int browser_trackpad_scroll_scale_percent(void);
static int browser_trackpad_dispatch_interval_ms(void);
static int browser_trackpad_kinetic_idle_ms(void);
static double browser_trackpad_resample_decay(void);
static int browser_trackpad_joystick_direction(void);

#define NETTLE_BENCHMARK_BLOCK_BYTES (1024u * 1024u)
#define NETTLE_BENCHMARK_ROUNDS 64u
#define NETTLE_BENCHMARK_AES128_KEY_BYTES 16u
#define NETTLE_BENCHMARK_SHA256_DIGEST_BYTES 32u

typedef union {
    uint64_t alignment;
    unsigned char bytes[512];
} NettleBenchmarkContext;

typedef void (*NettleAes128SetEncryptKeyFn)(void *context,
        const unsigned char *key);
typedef void (*NettleAes128EncryptFn)(const void *context, size_t length,
        unsigned char *destination, const unsigned char *source);
typedef void (*NettleSha256InitFn)(void *context);
typedef void (*NettleSha256UpdateFn)(void *context, size_t length,
        const unsigned char *data);
typedef void (*NettleSha256DigestFn)(void *context, size_t length,
        unsigned char *digest);

static double nettle_benchmark_elapsed_seconds(const struct timespec *start,
        const struct timespec *end)
{
    return (double)(end->tv_sec - start->tv_sec) +
        (double)(end->tv_nsec - start->tv_nsec) / 1000000000.0;
}

/* b90: BB10 rejects ELF files copied onto writable storage even for root.
 * Run the Nettle microbenchmark inside the signed app instead. The selected
 * dispatch path is process-global after the first crypto call, so compare
 * legacy and armv7-neon in separate launches. The normal default is off. */
static bool run_nettle_benchmark_if_requested(void)
{
    static const unsigned char key[NETTLE_BENCHMARK_AES128_KEY_BYTES] = {
        0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07,
        0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f
    };
    char enabled_buf[24];
    const char *source_path = NULL;
    const char *override = getenv("NETTLE_FAT_OVERRIDE");
    const char *profile = override ? "armv7-neon" : "legacy";
    const char *dynamic_error;
    void *nettle_handle;
    NettleAes128SetEncryptKeyFn aes128_set_encrypt_key_fn;
    NettleAes128EncryptFn aes128_encrypt_fn;
    NettleSha256InitFn sha256_init_fn;
    NettleSha256UpdateFn sha256_update_fn;
    NettleSha256DigestFn sha256_digest_fn;
    unsigned char *source;
    unsigned char *destination;
    NettleBenchmarkContext aes;
    NettleBenchmarkContext sha;
    unsigned char digest[NETTLE_BENCHMARK_SHA256_DIGEST_BYTES];
    struct timespec start;
    struct timespec end;
    double seconds;
    unsigned int round;
    const unsigned int total_bytes =
        NETTLE_BENCHMARK_BLOCK_BYTES * NETTLE_BENCHMARK_ROUNDS;

    if (!read_config_text(LOG_DIR "/nettle-benchmark.txt",
                "data/nettle-benchmark.txt", enabled_buf,
                sizeof(enabled_buf), &source_path) ||
            !browser_text_is_true(enabled_buf)) {
        app_log("GATE0_NETTLE_BENCH enabled=0 source=%s",
                source_path ? source_path : "default-off");
        return false;
    }

    nettle_handle = dlopen("libnettle.so.8", RTLD_NOW | RTLD_LOCAL);
    if (!nettle_handle) {
        dynamic_error = dlerror();
        app_log("GATE0_NETTLE_BENCH_FAIL reason=dlopen error=%s",
                dynamic_error ? dynamic_error : "unknown");
        flush_runtime_logs_if_due(true);
        return false;
    }
    dlerror();
    aes128_set_encrypt_key_fn = (NettleAes128SetEncryptKeyFn)
        dlsym(nettle_handle, "nettle_aes128_set_encrypt_key");
    aes128_encrypt_fn = (NettleAes128EncryptFn)
        dlsym(nettle_handle, "nettle_aes128_encrypt");
    sha256_init_fn = (NettleSha256InitFn)
        dlsym(nettle_handle, "nettle_sha256_init");
    sha256_update_fn = (NettleSha256UpdateFn)
        dlsym(nettle_handle, "nettle_sha256_update");
    sha256_digest_fn = (NettleSha256DigestFn)
        dlsym(nettle_handle, "nettle_sha256_digest");
    dynamic_error = dlerror();
    if (!aes128_set_encrypt_key_fn || !aes128_encrypt_fn ||
            !sha256_init_fn || !sha256_update_fn || !sha256_digest_fn) {
        app_log("GATE0_NETTLE_BENCH_FAIL reason=dlsym error=%s",
                dynamic_error ? dynamic_error : "missing-symbol");
        dlclose(nettle_handle);
        flush_runtime_logs_if_due(true);
        return false;
    }

    source = malloc(NETTLE_BENCHMARK_BLOCK_BYTES);
    destination = malloc(NETTLE_BENCHMARK_BLOCK_BYTES);
    if (!source || !destination) {
        app_log("GATE0_NETTLE_BENCH_FAIL reason=malloc source=%p destination=%p",
                (void *)source, (void *)destination);
        free(source);
        free(destination);
        dlclose(nettle_handle);
        flush_runtime_logs_if_due(true);
        return false;
    }

    memset(source, 0x5a, NETTLE_BENCHMARK_BLOCK_BYTES);
    memset(&aes, 0, sizeof(aes));
    memset(&sha, 0, sizeof(sha));
    app_log("GATE0_NETTLE_BENCH_BEGIN profile=%s override=%s bytes=%u source=%s",
            profile, override ? override : "none", total_bytes,
            source_path ? source_path : "?");

    aes128_set_encrypt_key_fn(aes.bytes, key);
    clock_gettime(CLOCK_MONOTONIC, &start);
    for (round = 0; round < NETTLE_BENCHMARK_ROUNDS; ++round)
        aes128_encrypt_fn(aes.bytes, NETTLE_BENCHMARK_BLOCK_BYTES,
                destination, source);
    clock_gettime(CLOCK_MONOTONIC, &end);
    seconds = nettle_benchmark_elapsed_seconds(&start, &end);
    app_log("GATE0_NETTLE_BENCH_AES128 profile=%s mbps=%.2f bytes=%u seconds=%.6f",
            profile, seconds > 0.0 ? 64.0 / seconds : 0.0,
            total_bytes, seconds);

    clock_gettime(CLOCK_MONOTONIC, &start);
    for (round = 0; round < NETTLE_BENCHMARK_ROUNDS; ++round) {
        sha256_init_fn(sha.bytes);
        sha256_update_fn(sha.bytes, NETTLE_BENCHMARK_BLOCK_BYTES, source);
        sha256_digest_fn(sha.bytes, sizeof(digest), digest);
    }
    clock_gettime(CLOCK_MONOTONIC, &end);
    seconds = nettle_benchmark_elapsed_seconds(&start, &end);
    app_log("GATE0_NETTLE_BENCH_SHA256 profile=%s mbps=%.2f bytes=%u seconds=%.6f digest0=%02x",
            profile, seconds > 0.0 ? 64.0 / seconds : 0.0,
            total_bytes, seconds, digest[0]);

    free(source);
    free(destination);
    dlclose(nettle_handle);
    app_log("GATE0_NETTLE_BENCH_DONE profile=%s", profile);
    flush_runtime_logs_if_due(true);
    return true;
}

static void browser_prefetch_configured_dns(void)
{
    static const char *const naver_hosts[] = {
        "m.naver.com",
        "www.naver.com",
        "ssl.pstatic.net",
        "mm.pstatic.net",
        "apollo-cdn.pstatic.net",
        "editor-static.pstatic.net",
        "mblogthumb-phinf.pstatic.net"
    };
    char mode[24];
    const char *source = NULL;
    size_t i;

    if (g_browser_dns_prefetch_done)
        return;
    g_browser_dns_prefetch_done = true;

    if (!read_config_text(LOG_DIR "/dns-prefetch.txt", "data/dns-prefetch.txt",
                mode, sizeof(mode), &source) ||
            strcasecmp(mode, "off") == 0 || mode[0] == '0') {
        app_log("GATE5_DNS_PREFETCH enabled=0 source=%s",
                source ? source : "default-off");
        return;
    }
    if (strcasecmp(mode, "naver") != 0 && !browser_text_is_true(mode)) {
        app_log("GATE5_DNS_PREFETCH_INVALID raw=%s source=%s fallback=off",
                mode, source ? source : "?");
        return;
    }
    if (!g_webkit_web_context_prefetch_dns_fn &&
            (!g_webkit_network_session || !g_webkit_network_session_prefetch_dns_fn)) {
        app_log("GATE5_DNS_PREFETCH_UNAVAILABLE context=%p context_symbol=%p session=%p session_symbol=%p",
                g_webkit_context, (void *)g_webkit_web_context_prefetch_dns_fn,
                g_webkit_network_session,
                (void *)g_webkit_network_session_prefetch_dns_fn);
        return;
    }

    for (i = 0; i < sizeof(naver_hosts) / sizeof(naver_hosts[0]); ++i) {
        if (g_webkit_network_session && g_webkit_network_session_prefetch_dns_fn)
            g_webkit_network_session_prefetch_dns_fn(
                    g_webkit_network_session, naver_hosts[i]);
        else
            g_webkit_web_context_prefetch_dns_fn(g_webkit_context, naver_hosts[i]);
    }
    app_log("GATE5_DNS_PREFETCH enabled=1 api=%s profile=naver hosts=%u source=%s",
            g_webkit_network_session && g_webkit_network_session_prefetch_dns_fn ?
            "network-session" : "web-context",
            (unsigned)(sizeof(naver_hosts) / sizeof(naver_hosts[0])),
            source ? source : "default");
}

static void browser_configure_language(void)
{
    const char *ko_languages[] = { "ko-KR", "ko", "en-US", "en", NULL };
    const char *en_languages[] = { "en-US", "en", NULL };
    const char *const *languages = strcasecmp(g_browser_language, "en-US") == 0 ?
        en_languages : ko_languages;

    app_log("GATE0_WPE_CONFIG stage=preferred-languages-enter context=%p symbol=%p",
            g_webkit_context,
            (void *)g_webkit_web_context_set_preferred_languages_fn);
    flush_runtime_logs_if_due(true);
    if (g_webkit_context && g_webkit_web_context_set_preferred_languages_fn) {
        g_webkit_web_context_set_preferred_languages_fn(g_webkit_context, languages);
        app_log("GATE5_PREFERRED_LANGUAGES api=web-context primary=%s accept=%s",
                g_browser_language,
                strcasecmp(g_browser_language, "en-US") == 0 ?
                "en-US,en" : "ko-KR,ko,en-US,en");
        flush_runtime_logs_if_due(true);
    } else {
        app_log("GATE5_PREFERRED_LANGUAGES unavailable context=%p symbol=%p",
                g_webkit_context,
                (void *)g_webkit_web_context_set_preferred_languages_fn);
    }
}

static void browser_configure_network_session_and_cookies(void)
{
    const char *home = getenv("HOME");
    char cookie_path[768];
    void *cookie_manager = NULL;

    /*
     * API 2.0 creates/owns the default NetworkSession as part of WebView
     * construction. Do not call webkit_network_session_get_default() before
     * the WebView exists: repeated rooted launches exposed a QNX/GLib once
     * trap in that early global accessor. Retrieve the session attached to
     * the actual Site View instead, before its first navigation.
     */
    g_webkit_network_session = NULL;
    app_log("GATE0_WPE_CONFIG stage=webview-network-session-get-enter view=%p symbol=%p",
            g_webkit_view,
            (void *)g_webkit_web_view_get_network_session_fn);
    flush_runtime_logs_if_due(true);
    if (g_webkit_view && g_webkit_web_view_get_network_session_fn)
        g_webkit_network_session =
            g_webkit_web_view_get_network_session_fn(g_webkit_view);
    app_log("GATE0_WPE_CONFIG stage=webview-network-session-get-return session=%p",
            g_webkit_network_session);
    if (g_webkit_requested_network_session) {
        bool attached = g_webkit_network_session ==
            g_webkit_requested_network_session;
        app_log("GATE20_RAM_HTTP_CACHE_ATTACHED requested=%p actual=%p match=%d path=%s",
                g_webkit_requested_network_session,
                g_webkit_network_session,
                attached ? 1 : 0,
                g_browser_ram_http_cache_path[0] ?
                g_browser_ram_http_cache_path : "(none)");
        if (!attached) {
            g_browser_ram_http_cache_active = false;
            g_browser_cache_model = 0;
            g_browser_cache_model_source =
                "ram-http-cache-session-mismatch-fallback";
            if (g_webkit_context && g_webkit_web_context_set_cache_model_fn)
                g_webkit_web_context_set_cache_model_fn(
                        g_webkit_context, g_browser_cache_model);
            app_log("GATE20_RAM_HTTP_CACHE_DEGRADED reason=session-mismatch fallback_model=%d/%s",
                    g_browser_cache_model,
                    browser_cache_model_name(g_browser_cache_model));
        }
    }
    flush_runtime_logs_if_due(true);
    if (g_webkit_network_session && g_webkit_network_session_get_cookie_manager_fn) {
        app_log("GATE0_WPE_CONFIG stage=cookie-manager-get-enter symbol=%p",
                (void *)g_webkit_network_session_get_cookie_manager_fn);
        flush_runtime_logs_if_due(true);
        cookie_manager = g_webkit_network_session_get_cookie_manager_fn(
                g_webkit_network_session);
        app_log("GATE0_WPE_CONFIG stage=cookie-manager-get-return manager=%p",
                cookie_manager);
        flush_runtime_logs_if_due(true);
    }

    if (cookie_manager && g_webkit_cookie_manager_set_persistent_storage_fn &&
            home && home[0]) {
        snprintf(cookie_path, sizeof(cookie_path), "%s/data/cookies.sqlite", home);
        /* WebKitCookiePersistentStorage: TEXT=0, SQLITE=1. */
        app_log("GATE0_WPE_CONFIG stage=cookie-storage-set-enter path=%s manager=%p",
                cookie_path, cookie_manager);
        flush_runtime_logs_if_due(true);
        g_webkit_cookie_manager_set_persistent_storage_fn(
                cookie_manager, cookie_path, 1);
        app_log("GATE5_COOKIE_STORAGE api=network-session type=sqlite path=%s session=%p manager=%p",
                cookie_path, g_webkit_network_session, cookie_manager);
        flush_runtime_logs_if_due(true);
    } else {
        app_log("GATE5_COOKIE_STORAGE unavailable session=%p manager=%p setter=%p home=%s",
                g_webkit_network_session, cookie_manager,
                (void *)g_webkit_cookie_manager_set_persistent_storage_fn,
                home ? home : "(null)");
    }
}

static const char *browser_cache_model_name(int model)
{
    switch (model) {
    case 1:
        return "web-browser";
    case 2:
        return "document-browser";
    default:
        return "document-viewer";
    }
}

static int browser_configured_cache_model(void)
{
    char buf[32];
    const char *source = NULL;
    int model = 0;

    if (read_config_text(LOG_DIR "/cache-model.txt", "data/cache-model.txt",
                buf, sizeof(buf), &source)) {
        char *end = NULL;
        long parsed = strtol(buf, &end, 10);

        if (end != buf && *end == '\0' && parsed >= 0 && parsed <= 2) {
            model = (int)parsed;
        } else if (strcasecmp(buf, "document-viewer") == 0) {
            model = 0;
        } else if (strcasecmp(buf, "web-browser") == 0) {
            model = 1;
        } else if (strcasecmp(buf, "document-browser") == 0 ||
                strcasecmp(buf, "primary-web-browser") == 0) {
            model = 2;
        } else {
            app_log("GATE6_CACHE_MODEL_CONFIG_INVALID source=%s raw=%s fallback=0",
                    source ? source : "?", buf);
        }
    }

    g_browser_cache_model = model;
    g_browser_cache_model_source = source ? source : "default";
    return model;
}

static bool browser_name_starts_with(const char *name, const char *prefix)
{
    size_t prefix_length;

    if (!name || !prefix)
        return false;
    prefix_length = strlen(prefix);
    return prefix_length > 0 && strncmp(name, prefix, prefix_length) == 0;
}

static uint64_t browser_flat_shm_cache_size_capped(const char *prefix,
        uint64_t stop_after, bool *namespace_available)
{
    DIR *directory;
    struct dirent *entry;
    uint64_t total = 0;

    if (namespace_available)
        *namespace_available = false;
    if (!prefix || !prefix[0])
        return stop_after + 1;
    directory = opendir("/dev/shmem");
    if (!directory)
        return stop_after + 1;
    if (namespace_available)
        *namespace_available = true;
    while ((entry = readdir(directory)) != NULL) {
        char path[768];
        struct stat metadata;
        int written;

        if (!browser_name_starts_with(entry->d_name, prefix))
            continue;
        written = snprintf(path, sizeof(path), "/dev/shmem/%s",
                entry->d_name);
        if (written < 0 || (size_t)written >= sizeof(path)) {
            total = stop_after + 1;
            break;
        }
        if (lstat(path, &metadata) != 0)
            continue;
        if (metadata.st_size > 0)
            total += (uint64_t)metadata.st_size;
        if (total > stop_after)
            break;
    }
    closedir(directory);
    return total;
}

static bool browser_remove_tree_bounded(const char *path, unsigned depth,
        unsigned *files_removed, unsigned *directories_removed,
        int *first_error);

static bool browser_clear_flat_shm_cache(const char *prefix)
{
    unsigned mutations = 0;
    unsigned transient_scan_failures = 0;

    if (!prefix || !prefix[0])
        return false;
    while (mutations < 65536) {
        DIR *directory = opendir("/dev/shmem");
        struct dirent *entry;
        char path[768];
        bool found = false;
        int scan_error = 0;

        if (!directory)
            return false;
        errno = 0;
        while ((entry = readdir(directory)) != NULL) {
            int written;

            if (!browser_name_starts_with(entry->d_name, prefix))
                continue;
            written = snprintf(path, sizeof(path), "/dev/shmem/%s",
                    entry->d_name);
            if (written < 0 || (size_t)written >= sizeof(path))
                scan_error = ENAMETOOLONG;
            else
                found = true;
            break;
        }
        if (!entry && errno != 0)
            scan_error = errno;
        if (closedir(directory) != 0 && !scan_error)
            scan_error = errno;

        if (found) {
            struct stat metadata;
            bool removed;

            if (lstat(path, &metadata) != 0) {
                removed = errno == ENOENT;
            } else if (S_ISDIR(metadata.st_mode) &&
                    !S_ISLNK(metadata.st_mode)) {
                int remove_error = 0;
                removed = browser_remove_tree_bounded(path, 0,
                        NULL, NULL, &remove_error);
            } else {
                removed = unlink(path) == 0 || errno == ENOENT;
            }
            if (!removed)
                return false;
            mutations++;
            transient_scan_failures = 0;
            continue;
        }
        if (scan_error == EBADF && transient_scan_failures < 8) {
            transient_scan_failures++;
            continue;
        }
        if (scan_error)
            return false;
        return true;
    }
    errno = E2BIG;
    return false;
}

/* CacheStorage and the hard-linked side of NetworkCache are directory-backed
 * even when the custom API2 cache root lives below /dev/shmem. Never follow
 * symlinks and keep a hard recursion bound: the startup guard may remove only
 * this volatile HTTP/DOM cache namespace, never cookies, localStorage, or
 * IndexedDB in the persistent data directory. */
static bool browser_remove_tree_bounded(const char *path, unsigned depth,
        unsigned *files_removed, unsigned *directories_removed,
        int *first_error)
{
    struct stat metadata;

    if (!path || !path[0])
        return false;
    if (lstat(path, &metadata) != 0) {
        if (errno == ENOENT)
            return true;
        if (first_error && !*first_error)
            *first_error = errno;
        return false;
    }
    if (!S_ISDIR(metadata.st_mode) || S_ISLNK(metadata.st_mode)) {
        if (unlink(path) == 0 || errno == ENOENT) {
            if (files_removed)
                (*files_removed)++;
            return true;
        }
        if (first_error && !*first_error)
            *first_error = errno;
        return false;
    }
    if (depth >= 24) {
        if (first_error && !*first_error)
            *first_error = ELOOP;
        return false;
    }

    {
        bool success = true;
        unsigned mutations = 0;
        unsigned transient_scan_failures = 0;

        /*
         * QNX /dev/shmem invalidates a directory stream when a descendant is
         * removed; continuing the same readdir() can return EBADF early and
         * leave unseen entries behind (then rmdir reports ENOTEMPTY=93).
         * Close the stream before every mutation and reopen it to select one
         * next child. This is slower than a normal filesystem walk but bounded,
         * runs only at startup, and is reliable for the dev/shmem resource
         * manager.
         */
        while (mutations < 65536) {
            DIR *directory = opendir(path);
            struct dirent *entry;
            char child[1024];
            bool child_found = false;
            int scan_error = 0;

            if (!directory) {
                if (first_error && !*first_error)
                    *first_error = errno;
                success = false;
                break;
            }
            errno = 0;
            while ((entry = readdir(directory)) != NULL) {
                int written;

                if (strcmp(entry->d_name, ".") == 0 ||
                        strcmp(entry->d_name, "..") == 0)
                    continue;
                written = snprintf(child, sizeof(child), "%s/%s",
                        path, entry->d_name);
                if (written < 0 || (size_t)written >= sizeof(child)) {
                    scan_error = ENAMETOOLONG;
                } else {
                    child_found = true;
                }
                break;
            }
            if (!entry && errno != 0)
                scan_error = errno;
            if (closedir(directory) != 0 && !scan_error)
                scan_error = errno;

            if (child_found) {
                if (!browser_remove_tree_bounded(child, depth + 1,
                            files_removed, directories_removed, first_error)) {
                    success = false;
                    break;
                }
                mutations++;
                transient_scan_failures = 0;
                continue;
            }
            if (scan_error == EBADF && transient_scan_failures < 8) {
                transient_scan_failures++;
                continue;
            }
            if (scan_error) {
                if (first_error && !*first_error)
                    *first_error = scan_error;
                success = false;
            }
            break;
        }
        if (mutations >= 65536) {
            if (first_error && !*first_error)
                *first_error = E2BIG;
            success = false;
        }
        if (rmdir(path) != 0 && errno != ENOENT) {
            if (first_error && !*first_error)
                *first_error = errno;
            success = false;
        } else if (directories_removed) {
            (*directories_removed)++;
        }
        return success;
    }
}

/*
 * b130/b131: keep persistent website data (cookies/localStorage/IndexedDB) in the
 * normal app sandbox, while moving only WebKit's HTTP response cache to QNX
 * shared memory. QNX exposes /dev/shmem as a flat POSIX shared-memory
 * namespace, so the matching engine maps WebKit's nested NetworkCache files
 * to prefixed objects. This avoids the vm_pageio/eMMC write risk that forced
 * cache-model=document-viewer, while allowing large Naver/Telegram bundles to
 * be reused during the current app session.
 *
 * The QNX flat-cache experiment proved that both CacheStorage and even freshly
 * written flat HTTP records can poison Telegram's next process: first launch
 * reaches #page-chats, immediate cache reuse leaves the Worker bootstrap RPCs
 * pending. Reboot appeared to fix it only because /dev/shmem was erased.
 * Therefore the complete volatile namespace is session-scoped by default and
 * is pruned before NetworkProcess creation. ram-http-cache-persist=on remains
 * an explicit A/B escape hatch. Cookies/localStorage/IndexedDB stay in the
 * separate persistent data directory and are never touched.
 *
 * WebKit 2.40+ requires the custom NetworkSession to be supplied as a
 * construct-only WebView property.  If API2, the constructor symbol, or the
 * shared-memory namespace is unavailable, leave the requested session NULL
 * and retain the original cache-model=0 behavior. The size guard is a startup
 * prune before NetworkProcess exists; the engine also enforces the live cap.
 */
static void browser_prepare_ram_http_cache_session(bool api2_constructor)
{
    char enabled_buf[24];
    char model_buf[32];
    char limit_buf[32];
    char cache_persist_buf[24];
    char cache_prefix[128];
    char capacity_env[32];
    const char *enabled_source = NULL;
    const char *model_source = NULL;
    const char *limit_source = NULL;
    const char *cache_persist_source = NULL;
    int model = 1;
    int limit_mb = 192;
    uint64_t limit_bytes;
    uint64_t initial_bytes;
    bool namespace_available = false;
    bool cache_persist = false;

    g_webkit_requested_network_session = NULL;
    g_browser_ram_http_cache_active = false;
    g_browser_ram_http_cache_path[0] = '\0';

    if (!read_config_text(LOG_DIR "/ram-http-cache.txt",
                "data/ram-http-cache.txt", enabled_buf,
                sizeof(enabled_buf), &enabled_source) ||
            !browser_text_is_true(enabled_buf)) {
        app_log("GATE20_RAM_HTTP_CACHE enabled=0 source=%s fallback_model=%d/%s",
                enabled_source ? enabled_source : "default-off",
                g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model));
        return;
    }
    if (read_config_text(LOG_DIR "/ram-http-cache-model.txt",
                "data/ram-http-cache-model.txt", model_buf,
                sizeof(model_buf), &model_source)) {
        if (strcasecmp(model_buf, "document-browser") == 0 ||
                strcmp(model_buf, "2") == 0)
            model = 2;
        else if (strcasecmp(model_buf, "web-browser") == 0 ||
                strcmp(model_buf, "1") == 0)
            model = 1;
        else
            app_log("GATE20_RAM_HTTP_CACHE_MODEL_INVALID raw=%s source=%s fallback=web-browser",
                    model_buf, model_source ? model_source : "?");
    }
    if (read_config_text(LOG_DIR "/ram-http-cache-limit-mb.txt",
                "data/ram-http-cache-limit-mb.txt", limit_buf,
                sizeof(limit_buf), &limit_source)) {
        char *end = NULL;
        long parsed = strtol(limit_buf, &end, 10);

        if (end != limit_buf && *end == '\0' &&
                parsed >= 32 && parsed <= 512)
            limit_mb = (int)parsed;
        else
            app_log("GATE20_RAM_HTTP_CACHE_LIMIT_INVALID raw=%s source=%s fallback=192",
                    limit_buf, limit_source ? limit_source : "?");
    }
    if (!api2_constructor || !g_webkit_network_session_new_fn) {
        app_log("GATE20_RAM_HTTP_CACHE enabled=0 reason=api-unavailable api2=%d symbol=%p fallback_model=%d/%s",
                api2_constructor ? 1 : 0,
                (void *)g_webkit_network_session_new_fn,
                g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model));
        return;
    }

    snprintf(cache_prefix, sizeof(cache_prefix),
            "bb10browser44-http-cache-%s",
            BB10_BUILD_DIAGNOSTICS ? "debug" : "release");
    snprintf(g_browser_ram_http_cache_path,
            sizeof(g_browser_ram_http_cache_path),
            "/dev/shmem/%s", cache_prefix);

    limit_bytes = (uint64_t)limit_mb * 1024u * 1024u;
    initial_bytes = browser_flat_shm_cache_size_capped(
            cache_prefix, limit_bytes, &namespace_available);
    if (!namespace_available) {
        app_log("GATE20_RAM_HTTP_CACHE enabled=0 reason=flat-shm-namespace-unavailable errno=%d path=/dev/shmem fallback_model=%d/%s",
                errno,
                g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model));
        g_browser_ram_http_cache_path[0] = '\0';
        return;
    }
    if (read_config_text(LOG_DIR "/ram-http-cache-persist.txt",
                "data/ram-http-cache-persist.txt",
                cache_persist_buf, sizeof(cache_persist_buf),
                &cache_persist_source)) {
        cache_persist = browser_text_is_true(cache_persist_buf);
    }
    if (!cache_persist) {
        uint64_t bytes_before = initial_bytes;
        bool cleared = browser_clear_flat_shm_cache(cache_prefix);
        uint64_t bytes_after = browser_flat_shm_cache_size_capped(
                cache_prefix, limit_bytes, NULL);

        app_log("GATE20_RAM_HTTP_CACHE_RESET persist=0 initial_bytes=%llu cleared=%d remaining_bytes=%llu source=%s scope=http+dom-cache scanner=qnx-reopen-per-mutation durable_data=cookies+localStorage+IndexedDB-preserved",
                (unsigned long long)bytes_before, cleared ? 1 : 0,
                (unsigned long long)bytes_after,
                cache_persist_source ?
                cache_persist_source : "default-off");
        if (!cleared) {
            app_log("GATE20_RAM_HTTP_CACHE enabled=0 reason=session-reset-failed path=%s fallback_model=%d/%s",
                    g_browser_ram_http_cache_path, g_browser_cache_model,
                    browser_cache_model_name(g_browser_cache_model));
            g_browser_ram_http_cache_path[0] = '\0';
            return;
        }
        initial_bytes = bytes_after;
    } else {
        app_log("GATE20_RAM_HTTP_CACHE_RESET persist=1 initial_bytes=%llu cleared=0 remaining_bytes=%llu source=%s scope=none durable_data=unchanged",
                (unsigned long long)initial_bytes,
                (unsigned long long)initial_bytes,
                cache_persist_source ? cache_persist_source : "config-on");
    }
    if (initial_bytes > limit_bytes) {
        bool cleared = browser_clear_flat_shm_cache(cache_prefix);
        app_log("GATE20_RAM_HTTP_CACHE_PRUNE initial_bytes=%llu limit_mb=%d cleared=%d policy=startup-only",
                (unsigned long long)initial_bytes, limit_mb,
                cleared ? 1 : 0);
        if (!cleared) {
            app_log("GATE20_RAM_HTTP_CACHE enabled=0 reason=prune-failed path=%s fallback_model=%d/%s",
                    g_browser_ram_http_cache_path,
                    g_browser_cache_model,
                    browser_cache_model_name(g_browser_cache_model));
            g_browser_ram_http_cache_path[0] = '\0';
            return;
        }
        initial_bytes = 0;
    }
    snprintf(capacity_env, sizeof(capacity_env), "%d", limit_mb);
    if (setenv("BB10_WPE_RAM_HTTP_CACHE_MB", capacity_env, 1) != 0) {
        app_log("GATE20_RAM_HTTP_CACHE enabled=0 reason=setenv errno=%d fallback_model=%d/%s",
                errno, g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model));
        g_browser_ram_http_cache_path[0] = '\0';
        return;
    }

    app_log("GATE0_WPE_CONFIG stage=ram-network-session-new-enter path=%s model=%d/%s engine=qnx-flat-shm-v1",
            g_browser_ram_http_cache_path, model,
            browser_cache_model_name(model));
    flush_runtime_logs_if_due(true);
    g_webkit_requested_network_session = g_webkit_network_session_new_fn(
            NULL, g_browser_ram_http_cache_path);
    app_log("GATE0_WPE_CONFIG stage=ram-network-session-new-return session=%p",
            g_webkit_requested_network_session);
    flush_runtime_logs_if_due(true);
    if (!g_webkit_requested_network_session) {
        app_log("GATE20_RAM_HTTP_CACHE enabled=0 reason=session-new-null path=%s fallback_model=%d/%s",
                g_browser_ram_http_cache_path,
                g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model));
        g_browser_ram_http_cache_path[0] = '\0';
        return;
    }

    g_browser_ram_http_cache_active = true;
    g_browser_cache_model = model;
    g_browser_cache_model_source = model_source ?
        model_source : "ram-http-cache-default-web-browser";
    app_log("GATE20_RAM_HTTP_CACHE enabled=1 path=%s prefix=%s initial_bytes=%llu limit_mb=%d model=%d/%s data_directory=default-persistent engine=qnx-flat-shm-v1 sources=%s,%s,%s",
            g_browser_ram_http_cache_path,
            cache_prefix,
            (unsigned long long)initial_bytes,
            limit_mb, g_browser_cache_model,
            browser_cache_model_name(g_browser_cache_model),
            enabled_source ? enabled_source : "default",
            model_source ? model_source : "default-web-browser",
            limit_source ? limit_source : "default-192");
}

/* b79/b81: pre-fault the runtime binaries. The b61-era "quiet deaths" decode
 * to a kernel bug: vm_pageio@301 panics inside devb-sdmmc while demand-
 * paging file-backed code pages (kring shows WPEWebProcess as the running
 * thread; two post-b78 deaths confirm neither app-side writes nor child-log
 * writes were the trigger). The 62MB libWPEWebKit is paged in 4KB at a time
 * as hydration first-touches cold code, so loads run a page-in storm right
 * through the buggy path. Reading every heavy binary once at startup moves
 * that storm to one calm, sequential pass; with ~1GB free the cache keeps
 * the pages and steady-state faults drop to ~zero. prefault-libs.txt=off
 * disables. b81 targets the canonical .so.3 runtime file: the bundle used to
 * contain three physical copies, while b79 warmed .so.3.20.7 and the loader
 * mapped a different inode named .so.3. */
static void browser_prefault_runtime(void)
{
    static const char *const relative_paths[] = {
        "lib/libWPEWebKit-2.0.so.1",
        /* Standalone JSC is a diagnostics-only runtime. Production WPE has
         * JSC in libWPEWebKit and never runs the startup smoke, so warming
         * the extra 10.6MB DSO only delays the first visible frame. */
        "lib/libicudata.so.66.1",
        "lib/libicui18n.so.66.1",
        "lib/libicuuc.so.66.1",
        "lib/libcairo.so.2",
        "lib/libpixman-1.so.42",
        "lib/libjpeg.so.8",
        "lib/libglib-2.0.so.0",
        "lib/libsoup-3.0.so.0",
        "lib/libnghttp2.so.38",
        "lib/libepoxy.so.0",
        "libexec/wpe-webkit-2.0/WPEWebProcess.bin",
        "libexec/wpe-webkit-2.0/WPENetworkProcess.bin",
        NULL
    };
    char cfg[16];
    const char *cfg_src = NULL;
    char path[512];
    static char buffer[262144];
    const char *const *rel;
    long long started_ms;
    long long total_bytes = 0;
    int files = 0;
    int misses = 0;

    if (read_config_text(LOG_DIR "/prefault-libs.txt", "data/prefault-libs.txt",
                cfg, sizeof(cfg), &cfg_src) &&
            (strcasecmp(cfg, "off") == 0 || cfg[0] == '0')) {
        app_log("GATE0_PREFAULT skipped source=%s", cfg_src ? cfg_src : "?");
        startup_timing_log("event=PREFAULT_SKIPPED source=%s",
                cfg_src ? cfg_src : "config-off");
        return;
    }
    {
        const char *home = getenv("HOME");
        const char *package_name = home ? package_name_from_home(home) : NULL;

        if (!package_name || !package_name[0]) {
            app_log("GATE0_PREFAULT skipped: HOME unset");
            startup_timing_log("event=PREFAULT_SKIPPED source=home-unset");
            return;
        }

    started_ms = now_ms();
    startup_timing_log("event=PREFAULT_START source=%s",
            cfg_src ? cfg_src : "default-on");
    for (rel = relative_paths; *rel; ++rel) {
        int fd;
        int open_errno;
        int read_errno = 0;
        ssize_t got;
        long long file_bytes = 0;
        long long file_started_ms = now_ms();

        snprintf(path, sizeof(path), "/apps/%s/native/%s", package_name, *rel);
        fd = open(path, O_RDONLY);
        if (fd < 0) {
            open_errno = errno;
            misses++;
            startup_timing_log("event=PREFAULT_FILE status=MISS path=%s errno=%d ms=%lld",
                    *rel, open_errno, now_ms() - file_started_ms);
            continue;
        }
        while ((got = read(fd, buffer, sizeof(buffer))) > 0) {
            file_bytes += got;
        }
        if (got < 0) {
            read_errno = errno;
        }
        close(fd);
        total_bytes += file_bytes;
        files++;
        startup_timing_log("event=PREFAULT_FILE status=%s path=%s bytes=%lld errno=%d ms=%lld",
                read_errno ? "PARTIAL" : "HIT", *rel, file_bytes, read_errno,
                now_ms() - file_started_ms);
    }
    }
    app_log("GATE0_PREFAULT files=%d mb=%lld ms=%lld webkit=libWPEWebKit-2.0.so.1",
            files, total_bytes >> 20, now_ms() - started_ms);
    startup_timing_log("event=PREFAULT_DONE hits=%d misses=%d bytes=%lld ms=%lld",
            files, misses, total_bytes, now_ms() - started_ms);
}

static bool e1_text_is_false(const char *text)
{
    return text && (!strcasecmp(text, "0") ||
            !strcasecmp(text, "false") ||
            !strcasecmp(text, "no") ||
            !strcasecmp(text, "off") ||
            !strcasecmp(text, "disabled"));
}

static bool e1_boolean_setting(const char *key, bool default_value)
{
    char shared_path[192];
    char sandbox_path[128];
    char value[32];
    const char *source = NULL;

    snprintf(shared_path, sizeof(shared_path), "%s/%s.txt", LOG_DIR, key);
    snprintf(sandbox_path, sizeof(sandbox_path), "data/%s.txt", key);
    if (!read_config_text(shared_path, sandbox_path,
                value, sizeof(value), &source))
        return default_value;
    if (browser_text_is_true(value))
        return true;
    if (e1_text_is_false(value))
        return false;
    app_log("GATE21_E1_SETTING_INVALID key=%s fallback=%s source=%s",
            key, default_value ? "on" : "off",
            source ? source : "unknown");
    return default_value;
}

static long e1_integer_setting(const char *key, long default_value,
        long minimum, long maximum)
{
    char shared_path[192];
    char sandbox_path[128];
    char value[32];
    const char *source = NULL;
    char *end = NULL;
    long parsed;

    snprintf(shared_path, sizeof(shared_path), "%s/%s.txt", LOG_DIR, key);
    snprintf(sandbox_path, sizeof(sandbox_path), "data/%s.txt", key);
    if (!read_config_text(shared_path, sandbox_path,
                value, sizeof(value), &source))
        return default_value;
    errno = 0;
    parsed = strtol(value, &end, 10);
    if (errno || end == value || *end || parsed < minimum || parsed > maximum) {
        app_log("GATE21_E1_SETTING_INVALID key=%s fallback=%ld source=%s",
                key, default_value, source ? source : "unknown");
        return default_value;
    }
    return parsed;
}

static long e1_worker_microtask_budget(void)
{
    long budget = e1_integer_setting("worker-microtask-budget", 0, 0, 512);

    if (budget == 0 || budget == 128 || budget == 256 || budget == 512)
        return budget;
    app_log("GATE21_E1_SETTING_INVALID key=worker-microtask-budget fallback=0 allowed=0,128,256,512");
    return 0;
}

static void e1_set_integer_environment(const char *name, long value)
{
    char text[32];

    snprintf(text, sizeof(text), "%ld", value);
    setenv(name, text, 1);
}

static ssize_t e1_pwrite_fixed_slot(int fd, const void *buffer,
        size_t size, off_t offset)
{
    ssize_t written = -1;
    int attempt;

    for (attempt = 0; attempt < 3; ++attempt) {
        errno = 0;
        written = pwrite(fd, buffer, size, offset);
        if (written == (ssize_t)size)
            return written;
        if (written < 0 && errno != EINTR && errno != EAGAIN)
            break;
    }
    return written;
}

/*
 * E1 is compiled into one engine so every experimental branch must remain a
 * process-start setting. The packaged defaults below reproduce the B140
 * baseline; a test opts into one candidate at a time and restarts the app.
 * The allocator transport name is deliberately not the engine selector:
 * wpe-process-env-wrapper maps it only for WPEWebProcess.
 */
static void configure_e1_runtime_environment(void)
{
    char allocator[16] = "system";
    char shared_path[192];
    char sandbox_path[128];
    char allocator_value[32];
    const char *allocator_source = NULL;
    bool mimalloc_collect;
    long worker_budget;
    bool messageport_coalescing;
    long style_cache_entries;
    long selector_cache_entries;
    bool preserve_dom_cache_hits;
    bool large_image_async_visible;
    bool loading_visible_tiles_only;
    bool loading_style_frame_coalesce;
    bool render_timer_fallback;
    bool keyboard_requested;
    bool keyboard_visible_paint;
    bool keyboard_force_render;
    bool keyboard_metrics;
    long keyboard_event_match_ms;
    long keyboard_present_max_age_ms;
    long keyboard_visible_tile_budget;
    long keyboard_page_animation_frame_ms;
    bool phase_telemetry;
    long phase_report_ms;

    snprintf(shared_path, sizeof(shared_path),
            "%s/webprocess-allocator.txt", LOG_DIR);
    snprintf(sandbox_path, sizeof(sandbox_path),
            "data/webprocess-allocator.txt");
    if (read_config_text(shared_path, sandbox_path,
                allocator_value, sizeof(allocator_value),
                &allocator_source)) {
        if (!strcasecmp(allocator_value, "system")) {
            snprintf(allocator, sizeof(allocator), "system");
        } else if (!strcasecmp(allocator_value, "mimalloc")) {
            snprintf(allocator, sizeof(allocator), "mimalloc");
        } else {
            app_log("GATE21_E1_SETTING_INVALID key=webprocess-allocator fallback=system source=%s",
                    allocator_source ? allocator_source : "unknown");
        }
    }

    mimalloc_collect = e1_boolean_setting("mimalloc-collect", false);
    worker_budget = e1_worker_microtask_budget();
    messageport_coalescing =
        e1_boolean_setting("messageport-handler-coalescing", false);
    style_cache_entries =
        e1_integer_setting("style-dedup-cache-entries", 1024, 1024, 4096);
    selector_cache_entries =
        e1_integer_setting("selector-query-cache-entries", 512, 512, 2048);
    preserve_dom_cache_hits =
        e1_boolean_setting("dom-cache-preserve-hits", false);
    large_image_async_visible =
        e1_boolean_setting("large-image-async-visible", false);
    loading_visible_tiles_only =
        e1_boolean_setting("loading-visible-tiles-only", false);
    loading_style_frame_coalesce =
        e1_boolean_setting("loading-style-frame-coalesce", false);
    render_timer_fallback =
        e1_boolean_setting("qnx-render-timer-fallback", false);

    keyboard_requested = e1_boolean_setting("keyboard-priority", false);
    keyboard_visible_paint =
        e1_boolean_setting("keyboard-visible-paint", false);
    keyboard_force_render =
        e1_boolean_setting("keyboard-force-render", false);
    keyboard_metrics = e1_boolean_setting("keyboard-metrics", false);
    keyboard_event_match_ms =
        e1_integer_setting("keyboard-event-match-ms", 32, 4, 100);
    keyboard_present_max_age_ms = e1_integer_setting(
            "keyboard-present-max-age-ms", 1500, 250, 5000);
    keyboard_visible_tile_budget =
        e1_integer_setting("keyboard-visible-tile-budget", 2, 1, 2);
    keyboard_page_animation_frame_ms =
        e1_integer_setting("keyboard-page-animation-frame-ms", 16, 16, 33);

    phase_telemetry =
        e1_boolean_setting("webcore-phase-telemetry", false);
    phase_report_ms =
        e1_integer_setting("webcore-phase-report-ms", 5000, 1000, 60000);

    /*
     * Never expose the real selector to the UI or NetworkProcess. A stale
     * inherited value must not turn the app's own WTF allocator into an
     * unvalidated cross-DSO interposition experiment.
     */
    unsetenv("BB10_WPE_PROCESS_ALLOCATOR");
    unsetenv("BB10_WPE_MIMALLOC_COLLECT");
    unsetenv("LD_PRELOAD");
    setenv("BB10_WPE_WEBPROCESS_ALLOCATOR", allocator, 1);
    setenv("BB10_WPE_WEBPROCESS_MIMALLOC_COLLECT",
            mimalloc_collect ? "1" : "0", 1);

    e1_set_integer_environment("BB10_WPE_WORKER_MICROTASK_BUDGET",
            worker_budget);
    setenv("BB10_WPE_MESSAGEPORT_HANDLER_COALESCING",
            messageport_coalescing ? "1" : "0", 1);
    e1_set_integer_environment("BB10_WPE_STYLE_DEDUP_CACHE_ENTRIES",
            style_cache_entries);
    e1_set_integer_environment("BB10_WPE_SELECTOR_QUERY_CACHE_ENTRIES",
            selector_cache_entries);
    setenv("BB10_WPE_DOM_CACHE_PRESERVE_HITS",
            preserve_dom_cache_hits ? "1" : "0", 1);
    setenv("BB10_WPE_LARGE_IMAGE_ASYNC_VISIBLE",
            large_image_async_visible ? "1" : "0", 1);
    setenv("BB10_WPE_LOADING_VISIBLE_TILES_ONLY",
            loading_visible_tiles_only ? "1" : "0", 1);
    setenv("BB10_WPE_LOADING_STYLE_FRAME_COALESCE",
            loading_style_frame_coalesce ? "1" : "0", 1);
    setenv("BB10_WPE_QNX_RENDER_TIMER_FALLBACK",
            render_timer_fallback ? "1" : "0", 1);

    if (keyboard_requested || keyboard_metrics) {
        char zero_state[WPE_KEYBOARD_STATE_RECORD_SIZE] = { 0 };
        int state_errno = 0;
        ssize_t state_bytes = -1;

        snprintf(g_wpe_keyboard_state_file,
                sizeof(g_wpe_keyboard_state_file),
                "/dev/shmem/bb10browser-keyboard-%ld.state",
                (long)getpid());
        g_wpe_keyboard_state_fd = open(g_wpe_keyboard_state_file,
                O_WRONLY | O_CREAT | O_TRUNC, 0666);
        if (g_wpe_keyboard_state_fd < 0) {
            state_errno = errno;
        } else if (fchmod(g_wpe_keyboard_state_fd, 0666) != 0) {
            state_errno = errno;
        } else {
            state_bytes = e1_pwrite_fixed_slot(g_wpe_keyboard_state_fd,
                    zero_state, sizeof(zero_state), 0);
            if (state_bytes != (ssize_t)sizeof(zero_state))
                state_errno = errno ? errno : EIO;
            else if (fcntl(g_wpe_keyboard_state_fd,
                        F_SETFD, FD_CLOEXEC) != 0)
                state_errno = errno;
        }
        if (state_errno) {
            if (g_wpe_keyboard_state_fd >= 0)
                close(g_wpe_keyboard_state_fd);
            g_wpe_keyboard_state_fd = -1;
            unlink(g_wpe_keyboard_state_file);
            g_wpe_keyboard_state_file[0] = '\0';
            app_log("GATE21_E1_KEYBOARD_STATE_INIT_FAIL expected_bytes=%d actual_bytes=%ld errno=%d %s",
                    WPE_KEYBOARD_STATE_RECORD_SIZE, (long)state_bytes,
                    state_errno, strerror(state_errno));
        }
    }
    g_e1_keyboard_observation_enabled =
        (keyboard_requested || keyboard_metrics) &&
        g_wpe_keyboard_state_fd >= 0;
    if (!g_e1_keyboard_observation_enabled)
        keyboard_metrics = false;

    if (keyboard_metrics) {
        int metrics_fd;
        int metrics_errno = 0;

        snprintf(g_wpe_keyboard_metrics_file,
                sizeof(g_wpe_keyboard_metrics_file),
                "/dev/shmem/bb10browser-keyboard-%ld.metrics",
                (long)getpid());
        metrics_fd = open(g_wpe_keyboard_metrics_file,
                O_WRONLY | O_CREAT | O_TRUNC | O_APPEND, 0666);
        if (metrics_fd < 0)
            metrics_errno = errno;
        else if (fchmod(metrics_fd, 0666) != 0)
            metrics_errno = errno;
        if (metrics_fd >= 0)
            close(metrics_fd);
        if (metrics_errno) {
            unlink(g_wpe_keyboard_metrics_file);
            g_wpe_keyboard_metrics_file[0] = '\0';
            keyboard_metrics = false;
            app_log("GATE21_E1_KEYBOARD_METRICS_INIT_FAIL errno=%d %s",
                    metrics_errno, strerror(metrics_errno));
        }
    }
    if (!keyboard_requested && !keyboard_metrics) {
        if (g_wpe_keyboard_state_fd >= 0)
            close(g_wpe_keyboard_state_fd);
        g_wpe_keyboard_state_fd = -1;
        if (g_wpe_keyboard_state_file[0])
            unlink(g_wpe_keyboard_state_file);
        g_wpe_keyboard_state_file[0] = '\0';
    }
    g_e1_keyboard_observation_enabled =
        (keyboard_requested || keyboard_metrics) &&
        g_wpe_keyboard_state_fd >= 0;
    g_e1_keyboard_priority_enabled =
        keyboard_requested && g_e1_keyboard_observation_enabled;
    if (!g_e1_keyboard_priority_enabled) {
        keyboard_visible_paint = false;
        keyboard_force_render = false;
    }

    setenv("BB10_WPE_KEYBOARD_PRIORITY",
            g_e1_keyboard_priority_enabled ? "1" : "0", 1);
    setenv("BB10_WPE_KEYBOARD_VISIBLE_PAINT",
            keyboard_visible_paint ? "1" : "0", 1);
    setenv("BB10_WPE_KEYBOARD_FORCE_RENDER",
            keyboard_force_render ? "1" : "0", 1);
    setenv("BB10_WPE_KEYBOARD_METRICS",
            keyboard_metrics ? "1" : "0", 1);
    e1_set_integer_environment("BB10_WPE_KEYBOARD_INTERACTION_MS",
            g_keyboard_interaction_ms);
    e1_set_integer_environment("BB10_WPE_KEYBOARD_EVENT_MATCH_MS",
            keyboard_event_match_ms);
    e1_set_integer_environment("BB10_WPE_KEYBOARD_PRESENT_MAX_AGE_MS",
            keyboard_present_max_age_ms);
    e1_set_integer_environment("BB10_WPE_KEYBOARD_VISIBLE_TILE_BUDGET",
            keyboard_visible_tile_budget);
    e1_set_integer_environment("BB10_WPE_KEYBOARD_PAGE_ANIMATION_FRAME_MS",
            keyboard_page_animation_frame_ms);
    if (g_e1_keyboard_observation_enabled) {
        setenv("BB10_WPE_KEYBOARD_STATE_FILE",
                g_wpe_keyboard_state_file, 1);
    } else {
        unsetenv("BB10_WPE_KEYBOARD_STATE_FILE");
    }
    if (keyboard_metrics) {
        setenv("BB10_WPE_KEYBOARD_METRICS_FILE",
                g_wpe_keyboard_metrics_file, 1);
    } else {
        unsetenv("BB10_WPE_KEYBOARD_METRICS_FILE");
    }

    setenv("BB10_WPE_WEBCORE_PHASE_TELEMETRY",
            phase_telemetry ? "1" : "0", 1);
    e1_set_integer_environment("BB10_WPE_WEBCORE_PHASE_REPORT_MS",
            phase_report_ms);

    app_log("GATE21_E1_RUNTIME allocator=%s mimalloc_collect=%d worker_budget=%ld messageport_coalescing=%d style_cache=%ld selector_cache=%ld preserve_hits=%d large_image_async=%d visible_tiles_only=%d style_frame_coalesce=%d timer_fallback=%d keyboard=%d keyboard_observation=%d keyboard_state_bytes=%d keyboard_offsets=%d,%d,%d keyboard_ms=%d,%ld,%ld keyboard_tiles=%ld keyboard_frame_ms=%ld keyboard_visible=%d keyboard_force=%d keyboard_metrics=%d phase_telemetry=%d phase_report_ms=%ld defaults=baseline-opt-in",
            allocator, mimalloc_collect ? 1 : 0, worker_budget,
            messageport_coalescing ? 1 : 0, style_cache_entries,
            selector_cache_entries, preserve_dom_cache_hits ? 1 : 0,
            large_image_async_visible ? 1 : 0,
            loading_visible_tiles_only ? 1 : 0,
            loading_style_frame_coalesce ? 1 : 0,
            render_timer_fallback ? 1 : 0,
            g_e1_keyboard_priority_enabled ? 1 : 0,
            g_e1_keyboard_observation_enabled ? 1 : 0,
            WPE_KEYBOARD_STATE_RECORD_SIZE,
            WPE_KEYBOARD_INPUT_OFFSET, WPE_KEYBOARD_COMMIT_OFFSET,
            WPE_KEYBOARD_ACK_OFFSET,
            g_keyboard_interaction_ms, keyboard_event_match_ms,
            keyboard_present_max_age_ms, keyboard_visible_tile_budget,
            keyboard_page_animation_frame_ms,
            keyboard_visible_paint ? 1 : 0,
            keyboard_force_render ? 1 : 0,
            keyboard_metrics ? 1 : 0,
            phase_telemetry ? 1 : 0, phase_report_ms);
}

static void configure_wpe_child_environment(void)
{
    const char *home = getenv("HOME");
    const char *package_name = package_name_from_home(home);
    const char *old_library_path = getenv("LD_LIBRARY_PATH");
    char native_dir[512];
    char lib_dir[640];
    char exec_dir[640];
    char web_process[768];
    char network_process[768];
    char library_path[1200];
    char gio_modules_dir[768];
    char ca_cert_file[768];
    char shared_ca_cert_file[768];
    char wpe_lib_runtime_dir[768];
    char wpe_libexec_runtime_dir[768];
    char injected_bundle[900];
    char injected_bundle_dir[900];
    char dbus_session_address[900];
    char dbus_system_address[900];
    char xdg_cache_home[768];
    char fontconfig_cache_dir[900];
    char wpe_window_group[64];
    char wpe_web_x[16];
    char wpe_web_y[16];
    char wpe_web_width[16];
    char wpe_web_height[16];
    char wpe_display_width[16];
    char wpe_display_height[16];
    const char *active_locale;
    int tmp_mkdir_rc;
    int tmp_mkdir_errno;

    if (!package_name) {
        app_log("wpe env skipped: HOME unset");
        return;
    }

    /* b95: QNX exposes no usable locale catalogue on these devices, so
     * LANG=ko_KR.UTF-8 alone falls back to the C locale. LANGUAGE still feeds
     * GLib/WebKit's preferred-language path and is safe to pass to every
     * child; the document-start companion below covers navigator.language. */
    {
        char language_buf[32];
        const char *language_source = NULL;

        if (read_config_text(LANGUAGE_FILE, SANDBOX_LANGUAGE_FILE,
                    language_buf, sizeof(language_buf), &language_source)) {
            if (strcasecmp(language_buf, "en") == 0 ||
                    strcasecmp(language_buf, "en-US") == 0 ||
                    strcasecmp(language_buf, "en_US") == 0) {
                snprintf(g_browser_language, sizeof(g_browser_language), "en-US");
                snprintf(g_browser_language_env, sizeof(g_browser_language_env),
                        "en_US:en");
            } else if (strcasecmp(language_buf, "ko") != 0 &&
                    strcasecmp(language_buf, "ko-KR") != 0 &&
                    strcasecmp(language_buf, "ko_KR") != 0) {
                app_log("GATE5_LANGUAGE_INVALID raw=%s fallback=ko-KR",
                        language_buf);
            }
        }
        setenv("LANGUAGE", g_browser_language_env, 1);
        app_log("GATE5_LANGUAGE_CONFIG requested=%s language_env=%s source=%s",
                g_browser_language, g_browser_language_env,
                language_source ? language_source : "default-ko-KR");
    }

    {
        char cover_buf[16];
        const char *cover_source = NULL;

        g_loading_cover_fcp_enabled = true;
        if (read_config_text(COVER_FCP_FILE, SANDBOX_COVER_FCP_FILE,
                    cover_buf, sizeof(cover_buf), &cover_source)) {
            if (strcasecmp(cover_buf, "1") == 0 ||
                    strcasecmp(cover_buf, "true") == 0 ||
                    strcasecmp(cover_buf, "yes") == 0 ||
                    strcasecmp(cover_buf, "on") == 0 ||
                    strcasecmp(cover_buf, "auto") == 0) {
                g_loading_cover_fcp_enabled = true;
            } else if (strcasecmp(cover_buf, "0") == 0 ||
                    strcasecmp(cover_buf, "false") == 0 ||
                    strcasecmp(cover_buf, "no") == 0 ||
                    strcasecmp(cover_buf, "off") == 0) {
                g_loading_cover_fcp_enabled = false;
            } else {
                app_log("GATE0_LOADING_COVER_FCP_INVALID raw=%s fallback=on",
                        cover_buf);
            }
        }
        app_log("GATE0_LOADING_COVER_FCP enabled=%d source=%s",
                g_loading_cover_fcp_enabled ? 1 : 0,
                cover_source ? cover_source : "default-on");
    }

    {
        char progressive_buf[16];
        const char *progressive_source = NULL;

        g_progressive_white_loading_enabled = true;
        if (read_config_text(LOG_DIR "/progressive-white-loading.txt",
                    "data/progressive-white-loading.txt",
                    progressive_buf, sizeof(progressive_buf),
                    &progressive_source)) {
            g_progressive_white_loading_enabled =
                browser_text_is_true(progressive_buf);
        }
        app_log("GATE0_PROGRESSIVE_WHITE enabled=%d source=%s mode=cover-to-commit",
                g_progressive_white_loading_enabled ? 1 : 0,
                progressive_source ? progressive_source : "default-on");
    }

    {
        char poll_buf[16];
        const char *poll_source = NULL;

        if (read_config_text(LOG_DIR "/loading-cover-poll-ms.txt",
                    "data/loading-cover-poll-ms.txt",
                    poll_buf, sizeof(poll_buf), &poll_source)) {
            char *end = NULL;
            long parsed = strtol(poll_buf, &end, 10);

            if (end != poll_buf && *end == '\0' && parsed >= 100 && parsed <= 2000) {
                g_loading_paint_probe_interval_ms = (int)parsed;
            } else {
                app_log("GATE0_LOADING_COVER_POLL_INVALID raw=%s fallback_ms=500",
                        poll_buf);
            }
        }
        app_log("GATE0_LOADING_COVER_POLL interval_ms=%d source=%s",
                g_loading_paint_probe_interval_ms,
                poll_source ? poll_source : "default");
    }

    snprintf(native_dir, sizeof(native_dir), "/apps/%s/native", package_name);
    snprintf(lib_dir, sizeof(lib_dir), "%s/lib", native_dir);
    snprintf(exec_dir, sizeof(exec_dir), "%s/libexec/wpe-webkit-2.0", native_dir);
    snprintf(gio_modules_dir, sizeof(gio_modules_dir), "%s/gio/modules", lib_dir);
    snprintf(ca_cert_file, sizeof(ca_cert_file), "%s/cacert.pem", lib_dir);
    snprintf(shared_ca_cert_file, sizeof(shared_ca_cert_file), "%s", SHARED_CA_CERT_FILE);
    snprintf(web_process, sizeof(web_process), "%s/WPEWebProcess", exec_dir);
    snprintf(network_process, sizeof(network_process), "%s/WPENetworkProcess", exec_dir);
    snprintf(wpe_lib_runtime_dir, sizeof(wpe_lib_runtime_dir), "%s/wpe-webkit-2.0", lib_dir);
    snprintf(wpe_libexec_runtime_dir, sizeof(wpe_libexec_runtime_dir), "%s/libexec/wpe-webkit-2.0", native_dir);
    snprintf(injected_bundle, sizeof(injected_bundle), "%s/injected-bundle/libWPEInjectedBundle.so", wpe_lib_runtime_dir);
    snprintf(injected_bundle_dir, sizeof(injected_bundle_dir), "%s/injected-bundle", wpe_lib_runtime_dir);

    if (old_library_path && old_library_path[0]) {
        snprintf(library_path, sizeof(library_path), "%s:%s", lib_dir, old_library_path);
    } else {
        snprintf(library_path, sizeof(library_path), "%s", lib_dir);
    }

    setenv("LD_LIBRARY_PATH", library_path, 1);
    setenv("WEBKIT_EXEC_PATH", exec_dir, 1);
    setenv("WEBKIT_INJECTED_BUNDLE_PATH", injected_bundle_dir, 1);
    setenv("WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS", "1", 0);
    {
        /* b13: backend frame timing plus WebCore FBO/error chronology is
         * opt-in. Keep it off for normal 60fps use because per-frame logging
         * changes the timing being measured; enable it for a bounded capture
         * with diagnostic-trace.txt=on. */
        char trace_buf[16];
        const char *trace_source = NULL;
        bool trace_enabled = false;

        if (read_config_text(LOG_DIR "/diagnostic-trace.txt",
                    "data/diagnostic-trace.txt",
                    trace_buf, sizeof(trace_buf), &trace_source)) {
            trace_enabled = trace_buf[0] == '1' ||
                strcasecmp(trace_buf, "on") == 0 ||
                strcasecmp(trace_buf, "yes") == 0 ||
                strcasecmp(trace_buf, "true") == 0;
        }
        setenv("BB10_WPE_DIAGNOSTIC_TRACE", trace_enabled ? "1" : "0", 1);
        /* V8 scroll-pipeline stderr timing uses the same explicit diagnostic
         * knob. RAM-only interaction metrics remain independent and do not
         * turn per-frame stderr logging back on. */
        setenv("BB10_WPE_SCROLL_TRACE", trace_enabled ? "1" : "0", 1);
        setenv("BB10_WPE_QNX_INTERACTIVE_QOS_TRACE",
                trace_enabled ? "1" : "0", 1);
        app_log("GATE9_WPE_DIAGNOSTIC_TRACE enabled=%d source=%s",
                trace_enabled ? 1 : 0,
                trace_source ? trace_source : "default-off");
    }
    {
        char enabled_buf[16] = "on";
        char priority_buf[16] = "11";
        char fifo_buf[16] = "on";
        const char *enabled_source = NULL;
        const char *priority_source = NULL;
        const char *fifo_source = NULL;
        bool enabled = true;
        bool prefer_fifo = true;

        if (read_config_text(LOG_DIR "/qnx-interactive-qos.txt",
                    "data/qnx-interactive-qos.txt", enabled_buf,
                    sizeof(enabled_buf), &enabled_source))
            enabled = browser_text_is_true(enabled_buf);
        if (read_config_text(LOG_DIR "/qnx-interactive-priority.txt",
                    "data/qnx-interactive-priority.txt", priority_buf,
                    sizeof(priority_buf), &priority_source)) {
            char *end = NULL;
            long parsed = strtol(priority_buf, &end, 10);
            if (end == priority_buf || *end || parsed < 10 || parsed > 63)
                snprintf(priority_buf, sizeof(priority_buf), "11");
        } else
            snprintf(priority_buf, sizeof(priority_buf), "11");
        if (read_config_text(LOG_DIR "/qnx-interactive-fifo.txt",
                    "data/qnx-interactive-fifo.txt", fifo_buf,
                    sizeof(fifo_buf), &fifo_source))
            prefer_fifo = browser_text_is_true(fifo_buf);

        setenv("BB10_WPE_QNX_INTERACTIVE_QOS", enabled ? "1" : "0", 1);
        setenv("BB10_WPE_QNX_INTERACTIVE_PRIORITY", priority_buf, 1);
        setenv("BB10_WPE_QNX_INTERACTIVE_FIFO",
                prefer_fifo ? "1" : "0", 1);
        app_log("GATE12_QNX_INTERACTIVE_QOS enabled=%d priority=%s fifo=%d sources=%s,%s,%s",
                enabled ? 1 : 0, priority_buf, prefer_fifo ? 1 : 0,
                enabled_source ? enabled_source : "default-on",
                priority_source ? priority_source : "default-11",
                fifo_source ? fifo_source : "default-on");
    }
    /* The integrated 2.44.4 engine contains the ARM baseline and DFG tiers,
     * QNX icache invalidation, and the ARM OfflineASM path. Cold Naver A/B
     * showed that compiling during hydration costs more than it saves, so
     * every JIT tier is safe-off unless an explicit experiment selects it.
     * RegExp/FTL remain off independently. */
    {
        /* jsc-jit.txt takes off | on/baseline | dfg. An explicit on/baseline
         * selects baseline-only. Polling traps remain enabled whenever any
         * JIT tier is active. */
        char jit_buf[16];
        char regexp_buf[16];
        char concurrent_buf[16];
        char webassembly_buf[16];
        const char *jit_source = NULL;
        const char *regexp_source = NULL;
        const char *concurrent_source = NULL;
        const char *webassembly_source = NULL;
        bool jit_on = false;
        bool jit_dfg = false;
        bool regexp_jit = false;
        bool concurrent_jit = true;
        /* QNX ARM32 builds compile JSC without ENABLE_JIT. Exposing the
         * WebAssembly LLInt in that configuration leaves its internal callee
         * table empty and crashes WPEWebProcess on module instantiation.
         * Keep the capability disabled by default; the file knob remains only
         * for isolated engine experiments that deliberately rebuild JSC. */
        bool webassembly = false;

        if (read_config_text(LOG_DIR "/jsc-jit.txt", "data/jsc-jit.txt",
                    jit_buf, sizeof(jit_buf), &jit_source)) {
            if (strcasecmp(jit_buf, "off") == 0 || jit_buf[0] == '0') {
                jit_on = false;
                jit_dfg = false;
            } else if (strcasecmp(jit_buf, "dfg") == 0) {
                jit_on = true;
                jit_dfg = true;
            } else if (strcasecmp(jit_buf, "baseline") == 0 ||
                    strcasecmp(jit_buf, "on") == 0 ||
                    browser_text_is_true(jit_buf)) {
                jit_on = true;
                jit_dfg = false;
            } else {
                jit_on = false;
                jit_dfg = false;
                app_log("GATE8_JSC_JIT_INVALID raw=%s fallback=off",
                        jit_buf);
            }
        }
        if (read_config_text(LOG_DIR "/jsc-regexp-jit.txt",
                    "data/jsc-regexp-jit.txt",
                    regexp_buf, sizeof(regexp_buf), &regexp_source))
            regexp_jit = browser_text_is_true(regexp_buf);
        if (read_config_text(LOG_DIR "/jsc-concurrent-jit.txt",
                    "data/jsc-concurrent-jit.txt",
                    concurrent_buf, sizeof(concurrent_buf), &concurrent_source))
            concurrent_jit = browser_text_is_true(concurrent_buf);
        if (read_config_text(LOG_DIR "/webassembly.txt",
                    "data/webassembly.txt",
                    webassembly_buf, sizeof(webassembly_buf), &webassembly_source))
            webassembly = browser_text_is_true(webassembly_buf);
        setenv("JSC_useJIT", jit_on ? "true" : "false", 1);
        setenv("JSC_useBaselineJIT", jit_on ? "true" : "false", 1);
        setenv("JSC_usePollingTraps", jit_on ? "true" : "false", 1);
        setenv("JSC_useDFGJIT", (jit_on && jit_dfg) ? "true" : "false", 1);
        setenv("JSC_useFTLJIT", "false", 1);
        setenv("JSC_useOMGJIT", "false", 1);
        setenv("JSC_useRegExpJIT", (jit_on && regexp_jit) ? "true" : "false", 1);
        setenv("JSC_useConcurrentJIT", (jit_on && concurrent_jit) ? "true" : "false", 1);
        setenv("JSC_useWebAssembly", webassembly ? "true" : "false", 1);
        /* JSC 2.44's non-Cocoa environment parser assigns canonical option
         * values without setting the overridden bit. QNX ARM32 later runs
         * disableAllJITOptions(), which hides WebAssembly unless that bit is
         * set. The public alias goes through Options::setOption() and records
         * the override while preserving the same on/off knob semantics. */
        setenv("JSC_enableWebAssembly", webassembly ? "true" : "false", 1);
        /* QNX ARM32 uses bounds-checked Wasm LLInt only. It has neither the
         * 4GiB virtual-address fast-memory model nor a proven Wasm fault
         * signal handler, and the generic ARM header is patched not to build
         * BBQ/OMG. Keep the matching runtime tiers explicit. */
        setenv("JSC_useWebAssemblyFastMemory", "false", 1);
        setenv("JSC_useWasmFaultSignalHandler", "false", 1);
        setenv("JSC_useWasmLLInt", webassembly ? "true" : "false", 1);
        setenv("JSC_useWasmIPInt", "false", 1);
        setenv("JSC_useBBQJIT", "false", 1);
        setenv("JSC_useOMGJIT", "false", 1);
        setenv("JSC_useWebAssemblyOSR", "false", 1);
        setenv("JSC_wasmLLIntTiersUpToBBQ", "false", 1);
        setenv("JSC_useWasmLLIntPrologueOSR", "false", 1);
        setenv("JSC_useWasmLLIntLoopOSR", "false", 1);
        setenv("JSC_useWasmLLIntEpilogueOSR", "false", 1);
        setenv("JSC_useWasmIPIntPrologueOSR", "false", 1);
        setenv("JSC_useWasmIPIntLoopOSR", "false", 1);
        setenv("JSC_useWasmIPIntEpilogueOSR", "false", 1);
        setenv("JSC_useWebAssemblyThreading", "false", 1);
        setenv("JSC_useSharedArrayBuffer", "false", 1);
        setenv("JSC_useWebAssemblySIMD", "false", 1);
        setenv("JSC_useWebAssemblyRelaxedSIMD", "false", 1);
        setenv("JSC_numberOfWasmCompilerThreads", "1", 1);
        /* b66: JSC_watchdog removed - it armed an 8s timer in the APP
         * process's smoke-test VM too, which fired into the idle VM and
         * segfaulted the app ~9.8s after launch (b65 was unlaunchable). */
        app_log("GATE8_JSC_JIT baseline=%d dfg=%d regexp=%d concurrent=%d wasm=%d jit_source=%s regexp_source=%s concurrent_source=%s wasm_source=%s",
                jit_on ? 1 : 0, (jit_on && jit_dfg) ? 1 : 0,
                (jit_on && regexp_jit) ? 1 : 0,
                (jit_on && concurrent_jit) ? 1 : 0,
                webassembly ? 1 : 0,
                jit_source ? jit_source : "default-off",
                regexp_source ? regexp_source : "default-off",
                concurrent_source ? concurrent_source : "default-on",
                webassembly_source ? webassembly_source : "default-off");
        startup_timing_log("event=JSC_CONFIG baseline=%d dfg=%d regexp=%d concurrent=%d wasm=%d",
                jit_on ? 1 : 0, (jit_on && jit_dfg) ? 1 : 0,
                (jit_on && regexp_jit) ? 1 : 0,
                (jit_on && concurrent_jit) ? 1 : 0,
                webassembly ? 1 : 0);
    }
    {
        /* Diagnostic only. Compile-time reporting is disabled by default
         * because child stderr volume and formatting perturb load timing. */
        char report_buf[24];
        const char *report_source = NULL;
        bool report_baseline = false;
        bool report_dfg = false;

        if (read_config_text(LOG_DIR "/jsc-compile-report.txt",
                    "data/jsc-compile-report.txt",
                    report_buf, sizeof(report_buf), &report_source)) {
            if (strcasecmp(report_buf, "baseline") == 0) {
                report_baseline = true;
            } else if (strcasecmp(report_buf, "dfg") == 0) {
                report_dfg = true;
            } else if (strcasecmp(report_buf, "all") == 0 ||
                    browser_text_is_true(report_buf)) {
                report_baseline = true;
                report_dfg = true;
            }
        }
        setenv("JSC_reportBaselineCompileTimes",
                report_baseline ? "true" : "false", 1);
        setenv("JSC_reportDFGCompileTimes",
                report_dfg ? "true" : "false", 1);
        app_log("GATE8_JSC_COMPILE_REPORT baseline=%d dfg=%d source=%s",
                report_baseline ? 1 : 0, report_dfg ? 1 : 0,
                report_source ? report_source : "default-off");
    }
    {
        /* b136: JSC sampling profiler switch. The engine carries
         * ENABLE_SAMPLING_PROFILER since the sampling-profiler-v1 lineage but
         * the runtime default stays off. With a path set, every VM registers
         * an atexit dump (VM.cpp registerForReportAtExit), so the report
         * survives the SIGTERM-driven harness stop as long as the WebProcess
         * leaves through exit(). Output lands in
         * /dev/shmem/JSCSampilingProfile-*.txt (the filename typo is
         * upstream's). Diagnostic only - never ship enabled. */
        char profiler_buf[16];
        const char *profiler_source = NULL;
        bool profiler_on = false;

        if (read_config_text(LOG_DIR "/sampling-profiler.txt",
                    "data/sampling-profiler.txt",
                    profiler_buf, sizeof(profiler_buf), &profiler_source))
            profiler_on = browser_text_is_true(profiler_buf);
        if (profiler_on) {
            setenv("JSC_useSamplingProfiler", "true", 1);
            setenv("JSC_samplingProfilerPath", "/dev/shmem", 1);
        } else {
            unsetenv("JSC_useSamplingProfiler");
            unsetenv("JSC_samplingProfilerPath");
        }
        app_log("GATE8_SAMPLING_PROFILER enabled=%d path=/dev/shmem source=%s",
                profiler_on ? 1 : 0,
                profiler_source ? profiler_source : "default-off");
    }
    {
        /*
         * Keep GC controls explicit and reversible for Worker A/B tests, but
         * preserve JSC's platform defaults unless the operator selects on/off
         * or a marker count. Repeated Telegram captures proved that concurrent
         * GC is already disabled by JSC on ARM32 and that forcing one marker
         * does not release the stuck Worker dispatch. A product-wide override
         * would therefore cost GC throughput without fixing the failure.
         */
        char concurrent_gc_buf[16];
        char gc_markers_buf[16];
        const char *concurrent_gc_source = NULL;
        const char *gc_markers_source = NULL;
        static char gc_markers_env[16];
        bool concurrent_gc_override = false;
        bool concurrent_gc = false;
        long gc_markers = 0;

        if (read_config_text(LOG_DIR "/jsc-concurrent-gc.txt",
                    "data/jsc-concurrent-gc.txt",
                    concurrent_gc_buf, sizeof(concurrent_gc_buf),
                    &concurrent_gc_source)) {
            if (strcasecmp(concurrent_gc_buf, "auto") != 0 &&
                    strcasecmp(concurrent_gc_buf, "default") != 0) {
                concurrent_gc_override = true;
                concurrent_gc = browser_text_is_true(concurrent_gc_buf);
            }
        }
        if (read_config_text(LOG_DIR "/jsc-gc-markers.txt",
                    "data/jsc-gc-markers.txt",
                    gc_markers_buf, sizeof(gc_markers_buf),
                    &gc_markers_source)) {
            if (strcasecmp(gc_markers_buf, "auto") == 0 ||
                    strcasecmp(gc_markers_buf, "default") == 0) {
                gc_markers = 0;
            } else {
                char *end = NULL;
                long parsed = strtol(gc_markers_buf, &end, 10);
                if (end != gc_markers_buf && *end == '\0' &&
                        parsed >= 1 && parsed <= 8) {
                    gc_markers = parsed;
                } else {
                    app_log("GATE8_JSC_GC_MARKERS_INVALID raw=%s fallback=auto",
                            gc_markers_buf);
                }
            }
        }

        if (concurrent_gc_override) {
            setenv("JSC_useConcurrentGC",
                    concurrent_gc ? "true" : "false", 1);
        } else {
            unsetenv("JSC_useConcurrentGC");
        }
        if (gc_markers > 0) {
            snprintf(gc_markers_env, sizeof(gc_markers_env), "%ld",
                    gc_markers);
            setenv("JSC_numberOfGCMarkers", gc_markers_env, 1);
        } else {
            unsetenv("JSC_numberOfGCMarkers");
        }
        app_log("GATE8_JSC_GC concurrent=%s markers=%s sources=%s,%s",
                concurrent_gc_override ?
                (concurrent_gc ? "on" : "off") : "auto",
                gc_markers > 0 ? gc_markers_env : "auto",
                concurrent_gc_source ? concurrent_gc_source : "default-auto",
                gc_markers_source ? gc_markers_source : "default-auto");
        startup_timing_log(
                "event=JSC_GC concurrent=%s markers=%s",
                concurrent_gc_override ?
                (concurrent_gc ? "on" : "off") : "auto",
                gc_markers > 0 ? gc_markers_env : "auto");
    }
    {
        /* 100 is upstream policy. 75 and 50 compile hot code sooner; keep
         * this independent from the JIT tier switch for clean A/B tests. */
        char scale_buf[16];
        const char *scale_source = NULL;
        static char scale_env[16];
        long scale_percent = 100;

        if (read_config_text(LOG_DIR "/jsc-jit-scale.txt",
                    "data/jsc-jit-scale.txt",
                    scale_buf, sizeof(scale_buf), &scale_source)) {
            char *end = NULL;
            long parsed = strtol(scale_buf, &end, 10);
            if (end != scale_buf && *end == '\0' &&
                    (parsed == 50 || parsed == 75 || parsed == 100))
                scale_percent = parsed;
            else
                app_log("GATE8_JSC_JIT_SCALE_INVALID raw=%s fallback=100",
                        scale_buf);
        }
        snprintf(scale_env, sizeof(scale_env), "%.2f",
                (double)scale_percent / 100.0);
        setenv("JSC_jitPolicyScale", scale_env, 1);
        app_log("GATE8_JSC_JIT_SCALE percent=%ld env=%s source=%s",
                scale_percent, scale_env,
                scale_source ? scale_source : "default");
    }
    {
        /* Optional exact pre-scale warm-up thresholds. JSC applies
         * jitPolicyScale after parsing these values, so a configured 500
         * with scale=75 becomes an effective threshold near 375. "default"
         * leaves the upstream 2.40.5 value untouched. */
        char baseline_buf[24];
        char dfg_buf[24];
        const char *baseline_source = NULL;
        const char *dfg_source = NULL;
        static char baseline_env[24];
        static char dfg_env[24];
        long baseline_threshold = -1;
        long dfg_threshold = -1;

        if (read_config_text(LOG_DIR "/jsc-baseline-threshold.txt",
                    "data/jsc-baseline-threshold.txt",
                    baseline_buf, sizeof(baseline_buf), &baseline_source) &&
                strcasecmp(baseline_buf, "default") != 0) {
            char *end = NULL;
            long parsed = strtol(baseline_buf, &end, 10);
            if (end != baseline_buf && *end == '\0' && parsed >= 10 && parsed <= 5000)
                baseline_threshold = parsed;
            else
                app_log("GATE8_JSC_BASELINE_THRESHOLD_INVALID raw=%s fallback=default",
                        baseline_buf);
        }
        if (read_config_text(LOG_DIR "/jsc-dfg-threshold.txt",
                    "data/jsc-dfg-threshold.txt",
                    dfg_buf, sizeof(dfg_buf), &dfg_source) &&
                strcasecmp(dfg_buf, "default") != 0) {
            char *end = NULL;
            long parsed = strtol(dfg_buf, &end, 10);
            if (end != dfg_buf && *end == '\0' && parsed >= 20 && parsed <= 20000)
                dfg_threshold = parsed;
            else
                app_log("GATE8_JSC_DFG_THRESHOLD_INVALID raw=%s fallback=default",
                        dfg_buf);
        }

        unsetenv("JSC_thresholdForJITAfterWarmUp");
        unsetenv("JSC_thresholdForOptimizeAfterWarmUp");
        unsetenv("JSC_thresholdForOptimizeAfterLongWarmUp");
        unsetenv("JSC_thresholdForOptimizeSoon");
        if (baseline_threshold >= 0) {
            snprintf(baseline_env, sizeof(baseline_env), "%ld", baseline_threshold);
            setenv("JSC_thresholdForJITAfterWarmUp", baseline_env, 1);
        }
        if (dfg_threshold >= 0) {
            snprintf(dfg_env, sizeof(dfg_env), "%ld", dfg_threshold);
            setenv("JSC_thresholdForOptimizeAfterWarmUp", dfg_env, 1);
            setenv("JSC_thresholdForOptimizeAfterLongWarmUp", dfg_env, 1);
            setenv("JSC_thresholdForOptimizeSoon", dfg_env, 1);
        }
        app_log("GATE8_JSC_THRESHOLDS baseline=%s dfg=%s scale_applies=1 baseline_source=%s dfg_source=%s",
                baseline_threshold >= 0 ? baseline_env : "default",
                dfg_threshold >= 0 ? dfg_env : "default",
                baseline_source ? baseline_source : "default",
                dfg_source ? dfg_source : "default");
    }
    {
        /* The QNX Nettle build cannot auto-detect ARM features through
         * /proc/cpuinfo. The patched library accepts this explicit profile;
         * legacy is the instant rollback. */
        char nettle_buf[32];
        const char *nettle_source = NULL;
        bool armv7_neon = true;

        if (read_config_text(LOG_DIR "/nettle-mode.txt", "data/nettle-mode.txt",
                    nettle_buf, sizeof(nettle_buf), &nettle_source)) {
            if (strcasecmp(nettle_buf, "legacy") == 0 || nettle_buf[0] == '0')
                armv7_neon = false;
            else if (strcasecmp(nettle_buf, "armv7-neon") != 0 &&
                    !browser_text_is_true(nettle_buf))
                app_log("GATE8_NETTLE_MODE_INVALID raw=%s fallback=armv7-neon",
                        nettle_buf);
        }
        if (armv7_neon)
            setenv("NETTLE_FAT_OVERRIDE", "arch:7,neon", 1);
        else
            unsetenv("NETTLE_FAT_OVERRIDE");
        unsetenv("NETTLE_FAT_VERBOSE");
        app_log("GATE8_NETTLE_MODE mode=%s override=%s source=%s",
                armv7_neon ? "armv7-neon" : "legacy",
                getenv("NETTLE_FAT_OVERRIDE") ? getenv("NETTLE_FAT_OVERRIDE") : "none",
                nettle_source ? nettle_source : "default");
    }
    /* b70: JSC_forceRAMSize=128MB made the GC thrash through the whole
     * hydration (naver's hydrated heap wants more than a "128MB machine"
     * allows) - slowness the JIT tiers could not buy back. The phone has
     * ~1GB free and the staged governor plus MemoryPressureHandler guard
     * the real budget. P1 A/B selected 768MB over 512MB; the consolidated
     * jsc-ram knob (MB, 64-1024) remains the rollback. */
    {
        char ram_buf[16];
        const char *ram_source = NULL;
        static char ram_env[24];
        long long ram_mb = 768;

        if (read_config_text(LOG_DIR "/jsc-ram.txt", "data/jsc-ram.txt",
                    ram_buf, sizeof(ram_buf), &ram_source)) {
            char *end = NULL;
            long parsed = strtol(ram_buf, &end, 10);
            if (end != ram_buf && parsed >= 64 && parsed <= 1024)
                ram_mb = parsed;
        }
        snprintf(ram_env, sizeof(ram_env), "%lld", ram_mb << 20);
        setenv("JSC_forceRAMSize", ram_env, 1);
        app_log("GATE8_JSC_RAM_CAP mb=%lld source=%s", ram_mb,
                ram_source ? ram_source : "default");
        startup_timing_log("event=JSC_RAM mb=%lld source=%s", ram_mb,
                ram_source ? ram_source : "default-768");
    }
    /* rlimit caps are a last-resort fuse only. AS/DATA stay disabled and
     * FREEMEM stays at the proven 850: QNX counts the WebProcess's large
     * startup VA reservations against these limits, so AS=1024 and
     * FREEMEM=350 both made execv fail with ENOMEM (instant crash loop on
     * 2026-07-08). Staying inside a healthy band is the job of the staged
     * governor and of WebKit's own MemoryPressureHandler (with the QNX
     * memoryFootprint fix), not of hard caps. Tunable via config files. */
    {
        char rlimit_buf[64];
        const char *rlimit_source = NULL;
        const char *as_mb = "0";
        const char *data_mb = "0";
        /* b40: default off. The wrapper rlimit never prevented the kernel
         * resets (they reproduce with it disabled) and it is the only
         * WebProcess-vs-app environment difference in the GL OOM era. */
        const char *freemem_permille = "0";
        static char as_override[64];
        static char data_override[64];
        static char freemem_override[64];

        if (read_config_text(LOG_DIR "/rlimit-as-mb.txt", "data/rlimit-as-mb.txt",
                    rlimit_buf, sizeof(rlimit_buf), &rlimit_source)) {
            snprintf(as_override, sizeof(as_override), "%s", rlimit_buf);
            as_mb = as_override;
        }
        if (read_config_text(LOG_DIR "/rlimit-data-mb.txt", "data/rlimit-data-mb.txt",
                    rlimit_buf, sizeof(rlimit_buf), &rlimit_source)) {
            snprintf(data_override, sizeof(data_override), "%s", rlimit_buf);
            data_mb = data_override;
        }
        if (read_config_text(LOG_DIR "/rlimit-freemem-permille.txt", "data/rlimit-freemem-permille.txt",
                    rlimit_buf, sizeof(rlimit_buf), &rlimit_source)) {
            snprintf(freemem_override, sizeof(freemem_override), "%s", rlimit_buf);
            freemem_permille = freemem_override;
        }

        setenv("BB10_WPE_RLIMIT_AS_MB", as_mb, 1);
        setenv("BB10_WPE_RLIMIT_DATA_MB", data_mb, 1);
        setenv("BB10_WPE_RLIMIT_FREEMEM_PERMILLE", freemem_permille, 1);
            app_log("GATE8_WPE_RLIMIT_ENV as_mb=%s data_mb=%s freemem_permille=%s",
                as_mb, data_mb, freemem_permille);
    }
    {
        char ds_buf[16];
        const char *ds_source = NULL;
        static char ds_env[8];

        if (read_config_text(LOG_DIR "/render-downscale.txt", "data/render-downscale.txt",
                    ds_buf, sizeof(ds_buf), &ds_source)) {
            char *end = NULL;
            long parsed = strtol(ds_buf, &end, 10);
            if (end != ds_buf && parsed >= 1 && parsed <= 4) {
                g_render_scale_pct = (int)parsed * 100; /* legacy factor */
            } else if (end != ds_buf && parsed >= 100 && parsed <= 400) {
                g_render_scale_pct = (int)parsed;
            }
        }
        snprintf(ds_env, sizeof(ds_env), "%d", g_render_scale_pct);
        setenv("BB10_WPE_RENDER_SCALE_PCT", ds_env, 1);
        app_log("GATE9_RENDER_SCALE pct=%d source=%s view=%dx%d",
                g_render_scale_pct, ds_source ? ds_source : "default",
                BROWSER_DEFAULT_VIEW_WIDTH * 100 / g_render_scale_pct,
                BROWSER_DEFAULT_VIEW_HEIGHT * 100 / g_render_scale_pct);
    }
    {
        char fullscreen_buf[16];
        const char *fullscreen_source = NULL;

        g_fullscreen_after_load_enabled = true;
        if (read_config_text(LOG_DIR "/fullscreen-after-load.txt",
                    "data/fullscreen-after-load.txt",
                    fullscreen_buf, sizeof(fullscreen_buf),
                    &fullscreen_source)) {
            g_fullscreen_after_load_enabled =
                browser_text_is_true(fullscreen_buf);
        }
        app_log("GATE9_FULLSCREEN_AFTER_LOAD enabled=%d source=%s",
                g_fullscreen_after_load_enabled ? 1 : 0,
                fullscreen_source ? fullscreen_source : "default-on");
    }
    {
        char chrome_buf[16];
        const char *chrome_source = NULL;
        bool chrome_requested = false;

        g_chrome_view_smoke_enabled = false;
        if (read_config_text(LOG_DIR "/chrome-view-smoke.txt",
                    "data/chrome-view-smoke.txt", chrome_buf,
                    sizeof(chrome_buf), &chrome_source)) {
            chrome_requested = browser_text_is_true(chrome_buf);
        }
        /* A stale shared setting must not revive the failed two-WPE-window
         * experiment. V7 deliberately keeps chrome inside the Site View. */
        g_chrome_view_smoke_enabled = false;
        setenv("BB10_WPE_CHROME_SMOKE",
                g_chrome_view_smoke_enabled ? "1" : "0", 1);
        app_log("GATE9_CHROME_VIEW_CONFIG enabled=%d requested=%d size=%dx%d source=%s policy=site-v7",
                g_chrome_view_smoke_enabled ? 1 : 0,
                chrome_requested ? 1 : 0,
                CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT,
                chrome_source ? chrome_source : "default-off");
    }
    {
        /* b117: expose the native 1.0 comparison profile through libwpe's
         * dispatch API. Export it as well for child diagnostics and optional
         * backend code. */
        char dsf_buf[24];
        const char *dsf_source = NULL;
        static char dsf_env[24];

        if (read_config_text(LOG_DIR "/device-scale-factor.txt",
                    "data/device-scale-factor.txt",
                    dsf_buf, sizeof(dsf_buf), &dsf_source)) {
            char *end = NULL;
            double parsed = strtod(dsf_buf, &end);
            if (end != dsf_buf && *end == '\0' && parsed >= 0.5 && parsed <= 4.0) {
                g_device_scale_factor = (float)parsed;
            }
        }
        snprintf(dsf_env, sizeof(dsf_env), "%.2f", (double)g_device_scale_factor);
        setenv("WPE_DEVICE_SCALE_FACTOR", dsf_env, 1);
        app_log("GATE9_DEVICE_SCALE factor=%.2f source=%s",
                (double)g_device_scale_factor,
                dsf_source ? dsf_source : "default");
    }
    {
        /* V12 keeps both Krait cores available, but independently caps the
         * total running-plus-queued Nicosia painting work. */
        char thread_buf[16];
        char cap_buf[16];
        const char *thread_source = NULL;
        const char *cap_source = NULL;
        static char thread_env[16];
        static char cap_env[16];

        if (read_config_text(LOG_DIR "/nicosia-painting-threads.txt",
                    "data/nicosia-painting-threads.txt",
                    thread_buf, sizeof(thread_buf), &thread_source)) {
            char *end = NULL;
            long parsed = strtol(thread_buf, &end, 10);
            if (end != thread_buf && *end == '\0' && parsed >= 1 && parsed <= 8) {
                g_nicosia_painting_threads = (int)parsed;
            }
        }
        if (read_config_text(LOG_DIR "/painting-outstanding-cap.txt",
                    "data/painting-outstanding-cap.txt",
                    cap_buf, sizeof(cap_buf), &cap_source)) {
            char *end = NULL;
            long parsed = strtol(cap_buf, &end, 10);
            if (end != cap_buf && *end == '\0' && parsed >= 1 && parsed <= 8) {
                g_nicosia_painting_outstanding_cap = (int)parsed;
            }
        }
        snprintf(thread_env, sizeof(thread_env), "%d", g_nicosia_painting_threads);
        snprintf(cap_env, sizeof(cap_env), "%d",
                g_nicosia_painting_outstanding_cap);
        setenv("WEBKIT_NICOSIA_PAINTING_THREADS", thread_env, 1);
        setenv("BB10_WPE_PAINTING_OUTSTANDING_CAP", cap_env, 1);
        app_log("GATE9_NICOSIA_PAINTING_THREADS count=%d outstanding_cap=%d sources=%s,%s",
                g_nicosia_painting_threads,
                g_nicosia_painting_outstanding_cap,
                thread_source ? thread_source : "default-2",
                cap_source ? cap_source : "default-2");
        startup_timing_log("event=NICOSIA_THREADS count=%d outstanding_cap=%d sources=%s,%s",
                g_nicosia_painting_threads,
                g_nicosia_painting_outstanding_cap,
                thread_source ? thread_source : "default-2",
                cap_source ? cap_source : "default-2");
    }
    {
        /* b64: upload drain budget for the child's tile-upload path. Every
         * budget's worth of texture bands forces a glFinish so a first-paint
         * burst can never queue unbounded in the 2012 driver (the death mode
         * the DOM probe was accidentally preventing). upload-budget.txt:
         * bytes, 0 disables. The current tested profile keeps this disabled. */
        char ub_buf[24];
        const char *ub_source = NULL;
        static char ub_env[24];
        long long ub_bytes = 0;

        if (read_config_text(LOG_DIR "/upload-budget.txt", "data/upload-budget.txt",
                    ub_buf, sizeof(ub_buf), &ub_source)) {
            char *end = NULL;
            long long parsed = strtoll(ub_buf, &end, 10);
            if (end != ub_buf && parsed >= 0 && parsed <= (64LL << 20))
                ub_bytes = parsed;
        }
        snprintf(ub_env, sizeof(ub_env), "%lld", ub_bytes);
        setenv("BB10_WPE_UPLOAD_FINISH_BYTES", ub_env, 1);
        app_log("GATE9_UPLOAD_BUDGET bytes=%lld source=%s", ub_bytes,
                ub_source ? ub_source : "default");
    }
    {
        /* b83: texture upload band size. P1 retains the tested 512KB value;
         * upload-band-kb 32..1024 remains available. Values near 1024 approach a
         * whole 512px tile per call, the pattern that killed b34-era
         * builds, so raise stepwise and only after a JIT-stable soak. */
        char band_buf[16];
        const char *band_source = NULL;
        static char band_env[16];
        long band_kb = 512;

        if (read_config_text(LOG_DIR "/upload-band-kb.txt", "data/upload-band-kb.txt",
                    band_buf, sizeof(band_buf), &band_source)) {
            char *end = NULL;
            long parsed = strtol(band_buf, &end, 10);
            if (end != band_buf && parsed >= 32 && parsed <= 1024)
                band_kb = parsed;
        }
        snprintf(band_env, sizeof(band_env), "%ld", band_kb);
        setenv("BB10_WPE_UPLOAD_BAND_KB", band_env, 1);
        app_log("GATE9_UPLOAD_BAND kb=%ld source=%s", band_kb,
                band_source ? band_source : "default");
    }
    {
        /* b78: child stdio log destination (vm_pageio mitigation). */
        char cl_buf[120];
        const char *cl_source = NULL;

        if (read_config_text(LOG_DIR "/child-log-dir.txt", "data/child-log-dir.txt",
                    cl_buf, sizeof(cl_buf), &cl_source) && cl_buf[0]) {
            if (strcasecmp(cl_buf, "flash") == 0)
                snprintf(g_child_log_dir, sizeof(g_child_log_dir), "%s", SANDBOX_LOG_DIR);
            else
                snprintf(g_child_log_dir, sizeof(g_child_log_dir), "%s", cl_buf);
        }
        if (strcmp(g_child_log_dir, SANDBOX_LOG_DIR) != 0)
            setenv("BB10_WPE_CHILD_LOG_DIR", g_child_log_dir, 1);
        else
            unsetenv("BB10_WPE_CHILD_LOG_DIR");
        app_log("GATE8_CHILD_LOG_DIR dir=%s source=%s", g_child_log_dir,
                cl_source ? cl_source : "default");
    }
    {
        /* P3 WebKit/libsoup runtime tuning. An absent key must preserve the
         * engine's real default rather than publishing a guessed override.
         * Explicit values can be A/B tested without another relink. */
        char per_host_buf[16];
        char total_buf[16];
        char memory_buf[16];
        char trace_buf[16];
        char ipc_trace_buf[16];
        const char *per_host_source = NULL;
        const char *total_source = NULL;
        const char *memory_source = NULL;
        const char *trace_source = NULL;
        const char *ipc_trace_source = NULL;
        static char per_host_env[16];
        static char total_env[16];
        static char memory_env[16];
        long per_host = -1;
        long total = -1;
        long memory_mb = -1;
        bool network_trace = false;
        bool ipc_trace = false;

        if (read_config_text(LOG_DIR "/max-connections-per-host.txt",
                    "data/max-connections-per-host.txt",
                    per_host_buf, sizeof(per_host_buf), &per_host_source)) {
            char *end = NULL;
            long parsed = strtol(per_host_buf, &end, 10);
            if (end != per_host_buf && *end == '\0' && parsed >= 1 && parsed <= 32)
                per_host = parsed;
        }
        if (read_config_text(LOG_DIR "/max-connections-total.txt",
                    "data/max-connections-total.txt",
                    total_buf, sizeof(total_buf), &total_source)) {
            char *end = NULL;
            long parsed = strtol(total_buf, &end, 10);
            if (end != total_buf && *end == '\0' && parsed >= 8 && parsed <= 128)
                total = parsed;
        }
        if (read_config_text(LOG_DIR "/memory-resource-cache-mb.txt",
                    "data/memory-resource-cache-mb.txt",
                    memory_buf, sizeof(memory_buf), &memory_source)) {
            char *end = NULL;
            long parsed = strtol(memory_buf, &end, 10);
            if (end != memory_buf && *end == '\0' && parsed >= 0 && parsed <= 128)
                memory_mb = parsed;
        }
        if (read_config_text(LOG_DIR "/network-trace.txt", "data/network-trace.txt",
                    trace_buf, sizeof(trace_buf), &trace_source))
            network_trace = browser_text_is_true(trace_buf);
        if (read_config_text(LOG_DIR "/webkit-ipc-trace.txt", "data/webkit-ipc-trace.txt",
                    ipc_trace_buf, sizeof(ipc_trace_buf), &ipc_trace_source))
            ipc_trace = browser_text_is_true(ipc_trace_buf);

        if (per_host >= 0 && total >= 0 && total < per_host) {
            app_log("GATE5_NETWORK_TUNING_INVALID per_host=%ld total=%ld action=preserve-defaults",
                    per_host, total);
            per_host = -1;
            total = -1;
        } else if (total >= 0 && per_host < 0 && total < 6) {
            app_log("GATE5_NETWORK_TUNING_INVALID per_host=default-6 total=%ld action=preserve-total-default",
                    total);
            total = -1;
        }
        if (per_host >= 0) {
            snprintf(per_host_env, sizeof(per_host_env), "%ld", per_host);
            setenv("BB10_WPE_MAX_CONNECTIONS_PER_HOST", per_host_env, 1);
        } else
            unsetenv("BB10_WPE_MAX_CONNECTIONS_PER_HOST");
        if (total >= 0) {
            snprintf(total_env, sizeof(total_env), "%ld", total);
            setenv("BB10_WPE_MAX_CONNECTIONS_TOTAL", total_env, 1);
        } else
            unsetenv("BB10_WPE_MAX_CONNECTIONS_TOTAL");
        if (memory_mb >= 0) {
            snprintf(memory_env, sizeof(memory_env), "%ld", memory_mb);
            setenv("BB10_WPE_MEMORY_RESOURCE_CACHE_MB", memory_env, 1);
        } else
            unsetenv("BB10_WPE_MEMORY_RESOURCE_CACHE_MB");
        setenv("BB10_WPE_NETWORK_TRACE", network_trace ? "1" : "0", 1);
        setenv("BB10_WPE_IPC_TRACE", ipc_trace ? "1" : "0", 1);
        app_log("GATE5_NETWORK_TUNING per_host=%ld total=%ld connection_mode=%s memory_cache_mb=%ld memory_cache_mode=%s disk_cache=0 network_trace=%d ipc_trace=%d sources=%s,%s,%s,%s,%s",
                per_host, total, per_host < 0 && total < 0 ? "engine-default" : "explicit",
                memory_mb, memory_mb < 0 ? "auto" : "exact",
                network_trace ? 1 : 0, ipc_trace ? 1 : 0,
                per_host_source ? per_host_source : "engine-default",
                total_source ? total_source : "engine-default",
                memory_source ? memory_source : "default-auto",
                trace_source ? trace_source : "default-off",
                ipc_trace_source ? ipc_trace_source : "default-off");
    }
    {
        /* b76/b88: discard only queued tile updates that a newer update
         * fully covers. It is now default-on for the native-resolution fast
         * profile; tile-coalesce.txt=off remains the instant rollback. */
        char coalesce_buf[16];
        const char *coalesce_source = NULL;
        bool coalesce_enabled = true;

        if (read_config_text(TILE_COALESCE_FILE, SANDBOX_TILE_COALESCE_FILE,
                    coalesce_buf, sizeof(coalesce_buf), &coalesce_source)) {
            coalesce_enabled = browser_text_is_true(coalesce_buf);
        }
        setenv("BB10_WPE_COALESCE_TILE_UPDATES",
                coalesce_enabled ? "1" : "0", 1);
        app_log("GATE9_TILE_COALESCE enabled=%d source=%s",
                coalesce_enabled ? 1 : 0,
                coalesce_source ? coalesce_source : "default-on");
    }
    {
        char smoke_buf[16];
        const char *smoke_source = NULL;

        g_startup_smoke_enabled = false;
        if (read_config_text(STARTUP_SMOKE_FILE, SANDBOX_STARTUP_SMOKE_FILE,
                    smoke_buf, sizeof(smoke_buf), &smoke_source)) {
            g_startup_smoke_enabled = browser_text_is_true(smoke_buf);
        }
        app_log("GATE3_STARTUP_SMOKE enabled=%d source=%s",
                g_startup_smoke_enabled ? 1 : 0,
                smoke_source ? smoke_source : "default-off");
    }
    snprintf(wpe_window_group, sizeof(wpe_window_group), "%ld", (long)getpid());
    snprintf(wpe_web_x, sizeof(wpe_web_x), "%d", 0);
    snprintf(wpe_web_y, sizeof(wpe_web_y), "%d",
            g_fullscreen_after_load_enabled ? 0 : BROWSER_TOOLBAR_HEIGHT);
    snprintf(wpe_web_width, sizeof(wpe_web_width), "%d", BROWSER_DEFAULT_VIEW_WIDTH * 100 / g_render_scale_pct);
    snprintf(wpe_web_height, sizeof(wpe_web_height), "%d",
            (g_fullscreen_after_load_enabled ? BROWSER_DEFAULT_VIEW_WIDTH :
             BROWSER_DEFAULT_VIEW_HEIGHT) * 100 / g_render_scale_pct);
    /* Keep the compositor rectangle pixel-exact when the reciprocal render
     * scale does not divide evenly (90% render uses 648x648 internally, while
     * 648 * 111 / 100 truncates to 719). */
    snprintf(wpe_display_width, sizeof(wpe_display_width), "%d",
            BROWSER_DEFAULT_VIEW_WIDTH);
    snprintf(wpe_display_height, sizeof(wpe_display_height), "%d",
            g_fullscreen_after_load_enabled ? BROWSER_DEFAULT_VIEW_WIDTH :
            BROWSER_DEFAULT_VIEW_HEIGHT);
    setenv("BB10_WPE_WINDOW_GROUP", wpe_window_group, 1);
    setenv("BB10_WPE_WEB_X", wpe_web_x, 1);
    setenv("BB10_WPE_WEB_Y", wpe_web_y, 1);
    setenv("BB10_WPE_WEB_WIDTH", wpe_web_width, 1);
    setenv("BB10_WPE_WEB_HEIGHT", wpe_web_height, 1);
    setenv("BB10_WPE_DISPLAY_WIDTH", wpe_display_width, 1);
    setenv("BB10_WPE_DISPLAY_HEIGHT", wpe_display_height, 1);
    snprintf(g_wpe_pacing_file, sizeof(g_wpe_pacing_file),
            "/dev/shmem/bb10browser-pacing-%ld.txt", (long)getpid());
    setenv("BB10_WPE_PACING_FILE", g_wpe_pacing_file, 1);
    {
        char smooth_buf[16];
        char kinetic_buf[16];
        char kinetic_capture_buf[16] = "160";
        char kinetic_gain_buf[16] = "1.75";
        char kinetic_friction_buf[16] = "3.20";
        char kinetic_max_velocity_buf[16] = "4200";
        char kinetic_max_duration_buf[16] = "4000";
        char kinetic_stale_timeout_buf[16] = "5000";
        char touch_buf[32];
        char interaction_buf[16];
        char scroll_indicator_buf[24];
        char webapp_overlay_buf[24];
        const char *smooth_source = NULL;
        const char *kinetic_source = NULL;
        const char *kinetic_capture_source = NULL;
        const char *kinetic_gain_source = NULL;
        const char *kinetic_friction_source = NULL;
        const char *kinetic_max_velocity_source = NULL;
        const char *kinetic_max_duration_source = NULL;
        const char *kinetic_stale_timeout_source = NULL;
        const char *touch_priority_source = NULL;
        const char *tap_slop_source = NULL;
        const char *axis_decision_source = NULL;
        const char *axis_min_source = NULL;
        const char *horizontal_axis_min_source = NULL;
        const char *scroll_indicator_source = NULL;
        const char *webapp_overlay_source = NULL;
        const char *dispatch_source = NULL;
        const char *settle_source = NULL;
        const char *interaction_scheduling_source = NULL;
        const char *interaction_metrics_source = NULL;
        const char *keyboard_interaction_source = NULL;
        const char *keyboard_interaction_ms_source = NULL;
        const char initial_state[WPE_SCROLL_STATE_RECORD_SIZE] =
            "V9 1 0 0 0 0 0 0 0 0 0 0 0 1\n";
        const char scrollbar_initial_state[] =
            "V8 1 0 0 0 0 0 0 0 0 0 0 0 0 1\n";

        g_smooth_first_enabled = true;
        /* Precise WPE wheel events already feed WebCore's kinetic controller
         * when the zero-delta PhaseEnded event is dispatched. App-side
         * momentum kept that gesture open for another 0.5-0.7s and then made
         * WebCore start a second kinetic pass. "native" therefore means the
         * desired WebCore inertia for both touch and trackpad, while an
         * explicit true/on remains the rollback-only app implementation. */
        g_kinetic_scroll_enabled = false;
        if (read_config_text(LOG_DIR "/smooth-first.txt", "data/smooth-first.txt",
                    smooth_buf, sizeof(smooth_buf), &smooth_source)) {
            g_smooth_first_enabled = browser_text_is_true(smooth_buf);
        }
        if (read_config_text(LOG_DIR "/kinetic-scroll.txt", "data/kinetic-scroll.txt",
                    kinetic_buf, sizeof(kinetic_buf), &kinetic_source)) {
            g_kinetic_scroll_enabled = strcasecmp(kinetic_buf, "native") != 0
                && browser_text_is_true(kinetic_buf);
        }
        if (read_config_text(LOG_DIR "/kinetic-capture-ms.txt",
                    "data/kinetic-capture-ms.txt", kinetic_capture_buf,
                    sizeof(kinetic_capture_buf), &kinetic_capture_source)) {
            char *end = NULL;
            long parsed = strtol(kinetic_capture_buf, &end, 10);
            if (end == kinetic_capture_buf || *end || parsed < 40 || parsed > 200)
                snprintf(kinetic_capture_buf, sizeof(kinetic_capture_buf), "160");
        }
        if (read_config_text(LOG_DIR "/kinetic-velocity-gain.txt",
                    "data/kinetic-velocity-gain.txt", kinetic_gain_buf,
                    sizeof(kinetic_gain_buf), &kinetic_gain_source)) {
            char *end = NULL;
            double parsed = strtod(kinetic_gain_buf, &end);
            if (end == kinetic_gain_buf || *end || parsed < 0.5 || parsed > 3.0)
                snprintf(kinetic_gain_buf, sizeof(kinetic_gain_buf), "1.75");
        }
        if (read_config_text(LOG_DIR "/kinetic-friction.txt",
                    "data/kinetic-friction.txt", kinetic_friction_buf,
                    sizeof(kinetic_friction_buf), &kinetic_friction_source)) {
            char *end = NULL;
            double parsed = strtod(kinetic_friction_buf, &end);
            if (end == kinetic_friction_buf || *end || parsed < 1.5 || parsed > 8.0)
                snprintf(kinetic_friction_buf, sizeof(kinetic_friction_buf), "3.20");
        }
        if (read_config_text(LOG_DIR "/kinetic-max-velocity.txt",
                    "data/kinetic-max-velocity.txt", kinetic_max_velocity_buf,
                    sizeof(kinetic_max_velocity_buf), &kinetic_max_velocity_source)) {
            char *end = NULL;
            long parsed = strtol(kinetic_max_velocity_buf, &end, 10);
            if (end == kinetic_max_velocity_buf || *end || parsed < 1000 || parsed > 8000)
                snprintf(kinetic_max_velocity_buf,
                        sizeof(kinetic_max_velocity_buf), "4200");
        }
        if (read_config_text(LOG_DIR "/kinetic-max-duration-ms.txt",
                    "data/kinetic-max-duration-ms.txt",
                    kinetic_max_duration_buf,
                    sizeof(kinetic_max_duration_buf),
                    &kinetic_max_duration_source)) {
            char *end = NULL;
            long parsed = strtol(kinetic_max_duration_buf, &end, 10);
            if (end == kinetic_max_duration_buf || *end ||
                    parsed < 2000 || parsed > 12000)
                snprintf(kinetic_max_duration_buf,
                        sizeof(kinetic_max_duration_buf), "4000");
        }
        if (read_config_text(LOG_DIR "/kinetic-stale-timeout-ms.txt",
                    "data/kinetic-stale-timeout-ms.txt",
                    kinetic_stale_timeout_buf,
                    sizeof(kinetic_stale_timeout_buf),
                    &kinetic_stale_timeout_source)) {
            char *end = NULL;
            long parsed = strtol(kinetic_stale_timeout_buf, &end, 10);
            if (end == kinetic_stale_timeout_buf || *end ||
                    parsed < 2500 || parsed > 15000)
                snprintf(kinetic_stale_timeout_buf,
                        sizeof(kinetic_stale_timeout_buf), "5000");
        }
        setenv("BB10_WPE_KINETIC_CAPTURE_MS", kinetic_capture_buf, 1);
        setenv("BB10_WPE_KINETIC_VELOCITY_GAIN", kinetic_gain_buf, 1);
        setenv("BB10_WPE_KINETIC_FRICTION", kinetic_friction_buf, 1);
        setenv("BB10_WPE_KINETIC_MAX_VELOCITY",
                kinetic_max_velocity_buf, 1);
        setenv("BB10_WPE_KINETIC_MAX_DURATION_MS",
                kinetic_max_duration_buf, 1);
        setenv("BB10_WPE_KINETIC_STALE_TIMEOUT_MS",
                kinetic_stale_timeout_buf, 1);
        app_log("GATE14_KINETIC_RECOVERY max_duration_ms=%s stale_timeout_ms=%s sources=%s,%s",
                kinetic_max_duration_buf, kinetic_stale_timeout_buf,
                kinetic_max_duration_source ? kinetic_max_duration_source :
                    "default-4000",
                kinetic_stale_timeout_source ? kinetic_stale_timeout_source :
                    "default-5000");
        if (read_config_text(LOG_DIR "/touch-early-scroll-priority.txt",
                    "data/touch-early-scroll-priority.txt", touch_buf,
                    sizeof(touch_buf), &touch_priority_source)) {
            g_touch_early_scroll_priority = browser_text_is_true(touch_buf);
        }
        if (read_config_text(LOG_DIR "/interaction-scheduling.txt",
                    "data/interaction-scheduling.txt", interaction_buf,
                    sizeof(interaction_buf), &interaction_scheduling_source)) {
            g_interaction_scheduling_enabled =
                browser_text_is_true(interaction_buf);
        }
        if (read_config_text(LOG_DIR "/interaction-metrics.txt",
                    "data/interaction-metrics.txt", interaction_buf,
                    sizeof(interaction_buf), &interaction_metrics_source)) {
            g_interaction_metrics_enabled = browser_text_is_true(interaction_buf);
        }
        if (read_config_text(LOG_DIR "/keyboard-interaction.txt",
                    "data/keyboard-interaction.txt", interaction_buf,
                    sizeof(interaction_buf), &keyboard_interaction_source)) {
            g_keyboard_interaction_enabled =
                browser_text_is_true(interaction_buf);
        }
        if (read_config_text(LOG_DIR "/keyboard-interaction-ms.txt",
                    "data/keyboard-interaction-ms.txt", interaction_buf,
                    sizeof(interaction_buf), &keyboard_interaction_ms_source)) {
            char *end = NULL;
            long parsed = strtol(interaction_buf, &end, 10);
            if (end != interaction_buf && !*end &&
                    parsed >= 100 && parsed <= 1000)
                g_keyboard_interaction_ms = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/touch-tap-slop-px.txt",
                    "data/touch-tap-slop-px.txt", touch_buf,
                    sizeof(touch_buf), &tap_slop_source)) {
            char *end = NULL;
            long parsed = strtol(touch_buf, &end, 10);
            if (end != touch_buf && !*end && parsed >= 0 && parsed <= 24)
                g_touch_tap_slop_px = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/touch-axis-decision-px.txt",
                    "data/touch-axis-decision-px.txt", touch_buf,
                    sizeof(touch_buf), &axis_decision_source)) {
            char *end = NULL;
            long parsed = strtol(touch_buf, &end, 10);
            if (end != touch_buf && !*end && parsed >= g_touch_tap_slop_px &&
                    parsed <= 64)
                g_touch_axis_decision_px = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/touch-axis-min-px.txt",
                    "data/touch-axis-min-px.txt", touch_buf,
                    sizeof(touch_buf), &axis_min_source)) {
            char *end = NULL;
            long parsed = strtol(touch_buf, &end, 10);
            if (end != touch_buf && !*end && parsed >= 0 &&
                    parsed <= g_touch_axis_decision_px)
                g_touch_axis_min_px = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/touch-horizontal-axis-min-px.txt",
                    "data/touch-horizontal-axis-min-px.txt", touch_buf,
                    sizeof(touch_buf), &horizontal_axis_min_source)) {
            char *end = NULL;
            long parsed = strtol(touch_buf, &end, 10);
            if (end != touch_buf && !*end && parsed >= 8 &&
                    parsed <= g_touch_axis_decision_px)
                g_touch_horizontal_axis_min_px = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/scroll-indicator.txt",
                    "data/scroll-indicator.txt", scroll_indicator_buf,
                    sizeof(scroll_indicator_buf), &scroll_indicator_source)) {
            if (!strcasecmp(scroll_indicator_buf, "legacy-js") ||
                    !strcasecmp(scroll_indicator_buf, "js"))
                g_scroll_indicator_mode = BROWSER_SCROLL_INDICATOR_LEGACY_JS;
            else if (!strcasecmp(scroll_indicator_buf, "webcore") ||
                    !strcasecmp(scroll_indicator_buf, "async") ||
                    !strcasecmp(scroll_indicator_buf, "css"))
                g_scroll_indicator_mode = BROWSER_SCROLL_INDICATOR_WEBCORE;
            else
                g_scroll_indicator_mode = BROWSER_SCROLL_INDICATOR_COMPOSITOR;
        }
        g_webapp_overlay_chrome_enabled = true;
        if (read_config_text(LOG_DIR "/webapp-overlay-chrome.txt",
                    "data/webapp-overlay-chrome.txt", webapp_overlay_buf,
                    sizeof(webapp_overlay_buf), &webapp_overlay_source)) {
            g_webapp_overlay_chrome_enabled =
                browser_text_is_true(webapp_overlay_buf);
        }
        app_log("GATE9_WEBAPP_LAYOUT_POLICY overlay_chrome=%d scope=telegram,app-slack source=%s",
                g_webapp_overlay_chrome_enabled ? 1 : 0,
                webapp_overlay_source ? webapp_overlay_source :
                    "default-on");
        if (read_config_text(LOG_DIR "/touch-dispatch-ms.txt",
                    "data/touch-dispatch-ms.txt", touch_buf,
                    sizeof(touch_buf), &dispatch_source)) {
            char *end = NULL;
            long parsed = strtol(touch_buf, &end, 10);
            if (end != touch_buf && !*end && parsed >= 4 && parsed <= 50)
                g_touch_dispatch_ms = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/scroll-settle-ms.txt",
                    "data/scroll-settle-ms.txt", touch_buf,
                    sizeof(touch_buf), &settle_source)) {
            char *end = NULL;
            long parsed = strtol(touch_buf, &end, 10);
            if (end != touch_buf && !*end && parsed >= 80 && parsed <= 2000)
                g_scroll_smooth_settle_ms = (int)parsed;
        }

        snprintf(g_wpe_scroll_state_file, sizeof(g_wpe_scroll_state_file),
                "/dev/shmem/bb10browser-scroll-%ld.txt", (long)getpid());
        g_wpe_scroll_state_fd = open(g_wpe_scroll_state_file,
                O_WRONLY | O_CREAT | O_TRUNC, 0644);
        /* The renderer target lives in WebProcess under a separate QNX
         * sandbox identity.  It only reads this RAM publication, so make the
         * final mode explicit instead of relying on Navigator's umask. */
        if (g_wpe_scroll_state_fd >= 0 &&
                fchmod(g_wpe_scroll_state_fd, 0644) != 0) {
            app_log("GATE9_SMOOTH_FIRST_STATE_CHMOD_FAIL path=%s errno=%d %s",
                    g_wpe_scroll_state_file, errno, strerror(errno));
            close(g_wpe_scroll_state_fd);
            g_wpe_scroll_state_fd = -1;
            unlink(g_wpe_scroll_state_file);
        }
        if (g_wpe_scroll_state_fd >= 0) {
            fcntl(g_wpe_scroll_state_fd, F_SETFD, FD_CLOEXEC);
            if (write(g_wpe_scroll_state_fd, initial_state,
                        sizeof(initial_state)) !=
                    (ssize_t)sizeof(initial_state)) {
                app_log("GATE9_SMOOTH_FIRST_STATE_INIT_FAIL path=%s errno=%d %s",
                        g_wpe_scroll_state_file, errno, strerror(errno));
                close(g_wpe_scroll_state_fd);
                g_wpe_scroll_state_fd = -1;
                g_smooth_first_enabled = false;
            }
        } else {
            app_log("GATE9_SMOOTH_FIRST_STATE_INIT_FAIL path=%s errno=%d %s",
                    g_wpe_scroll_state_file, errno, strerror(errno));
            g_smooth_first_enabled = false;
        }
        setenv("BB10_WPE_SCROLL_STATE_FILE", g_wpe_scroll_state_file, 1);
        setenv("BB10_WPE_SMOOTH_FIRST", g_smooth_first_enabled ? "1" : "0", 1);
        setenv("BB10_WPE_DEFER_WINDOW_VISIBILITY",
                g_wpe_scroll_state_fd >= 0 ? "1" : "0", 1);
        app_log("GATE9_SCROLL_STATE_PUBLICATION version=v10 mode=fixed-slot bytes=%d",
                WPE_SCROLL_STATE_RECORD_SIZE);
        {
            static const char initial_ack[] = "V1 0 0 0\n";
            int ack_seed_fd;

            snprintf(g_wpe_surface_ack_file,
                    sizeof(g_wpe_surface_ack_file),
                    "/dev/shmem/bb10browser-surface-ack-%ld.txt",
                    (long)getpid());
            ack_seed_fd = open(g_wpe_surface_ack_file,
                    O_WRONLY | O_CREAT | O_TRUNC, 0666);
            /* WebProcess is the sole normal writer and the app is the reader.
             * Both are sandboxed identities, so an owner-only file silently
             * deadlocks the presented-frame handshake.  The file is
             * volatile, PID-scoped, generation-checked and contains no user
             * data; force the cross-sandbox RAM permissions after umask. */
            if (ack_seed_fd >= 0 && fchmod(ack_seed_fd, 0666) != 0) {
                int saved_errno = errno;
                close(ack_seed_fd);
                ack_seed_fd = -1;
                errno = saved_errno;
            }
            if (ack_seed_fd >= 0 &&
                    write(ack_seed_fd, initial_ack,
                        sizeof(initial_ack) - 1) ==
                    (ssize_t)(sizeof(initial_ack) - 1)) {
                close(ack_seed_fd);
                g_wpe_surface_ack_fd = open(g_wpe_surface_ack_file, O_RDONLY);
                if (g_wpe_surface_ack_fd >= 0)
                    fcntl(g_wpe_surface_ack_fd, F_SETFD, FD_CLOEXEC);
            } else {
                int saved_errno = errno;
                if (ack_seed_fd >= 0)
                    close(ack_seed_fd);
                unlink(g_wpe_surface_ack_file);
                g_wpe_surface_ack_file[0] = '\0';
                app_log("GATE0_SURFACE_ACK_INIT_FAIL errno=%d %s",
                        saved_errno, strerror(saved_errno));
            }
            if (g_wpe_surface_ack_fd < 0 && g_wpe_surface_ack_file[0]) {
                int saved_errno = errno;
                unlink(g_wpe_surface_ack_file);
                g_wpe_surface_ack_file[0] = '\0';
                app_log("GATE0_SURFACE_ACK_READ_FAIL errno=%d %s",
                        saved_errno, strerror(saved_errno));
            }
            setenv("BB10_WPE_SURFACE_ACK_FILE",
                    g_wpe_surface_ack_file, 1);
            app_log("GATE0_SURFACE_ACK_INIT enabled=%d path=%s",
                    g_wpe_surface_ack_fd >= 0 ? 1 : 0,
                    g_wpe_surface_ack_file[0] ?
                        g_wpe_surface_ack_file : "none");
        }
        snprintf(g_interaction_metrics_file,
                sizeof(g_interaction_metrics_file),
                "/dev/shmem/bb10browser-interaction-%ld.log", (long)getpid());
        if (g_interaction_metrics_enabled) {
            g_interaction_metrics_fd = open(g_interaction_metrics_file,
                    O_WRONLY | O_CREAT | O_TRUNC | O_APPEND, 0600);
            if (g_interaction_metrics_fd >= 0)
                fcntl(g_interaction_metrics_fd, F_SETFD, FD_CLOEXEC);
            else {
                app_log("GATE9_INTERACTION_METRICS_INIT_FAIL path=%s errno=%d %s",
                        g_interaction_metrics_file, errno, strerror(errno));
                g_interaction_metrics_enabled = false;
            }
        }
        setenv("BB10_WPE_INTERACTION_METRICS",
                g_interaction_metrics_enabled ? "1" : "0", 1);
        setenv("BB10_WPE_INTERACTION_METRICS_FILE",
                g_interaction_metrics_file, 1);
        app_log("GATE9_INTERACTION_POLICY scheduling=%d scheduling_source=%s metrics=%d metrics_source=%s metrics_file=%s",
                g_interaction_scheduling_enabled ? 1 : 0,
                interaction_scheduling_source ? interaction_scheduling_source :
                    "default-on",
                g_interaction_metrics_enabled ? 1 : 0,
                interaction_metrics_source ? interaction_metrics_source :
                    "default-off",
                g_interaction_metrics_enabled ? g_interaction_metrics_file :
                    "disabled");
        app_log("GATE9_KEYBOARD_INTERACTION enabled=%d window_ms=%d sources=%s,%s",
                g_keyboard_interaction_enabled ? 1 : 0,
                g_keyboard_interaction_ms,
                keyboard_interaction_source ? keyboard_interaction_source :
                    "default-on",
                keyboard_interaction_ms_source ?
                    keyboard_interaction_ms_source : "default-250");
        if (g_scroll_indicator_mode == BROWSER_SCROLL_INDICATOR_COMPOSITOR) {
            int scrollbar_fd;

            snprintf(g_wpe_scrollbar_state_file,
                    sizeof(g_wpe_scrollbar_state_file),
                    "/dev/shmem/bb10browser-scrollbar-%ld.txt", (long)getpid());
            scrollbar_fd = open(g_wpe_scrollbar_state_file,
                    O_WRONLY | O_CREAT | O_TRUNC, 0600);
            if (scrollbar_fd < 0 ||
                    write(scrollbar_fd, scrollbar_initial_state,
                        sizeof(scrollbar_initial_state) - 1) !=
                    (ssize_t)(sizeof(scrollbar_initial_state) - 1)) {
                app_log("GATE9_COMPOSITOR_SCROLLBAR_STATE_INIT_FAIL path=%s errno=%d %s fallback=webcore",
                        g_wpe_scrollbar_state_file, errno, strerror(errno));
                if (scrollbar_fd >= 0)
                    close(scrollbar_fd);
                unlink(g_wpe_scrollbar_state_file);
                g_wpe_scrollbar_state_file[0] = '\0';
                g_scroll_indicator_mode = BROWSER_SCROLL_INDICATOR_WEBCORE;
            } else {
                close(scrollbar_fd);
            }
        }
        setenv("BB10_WPE_SCROLLBAR_STATE_FILE",
                g_wpe_scrollbar_state_file, 1);
        setenv("BB10_WPE_COMPOSITOR_SCROLLBAR",
                g_scroll_indicator_mode == BROWSER_SCROLL_INDICATOR_COMPOSITOR ?
                    "1" : "0", 1);
        app_log("GATE9_SCROLL_INDICATOR_BOOT mode=%s state=%s source=%s",
                g_scroll_indicator_mode == BROWSER_SCROLL_INDICATOR_COMPOSITOR ?
                    "compositor" :
                    (g_scroll_indicator_mode == BROWSER_SCROLL_INDICATOR_WEBCORE ?
                        "webcore" : "legacy-js"),
                g_wpe_scrollbar_state_file[0] ?
                    g_wpe_scrollbar_state_file : "none",
                scroll_indicator_source ? scroll_indicator_source :
                    "default-compositor");
        /* While a finger or the kinetic settle window is active, the V6
         * engine holds only the newest scene commit and recomposites retained
         * tiles only, so hydration paint can no longer stall the gesture
         * frame (measured 60-90ms paints during loading). Requires the
         * layer-only engine; older engines ignore the variable. Rollback:
         * layer-only-scroll=off. */
        {
            char lo_buf[16];
            const char *lo_source = NULL;
            bool layer_only = true;

            if (read_config_text(LOG_DIR "/layer-only-scroll.txt",
                        "data/layer-only-scroll.txt",
                        lo_buf, sizeof(lo_buf), &lo_source))
                layer_only = browser_text_is_true(lo_buf);
            setenv("BB10_WPE_LAYER_ONLY_SCROLL",
                    (layer_only && g_smooth_first_enabled) ? "1" : "0", 1);
            app_log("GATE9_LAYER_ONLY_SCROLL enabled=%d source=%s",
                    (layer_only && g_smooth_first_enabled) ? 1 : 0,
                    lo_source ? lo_source : "default-on");
        }
        /* V10 isolates scrolling-thread position/bounds updates from the
         * mutable loading scene.  Keeping this as an independent restart
         * knob makes rollback possible without repackaging the engine. */
        {
            char overlay_buf[16];
            const char *overlay_source = NULL;
            bool overlay_enabled = true;

            if (read_config_text(LOG_DIR "/async-scroll-overlay.txt",
                        "data/async-scroll-overlay.txt", overlay_buf,
                        sizeof(overlay_buf), &overlay_source))
                overlay_enabled = browser_text_is_true(overlay_buf);
            setenv("BB10_WPE_ASYNC_SCROLL_OVERLAY",
                    (overlay_enabled && g_smooth_first_enabled) ? "1" : "0", 1);
            app_log("GATE9_ASYNC_SCROLL_OVERLAY enabled=%d source=%s",
                    (overlay_enabled && g_smooth_first_enabled) ? 1 : 0,
                    overlay_source ? overlay_source : "default-on");
        }
        /* B122 engine knobs are independent rollback points. PhaseBegan fixes
         * wheel latching, raster quiescence keeps CPU paint off the direct
         * gesture path, and clip culling avoids issuing GL draws for retained
         * tiles that are nowhere near the current screen. */
        {
            char value_buf[16];
            const char *phase_source = NULL;
            const char *raster_source = NULL;
            const char *cull_source = NULL;
            bool phase_began = true;
            bool raster_quiescence = true;
            bool cull_offscreen = true;

            if (read_config_text(LOG_DIR "/smooth-axis-phase-began.txt",
                        "data/smooth-axis-phase-began.txt", value_buf,
                        sizeof(value_buf), &phase_source))
                phase_began = browser_text_is_true(value_buf);
            if (read_config_text(LOG_DIR "/scroll-first-raster.txt",
                        "data/scroll-first-raster.txt", value_buf,
                        sizeof(value_buf), &raster_source))
                raster_quiescence = browser_text_is_true(value_buf);
            if (read_config_text(LOG_DIR "/cull-offscreen-tiles.txt",
                        "data/cull-offscreen-tiles.txt", value_buf,
                        sizeof(value_buf), &cull_source))
                cull_offscreen = browser_text_is_true(value_buf);
            setenv("BB10_WPE_SMOOTH_AXIS_PHASE_BEGAN",
                    phase_began ? "1" : "0", 1);
            setenv("BB10_WPE_SCROLL_FIRST_RASTER",
                    (raster_quiescence && g_smooth_first_enabled) ? "1" : "0", 1);
            setenv("BB10_WPE_CULL_OFFSCREEN_TILES",
                    cull_offscreen ? "1" : "0", 1);
            setenv("BB10_WPE_TILE_CULL_MARGIN_PX", "2", 1);
            app_log("GATE9_SCROLL_PRIORITY_V9 phase_began=%d phase_source=%s raster=%d raster_source=%s cull=%d cull_source=%s cull_margin_px=2",
                    phase_began ? 1 : 0,
                    phase_source ? phase_source : "default-on",
                    (raster_quiescence && g_smooth_first_enabled) ? 1 : 0,
                    raster_source ? raster_source : "default-on",
                    cull_offscreen ? 1 : 0,
                    cull_source ? cull_source : "default-on");
        }
        /* V12 keeps direct input at hard-zero raster, gives native kinetic
         * exactly one visible tile in the engine, and adapts idle recovery
         * within bounded base/max quotas. The legacy active-tiles export is
         * retained only for V11 rollback lineage; V12 does not consume it. */
        {
            char value_buf[24];
            const char *threshold_source = NULL;
            const char *fast_source = NULL;
            const char *slow_source = NULL;
            const char *active_source = NULL;
            const char *idle_source = NULL;
            const char *idle_max_source = NULL;
            const char *recovery_source = NULL;
            const char *upload_source = NULL;
            const char *upload_max_source = NULL;
            static char threshold_env[24];
            static char fast_env[16];
            static char slow_env[16];
            static char active_env[16];
            static char idle_env[16];
            static char idle_max_env[16];
            static char recovery_env[16];
            static char upload_env[16];
            static char upload_max_env[16];
            double fast_threshold = 0.70;
            long fast_interval_ms = 64;
            long slow_interval_ms = 32;
            long active_tiles = 1;
            long idle_tiles = 2;
            long idle_tiles_max = 2;
            long recovery_interval_ms = 32;
            long idle_upload_tiles = 2;
            long idle_upload_tiles_max = 2;

            if (read_config_text(LOG_DIR "/scroll-raster-fast-threshold.txt",
                        "data/scroll-raster-fast-threshold.txt", value_buf,
                        sizeof(value_buf), &threshold_source)) {
                char *end = NULL;
                double parsed = strtod(value_buf, &end);
                if (end != value_buf && *end == '\0' && parsed >= 0.10 &&
                        parsed <= 4.0)
                    fast_threshold = parsed;
            }
            if (read_config_text(LOG_DIR "/scroll-raster-fast-interval-ms.txt",
                        "data/scroll-raster-fast-interval-ms.txt", value_buf,
                        sizeof(value_buf), &fast_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 16 &&
                        parsed <= 96)
                    fast_interval_ms = parsed;
            }
            if (read_config_text(LOG_DIR "/scroll-raster-slow-interval-ms.txt",
                        "data/scroll-raster-slow-interval-ms.txt", value_buf,
                        sizeof(value_buf), &slow_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 16 &&
                        parsed <= 96)
                    slow_interval_ms = parsed;
            }
            if (fast_interval_ms < slow_interval_ms)
                fast_interval_ms = slow_interval_ms;
            if (read_config_text(LOG_DIR "/scroll-raster-active-tiles.txt",
                        "data/scroll-raster-active-tiles.txt", value_buf,
                        sizeof(value_buf), &active_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 1 &&
                        parsed <= 2)
                    active_tiles = parsed;
            }
            if (read_config_text(LOG_DIR "/scroll-raster-idle-tiles.txt",
                        "data/scroll-raster-idle-tiles.txt", value_buf,
                        sizeof(value_buf), &idle_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 2 &&
                        parsed <= 4)
                    idle_tiles = parsed;
            }
            if (read_config_text(LOG_DIR "/scroll-raster-idle-tiles-max.txt",
                        "data/scroll-raster-idle-tiles-max.txt", value_buf,
                        sizeof(value_buf), &idle_max_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 2 &&
                        parsed <= 4)
                    idle_tiles_max = parsed;
            }
            if (idle_tiles_max < idle_tiles)
                idle_tiles_max = idle_tiles;
            if (read_config_text(LOG_DIR "/scroll-raster-recovery-interval-ms.txt",
                        "data/scroll-raster-recovery-interval-ms.txt", value_buf,
                        sizeof(value_buf), &recovery_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 16 &&
                        parsed <= 96)
                    recovery_interval_ms = parsed;
            }
            if (read_config_text(LOG_DIR "/idle-upload-tiles.txt",
                        "data/idle-upload-tiles.txt", value_buf,
                        sizeof(value_buf), &upload_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 2 &&
                        parsed <= 4)
                    idle_upload_tiles = parsed;
            }
            if (read_config_text(LOG_DIR "/idle-upload-tiles-max.txt",
                        "data/idle-upload-tiles-max.txt", value_buf,
                        sizeof(value_buf), &upload_max_source)) {
                char *end = NULL;
                long parsed = strtol(value_buf, &end, 10);
                if (end != value_buf && *end == '\0' && parsed >= 2 &&
                        parsed <= 4)
                    idle_upload_tiles_max = parsed;
            }
            if (idle_upload_tiles_max < idle_upload_tiles)
                idle_upload_tiles_max = idle_upload_tiles;
            snprintf(threshold_env, sizeof(threshold_env), "%.2f",
                    fast_threshold);
            snprintf(fast_env, sizeof(fast_env), "%ld", fast_interval_ms);
            snprintf(slow_env, sizeof(slow_env), "%ld", slow_interval_ms);
            snprintf(active_env, sizeof(active_env), "%ld", active_tiles);
            snprintf(idle_env, sizeof(idle_env), "%ld", idle_tiles);
            snprintf(idle_max_env, sizeof(idle_max_env), "%ld", idle_tiles_max);
            snprintf(recovery_env, sizeof(recovery_env), "%ld",
                    recovery_interval_ms);
            snprintf(upload_env, sizeof(upload_env), "%ld", idle_upload_tiles);
            snprintf(upload_max_env, sizeof(upload_max_env), "%ld",
                    idle_upload_tiles_max);
            setenv("BB10_WPE_SCROLL_RASTER_FAST_THRESHOLD", threshold_env, 1);
            setenv("BB10_WPE_SCROLL_RASTER_FAST_INTERVAL_MS", fast_env, 1);
            setenv("BB10_WPE_SCROLL_RASTER_SLOW_INTERVAL_MS", slow_env, 1);
            setenv("BB10_WPE_SCROLL_RASTER_ACTIVE_TILES", active_env, 1);
            setenv("BB10_WPE_SCROLL_RASTER_IDLE_TILES", idle_env, 1);
            setenv("BB10_WPE_SCROLL_RASTER_IDLE_TILES_MAX", idle_max_env, 1);
            setenv("BB10_WPE_SCROLL_RASTER_RECOVERY_INTERVAL_MS",
                    recovery_env, 1);
            setenv("BB10_WPE_IDLE_UPLOAD_TILES", upload_env, 1);
            setenv("BB10_WPE_IDLE_UPLOAD_TILES_MAX", upload_max_env, 1);
            app_log("GATE9_SCROLL_PRIORITY_V12 fast_threshold=%s fast_ms=%s slow_ms=%s direct_tiles=0 kinetic_visible_tiles=1 legacy_active_tiles=%s idle_tiles=%s..%s recovery_ms=%s idle_upload_tiles=%s..%s painting_cap=%d sources=%s,%s,%s,%s,%s,%s,%s,%s,%s",
                    threshold_env, fast_env, slow_env, active_env, idle_env,
                    idle_max_env, recovery_env, upload_env, upload_max_env,
                    g_nicosia_painting_outstanding_cap,
                    threshold_source ? threshold_source : "default-0.70",
                    fast_source ? fast_source : "default-64",
                    slow_source ? slow_source : "default-32",
                    active_source ? active_source : "default-1",
                    idle_source ? idle_source : "default-2",
                    idle_max_source ? idle_max_source : "default-4",
                    recovery_source ? recovery_source : "default-32",
                    upload_source ? upload_source : "default-2",
                    upload_max_source ? upload_max_source : "default-4");
        }
        app_log("GATE9_SMOOTH_FIRST enabled=%d state=%s source=%s kinetic=%d kinetic_source=%s coalesce_ms=%d early_priority=%d early_source=%s tap_slop_px=%d tap_source=%s axis_decision_px=%d axis_source=%s dispatch_source=%s settle_ms=%d settle_source=%s",
                g_smooth_first_enabled ? 1 : 0, g_wpe_scroll_state_file,
                smooth_source ? smooth_source : "default-on",
                g_kinetic_scroll_enabled ? 1 : 0,
                kinetic_source ? kinetic_source : "default-off",
                g_touch_dispatch_ms,
                g_touch_early_scroll_priority ? 1 : 0,
                touch_priority_source ? touch_priority_source : "default-off",
                g_touch_tap_slop_px,
                tap_slop_source ? tap_slop_source : "default-2",
                g_touch_axis_decision_px,
                axis_decision_source ? axis_decision_source : "default-24",
                dispatch_source ? dispatch_source : "default-16",
                g_scroll_smooth_settle_ms,
                settle_source ? settle_source : "default-350");
        app_log("GATE9_NATIVE_KINETIC owner=webcore capture_ms=%s gain=%s friction=%s max_velocity=%s sources=%s,%s,%s,%s",
                kinetic_capture_buf, kinetic_gain_buf, kinetic_friction_buf,
                kinetic_max_velocity_buf,
                kinetic_capture_source ? kinetic_capture_source : "default-160",
                kinetic_gain_source ? kinetic_gain_source : "default-1.75",
                kinetic_friction_source ? kinetic_friction_source : "default-3.20",
                kinetic_max_velocity_source ? kinetic_max_velocity_source :
                    "default-4200");
        app_log("GATE9_TOUCH_AXIS_MIN px=%d source=%s",
                g_touch_axis_min_px,
                axis_min_source ? axis_min_source : "default-6");
        app_log("GATE9_TOUCH_HORIZONTAL_AXIS_MIN px=%d ratio=3:2 source=%s",
                g_touch_horizontal_axis_min_px,
                horizontal_axis_min_source ? horizontal_axis_min_source :
                    "default-16");
    }
    /* Compositor frame pacing (backend BB10_WPE_MIN_FRAME_MS): naver's
     * JS animation storm right after commit is the prime suspect for the
     * GPU-side kernel resets, so cap rendering at 20fps by default. b80
     * also seeds the per-session RAM pacing file before any child exists. */
    {
        char frame_buf[32];
        const char *frame_source = NULL;
        const char *min_frame_ms = "50";
        static char frame_override[16];

        if (read_config_text(LOG_DIR "/min-frame-ms.txt", "data/min-frame-ms.txt",
                    frame_buf, sizeof(frame_buf), &frame_source)) {
            char *end = NULL;
            long parsed = strtol(frame_buf, &end, 10);
            if (end != frame_buf && parsed >= 0 && parsed <= 600) {
                snprintf(frame_override, sizeof(frame_override), "%ld", parsed);
                min_frame_ms = frame_override;
            }
        }
        setenv("BB10_WPE_MIN_FRAME_MS", min_frame_ms, 1);
        write_wpe_pacing_file(atoi(min_frame_ms), "startup");
        app_log("GATE9_FRAME_CAP min_frame_ms=%s pacing_file=%s",
                min_frame_ms, g_wpe_pacing_file);
    }
    /* V18 gives autonomous page animation a state-specific clock. Input,
     * async scrolling, native kinetic and compositor presentation retain
     * their independent 16ms path; only page-owned animation yields more
     * aggressively while the user is moving the viewport. */
    {
        char animation_buf[16];
        char page_animation_buf[16];
        char interaction_animation_buf[16];
        char settling_animation_buf[16];
        const char *animation_source = NULL;
        const char *page_animation_source = NULL;
        const char *interaction_animation_source = NULL;
        const char *settling_animation_source = NULL;
        long animation_frame_ms = 100;
        long page_animation_frame_ms = 33;
        long interaction_animation_frame_ms = 100;
        long settling_animation_frame_ms = 66;
        static char animation_env[16];
        static char page_animation_env[16];
        static char interaction_animation_env[16];
        static char settling_animation_env[16];

        if (read_config_text(LOG_DIR "/idle-animation-frame-ms.txt",
                    "data/idle-animation-frame-ms.txt", animation_buf,
                    sizeof(animation_buf), &animation_source)) {
            char *end = NULL;
            long parsed = strtol(animation_buf, &end, 10);
            if (end != animation_buf && *end == '\0' &&
                    (parsed == 0 || (parsed >= 16 && parsed <= 100)))
                animation_frame_ms = parsed;
        }
        snprintf(animation_env, sizeof(animation_env), "%ld",
                animation_frame_ms);
        setenv("BB10_WPE_IDLE_ANIMATION_FRAME_MS", animation_env, 1);
        if (read_config_text(LOG_DIR "/page-animation-frame-ms.txt",
                    "data/page-animation-frame-ms.txt", page_animation_buf,
                    sizeof(page_animation_buf), &page_animation_source)) {
            char *end = NULL;
            long parsed = strtol(page_animation_buf, &end, 10);
            if (end != page_animation_buf && *end == '\0' &&
                    (parsed == 0 || (parsed >= 16 && parsed <= 100)))
                page_animation_frame_ms = parsed;
        }
        snprintf(page_animation_env, sizeof(page_animation_env), "%ld",
                page_animation_frame_ms);
        setenv("BB10_WPE_PAGE_ANIMATION_FRAME_MS",
                page_animation_env, 1);
        if (read_config_text(
                    LOG_DIR "/interaction-page-animation-frame-ms.txt",
                    "data/interaction-page-animation-frame-ms.txt",
                    interaction_animation_buf,
                    sizeof(interaction_animation_buf),
                    &interaction_animation_source)) {
            char *end = NULL;
            long parsed = strtol(interaction_animation_buf, &end, 10);
            if (end != interaction_animation_buf && *end == '\0' &&
                    (parsed == 0 || (parsed >= 16 && parsed <= 100)))
                interaction_animation_frame_ms = parsed;
        }
        snprintf(interaction_animation_env,
                sizeof(interaction_animation_env), "%ld",
                interaction_animation_frame_ms);
        setenv("BB10_WPE_INTERACTION_PAGE_ANIMATION_FRAME_MS",
                interaction_animation_env, 1);
        if (read_config_text(
                    LOG_DIR "/settling-page-animation-frame-ms.txt",
                    "data/settling-page-animation-frame-ms.txt",
                    settling_animation_buf, sizeof(settling_animation_buf),
                    &settling_animation_source)) {
            char *end = NULL;
            long parsed = strtol(settling_animation_buf, &end, 10);
            if (end != settling_animation_buf && *end == '\0' &&
                    (parsed == 0 || (parsed >= 16 && parsed <= 100)))
                settling_animation_frame_ms = parsed;
        }
        snprintf(settling_animation_env,
                sizeof(settling_animation_env), "%ld",
                settling_animation_frame_ms);
        setenv("BB10_WPE_SETTLING_PAGE_ANIMATION_FRAME_MS",
                settling_animation_env, 1);
        app_log("GATE18_PAGE_ANIMATION idle_ms=%ld loading_ms=%ld interaction_ms=%ld settling_ms=%ld input_compositor_ms=16 sources=%s,%s,%s,%s",
                animation_frame_ms, page_animation_frame_ms,
                interaction_animation_frame_ms,
                settling_animation_frame_ms,
                animation_source ? animation_source : "default-100",
                page_animation_source ? page_animation_source :
                    "default-33",
                interaction_animation_source ? interaction_animation_source :
                    "default-100",
                settling_animation_source ? settling_animation_source :
                    "default-66");
    }
    /* GPU completion fence (glFinish before selected frame-complete acks).
     * gpu-fence.txt=0 disables; N waits every Nth frame. */
    {
        /* Current P1 profile disables frame-complete glFinish. Keep the
         * interval knob for immediate rollback if a driver queue issue returns. */
        char fence_buf[16];
        const char *fence_source = NULL;
        static char fence_env[8];
        int fence_interval = 0;

        if (read_config_text(LOG_DIR "/gpu-fence.txt", "data/gpu-fence.txt",
                    fence_buf, sizeof(fence_buf), &fence_source)) {
            char *end = NULL;
            long parsed = strtol(fence_buf, &end, 10);
            if (end != fence_buf && parsed >= 0 && parsed <= 30)
                fence_interval = (int)parsed;
        }
        snprintf(fence_env, sizeof(fence_env), "%d", fence_interval);
        setenv("BB10_WPE_GPU_FENCE", fence_env, 1);
        app_log("GATE9_GPU_FENCE interval=%d source=%s", fence_interval,
                fence_source ? fence_source : "default");
    }
    /* GPU live-texture budget for the WebKit backpressure patch. The proven
     * device profile is 128MB. b59 widens the permitted range to 256MB so the
     * layer-only engine can retain more composited tiles on the ~1GB-free
     * device; retention v7 already converts FBO OOM into global texture
     * pressure, so an oversized budget degrades by eviction, not by the
     * b34-era driver death. Raise stepwise (192 first) and only under the
     * scroll gate. */
    {
        char budget_buf[32];
        const char *budget_source = NULL;
        const char *budget_mb = "128";
        static char budget_override[16];

        if (read_config_text(LOG_DIR "/texture-budget-mb.txt", "data/texture-budget-mb.txt",
                    budget_buf, sizeof(budget_buf), &budget_source)) {
            char *end = NULL;
            long parsed = strtol(budget_buf, &end, 10);
            if (end != budget_buf && parsed >= 64 && parsed <= 256) {
                snprintf(budget_override, sizeof(budget_override), "%ld", parsed);
                budget_mb = budget_override;
            }
        }
        setenv("BB10_WPE_TEXTURE_BUDGET_MB", budget_mb, 1);
        app_log("GATE9_TEXTURE_BUDGET mb=%s", budget_mb);
    }
    {
        char prepaint_buf[32];
        const char *prepaint_source = NULL;
        char prepaint_mid_buf[32];
        char prepaint_max_buf[32];
        const char *prepaint_mid_source = NULL;
        const char *prepaint_max_source = NULL;
        long prepaint_viewports = 2;
        long prepaint_viewports_mid = 4;
        long prepaint_viewports_max = 6;
        static char prepaint_env[16];
        static char prepaint_mid_env[16];
        static char prepaint_max_env[16];

        if (read_config_text(LOG_DIR "/idle-prepaint-viewports.txt",
                    "data/idle-prepaint-viewports.txt", prepaint_buf,
                    sizeof(prepaint_buf), &prepaint_source)) {
            char *end = NULL;
            long parsed = strtol(prepaint_buf, &end, 10);
            if (end != prepaint_buf && *end == '\0' && parsed >= 2 &&
                    parsed <= 32)
                prepaint_viewports = parsed;
        }
        if (read_config_text(LOG_DIR "/idle-prepaint-viewports-mid.txt",
                    "data/idle-prepaint-viewports-mid.txt", prepaint_mid_buf,
                    sizeof(prepaint_mid_buf), &prepaint_mid_source)) {
            char *end = NULL;
            long parsed = strtol(prepaint_mid_buf, &end, 10);
            if (end != prepaint_mid_buf && *end == '\0' && parsed >= 2 &&
                    parsed <= 32)
                prepaint_viewports_mid = parsed;
        }
        if (read_config_text(LOG_DIR "/idle-prepaint-viewports-max.txt",
                    "data/idle-prepaint-viewports-max.txt", prepaint_max_buf,
                    sizeof(prepaint_max_buf), &prepaint_max_source)) {
            char *end = NULL;
            long parsed = strtol(prepaint_max_buf, &end, 10);
            if (end != prepaint_max_buf && *end == '\0' && parsed >= 2 &&
                    parsed <= 32)
                prepaint_viewports_max = parsed;
        }
        if (prepaint_viewports_mid < prepaint_viewports)
            prepaint_viewports_mid = prepaint_viewports;
        if (prepaint_viewports_max < prepaint_viewports_mid)
            prepaint_viewports_max = prepaint_viewports_mid;
        snprintf(prepaint_env, sizeof(prepaint_env), "%ld", prepaint_viewports);
        snprintf(prepaint_mid_env, sizeof(prepaint_mid_env), "%ld",
                prepaint_viewports_mid);
        snprintf(prepaint_max_env, sizeof(prepaint_max_env), "%ld",
                prepaint_viewports_max);
        setenv("BB10_WPE_IDLE_PREPAINT_VIEWPORTS", prepaint_env, 1);
        setenv("BB10_WPE_IDLE_PREPAINT_VIEWPORTS_MID", prepaint_mid_env, 1);
        setenv("BB10_WPE_IDLE_PREPAINT_VIEWPORTS_MAX", prepaint_max_env, 1);
        app_log("GATE9_IDLE_PREPAINT viewports=%ld/%ld/%ld interval_ms=50-fixed sources=%s,%s,%s policy=post-load-adaptive-extent-bounded-work",
                prepaint_viewports, prepaint_viewports_mid,
                prepaint_viewports_max,
                prepaint_source ? prepaint_source : "default-2",
                prepaint_mid_source ? prepaint_mid_source : "default-4",
                prepaint_max_source ? prepaint_max_source : "default-6");
    }
    {
        char retention_buf[32];
        const char *retention_source = NULL;
        long retention_pixels = 50000;
        static char retention_env[16];

        if (read_config_text(LOG_DIR "/tile-retention-pixels.txt",
                    "data/tile-retention-pixels.txt", retention_buf,
                    sizeof(retention_buf), &retention_source)) {
            char *end = NULL;
            long parsed = strtol(retention_buf, &end, 10);
            if (end != retention_buf && parsed >= 4096 && parsed <= 50000)
                retention_pixels = parsed;
        }
        snprintf(retention_env, sizeof(retention_env), "%ld", retention_pixels);
        setenv("BB10_WPE_RETENTION_PIXELS", retention_env, 1);
        app_log("GATE9_TILE_RETENTION pixels=%ld source=%s",
                retention_pixels,
                retention_source ? retention_source : "default-50000");
    }
    configure_e1_runtime_environment();
    setenv("LANG", "en_US.UTF-8", 1);
    setenv("LC_ALL", "en_US.UTF-8", 1);
    setenv("LC_CTYPE", "en_US.UTF-8", 1);
    setenv("CHARSET", "UTF-8", 1);
    setenv("G_FILENAME_ENCODING", "UTF-8", 1);
    active_locale = setlocale(LC_ALL, "");
    if (!active_locale) {
        setenv("LANG", "C.UTF-8", 1);
        setenv("LC_ALL", "C.UTF-8", 1);
        setenv("LC_CTYPE", "C.UTF-8", 1);
        active_locale = setlocale(LC_ALL, "");
    }
    if (!active_locale) {
        setenv("LANG", "UTF-8", 1);
        setenv("LC_ALL", "UTF-8", 1);
        setenv("LC_CTYPE", "UTF-8", 1);
        active_locale = setlocale(LC_ALL, "");
    }
    snprintf(dbus_session_address, sizeof(dbus_session_address), "unix:path=%s/data/no-dbus-session", home ? home : ".");
    snprintf(dbus_system_address, sizeof(dbus_system_address), "unix:path=%s/data/no-dbus-system", home ? home : ".");
    snprintf(xdg_cache_home, sizeof(xdg_cache_home), "%s/data/cache", home ? home : ".");
    snprintf(fontconfig_cache_dir, sizeof(fontconfig_cache_dir), "%s/fontconfig", xdg_cache_home);
    mkdir_if_needed(xdg_cache_home);
    mkdir_if_needed(fontconfig_cache_dir);

    setenv("GIO_USE_VFS", "local", 1);
    setenv("GIO_USE_TLS", "openssl", 1);
    setenv("GIO_EXTRA_MODULES", gio_modules_dir, 1);
    setenv("GIO_MODULE_DIR", gio_modules_dir, 1);
    setenv("XDG_CACHE_HOME", xdg_cache_home, 1);
    setenv("FONTCONFIG_CACHE_PATH", fontconfig_cache_dir, 1);
    setenv("FC_CACHEDIR", fontconfig_cache_dir, 1);
    errno = 0;
    if (copy_file_contents(ca_cert_file, shared_ca_cert_file) == 0) {
        app_log("ca bundle staged source=%s dest=%s", ca_cert_file, shared_ca_cert_file);
    } else {
        app_log("ca bundle stage failed source=%s dest=%s errno=%d", ca_cert_file, shared_ca_cert_file, errno);
    }
    setenv("SSL_CERT_FILE", shared_ca_cert_file, 1);
    setenv("G_TLS_CA_FILE", shared_ca_cert_file, 1);
    setenv("GSETTINGS_BACKEND", "memory", 1);
    setenv("DBUS_SESSION_BUS_ADDRESS", dbus_session_address, 1);
    setenv("DBUS_SYSTEM_BUS_ADDRESS", dbus_system_address, 1);
    app_log("GATE6_VISUAL_ENV group=%s position=%s,%s buffer=%sx%s display=%sx%s",
            wpe_window_group, wpe_web_x, wpe_web_y,
            wpe_web_width, wpe_web_height,
            wpe_display_width, wpe_display_height);

    errno = 0;
    tmp_mkdir_rc = mkdir_if_needed("/tmp");
    tmp_mkdir_errno = errno;
    app_log("runtime tmp mkdir rc=%d errno=%d", tmp_mkdir_rc, tmp_mkdir_errno);
    ensure_runtime_symlink("data/wpe-lib", wpe_lib_runtime_dir);
    ensure_runtime_symlink("data/wpe-webkit-2.0", wpe_libexec_runtime_dir);
    if (tmp_mkdir_rc == 0) {
        ensure_runtime_symlink("/tmp/wpe-lib", wpe_lib_runtime_dir);
        ensure_runtime_symlink("/tmp/wpe-webkit-2.0", wpe_libexec_runtime_dir);
    } else {
        app_log("runtime tmp symlinks skipped errno=%d", tmp_mkdir_errno);
    }

    app_log("wpe env package=%s native=%s exec=%s old_ld=%s new_ld=%s locale=%s lang=%s language=%s lc_all=%s charset=%s gio_vfs=%s gio_tls=%s gio_modules=%s ssl_cert=%s cache=%s fontconfig_cache=%s dbus_session=%s",
            package_name,
            native_dir,
            exec_dir,
            old_library_path ? old_library_path : "unset",
            getenv("LD_LIBRARY_PATH") ? getenv("LD_LIBRARY_PATH") : "unset",
            active_locale ? active_locale : "unset",
            getenv("LANG") ? getenv("LANG") : "unset",
            getenv("LANGUAGE") ? getenv("LANGUAGE") : "unset",
            getenv("LC_ALL") ? getenv("LC_ALL") : "unset",
            getenv("CHARSET") ? getenv("CHARSET") : "unset",
            getenv("GIO_USE_VFS") ? getenv("GIO_USE_VFS") : "unset",
            getenv("GIO_USE_TLS") ? getenv("GIO_USE_TLS") : "unset",
            getenv("GIO_EXTRA_MODULES") ? getenv("GIO_EXTRA_MODULES") : "unset",
            getenv("SSL_CERT_FILE") ? getenv("SSL_CERT_FILE") : "unset",
            getenv("XDG_CACHE_HOME") ? getenv("XDG_CACHE_HOME") : "unset",
            getenv("FONTCONFIG_CACHE_PATH") ? getenv("FONTCONFIG_CACHE_PATH") : "unset",
            getenv("DBUS_SESSION_BUS_ADDRESS") ? getenv("DBUS_SESSION_BUS_ADDRESS") : "unset");
    if (g_app_diagnostics_enabled) {
        log_path_probe("native", native_dir);
        log_path_probe("lib", lib_dir);
        log_path_probe("webprocess", web_process);
        log_path_probe("networkprocess", network_process);
        log_path_probe("injected-bundle", injected_bundle);
        log_path_probe("shared-ca", shared_ca_cert_file);
        probe_random_api();
    }
}

static void close_app_logs(void)
{
    startup_timing_log("event=SESSION_END free_mb=%lld", device_free_memory_mb());
    app_log("log closing");
    flush_runtime_logs_if_due(true);

    if (g_slack_captcha_probe_log) {
        slack_captcha_probe_log("event=STOP reason=app-close samples=%u generation=%u",
                g_state.browser_slack_probe_samples,
                g_state.browser_slack_probe_generation);
        fclose(g_slack_captcha_probe_log);
        g_slack_captcha_probe_log = NULL;
    }

    if (g_startup_timing_log) {
        fclose(g_startup_timing_log);
        g_startup_timing_log = NULL;
    }

    if (g_crash_sandbox_fd >= 0) {
        close(g_crash_sandbox_fd);
        g_crash_sandbox_fd = -1;
    }
    if (g_crash_shared_fd >= 0) {
        close(g_crash_shared_fd);
        g_crash_shared_fd = -1;
    }

    if (g_touch_log) {
        fclose(g_touch_log);
        g_touch_log = NULL;
    }

    if (g_debug_log) {
        fclose(g_debug_log);
        g_debug_log = NULL;
    }

    free(g_packaged_settings_contents);
    g_packaged_settings_contents = NULL;
    g_packaged_settings_loaded = false;
}

static const char *gate_name(port_gate_t gate)
{
    switch (gate) {
    case PORT_GATE_NATIVE_SCREEN:
        return "Gate 1: Native Screen/EGL smoke";
    case PORT_GATE_JSC:
        return "Gate 2: JavaScriptCore runtime smoke";
    case PORT_GATE_WPE:
        return "Gate 3: WPE/WebKit loader smoke";
    case PORT_GATE_NETWORK:
        return "Gate 4: HTTPS/TLS smoke";
    case PORT_GATE_PRODUCT:
        return "Gate 5: single-tab shell";
    default:
        return "Unknown";
    }
}

static void set_jsc_status(app_state_t *state, bool ok, const char *format, ...)
{
    va_list args;

    state->jsc_smoke_ok = ok;

    va_start(args, format);
    vsnprintf(state->jsc_status, sizeof(state->jsc_status), format, args);
    va_end(args);

    state->jsc_smoke_ran = true;
    g_native_overlay_dirty = true;
    app_log("JSC_SMOKE_%s: %s", ok ? "OK" : "FAIL", state->jsc_status);
    fprintf(stderr, "JSC_SMOKE_%s: %s\n", ok ? "OK" : "FAIL", state->jsc_status);
}

static void set_wpe_status(app_state_t *state, bool ok, const char *format, ...)
{
    va_list args;

    state->wpe_smoke_ok = ok;

    va_start(args, format);
    vsnprintf(state->wpe_status, sizeof(state->wpe_status), format, args);
    va_end(args);

    state->wpe_smoke_ran = true;
    g_native_overlay_dirty = true;
    app_log("WPE_LOAD_%s: %s", ok ? "OK" : "FAIL", state->wpe_status);
    fprintf(stderr, "WPE_LOAD_%s: %s\n", ok ? "OK" : "FAIL", state->wpe_status);
}

static void set_browser_status(app_state_t *state, const char *format, ...)
{
    va_list args;

    va_start(args, format);
    vsnprintf(state->browser_status, sizeof(state->browser_status), format, args);
    va_end(args);

    g_native_overlay_dirty = true;
    if (g_app_diagnostics_enabled)
        app_log("BROWSER_STATUS updated=1 length=%u",
                (unsigned int)strlen(state->browser_status));
}

static int browser_profile_size(int profile)
{
    int width;
    switch (profile) {
    case 1:
        width = 540;
        break;
    case 2:
        width = 420;
        break;
    case 0:
    default:
        width = 720;
        break;
    }
    return width * 100 / g_render_scale_pct;
}

static int browser_profile_height(int profile)
{
    if (profile == 0) {
        int physical_height = g_fullscreen_after_load_enabled ?
            BROWSER_DEFAULT_VIEW_WIDTH : BROWSER_DEFAULT_VIEW_HEIGHT;
        return physical_height * 100 / g_render_scale_pct;
    }

    return browser_profile_size(profile);
}

static int browser_webview_inset(void)
{
    if (!g_fullscreen_after_load_enabled)
        return BROWSER_TOOLBAR_HEIGHT;
    return g_state.browser_webview_destination_y > 0 ?
        g_state.browser_webview_destination_y : 0;
}

static int browser_desired_webview_inset(const app_state_t *state)
{
    int reveal;

    if (!state)
        return 0;
    if (!g_fullscreen_after_load_enabled)
        return BROWSER_TOOLBAR_HEIGHT;
    if (state->browser_home_visible || !state->browser_top_tab_visible)
        return 0;
    if (browser_url_uses_internal_scroll_web_app(
                state->browser_committed_url))
        return 0;

    /* Normal documents reserve only the compact 36px chrome. The 72px editor
     * remains an overlay, and internal-scroll apps overlay both states so a
     * fixed bottom composer is never translated below the display. */
    reveal = state->browser_top_tab_reveal_px;
    return clamp_int(reveal, 0, BROWSER_TOP_TAB_HEIGHT);
}

static bool browser_webview_geometry_deferred(const app_state_t *state)
{
    return state && (state->browser_touch_active ||
        state->browser_trackpad_scroll_active || state->browser_pinch_active ||
        state->browser_pinch_block_until_release ||
        state->browser_scroll_kinetic_active ||
        state->browser_scroll_settle_until_ms > now_ms());
}

static void browser_compact_web_windows(app_state_t *state)
{
    int old_count;
    int read_index;
    int write_index = 0;

    if (!state)
        return;
    old_count = state->browser_web_window_count;
    for (read_index = 0; read_index < old_count; ++read_index) {
        if (!state->browser_web_windows[read_index])
            continue;
        state->browser_web_windows[write_index] =
            state->browser_web_windows[read_index];
        state->browser_web_window_geometry_failures[write_index] =
            state->browser_web_window_geometry_failures[read_index];
        write_index++;
    }
    state->browser_web_window_count = write_index;
    while (write_index < old_count) {
        state->browser_web_windows[write_index] = NULL;
        state->browser_web_window_geometry_failures[write_index] = 0;
        write_index++;
    }
}

static bool browser_sync_webview_destination(app_state_t *state, bool force,
        const char *reason)
{
    int destination_y;
    int destination_height;
    int position[2];
    int size[2];
    int applied = 0;
    int failed = 0;
    int initially_tracked = 0;
    int pruned = 0;
    int retained_failed = 0;
    int verified = 0;
    int mismatch = 0;
    int size_preserved = 0;
    int size_repaired = 0;
    bool destination_applied;
    bool flush_ok = true;
    int i;

    if (!state)
        return false;
    if (force)
        state->browser_webview_destination_dirty = true;
    if (browser_webview_geometry_deferred(state)) {
        state->browser_webview_destination_dirty = true;
        return false;
    }
    /* A 720x50 Chrome View may briefly look like a Site child while Screen is
     * publishing its final geometry. Wait for its explicit classification so
     * the address surface is never resized as page content. */
    if (g_chrome_view_active && !g_chrome_screen_window) {
        state->browser_webview_destination_dirty = true;
        return false;
    }

    destination_y = browser_desired_webview_inset(state);
    /* SCREEN_PROPERTY_SIZE is the destination rectangle.  Shrinking it from
     * 720 to 684 while the WPE buffer/source remains 720 high scales every
     * page pixel and creates the visible stretch/squash during chrome reveal.
     * Keep the Site surface at its native 720x720 and translate it instead;
     * the display naturally clips the bottom by the same inset. */
    destination_height = state->browser_view_height > 0 ?
        state->browser_view_height : state->screen_height;
    if (destination_height <= 0)
        destination_height = BROWSER_DEFAULT_VIEW_WIDTH;
    if (!force && state->browser_webview_destination_retry_after_ms > now_ms())
        return false;
    if (!force && !state->browser_webview_destination_dirty &&
            destination_y == state->browser_webview_destination_y &&
            destination_height == state->browser_webview_destination_height)
        return true;

    position[0] = 0;
    position[1] = destination_y;
    size[0] = state->screen_width > 0 ? state->screen_width :
        BROWSER_DEFAULT_VIEW_WIDTH;
    size[1] = destination_height;
    for (i = 0; i < state->browser_web_window_count; ++i) {
        screen_window_t window = state->browser_web_windows[i];
        int actual_size_before[2] = { -1, -1 };
        int position_rc;
        int size_rc;
        int size_read_rc;
        int saved_errno;

        if (!window)
            continue;
        initially_tracked++;
        size_read_rc = screen_get_window_property_iv(window,
                SCREEN_PROPERTY_SIZE, actual_size_before);
        errno = 0;
        position_rc = screen_set_window_property_iv(window,
                SCREEN_PROPERTY_POSITION, position);
        if (position_rc != 0) {
            size_rc = -1;
        } else if (size_read_rc == 0 &&
                actual_size_before[0] == size[0] &&
                actual_size_before[1] == size[1]) {
            /* Compact chrome is a pure translation.  Rewriting an unchanged
             * destination SIZE on every animation frame can still make the
             * BB10 Screen compositor schedule a resize/resample pass. */
            size_rc = 0;
            size_preserved++;
        } else {
            size_rc = screen_set_window_property_iv(window,
                    SCREEN_PROPERTY_SIZE, size);
            if (size_rc == 0)
                size_repaired++;
        }
        if (position_rc == 0 && size_rc == 0) {
            applied++;
            state->browser_web_window_geometry_failures[i] = 0;
        } else {
            saved_errno = errno;
            failed++;
            if (state->browser_web_window_geometry_failures[i] < 255)
                state->browser_web_window_geometry_failures[i]++;
            app_log("GATE9_WEBVIEW_DESTINATION_FAIL window=%p position_rc=%d size_rc=%d errno=%d reason=%s",
                    (void *)window, position_rc, size_rc, saved_errno,
                    reason ? reason : "unknown");
            /* Only invalid/destroyed handles are pruned immediately. A live
             * Screen child can reject a property transiently while its
             * renderer target is being reattached, so retain other failures
             * for a bounded retry instead of losing the only Site window. */
            if (saved_errno == ESRCH || saved_errno == ENOENT ||
                    state->browser_web_window_geometry_failures[i] >= 3) {
                state->browser_web_windows[i] = NULL;
                pruned++;
            } else {
                retained_failed++;
            }
        }
    }
    if (pruned > 0)
        browser_compact_web_windows(state);

    /* Keep the target even before the Site child is discovered; registration
     * will apply it to the new window. Do not change BUFFER_SIZE, SOURCE_SIZE,
     * WPE backend size, or native destination size here. Only POSITION moves,
     * so chrome never causes WebKit relayout or Screen resampling. */
    if (applied > 0 && bbutil_screen_context() &&
            screen_flush_context(bbutil_screen_context(), 0) != 0) {
        flush_ok = false;
        app_log("GATE9_WEBVIEW_DESTINATION_FLUSH_FAIL errno=%d reason=%s",
                errno, reason ? reason : "unknown");
    }
    if (force && applied > 0 && flush_ok) {
        for (i = 0; i < state->browser_web_window_count; ++i) {
            int actual_position[2] = { -1, -1 };
            int actual_size[2] = { -1, -1 };
            screen_window_t window = state->browser_web_windows[i];
            int position_rc;
            int size_rc;

            if (!window)
                continue;
            position_rc = screen_get_window_property_iv(window,
                    SCREEN_PROPERTY_POSITION, actual_position);
            size_rc = screen_get_window_property_iv(window,
                    SCREEN_PROPERTY_SIZE, actual_size);
            if (position_rc == 0 && size_rc == 0 &&
                    actual_position[0] == position[0] &&
                    actual_position[1] == position[1] &&
                    actual_size[0] == size[0] && actual_size[1] == size[1]) {
                verified++;
            } else {
                mismatch++;
                app_log("GATE9_WEBVIEW_DESTINATION_READBACK_FAIL window=%p actual=%d,%d/%dx%d expected=%d,%d/%dx%d rc=%d/%d reason=%s",
                        (void *)window, actual_position[0], actual_position[1],
                        actual_size[0], actual_size[1], position[0], position[1],
                        size[0], size[1], position_rc, size_rc,
                        reason ? reason : "unknown");
            }
        }
        if (mismatch > 0)
            flush_ok = false;
    }
    destination_applied = initially_tracked == 0 ||
        (applied > 0 && retained_failed == 0);
    if (destination_applied && flush_ok) {
        state->browser_webview_destination_y = destination_y;
        state->browser_webview_destination_height = destination_height;
        state->browser_webview_destination_dirty = false;
        state->browser_webview_destination_retry_after_ms = 0;
    } else {
        state->browser_webview_destination_dirty = true;
        state->browser_webview_destination_retry_after_ms = now_ms() + 64;
    }
    if (force || applied > 0 || failed > 0) {
        app_log("GATE9_WEBVIEW_DESTINATION y=%d height=%d applied=%d failed=%d pruned=%d retained_failed=%d verified=%d mismatch=%d size_preserved=%d size_repaired=%d force=%d reason=%s",
                destination_y, destination_height, applied, failed, pruned,
                retained_failed, verified, mismatch, size_preserved,
                size_repaired,
                force ? 1 : 0, reason ? reason : "unknown");
    }
    return destination_applied && flush_ok;
}

static void browser_step_webview_destination_reassert(app_state_t *state)
{
    static const int retry_delays_ms[] = { 16, 64, 250 };
    long long now;
    bool applied;

    if (!state || state->browser_webview_reassert_due_ms <= 0)
        return;
    now = now_ms();
    if (now < state->browser_webview_reassert_due_ms)
        return;
    if (!state->browser_navigator_active) {
        state->browser_webview_reassert_due_ms = 0;
        state->browser_webview_reassert_pass = 0;
        return;
    }
    if (browser_webview_geometry_deferred(state)) {
        state->browser_webview_reassert_due_ms = now + 64;
        return;
    }
    applied = browser_sync_webview_destination(state, true,
            "bounded-reassert");
    state->browser_webview_reassert_pass++;
    if (state->browser_webview_reassert_pass <
            (int)(sizeof(retry_delays_ms) / sizeof(retry_delays_ms[0]))) {
        state->browser_webview_reassert_due_ms = now +
            retry_delays_ms[state->browser_webview_reassert_pass];
    } else {
        state->browser_webview_reassert_due_ms = 0;
        state->browser_webview_reassert_pass = 0;
    }
    if (!applied)
        state->browser_webview_destination_dirty = true;
}

static void browser_reserve_loading_chrome_inset(app_state_t *state,
        const char *reason)
{
    if (!state)
        return;

    /* A new WPE renderer target can asynchronously restore the Site child to
     * 720x720 at y=0. Apply the compact chrome inset before dispatching the
     * navigation, then repeat it at bounded intervals so that a late Screen
     * write cannot leave the first page underneath the address bar. */
    state->browser_webview_destination_dirty = true;
    /* Load callbacks may arrive after Navigator has detached the child.
     * Foreground restore already performs its own forced sync and bounded
     * reassert, so avoid accumulating Screen failures while backgrounded. */
    if (!state->browser_navigator_active) {
        state->browser_webview_reassert_due_ms = 0;
        state->browser_webview_reassert_pass = 0;
        return;
    }
    browser_sync_webview_destination(state, true,
            reason ? reason : "loading-chrome-inset");
    state->browser_webview_reassert_due_ms = now_ms() + 16;
    state->browser_webview_reassert_pass = 0;
}

static const char *browser_mode_name(browser_mode_t mode)
{
    switch (mode) {
    case BROWSER_MODE_FULL_JS:
        return "full-js";
    case BROWSER_MODE_COMPAT_JS:
        return "compat-js";
    case BROWSER_MODE_SAFE_JS_OFF:
        return "safe-js-off";
    default:
        return "unknown";
    }
}

static browser_mode_t browser_parse_mode(const char *text)
{
    if (!text || !text[0]) {
        return BROWSER_MODE_COMPAT_JS;
    }

    if (strcasecmp(text, "full") == 0 || strcasecmp(text, "full-js") == 0 ||
            strcasecmp(text, "js") == 0 || strcasecmp(text, "on") == 0) {
        return BROWSER_MODE_FULL_JS;
    }
    if (strcasecmp(text, "safe") == 0 || strcasecmp(text, "safe-js-off") == 0 ||
            strcasecmp(text, "js-off") == 0 || strcasecmp(text, "off") == 0) {
        return BROWSER_MODE_SAFE_JS_OFF;
    }

    return BROWSER_MODE_COMPAT_JS;
}

static void browser_load_config(app_state_t *state)
{
    char buffer[BROWSER_UA_LEN];
    const char *source_path = NULL;

    state->browser_mode = BROWSER_MODE_COMPAT_JS;
    state->browser_home_visible = true;
    state->browser_home_search_editing = false;
    state->browser_native_touch_captured = false;
    state->browser_native_touch_id = -1;
    state->browser_home_pressed_slot = -1;
    state->browser_home_press_inside = false;
    state->browser_home_press_touch_id = -1;
    state->browser_top_tab_reveal_px = 0;
    state->browser_top_tab_target_px = 0;
    state->browser_top_tab_animation_from_px = 0;
    state->browser_top_tab_animation_started_ms = 0;
    state->browser_top_tab_animation_last_frame_ms = 0;
    state->browser_touch_chrome_direction_decided = false;
    state->browser_webview_destination_y =
        g_fullscreen_after_load_enabled ? 0 : BROWSER_TOOLBAR_HEIGHT;
    /* The compact bar crops a translated native-size Site surface.  Do not
     * initialise this to screen-height-inset: input mapping would briefly
     * inherit the same vertical scale distortion fixed by destination sync. */
    state->browser_webview_destination_height =
        state->browser_view_height > 0 ? state->browser_view_height :
        (g_fullscreen_after_load_enabled ? BROWSER_DEFAULT_VIEW_WIDTH :
         BROWSER_DEFAULT_VIEW_HEIGHT);
    state->browser_webview_destination_dirty = true;
    state->browser_webview_destination_retry_after_ms = 0;
    state->browser_webview_reassert_due_ms = 0;
    state->browser_webview_reassert_pass = 0;
    state->browser_trackpad_chrome_direction = 0;
    state->browser_trackpad_chrome_accum_y = 0;
    state->browser_trackpad_velocity_y = 0.0;
    state->browser_trackpad_last_step_ms = 0;
    state->browser_home_query_cursor = 0;
    state->browser_home_query[0] = '\0';
    state->browser_mode_configured = false;
    state->browser_ua_configured = false;
    g_browser_use_webkit_default_ua = false;
    snprintf(state->browser_ua, sizeof(state->browser_ua), "%s", BROWSER_MOBILE_UA);

    if (read_config_text(MODE_FILE, SANDBOX_MODE_FILE, buffer, sizeof(buffer), &source_path)) {
        state->browser_mode = browser_parse_mode(buffer);
        state->browser_mode_configured = true;
        app_log("GATE5_MODE_CONFIG source=%s raw=%s mode=%s",
                source_path ? source_path : "(unknown)",
                buffer,
                browser_mode_name(state->browser_mode));
    } else {
        app_log("GATE5_MODE_CONFIG source=default mode=%s missing=%s,%s errno=%d",
                browser_mode_name(state->browser_mode), MODE_FILE, SANDBOX_MODE_FILE, errno);
    }

    if (read_config_text(UA_FILE, SANDBOX_UA_FILE, buffer, sizeof(buffer), &source_path)) {
        if (strcasecmp(buffer, "webkit") == 0 ||
                strcasecmp(buffer, "engine-default") == 0) {
            g_browser_use_webkit_default_ua = true;
            state->browser_ua[0] = '\0';
        } else if (strcasecmp(buffer, "bb10") == 0 || strcasecmp(buffer, "legacy-bb10") == 0) {
            snprintf(state->browser_ua, sizeof(state->browser_ua), "%s", BROWSER_LEGACY_BB10_UA);
        } else if (strcasecmp(buffer, "chromium") == 0 ||
                strcasecmp(buffer, "chrome") == 0 ||
                strcasecmp(buffer, "android") == 0) {
            snprintf(state->browser_ua, sizeof(state->browser_ua), "%s", BROWSER_CHROMIUM_UA);
        } else if (strcasecmp(buffer, "safari") == 0 || strcasecmp(buffer, "default") == 0) {
            snprintf(state->browser_ua, sizeof(state->browser_ua), "%s", BROWSER_MOBILE_UA);
        } else {
            snprintf(state->browser_ua, sizeof(state->browser_ua), "%s", buffer);
        }
        state->browser_ua_configured = true;
        app_log("GATE5_UA_CONFIG source=%s raw=%s effective=%s",
                source_path ? source_path : "(unknown)",
                buffer,
                g_browser_use_webkit_default_ua ? "webkit-default" : state->browser_ua);
    } else {
        app_log("GATE5_UA_CONFIG source=default effective=%s missing=%s,%s errno=%d",
                state->browser_ua, UA_FILE, SANDBOX_UA_FILE, errno);
    }

    state->browser_mem_guard_mb = BROWSER_MEM_GUARD_DEFAULT_MB;
    if (read_config_text(MEM_GUARD_FILE, SANDBOX_MEM_GUARD_FILE, buffer, sizeof(buffer), &source_path)) {
        char *end = NULL;
        long parsed = strtol(buffer, &end, 10);

        if (end != buffer && parsed >= 0 && parsed <= 2048) {
            state->browser_mem_guard_mb = (int)parsed;
            if (state->browser_mem_guard_mb > 0 &&
                    state->browser_mem_guard_mb < BROWSER_MEM_GUARD_MIN_MB) {
                app_log("GATE7_MEM_GUARD_CLAMP raw=%ld min_mb=%d",
                        parsed, BROWSER_MEM_GUARD_MIN_MB);
                state->browser_mem_guard_mb = BROWSER_MEM_GUARD_MIN_MB;
            }
        }
        app_log("GATE7_MEM_GUARD_CONFIG source=%s raw=%s guard_mb=%d",
                source_path ? source_path : "(unknown)",
                buffer,
                state->browser_mem_guard_mb);
    } else {
        app_log("GATE7_MEM_GUARD_CONFIG source=default guard_mb=%d missing=%s,%s errno=%d",
                state->browser_mem_guard_mb, MEM_GUARD_FILE, SANDBOX_MEM_GUARD_FILE, errno);
    }

    /* b52: default observe-only. With the GPU fence keeping GL clean and
     * crash-parking keeping the phone alive, the watchdog's remaining job is
     * telemetry: the b51 endurance run proved it kills healthy sessions
     * (naver post-load growth ~180MB real, well under what the same phone
     * survives). drain-policy.txt: observe|suspend|terminate. */
    state->browser_drain_policy_terminate = false;
    state->browser_drain_policy_suspend = false;
    if (read_config_text(LOG_DIR "/drain-policy.txt", "data/drain-policy.txt",
                buffer, sizeof(buffer), &source_path)) {
        state->browser_drain_policy_terminate =
                strcasecmp(buffer, "terminate") == 0;
        state->browser_drain_policy_suspend =
                strcasecmp(buffer, "suspend") == 0;
    }
    app_log("GATE9_DRAIN_POLICY terminate=%d suspend=%d (default observe-only)",
            state->browser_drain_policy_terminate ? 1 : 0,
            state->browser_drain_policy_suspend ? 1 : 0);

    state->browser_auto_recover = false;
    if (read_config_text(LOG_DIR "/auto-recover.txt", "data/auto-recover.txt",
                buffer, sizeof(buffer), &source_path)) {
        state->browser_auto_recover = strcasecmp(buffer, "on") == 0;
    }
    app_log("GATE9_AUTO_RECOVER enabled=%d", state->browser_auto_recover ? 1 : 0);

    /* These helpers cache their settings on first use. Resolve them during
     * startup instead of making the first optical-trackpad packet perform six
     * filesystem reads and diagnostic writes on the input-critical path. */
    (void)browser_trackpad_scroll_enabled();
    (void)browser_trackpad_scroll_scale_percent();
    (void)browser_trackpad_dispatch_interval_ms();
    (void)browser_trackpad_kinetic_idle_ms();
    (void)browser_trackpad_resample_decay();
    (void)browser_trackpad_joystick_direction();
}

static void browser_set_bool_setting(void *settings,
        WebKitSettingsSetBoolFn setter,
        const char *name,
        int enabled)
{
    if (!setter) {
        app_log("GATE5_SETTING_UNAVAILABLE name=%s requested=%d", name, enabled);
        return;
    }

    setter(settings, enabled);
    app_log("GATE5_SETTING name=%s enabled=%d", name, enabled);
}

static bool browser_uri_scheme_is(const char *uri, const char *scheme)
{
    size_t scheme_length;
    size_t uri_length;

    if (!uri || !scheme || !scheme[0])
        return false;
    while (*uri == ' ' || *uri == '\t' || *uri == '\r' || *uri == '\n')
        uri++;
    scheme_length = strlen(scheme);
    uri_length = strlen(uri);
    return uri_length > scheme_length &&
        strncasecmp(uri, scheme, scheme_length) == 0 &&
        uri[scheme_length] == ':';
}

/* Navigation URIs can carry credentials in userinfo, path segments, query
 * parameters or fragments. Logs need only the origin for web navigation and
 * the scheme for everything else, so never persist the rest. */
static const char *browser_uri_for_log(const char *uri,
        char *output, size_t output_size)
{
    const char *scheme_end;
    const char *host_start;
    const char *authority_end;
    const char *cursor;
    const char *last_at = NULL;
    size_t scheme_length;
    size_t host_length;

    if (!output || output_size == 0)
        return "(redacted)";
    if (!uri || !uri[0]) {
        snprintf(output, output_size, "%s", "(empty)");
        return output;
    }
    while (*uri == ' ' || *uri == '\t' || *uri == '\r' || *uri == '\n')
        uri++;
    if (!strcmp(uri, "about:blank")) {
        snprintf(output, output_size, "%s", "about:blank");
        return output;
    }

    scheme_end = strstr(uri, "://");
    if (scheme_end &&
            ((((size_t)(scheme_end - uri) == 4) &&
              strncasecmp(uri, "http", 4) == 0) ||
             (((size_t)(scheme_end - uri) == 5) &&
              strncasecmp(uri, "https", 5) == 0))) {
        host_start = scheme_end + 3;
        authority_end = strpbrk(host_start, "/?#");
        if (!authority_end)
            authority_end = host_start + strlen(host_start);
        for (cursor = host_start; cursor < authority_end; cursor++) {
            if (*cursor == '@')
                last_at = cursor;
        }
        if (last_at)
            host_start = last_at + 1;
        scheme_length = (size_t)(scheme_end - uri);
        host_length = (size_t)(authority_end - host_start);
        for (cursor = host_start; cursor < authority_end; cursor++) {
            unsigned char ch = (unsigned char)*cursor;
            if (ch <= 0x20 || ch == 0x7f) {
                host_length = 0;
                break;
            }
        }
        if (host_length > 0) {
            snprintf(output, output_size, "%.*s://%.*s",
                    (int)scheme_length, uri, (int)host_length, host_start);
            return output;
        }
    }

    if (browser_uri_scheme_is(uri, "slack"))
        snprintf(output, output_size, "%s", "slack:[redacted]");
    else if (browser_uri_scheme_is(uri, "file"))
        snprintf(output, output_size, "%s", "file:[redacted]");
    else if (browser_uri_scheme_is(uri, "data"))
        snprintf(output, output_size, "%s", "data:[redacted]");
    else if (browser_uri_scheme_is(uri, "blob"))
        snprintf(output, output_size, "%s", "blob:[redacted]");
    else
        snprintf(output, output_size, "%s", "custom:[redacted]");
    return output;
}

#define BROWSER_LOG_URI(uri) \
    browser_uri_for_log((uri), (char[BROWSER_URL_LEN]){ 0 }, BROWSER_URL_LEN)

static bool browser_url_host_matches_domain(const char *url,
        const char *domain, bool allow_subdomains)
{
    const char *scheme_end;
    const char *host_start;
    const char *authority_end;
    const char *cursor;
    const char *last_at = NULL;
    const char *host_end;
    size_t host_length;
    size_t domain_length;

    if (!url || !domain || !domain[0])
        return false;
    scheme_end = strstr(url, "://");
    if (!scheme_end ||
            !(((size_t)(scheme_end - url) == 4 &&
               strncasecmp(url, "http", 4) == 0) ||
              ((size_t)(scheme_end - url) == 5 &&
               strncasecmp(url, "https", 5) == 0)))
        return false;

    host_start = scheme_end + 3;
    authority_end = strpbrk(host_start, "/?#");
    if (!authority_end)
        authority_end = host_start + strlen(host_start);
    for (cursor = host_start; cursor < authority_end; cursor++) {
        if (*cursor == '@')
            last_at = cursor;
    }
    if (last_at)
        host_start = last_at + 1;
    if (host_start >= authority_end || *host_start == '[')
        return false;

    host_end = host_start;
    while (host_end < authority_end && *host_end != ':')
        host_end++;
    while (host_end > host_start && host_end[-1] == '.')
        host_end--;
    host_length = (size_t)(host_end - host_start);
    domain_length = strlen(domain);
    if (host_length == domain_length)
        return strncasecmp(host_start, domain, domain_length) == 0;
    return allow_subdomains && host_length > domain_length + 1 &&
        host_start[host_length - domain_length - 1] == '.' &&
        strncasecmp(host_start + host_length - domain_length,
                domain, domain_length) == 0;
}

static bool browser_url_is_telegram_web(const char *url)
{
    return browser_url_host_matches_domain(url, "web.telegram.org", false);
}

static bool browser_url_is_slack_web(const char *url)
{
    return browser_url_host_matches_domain(url, "slack.com", true);
}

/* Native WPE keyboard dispatch is substantially cheaper than running one
 * JavaScript command, relay and DOM mutation per ASCII character. Keep the
 * legacy bridge for sites with known cross-frame editor compatibility debt,
 * while Slack and Telegram use WebKit's focused editor path by default.
 * rich-ascii-input.txt: site | native | bridge. */
static bool browser_rich_ascii_uses_bridge(const app_state_t *state)
{
    enum {
        RICH_ASCII_SITE = 0,
        RICH_ASCII_NATIVE,
        RICH_ASCII_BRIDGE
    };
    static bool initialized;
    static int mode = RICH_ASCII_SITE;
    char buffer[24];
    const char *source = NULL;
    const char *url;

    if (!initialized) {
        initialized = true;
        if (read_config_text(LOG_DIR "/rich-ascii-input.txt",
                    "data/rich-ascii-input.txt", buffer, sizeof(buffer),
                    &source)) {
            if (strcasecmp(buffer, "native") == 0)
                mode = RICH_ASCII_NATIVE;
            else if (strcasecmp(buffer, "bridge") == 0)
                mode = RICH_ASCII_BRIDGE;
        }
        app_log("GATE9_RICH_ASCII_INPUT mode=%s source=%s",
                mode == RICH_ASCII_NATIVE ? "native" :
                (mode == RICH_ASCII_BRIDGE ? "bridge" : "site"),
                source ? source : "default-site");
    }
    if (mode == RICH_ASCII_NATIVE)
        return false;
    if (mode == RICH_ASCII_BRIDGE)
        return true;
    url = state && state->browser_committed_url[0] ?
        state->browser_committed_url : BROWSER_DEFAULT_URL;
    return !browser_url_is_telegram_web(url) &&
        !browser_url_is_slack_web(url);
}

/* Slack's current Gantry shell starts a CDN watchdog before the client is
 * mounted. On the Q20 the main thread can finish mounting a few seconds after
 * that watchdog has already scheduled a force-cold-boot navigation. The
 * resulting reload destroys the usable client that just appeared and repeats
 * the expensive boot against the next CDN.
 *
 * Do not suppress an initial navigation. Block only a late, same-view
 * watchdog reload at least five seconds after WebKit reported load-finished.
 * The policy callback arrives a few hundred milliseconds before Slack changes
 * the generic title to its mounted client title, so title state cannot be a
 * reliable gate. The packaged knob remains an immediate rollback for future
 * Slack changes or a genuine CDN outage. */
static bool browser_should_block_slack_cdn_watchdog_reload(const char *url,
        const char **source_out)
{
    char policy[40] = "block-after-load-finished";
    const char *source = NULL;
    const char *query;
    long long since_finish;

    if (source_out)
        *source_out = "not-applicable";
    if (!url ||
            !browser_url_host_matches_domain(url, "app.slack.com", false) ||
            !browser_url_host_matches_domain(
                g_state.browser_committed_url, "app.slack.com", false))
        return false;

    query = strchr(url, '?');
    if (!query || !strstr(query, "cdn_fallback=") ||
            !strstr(query, "force_cold_boot=1"))
        return false;

    if (read_config_text(LOG_DIR "/slack-cdn-fallback.txt",
                "data/slack-cdn-fallback.txt",
                policy, sizeof(policy), &source)) {
        if (strcasecmp(policy, "allow") == 0 ||
                strcasecmp(policy, "off") == 0 ||
                strcasecmp(policy, "disabled") == 0 ||
                strcmp(policy, "0") == 0) {
            if (source_out)
                *source_out = source ? source : "config-allow";
            return false;
        }
    } else {
        source = "default-block-after-load-finished";
    }

    if (g_state.browser_load_in_progress ||
            g_state.browser_last_load_finish_ms <= 0)
        return false;

    since_finish = now_ms() - g_state.browser_last_load_finish_ms;
    if (since_finish < 5000 || since_finish > 90000)
        return false;

    if (source_out)
        *source_out = source ? source : "config";
    return true;
}

static bool browser_url_is_youtube_web(const char *url)
{
    return browser_url_host_matches_domain(url, "youtube.com", false) ||
        browser_url_host_matches_domain(url, "www.youtube.com", false) ||
        browser_url_host_matches_domain(url, "m.youtube.com", false);
}

static bool browser_url_uses_internal_scroll_web_app(const char *url)
{
    if (!g_webapp_overlay_chrome_enabled)
        return false;

    return browser_url_is_telegram_web(url) ||
        browser_url_host_matches_domain(url, "app.slack.com", false);
}

static void browser_reset_internal_webapp_scrollbar(const char *url,
        const char *reason)
{
    static unsigned int publication = 1;
    char record[128];
    unsigned int next;
    int length;
    int fd;
    ssize_t written;

    if (g_scroll_indicator_mode != BROWSER_SCROLL_INDICATOR_COMPOSITOR ||
            !g_wpe_scrollbar_state_file[0] ||
            !browser_url_uses_internal_scroll_web_app(url))
        return;

    next = ++publication;
    if (!next)
        next = ++publication;
    length = snprintf(record, sizeof(record),
            "V8 %u 0 0 0 0 0 0 0 0 0 0 0 0 %u\n", next, next);
    if (length <= 0 || length >= (int)sizeof(record))
        return;

    fd = open(g_wpe_scrollbar_state_file, O_WRONLY | O_TRUNC);
    if (fd < 0) {
        app_log("GATE9_WEBAPP_SCROLLBAR_RESET ok=0 reason=%s errno=%d %s",
                reason ? reason : "unknown", errno, strerror(errno));
        return;
    }
    written = write(fd, record, (size_t)length);
    close(fd);
    app_log("GATE9_WEBAPP_SCROLLBAR_RESET ok=%d reason=%s publication=%u host_policy=internal-scroll",
            written == length ? 1 : 0,
            reason ? reason : "unknown", next);
}

static bool browser_url_uses_known_site_storage(const char *url)
{
    return browser_url_is_telegram_web(url) || browser_url_is_slack_web(url);
}

static bool browser_html5_database_enabled_for_url(const char *url,
        const char **source_out, const char **scope_out,
        bool *explicit_off_out)
{
    char policy[32];
    const char *source = NULL;
    bool enabled;

    if (explicit_off_out)
        *explicit_off_out = false;
    if (read_config_text(LOG_DIR "/html5-database.txt",
                "data/html5-database.txt", policy, sizeof(policy), &source)) {
        if (strcasecmp(policy, "on") == 0 || !strcmp(policy, "1") ||
                strcasecmp(policy, "true") == 0) {
            enabled = true;
            if (scope_out)
                *scope_out = "all";
        } else if (strcasecmp(policy, "off") == 0 || !strcmp(policy, "0") ||
                strcasecmp(policy, "false") == 0) {
            enabled = false;
            if (explicit_off_out)
                *explicit_off_out = true;
            if (scope_out)
                *scope_out = "off";
        } else if (strcasecmp(policy, "telegram-only") == 0) {
            enabled = browser_url_is_telegram_web(url);
            if (scope_out)
                *scope_out = "telegram-only";
        } else {
            enabled = browser_url_uses_known_site_storage(url);
            if (scope_out)
                *scope_out = "known-sites";
        }
    } else {
        /* Despite the legacy GLib property name, WebKitGTK/WPE 2.44 maps
         * enable-html5-database to WebPreferences::indexedDBAPIEnabled.
         * Telegram Web K and Slack require IndexedDB. Enable that API for the
         * strict known-site allowlist unless the operator chooses an explicit
         * global or Telegram-only policy. */
        enabled = browser_url_uses_known_site_storage(url);
        if (scope_out)
            *scope_out = "known-sites";
        source = "default";
    }
    if (source_out)
        *source_out = source ? source : "config";
    return enabled;
}

static void browser_apply_profile(app_state_t *state, int profile)
{
    int width = browser_profile_size(profile);
    int height = browser_profile_height(profile);

    if (state->browser_screen_magnify_pct > 100)
        browser_reset_screen_magnifier(state, "profile-change");

    if (profile < 0 || profile > 2) {
        profile = 0;
        width = browser_profile_size(profile);
        height = browser_profile_height(profile);
    }

    state->browser_profile = profile;
    state->browser_view_width = width;
    state->browser_view_height = height;
    state->browser_screen_magnify_pct = 100;
    state->browser_screen_source_x = 0;
    state->browser_screen_source_y = 0;
    state->browser_screen_source_width = width;
    state->browser_screen_source_height = height;
    state->browser_trackpad_fraction_y = 0.0;
    state->browser_trackpad_velocity_y = 0.0;
    state->browser_trackpad_last_step_ms = 0;
    state->browser_trackpad_chrome_accum_y = 0;
    state->browser_last_web_point_valid = false;

    if (g_wpe_view_backend && g_wpe_view_backend_dispatch_set_size_fn) {
        g_wpe_view_backend_dispatch_set_size_fn(g_wpe_view_backend,
                (uint32_t)state->browser_view_width,
                (uint32_t)state->browser_view_height);
        app_log("GATE5_PROFILE_APPLIED profile=%d size=%dx%d",
                profile, state->browser_view_width, state->browser_view_height);
    } else {
        app_log("GATE5_PROFILE_DEFERRED profile=%d size=%dx%d backend=%p dispatch=%p",
                profile,
                state->browser_view_width,
                state->browser_view_height,
                g_wpe_view_backend,
                (void *)g_wpe_view_backend_dispatch_set_size_fn);
    }
    browser_sync_webview_destination(state, true, "profile-change");
}

static bool browser_set_native_overlay_alpha(int alpha, const char *reason)
{
    screen_window_t window = bbutil_screen_window();

    alpha = alpha ? 255 : 0;
    if (g_native_overlay_alpha == alpha)
        return true;
    if (!window || screen_set_window_property_iv(window,
                SCREEN_PROPERTY_GLOBAL_ALPHA, &alpha) != 0) {
        app_log("GATE9_NATIVE_OVERLAY_ALPHA_FAIL alpha=%d reason=%s window=%p errno=%d %s",
                alpha, reason ? reason : "unknown", (void *)window,
                errno, strerror(errno));
        return false;
    }
    g_native_overlay_alpha = alpha;
    app_log("GATE9_NATIVE_OVERLAY_ALPHA alpha=%d reason=%s",
            alpha, reason ? reason : "unknown");
    return true;
}

static bool browser_native_chrome_available(const app_state_t *state)
{
    return state && state->browser_ready && !g_web_address_bar_enabled &&
        (g_webview_fullscreen_active || g_fullscreen_after_load_enabled ||
         g_loading_cover_visible || state->browser_home_visible);
}

static void browser_set_startup_progress(int progress, const char *stage)
{
    if (progress < 0)
        progress = 0;
    if (progress > 100)
        progress = 100;
    if (g_startup_progress_pct == progress)
        return;
    g_startup_progress_pct = progress;
    g_native_overlay_dirty = true;
    app_log("GATE0_NATIVE_SPLASH progress=%d stage=%s", progress,
            stage ? stage : "unknown");
}

static void browser_leave_native_home(app_state_t *state, const char *reason)
{
    if (!state || !state->browser_home_visible)
        return;
    state->browser_home_visible = false;
    state->browser_home_search_editing = false;
    state->browser_home_pressed_slot = -1;
    state->browser_home_press_inside = false;
    state->browser_home_press_touch_id = -1;
    state->browser_home_query_cursor = strlen(state->browser_home_query);
    g_native_overlay_dirty = true;
    app_log("GATE9_NATIVE_HOME visible=0 reason=%s",
            reason ? reason : "navigation");
}

static void browser_build_google_search_url(const char *query, char *output,
        size_t output_size)
{
    static const char prefix[] = "https://www.google.com/search?q=";
    static const char hex[] = "0123456789ABCDEF";
    size_t source = 0;
    size_t target = 0;

    if (!output || output_size == 0)
        return;
    output[0] = '\0';
    if (!query)
        query = "";
    while (prefix[target] && target + 1 < output_size) {
        output[target] = prefix[target];
        target++;
    }
    while (query[source] && target + 1 < output_size) {
        unsigned char value = (unsigned char)query[source++];
        bool unreserved = (value >= 'a' && value <= 'z') ||
            (value >= 'A' && value <= 'Z') ||
            (value >= '0' && value <= '9') ||
            value == '-' || value == '_' || value == '.' || value == '~';

        if (unreserved) {
            output[target++] = (char)value;
        } else if (value == ' ') {
            output[target++] = '+';
        } else {
            if (target + 3 >= output_size)
                break;
            output[target++] = '%';
            output[target++] = hex[value >> 4];
            output[target++] = hex[value & 0x0f];
        }
    }
    output[target] = '\0';
}

static void browser_show_small_top_tab(app_state_t *state, bool animate,
        const char *reason)
{
    bool was_visible;

    if (g_web_address_bar_enabled)
        return;
    if (!browser_native_chrome_available(state))
        return;
    if (state->url_editing)
        return;
    was_visible = state->browser_top_tab_visible;
    state->browser_top_tab_visible = true;
    state->browser_home_search_editing = false;
    state->browser_url_select_all = false;
    if (!was_visible) {
        if (state->browser_home_visible) {
            state->browser_url[0] = '\0';
        } else {
            snprintf(state->browser_url, sizeof(state->browser_url), "%s",
                    state->browser_committed_url[0] ?
                    state->browser_committed_url : BROWSER_DEFAULT_URL);
        }
        state->browser_url_cursor = strlen(state->browser_url);
    }
    state->browser_top_tab_target_px = BROWSER_TOP_TAB_HEIGHT;
    if (!animate || state->browser_top_tab_reveal_px <= 0)
        state->browser_top_tab_reveal_px = animate ? 0 :
            BROWSER_TOP_TAB_HEIGHT;
    state->browser_top_tab_animation_from_px =
        state->browser_top_tab_reveal_px;
    state->browser_top_tab_animation_started_ms = animate ? now_ms() : 0;
    state->browser_top_tab_animation_last_frame_ms = 0;
    g_native_chrome_input_started_ms = state->browser_top_tab_reveal_px >=
        BROWSER_TOP_TAB_HEIGHT ? 0 : now_ms();
    browser_set_native_overlay_alpha(255,
            reason ? reason : "small-address-show");
    /* The actual Site child may no longer match the cached destination after
     * WPE creates or reattaches a renderer target. Do not let the normal
     * destination fast path trust that stale cache after chrome changes. */
    state->browser_webview_destination_dirty = true;
    g_native_overlay_dirty = true;
    app_log("GATE9_TOP_TAB visible=1 editing=0 reveal=%d target=%d animate=%d reason=%s url=%s",
            state->browser_top_tab_reveal_px,
            state->browser_top_tab_target_px, animate ? 1 : 0,
            reason ? reason : "unknown",
            BROWSER_LOG_URI(state->browser_url));
}

static void browser_ensure_loading_small_tab(app_state_t *state,
        const char *reason)
{
    if (!state || state->url_editing)
        return;
    if (!state->browser_top_tab_visible ||
            state->browser_top_tab_reveal_px < BROWSER_TOP_TAB_HEIGHT ||
            state->browser_top_tab_target_px < BROWSER_TOP_TAB_HEIGHT) {
        browser_show_small_top_tab(state, false,
                reason ? reason : "loading-small-address");
    }
}

static void browser_collapse_large_to_small(app_state_t *state,
        const char *reason)
{
    if (!state)
        return;
    if (state->url_editing) {
        state->url_editing = false;
        state->browser_url_select_all = false;
        if (state->browser_home_visible) {
            state->browser_url[0] = '\0';
        } else {
            snprintf(state->browser_url, sizeof(state->browser_url), "%s",
                    state->browser_committed_url[0] ?
                    state->browser_committed_url : BROWSER_DEFAULT_URL);
        }
        state->browser_url_cursor = strlen(state->browser_url);
    }
    browser_show_small_top_tab(state, false,
            reason ? reason : "large-to-small");
}

static void browser_animate_small_top_tab(app_state_t *state, bool show,
        const char *reason)
{
    if (!state || state->url_editing || state->browser_home_visible)
        return;
    if (!show && state->browser_load_in_progress) {
        browser_ensure_loading_small_tab(state, "loading-hide-blocked");
        return;
    }
    if (show) {
        /* One vertical gesture is enough to select the chrome direction.
         * Later gestures in the same direction must not dirty the Site
         * geometry again when the compact bar is already shown or is already
         * animating toward its fully shown position. Each unnecessary dirty
         * transition otherwise causes a Screen POSITION write and can make
         * the WebProcess miss several direct-scroll frames. */
        if (state->browser_top_tab_visible &&
                state->browser_top_tab_target_px ==
                    BROWSER_TOP_TAB_HEIGHT)
            return;
        browser_show_small_top_tab(state, true,
                reason ? reason : "scroll-toward-top");
        return;
    }
    /* Do not restart the hide animation for every new downward gesture. */
    if (!state->browser_top_tab_visible ||
            state->browser_top_tab_target_px == 0)
        return;
    state->browser_top_tab_animation_from_px =
        state->browser_top_tab_reveal_px;
    state->browser_top_tab_target_px = 0;
    state->browser_top_tab_animation_started_ms = now_ms();
    state->browser_top_tab_animation_last_frame_ms = 0;
    g_native_overlay_dirty = true;
    app_log("GATE9_TOP_TAB target=hidden reveal=%d animate=1 reason=%s",
            state->browser_top_tab_reveal_px,
            reason ? reason : "scroll-toward-bottom");
}

static void browser_step_top_tab_animation(app_state_t *state)
{
    long long now;
    long long elapsed;
    int distance;
    int previous_reveal;
    int travelled;

    if (!state || state->url_editing)
        return;
    /* Keep chrome reveal and Site destination geometry in lockstep. During a
     * direct gesture the destination is intentionally frozen so pointer
     * coordinates cannot jump; freeze the visual reveal as well, then start
     * the 112ms animation after the gesture/kinetic phase has settled. */
    if (browser_webview_geometry_deferred(state)) {
        state->browser_top_tab_animation_from_px =
            state->browser_top_tab_reveal_px;
        state->browser_top_tab_animation_started_ms = 0;
        state->browser_top_tab_animation_last_frame_ms = 0;
        return;
    }
    if (state->browser_top_tab_reveal_px ==
            state->browser_top_tab_target_px) {
        if (state->browser_top_tab_reveal_px == 0) {
            state->browser_top_tab_visible = false;
            g_native_chrome_input_started_ms = 0;
        }
        state->browser_top_tab_animation_started_ms = 0;
        state->browser_top_tab_animation_last_frame_ms = 0;
        return;
    }
    now = now_ms();
    if (state->browser_top_tab_animation_started_ms <= 0) {
        state->browser_top_tab_animation_from_px =
            state->browser_top_tab_reveal_px;
        state->browser_top_tab_animation_started_ms = now;
        state->browser_top_tab_animation_last_frame_ms = 0;
    }
    elapsed = now - state->browser_top_tab_animation_started_ms;
    if (elapsed <= 0)
        return;
    if (elapsed < BROWSER_TOP_TAB_ANIMATION_MS &&
            state->browser_top_tab_animation_last_frame_ms > 0 &&
            now - state->browser_top_tab_animation_last_frame_ms <
                BROWSER_TOP_TAB_FRAME_MS)
        return;
    previous_reveal = state->browser_top_tab_reveal_px;
    distance = state->browser_top_tab_target_px -
        state->browser_top_tab_animation_from_px;
    if (elapsed >= BROWSER_TOP_TAB_ANIMATION_MS) {
        state->browser_top_tab_reveal_px =
            state->browser_top_tab_target_px;
    } else {
        travelled = (int)((distance * elapsed) /
                BROWSER_TOP_TAB_ANIMATION_MS);
        state->browser_top_tab_reveal_px =
            state->browser_top_tab_animation_from_px + travelled;
    }
    if (state->browser_top_tab_reveal_px == previous_reveal)
        return;
    state->browser_top_tab_animation_last_frame_ms = now;
    if (state->browser_top_tab_reveal_px == 0 &&
            state->browser_top_tab_target_px == 0) {
        state->browser_top_tab_visible = false;
        g_native_chrome_input_started_ms = 0;
    }
    if (state->browser_top_tab_reveal_px ==
            state->browser_top_tab_target_px) {
        state->browser_top_tab_animation_started_ms = 0;
        state->browser_top_tab_animation_last_frame_ms = 0;
    }
    g_native_overlay_dirty = true;
}

static void browser_hide_top_tab(app_state_t *state, bool cancel_edit,
        const char *reason)
{
    if (!state)
        return;
    if (cancel_edit && state->url_editing) {
        if (state->browser_home_visible) {
            state->browser_url[0] = '\0';
        } else {
            snprintf(state->browser_url, sizeof(state->browser_url), "%s",
                    state->browser_committed_url[0] ?
                    state->browser_committed_url : BROWSER_DEFAULT_URL);
        }
    }
    state->url_editing = false;
    state->browser_url_select_all = false;
    state->browser_url_cursor = strlen(state->browser_url);
    state->browser_top_tab_visible = false;
    state->browser_top_tab_reveal_px = 0;
    state->browser_top_tab_target_px = 0;
    state->browser_top_tab_animation_from_px = 0;
    state->browser_top_tab_animation_started_ms = 0;
    state->browser_top_tab_animation_last_frame_ms = 0;
    g_native_chrome_input_started_ms = 0;
    if (browser_native_chrome_available(state)) {
        /* Keep the source-over overlay enabled so it can remain transparent
         * above the web surface. The legacy marker is drawn only when the
         * native address fallback owns browser chrome. */
        browser_set_native_overlay_alpha(255,
                reason ? reason : "transparent-web-address-overlay");
    }
    g_native_overlay_dirty = true;
    app_log("GATE9_TOP_TAB visible=0 cancel_edit=%d reason=%s",
            cancel_edit ? 1 : 0, reason ? reason : "unknown");
}

static void browser_enter_fullscreen_after_load(app_state_t *state)
{
    bool preserve_top_tab;

    if (!state || !g_fullscreen_after_load_enabled ||
            g_webview_fullscreen_active) {
        return;
    }

    /* The WebKit child was created at the final full-screen size. Browser
     * chrome is independently composited by the app's native Screen child;
     * showing it therefore does not resize or relayout the Site View. */
    preserve_top_tab = state->browser_top_tab_visible;
    g_webview_fullscreen_active = true;
    if (!preserve_top_tab) {
        state->url_editing = false;
        state->browser_url_select_all = false;
        state->browser_url_cursor = strlen(state->browser_url);
    }
    browser_set_native_overlay_alpha(255, "load-finished-web-address-bar");
    g_native_overlay_dirty = true;
    app_log("GATE9_ADDRESS_BAR owner=%s native_top_edge=%d",
            g_chrome_view_active ? "external-chrome-view" :
            (g_web_address_bar_enabled ? "document" : "native"),
            0);
    app_log("GATE9_FULLSCREEN_APPLIED physical=720x720 internal=%dx%d render_pct=%d webview_inset=%d resize=0",
            state->browser_view_width, state->browser_view_height,
            g_render_scale_pct, browser_webview_inset());
}

static void browser_apply_indexeddb_policy_for_url(const char *policy_url,
        const char *reason, bool allow_default_disable)
{
    void *settings;
    const char *database_source = NULL;
    const char *database_scope = NULL;
    bool enabled;
    bool explicit_off = false;

    if (!g_webkit_view || !g_webkit_web_view_get_settings_fn)
        return;
    settings = g_webkit_web_view_get_settings_fn(g_webkit_view);
    if (!settings)
        return;

    enabled = browser_html5_database_enabled_for_url(policy_url,
            &database_source, &database_scope, &explicit_off);
    if (!enabled && !explicit_off && !allow_default_disable) {
        app_log("GATE5_INDEXEDDB deferred=1 enabled=0 scope=%s source=%s reason=%s url=%s",
                database_scope ? database_scope : "unknown",
                database_source ? database_source : "unknown",
                reason ? reason : "unknown",
                BROWSER_LOG_URI(policy_url));
        return;
    }
    browser_set_bool_setting(settings,
            g_webkit_settings_set_enable_html5_database_fn,
            "enable-html5-database", enabled ? 1 : 0);
    app_log("GATE5_INDEXEDDB enabled=%d legacy_setting=enable-html5-database scope=%s source=%s reason=%s url=%s",
            enabled ? 1 : 0,
            database_scope ? database_scope : "unknown",
            database_source ? database_source : "unknown",
            reason ? reason : "unknown",
            BROWSER_LOG_URI(policy_url));
}

static bool browser_slack_user_agent_for_url(const char *url,
        char *output, size_t output_size, const char **source_out)
{
    char policy[BROWSER_UA_LEN];
    const char *source = NULL;

    if (source_out)
        *source_out = "not-slack";
    if (!browser_url_is_slack_web(url) || !output || output_size == 0)
        return false;

    snprintf(policy, sizeof(policy), "supported-safari");
    if (read_config_text(LOG_DIR "/slack-ua.txt", "data/slack-ua.txt",
                policy, sizeof(policy), &source)) {
        if (strcasecmp(policy, "off") == 0 ||
                strcasecmp(policy, "base") == 0 ||
                strcasecmp(policy, "inherit") == 0 || !strcmp(policy, "0")) {
            if (source_out)
                *source_out = source ? source : "config-off";
            return false;
        }
    } else {
        source = "default-supported-safari";
    }

    if (strcasecmp(policy, "supported-safari") == 0 ||
            /* Keep the historical knob spellings as compatibility aliases.
             * Slack blocks Safari 18 and below as of May 2026, so all named
             * Slack profiles must advertise a currently accepted version. */
            strcasecmp(policy, "engine-safari") == 0 ||
            strcasecmp(policy, "modern-safari") == 0 ||
            strcasecmp(policy, "auto") == 0 ||
            strcasecmp(policy, "on") == 0 || !strcmp(policy, "1")) {
        snprintf(output, output_size, "%s", BROWSER_SLACK_UA);
    } else {
        snprintf(output, output_size, "%s", policy);
    }
    if (source_out)
        *source_out = source ? source : "config";
    return output[0] != '\0';
}

static void browser_apply_user_agent_for_url(void *settings,
        const char *policy_url, const char *reason)
{
    char slack_user_agent[BROWSER_UA_LEN];
    const char *slack_source = NULL;
    const char *base_user_agent = g_state.browser_ua[0] ?
        g_state.browser_ua : BROWSER_MOBILE_UA;

    if (!settings || !g_webkit_settings_set_user_agent_fn) {
        app_log("GATE5_UA_UNAVAILABLE reason=%s url=%s",
                reason ? reason : "unknown",
                BROWSER_LOG_URI(policy_url));
        return;
    }
    slack_user_agent[0] = '\0';
    if (browser_slack_user_agent_for_url(policy_url, slack_user_agent,
                sizeof(slack_user_agent), &slack_source)) {
        g_webkit_settings_set_user_agent_fn(settings, slack_user_agent);
        app_log("GATE5_UA_OK scope=slack source=%s reason=%s url=%s user_agent=%s",
                slack_source ? slack_source : "unknown",
                reason ? reason : "unknown",
                BROWSER_LOG_URI(policy_url),
                slack_user_agent);
    } else if (g_browser_use_webkit_default_ua) {
        g_webkit_settings_set_user_agent_fn(settings, NULL);
        app_log("GATE5_UA_OK scope=base source=webkit-default reason=%s url=%s override=0",
                reason ? reason : "unknown",
                BROWSER_LOG_URI(policy_url));
    } else {
        g_webkit_settings_set_user_agent_fn(settings, base_user_agent);
        app_log("GATE5_UA_OK scope=base source=config reason=%s url=%s user_agent=%s",
                reason ? reason : "unknown",
                BROWSER_LOG_URI(policy_url),
                base_user_agent);
    }
}

static void browser_apply_user_agent_policy_for_url(const char *policy_url,
        const char *reason)
{
    void *settings;

    if (!g_webkit_view || !g_webkit_web_view_get_settings_fn)
        return;
    settings = g_webkit_web_view_get_settings_fn(g_webkit_view);
    if (settings)
        browser_apply_user_agent_for_url(settings, policy_url, reason);
}

static void browser_apply_mobile_user_agent(void)
{
    void *settings = NULL;
    int javascript_enabled;
    int trim_heavy_features;
    const char *policy_url;

    if (!g_webkit_view || !g_webkit_web_view_get_settings_fn) {
        app_log("GATE5_SETTINGS_DEFERRED view=%p get_settings=%p set_user_agent=%p set_js=%p",
                g_webkit_view,
                (void *)g_webkit_web_view_get_settings_fn,
                (void *)g_webkit_settings_set_user_agent_fn,
                (void *)g_webkit_settings_set_enable_javascript_fn);
        return;
    }

    settings = g_webkit_web_view_get_settings_fn(g_webkit_view);
    if (!settings) {
        app_log("GATE5_SETTINGS_FAIL webkit_web_view_get_settings returned NULL");
        return;
    }

    javascript_enabled = g_state.browser_mode != BROWSER_MODE_SAFE_JS_OFF;
    trim_heavy_features = g_state.browser_mode != BROWSER_MODE_FULL_JS;
    policy_url = g_state.browser_url[0] ? g_state.browser_url :
        g_state.browser_committed_url;

    browser_set_bool_setting(settings, g_webkit_settings_set_enable_javascript_fn,
            "enable-javascript", javascript_enabled);
    browser_set_bool_setting(settings,
            g_webkit_settings_set_javascript_can_open_windows_automatically_fn,
            "javascript-can-open-windows-automatically", 0);
    browser_apply_user_agent_for_url(settings, policy_url, "settings-apply");
    browser_apply_indexeddb_policy_for_url(policy_url, "settings-apply", true);
    browser_set_bool_setting(settings, g_webkit_settings_set_enable_developer_extras_fn,
            "enable-developer-extras", 0);
    browser_set_bool_setting(settings,
            g_webkit_settings_set_enable_write_console_messages_to_stdout_fn,
            "enable-write-console-messages-to-stdout", 0);

    if (trim_heavy_features) {
        browser_set_bool_setting(settings, g_webkit_settings_set_enable_webgl_fn,
                "enable-webgl", 0);
        browser_set_bool_setting(settings, g_webkit_settings_set_enable_webaudio_fn,
                "enable-webaudio", 0);
        browser_set_bool_setting(settings, g_webkit_settings_set_enable_media_stream_fn,
                "enable-media-stream", 0);
        browser_set_bool_setting(settings, g_webkit_settings_set_enable_mediasource_fn,
                "enable-mediasource", 0);
        browser_set_bool_setting(settings, g_webkit_settings_set_enable_accelerated_2d_canvas_fn,
                "enable-accelerated-2d-canvas", 0);
        browser_set_bool_setting(settings, g_webkit_settings_set_enable_offline_web_application_cache_fn,
                "enable-offline-web-application-cache", 0);
        {
            /* b65: page-cache.txt=on re-enables the back/forward cache in
             * compat mode — instant back navigation at the cost of
             * WebProcess RAM. Safer than flipping to full-js, which would
             * also open WebGL (the Adreno 2xx EGL-sync crash path). */
            char pc_buf[8];
            const char *pc_src = NULL;
            bool page_cache_on = false;

            if (read_config_text(LOG_DIR "/page-cache.txt", "data/page-cache.txt",
                        pc_buf, sizeof(pc_buf), &pc_src))
                page_cache_on = browser_text_is_true(pc_buf);
            browser_set_bool_setting(settings, g_webkit_settings_set_enable_page_cache_fn,
                    "enable-page-cache", page_cache_on ? 1 : 0);
        }
        if (g_state.browser_mode == BROWSER_MODE_SAFE_JS_OFF) {
            browser_set_bool_setting(settings, g_webkit_settings_set_enable_html5_local_storage_fn,
                    "enable-html5-local-storage", 0);
        }
    }

    app_log("GATE5_SETTINGS_APPLIED mode=%s javascript=%d heavy_features=%s ua=per-site-policy",
            browser_mode_name(g_state.browser_mode),
            javascript_enabled,
            trim_heavy_features ? "trimmed" : "full");
}

static bool browser_url_prefers_safe_mode(const char *url)
{
    (void)url;
    return false;
}

static bool browser_url_prefers_legacy_ua(const char *url)
{
    (void)url;
    return false;
}

static bool browser_heavy_js_allowed(void);

static void browser_apply_site_mode_for_url(app_state_t *state, const char *url)
{
    browser_mode_t desired_mode;
    bool force_safe_mode;
    bool site_ua_changed = false;

    if (!state) {
        return;
    }

    if (browser_url_prefers_legacy_ua(url) && !state->browser_ua_configured) {
        snprintf(state->browser_ua, sizeof(state->browser_ua), "%s",
                BROWSER_LEGACY_BB10_UA);
        site_ua_changed = true;
        app_log("GATE6_SITE_UA url=%s ua=legacy-bb10 reason=known-heavy-site",
                BROWSER_LOG_URI(url));
    }

    force_safe_mode = browser_url_prefers_safe_mode(url) &&
        !browser_heavy_js_allowed();
    if (!force_safe_mode && state->browser_mode_configured) {
        if (site_ua_changed) {
            browser_apply_mobile_user_agent();
        }
        return;
    }

    desired_mode = force_safe_mode ?
        BROWSER_MODE_SAFE_JS_OFF : BROWSER_MODE_COMPAT_JS;
    if (state->browser_mode == desired_mode) {
        app_log("GATE6_SITE_MODE_KEEP url=%s mode=%s reason=%s",
                BROWSER_LOG_URI(url),
                browser_mode_name(state->browser_mode),
                force_safe_mode ? "known-heavy-site-reboot-guard" :
                "auto-js-compatible");
        if (site_ua_changed) {
            browser_apply_mobile_user_agent();
        }
        return;
    }

    state->browser_mode = desired_mode;
    state->browser_auto_safe_attempted = false;
    app_log("GATE5_SITE_MODE url=%s mode=%s reason=%s",
            BROWSER_LOG_URI(url),
            browser_mode_name(state->browser_mode),
            force_safe_mode ? "known-heavy-site-reboot-guard" :
            desired_mode == BROWSER_MODE_SAFE_JS_OFF ?
            "explicit-safe-domain" : "auto-js-compatible");
    browser_apply_mobile_user_agent();
}

static bool browser_youtube_mobile_mode_enabled(const char **source_out)
{
    char mode[24];
    const char *source = NULL;
    bool enabled = true;

    if (read_config_text(LOG_DIR "/youtube-mobile-mode.txt",
                "data/youtube-mobile-mode.txt",
                mode, sizeof(mode), &source)) {
        enabled = strcasecmp(mode, "off") != 0 && strcmp(mode, "0") != 0 &&
            strcasecmp(mode, "disabled") != 0 &&
            strcasecmp(mode, "desktop") != 0;
    }
    if (source_out)
        *source_out = source ? source : "default-on";
    return enabled;
}

static bool browser_url_path_is_root(const char *url)
{
    const char *scheme;
    const char *path;

    if (!url)
        return false;
    scheme = strstr(url, "://");
    if (!scheme)
        return false;
    path = strpbrk(scheme + 3, "/?#");
    if (!path || *path == '?' || *path == '#')
        return true;
    return *path == '/' &&
        (path[1] == '\0' || path[1] == '?' || path[1] == '#');
}

static bool browser_append_url_query_parameter(char *url, size_t url_size,
        const char *parameter)
{
    char *fragment;
    char *query;
    size_t old_length;
    size_t insert_at;
    size_t parameter_length;

    if (!url || !parameter || !parameter[0] || strstr(url, parameter))
        return true;
    old_length = strlen(url);
    parameter_length = strlen(parameter);
    fragment = strchr(url, '#');
    insert_at = fragment ? (size_t)(fragment - url) : old_length;
    if (old_length + parameter_length + 2 >= url_size)
        return false;
    query = strchr(url, '?');
    memmove(url + insert_at + parameter_length + 1,
            url + insert_at, old_length - insert_at + 1);
    url[insert_at] = query && query < url + insert_at ? '&' : '?';
    memcpy(url + insert_at + 1, parameter, parameter_length);
    return true;
}

/* YouTube persists a desktop-shell cookie even when this app advertises a
 * mobile Safari UA. The desktop shell is both substantially heavier and
 * directly names media globals omitted by the no-video port. Keep explicit
 * user URLs on the mobile host and catch only root-level desktop redirects
 * in decide-policy so a subframe can never be promoted into the product
 * WebView. `youtube-mobile-mode=off` is the immediate rollback knob. */
static bool browser_apply_youtube_mobile_compat(char *url, size_t url_size,
        const char *reason)
{
    char rewritten[BROWSER_URL_LEN];
    const char *source = NULL;
    const char *scheme;
    const char *host_end;
    const char *suffix;
    char *desktop;

    if (!url || !url[0] || !browser_url_is_youtube_web(url) ||
            !browser_youtube_mobile_mode_enabled(&source))
        return false;
    if (reason && strcmp(reason, "decide-policy") == 0 &&
            !browser_url_path_is_root(url))
        return false;

    scheme = strstr(url, "://");
    if (!scheme)
        return false;
    host_end = strpbrk(scheme + 3, "/?#");
    suffix = host_end ? host_end : "";
    if (snprintf(rewritten, sizeof(rewritten),
                "https://m.youtube.com%s", suffix) >=
            (int)sizeof(rewritten))
        return false;

    desktop = strstr(rewritten, "app=desktop");
    if (desktop &&
            (desktop == rewritten || desktop[-1] == '?' || desktop[-1] == '&') &&
            (desktop[11] == '\0' || desktop[11] == '&' ||
             desktop[11] == '#')) {
        memcpy(desktop, "app=m", 5);
        memmove(desktop + 5, desktop + 11, strlen(desktop + 11) + 1);
    }
    if (!browser_append_url_query_parameter(rewritten, sizeof(rewritten),
                "persist_app=1") ||
            !browser_append_url_query_parameter(rewritten,
                sizeof(rewritten), "app=m"))
        return false;
    if (!strcmp(url, rewritten))
        return false;
    if (strlen(rewritten) >= url_size)
        return false;
    app_log("GATE5_YOUTUBE_MOBILE action=rewrite reason=%s source=%s from=%s to=%s",
            reason ? reason : "unknown", source ? source : "default-on",
            BROWSER_LOG_URI(url), BROWSER_LOG_URI(rewritten));
    snprintf(url, url_size, "%s", rewritten);
    return true;
}

/* The QNX Worker runtime R2 plus microtask wakeup engine makes Telegram K's
 * native SharedWorker path device-proven. Keep the legacy page-realm and
 * dedicated-Worker variants as instant rollback/diagnostic knobs, but do not
 * rewrite Telegram's upstream URL in the product default:
 *   native (default) -> untouched upstream SharedWorker path
 *   main             -> K + noWorker=1 compatibility rollback
 *   dedicated        -> K + noSharedWorker=1 diagnostic path
 *   auto/off         -> untouched upstream URL
 */
static bool browser_apply_telegram_worker_compat(char *url, size_t url_size,
        const char *reason)
{
    char mode[24];
    char rewritten[BROWSER_URL_LEN];
    const char *source = NULL;
    const char *scheme;
    const char *host_start;
    const char *host_end;
    const char *path;
    const char *suffix;
    const char *parameter;
    char *fragment;
    size_t host_prefix_length;
    size_t insert_at;
    size_t old_length;
    size_t parameter_length;
    bool changed = false;

    if (!url || !url[0] || !browser_url_is_telegram_web(url))
        return false;

    snprintf(mode, sizeof(mode), "native");
    if (!read_config_text(LOG_DIR "/telegram-worker-mode.txt",
                "data/telegram-worker-mode.txt", mode, sizeof(mode), &source) ||
            !mode[0]) {
        snprintf(mode, sizeof(mode), "native");
        source = "default-native";
    }
    if (strcasecmp(mode, "off") == 0 || strcasecmp(mode, "auto") == 0 ||
            strcasecmp(mode, "native") == 0 || !strcmp(mode, "0")) {
        app_log("GATE5_TELEGRAM_WORKER mode=%s action=unchanged reason=%s source=%s url=%s",
                mode, reason ? reason : "unknown",
                source ? source : "config", BROWSER_LOG_URI(url));
        return false;
    }

    parameter = strcasecmp(mode, "dedicated") == 0 ?
        "noSharedWorker=1" : "noWorker=1";
    if (strcasecmp(mode, "main") != 0 &&
            strcasecmp(mode, "no-worker") != 0 &&
            strcasecmp(mode, "compat") != 0 &&
            strcasecmp(mode, "dedicated") != 0) {
        app_log("GATE5_TELEGRAM_WORKER invalid=%s fallback=native source=%s",
                mode, source ? source : "default");
        return false;
    }

    scheme = strstr(url, "://");
    if (!scheme)
        return false;
    host_start = scheme + 3;
    host_end = strpbrk(host_start, "/?#");
    if (!host_end)
        host_end = url + strlen(url);
    path = host_end;

    /* The A client rejects this engine on newer compatibility APIs. Route
     * root/A/Z navigation to the device-proven K client while preserving a
     * query or fragment supplied by the caller. */
    if (*path == '\0' || *path == '?' || *path == '#' ||
            (*path == '/' && (path[1] == '\0' || path[1] == '?' || path[1] == '#')) ||
            (strncmp(path, "/a", 2) == 0 &&
                (path[2] == '\0' || path[2] == '/' || path[2] == '?' || path[2] == '#')) ||
            (strncmp(path, "/z", 2) == 0 &&
                (path[2] == '\0' || path[2] == '/' || path[2] == '?' || path[2] == '#'))) {
        suffix = strpbrk(path, "?#");
        if (!suffix)
            suffix = "";
        host_prefix_length = (size_t)(host_end - url);
        if (snprintf(rewritten, sizeof(rewritten), "%.*s/k/%s",
                    (int)host_prefix_length, url, suffix) >= (int)sizeof(rewritten))
            return false;
        if (strlen(rewritten) >= url_size)
            return false;
        snprintf(url, url_size, "%s", rewritten);
        changed = true;
    } else if (!(strncmp(path, "/k", 2) == 0 &&
                (path[2] == '\0' || path[2] == '?' || path[2] == '#' ||
                 (path[2] == '/' &&
                  (path[3] == '\0' || path[3] == '?' || path[3] == '#'))))) {
        /* Only the K application shell accepts the noWorker compatibility
         * switch. Telegram also navigates hidden frames to paths such as
         * /k/ping/<nonce>.nocache; their successful response body is the
         * literal word "pong". Rewriting that subframe decision and loading
         * it in the product WebView replaces the entire chat UI with the
         * health-check response. Leave every deeper path below /k/ untouched. */
        return false;
    }

    if (strstr(url, parameter)) {
        if (changed)
            app_log("GATE5_TELEGRAM_WORKER mode=%s action=route-k reason=%s source=%s url=%s",
                    mode, reason ? reason : "unknown",
                    source ? source : "default-native",
                    BROWSER_LOG_URI(url));
        return changed;
    }

    fragment = strchr(url, '#');
    old_length = strlen(url);
    insert_at = fragment ? (size_t)(fragment - url) : old_length;
    parameter_length = strlen(parameter);
    if (old_length + parameter_length + 2 >= url_size)
        return changed;
    memmove(url + insert_at + parameter_length + 1,
            url + insert_at, old_length - insert_at + 1);
    url[insert_at] = strchr(url, '?') && strchr(url, '?') < url + insert_at ? '&' : '?';
    memcpy(url + insert_at + 1, parameter, parameter_length);
    changed = true;
    app_log("GATE5_TELEGRAM_WORKER mode=%s action=compat reason=%s source=%s url=%s",
            parameter[2] == 'S' ? "dedicated" : "main",
            reason ? reason : "unknown",
            source ? source : "default-native", BROWSER_LOG_URI(url));
    return changed;
}

static void browser_normalize_url(const char *input, char *output, size_t output_size)
{
    const char *start = input;
    const char *end;
    size_t length;

    if (!output || output_size == 0) {
        return;
    }
    output[0] = '\0';

    if (!input) {
        snprintf(output, output_size, "%s", BROWSER_DEFAULT_URL);
        browser_apply_youtube_mobile_compat(output, output_size,
                "normalize-default");
        browser_apply_telegram_worker_compat(output, output_size, "normalize-default");
        return;
    }

    while (*start == ' ' || *start == '\t' || *start == '\r' || *start == '\n') {
        start++;
    }

    end = start + strlen(start);
    while (end > start && (end[-1] == ' ' || end[-1] == '\t' ||
                end[-1] == '\r' || end[-1] == '\n')) {
        end--;
    }

    length = (size_t)(end - start);
    if (length == 0) {
        snprintf(output, output_size, "%s", BROWSER_DEFAULT_URL);
        browser_apply_youtube_mobile_compat(output, output_size,
                "normalize-empty");
        browser_apply_telegram_worker_compat(output, output_size, "normalize-empty");
        return;
    }

    if (length + 1 >= output_size) {
        length = output_size - 1;
    }

    if (strstr(start, "://") || strncmp(start, "about:", 6) == 0 ||
            strncmp(start, "file:", 5) == 0) {
        memcpy(output, start, length);
        output[length] = '\0';
    } else {
        snprintf(output, output_size, "https://%.*s", (int)length, start);
    }
    browser_apply_youtube_mobile_compat(output, output_size, "normalize");
    browser_apply_telegram_worker_compat(output, output_size, "normalize");
}

static void browser_start_url(char *output, size_t output_size)
{
    char raw[BROWSER_URL_LEN];
    const char *source_path = NULL;

    if (!output || output_size == 0) {
        return;
    }

    output[0] = '\0';
    raw[0] = '\0';

    if (read_config_text(START_URL_FILE, SANDBOX_START_URL_FILE, raw, sizeof(raw), &source_path)) {
        browser_normalize_url(raw, output, output_size);
        app_log("BROWSER_START_URL source=%s raw=%s normalized=%s",
                source_path ? source_path : "(unknown)", raw, output);
        return;
    }

    app_log("BROWSER_START_URL_DEFAULT missing=%s,%s errno=%d",
            START_URL_FILE, SANDBOX_START_URL_FILE, errno);
    browser_normalize_url(BROWSER_DEFAULT_URL, output, output_size);
    app_log("BROWSER_START_URL source=default normalized=%s", output);
}

static bool browser_text_is_true(const char *text)
{
    return text && (strcasecmp(text, "1") == 0 ||
            strcasecmp(text, "true") == 0 ||
            strcasecmp(text, "yes") == 0 ||
            strcasecmp(text, "on") == 0 ||
            strcasecmp(text, "auto") == 0);
}

static void configure_app_diagnostics(void)
{
    char buffer[24];
    const char *source_path = NULL;

    g_app_diagnostics_enabled = false;
    g_app_diagnostics_source = "default-off";
    if (read_config_text(APP_DIAGNOSTICS_FILE,
                SANDBOX_APP_DIAGNOSTICS_FILE,
                buffer, sizeof(buffer), &source_path)) {
        g_app_diagnostics_enabled = browser_text_is_true(buffer);
        g_app_diagnostics_source = source_path ? source_path : "config";
    }
}

static void configure_startup_timing(void)
{
    char buffer[24];
    const char *source_path = NULL;

    g_startup_timing_enabled = false;
    g_startup_timing_source = "default-off";
    if (read_config_text(STARTUP_TIMING_FILE,
                SANDBOX_STARTUP_TIMING_FILE,
                buffer, sizeof(buffer), &source_path)) {
        g_startup_timing_enabled = browser_text_is_true(buffer);
        g_startup_timing_source = source_path ? source_path : "config";
    }
}

#if BB10_BUILD_DIAGNOSTICS
static bool browser_live_benchmark_setting_equals(const char *key,
        const char *expected)
{
    char shared_path[192];
    char sandbox_path[128];
    char value[64];
    int shared_length;
    int sandbox_length;

    if (!key || !expected)
        return false;
    shared_length = snprintf(shared_path, sizeof(shared_path),
            LOG_DIR "/%s.txt", key);
    sandbox_length = snprintf(sandbox_path, sizeof(sandbox_path),
            "data/%s.txt", key);
    if (shared_length <= 0 || (size_t)shared_length >= sizeof(shared_path) ||
            sandbox_length <= 0 ||
            (size_t)sandbox_length >= sizeof(sandbox_path) ||
            !read_config_text(shared_path, sandbox_path, value,
                sizeof(value), NULL))
        return false;
    return strcasecmp(value, expected) == 0;
}

static bool browser_live_benchmark_profile_is_clean(void)
{
    static const struct {
        const char *key;
        const char *value;
    } required[] = {
        { "active-frame-ms", "16" },
        { "app-diagnostics", "off" },
        { "cache-model", "document-viewer" },
        { "content-filter", "on" },
        { "diagnostic-trace", "off" },
        { "dns-prefetch", "naver" },
        { "dom-probe", "off" },
        { "dom-cache-preserve-hits", "off" },
        { "idle-animation-frame-ms", "100" },
        { "idle-frame-ms", "33" },
        { "interaction-metrics", "off" },
        { "interaction-page-animation-frame-ms", "100" },
        { "jsc-compile-report", "off" },
        { "jsc-concurrent-gc", "auto" },
        { "jsc-concurrent-jit", "off" },
        { "jsc-gc-markers", "auto" },
        { "jsc-jit", "baseline" },
        { "jsc-jit-scale", "100" },
        { "jsc-regexp-jit", "off" },
        { "jsc-baseline-threshold", "1000" },
        { "jsc-ram", "768" },
        { "keyboard-metrics", "off" },
        { "keep-awake", "on" },
        { "large-image-async-visible", "off" },
        { "loading-frame-ms", "16" },
        { "loading-style-frame-coalesce", "off" },
        { "loading-visible-tiles-only", "off" },
        { "memory-resource-cache-mb", "128" },
        { "memory-pressure-monitor", "off" },
        { "memory-pressure-trace", "off" },
        { "messageport-handler-coalescing", "off" },
        { "mimalloc-collect", "off" },
        { "network-trace", "off" },
        { "nicosia-painting-threads", "2" },
        { "page-animation-frame-ms", "33" },
        { "page-cache", "on" },
        { "painting-outstanding-cap", "2" },
        { "performance-probe", "off" },
        { "preconnect", "off" },
        { "prefault-libs", "on" },
        { "qnx-interactive-fifo", "on" },
        { "qnx-interactive-priority", "11" },
        { "qnx-interactive-qos", "on" },
        { "qnx-render-timer-fallback", "off" },
        { "ram-http-cache", "on" },
        { "ram-http-cache-limit-mb", "192" },
        { "ram-http-cache-model", "web-browser" },
        { "ram-http-cache-persist", "off" },
        { "sampling-profiler", "off" },
        { "selector-query-cache-entries", "512" },
        { "settling-page-animation-frame-ms", "66" },
        { "slack-captcha-probe", "off" },
        { "slack-ua", "supported-safari" },
        { "startup-timing", "on" },
        { "style-dedup-cache-entries", "1024" },
        { "telegram-cold-idb-retry", "off" },
        { "telegram-worker-mode", "main" },
        { "test-auto-start-url", "off" },
        { "texture-budget-mb", "160" },
        { "ua", "safari" },
        { "webassembly", "off" },
        { "webcore-phase-telemetry", "off" },
        { "webfont-block", "on" },
        { "webkit-ipc-trace", "off" },
        { "webprocess-allocator", "system" },
        { "worker-microtask-budget", "0" },
        { "youtube-mobile-mode", "on" }
    };
    size_t index;

    if (g_app_diagnostics_enabled || !g_startup_timing_enabled)
        return false;
    for (index = 0; index < sizeof(required) / sizeof(required[0]); ++index) {
        if (!browser_live_benchmark_setting_equals(required[index].key,
                    required[index].value))
            return false;
    }
    return true;
}
#endif

static void configure_live_benchmark_control(void)
{
#if BB10_BUILD_DIAGNOSTICS
    char buffer[24];

    if (read_config_text(LOG_DIR "/live-benchmark-control.txt",
                "data/live-benchmark-control.txt", buffer, sizeof(buffer),
                NULL)) {
        g_live_benchmark_enabled = browser_text_is_true(buffer);
    }
    g_live_benchmark_enabled = g_live_benchmark_enabled &&
        browser_live_benchmark_profile_is_clean();
    if (g_live_benchmark_enabled) {
        long process_id = (long)getpid();
        int control_length = snprintf(g_live_benchmark_control_file,
                sizeof(g_live_benchmark_control_file), "%s-%ld",
                LIVE_BENCHMARK_CONTROL_PREFIX, process_id);
        int ack_length = snprintf(g_live_benchmark_ack_file,
                sizeof(g_live_benchmark_ack_file), "%s-%ld",
                LIVE_BENCHMARK_ACK_PREFIX, process_id);
        if (control_length <= 0 ||
                (size_t)control_length >= sizeof(g_live_benchmark_control_file) ||
                ack_length <= 0 ||
                (size_t)ack_length >= sizeof(g_live_benchmark_ack_file)) {
            g_live_benchmark_enabled = false;
        } else if (unlink(g_live_benchmark_ack_file) != 0 &&
                    errno != ENOENT) {
            /* PID values can be reused after a crash/relaunch. A stale ready
             * from that older process must never authorize a new command. */
            g_live_benchmark_enabled = false;
        }
    }
#endif
}

static void open_startup_timing_log(void)
{
    if (!g_startup_timing_enabled) {
        return;
    }
    g_startup_timing_log = fopen(STARTUP_TIMING_LOG_FILE, "w");
    if (!g_startup_timing_log) {
        /* Do not fall back to flash: that would invalidate the production
         * benchmark this deliberately lightweight path exists to protect. */
        g_startup_timing_enabled = false;
        return;
    }
    setvbuf(g_startup_timing_log, NULL, _IOLBF, 0);
    startup_timing_log("event=SESSION_START app=%s version=%s source=%s diagnostics=%d",
            APP_NAME, APP_VERSION,
            g_startup_timing_source ? g_startup_timing_source : "default-off",
            g_app_diagnostics_enabled ? 1 : 0);
}

static bool browser_heavy_js_allowed(void)
{
    char buffer[64];
    const char *source_path = NULL;

    if (!read_config_text(ALLOW_HEAVY_JS_FILE, SANDBOX_ALLOW_HEAVY_JS_FILE,
                buffer, sizeof(buffer), &source_path)) {
        return false;
    }

    app_log("GATE6_HEAVY_JS_CONFIG source=%s raw=%s enabled=%d",
            source_path ? source_path : "(unknown)",
            buffer,
            browser_text_is_true(buffer) ? 1 : 0);
    return browser_text_is_true(buffer);
}

static bool browser_url_is_remote(const char *url)
{
    return url && (strncasecmp(url, "http://", 7) == 0 ||
            strncasecmp(url, "https://", 8) == 0);
}

static bool browser_auto_remote_load_enabled(void)
{
    char buffer[64];
    const char *source_path = NULL;

    if (!read_config_text(AUTO_REMOTE_FILE, SANDBOX_AUTO_REMOTE_FILE,
                buffer, sizeof(buffer), &source_path)) {
        app_log("GATE6_REMOTE_AUTOSTART_CONFIG source=default enabled=0 missing=%s,%s errno=%d",
                AUTO_REMOTE_FILE, SANDBOX_AUTO_REMOTE_FILE, errno);
        return false;
    }

    app_log("GATE6_REMOTE_AUTOSTART_CONFIG source=%s raw=%s enabled=%d",
            source_path ? source_path : "(unknown)",
            buffer,
            browser_text_is_true(buffer) ? 1 : 0);
    return browser_text_is_true(buffer);
}

/* Normal product startup always owns the native home screen. Remote test
 * runners need a deterministic WebProcess without a physical home-button
 * tap, so expose a separate opt-in that can only be enabled through the
 * normal settings stack. Keeping this distinct from the legacy auto-remote
 * key prevents an old user setting from bypassing the home UI. */
static bool browser_test_auto_start_url_enabled(void)
{
    char buffer[24];
    const char *source_path = NULL;
    bool enabled = false;

    if (read_config_text(TEST_AUTO_START_URL_FILE,
                SANDBOX_TEST_AUTO_START_URL_FILE,
                buffer, sizeof(buffer), &source_path)) {
        enabled = browser_text_is_true(buffer);
    }
    app_log("GATE5_TEST_AUTOSTART source=%s enabled=%d",
            source_path ? source_path : "default-off",
            enabled ? 1 : 0);
    return enabled;
}

static bool browser_remote_dom_probe_enabled(void)
{
    char buffer[64];
    const char *source_path = NULL;

    if (!read_config_text(DOM_PROBE_FILE, SANDBOX_DOM_PROBE_FILE,
                buffer, sizeof(buffer), &source_path)) {
        return false;
    }

    app_log("GATE6_DOM_PROBE_CONFIG source=%s raw=%s enabled=%d",
            source_path ? source_path : "(unknown)",
            buffer,
            browser_text_is_true(buffer) ? 1 : 0);
    return browser_text_is_true(buffer);
}

static void browser_reset_loading_cover_retire(void)
{
    g_loading_cover_retire_pending = false;
    g_loading_cover_retire_navigation_generation = 0;
    g_loading_cover_retire_cover_generation = 0;
    g_loading_cover_retire_started_ms = 0;
    g_loading_cover_retire_last_repaint_ms = 0;
    g_loading_cover_retire_repaint_count = 0;
    g_loading_cover_retire_paint_signal = 0;
    g_loading_cover_retire_reason[0] = '\0';
}

static bool browser_read_surface_ack(unsigned int *generation_out,
        unsigned long long *frame_out)
{
    char buffer[96] = { 0 };
    char verify[96] = { 0 };
    unsigned int generation_begin = 0;
    unsigned int generation_end = 0;
    unsigned long long frame = 0;
    char trailing = '\0';
    ssize_t count;
    ssize_t verify_count;
    int fields;

    if (g_wpe_surface_ack_fd < 0 || !generation_out || !frame_out)
        return false;
    count = pread(g_wpe_surface_ack_fd, buffer, sizeof(buffer) - 1, 0);
    verify_count = pread(g_wpe_surface_ack_fd, verify, sizeof(verify) - 1, 0);
    if (count <= 0 || count != verify_count ||
            memcmp(buffer, verify, (size_t)count) != 0)
        return false;
    buffer[count] = '\0';
    /* QNX libc deliberately leaves %n untouched even after all preceding
     * fields parse successfully.  A whitespace-skipping trailing %c gives
     * the same strict-tail check: valid whitespace/EOF returns three fields,
     * while any non-whitespace suffix produces a fourth field and is rejected. */
    fields = sscanf(buffer, "V1 %u %llu %u %c", &generation_begin,
            &frame, &generation_end, &trailing);
    if (fields != 3 || !generation_begin ||
            generation_begin != generation_end)
        return false;
    *generation_out = generation_begin;
    *frame_out = frame;
    return true;
}

static void browser_request_loading_cover_retire(const char *reason,
        long paint_signal)
{
    g_loading_surface_ready = true;
    browser_publish_scroll_metadata();

    if (!g_loading_cover_visible || g_loading_cover_failed)
        return;
    /* Paint Timing can be returned by every 500ms probe while the cover is
     * still waiting for its backend ACK.  A duplicate is not a new repaint
     * request and must not reset or inflate the bounded retry budget. */
    if (g_loading_cover_retire_pending &&
            g_loading_cover_retire_navigation_generation ==
                g_browser_navigation_generation &&
            g_loading_cover_retire_cover_generation ==
                g_loading_cover_generation) {
        return;
    }
    if (g_loading_cover_retire_pending)
        browser_reset_loading_cover_retire();
    /* The hidden QNX child can suspend rAF and stop producing frames. A
     * single same-zoom invalidation guarantees a post-readiness frame for
     * the backend to present and acknowledge; the cover stays opaque while
     * that work happens. */
    g_loading_cover_retire_pending = true;
    g_loading_cover_retire_navigation_generation =
        g_browser_navigation_generation;
    g_loading_cover_retire_cover_generation = g_loading_cover_generation;
    g_loading_cover_retire_started_ms = now_ms();
    g_loading_cover_retire_last_repaint_ms =
        g_loading_cover_retire_started_ms;
    g_loading_cover_retire_repaint_count = 1;
    g_loading_cover_retire_paint_signal = paint_signal;
    snprintf(g_loading_cover_retire_reason,
            sizeof(g_loading_cover_retire_reason), "%s",
            reason ? reason : "render-ready");
    app_log("GATE0_LOADING_COVER_RETIRE_ARM reason=%s paint_signal=%ld navigation_generation=%u cover_generation=%u",
            g_loading_cover_retire_reason, paint_signal,
            g_loading_cover_retire_navigation_generation,
            g_loading_cover_retire_cover_generation);
    browser_force_repaint("loading-cover-surface-ack");
}

static void browser_finish_loading_cover_retire(void)
{
    unsigned int ack_generation = 0;
    unsigned long long ack_frame = 0;
    long long now;

    if (!g_loading_cover_retire_pending)
        return;
    if (g_loading_cover_failed || !g_loading_cover_visible ||
            g_loading_cover_retire_navigation_generation !=
                g_browser_navigation_generation ||
            g_loading_cover_retire_cover_generation !=
                g_loading_cover_generation) {
        browser_reset_loading_cover_retire();
        return;
    }
    if (!browser_read_surface_ack(&ack_generation, &ack_frame) ||
            ack_generation != g_loading_cover_retire_navigation_generation) {
        now = now_ms();
        if (g_loading_cover_retire_repaint_count < 5 &&
                (g_loading_cover_retire_last_repaint_ms <= 0 ||
                 now - g_loading_cover_retire_last_repaint_ms >= 500)) {
            browser_force_repaint("loading-cover-surface-ack-retry");
            g_loading_cover_retire_last_repaint_ms = now;
            g_loading_cover_retire_repaint_count++;
        }
        return;
    }

    now = now_ms();
    g_loading_cover_visible = false;
    g_loading_cover_retired = true;
    g_loading_cover_retire_pending = false;
    g_native_overlay_dirty = true;
    app_log("GATE0_LOADING_COVER_HIDE reason=%s paint_signal=%ld ack_generation=%u ack_frame=%llu ack_wait_ms=%lld cover_ms=%lld",
            g_loading_cover_retire_reason,
            g_loading_cover_retire_paint_signal,
            ack_generation, ack_frame,
            g_loading_cover_retire_started_ms > 0 ?
                now - g_loading_cover_retire_started_ms : -1,
            g_loading_cover_started_ms > 0 ?
                now - g_loading_cover_started_ms : -1);
    browser_reset_loading_cover_retire();
}

static void browser_show_navigation_cover(const char *reason)
{
    browser_reset_loading_cover_retire();
    g_loading_cover_visible = true;
    g_loading_cover_retired = false;
    g_loading_cover_failed = false;
    g_loading_surface_ready = false;
    g_loading_paint_probe_pending = false;
    g_loading_paint_last_probe_ms = 0;
    g_loading_cover_started_ms = now_ms();
    g_loading_cover_generation++;
    browser_set_native_overlay_alpha(255,
            reason ? reason : "navigation-loading-cover");
    g_native_overlay_dirty = true;
    app_log("GATE0_LOADING_COVER_SHOW reason=%s generation=%u",
            reason ? reason : "navigation", g_loading_cover_generation);
    browser_publish_scroll_metadata();
}

static void browser_prepare_navigation_cover(const char *reason, bool force)
{
    if (!force && g_loading_cover_retired && !g_loading_cover_failed) {
        /* Invalidate an older asynchronous FCP reply, but keep the last web
         * frame visible while WebKit prepares this navigation. */
        g_loading_cover_generation++;
        g_loading_paint_probe_pending = false;
        g_loading_paint_last_probe_ms = 0;
        g_loading_cover_started_ms = 0;
        g_loading_surface_ready = false;
        browser_reset_loading_cover_retire();
        browser_publish_scroll_metadata();
        app_log("GATE0_LOADING_COVER_SKIP reason=%s generation=%u mode=retain-previous-frame",
                reason ? reason : "navigation", g_loading_cover_generation);
        return;
    }
    if (!force && g_loading_cover_visible && !g_loading_cover_failed &&
            g_loading_cover_started_ms > 0) {
        app_log("GATE0_LOADING_COVER_KEEP reason=%s generation=%u",
                reason ? reason : "navigation", g_loading_cover_generation);
        return;
    }
    browser_show_navigation_cover(reason);
}

static bool browser_packaged_pgo_fixture_path(const char *uri,
        const char **path_out)
{
    static const char prefix[] =
        "file:///apps/com.example.BB10Browser44";
    static const char suffix[] =
        "/native/assets/pgo-general-core.html";
    const char *suffix_start;
    const char *dname_start;
    size_t uri_length;
    size_t suffix_length;

    if (path_out)
        *path_out = NULL;
    if (!uri || !path_out ||
            strncmp(uri, prefix, sizeof(prefix) - 1) != 0)
        return false;

    uri_length = strlen(uri);
    suffix_length = sizeof(suffix) - 1;
    if (uri_length <= suffix_length ||
            strcmp(uri + uri_length - suffix_length, suffix) != 0)
        return false;

    suffix_start = uri + uri_length - suffix_length;
    dname_start = uri + strlen("file:///apps/");
    if (suffix_start <= dname_start ||
            memchr(dname_start, '/', (size_t)(suffix_start - dname_start)))
        return false;

    *path_out = uri + strlen("file://");
    return true;
}

static void browser_load_url(app_state_t *state, const char *input)
{
    char normalized[BROWSER_URL_LEN];
    char log_uri[BROWSER_URL_LEN];
    const char *pgo_fixture_path = NULL;
    bool is_packaged_pgo_fixture;
    bool was_parked;

    if (state->browser_telegram_recovery_pending) {
        state->browser_telegram_recovery_pending = false;
        state->browser_telegram_recovery_due_ms = 0;
        state->browser_telegram_recovery_url[0] = '\0';
        app_log("GATE5_TELEGRAM_COLD_RECOVERY action=cancel reason=user-navigation");
    }
    if (state->browser_telegram_cache_clear_pending) {
        state->browser_telegram_cache_clear_pending = false;
        state->browser_telegram_cache_clear_due_ms = 0;
        app_log("GATE5_TELEGRAM_CACHE_CLEAR action=cancel reason=user-navigation generation=%u",
                state->browser_telegram_cache_clear_generation);
    }
    browser_normalize_url(input, normalized, sizeof(normalized));
    is_packaged_pgo_fixture = browser_packaged_pgo_fixture_path(
            normalized, &pgo_fixture_path);
    if (browser_uri_scheme_is(normalized, "slack")) {
        set_browser_status(state, "Slack app link kept in the current web page");
        app_log("GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack source=load-url");
        return;
    }
    browser_uri_for_log(normalized, log_uri, sizeof(log_uri));
    browser_leave_native_home(state, "load-url");
    snprintf(state->browser_url, sizeof(state->browser_url), "%s", normalized);
    snprintf(state->browser_committed_url, sizeof(state->browser_committed_url), "%s", normalized);
    state->browser_webview_destination_dirty = true;
    browser_reset_internal_webapp_scrollbar(normalized, "load-url");
    browser_apply_site_mode_for_url(state, normalized);
    /* Re-apply the per-host storage policy even when the JS mode itself did
     * not change (the common Naver -> Telegram navigation path). */
    browser_apply_mobile_user_agent();
    snprintf(state->browser_title, sizeof(state->browser_title), "Loading");
    state->browser_auto_safe_attempted = false;

    if (!state->browser_ready || !g_webkit_view ||
            !g_webkit_web_view_load_uri_fn ||
            (is_packaged_pgo_fixture && !g_webkit_web_view_load_html_fn)) {
        set_browser_status(state, "Load deferred: view not ready");
        app_log("GATE5_LOAD_DEFERRED ready=%d view=%p load_uri=%p load_html=%p url=%s",
                state->browser_ready ? 1 : 0,
                g_webkit_view,
                (void *)g_webkit_web_view_load_uri_fn,
                (void *)g_webkit_web_view_load_html_fn,
                log_uri);
        return;
    }

    was_parked = state->browser_engine_parked;
    state->browser_engine_parked = false;
    browser_prepare_navigation_cover(was_parked ?
            "load-url-engine-restart" : "load-url", was_parked);
    if (was_parked) {
        app_log("GATE9_ENGINE_RESTART_REQUEST source=load-url");
    }

    state->browser_loads++;
    state->browser_load_started_ms = now_ms();
    state->browser_load_in_progress = true;
    state->browser_load_progress_pct = 5;
    state->browser_last_progress_refresh_ms = 0;
    state->browser_load_timed_out = false;
    state->browser_load_committed = false;
    state->browser_dom_probes = 0;
    state->browser_last_dom_probe_ms = 0;
    browser_ensure_loading_small_tab(state, "load-url");
    browser_reserve_loading_chrome_inset(state, "load-url-small-tab");
    set_browser_status(state, "Loading %s", normalized);
    app_log("GATE5_LOAD_URL url=%s load_count=%u", log_uri, state->browser_loads);
    browser_chrome_sync();
    if (is_packaged_pgo_fixture) {
        size_t fixture_length = 0;
        char *fixture_html = read_text_file_allocated(
                pgo_fixture_path, 128U * 1024U, &fixture_length);
        if (!fixture_html) {
            state->browser_load_in_progress = false;
            state->browser_load_timed_out = true;
            set_browser_status(state, "PGO fixture read failed");
            app_log("GATE5_PGO_FIXTURE_READ_FAIL path=%s errno=%d",
                    pgo_fixture_path, errno);
            return;
        }
        g_webkit_web_view_load_html_fn(g_webkit_view,
                fixture_html, normalized);
        app_log("GATE5_PGO_FIXTURE_LOAD_HTML bytes=%zu url=%s",
                fixture_length, log_uri);
        free(fixture_html);
    } else {
        g_webkit_web_view_load_uri_fn(g_webkit_view, normalized);
    }
}

#if BB10_BUILD_DIAGNOSTICS
typedef struct {
    unsigned int sequence;
    long process_id;
    char url[BROWSER_URL_LEN];
} browser_live_benchmark_command_t;

static bool browser_live_benchmark_https_url_is_safe(const char *url)
{
    const char *host_start;
    const char *authority_end;
    const char *host_end;
    const char *port_start;
    const char *cursor;
    size_t length;

    if (!url || strncmp(url, "https://", 8) != 0)
        return false;
    length = strlen(url);
    if (length <= 8 || length >= BROWSER_URL_LEN)
        return false;
    for (cursor = url; *cursor; ++cursor) {
        unsigned char character = (unsigned char)*cursor;
        if (character <= 0x20 || character >= 0x7f || character == '\\' ||
                character == '"' || character == '\'' || character == '<' ||
                character == '>')
            return false;
    }
    host_start = url + 8;
    authority_end = strpbrk(host_start, "/?#");
    if (!authority_end)
        authority_end = host_start + strlen(host_start);
    if (authority_end == host_start ||
            memchr(host_start, '@', (size_t)(authority_end - host_start)))
        return false;
    host_end = memchr(host_start, ':', (size_t)(authority_end - host_start));
    if (!host_end)
        host_end = authority_end;
    if (host_end == host_start)
        return false;
    for (cursor = host_start; cursor < host_end; ++cursor) {
        unsigned char character = (unsigned char)*cursor;
        if (!isalnum(character) && character != '.' && character != '-')
            return false;
    }
    if (host_end < authority_end) {
        unsigned long port = 0;
        port_start = host_end + 1;
        if (port_start == authority_end)
            return false;
        for (cursor = port_start; cursor < authority_end; ++cursor) {
            unsigned char character = (unsigned char)*cursor;
            if (!isdigit(character))
                return false;
            port = port * 10UL + (unsigned long)(character - '0');
            if (port > 65535UL)
                return false;
        }
        if (port == 0)
            return false;
    }
    return true;
}

static bool browser_live_benchmark_write_all(int fd, const char *buffer,
        size_t length)
{
    size_t written = 0;

    while (written < length) {
        ssize_t result = write(fd, buffer + written, length - written);
        if (result < 0 && errno == EINTR)
            continue;
        if (result <= 0)
            return false;
        written += (size_t)result;
    }
    return true;
}

static bool browser_live_benchmark_metadata_is_safe(
        const struct stat *metadata, uid_t expected_uid)
{
    bool supported_type;

    if (!metadata)
        return false;
    supported_type = S_ISREG(metadata->st_mode);
#ifdef S_ISNAM
    supported_type = supported_type || S_ISNAM(metadata->st_mode);
#endif
    if (!supported_type || metadata->st_uid != expected_uid ||
            (metadata->st_mode & (S_IWGRP | S_IWOTH)) != 0)
        return false;
    /* QNX /dev/shmem link counts reflect namespace/open references and are
     * commonly greater than one even for a single PID-scoped name. Identity,
     * owner, permissions, size and stable before/after metadata provide the
     * publication checks; an ordinary-filesystem single-link rule does not. */
    return true;
}

static bool browser_live_benchmark_ack_failed(const char *stage,
        int failure_errno)
{
    if (!g_live_benchmark_ack_error_reported) {
        startup_timing_log(
                "event=LIVE_CONTROLLER_ACK_FAILED stage=%s errno=%d",
                stage ? stage : "unknown", failure_errno);
        g_live_benchmark_ack_error_reported = true;
    }
    errno = failure_errno;
    return false;
}

static bool browser_live_benchmark_ack(const char *state, const char *reason,
        unsigned int generation, long long navigation_ms)
{
    struct stat existing;
    struct stat opened;
    char record[640];
    int record_length;
    int fd;

    if (!g_live_benchmark_enabled || !state || !reason)
        return false;
    record_length = snprintf(record, sizeof(record),
            "BB10LIVE1\nseq=%u\nstate=%s\nreason=%s\ngeneration=%u\n"
            "nav_ms=%lld\nrequested_origin=%s\nobserved_origin=%s\n"
            "start_observed=%d\nprofile=%s\npid=%ld\ncomplete=1\n",
            g_live_benchmark_active_sequence, state, reason, generation,
            navigation_ms,
            g_live_benchmark_requested_origin[0] ?
                g_live_benchmark_requested_origin : "none",
            g_live_benchmark_observed_origin[0] ?
                g_live_benchmark_observed_origin : "none",
            g_live_benchmark_start_observed ? 1 : 0,
            g_live_benchmark_profile,
            (long)getpid());
    if (record_length <= 0 || (size_t)record_length >= sizeof(record)) {
        return browser_live_benchmark_ack_failed("format", EOVERFLOW);
    }

    /* BB10 exposes /dev/shmem through QNX name-special objects: rename()
     * is not a supported atomic publication primitive there. Validate any
     * existing PID-scoped object, then publish directly. The reader accepts
     * only a complete record and retries across the brief truncate/write
     * window. */
    if (lstat(g_live_benchmark_ack_file, &existing) == 0) {
        if (!browser_live_benchmark_metadata_is_safe(
                    &existing, geteuid())) {
            return browser_live_benchmark_ack_failed("existing-metadata",
                    EPERM);
        }
    } else if (errno != ENOENT) {
        return browser_live_benchmark_ack_failed("existing-lstat", errno);
    }
    fd = open(g_live_benchmark_ack_file,
            O_WRONLY | O_CREAT | O_TRUNC, 0600);
    if (fd < 0) {
        return browser_live_benchmark_ack_failed("open", errno);
    }
    if (fstat(fd, &opened) != 0) {
        int saved_errno = errno;
        close(fd);
        return browser_live_benchmark_ack_failed("opened-metadata",
                saved_errno);
    }
    if (!browser_live_benchmark_metadata_is_safe(
                &opened, geteuid())) {
        close(fd);
        return browser_live_benchmark_ack_failed("opened-metadata",
                EPERM);
    }
    if (!browser_live_benchmark_write_all(fd, record,
                (size_t)record_length)) {
        int saved_errno = errno ? errno : EIO;
        close(fd);
        return browser_live_benchmark_ack_failed("write", saved_errno);
    }
    if (close(fd) != 0) {
        return browser_live_benchmark_ack_failed("close", errno);
    }
    if (!g_live_benchmark_initialized && strcmp(state, "ready") == 0) {
        startup_timing_log(
                "event=LIVE_CONTROLLER_READY_ACK profile=%s pid=%ld",
                g_live_benchmark_profile, (long)getpid());
    }
    return true;
}

static void browser_live_benchmark_clear_active(void)
{
    g_live_benchmark_active_sequence = 0;
    g_live_benchmark_active_generation = 0;
    g_live_benchmark_start_observed = false;
    g_live_benchmark_replacement_allowed = false;
    g_live_benchmark_replacement_deadline_ms = 0;
    g_live_benchmark_pending_terminal_state = NULL;
    g_live_benchmark_pending_terminal_reason = NULL;
    g_live_benchmark_pending_terminal_generation = 0;
    g_live_benchmark_pending_terminal_ms = 0;
    g_live_benchmark_accepted_ms = 0;
    g_live_benchmark_control_inode = 0;
    g_live_benchmark_control_size = -1;
    g_live_benchmark_control_mtime = 0;
    g_live_benchmark_requested_origin[0] = '\0';
    g_live_benchmark_observed_origin[0] = '\0';
}

static void browser_live_benchmark_terminal(const char *state,
        const char *reason, unsigned int generation, long long navigation_ms)
{
    if (browser_live_benchmark_ack(state, reason, generation, navigation_ms)) {
        browser_live_benchmark_clear_active();
        return;
    }
    g_live_benchmark_pending_terminal_state = state;
    g_live_benchmark_pending_terminal_reason = reason;
    g_live_benchmark_pending_terminal_generation = generation;
    g_live_benchmark_pending_terminal_ms = navigation_ms;
}

static int browser_live_benchmark_read_command(
        browser_live_benchmark_command_t *command, struct stat *metadata_out)
{
    struct stat before;
    struct stat after;
    struct stat final;
    char buffer[LIVE_BENCHMARK_CONTROL_MAX_BYTES + 1];
    char *line;
    char *save = NULL;
    bool header_seen = false;
    bool sequence_seen = false;
    bool process_seen = false;
    bool action_seen = false;
    bool url_seen = false;
    bool complete_seen = false;
    size_t total = 0;
    int fd;

    if (!command || lstat(g_live_benchmark_control_file, &before) != 0)
        return 0;
    if (!browser_live_benchmark_metadata_is_safe(&before, 0) ||
            before.st_size <= 0 ||
            before.st_size > LIVE_BENCHMARK_CONTROL_MAX_BYTES)
        return -1;
    if (g_live_benchmark_initialized &&
            before.st_ino == g_live_benchmark_control_inode &&
            before.st_size == g_live_benchmark_control_size &&
            before.st_mtime == g_live_benchmark_control_mtime)
        return 2;
    fd = open(g_live_benchmark_control_file, O_RDONLY | O_NONBLOCK);
    if (fd < 0)
        return -1;
    if (fstat(fd, &after) != 0 ||
            !browser_live_benchmark_metadata_is_safe(&after, 0) ||
            after.st_dev != before.st_dev || after.st_ino != before.st_ino ||
            after.st_size != before.st_size) {
        close(fd);
        return -1;
    }
    while (total < (size_t)after.st_size) {
        ssize_t result = read(fd, buffer + total,
                (size_t)after.st_size - total);
        if (result < 0 && errno == EINTR)
            continue;
        if (result <= 0) {
            close(fd);
            return -1;
        }
        total += (size_t)result;
    }
    if (fstat(fd, &final) != 0 ||
            !browser_live_benchmark_metadata_is_safe(&final, 0) ||
            final.st_dev != after.st_dev || final.st_ino != after.st_ino ||
            final.st_size != after.st_size ||
            final.st_mtime != after.st_mtime) {
        close(fd);
        return -1;
    }
    close(fd);
    if (memchr(buffer, '\0', total) != NULL)
        return -1;
    buffer[total] = '\0';
    memset(command, 0, sizeof(*command));

    for (line = strtok_r(buffer, "\n", &save); line;
            line = strtok_r(NULL, "\n", &save)) {
        trim_ascii_text(line);
        if (!line[0])
            continue;
        if (!header_seen) {
            if (strcmp(line, "BB10LIVE1") != 0)
                return -1;
            header_seen = true;
        } else if (complete_seen) {
            return -1;
        } else if (strncmp(line, "seq=", 4) == 0) {
            char *end = NULL;
            const char *digit;
            unsigned long parsed;
            if (sequence_seen)
                return -1;
            if (!line[4])
                return -1;
            for (digit = line + 4; *digit; ++digit) {
                if (!isdigit((unsigned char)*digit))
                    return -1;
            }
            errno = 0;
            parsed = strtoul(line + 4, &end, 10);
            if (errno != 0 || end == line + 4 || *end != '\0' ||
                    parsed == 0 || parsed > UINT_MAX)
                return -1;
            command->sequence = (unsigned int)parsed;
            sequence_seen = true;
        } else if (strncmp(line, "pid=", 4) == 0) {
            char *end = NULL;
            const char *digit;
            unsigned long parsed;
            if (process_seen || !line[4])
                return -1;
            for (digit = line + 4; *digit; ++digit) {
                if (!isdigit((unsigned char)*digit))
                    return -1;
            }
            errno = 0;
            parsed = strtoul(line + 4, &end, 10);
            if (errno != 0 || end == line + 4 || *end != '\0' ||
                    parsed == 0 || parsed > LONG_MAX)
                return -1;
            command->process_id = (long)parsed;
            process_seen = true;
        } else if (strcmp(line, "action=navigate") == 0) {
            if (action_seen)
                return -1;
            action_seen = true;
        } else if (strncmp(line, "url=", 4) == 0) {
            size_t url_length = strlen(line + 4);
            if (url_seen || url_length == 0 ||
                    url_length >= sizeof(command->url))
                return -1;
            memcpy(command->url, line + 4, url_length + 1);
            url_seen = true;
        } else if (strcmp(line, "complete=1") == 0) {
            if (complete_seen)
                return -1;
            complete_seen = true;
        } else {
            return -1;
        }
    }
    if (!header_seen || !sequence_seen || !process_seen || !action_seen ||
            !url_seen || !complete_seen ||
            command->process_id != (long)getpid() ||
            !browser_live_benchmark_https_url_is_safe(command->url))
        return -1;
    if (metadata_out)
        *metadata_out = after;
    return 1;
}

static void browser_live_benchmark_navigation_state(const char *state,
        const char *reason, unsigned int generation, const char *uri,
        bool terminal)
{
    char observed_origin[BROWSER_URL_LEN];
    long long navigation_ms;

    if (!g_live_benchmark_enabled ||
            g_live_benchmark_active_sequence == 0 ||
            g_live_benchmark_pending_terminal_state)
        return;
    browser_uri_for_log(uri, observed_origin, sizeof(observed_origin));
    if (strcmp(state, "started") == 0) {
        if (!g_live_benchmark_start_observed) {
            if (generation != g_live_benchmark_active_generation)
                return;
            if (strcmp(observed_origin,
                        g_live_benchmark_requested_origin) != 0) {
                snprintf(g_live_benchmark_observed_origin,
                        sizeof(g_live_benchmark_observed_origin), "%s",
                        observed_origin);
                browser_live_benchmark_terminal("failed", "origin-mismatch",
                        generation, now_ms() - g_live_benchmark_accepted_ms);
                return;
            }
            g_live_benchmark_start_observed = true;
        } else if (g_live_benchmark_replacement_allowed &&
                generation == g_live_benchmark_active_generation + 1U) {
            g_live_benchmark_active_generation = generation;
            g_live_benchmark_replacement_allowed = false;
            g_live_benchmark_replacement_deadline_ms = 0;
        } else if (generation != g_live_benchmark_active_generation) {
            return;
        }
    } else if (!g_live_benchmark_start_observed ||
            (g_live_benchmark_replacement_allowed && !terminal) ||
            generation != g_live_benchmark_active_generation) {
        return;
    }
    if (terminal && g_live_benchmark_replacement_allowed) {
        g_live_benchmark_replacement_allowed = false;
        g_live_benchmark_replacement_deadline_ms = 0;
    }
    snprintf(g_live_benchmark_observed_origin,
            sizeof(g_live_benchmark_observed_origin), "%s", observed_origin);
    navigation_ms = g_live_benchmark_accepted_ms > 0 ?
        now_ms() - g_live_benchmark_accepted_ms : -1;
    if (terminal)
        browser_live_benchmark_terminal(state, reason, generation,
                navigation_ms);
    else
        (void)browser_live_benchmark_ack(state, reason, generation,
                navigation_ms);
}

static void browser_live_benchmark_navigation_cancelled(
        unsigned int generation, const char *uri)
{
    char observed_origin[BROWSER_URL_LEN];

    if (!g_live_benchmark_enabled ||
            g_live_benchmark_active_sequence == 0 ||
            g_live_benchmark_pending_terminal_state ||
            !g_live_benchmark_start_observed ||
            generation != g_live_benchmark_active_generation)
        return;
    browser_uri_for_log(uri, observed_origin, sizeof(observed_origin));
    snprintf(g_live_benchmark_observed_origin,
            sizeof(g_live_benchmark_observed_origin), "%s", observed_origin);
    g_live_benchmark_replacement_allowed = true;
    g_live_benchmark_replacement_deadline_ms =
        now_ms() + LIVE_BENCHMARK_REPLACEMENT_TIMEOUT_MS;
    (void)browser_live_benchmark_ack("redirecting", "load-cancelled",
            generation, now_ms() - g_live_benchmark_accepted_ms);
}

static void browser_poll_live_benchmark_control(app_state_t *state)
{
    browser_live_benchmark_command_t command;
    struct stat metadata;
    long long now;
    int read_result;

    if (!g_live_benchmark_enabled || !state || !state->browser_ready)
        return;
    now = now_ms();
    if (g_live_benchmark_last_poll_ms > 0 &&
            now - g_live_benchmark_last_poll_ms < LIVE_BENCHMARK_POLL_MS)
        return;
    g_live_benchmark_last_poll_ms = now;
    if (g_live_benchmark_pending_terminal_state) {
        if (browser_live_benchmark_ack(
                    g_live_benchmark_pending_terminal_state,
                    g_live_benchmark_pending_terminal_reason,
                    g_live_benchmark_pending_terminal_generation,
                    g_live_benchmark_pending_terminal_ms)) {
            browser_live_benchmark_clear_active();
        }
        return;
    }
    if (g_live_benchmark_active_sequence != 0 &&
            g_live_benchmark_replacement_allowed &&
            g_live_benchmark_replacement_deadline_ms > 0 &&
            now >= g_live_benchmark_replacement_deadline_ms) {
        browser_live_benchmark_terminal("failed",
                "replacement-start-timeout",
                g_live_benchmark_active_generation,
                now - g_live_benchmark_accepted_ms);
        if (g_live_benchmark_pending_terminal_state)
            return;
    }
    if (g_live_benchmark_active_sequence != 0 &&
            g_live_benchmark_accepted_ms > 0 &&
            now - g_live_benchmark_accepted_ms >=
                LIVE_BENCHMARK_TIMEOUT_MS) {
        browser_live_benchmark_terminal("failed", "controller-timeout",
                g_live_benchmark_active_generation,
                now - g_live_benchmark_accepted_ms);
        if (g_live_benchmark_pending_terminal_state)
            return;
    }

    read_result = browser_live_benchmark_read_command(&command, &metadata);
    if (read_result == 0) {
        if (!g_live_benchmark_initialized) {
            g_live_benchmark_initialized = browser_live_benchmark_ack(
                    "ready", "no-command",
                    g_browser_navigation_generation, 0);
        }
        return;
    }
    if (read_result < 0) {
        if (!g_live_benchmark_initialized) {
            g_live_benchmark_initialized = browser_live_benchmark_ack(
                    "ready", "invalid-command-baselined",
                    g_browser_navigation_generation, 0);
        }
        return;
    }
    if (read_result == 2)
        return;
    g_live_benchmark_control_inode = metadata.st_ino;
    g_live_benchmark_control_size = metadata.st_size;
    g_live_benchmark_control_mtime = metadata.st_mtime;

    if (!g_live_benchmark_initialized) {
        /* Never replay a command left by an older process. The harness waits
         * for ready and then advances this monotonic sequence. */
        g_live_benchmark_last_sequence = command.sequence;
        g_live_benchmark_active_sequence = command.sequence;
        browser_uri_for_log(command.url, g_live_benchmark_requested_origin,
                sizeof(g_live_benchmark_requested_origin));
        g_live_benchmark_initialized = browser_live_benchmark_ack(
                "ready", "stale-command-baselined",
                g_browser_navigation_generation, 0);
        g_live_benchmark_active_sequence = 0;
        g_live_benchmark_requested_origin[0] = '\0';
        if (!g_live_benchmark_initialized) {
            g_live_benchmark_control_inode = 0;
            g_live_benchmark_control_size = -1;
            g_live_benchmark_control_mtime = 0;
        }
        return;
    }
    if (command.sequence <= g_live_benchmark_last_sequence)
        return;
    if (g_live_benchmark_active_sequence != 0)
        return;

    g_live_benchmark_last_sequence = command.sequence;
    g_live_benchmark_active_sequence = command.sequence;
    if (g_browser_navigation_generation == UINT_MAX) {
        browser_uri_for_log(command.url, g_live_benchmark_requested_origin,
                sizeof(g_live_benchmark_requested_origin));
        browser_live_benchmark_terminal("failed", "generation-overflow", 0, 0);
        return;
    }
    g_live_benchmark_active_generation =
        g_browser_navigation_generation + 1U;
    g_live_benchmark_start_observed = false;
    g_live_benchmark_replacement_allowed = false;
    g_live_benchmark_replacement_deadline_ms = 0;
    g_live_benchmark_accepted_ms = now;
    browser_uri_for_log(command.url, g_live_benchmark_requested_origin,
            sizeof(g_live_benchmark_requested_origin));
    g_live_benchmark_observed_origin[0] = '\0';
    (void)browser_live_benchmark_ack("accepted", "validated",
            g_live_benchmark_active_generation, 0);
    browser_load_url(state, command.url);
}
#else
static void browser_live_benchmark_navigation_state(const char *state,
        const char *reason, unsigned int generation, const char *uri,
        bool terminal)
{
    (void)state;
    (void)reason;
    (void)generation;
    (void)uri;
    (void)terminal;
}

static void browser_live_benchmark_navigation_cancelled(
        unsigned int generation, const char *uri)
{
    (void)generation;
    (void)uri;
}

static void browser_poll_live_benchmark_control(app_state_t *state)
{
    (void)state;
}
#endif

static void browser_reload(app_state_t *state)
{
    if (state->browser_telegram_recovery_pending) {
        state->browser_telegram_recovery_pending = false;
        state->browser_telegram_recovery_due_ms = 0;
        state->browser_telegram_recovery_url[0] = '\0';
        app_log("GATE5_TELEGRAM_COLD_RECOVERY action=cancel reason=user-reload");
    }
    if (state->browser_telegram_cache_clear_pending) {
        state->browser_telegram_cache_clear_pending = false;
        state->browser_telegram_cache_clear_due_ms = 0;
        app_log("GATE5_TELEGRAM_CACHE_CLEAR action=cancel reason=user-reload generation=%u",
                state->browser_telegram_cache_clear_generation);
    }
    browser_collapse_large_to_small(state, "reload-loading");
    if (g_webkit_view && g_webkit_web_view_reload_fn) {
        browser_prepare_navigation_cover(state->browser_engine_parked ?
                "reload-engine-restart" : "reload",
                state->browser_engine_parked);
        if (state->browser_engine_parked) {
            state->browser_engine_parked = false;
            app_log("GATE9_ENGINE_RESTART_REQUEST source=reload");
        }
        set_browser_status(state, "Reload");
        app_log("GATE5_RELOAD");
        g_webkit_web_view_reload_fn(g_webkit_view);
    } else {
        set_browser_status(state, "Reload unavailable");
        app_log("GATE5_RELOAD_UNAVAILABLE view=%p reload=%p",
                g_webkit_view, (void *)g_webkit_web_view_reload_fn);
    }
}

/* A normal reload begins the replacement Telegram document immediately while
 * the preceding page's IndexedDB requests are still unwinding. On this QNX
 * port that can leave the same account database open pending a second time.
 * Detach the old origin into a tiny white about:blank document, give WebKit a
 * bounded settle interval, then return to the exact Telegram URL. This keeps
 * cookies and IndexedDB files intact and remains a one-shot recovery per app
 * process; it is deliberately weaker and safer than terminating WebProcess. */
static bool browser_begin_telegram_cold_recovery(app_state_t *state)
{
    const char *url;

    if (!state || !g_webkit_view || !g_webkit_web_view_load_html_fn ||
            state->browser_telegram_recovery_pending) {
        return false;
    }

    url = state->browser_committed_url[0] ?
        state->browser_committed_url : "https://web.telegram.org/k/?noWorker=1";
    snprintf(state->browser_telegram_recovery_url,
            sizeof(state->browser_telegram_recovery_url), "%s", url);
    state->browser_telegram_recovery_pending = true;
    state->browser_telegram_recovery_due_ms =
        now_ms() + TELEGRAM_COLD_RECOVERY_SETTLE_MS;
    state->browser_telegram_retry_due_ms = 0;
    state->browser_telegram_retry_pending = false;
    state->browser_telegram_retry_pending_started_ms = 0;
    browser_prepare_navigation_cover("telegram-idb-settle", true);
    set_browser_status(state, "Resetting Telegram storage connection");
    app_log("GATE5_TELEGRAM_COLD_RECOVERY action=detach settle_ms=%d url=%s",
            TELEGRAM_COLD_RECOVERY_SETTLE_MS,
            BROWSER_LOG_URI(state->browser_telegram_recovery_url));
    g_webkit_web_view_load_html_fn(g_webkit_view,
            "<!doctype html><meta charset='utf-8'>"
            "<meta name='color-scheme' content='light'>"
            "<style>html,body{margin:0;width:100%;height:100%;background:#fff}</style>"
            "<title>Telegram recovery</title>",
            "about:blank");
    return true;
}

static void browser_start_telegram_soft_recovery(app_state_t *state,
        const char *reason)
{
    if (!browser_begin_telegram_cold_recovery(state)) {
        app_log("GATE5_TELEGRAM_COLD_RECOVERY action=fallback-reload reason=%s",
                reason ? reason : "detach-unavailable");
        browser_reload(state);
    }
}

static void browser_finish_telegram_cold_recovery(app_state_t *state)
{
    char url[BROWSER_URL_LEN];
    long long now;

    if (!state)
        return;
    now = now_ms();
    if (state->browser_telegram_cache_clear_pending &&
            state->browser_telegram_cache_clear_due_ms > 0 &&
            now >= state->browser_telegram_cache_clear_due_ms) {
        state->browser_telegram_cache_clear_pending = false;
        state->browser_telegram_cache_clear_due_ms = 0;
        app_log("GATE5_TELEGRAM_CACHE_CLEAR action=timeout generation=%u timeout_ms=%d fallback=soft-recovery",
                state->browser_telegram_cache_clear_generation,
                TELEGRAM_CACHE_CLEAR_TIMEOUT_MS);
        browser_start_telegram_soft_recovery(state,
                "cache-clear-timeout");
    }

    if (!state->browser_telegram_recovery_pending ||
            state->browser_telegram_recovery_due_ms <= 0 ||
            now < state->browser_telegram_recovery_due_ms) {
        return;
    }

    snprintf(url, sizeof(url), "%s",
            state->browser_telegram_recovery_url[0] ?
            state->browser_telegram_recovery_url :
            "https://web.telegram.org/k/?noWorker=1");
    state->browser_telegram_recovery_pending = false;
    state->browser_telegram_recovery_due_ms = 0;
    state->browser_telegram_recovery_url[0] = '\0';
    app_log("GATE5_TELEGRAM_COLD_RECOVERY action=return url=%s",
            BROWSER_LOG_URI(url));
    browser_load_url(state, url);
}

static void browser_telegram_cache_cleared_cb(void *source_object,
        void *result, void *user_data)
{
    app_state_t *state = &g_state;
    GError *error = NULL;
    unsigned generation = (unsigned)(uintptr_t)user_data;
    bool active;
    bool cleared = false;

    if (g_webkit_website_data_manager_clear_finish_fn) {
        cleared = g_webkit_website_data_manager_clear_finish_fn(
                source_object, result, &error) != 0;
    }
    active = state->browser_telegram_cache_clear_pending &&
        generation == state->browser_telegram_cache_clear_generation;
    if (active) {
        state->browser_telegram_cache_clear_pending = false;
        state->browser_telegram_cache_clear_due_ms = 0;
    }
    app_log("GATE5_TELEGRAM_CACHE_CLEAR action=finished generation=%u active=%d cleared=%d error_code=%d message=%s recovery=%s",
            generation, active ? 1 : 0, cleared ? 1 : 0,
            error ? error->code : 0,
            (error && error->message) ? error->message : "(null)",
            active ? "soft-recovery" : "none-stale");
    if (error)
        g_error_free(error);

    if (!active)
        return;
    if (generation != g_browser_navigation_generation ||
            !browser_url_is_telegram_web(state->browser_committed_url)) {
        app_log("GATE5_TELEGRAM_CACHE_CLEAR action=skip-recovery reason=navigation-changed generation=%u current=%u",
                generation, g_browser_navigation_generation);
        return;
    }
    browser_start_telegram_soft_recovery(state,
            cleared ? "http-dom-cache-cleared" : "http-dom-cache-clear-failed");
}

/* Telegram Web K can finish its top-level navigation while an authenticated
 * IndexedDB open is still stalled. Its own transaction watchdog then throws
 * from a temporal-dead-zone closure and leaves #page-chats hidden. Keep
 * recovery native-owned and bounded: two tiny readiness samples on the same
 * navigation, followed by at most one detach/settle/return per app process.
 * No database is opened, renamed, or deleted here. */
static bool browser_telegram_cold_retry_enabled(const char **source_path)
{
    char mode[24];
    const char *source = NULL;
    bool enabled = true;

    if (read_config_text(LOG_DIR "/telegram-cold-idb-retry.txt",
                "data/telegram-cold-idb-retry.txt",
                mode, sizeof(mode), &source)) {
        enabled = strcasecmp(mode, "off") != 0 && strcmp(mode, "0") != 0 &&
            strcasecmp(mode, "disabled") != 0;
    }
    if (source_path)
        *source_path = source ? source : "default-auto";
    return enabled;
}

static void browser_execute_telegram_stall_recovery(app_state_t *state,
        const char *reason)
{
    void *manager = NULL;

    if (!state || state->browser_telegram_retry_attempted)
        return;

    /* Arm the one-shot guard before starting a navigation. load_html() may
     * synchronously enter load-start and must never create a recovery loop. */
    state->browser_telegram_retry_attempted = true;
    state->browser_telegram_retry_due_ms = 0;
    state->browser_telegram_retry_pending = false;
    state->browser_telegram_retry_pending_started_ms = 0;
    app_log("GATE5_TELEGRAM_STALL_RECOVERY action=recover reason=%s generation=%u samples=%u fault_checks=%u stall_checks=%u worker_stall_checks=%u",
            reason ? reason : "unknown",
            state->browser_telegram_retry_generation,
            state->browser_telegram_retry_samples,
            state->browser_telegram_retry_fault_checks,
            state->browser_telegram_retry_stall_checks,
            state->browser_telegram_retry_worker_stall_checks);
    if (g_browser_ram_http_cache_active &&
            g_webkit_website_data_manager_clear_fn &&
            g_webkit_website_data_manager_clear_finish_fn) {
        if (g_webkit_network_session &&
                g_webkit_network_session_get_website_data_manager_fn) {
            manager = g_webkit_network_session_get_website_data_manager_fn(
                    g_webkit_network_session);
        } else if (g_webkit_context &&
                g_webkit_web_context_get_website_data_manager_fn) {
            manager = g_webkit_web_context_get_website_data_manager_fn(
                    g_webkit_context);
        }
    }
    if (manager) {
        state->browser_telegram_cache_clear_pending = true;
        state->browser_telegram_cache_clear_due_ms =
            now_ms() + TELEGRAM_CACHE_CLEAR_TIMEOUT_MS;
        state->browser_telegram_cache_clear_generation =
            g_browser_navigation_generation;
        app_log("GATE5_TELEGRAM_CACHE_CLEAR action=begin type=0x%x generation=%u timeout_ms=%d scope=ram-http+dom-cache durable_data=cookies+localStorage+IndexedDB-preserved",
                TELEGRAM_WEBSITE_DATA_CACHE_TYPES_API2,
                state->browser_telegram_cache_clear_generation,
                TELEGRAM_CACHE_CLEAR_TIMEOUT_MS);
        g_webkit_website_data_manager_clear_fn(manager,
                TELEGRAM_WEBSITE_DATA_CACHE_TYPES_API2, 0, NULL,
                browser_telegram_cache_cleared_cb,
                (void *)(uintptr_t)
                    state->browser_telegram_cache_clear_generation);
        return;
    }
    app_log("GATE5_TELEGRAM_CACHE_CLEAR action=skip reason=api-unavailable-or-ram-cache-inactive active=%d manager=%p clear=%p finish=%p fallback=soft-recovery",
            g_browser_ram_http_cache_active ? 1 : 0, manager,
            (void *)g_webkit_website_data_manager_clear_fn,
            (void *)g_webkit_website_data_manager_clear_finish_fn);
    browser_start_telegram_soft_recovery(state,
            "http-dom-cache-clear-unavailable");
}

static void browser_telegram_retry_finished_cb(void *source_object,
        void *result, void *user_data)
{
    app_state_t *state = &g_state;
    GError *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;
    unsigned generation = (unsigned)(uintptr_t)user_data;
    bool should_recover = false;
    const char *recovery_reason = NULL;

    if (state->browser_telegram_retry_generation == generation) {
        state->browser_telegram_retry_pending = false;
        state->browser_telegram_retry_pending_started_ms = 0;
    }

    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=adapter-unavailable generation=%u",
                generation);
        return;
    }

    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (javascript_result) {
        value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
        if (value)
            text = g_jsc_value_to_string_fn(value);
    }

    if (generation != g_browser_navigation_generation ||
            generation != state->browser_telegram_retry_generation ||
            !browser_url_is_telegram_web(state->browser_committed_url)) {
        app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=stale generation=%u current=%u",
                generation, g_browser_navigation_generation);
    } else if (!javascript_result || !text || !text[0]) {
        state->browser_telegram_retry_fault_checks = 0;
        state->browser_telegram_retry_worker_stall_checks = 0;
        state->browser_telegram_retry_stall_checks++;
        if (!state->browser_telegram_retry_attempted &&
                state->browser_telegram_retry_stall_checks >=
                    TELEGRAM_COLD_RETRY_STALL_SAMPLES) {
            should_recover = true;
            recovery_reason = "probe-failed-stall";
        } else if (state->browser_telegram_retry_samples <
                TELEGRAM_COLD_RETRY_MAX_SAMPLES) {
            state->browser_telegram_retry_due_ms =
                now_ms() + TELEGRAM_COLD_RETRY_MONITOR_MS;
        }
        app_log("GATE5_TELEGRAM_COLD_RETRY action=%s reason=probe-failed stall_checks=%u generation=%u error_code=%d message=%s",
                should_recover ? "recover" : "monitor",
                state->browser_telegram_retry_stall_checks,
                generation, error ? error->code : 0,
                (error && error->message) ? error->message : "(null)");
    } else if (strcmp(text, "fault") == 0 &&
            !state->browser_telegram_retry_attempted) {
        state->browser_telegram_retry_stall_checks = 0;
        state->browser_telegram_retry_worker_stall_checks = 0;
        state->browser_telegram_retry_fault_checks++;
        if (state->browser_telegram_retry_fault_checks < 2) {
            state->browser_telegram_retry_due_ms =
                now_ms() + TELEGRAM_COLD_RETRY_FAULT_SAMPLE_MS;
            app_log("GATE5_TELEGRAM_COLD_RETRY action=resample fault_checks=%u generation=%u",
                    state->browser_telegram_retry_fault_checks, generation);
        } else {
            should_recover = true;
            recovery_reason = "indexeddb-fault";
        }
    } else if ((strcmp(text, "worker-stall") == 0 ||
                strcmp(text, "worker-bootstrap-stall") == 0) &&
            !state->browser_telegram_retry_attempted) {
        state->browser_telegram_retry_fault_checks = 0;
        state->browser_telegram_retry_stall_checks = 0;
        state->browser_telegram_retry_worker_stall_checks++;
        if (state->browser_telegram_retry_worker_stall_checks <
                TELEGRAM_COLD_RETRY_WORKER_STALL_SAMPLES) {
            state->browser_telegram_retry_due_ms =
                now_ms() + TELEGRAM_COLD_RETRY_FAULT_SAMPLE_MS;
            app_log("GATE5_TELEGRAM_COLD_RETRY action=resample state=%s worker_stall_checks=%u generation=%u",
                    text, state->browser_telegram_retry_worker_stall_checks,
                    generation);
        } else {
            should_recover = true;
            recovery_reason = strcmp(text, "worker-bootstrap-stall") == 0 ?
                "worker-bootstrap-stall" : "worker-rpc-stall";
        }
    } else if ((strcmp(text, "ready-auth") == 0 ||
                strcmp(text, "ready-chat") == 0) &&
            state->browser_telegram_retry_samples <
                TELEGRAM_COLD_RETRY_MAX_SAMPLES) {
        state->browser_telegram_retry_fault_checks = 0;
        state->browser_telegram_retry_stall_checks = 0;
        state->browser_telegram_retry_worker_stall_checks = 0;
        state->browser_telegram_retry_due_ms =
            now_ms() + TELEGRAM_COLD_RETRY_HEALTHY_MONITOR_MS;
        app_log("GATE5_TELEGRAM_COLD_RETRY action=monitor state=%s samples=%u generation=%u",
                text, state->browser_telegram_retry_samples, generation);
    } else if ((strcmp(text, "wait") == 0 ||
                strcmp(text, "unknown") == 0) &&
            !state->browser_telegram_retry_attempted) {
        state->browser_telegram_retry_fault_checks = 0;
        state->browser_telegram_retry_worker_stall_checks = 0;
        state->browser_telegram_retry_stall_checks++;
        if (state->browser_telegram_retry_stall_checks >=
                TELEGRAM_COLD_RETRY_STALL_SAMPLES) {
            should_recover = true;
            recovery_reason = strcmp(text, "wait") == 0 ?
                "ui-wait-stall" : "ui-unknown-stall";
        } else if (state->browser_telegram_retry_samples <
                TELEGRAM_COLD_RETRY_MAX_SAMPLES) {
            state->browser_telegram_retry_due_ms =
                now_ms() + TELEGRAM_COLD_RETRY_MONITOR_MS;
            app_log("GATE5_TELEGRAM_COLD_RETRY action=monitor state=%s stall_checks=%u samples=%u generation=%u",
                    text, state->browser_telegram_retry_stall_checks,
                    state->browser_telegram_retry_samples, generation);
        }
    } else {
        app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=%s generation=%u",
                text, generation);
    }

    if (text && g_g_free_fn)
        g_g_free_fn(text);
    if (javascript_result && g_webkit_javascript_result_unref_fn)
        g_webkit_javascript_result_unref_fn(javascript_result);
    if (error)
        g_error_free(error);

    if (should_recover)
        browser_execute_telegram_stall_recovery(state, recovery_reason);
}

static void browser_probe_telegram_cold_retry(app_state_t *state)
{
    static const char *probe_script =
        "(function(){try{"
        "function visible(n){if(!n)return false;var s=getComputedStyle(n),r=n.getBoundingClientRect();"
        "return s.display!=='none'&&s.visibility!=='hidden'&&r.width>0&&r.height>0;}"
        "function workerState(){var p=window.mtprotoMessagePort,a=p&&p.awaiting;"
        "if(!a)return '';var ids=Object.keys(a),n=0,oldest=0,b=0,boldest=0,now=Date.now();"
        "for(var i=0;i<ids.length;i++){var e=a[ids[i]]||{},t=String(e.taskType||e.type||'');"
        "if(t==='manager'||/manager/i.test(t)){n++;var c=Number(e.createdAt||0);"
        "if(c>0)oldest=Math.max(oldest,now-c);}"
        "if(t==='isLocked'||t==='environment'||t==='setLogBufferEnabled'||t==='createProxyWorkerURLs'){"
        "b++;var bc=Number(e.createdAt||0);if(bc>0)boldest=Math.max(boldest,now-bc);}}"
        "if(b>=3&&boldest>=30000)return 'worker-bootstrap-stall';"
        "if(n>=8&&oldest>=60000)return 'worker-stall';return '';}"
        "var chats=document.getElementById('page-chats'),"
        "authFlow=document.getElementById('auth-flow-root'),authPages=document.getElementById('auth-pages');"
        "var worker=workerState();if(worker)return worker;"
        "if(visible(chats)){window.__bb10TelegramColdIdbFault=0;return 'ready-chat';}"
        "if(visible(authFlow)||visible(authPages)){window.__bb10TelegramColdIdbFault=0;return 'ready-auth';}"
        "if(chats){var s=getComputedStyle(chats),r=chats.getBoundingClientRect();"
        "if(s.display==='none'||s.visibility==='hidden'||r.width<=0||r.height<=0)"
        "return window.__bb10TelegramColdIdbFault?'fault':'wait';}"
        "return 'unknown';}catch(e){return 'unknown';}})()";

    long long now;

    if (!state || !state->browser_ready ||
            state->browser_telegram_retry_attempted)
        return;

    now = now_ms();
    if (state->browser_telegram_retry_pending) {
        if (state->browser_telegram_retry_generation !=
                    g_browser_navigation_generation ||
                state->browser_load_in_progress ||
                !browser_url_is_telegram_web(
                    state->browser_committed_url)) {
            app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=pending-navigation-changed generation=%u current=%u",
                    state->browser_telegram_retry_generation,
                    g_browser_navigation_generation);
            state->browser_telegram_retry_pending = false;
            state->browser_telegram_retry_pending_started_ms = 0;
        } else if (!state->browser_navigator_active) {
            /* Time spent backgrounded or with the display off is not a page
             * main-thread timeout. Start a fresh foreground interval. */
            state->browser_telegram_retry_pending_started_ms = now;
        } else if (
                state->browser_telegram_retry_pending_started_ms > 0 &&
                now - state->browser_telegram_retry_pending_started_ms >=
                    TELEGRAM_COLD_RETRY_PROBE_TIMEOUT_MS) {
            app_log("GATE5_TELEGRAM_COLD_RETRY action=recover reason=probe-timeout pending_ms=%lld generation=%u",
                    now - state->browser_telegram_retry_pending_started_ms,
                    state->browser_telegram_retry_generation);
            browser_execute_telegram_stall_recovery(state, "probe-timeout");
        }
        return;
    }
    if (state->browser_telegram_retry_due_ms <= 0 ||
            now < state->browser_telegram_retry_due_ms)
        return;

    state->browser_telegram_retry_due_ms = 0;
    if (state->browser_load_in_progress ||
            state->browser_telegram_retry_generation !=
                g_browser_navigation_generation ||
            !browser_url_is_telegram_web(state->browser_committed_url)) {
        app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=navigation-changed generation=%u current=%u",
                state->browser_telegram_retry_generation,
                g_browser_navigation_generation);
        return;
    }
    if (!g_webkit_view || !g_webkit_web_view_run_javascript_fn) {
        app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=javascript-unavailable generation=%u",
                g_browser_navigation_generation);
        return;
    }
    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        app_log("GATE5_TELEGRAM_COLD_RETRY action=stop reason=adapter-unavailable generation=%u",
                g_browser_navigation_generation);
        return;
    }

    state->browser_telegram_retry_pending = true;
    state->browser_telegram_retry_pending_started_ms = now;
    state->browser_telegram_retry_samples++;
    app_log("GATE5_TELEGRAM_COLD_RETRY action=probe fault_checks=%u stall_checks=%u worker_stall_checks=%u samples=%u generation=%u",
            state->browser_telegram_retry_fault_checks,
            state->browser_telegram_retry_stall_checks,
            state->browser_telegram_retry_worker_stall_checks,
            state->browser_telegram_retry_samples,
            state->browser_telegram_retry_generation);
    g_webkit_web_view_run_javascript_fn(g_webkit_view,
            probe_script, NULL, browser_telegram_retry_finished_cb,
            (void *)(uintptr_t)state->browser_telegram_retry_generation);
}

static void slack_captcha_probe_log(const char *format, ...)
{
    va_list args;

    if (!g_slack_captcha_probe_log || !format)
        return;
    fprintf(g_slack_captcha_probe_log, "t_ms=%lld ", now_ms());
    va_start(args, format);
    vfprintf(g_slack_captcha_probe_log, format, args);
    va_end(args);
    fputc('\n', g_slack_captcha_probe_log);
    /* RAM-backed and low-rate; flush so remote collection can observe a
     * CAPTCHA attempt without turning the production diagnostics back on. */
    fflush(g_slack_captcha_probe_log);
}

static void browser_reset_slack_captcha_probe(app_state_t *state,
        const char *reason)
{
    if (!state)
        return;
    if (g_slack_captcha_probe_log) {
        slack_captcha_probe_log("event=STOP reason=%s samples=%u generation=%u",
                reason ? reason : "reset", state->browser_slack_probe_samples,
                state->browser_slack_probe_generation);
        fclose(g_slack_captcha_probe_log);
        g_slack_captcha_probe_log = NULL;
    }
    state->browser_slack_probe_due_ms = 0;
    state->browser_slack_probe_generation = 0;
    state->browser_slack_probe_samples = 0;
    state->browser_slack_probe_pending = false;
    state->browser_slack_probe_last_rearm_ms = 0;
}

static void browser_arm_slack_captcha_probe(app_state_t *state)
{
    const char *open_mode;

    browser_reset_slack_captcha_probe(state, "navigation-commit");
    if (!state || !g_slack_captcha_probe_enabled ||
            !browser_url_is_slack_web(state->browser_committed_url))
        return;

    open_mode = g_slack_captcha_probe_session_started ? "a" : "w";
    g_slack_captcha_probe_log = fopen(SLACK_CAPTCHA_PROBE_LOG_FILE, open_mode);
    if (!g_slack_captcha_probe_log) {
        app_log("GATE5_SLACK_CAPTCHA_PROBE action=disabled reason=ram-log-open errno=%d",
                errno);
        return;
    }
    g_slack_captcha_probe_session_started = true;
    state->browser_slack_probe_generation = g_browser_navigation_generation;
    state->browser_slack_probe_due_ms = now_ms() +
        SLACK_CAPTCHA_PROBE_FAST_INTERVAL_MS;
    slack_captcha_probe_log("event=START app=%s generation=%u source=%s log_mode=%s max_samples=%d privacy=no-token-no-body-no-email",
            APP_VERSION, state->browser_slack_probe_generation,
            g_slack_captcha_probe_source, open_mode,
            SLACK_CAPTCHA_PROBE_MAX_SAMPLES);
}

static void browser_rearm_slack_captcha_probe_on_input(app_state_t *state,
        const char *reason)
{
    long long now;
    unsigned previous_samples;
    bool restart_window;

    if (!state || !g_slack_captcha_probe_enabled ||
            !g_slack_captcha_probe_log ||
            state->browser_slack_probe_generation !=
                g_browser_navigation_generation ||
            !browser_url_is_slack_web(state->browser_committed_url))
        return;

    now = now_ms();
    if (state->browser_slack_probe_last_rearm_ms > 0 &&
            now - state->browser_slack_probe_last_rearm_ms <
                SLACK_CAPTCHA_PROBE_REARM_THROTTLE_MS)
        return;

    previous_samples = state->browser_slack_probe_samples;
    state->browser_slack_probe_last_rearm_ms = now;
    restart_window = state->browser_slack_probe_due_ms <= 0 &&
        !state->browser_slack_probe_pending;
    if (restart_window) {
        fclose(g_slack_captcha_probe_log);
        g_slack_captcha_probe_log = fopen(SLACK_CAPTCHA_PROBE_LOG_FILE, "a");
        if (!g_slack_captcha_probe_log) {
            state->browser_slack_probe_due_ms = 0;
            return;
        }
        state->browser_slack_probe_samples = 0;
        slack_captcha_probe_log("event=START app=%s generation=%u source=%s log_mode=a reason=input-rearm previous_samples=%u max_samples=%d privacy=no-token-no-body-no-email",
                APP_VERSION, state->browser_slack_probe_generation,
                g_slack_captcha_probe_source, previous_samples,
                SLACK_CAPTCHA_PROBE_MAX_SAMPLES);
    }
    if (!state->browser_slack_probe_pending &&
            (state->browser_slack_probe_due_ms <= 0 ||
             state->browser_slack_probe_due_ms >
                now + SLACK_CAPTCHA_PROBE_REARM_DELAY_MS))
        state->browser_slack_probe_due_ms = now +
            SLACK_CAPTCHA_PROBE_REARM_DELAY_MS;
    slack_captcha_probe_log("event=REARM reason=%s previous_samples=%u pending=%d restart=%d",
            reason ? reason : "input", previous_samples,
            state->browser_slack_probe_pending ? 1 : 0,
            restart_window ? 1 : 0);
}

static void browser_slack_captcha_probe_finished_cb(void *source_object,
        void *result, void *user_data)
{
    app_state_t *state = &g_state;
    GError *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;
    unsigned generation = (unsigned)(uintptr_t)user_data;
    bool current = generation == g_browser_navigation_generation &&
        generation == state->browser_slack_probe_generation &&
        browser_url_is_slack_web(state->browser_committed_url);

    if (generation == state->browser_slack_probe_generation)
        state->browser_slack_probe_pending = false;
    if (g_webkit_web_view_run_javascript_finish_fn)
        javascript_result = g_webkit_web_view_run_javascript_finish_fn(
                source_object, result, (void **)&error);
    if (javascript_result && g_webkit_javascript_result_get_js_value_fn &&
            g_jsc_value_to_string_fn) {
        value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
        if (value)
            text = g_jsc_value_to_string_fn(value);
    }

    if (current) {
        if (text && text[0]) {
            slack_captcha_probe_log("event=SAMPLE sample=%u data=%s",
                    state->browser_slack_probe_samples, text);
        } else {
            slack_captcha_probe_log("event=SAMPLE_FAIL sample=%u error_code=%d message=%s",
                    state->browser_slack_probe_samples,
                    error ? error->code : 0,
                    (error && error->message) ? error->message : "empty");
        }
        if (state->browser_slack_probe_samples <
                SLACK_CAPTCHA_PROBE_MAX_SAMPLES) {
            state->browser_slack_probe_due_ms = now_ms() +
                (state->browser_slack_probe_samples <
                    SLACK_CAPTCHA_PROBE_FAST_SAMPLES ?
                    SLACK_CAPTCHA_PROBE_FAST_INTERVAL_MS :
                    SLACK_CAPTCHA_PROBE_INTERVAL_MS);
        } else {
            slack_captcha_probe_log("event=COMPLETE reason=sample-limit samples=%u",
                    state->browser_slack_probe_samples);
            state->browser_slack_probe_due_ms = 0;
        }
    }

    if (text && g_g_free_fn)
        g_g_free_fn(text);
    if (javascript_result && g_webkit_javascript_result_unref_fn)
        g_webkit_javascript_result_unref_fn(javascript_result);
    if (error)
        g_error_free(error);
}

static void browser_probe_slack_captcha(app_state_t *state)
{
    static const char *probe_script =
        "(function(){try{return typeof window.__bb10SlackCaptchaProbeSnapshot==='function'?"
        "window.__bb10SlackCaptchaProbeSnapshot():'unavailable';}"
        "catch(e){return 'ERR:'+String(e&&e.message||e);}})()";

    if (!state || !g_slack_captcha_probe_enabled ||
            state->browser_slack_probe_pending ||
            state->browser_slack_probe_due_ms <= 0 ||
            now_ms() < state->browser_slack_probe_due_ms)
        return;
    state->browser_slack_probe_due_ms = 0;
    if (state->browser_slack_probe_generation !=
                g_browser_navigation_generation ||
            !browser_url_is_slack_web(state->browser_committed_url)) {
        browser_reset_slack_captcha_probe(state, "navigation-changed");
        return;
    }
    if (!g_webkit_view || !g_webkit_web_view_run_javascript_fn ||
            !g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        slack_captcha_probe_log("event=STOP reason=javascript-adapter-unavailable");
        state->browser_slack_probe_due_ms = 0;
        return;
    }

    state->browser_slack_probe_pending = true;
    state->browser_slack_probe_samples++;
    g_webkit_web_view_run_javascript_fn(g_webkit_view, probe_script, NULL,
            browser_slack_captcha_probe_finished_cb,
            (void *)(uintptr_t)state->browser_slack_probe_generation);
}

static void browser_go_back(app_state_t *state)
{
    browser_collapse_large_to_small(state, "back-loading");
    if (g_webkit_view && g_webkit_web_view_go_back_fn &&
            (!g_webkit_web_view_can_go_back_fn || g_webkit_web_view_can_go_back_fn(g_webkit_view))) {
        browser_prepare_navigation_cover("back", false);
        set_browser_status(state, "Back");
        app_log("GATE5_BACK");
        g_webkit_web_view_go_back_fn(g_webkit_view);
    } else {
        set_browser_status(state, "Back unavailable");
        app_log("GATE5_BACK_UNAVAILABLE view=%p back=%p can_back=%p",
                g_webkit_view,
                (void *)g_webkit_web_view_go_back_fn,
                (void *)g_webkit_web_view_can_go_back_fn);
    }
}

static void browser_go_forward(app_state_t *state)
{
    browser_collapse_large_to_small(state, "forward-loading");
    if (g_webkit_view && g_webkit_web_view_go_forward_fn &&
            (!g_webkit_web_view_can_go_forward_fn || g_webkit_web_view_can_go_forward_fn(g_webkit_view))) {
        browser_prepare_navigation_cover("forward", false);
        set_browser_status(state, "Forward");
        app_log("GATE5_FORWARD");
        g_webkit_web_view_go_forward_fn(g_webkit_view);
    } else {
        set_browser_status(state, "Forward unavailable");
        app_log("GATE5_FORWARD_UNAVAILABLE view=%p forward=%p can_forward=%p",
                g_webkit_view,
                (void *)g_webkit_web_view_go_forward_fn,
                (void *)g_webkit_web_view_can_go_forward_fn);
    }
}

static void browser_pump_briefly(const char *reason, unsigned loops)
{
    unsigned i;

    for (i = 0; i < loops; ++i) {
        pump_glib_main_context(reason, 2);
        usleep(10000);
    }
}

static void browser_show_native_home(app_state_t *state)
{
    char configured_start[BROWSER_URL_LEN];
    bool legacy_auto_remote;

    if (!state)
        return;
    browser_start_url(configured_start, sizeof(configured_start));
    legacy_auto_remote = browser_auto_remote_load_enabled();
    state->browser_home_visible = true;
    state->browser_home_search_editing = false;
    state->browser_home_pressed_slot = -1;
    state->browser_home_press_inside = false;
    state->browser_home_press_touch_id = -1;
    state->browser_home_query[0] = '\0';
    state->browser_home_query_cursor = 0;
    state->browser_top_tab_visible = false;
    state->browser_top_tab_reveal_px = 0;
    state->browser_top_tab_target_px = 0;
    state->browser_top_tab_animation_from_px = 0;
    state->browser_top_tab_animation_started_ms = 0;
    state->browser_top_tab_animation_last_frame_ms = 0;
    state->url_editing = false;
    state->browser_url_select_all = false;
    state->browser_url[0] = '\0';
    state->browser_committed_url[0] = '\0';
    snprintf(state->browser_title, sizeof(state->browser_title), "Home");
    state->browser_load_in_progress = false;
    state->browser_load_progress_pct = 0;
    state->browser_load_committed = false;
    g_loading_surface_ready = false;
    g_loading_cover_visible = true;
    g_loading_cover_retired = false;
    browser_reset_loading_cover_retire();
    browser_publish_scroll_metadata();
    /* The Site View was created at 720x720 already. Marking this UI state at
     * Gate5 enables the independent native address child during the first
     * navigation; it does not resize WebKit or start a compositor frame. */
    if (g_fullscreen_after_load_enabled)
        g_webview_fullscreen_active = true;
    browser_set_startup_progress(100, "native-home-ready");
    set_browser_status(state, "Home ready");
    g_native_overlay_dirty = true;
    app_log("GATE5_NATIVE_HOME visible=1 configured_start_ignored=%s auto_remote_ignored=%d layout=2x4 search=google",
            configured_start[0] ? configured_start : "(none)",
            legacy_auto_remote ? 1 : 0);
}

static void browser_start_gate5(app_state_t *state)
{
    char test_start_url[BROWSER_URL_LEN];

    if (!state->wpe_smoke_ok || !g_webkit_view || !g_webkit_web_view_load_uri_fn) {
        app_log("GATE5_NOT_READY wpe_ok=%d view=%p load_uri=%p",
                state->wpe_smoke_ok ? 1 : 0,
                g_webkit_view,
                (void *)g_webkit_web_view_load_uri_fn);
        return;
    }

    state->gate = PORT_GATE_PRODUCT;
    state->browser_ready = true;
    state->url_editing = false;
    state->browser_naver_fallback_attempted = false;
    state->browser_auto_safe_attempted = false;
    browser_load_config(state);
    state->browser_url[0] = '\0';
    state->browser_committed_url[0] = '\0';
    snprintf(state->browser_title, sizeof(state->browser_title), "Home");
    browser_apply_profile(state, 0);
    browser_apply_mobile_user_agent();
    /* b117: match the proven BB10Browser native-render plus 150% page-zoom
     * comparison profile. Keep the zoom independently file-overridable. */
    if (g_webkit_view && g_webkit_web_view_set_zoom_level_fn) {
        char zoom_buf[16];
        const char *zoom_source = NULL;
        int zoom_pct = 150;
        if (read_config_text(LOG_DIR "/zoom-level.txt", "data/zoom-level.txt",
                    zoom_buf, sizeof(zoom_buf), &zoom_source)) {
            char *zend = NULL;
            long zparsed = strtol(zoom_buf, &zend, 10);
            if (zend != zoom_buf && zparsed >= 50 && zparsed <= 300) {
                zoom_pct = (int)zparsed;
            }
        }
        if (zoom_pct != 100) {
            g_webkit_web_view_set_zoom_level_fn(g_webkit_view, (double)zoom_pct / 100.0);
        }
        g_browser_zoom_pct = zoom_pct;
        app_log("GATE5_ZOOM_LEVEL pct=%d", zoom_pct);
    }
    g_browser_dom_debug_enabled = browser_remote_dom_probe_enabled();
    set_browser_status(state, "Ready");
    app_log("GATE5_READY start=native-home profile=%dx%d cache_model=%d/%s",
            state->browser_view_width,
            state->browser_view_height,
            g_browser_cache_model,
            browser_cache_model_name(g_browser_cache_model));
    if (browser_test_auto_start_url_enabled()) {
        browser_start_url(test_start_url, sizeof(test_start_url));
        app_log("GATE5_TEST_AUTOSTART action=load url=%s",
                BROWSER_LOG_URI(test_start_url));
        browser_load_url(state, test_start_url);
        return;
    }
    browser_show_native_home(state);
}

static bool resolve_jsc_symbol(void *handle, const char *name, void **out, char *error, size_t error_size)
{
    void *symbol = NULL;
    const char *dl_error = NULL;

    dlerror();
    symbol = dlsym(handle, name);
    dl_error = dlerror();
    if (dl_error || !symbol) {
        snprintf(error, error_size, "missing symbol %s: %s", name, dl_error ? dl_error : "not found");
        return false;
    }

    *out = symbol;
    return true;
}

/* WPE API 2.0 removed the deprecated run_javascript/JavaScriptResult wrapper
 * but kept the same asynchronous GLib shape under evaluate_javascript, which
 * returns a JSCValue directly. Adapt that API to the existing app callbacks so
 * FCP, language, input and lightweight diagnostics work on both API lines. */
static void browser_evaluate_javascript_adapter(void *view, const char *script,
        void *cancellable, GAsyncReadyCallbackCompatFn callback, void *user_data)
{
    if (!g_webkit_web_view_evaluate_javascript_fn)
        return;
    g_webkit_web_view_evaluate_javascript_fn(view, script, -1,
            NULL, NULL, cancellable, callback, user_data);
}

static void *browser_evaluate_javascript_finish_adapter(void *view,
        void *result, void **error)
{
    if (!g_webkit_web_view_evaluate_javascript_finish_fn)
        return NULL;
    return g_webkit_web_view_evaluate_javascript_finish_fn(view, result, error);
}

static void *browser_evaluate_javascript_value_adapter(void *result)
{
    return result;
}

static void browser_evaluate_javascript_unref_adapter(void *result)
{
    if (result)
        g_object_unref(result);
}

static bool load_jsc_api(void *handle, jsc_api_t *api, char *error, size_t error_size)
{
    void *symbol = NULL;

    memset(api, 0, sizeof(*api));

#define LOAD_JSC_SYMBOL(field, fn_type, exported_name) \
    do { \
        if (!resolve_jsc_symbol(handle, exported_name, &symbol, error, error_size)) { \
            return false; \
        } \
        api->field = (fn_type)symbol; \
    } while (0)

    LOAD_JSC_SYMBOL(global_context_create, JSGlobalContextCreateFn, "JSGlobalContextCreate");
    LOAD_JSC_SYMBOL(global_context_release, JSGlobalContextReleaseFn, "JSGlobalContextRelease");
    LOAD_JSC_SYMBOL(string_create, JSStringCreateWithUTF8CStringFn, "JSStringCreateWithUTF8CString");
    LOAD_JSC_SYMBOL(string_get_utf8, JSStringGetUTF8CStringFn, "JSStringGetUTF8CString");
    LOAD_JSC_SYMBOL(string_release, JSStringReleaseFn, "JSStringRelease");
    LOAD_JSC_SYMBOL(evaluate_script, JSEvaluateScriptFn, "JSEvaluateScript");
    LOAD_JSC_SYMBOL(value_to_string_copy, JSValueToStringCopyFn, "JSValueToStringCopy");

#undef LOAD_JSC_SYMBOL

    return true;
}

static void copy_js_string(const jsc_api_t *api, JSStringRef string, char *buffer, size_t buffer_size)
{
    if (!string || buffer_size == 0) {
        return;
    }

    buffer[0] = '\0';
    api->string_get_utf8(string, buffer, buffer_size);
    buffer[buffer_size - 1] = '\0';
}

static void *bb10_wpe_view_backend_create(void *data, struct wpe_view_backend *backend)
{
    (void)backend;
    return data;
}

static void bb10_wpe_view_backend_destroy(void *data)
{
    (void)data;
}

static void bb10_wpe_view_backend_initialize(void *data)
{
    wpe_html_smoke_state_t *smoke = (wpe_html_smoke_state_t *)data;
    app_log("wpe html backend initialize data=%p fd=%d size=%ux%u",
            data,
            smoke ? smoke->renderer_fd : -1,
            smoke ? smoke->width : 0,
            smoke ? smoke->height : 0);
}

static int bb10_wpe_view_backend_get_renderer_host_fd(void *data)
{
    wpe_html_smoke_state_t *smoke = (wpe_html_smoke_state_t *)data;
    static unsigned int request_count;
    int fd = -1;

    if (g_wpe_renderer_host_create_client_fn) {
        request_count++;
        fd = g_wpe_renderer_host_create_client_fn();
        app_log("wpe html backend get_renderer_host_fd created fd=%d request=%u ownership=adopt ui_target=skipped",
                fd, request_count);
        /* WebKit wraps the returned descriptor in UnixFileDescriptor::Adopt,
         * transfers it to the WebProcess, and closes the UIProcess copy.  It
         * must therefore never be cached or returned again.  A later request
         * is a renderer reconnect and needs a fresh socketpair client. */
        if (smoke)
            smoke->renderer_fd = -1;
        /* b37: the client descriptor belongs to WebKit/WebProcess. Creating a
         * renderer backend and target with the same fd in the UIProcess made
         * a second 720x720 BB10Browser44-WPEView Screen child with no front
         * buffer, no draws and no updates. Navigator could re-stack that
         * empty child over the real WebProcess surface after cover exit,
         * producing the white-but-responsive page. Let WebProcess create the
         * only renderer target. */
        return fd;
    }

    app_log("wpe html backend get_renderer_host_fd unavailable request=%u",
            request_count + 1);
    return -1;
}

static struct wpe_view_backend_interface g_bb10_wpe_view_backend_interface = {
    bb10_wpe_view_backend_create,
    bb10_wpe_view_backend_destroy,
    bb10_wpe_view_backend_initialize,
    bb10_wpe_view_backend_get_renderer_host_fd,
    0,
    0,
    0,
    0
};

static void ensure_glib_iteration_symbol(void)
{
    char error[256];

    if (g_main_context_iteration_fn && g_g_free_fn) {
        return;
    }

    if (!g_glib_handle) {
        g_glib_handle = dlopen("libglib-2.0.so.0", RTLD_NOW | RTLD_GLOBAL);
        if (!g_glib_handle) {
            app_log("glib dlopen failed error=%s", dlerror());
            return;
        }
    }

    if (!g_main_context_iteration_fn) {
        if (!resolve_jsc_symbol(g_glib_handle, "g_main_context_iteration",
                    (void **)&g_main_context_iteration_fn, error, sizeof(error))) {
            app_log("glib symbol failed %s", error);
            return;
        }
        app_log("glib symbol ok g_main_context_iteration=%p", (void *)g_main_context_iteration_fn);
    }

    if (!g_g_free_fn) {
        if (resolve_jsc_symbol(g_glib_handle, "g_free",
                    (void **)&g_g_free_fn, error, sizeof(error))) {
            app_log("glib symbol ok g_free=%p", (void *)g_g_free_fn);
        } else {
            app_log("glib optional symbol missing %s", error);
        }
    }
}

static void browser_write_interaction_metric(const char *format, ...)
{
    char buffer[384];
    va_list args;
    int length;

    if (!g_interaction_metrics_enabled || g_interaction_metrics_fd < 0)
        return;
    va_start(args, format);
    length = vsnprintf(buffer, sizeof(buffer) - 2, format, args);
    va_end(args);
    if (length <= 0)
        return;
    if (length > (int)sizeof(buffer) - 2)
        length = (int)sizeof(buffer) - 2;
    buffer[length++] = '\n';
    (void)write(g_interaction_metrics_fd, buffer, (size_t)length);
}

static bool browser_interaction_priority_active(const app_state_t *state,
        long long now)
{
    if (!state)
        return false;
    return state->browser_touch_active ||
        state->browser_trackpad_scroll_active ||
        state->browser_scroll_kinetic_active ||
        (g_keyboard_interaction_enabled &&
         state->browser_keyboard_priority_until_ms > now) ||
        (state->browser_scroll_settle_until_ms > now);
}

static void browser_finish_interaction_metrics(app_state_t *state,
        const char *reason, long long now)
{
    if (!state || !state->browser_interaction_metrics_active)
        return;
    browser_write_interaction_metric(
        "APP_SUMMARY seq=%u kind=%d input_ms=%lld move_ms=%lld axis_ms=%lld dispatch_ms=%lld dispatch_return_ms=%lld end_ms=%lld input_to_move_ms=%lld input_to_axis_ms=%lld input_to_dispatch_ms=%lld input_to_dispatch_return_ms=%lld max_loop_gap_ms=%lld max_glib_ms=%lld max_glib_events=%u max_loop_work_ms=%lld gap33=%u gap50=%u gap100=%u loading=%d present_expected=%d reason=%s",
        state->browser_interaction_sequence,
        state->browser_interaction_kind,
        state->browser_interaction_input_down_ms,
        state->browser_interaction_first_move_ms,
        state->browser_interaction_axis_lock_ms,
        state->browser_interaction_first_dispatch_ms,
        state->browser_interaction_first_dispatch_return_ms,
        now,
        state->browser_interaction_first_move_ms > 0 ?
            state->browser_interaction_first_move_ms -
                state->browser_interaction_input_down_ms : -1,
        state->browser_interaction_axis_lock_ms > 0 ?
            state->browser_interaction_axis_lock_ms -
                state->browser_interaction_input_down_ms : -1,
        state->browser_interaction_first_dispatch_ms > 0 ?
            state->browser_interaction_first_dispatch_ms -
                state->browser_interaction_input_down_ms : -1,
        state->browser_interaction_first_dispatch_return_ms > 0 ?
            state->browser_interaction_first_dispatch_return_ms -
                state->browser_interaction_input_down_ms : -1,
        state->browser_interaction_max_loop_gap_ms,
        state->browser_interaction_max_glib_ms,
        state->browser_interaction_max_glib_events,
        state->browser_interaction_max_loop_work_ms,
        state->browser_interaction_gap_over_33ms,
        state->browser_interaction_gap_over_50ms,
        state->browser_interaction_gap_over_100ms,
        state->browser_load_in_progress ? 1 : 0,
        state->browser_interaction_present_expected ? 1 : 0,
        reason ? reason : "done");
    state->browser_interaction_metrics_active = false;
    state->browser_interaction_report_due_ms = 0;
}

static void browser_begin_interaction_metrics(app_state_t *state, int kind,
        long long input_ms)
{
    if (!state)
        return;
    /* Keep the release-off path genuinely inert. The previous implementation
     * skipped file writes but still updated every latency counter and loop-gap
     * statistic for every gesture. Interaction scheduling itself is tracked
     * separately by browser_interaction_priority_active(). */
    if (!g_interaction_metrics_enabled) {
        state->browser_interaction_metrics_active = false;
        return;
    }
    if (state->browser_interaction_metrics_active)
        browser_finish_interaction_metrics(state, "superseded", input_ms);
    state->browser_interaction_sequence++;
    if (!state->browser_interaction_sequence)
        state->browser_interaction_sequence = 1;
    state->browser_interaction_kind = kind;
    state->browser_interaction_metrics_active = true;
    state->browser_interaction_input_down_ms = input_ms;
    state->browser_interaction_first_move_ms = 0;
    state->browser_interaction_axis_lock_ms = 0;
    state->browser_interaction_first_dispatch_ms = 0;
    state->browser_interaction_first_dispatch_return_ms = 0;
    state->browser_interaction_present_expected = false;
    state->browser_interaction_report_due_ms = 0;
    state->browser_interaction_max_loop_gap_ms = 0;
    state->browser_interaction_max_glib_ms = 0;
    state->browser_interaction_max_loop_work_ms = 0;
    state->browser_interaction_max_glib_events = 0;
    state->browser_interaction_gap_over_33ms = 0;
    state->browser_interaction_gap_over_50ms = 0;
    state->browser_interaction_gap_over_100ms = 0;
    browser_write_interaction_metric(
        "APP_INPUT seq=%u kind=%d input_ms=%lld loading=%d",
        state->browser_interaction_sequence, kind, input_ms,
        state->browser_load_in_progress ? 1 : 0);
}

static void browser_mark_interaction_move(app_state_t *state, long long now)
{
    if (state && state->browser_interaction_metrics_active &&
            !state->browser_interaction_first_move_ms)
        state->browser_interaction_first_move_ms = now;
}

static void browser_mark_interaction_axis(app_state_t *state, long long now)
{
    if (state && state->browser_interaction_metrics_active &&
            !state->browser_interaction_axis_lock_ms)
        state->browser_interaction_axis_lock_ms = now;
}

static void browser_mark_interaction_dispatch(app_state_t *state, long long now)
{
    if (!state || !state->browser_interaction_metrics_active ||
            state->browser_interaction_first_dispatch_ms)
        return;
    state->browser_interaction_first_dispatch_ms = now;
    browser_write_interaction_metric(
        "APP_DISPATCH seq=%u kind=%d dispatch_ms=%lld input_to_dispatch_ms=%lld loading=%d present_expected=%d",
        state->browser_interaction_sequence,
        state->browser_interaction_kind,
        now,
        now - state->browser_interaction_input_down_ms,
        state->browser_load_in_progress ? 1 : 0,
        state->browser_interaction_present_expected ? 1 : 0);
}

static void browser_mark_interaction_dispatch_return(app_state_t *state,
        long long now)
{
    if (state && state->browser_interaction_metrics_active &&
            !state->browser_interaction_first_dispatch_return_ms)
        state->browser_interaction_first_dispatch_return_ms = now;
}

static void browser_observe_interaction_loop(app_state_t *state,
        long long loop_gap_ms, long long glib_ms, unsigned glib_events,
        long long loop_work_ms)
{
    if (!state || !state->browser_interaction_metrics_active)
        return;
    if (loop_gap_ms > state->browser_interaction_max_loop_gap_ms)
        state->browser_interaction_max_loop_gap_ms = loop_gap_ms;
    if (glib_ms > state->browser_interaction_max_glib_ms)
        state->browser_interaction_max_glib_ms = glib_ms;
    if (glib_events > state->browser_interaction_max_glib_events)
        state->browser_interaction_max_glib_events = glib_events;
    if (loop_work_ms > state->browser_interaction_max_loop_work_ms)
        state->browser_interaction_max_loop_work_ms = loop_work_ms;
    if (loop_gap_ms > 33)
        state->browser_interaction_gap_over_33ms++;
    if (loop_gap_ms > 50)
        state->browser_interaction_gap_over_50ms++;
    if (loop_gap_ms > 100)
        state->browser_interaction_gap_over_100ms++;
}

static void browser_finish_interaction_metrics_if_due(app_state_t *state,
        long long now)
{
    if (state && state->browser_interaction_metrics_active &&
            state->browser_interaction_report_due_ms > 0 &&
            now >= state->browser_interaction_report_due_ms)
        browser_finish_interaction_metrics(state, "settled", now);
}

static void pump_glib_main_context(const char *reason, unsigned passes)
{
    static long long last_activity_log_ms;
    static unsigned summary_calls;
    static unsigned long long summary_events;
    static unsigned summary_capped;
    static bool budget_initialized;
    static int normal_budget_ms = BROWSER_MAIN_LOOP_GLIB_BUDGET_DEFAULT_MS;
    long long pump_started_ms = now_ms();
    bool main_loop_pump = reason && !strcmp(reason, "main-loop");
    bool shutdown_pump = reason && !strncmp(reason, "pgo-", 4);
    bool time_limited_pump = main_loop_pump || shutdown_pump;
    bool interaction_limited = g_interaction_scheduling_enabled &&
        main_loop_pump &&
        browser_interaction_priority_active(&g_state, pump_started_ms);
    int time_budget_ms;
    unsigned event_budget = interaction_limited ? 8 : passes * 64;
    unsigned i;
    unsigned pumped = 0;
    bool capped = false;

    if (!g_main_context_iteration_fn) {
        return;
    }

    if (!budget_initialized) {
        char budget_buf[24];
        const char *budget_source = NULL;
        budget_initialized = true;
        if (read_config_text(LOG_DIR "/main-loop-glib-budget-ms.txt",
                    "data/main-loop-glib-budget-ms.txt", budget_buf,
                    sizeof(budget_buf), &budget_source)) {
            char *end = NULL;
            long parsed = strtol(budget_buf, &end, 10);
            if (end != budget_buf && *end == '\0' && parsed >= 3 &&
                    parsed <= 12)
                normal_budget_ms = (int)parsed;
        }
        app_log("GATE9_MAIN_LOOP_GLIB_BUDGET normal_ms=%d interaction_ms=2 source=%s",
                normal_budget_ms,
                budget_source ? budget_source : "default-6");
    }
    time_budget_ms = interaction_limited ? 2 : normal_budget_ms;
    if (main_loop_pump)
        g_glib_main_loop_backlog = false;

    for (i = 0; i < passes; i++) {
        unsigned guard = 0;
        while (pumped < event_budget && g_main_context_iteration_fn(NULL, 0)) {
            pumped++;
            guard++;
            if (time_limited_pump &&
                    now_ms() - pump_started_ms >= time_budget_ms)
                capped = true;
            if (guard >= 64 || capped) {
                break;
            }
        }
        if (pumped >= event_budget)
            capped = true;
        if (pumped >= event_budget || capped)
            break;
    }

    /* A capped slice may still have pending GLib work. Avoid the ordinary
     * 16ms BPS wait on the next pass: poll input with zero timeout, then
     * resume another bounded slice. This retains loading throughput while
     * placing a finite upper bound on first-input queueing. */
    if (main_loop_pump && capped)
        g_glib_main_loop_backlog = true;

    g_last_glib_pump_duration_ms = now_ms() - pump_started_ms;
    g_last_glib_pump_events = pumped;

    if (pumped > 0 && !interaction_limited) {
        long long now = now_ms();
        summary_calls++;
        summary_events += pumped;
        if (capped)
            summary_capped++;
        if (last_activity_log_ms <= 0 ||
                now - last_activity_log_ms >= GLIB_ACTIVITY_LOG_INTERVAL_MS) {
            app_log("glib main context activity reason=%s calls=%u events=%llu capped=%u budget_ms=%d",
                    reason ? reason : "unknown", summary_calls, summary_events,
                    summary_capped,
                    time_limited_pump ? time_budget_ms : 0);
            last_activity_log_ms = now;
            summary_calls = 0;
            summary_events = 0;
            summary_capped = 0;
        }
    }
}

static bool browser_refresh_title(app_state_t *state)
{
    const char *title = NULL;
    char displayed_title[BROWSER_TITLE_LEN];
    static long long last_poll_ms;
    long long now = now_ms();

    if (!state || !g_webkit_view || !g_webkit_web_view_get_title_fn) {
        return false;
    }
    if (last_poll_ms > 0 && now - last_poll_ms < 250)
        return false;
    last_poll_ms = now;

    title = g_webkit_web_view_get_title_fn(g_webkit_view);
    if (!title || !title[0]) {
        return false;
    }
    snprintf(displayed_title, sizeof(displayed_title), "%s", title);
    if (strcmp(displayed_title, state->browser_title) == 0)
        return false;

    snprintf(state->browser_title, sizeof(state->browser_title), "%s", displayed_title);
    app_log("GATE5_TITLE_CHANGED title_length=%zu",
            strlen(state->browser_title));
    return true;
}

static void browser_escape_javascript_string(const char *input,
        char *output, size_t output_size)
{
    size_t in_offset = 0;
    size_t out_offset = 0;

    if (!output || output_size == 0)
        return;
    output[0] = '\0';
    if (!input)
        return;
    while (input[in_offset] && out_offset + 1 < output_size) {
        unsigned char ch = (unsigned char)input[in_offset++];
        if (ch == '\\' || ch == '\'') {
            if (out_offset + 2 >= output_size)
                break;
            output[out_offset++] = '\\';
            output[out_offset++] = (char)ch;
        } else if (ch < 0x20) {
            int written;
            if (out_offset + 6 >= output_size)
                break;
            written = snprintf(output + out_offset, output_size - out_offset,
                    "\\u%04x", (unsigned int)ch);
            if (written <= 0 || (size_t)written >= output_size - out_offset)
                break;
            out_offset += (size_t)written;
        } else {
            output[out_offset++] = (char)ch;
        }
    }
    output[out_offset] = '\0';
}

static void browser_chrome_sync(void)
{
    char escaped_url[BROWSER_URL_LEN * 2];
    char script[BROWSER_URL_LEN * 2 + 160];
    const char *url;
    int progress;

    if (!g_chrome_view_active || !g_chrome_view_ready ||
            !g_chrome_webkit_view || !g_webkit_web_view_run_javascript_fn)
        return;
    url = g_state.browser_committed_url[0] ?
        g_state.browser_committed_url : BROWSER_DEFAULT_URL;
    progress = g_state.browser_load_progress_pct;
    if (progress < 0)
        progress = 0;
    if (progress > 100)
        progress = 100;
    browser_escape_javascript_string(url, escaped_url, sizeof(escaped_url));
    snprintf(script, sizeof(script),
            "window.__bb10Chrome&&window.__bb10Chrome.setState('%s',%d,%s)",
            escaped_url, progress,
            g_state.browser_load_in_progress ? "true" : "false");
    g_webkit_web_view_run_javascript_fn(g_chrome_webkit_view,
            script, NULL, NULL, NULL);
    if (!g_chrome_toolbar_visible && g_chrome_screen_window)
        browser_restore_chrome_window("progress-sync");
}

static bool browser_refresh_uri(app_state_t *state, void *view)
{
    const char *uri;
    char log_uri[BROWSER_URL_LEN];
    bool old_internal_scroll_app;
    bool new_internal_scroll_app;

    if (!state || !view || !g_webkit_web_view_get_uri_fn)
        return false;
    uri = g_webkit_web_view_get_uri_fn(view);
    if (!uri || !uri[0] || strcmp(uri, state->browser_committed_url) == 0)
        return false;
    if (browser_uri_scheme_is(uri, "slack")) {
        app_log("GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack source=uri-notify");
        return false;
    }

    old_internal_scroll_app = browser_url_uses_internal_scroll_web_app(
            state->browser_committed_url);
    snprintf(state->browser_committed_url, sizeof(state->browser_committed_url),
            "%s", uri);
    new_internal_scroll_app = browser_url_uses_internal_scroll_web_app(uri);
    if (!state->url_editing) {
        snprintf(state->browser_url, sizeof(state->browser_url), "%s", uri);
    }
    /* Redirects and history changes can bypass the shell's explicit URL-load
     * path. Re-apply the host policy as soon as WebKit exposes the URI; the
     * navigation-policy callback normally applies it even earlier. */
    browser_apply_indexeddb_policy_for_url(uri, "uri-changed", true);
    browser_apply_user_agent_policy_for_url(uri, "uri-changed");
    if (old_internal_scroll_app != new_internal_scroll_app) {
        state->browser_webview_destination_dirty = true;
        browser_sync_webview_destination(state, true,
                "uri-internal-scroll-policy");
    }
    if (new_internal_scroll_app)
        browser_reset_internal_webapp_scrollbar(uri, "uri-changed");
    g_native_overlay_dirty = true;
    browser_uri_for_log(state->browser_committed_url,
            log_uri, sizeof(log_uri));
    app_log("GATE5_URI_CHANGED uri=%s editing=%d internal_scroll_app=%d site_y=%d",
            log_uri, state->url_editing ? 1 : 0,
            new_internal_scroll_app ? 1 : 0,
            state->browser_webview_destination_y);
    browser_chrome_sync();
    return true;
}

static void webkit_uri_changed_cb(void *view, void *parameter, void *user_data)
{
    (void)parameter;
    (void)user_data;
    if (view == g_webkit_view)
        browser_refresh_uri(&g_state, view);
}

/* b94: WebKit's estimated progress is cheap to read but can change for every
 * resource. Quantize it to 5% and poll at 200ms so the native toolbar remains
 * informative without re-swapping the full Screen overlay continuously. */
static void browser_refresh_load_progress(app_state_t *state)
{
    long long now;
    int progress;

    if (!state || !state->browser_ready || !state->browser_load_in_progress) {
        return;
    }
    now = now_ms();
    if (state->browser_last_progress_refresh_ms > 0 &&
            now - state->browser_last_progress_refresh_ms < 200) {
        return;
    }
    state->browser_last_progress_refresh_ms = now;

    progress = state->browser_load_progress_pct;
    if (g_webkit_view && g_webkit_web_view_get_estimated_load_progress_fn) {
        double estimate = g_webkit_web_view_get_estimated_load_progress_fn(g_webkit_view);
        if (estimate < 0.0) estimate = 0.0;
        if (estimate > 1.0) estimate = 1.0;
        progress = (int)(estimate * 100.0 + 0.5);
    }
    if (progress < 5) progress = 5;
    if (progress > 95) progress = 95;
    progress = ((progress + 2) / 5) * 5;

    if (progress != state->browser_load_progress_pct) {
        state->browser_load_progress_pct = progress;
        g_native_overlay_dirty = true;
        app_log("GATE5_LOAD_PROGRESS pct=%d source=%s",
                progress,
                g_webkit_web_view_get_estimated_load_progress_fn ? "webkit" : "event-fallback");
        browser_chrome_sync();
    }
}

static void browser_dom_probe_finished_cb(void *source_object, void *result, void *user_data)
{
    const char *reason = (const char *)user_data;
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;

    g_browser_dom_probe_pending = false;
    if (!reason) {
        reason = "unknown";
    }

    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        app_log("GATE6_DOM_DIAG_UNAVAILABLE reason=%s finish=%p get_value=%p to_string=%p",
                reason,
                (void *)g_webkit_web_view_run_javascript_finish_fn,
                (void *)g_webkit_javascript_result_get_js_value_fn,
                (void *)g_jsc_value_to_string_fn);
        return;
    }

    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        app_log("GATE6_DOM_DIAG_FAIL reason=%s error_domain=%u error_code=%d message=%s",
                reason,
                error ? error->domain : 0,
                error ? error->code : 0,
                (error && error->message) ? error->message : "(null)");
        return;
    }

    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value) {
        text = g_jsc_value_to_string_fn(value);
    }

    app_log("GATE6_DOM_DIAG_OK reason=%s value=%s",
            reason,
            text && text[0] ? text : "(empty)");

    if (text && g_g_free_fn) {
        g_g_free_fn(text);
    }
    if (g_webkit_javascript_result_unref_fn) {
        g_webkit_javascript_result_unref_fn(javascript_result);
    }
}

static void browser_language_probe_finished_cb(void *source_object, void *result,
        void *user_data)
{
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;

    (void)user_data;
    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        return;
    }
    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        app_log("GATE5_LANGUAGE_PROBE_FAIL message=%s",
                (error && error->message) ? error->message : "(null)");
        return;
    }
    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value) {
        text = g_jsc_value_to_string_fn(value);
    }
    app_log("GATE5_LANGUAGE_PROBE requested=%s actual=%s",
            g_browser_language, text && text[0] ? text : "(empty)");
    if (text && g_g_free_fn) {
        g_g_free_fn(text);
    }
    if (g_webkit_javascript_result_unref_fn) {
        g_webkit_javascript_result_unref_fn(javascript_result);
    }
}

static void browser_probe_language(void)
{
    static const char *language_js =
        "(function(){try{return String(navigator.language||'')+'|'+"
        "Array.prototype.join.call(navigator.languages||[],',');}"
        "catch(e){return 'ERR:'+String(e&&e.message||e);}})()";

    if (!g_app_diagnostics_enabled || !g_webkit_view ||
            !g_webkit_web_view_run_javascript_fn) {
        return;
    }
    g_webkit_web_view_run_javascript_fn(g_webkit_view, language_js, NULL,
            browser_language_probe_finished_cb, NULL);
}

static void browser_login_probe_finished_cb(void *source_object, void *result,
        void *user_data)
{
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;

    (void)user_data;
    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn)
        return;
    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        app_log("GATE5_LOGIN_DIAG_FAIL message=%s",
                (error && error->message) ? error->message : "(null)");
        return;
    }
    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value)
        text = g_jsc_value_to_string_fn(value);
    if (text && strncmp(text, "SKIP:", 5) != 0)
        app_log("GATE5_LOGIN_DIAG %s", text);
    if (text && g_g_free_fn)
        g_g_free_fn(text);
    if (g_webkit_javascript_result_unref_fn)
        g_webkit_javascript_result_unref_fn(javascript_result);
}

/* Authentication diagnostics deliberately never read or log credentials.
 * They report only the current host, whether a password field is present,
 * its character count, cookie capability and a short visible error message
 * with email/token-like strings removed. */
static void browser_probe_login_state(void)
{
    static const char *login_js =
        "(function(){try{var h=String(location.hostname||'');"
        "if(!/(^|\\.)nid\\.naver\\.com$/i.test(h))return 'SKIP:'+h;"
        "var p=document.querySelector(\"input[type='password']\"),n=p?String(p.value||'').length:-1;"
        "var q=document.querySelectorAll(\"[role='alert'],.error_message,.login_error,#error_message,#err_common\");"
        "var e='';for(var i=0;i<q.length;i++){var s=String(q[i].innerText||q[i].textContent||'').trim();"
        "if(s&&q[i].offsetParent!==null){e=s;break;}}"
        "e=e.slice(0,180).replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+/ig,'[redacted]')"
        ".replace(/[A-Za-z0-9_-]{12,}/g,'[redacted]');"
        "return JSON.stringify({host:h,passwordField:!!p,passwordLength:n,cookieEnabled:!!navigator.cookieEnabled,error:e});"
        "}catch(x){return 'ERR:'+String(x&&x.message||x);}})()";

    if (!g_app_diagnostics_enabled || !g_webkit_view ||
            !g_webkit_web_view_run_javascript_fn)
        return;
    g_webkit_web_view_run_javascript_fn(g_webkit_view, login_js, NULL,
            browser_login_probe_finished_cb, NULL);
}

/* Debug diagnostics remain available, but they must never begin close to a
 * user gesture. A DOM serialization or resource-timing query already running
 * inside WebProcess cannot be preempted by the native event loop, so starting
 * it immediately after a gesture caused multi-second scroll stalls. */
static bool browser_diagnostics_interaction_idle(const app_state_t *state,
        long long required_idle_ms)
{
    long long now;
    long long latest;

    if (!state)
        return false;
    now = now_ms();
    if (browser_interaction_priority_active(state, now))
        return false;
    latest = state->browser_last_touch_ms;
    if (state->browser_last_keyboard_ms > latest)
        latest = state->browser_last_keyboard_ms;
    if (state->browser_trackpad_last_motion_ms > latest)
        latest = state->browser_trackpad_last_motion_ms;
    if (state->browser_scroll_last_dispatch_ms > latest)
        latest = state->browser_scroll_last_dispatch_ms;
    if (state->browser_horizontal_last_dispatch_ms > latest)
        latest = state->browser_horizontal_last_dispatch_ms;
    return latest <= 0 || now - latest >= required_idle_ms;
}

/* b76: log the page's own network waterfall. gapMs = time with NO request
 * in flight inside the resource span (CPU/scheduler-bound time); span ~=
 * netBusy means network-bound. top = slowest resources, s=start d=duration
 * w=wait(TTFB). This turns the "where do the seconds go" argument into
 * numbers. */
static void browser_waterfall_finished_cb(void *source_object, void *result, void *user_data)
{
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;

    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        return;
    }
    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        app_log("GATE6_WATERFALL_FAIL reason=%s message=%s",
                user_data ? (const char *)user_data : "?",
                (error && error->message) ? error->message : "(null)");
        return;
    }
    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value) {
        text = g_jsc_value_to_string_fn(value);
    }
    app_log("GATE6_WATERFALL reason=%s %s",
            user_data ? (const char *)user_data : "?",
            text && text[0] ? text : "(empty)");
    if (text && g_g_free_fn) {
        g_g_free_fn(text);
    }
    if (g_webkit_javascript_result_unref_fn) {
        g_webkit_javascript_result_unref_fn(javascript_result);
    }
}

/* b76: lightweight resource timing is independent of the expensive DOM dump.
 * It runs once at load-finished and never serializes body text or outerHTML. */
static void browser_probe_waterfall(const char *reason)
{
    static const char *waterfall_js =
        "(function(){try{var es=performance.getEntriesByType('resource');"
        "var sorted=es.slice().sort(function(a,b){return (b.responseEnd-b.startTime)-(a.responseEnd-a.startTime);});"
        "var top=sorted.slice(0,8).map(function(e){var n=e.name.replace(/^https?:\\/\\//,'').slice(0,44);"
        "return n+'|s'+Math.round(e.startTime)+'|d'+Math.round(e.responseEnd-e.startTime)+"
        "'|w'+Math.round((e.responseStart||e.startTime)-e.startTime);});"
        "var byS=es.slice().sort(function(a,b){return a.startTime-b.startTime;});"
        "var gaps=0,lastEnd=0,transfer=0;"
        "byS.forEach(function(e){if(e.startTime>lastEnd)gaps+=e.startTime-lastEnd;"
        "if(e.responseEnd>lastEnd)lastEnd=e.responseEnd;transfer+=(e.transferSize||0);});"
        "var t=performance.timing;var nav=t.navigationStart||0;"
        "var paints=performance.getEntriesByType('paint');var fp=-1,fcp=-1;"
        "var bp=window.__bb10Perf||{};"
        "paints.forEach(function(e){if(e.name==='first-paint')fp=Math.round(e.startTime);"
        "if(e.name==='first-contentful-paint')fcp=Math.round(e.startTime);});"
        "return JSON.stringify({count:es.length,spanMs:Math.round(lastEnd),gapMs:Math.round(gaps),"
        "netBusyMs:Math.round(lastEnd-gaps),transferKB:Math.round(transfer/1024),"
        "domContentMs:t.domContentLoadedEventEnd>0?t.domContentLoadedEventEnd-nav:-1,"
        "loadEventMs:t.loadEventEnd>0?t.loadEventEnd-nav:-1,firstPaintMs:fp,firstContentfulPaintMs:fcp,"
        "eventLoopWindowMs:Math.round((bp.lastMs||0)-(bp.startMs||0)),eventLoopSamples:bp.samples||0,"
        "eventLoopDelayed:bp.delayed||0,eventLoopDelayMs:Math.round(bp.delayMs||0),"
        "eventLoopMaxDelayMs:Math.round(bp.maxDelayMs||0),eventLoopDone:bp.done||0,top:top});}"
        "catch(err){return 'ERR:'+String(err&&err.message||err);}})()";

    if (!g_app_diagnostics_enabled || !g_webkit_view ||
            !g_webkit_web_view_run_javascript_fn) {
        app_log("GATE6_WATERFALL_UNAVAILABLE reason=%s", reason ? reason : "?");
        return;
    }
    app_log("GATE6_WATERFALL_START reason=%s", reason ? reason : "?");
    g_webkit_web_view_run_javascript_fn(g_webkit_view,
            waterfall_js,
            NULL,
            browser_waterfall_finished_cb,
            (void *)(reason ? reason : "unknown"));
}

static void browser_probe_performance_followup(app_state_t *state)
{
    if (!g_app_diagnostics_enabled) {
        if (state) {
            state->browser_perf_followup_due_ms = 0;
        }
        return;
    }
    if (!state || state->browser_perf_followup_due_ms <= 0 ||
            state->browser_load_in_progress ||
            now_ms() < state->browser_perf_followup_due_ms)
        return;
    if (!browser_diagnostics_interaction_idle(state, 2000))
        return;
    state->browser_perf_followup_due_ms = 0;
    browser_probe_language();
    browser_probe_login_state();
    browser_probe_waterfall("post-load-10s");
}

static void browser_loading_paint_finished_cb(void *source_object, void *result, void *user_data)
{
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;
    long fcp_ms = 0;
    unsigned int generation = (unsigned int)(uintptr_t)user_data;

    if (generation == g_loading_cover_generation) {
        g_loading_paint_probe_pending = false;
    }
    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        return;
    }

    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        return;
    }
    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value) {
        text = g_jsc_value_to_string_fn(value);
    }
    if (text && text[0]) {
        char *end = NULL;
        fcp_ms = strtol(text, &end, 10);
        if (end == text) {
            fcp_ms = 0;
        }
    }

    if (generation == g_loading_cover_generation &&
            fcp_ms > 0 && g_loading_cover_visible) {
        browser_request_loading_cover_retire(
                fcp_ms == 1 ? "document-visual-ready" : "fcp",
                fcp_ms);
    }
    if (text && g_g_free_fn) {
        g_g_free_fn(text);
    }
    if (g_webkit_javascript_result_unref_fn) {
        g_webkit_javascript_result_unref_fn(javascript_result);
    }
}

/* Polling is intentionally silent and bounded by a config knob. The callback logs only
 * the one transition that removes the cover, so it cannot create an I/O
 * storm while the page is busy. */
static void browser_probe_loading_paint(app_state_t *state)
{
    static const char *paint_js =
        "(function(){try{var p=performance.getEntriesByType('paint');"
        "for(var i=0;i<p.length;i++){if(p[i].name==='first-contentful-paint')"
        "return String(Math.max(1,Math.round(p[i].startTime)));}"
        /* This WPE/QNX port often exposes no Paint Timing entries.  The
         * document-start bootstrap marks itself ready only after it has seen
         * page-owned visual content and two animation frames have passed. */
        "var w=window.__bb10ProgressiveWhite;"
        "return w&&w.ready?'1':'0';}catch(e){return '0';}})()";
    long long now;

    if (!state || !g_loading_cover_visible ||
            g_loading_cover_retire_pending || !state->browser_ready ||
            !state->browser_load_committed ||
            !g_webkit_view || !g_webkit_web_view_run_javascript_fn) {
        return;
    }
    now = now_ms();
    /* This bounded first-paint check is independent of diagnostics. It stops
     * permanently as soon as the startup/recovery cover is retired.  Do not
     * expose an explicit surface_ready=0 merely because twenty seconds have
     * elapsed: the document bootstrap has its own white-root fallback and
     * load-finished remains the native terminal fallback. */
    if (!g_loading_cover_fcp_enabled) {
        return;
    }
    if (g_loading_paint_probe_pending) {
        return;
    }
    if (g_loading_paint_last_probe_ms > 0 &&
            now - g_loading_paint_last_probe_ms < g_loading_paint_probe_interval_ms) {
        return;
    }
    g_loading_paint_last_probe_ms = now;
    g_loading_paint_probe_pending = true;
    g_webkit_web_view_run_javascript_fn(g_webkit_view,
            paint_js, NULL, browser_loading_paint_finished_cb,
            (void *)(uintptr_t)g_loading_cover_generation);
}

/* b52: save the full JS-rendered DOM to a file so it can be pulled to a PC
 * and opened — direct proof of what the engine actually built. */
static void browser_dom_dump_finished_cb(void *source_object, void *result, void *user_data)
{
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;

    (void)user_data;
    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        return;
    }

    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        app_log("GATE6_DOM_DUMP_FAIL error_code=%d message=%s",
                error ? error->code : 0,
                (error && error->message) ? error->message : "(null)");
        return;
    }

    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value) {
        text = g_jsc_value_to_string_fn(value);
    }

    if (text && text[0]) {
        FILE *dump = fopen("data/logs/dom-dump.html", "w");
        if (dump) {
            size_t len = strlen(text);
            size_t written = fwrite(text, 1, len, dump);
            fclose(dump);
            app_log("GATE6_DOM_DUMP_SAVED path=data/logs/dom-dump.html bytes=%zu of %zu",
                    written, len);
        } else {
            app_log("GATE6_DOM_DUMP_FAIL fopen errno=%d", errno);
        }
    } else {
        app_log("GATE6_DOM_DUMP_FAIL reason=empty-html");
    }

    if (text && g_g_free_fn) {
        g_g_free_fn(text);
    }
    if (g_webkit_javascript_result_unref_fn) {
        g_webkit_javascript_result_unref_fn(javascript_result);
    }
}

static void browser_probe_dom(const char *reason)
{
    static const char *script =
        "(function(){"
        "var body=document.body;"
        "var text=body?(body.innerText||body.textContent||''):'';"
        "var normalized=text.replace(/\\s+/g,' ').trim();"
        "var html=document.documentElement?document.documentElement.outerHTML:'';"
        "var preview=normalized.slice(0,160);"
        "var htmlPreview=html.replace(/\\s+/g,' ').slice(0,900);"
        "function visible(n){try{var s=getComputedStyle(n),r=n.getBoundingClientRect();return s.display!=='none'&&s.visibility!=='hidden'&&r.width>0&&r.height>0;}catch(e){return false;}}"
        "var authFlow=document.getElementById('auth-flow-root'),authPages=document.getElementById('auth-pages');"
        "var authNodes=document.querySelectorAll('#auth-flow-root,#auth-pages,.auth-pages canvas,.auth-page canvas,[class*=qr-code],[class*=qr-container],[class*=phone-input],.input-field-input,[contenteditable=true],input[type=tel],input[name=phone_number],button');"
        "var visibleAuth=0;for(var ai=0;ai<authNodes.length;ai++)if(visible(authNodes[ai]))visibleAuth++;"
        "var visibleInputs=0,inputs=document.querySelectorAll('input');for(var ii=0;ii<inputs.length;ii++)if(visible(inputs[ii]))visibleInputs++;"
        "var visibleEditable=0,editables=document.querySelectorAll('[contenteditable=true],.input-field-input');for(var ei=0;ei<editables.length;ei++)if(visible(editables[ei]))visibleEditable++;"
        "var pageChats=document.getElementById('page-chats'),pageChatsText=pageChats?(pageChats.innerText||pageChats.textContent||'').replace(/\\s+/g,' ').trim():'';"
        "return JSON.stringify({"
        "ready:document.readyState,"
        "url:location.href,"
        "title:document.title,"
        "viewport:(window.innerWidth||0)+'x'+(window.innerHeight||0),"
        "scrollHeight:document.documentElement?document.documentElement.scrollHeight:0,"
        "bodyTextLength:text.length,"
        "visibleTextLength:normalized.length,"
        "bodyChildren:body?body.children.length:-1,"
        "scripts:document.scripts?document.scripts.length:-1,"
        "images:document.images?document.images.length:-1,"
        "links:document.links?document.links.length:-1,"
        "stylesheets:document.styleSheets?document.styleSheets.length:-1,"
        "performanceEntries:(window.performance&&performance.getEntriesByType)?performance.getEntriesByType('resource').length:-1,"
        "pageChatsDisplay:pageChats?getComputedStyle(pageChats).display:'missing',"
        "pageChatsVisible:!!(pageChats&&visible(pageChats)&&(pageChats.children.length>0||pageChatsText.length>0)),pageChatsTextLength:pageChatsText.length,"
        "authFlowPresent:!!authFlow,authPagesPresent:!!authPages,authPagesVisible:!!(authPages&&visible(authPages)),authPagesOpacity:authPages?getComputedStyle(authPages).opacity:'missing',"
        "authCandidates:authNodes.length,visibleAuthCandidates:visibleAuth,visibleInputs:visibleInputs,visibleEditables:visibleEditable,"
        "errors:(window.__bb10Errors||[]).slice(-12),"
        "browserChromePresent:!!document.getElementById('__bb10_browser_chrome'),"
        "browserChromeState:window.__bb10AddressBarState||'missing',"
        "capabilities:window.__bb10CapabilityProbe||null,"
        "workerDiagnostics:window.__bb10WorkerDiagnostics||null,"
        "telegramWorkerLogs:window.__bb10TelegramWorkerLogProbe||null,"
        "telegramRpcState:(function(){try{var names=['mtprotoMessagePort','cryptoMessagePort','serviceMessagePort'],out={};"
        "for(var ni=0;ni<names.length;ni++){var name=names[ni],port=window[name];if(!port)continue;"
        "var awaiting=port.awaiting||{},ids=Object.keys(awaiting),items=[];"
        "for(var ri=0;ri<ids.length&&ri<32;ri++){var id=ids[ri],entry=awaiting[id]||{};"
        "items.push({id:String(id).slice(0,40),taskType:String(entry.taskType||'').slice(0,80),"
        "ageMs:Math.max(0,Date.now()-Number(entry.createdAt||Date.now())),hasPort:!!entry.port,warned:!!entry.warned});}"
        "out[name]={awaiting:items,awaitingCount:ids.length,pendingSize:port.pending&&typeof port.pending.size==='number'?port.pending.size:-1,"
        "listenPorts:port.listenPorts&&typeof port.listenPorts.length==='number'?port.listenPorts.length:-1,"
        "sendPorts:port.sendPorts&&typeof port.sendPorts.length==='number'?port.sendPorts.length:-1};}"
        "return out;}catch(x){return {error:String(x&&x.message||x).slice(0,160)};}})(),"
        "telegramWorkerStorage:window.__bb10TelegramWorkerStorageProbe||null,"
        "telegramStartupRaf:window.__bb10TelegramStartupRaf||null,"
        "features:{worker:typeof Worker!=='undefined',sharedWorker:typeof SharedWorker!=='undefined',serviceWorker:!!navigator.serviceWorker,indexedDB:!!window.indexedDB,crypto:!!window.crypto,subtle:!!(window.crypto&&crypto.subtle),webSocket:typeof WebSocket!=='undefined',webAssembly:typeof WebAssembly!=='undefined',bigInt:typeof BigInt!=='undefined',offscreenCanvas:typeof OffscreenCanvas!=='undefined',textEncoder:typeof TextEncoder!=='undefined',proxy:typeof Proxy!=='undefined',moduleScript:'noModule' in document.createElement('script'),mediaCanPlayType:typeof document.createElement('video').canPlayType,telegramMediaCompat:!!window.__bb10TelegramMediaCompat,telegramImageCompat:!!window.__bb10TelegramImageCompat,telegramVideoCtorCompat:window.__bb10TelegramVideoCtorCompat||''},"
        "htmlLength:html.length,"
        "preview:preview,"
        "htmlPreview:htmlPreview"
        "});"
        "})();";

    if (!g_app_diagnostics_enabled) {
        return;
    }
    if (!reason) {
        reason = "unknown";
    }

    if (g_state.browser_mode == BROWSER_MODE_SAFE_JS_OFF) {
        app_log("GATE6_DOM_DIAG_SKIPPED reason=%s mode=%s",
                reason,
                browser_mode_name(g_state.browser_mode));
        return;
    }

    if (browser_url_is_remote(g_state.browser_committed_url) &&
            !browser_remote_dom_probe_enabled()) {
        app_log("GATE6_DOM_DIAG_REMOTE_SKIPPED reason=%s url=%s enable_with=%s",
                reason,
                BROWSER_LOG_URI(g_state.browser_committed_url),
                SANDBOX_DOM_PROBE_FILE);
        return;
    }

    if (!g_webkit_view || !g_webkit_web_view_run_javascript_fn) {
        app_log("GATE6_DOM_DIAG_UNAVAILABLE reason=%s view=%p run_javascript=%p",
                reason,
                g_webkit_view,
                (void *)g_webkit_web_view_run_javascript_fn);
        return;
    }

    if (g_browser_dom_probe_pending) {
        app_log("GATE6_DOM_DIAG_SKIPPED reason=%s pending=1", reason);
        return;
    }

    snprintf(g_browser_dom_probe_reason, sizeof(g_browser_dom_probe_reason), "%s", reason);
    g_browser_dom_probe_pending = true;
    app_log("GATE6_DOM_DIAG_START reason=%s mode=%s url=%s title_length=%zu",
            g_browser_dom_probe_reason,
            browser_mode_name(g_state.browser_mode),
            BROWSER_LOG_URI(g_state.browser_committed_url),
            strlen(g_state.browser_title));
    g_webkit_web_view_run_javascript_fn(g_webkit_view,
            script,
            NULL,
            browser_dom_probe_finished_cb,
            g_browser_dom_probe_reason);

    /* b52: alongside the diag, capture the full rendered DOM to a file
     * (load-finished and later probes only, so the page had time to build).
     * b53: also on the post-load probes, so hydration progress is visible
     * (naver's load-finished DOM is skeleton-only, 201 chars of body text;
     * the feed fills in afterwards - or doesn't, which is the question). */
    if (strcmp(reason, "load-finished") == 0 ||
            strncmp(reason, "progress-3", 10) == 0 ||
            strncmp(reason, "post-load", 9) == 0) {
        g_webkit_web_view_run_javascript_fn(g_webkit_view,
                "document.documentElement?document.documentElement.outerHTML:''",
                NULL,
                browser_dom_dump_finished_cb,
                NULL);
    }
}

/* Debug-only, bounded verification for the top-edge UI. It reads only the
 * injected chrome host and shadow-root geometry, not the page DOM. This lets
 * a physical tap prove both event handling and visible CSS state without the
 * expensive full DOM probe. */
static void browser_probe_address_chrome_if_due(void)
{
    static const char *script =
        "(function(){var h=document.getElementById('__bb10_browser_chrome');"
        "var r=h&&h.shadowRoot?h.shadowRoot:h;var b=r&&r.querySelector?r.querySelector('#bar'):null;"
        "var s=r&&r.querySelector?r.querySelector('#summary'):null;var t=r&&r.querySelector?r.querySelector('#trigger'):null;"
        "var q=h?h.getBoundingClientRect():null;return JSON.stringify({present:!!h,state:window.__bb10AddressBarState||'missing',"
        "host:q?[Math.round(q.left),Math.round(q.top),Math.round(q.width),Math.round(q.height)]:null,"
        "barClass:b?b.className:'missing',summaryDisplay:s?getComputedStyle(s).display:'missing',"
        "triggerHeight:t?Math.round(t.getBoundingClientRect().height):-1});})()";

    if (g_address_bar_probe_due_ms <= 0 ||
            now_ms() < g_address_bar_probe_due_ms)
        return;
    if (!g_app_diagnostics_enabled) {
        g_address_bar_probe_due_ms = 0;
        return;
    }
    if (g_browser_dom_probe_pending)
        return;
    g_address_bar_probe_due_ms = 0;
    if (!g_webkit_view || !g_webkit_web_view_run_javascript_fn) {
        app_log("GATE9_SITE_CHROME_PROBE unavailable view=%p run_js=%p",
                g_webkit_view,
                (void *)g_webkit_web_view_run_javascript_fn);
        return;
    }
    g_browser_dom_probe_pending = true;
    app_log("GATE9_SITE_CHROME_PROBE start=1 trigger=top-edge-touch");
    g_webkit_web_view_run_javascript_fn(g_webkit_view, script, NULL,
            browser_dom_probe_finished_cb,
            (void *)"address-top-touch");
}

/* b53: probe (and dump) the DOM again after the load settles, to measure
 * whether naver's lazy hydration actually runs on this engine. */
static void browser_probe_dom_post_load(app_state_t *state)
{
    long long now;
    long long since_finish;

    if (!state || !state->browser_ready ||
            state->browser_load_in_progress ||
            state->browser_last_load_finish_ms <= 0 ||
            state->browser_post_load_probes >= 3) {
        return;
    }

    now = now_ms();
    since_finish = now - state->browser_last_load_finish_ms;
    if (since_finish < (state->browser_post_load_probes + 1) * 45000) {
        return;
    }

    state->browser_post_load_probes++;
    {
        char reason[48];
        snprintf(reason, sizeof(reason), "post-load-%ds",
                (int)(since_finish / 1000));
        browser_probe_dom(reason);
    }
}

static void browser_probe_dom_progress(app_state_t *state)
{
    long long elapsed;
    long long next_probe_ms;
    char reason[64];

    if (!state || !state->browser_ready || !state->browser_load_in_progress ||
            !state->browser_load_committed ||
            state->browser_mode == BROWSER_MODE_SAFE_JS_OFF ||
            state->browser_load_started_ms <= 0 ||
            state->browser_dom_probes >= BROWSER_DOM_PROBE_MAX) {
        return;
    }

    elapsed = now_ms() - state->browser_load_started_ms;
    switch (state->browser_dom_probes) {
    case 0:
        next_probe_ms = 5000;
        break;
    case 1:
        next_probe_ms = 15000;
        break;
    case 2:
        next_probe_ms = 30000;
        break;
    case 3:
        next_probe_ms = 60000;
        break;
    default:
        next_probe_ms = 120000;
        break;
    }

    if (elapsed < next_probe_ms) {
        return;
    }
    if (g_browser_dom_probe_pending) {
        app_log("GATE6_DOM_PROGRESS_WAIT pending=1 elapsed_ms=%lld probes=%u",
                elapsed, state->browser_dom_probes);
        return;
    }
    if (state->browser_last_dom_probe_ms > 0 &&
            now_ms() - state->browser_last_dom_probe_ms < 2500) {
        return;
    }

    state->browser_dom_probes++;
    state->browser_last_dom_probe_ms = now_ms();
    snprintf(reason, sizeof(reason), "progress-%u-%lldms",
            state->browser_dom_probes, elapsed);
    browser_probe_dom(reason);
}

static void browser_log_loading_heartbeat(app_state_t *state)
{
    long long now;
    long long elapsed;

    if (!g_app_diagnostics_enabled || !state || !state->browser_ready ||
            !state->browser_load_in_progress ||
            state->browser_load_started_ms <= 0) {
        return;
    }

    now = now_ms();
    if (state->browser_last_heartbeat_ms > 0 &&
            now - state->browser_last_heartbeat_ms < 5000) {
        return;
    }

    state->browser_last_heartbeat_ms = now;
    elapsed = now - state->browser_load_started_ms;
    app_log("GATE6_LOADING_HEARTBEAT elapsed_ms=%lld committed=%d timed_out=%d probes=%u title_length=%zu mode=%s freemem_mb=%lld",
            elapsed,
            state->browser_load_committed ? 1 : 0,
            state->browser_load_timed_out ? 1 : 0,
            state->browser_dom_probes,
            strlen(state->browser_title),
            browser_mode_name(state->browser_mode),
            device_free_memory_mb());
}

/* b102: compiled filters are loaded and, on the first run, compiled entirely
 * asynchronously. The old b100 implementation used a relative store path
 * (often the read-only native directory) and synchronously pumped the main
 * loop for up to 10.5 seconds before the first navigation. Keep stores under
 * HOME and never hold up first paint. */
typedef struct {
    bool active;
    bool cancelled;
    const char *profile;
    const char *identifier;
    const char *rules_file;
    void *manager;
    void *store;
    void *file;
    long long started_ms;
    char store_path[768];
    char rules_path[768];
} content_filter_install_t;

static content_filter_install_t g_content_filter_installs[2];

static void content_filter_install_cleanup(content_filter_install_t *install)
{
    if (!install) {
        return;
    }
    if (install->file) {
        g_object_unref(install->file);
        install->file = NULL;
    }
    if (install->store) {
        g_object_unref(install->store);
        install->store = NULL;
    }
    install->manager = NULL;
    install->active = false;
    install->cancelled = false;
}

static void content_filter_install_complete(content_filter_install_t *install,
        void *filter, const char *source)
{
    if (!install) {
        return;
    }
    if (filter) {
        if (install->manager && !install->cancelled) {
            g_webkit_user_content_manager_add_filter_fn(
                    install->manager, filter);
        }
        g_webkit_user_content_filter_unref_fn(filter);
        if (!install->cancelled) {
            app_log("GATE6_CONTENT_FILTER enabled=1 profile=%s source=%s id=%s total_ms=%lld",
                    install->profile, source ? source : "unknown",
                    install->identifier, now_ms() - install->started_ms);
            startup_timing_log("event=CONTENT_FILTER_READY profile=%s source=%s ms=%lld",
                    install->profile, source ? source : "unknown",
                    now_ms() - install->started_ms);
        } else {
            app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=shutdown-cancelled total_ms=%lld",
                    install->profile, now_ms() - install->started_ms);
        }
    } else {
        app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=no-filter total_ms=%lld",
                install->profile, now_ms() - install->started_ms);
        startup_timing_log("event=CONTENT_FILTER_FAILED profile=%s ms=%lld",
                install->profile, now_ms() - install->started_ms);
    }
    content_filter_install_cleanup(install);
}

static void content_filter_save_finished(void *source_object, void *result,
        void *user_data)
{
    content_filter_install_t *install =
        (content_filter_install_t *)user_data;
    GError *error = NULL;
    void *filter;

    if (!install || !install->active ||
            !g_webkit_user_content_filter_store_save_from_file_finish_fn) {
        return;
    }
    filter = g_webkit_user_content_filter_store_save_from_file_finish_fn(
            source_object, result, &error);
    if (!filter) {
        app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=compile-failed message=%s path=%s",
                install->profile,
                (error && error->message) ? error->message : "unknown",
                install->rules_path);
    }
    if (error) {
        g_error_free(error);
    }
    content_filter_install_complete(install, filter, "json-compiled");
}

static void content_filter_start_save(content_filter_install_t *install)
{
    if (!install || !install->active) {
        return;
    }
    if (install->cancelled) {
        content_filter_install_cleanup(install);
        return;
    }
    install->file = g_file_new_for_path_fn(install->rules_path);
    if (!install->file) {
        app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=rules-file-object path=%s",
                install->profile, install->rules_path);
        content_filter_install_cleanup(install);
        return;
    }
    g_webkit_user_content_filter_store_save_from_file_fn(install->store,
            install->identifier, install->file, NULL,
            content_filter_save_finished, install);
    app_log("GATE6_CONTENT_FILTER_ASYNC profile=%s stage=compile-start path=%s",
            install->profile, install->rules_path);
}

static void content_filter_load_finished(void *source_object, void *result,
        void *user_data)
{
    content_filter_install_t *install =
        (content_filter_install_t *)user_data;
    GError *error = NULL;
    void *filter;

    if (!install || !install->active ||
            !g_webkit_user_content_filter_store_load_finish_fn) {
        return;
    }
    filter = g_webkit_user_content_filter_store_load_finish_fn(
            source_object, result, &error);
    if (filter) {
        if (error) {
            g_error_free(error);
        }
        content_filter_install_complete(install, filter, "compiled-store");
        return;
    }
    app_log("GATE6_CONTENT_FILTER_ASYNC profile=%s stage=store-miss message=%s",
            install->profile,
            (error && error->message) ? error->message : "not-found");
    if (error) {
        g_error_free(error);
    }
    if (install->cancelled) {
        content_filter_install_cleanup(install);
        return;
    }
    content_filter_start_save(install);
}

static void browser_cancel_content_filter_installs_for_shutdown(void)
{
    size_t index;

    for (index = 0;
            index < sizeof(g_content_filter_installs) /
                sizeof(g_content_filter_installs[0]);
            ++index) {
        content_filter_install_t *install =
            &g_content_filter_installs[index];

        if (!install->active) {
            continue;
        }
        install->cancelled = true;
        install->manager = NULL;
        app_log("GATE6_CONTENT_FILTER_CANCEL profile=%s reason=shutdown",
                install->profile ? install->profile : "unknown");
    }
}

static void browser_start_content_filter(void *manager,
        content_filter_install_t *install, const char *profile,
        const char *identifier, const char *rules_file)
{
    const char *home = getenv("HOME");
    const char *package_name = package_name_from_home(home);
    char data_path[768];
    char stores_path[768];

    if (!install || !home || !home[0]) {
        app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=home-unset",
                profile);
        return;
    }
    memset(install, 0, sizeof(*install));
    install->active = true;
    install->profile = profile;
    install->identifier = identifier;
    install->rules_file = rules_file;
    install->manager = manager;
    install->started_ms = now_ms();

    if (!format_buffer(data_path, sizeof(data_path), "%s/data", home) ||
            !format_buffer(stores_path, sizeof(stores_path),
                "%s/content-filters", data_path) ||
            !format_buffer(install->store_path, sizeof(install->store_path),
                "%s/%s", stores_path, profile)) {
        app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=store-path-too-long",
                profile);
        content_filter_install_cleanup(install);
        return;
    }
    mkdir_if_needed(data_path);
    mkdir_if_needed(stores_path);
    mkdir_if_needed(install->store_path);

    if (package_name && package_name[0]) {
        if (!format_buffer(install->rules_path, sizeof(install->rules_path),
                    "/apps/%s/native/%s", package_name, rules_file)) {
            app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=rules-path-too-long",
                    profile);
            content_filter_install_cleanup(install);
            return;
        }
    } else {
        if (!format_buffer(install->rules_path, sizeof(install->rules_path),
                    "%s", rules_file)) {
            app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=rules-path-too-long",
                    profile);
            content_filter_install_cleanup(install);
            return;
        }
    }
    install->store = g_webkit_user_content_filter_store_new_fn(
            install->store_path);
    if (!install->store) {
        app_log("GATE6_CONTENT_FILTER enabled=0 profile=%s reason=store-create-failed path=%s",
                profile, install->store_path);
        content_filter_install_cleanup(install);
        return;
    }
    g_webkit_user_content_filter_store_load_fn(install->store,
            install->identifier, NULL, content_filter_load_finished, install);
    app_log("GATE6_CONTENT_FILTER_ASYNC profile=%s stage=load-start store=%s",
            profile, install->store_path);
}

static void browser_install_content_filters(void *manager)
{
    char content_buf[24];
    char webfont_buf[24];
    const char *content_source = NULL;
    const char *webfont_source = NULL;
    /* b112 fast profile: native request blocking is the only remaining
     * first-load lever large enough to matter on this CPU.  Both filters
     * remain independently reversible through shared-storage knobs. */
    bool content_enabled = true;
    bool webfont_enabled = true;

    if (read_config_text(LOG_DIR "/content-filter.txt",
                "data/content-filter.txt", content_buf, sizeof(content_buf),
                &content_source)) {
        content_enabled = browser_text_is_true(content_buf);
    }
    if (read_config_text(LOG_DIR "/webfont-block.txt",
                "data/webfont-block.txt", webfont_buf, sizeof(webfont_buf),
                &webfont_source)) {
        webfont_enabled = browser_text_is_true(webfont_buf);
    }
    if (!manager || !g_webkit_user_content_filter_store_new_fn ||
            !g_webkit_user_content_filter_store_load_fn ||
            !g_webkit_user_content_filter_store_load_finish_fn ||
            !g_webkit_user_content_filter_store_save_from_file_fn ||
            !g_webkit_user_content_filter_store_save_from_file_finish_fn ||
            !g_webkit_user_content_manager_add_filter_fn ||
            !g_webkit_user_content_filter_unref_fn ||
            !g_file_new_for_path_fn) {
        app_log("GATE6_CONTENT_FILTER enabled=0 reason=api-unavailable content=%d webfont=%d",
                content_enabled ? 1 : 0, webfont_enabled ? 1 : 0);
        return;
    }

    app_log("GATE6_CONTENT_FILTER_CONFIG content=%d content_source=%s webfont=%d webfont_source=%s mode=async",
            content_enabled ? 1 : 0,
            content_source ? content_source : "default-on",
            webfont_enabled ? 1 : 0,
            webfont_source ? webfont_source : "default-on");
    startup_timing_log("event=CONTENT_FILTER_CONFIG content=%d webfont=%d",
            content_enabled ? 1 : 0, webfont_enabled ? 1 : 0);
    if (content_enabled) {
        browser_start_content_filter(manager, &g_content_filter_installs[0],
                "general-third-party", CONTENT_FILTER_IDENTIFIER,
                CONTENT_FILTER_RULES_FILE);
    }
    if (webfont_enabled) {
        browser_start_content_filter(manager, &g_content_filter_installs[1],
                "webfont", WEBFONT_FILTER_IDENTIFIER,
                WEBFONT_FILTER_RULES_FILE);
    }
}

static void browser_install_document_start_policy(void)
{
    static const char *fast_style =
        "html,body,button,input,textarea,select,option{font-family:'Malgun Gothic',Arial,sans-serif!important;}";
    /* The complete integration script is top-frame-only during normal use.
     * Child frames need only a white root to avoid uninitialised black iframe
     * surfaces; do not make them parse the large Telegram/Slack/YouTube
     * compatibility bundle. */
    static const char *frame_white_bootstrap_script =
        "(function(){'use strict';if(window.top===window)return;var d=document;"
        "function a(){if(d.getElementById('__bb10_frame_white'))return true;"
        "var p=d.documentElement||d.head||d.body;if(!p)return false;"
        "var s=d.createElement('style');s.id='__bb10_frame_white';"
        "s.textContent='html{background-color:#fff!important;}body{background-color:#fff!important;}';"
        "p.appendChild(s);return true;}if(!a()){d.addEventListener('DOMContentLoaded',a,false);"
        "setTimeout(a,0);}})();";
    static const char *scrollbar_style_hidden =
        "*::-webkit-scrollbar{width:0!important;height:0!important;display:none!important;}"
        "html,body{scrollbar-width:none!important;-ms-overflow-style:none!important;}";
    /* Rollback-only CSS indicator. On this QNX coordinated port the native
     * scrollbar layer is not repositioned by ScrollingTree, so it follows the
     * later main-thread scene commit rather than the direct scrolling layer. */
    static const char *scrollbar_style_async =
        "*::-webkit-scrollbar{width:3px!important;height:0!important;background:transparent!important;pointer-events:none!important;}"
        "*::-webkit-scrollbar-track,*::-webkit-scrollbar-track-piece{background:transparent!important;border:0!important;pointer-events:none!important;}"
        "*::-webkit-scrollbar-thumb{min-height:28px!important;border:0!important;border-radius:2px!important;background:rgba(30,145,235,.78)!important;pointer-events:none!important;}"
        "*::-webkit-scrollbar-button,*::-webkit-scrollbar-corner{display:none!important;width:0!important;height:0!important;background:transparent!important;}";
    static const char *scroll_indicator_script =
        "(function(){'use strict';if(window.top!==window||window.__bb10ScrollIndicator)return;"
        "var bar=null,pending=0,timer=0;window.__bb10ScrollIndicator=1;"
        "function install(){if(bar)return true;var p=document.body||document.documentElement;if(!p)return false;"
        "bar=document.createElement('div');bar.id='__bb10_scroll_indicator';"
        "bar.style.cssText='position:fixed!important;right:2px!important;top:0!important;width:3px!important;min-height:28px!important;border-radius:2px!important;background:rgba(30,145,235,.78)!important;box-shadow:0 0 1px rgba(255,255,255,.65)!important;z-index:2147483647!important;pointer-events:none!important;touch-action:none!important;opacity:0!important;will-change:transform,height,opacity!important;contain:strict!important;';"
        "p.appendChild(bar);return true;}"
        "function paint(){pending=0;if(!install())return;var e=document.scrollingElement||document.documentElement||document.body;"
        "var v=Math.max(1,window.innerHeight||document.documentElement.clientHeight||1),h=Math.max(v,e.scrollHeight||v);"
        "if(h<=v+1){bar.style.opacity='0';return;}var bh=Math.max(28,Math.round(v*v/h)),max=Math.max(1,h-v);"
        "var y=Math.round(Math.max(0,Math.min(max,e.scrollTop||0))*(v-bh)/max);"
        "bar.style.height=bh+'px';bar.style.transform='translate3d(0,'+y+'px,0)';bar.style.opacity='.78';"
        "if(timer)clearTimeout(timer);timer=setTimeout(function(){if(bar)bar.style.opacity='0';},450);}"
        "function update(){if(pending)return;pending=setTimeout(paint,0);}"
        "addEventListener('wheel',update,true);addEventListener('scroll',update,true);addEventListener('resize',update,false);"
        "if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',update,false);update();})();";
    static const char *font_preload_script =
        "(function(){'use strict';"
        "function isFontPreload(n){if(!n||String(n.tagName).toLowerCase()!=='link')return false;"
        "var r=String(n.rel||'').toLowerCase(),a=String(n.getAttribute('as')||'').toLowerCase(),h=String(n.href||'').toLowerCase();"
        "return r.indexOf('preload')>=0&&(a==='font'||/\\.(woff2?|ttf|otf)([?#]|$)/.test(h));}"
        "function drop(n){if(isFontPreload(n)&&n.parentNode)n.parentNode.removeChild(n);"
        "if(n&&n.querySelectorAll){var q=n.querySelectorAll(\"link[rel~='preload'][as='font'],link[rel~='preload'][href$='.woff'],link[rel~='preload'][href$='.woff2']\");"
        "for(var i=0;i<q.length;i++)if(q[i].parentNode)q[i].parentNode.removeChild(q[i]);}}"
        "drop(document);var o=new MutationObserver(function(ms){for(var i=0;i<ms.length;i++)for(var j=0;j<ms[i].addedNodes.length;j++)drop(ms[i].addedNodes[j]);});"
        "o.observe(document,{childList:true,subtree:true});function stop(){try{o.disconnect();}catch(e){}}"
        "if(document.readyState==='loading')document.addEventListener('DOMContentLoaded',function(){setTimeout(stop,500);});setTimeout(stop,3000);})();";
    static const char *naver_preconnect_script =
        "(function(){'use strict';if(!/(^|\\.)naver\\.com$/i.test(location.hostname))return;"
        "if(window.__bb10_preconnect)return;window.__bb10_preconnect=1;"
        /* b59: the 2026-07-15 load-finished waterfall put its three slowest
         * chains (d=2461..2929ms) on mml.pstatic.net and another on
         * s.pstatic.net - both were missing here while already-listed hosts
         * never topped the list. */
        "var hs=['https://ssl.pstatic.net','https://mm.pstatic.net',"
        "'https://mml.pstatic.net','https://s.pstatic.net'];"
        "function add(){var h=document.head||document.documentElement;if(!h)return false;"
        "for(var i=0;i<hs.length;i++){var l=document.createElement('link');l.rel='preconnect';l.href=hs[i];l.crossOrigin='anonymous';h.appendChild(l);}return true;}"
        "if(!add()){new MutationObserver(function(m,o){if(add())o.disconnect();}).observe(document,{childList:true,subtree:true});}})();";
    /* Debug keeps the event-loop probe enabled, but starts it after load and
     * samples once per second. The old four callbacks per second competed with
     * hydration/layout during the exact window being measured. */
    static const char *performance_probe_script =
        "(function(){'use strict';if(window.top!==window||window.__bb10Perf)return;"
        "var interval=1000,p={intervalMs:interval,startMs:0,lastMs:0,samples:0,delayed:0,delayMs:0,maxDelayMs:0,done:0,pending:1};"
        "window.__bb10Perf=p;function begin(){var start=performance.now(),last=start,end=start+30000;p.startMs=start;p.lastMs=start;p.pending=0;"
        "function tick(){var now=performance.now(),late=now-last-interval;p.samples++;p.lastMs=now;"
        "if(late>50){p.delayed++;p.delayMs+=late;if(late>p.maxDelayMs)p.maxDelayMs=late;}last=now;"
        "if(now<end)setTimeout(tick,interval);else p.done=1;}setTimeout(tick,interval);}"
        "function defer(){setTimeout(begin,2000);}if(document.readyState==='complete')defer();else addEventListener('load',defer,{once:true});})();";
    /* P0-only observer: no timers, IPC or logging. It captures the two paint
     * entries at document start so a busy page cannot lose them before the
     * single post-load query eventually runs. */
    static const char *startup_timing_observer_script =
        "(function(){'use strict';if(window.top!==window||window.__bb10StartupTiming)return;"
        "var s={firstPaintMs:-1,firstContentfulPaintMs:-1};window.__bb10StartupTiming=s;"
        "function take(es){for(var i=0;i<es.length;i++){var e=es[i],v=Math.round(e.startTime);"
        "if(e.name==='first-paint')s.firstPaintMs=v;"
        "if(e.name==='first-contentful-paint')s.firstContentfulPaintMs=v;}}"
        "try{take(performance.getEntriesByType('paint'));}catch(e){}"
        "try{var o=new PerformanceObserver(function(l){take(l.getEntries());});"
        "o.observe({entryTypes:['paint']});s.observer=o;}catch(e){s.observerError=String(e&&e.message||e);}})();";
    /* Console forwarding is not exposed on WebKitWebView in WPE 2.44. Keep a
     * small in-page ring of top-level exceptions so a bounded DOM probe can
     * identify applications that download successfully but stop before FCP. */
    static const char *diagnostic_error_script =
        "(function(){'use strict';if(window.top!==window||window.__bb10Errors)return;"
        "var q=[];window.__bb10Errors=q;function s(v){try{if(v&&v.stack)return String(v.stack).slice(0,700);"
        "if(v&&typeof v==='object'){var o={},ks=[];try{ks=Object.getOwnPropertyNames(v);}catch(x){}"
        "for(var i=0;i<ks.length&&i<16;i++){var k=ks[i];try{var x=v[k];o[k]=x&&typeof x==='object'?String(x):x;}catch(y){o[k]='[throws]';}}"
        "var j=JSON.stringify(o);if(j&&j!=='{}')return j.slice(0,700);}return String(v).slice(0,700);}catch(x){return '[unprintable]';}}"
        "function p(k,m,u,l,c,x){q.push({kind:k,message:s(m),errorName:x&&x.name?s(x.name):'',errorMessage:x&&x.message?s(x.message):'',stack:x&&x.stack?s(x.stack):'',source:s(u||''),line:l||0,column:c||0,time:Date.now()});if(q.length>12)q.shift();}"
        "addEventListener('error',function(e){p('error',e.message,e.filename,e.lineno,e.colno,e.error);},true);"
        "addEventListener('unhandledrejection',function(e){p('rejection',e.reason,'',0,0,e.reason);},true);})();";
    /* Debug-only Telegram Worker diagnostics. Worker script exceptions are
     * dispatched on the Worker object rather than the owning Window, so the
     * normal top-level error ring cannot see them. Attach on the first native
     * postMessage and retain bounded exception metadata plus protocol shape
     * only (direction, task type, and object key names; never payload values).
     * Release never installs this hook because diagnostics are build-owned. */
    static const char *diagnostic_worker_error_script =
        "(function(){'use strict';if(window.top!==window||location.hostname!=='web.telegram.org'||"
        "window.__bb10WorkerDiagnostics||typeof Worker!=='function'||!Worker.prototype)return;"
        "var s={version:4,hook:'pending',workerHook:'pending',messagePortHook:'pending',"
        "workers:0,messagePorts:0,posts:0,events:[],messages:[],"
        "messageCounts:{toWorker:{},fromWorker:{},toPort:{},fromPort:{}},"
        "managerPending:{},managerCompleted:[],"
        "managerCounts:{started:0,completed:0,orphanResults:0}};"
        "window.__bb10WorkerDiagnostics=s;var p=Worker.prototype,o=p.postMessage,n=0,"
        "mp=typeof MessagePort==='function'&&MessagePort.prototype?MessagePort.prototype:null,"
        "mpo=mp&&mp.postMessage,mn=0;"
        "function text(v){try{return String(v||'').replace(/([?&])[^#\\s]+/g,'?[redacted]').slice(0,300);}catch(x){return '[unprintable]';}}"
        "function path(v){try{var u=new URL(String(v||''),location.href);return u.origin+u.pathname;}catch(x){return text(v).split('?')[0];}}"
        "function push(v){s.events.push(v);while(s.events.length>12)s.events.shift();}"
        "function keys(v){try{return v&&typeof v==='object'?Object.keys(v).slice(0,12):[];}catch(x){return ['[throws]'];}}"
        "function atom(v){try{return String(v||'').replace(/[^A-Za-z0-9_.:-]+/g,'_').slice(0,80)||'none';}catch(x){return 'unprintable';}}"
        "function label(v){try{if(!v||typeof v!=='object')return typeof v;var t=typeof v.type==='string'?v.type:'object';"
        "var q=v.payload&&typeof v.payload==='object'&&typeof v.payload.type==='string'?v.payload.type:'';"
        "return atom(q?t+':'+q:t);}catch(x){return 'unprintable';}}"
        "function task(v){var r={label:label(v)};try{if(v&&typeof v==='object'&&"
        "(typeof v.id==='number'||typeof v.id==='string'))r.id=String(v.id).slice(0,40);"
        "if(v&&v.payload&&typeof v.payload==='object'&&"
        "(typeof v.payload.taskId==='number'||typeof v.payload.taskId==='string'))"
        "r.replyTo=String(v.payload.taskId).slice(0,40);"
        "if(v&&v.payload&&v.payload.type==='manager'&&v.payload.payload&&typeof v.payload.payload==='object'){"
        "var m=v.payload.payload;r.manager={name:atom(m.name),method:atom(m.method),"
        "accountNumber:typeof m.accountNumber==='number'?m.accountNumber:'all'};}"
        "}catch(x){}return r;}"
        "function trackManager(direction,id,t){try{if(!t)return;"
        "if(t.manager&&t.id&&(direction==='to-worker'||direction==='to-port')){"
        "s.managerPending[t.id]={id:t.id,name:t.manager.name,method:t.manager.method,"
        "accountNumber:t.manager.accountNumber,direction:direction,channel:id,createdAt:Date.now()};"
        "s.managerCounts.started++;var ks=Object.keys(s.managerPending);"
        "while(ks.length>512){delete s.managerPending[ks.shift()];}}"
        "else if(t.replyTo&&(direction==='from-worker'||direction==='from-port')){"
        "var q=s.managerPending[t.replyTo];if(q){q.completedAt=Date.now();"
        "q.latencyMs=Math.max(0,q.completedAt-q.createdAt);q.resultDirection=direction;"
        "s.managerCompleted.push(q);while(s.managerCompleted.length>64)s.managerCompleted.shift();"
        "delete s.managerPending[t.replyTo];s.managerCounts.completed++;}"
        "else s.managerCounts.orphanResults++;}}catch(x){}}"
        "function record(direction,id,v){var l=label(v),bucket="
        "direction==='to-worker'?s.messageCounts.toWorker:"
        "direction==='from-worker'?s.messageCounts.fromWorker:"
        "direction==='to-port'?s.messageCounts.toPort:s.messageCounts.fromPort;"
        "bucket[l]=(bucket[l]||0)+1;var m={direction:direction,id:id,label:l,keys:keys(v),time:Date.now()};"
        "if(v&&typeof v==='object'&&v.payload&&typeof v.payload==='object')m.payloadKeys=keys(v.payload);"
        "if(v&&v.type==='batch'&&Array.isArray(v.payload)){m.batch=[];for(var i=0;i<v.payload.length&&i<12;i++){"
        "var t=task(v.payload[i]);m.batch.push(t);trackManager(direction,id,t);"
        "var k='batch>'+t.label;bucket[k]=(bucket[k]||0)+1;}}"
        "else trackManager(direction,id,task(v));"
        "s.messages.push(m);while(s.messages.length>32)s.messages.shift();}"
        "function attach(w){if(!w||w.__bb10WorkerDiagnosticId)return;var id=++n;s.workers=n;"
        "try{Object.defineProperty(w,'__bb10WorkerDiagnosticId',{configurable:true,value:id});}catch(x){w.__bb10WorkerDiagnosticId=id;}"
        "try{w.addEventListener('message',function(e){record('from-worker',id,e&&e.data);},false);"
        "w.addEventListener('error',function(e){push({kind:'error',id:id,message:text(e&&e.message||'Error'),"
        "source:path(e&&e.filename||''),line:Number(e&&e.lineno||0),column:Number(e&&e.colno||0),time:Date.now()});},false);"
        "w.addEventListener('messageerror',function(){push({kind:'messageerror',id:id,time:Date.now()});},false);}"
        "catch(x){push({kind:'listener-error',id:id,message:text(x&&x.message||x),time:Date.now()});}}"
        "function attachPort(w){if(!w||w.__bb10MessagePortDiagnosticId)return;var id=++mn;s.messagePorts=mn;"
        "try{Object.defineProperty(w,'__bb10MessagePortDiagnosticId',{configurable:true,value:id});}"
        "catch(x){w.__bb10MessagePortDiagnosticId=id;}"
        "try{w.addEventListener('message',function(e){record('from-port',id,e&&e.data);},false);"
        "w.addEventListener('messageerror',function(){push({kind:'port-messageerror',id:id,time:Date.now()});},false);}"
        "catch(x){push({kind:'port-listener-error',id:id,message:text(x&&x.message||x),time:Date.now()});}}"
        "if(typeof o!=='function'){s.workerHook='missing-postmessage';}"
        "function post(){attach(this);s.posts++;record('to-worker',Number(this&&this.__bb10WorkerDiagnosticId||0),arguments[0]);"
        "try{return o.apply(this,arguments);}catch(x){push({kind:'post-error',"
        "id:Number(this&&this.__bb10WorkerDiagnosticId||0),message:text(x&&x.message||x),time:Date.now()});throw x;}}"
        "if(typeof o==='function')try{var d=Object.getOwnPropertyDescriptor(p,'postMessage')||{};"
        "Object.defineProperty(p,'postMessage',{configurable:d.configurable!==false,enumerable:!!d.enumerable,"
        "writable:d.writable!==false,value:post});s.workerHook=p.postMessage===post?'ok':'rejected';}"
        "catch(x){s.workerHook='error';push({kind:'hook-error',message:text(x&&x.message||x),time:Date.now()});}"
        "if(mp&&typeof mpo==='function'){function portPost(){attachPort(this);s.posts++;"
        "record('to-port',Number(this&&this.__bb10MessagePortDiagnosticId||0),arguments[0]);"
        "try{return mpo.apply(this,arguments);}catch(x){push({kind:'port-post-error',"
        "id:Number(this&&this.__bb10MessagePortDiagnosticId||0),"
        "message:text(x&&x.message||x),time:Date.now()});throw x;}}"
        "try{var md=Object.getOwnPropertyDescriptor(mp,'postMessage')||{};"
        "Object.defineProperty(mp,'postMessage',{configurable:md.configurable!==false,"
        "enumerable:!!md.enumerable,writable:md.writable!==false,value:portPost});"
        "s.messagePortHook=mp.postMessage===portPost?'ok':'rejected';}"
        "catch(x){s.messagePortHook='error';push({kind:'port-hook-error',"
        "message:text(x&&x.message||x),time:Date.now()});}}"
        "else s.messagePortHook='missing-postmessage';"
        "s.hook=s.workerHook==='ok'&&s.messagePortHook==='ok'?'ok':"
        "'worker:'+s.workerHook+',port:'+s.messagePortHook;})();";
    /* Debug-only, privacy-bounded pull of Telegram's own MTProto Worker log
     * ring. This is also a protocol liveness probe: getLogs is a synchronous
     * top-level Worker handler, so a timeout means messages posted after the
     * manager stall are not reaching/completing on the peer. Retain only
     * manager/port/bootstrap entries; object values are reduced to key names. */
    static const char *diagnostic_telegram_worker_log_script =
        "(function(){'use strict';if(window.top!==window||location.hostname!=='web.telegram.org'||"
        "window.__bb10TelegramWorkerLogProbe)return;"
        "var r={version:4,status:'scheduled',attempts:0,enableAttempts:0,"
        "enableStatus:'scheduled',entries:[],cryptoProbe:{"
        "startup:{status:'scheduled'},idle:{status:'scheduled'}}};"
        "window.__bb10TelegramWorkerLogProbe=r;"
        "function atom(v,n){try{return String(v==null?'':v).replace(/https?:\\/\\/[^\\s]+/g,'[url]')"
        ".replace(/[^A-Za-z0-9_ .,:;()\\[\\]{}<>\\/=+!?@#-]+/g,'_').slice(0,n||180);}catch(x){return '[unprintable]';}}"
        "function shape(v){try{if(v==null||typeof v==='number'||typeof v==='boolean')return v;"
        "if(typeof v==='string')return atom(v,180);if(typeof v==='object')return {keys:Object.keys(v).slice(0,16)};"
        "return atom(typeof v,40);}catch(x){return '[unprintable]';}}"
        "function msgid(v){try{return v&&typeof v==='object'&&"
        "(typeof v.msg_id==='string'||typeof v.msg_id==='number')?String(v.msg_id).slice(0,32):'';}catch(x){return '';}}"
        "function summarize(a){var by={},processing={},base=a.length?Number(a[0].t||0):0;"
        "function one(id){if(!id)return null;return by[id]||(by[id]={id:id});}"
        "function stamp(v){var n=Number(v||0);return n&&base?Math.max(0,n-base):0;}"
        "for(var i=0;i<a.length;i++){var e=a[i]||{},p=String(e.prefix||''),"
        "ea=Array.isArray(e.args)?e.args:[],tag=String(ea[0]||'');"
        "if(p.indexOf('[ACC-1-NET-5-C-0] [wrapApiCall]')>=0&&tag==='call'){"
        "var w=one(msgid(ea[2]));if(w){w.method=atom(ea[1],80);w.wrapMs=stamp(e.t);}}"
        "else if(p.indexOf('[ACC-1-NET-5-C-0] [sendEncryptedRequest]')>=0&&tag==='sending'){"
        "var sm=ea[1],ids=[],sid=msgid(sm);if(sid)ids.push(sid);"
        "if(sm&&Array.isArray(sm.inner))for(var si=0;si<sm.inner.length;si++)ids.push(String(sm.inner[si]).slice(0,32));"
        "for(var sj=0;sj<ids.length;sj++){var sr=one(ids[sj]);if(sr){sr.sendMs=stamp(e.t);"
        "sr.bytes=Number(ea[3]||0);sr.container=ids.length>1;}}}"
        "else if(p.indexOf('[ACC-1-NET-5-C-0] [processMessage]')>=0&&tag==='rpc result'){"
        "var rr=one(msgid(ea[2]));if(rr){rr.rpcMs=stamp(e.t);"
        "if(!rr.method&&ea[2]&&ea[2].humanReadable)rr.method=atom(ea[2].humanReadable,80);}}"
        "else if(p.indexOf('[ACC-1-API]')>=0&&tag.indexOf('Request is still processing')>=0){"
        "var pm=atom(ea[1],80),pt=Number(ea[5]||0);if(pm)processing[pm]=Math.max(processing[pm]||0,pt);}}"
        "var list=[],completed=0,unsent=0,sentWaiting=0,wrapToSend=[],sendToRpc=[];"
        "Object.keys(by).forEach(function(k){var q=by[k];if(!q.method&&!q.wrapMs)return;"
        "if(q.wrapMs&&q.sendMs)q.wrapToSendMs=Math.max(0,q.sendMs-q.wrapMs);"
        "if(q.sendMs&&q.rpcMs)q.sendToRpcMs=Math.max(0,q.rpcMs-q.sendMs);"
        "if(q.rpcMs){q.status='completed';completed++;if(q.sendToRpcMs!==undefined)sendToRpc.push(q.sendToRpcMs);}"
        "else if(q.sendMs){q.status='sent-waiting';sentWaiting++;}"
        "else{q.status='not-sent';unsent++;}"
        "if(q.wrapToSendMs!==undefined)wrapToSend.push(q.wrapToSendMs);list.push(q);});"
        "list.sort(function(x,y){return (x.wrapMs||x.sendMs||0)-(y.wrapMs||y.sendMs||0);});"
        "function stats(v){if(!v.length)return {count:0};v.sort(function(x,y){return x-y;});"
        "return {count:v.length,min:v[0],median:v[(v.length/2)|0],max:v[v.length-1]};}"
        "var active=list.filter(function(q){return q.status!=='completed';});"
        "if(active.length>96)active=active.slice(active.length-96);"
        "var done=list.filter(function(q){return q.status==='completed';});"
        "if(done.length>32)done=done.slice(done.length-32);"
        "return {base:base,total:list.length,completed:completed,notSent:unsent,"
        "sentWaiting:sentWaiting,wrapToSend:stats(wrapToSend),sendToRpc:stats(sendToRpc),"
        "active:active,completedTail:done,processingSeconds:processing};}"
        "function probeCrypto(p,c){if(!c||c.status!=='scheduled')return;"
        "c.status='running';c.started=Date.now();var input=new Uint8Array(1024),"
        "key=new Uint8Array(32),iv=new Uint8Array(32),shaStart=Date.now(),done=false,"
        "timer=setTimeout(function(){if(done)return;done=true;c.status='timeout';c.finished=Date.now();},12000);"
        "try{p.invoke('crypto',{method:'sha256',args:[input]}).then(function(v){"
        "if(done)return;c.sha256Ms=Date.now()-shaStart;c.sha256Bytes=Number(v&&v.byteLength||0);"
        "var aesStart=Date.now();return p.invoke('crypto',{method:'aes-encrypt',args:[input,key,iv]}).then(function(x){"
        "if(done)return;done=true;clearTimeout(timer);c.aes1024Ms=Date.now()-aesStart;"
        "c.aesBytes=Number(x&&x.byteLength||0);c.status='ok';c.finished=Date.now();});},"
        "function(x){if(done)return;done=true;clearTimeout(timer);c.status='sha-error';c.detail=atom(x&&x.message||x,120);});}"
        "catch(x){done=true;clearTimeout(timer);c.status='throw';c.detail=atom(x&&x.message||x,120);}}"
        "function relevant(e){try{var p=String(e&&e.prefix||''),a=e&&Array.isArray(e.args)?e.args:[];"
        "if(/MTPROTO|MP-MTPROTO|IDB|STORAGE|API|TRANSPORT|SOCKET|NET|CONNECTION|AUTH|DC|PING|SESSION/i.test(p))return true;"
        "for(var i=0;i<a.length;i++)if(typeof a[i]==='string'&&"
        "/STUCK|manager|task still|got state|PORT_|database|storage|transport|socket|network|connect|reconnect|timeout|flood/i.test(a[i]))return true;"
        "return false;}catch(x){return false;}}"
        "function finish(status,detail){r.status=status;r.detail=atom(detail||'',180);r.finished=Date.now();}"
        "function collect(){r.attempts++;var p=window.mtprotoMessagePort;"
        "if(!p||typeof p.invoke!=='function'){if(r.attempts<8){r.status='waiting-port';setTimeout(collect,2000);}"
        "else finish('missing-port','');return;}r.status='pending';var done=false,"
        "timer=setTimeout(function(){if(done)return;done=true;finish('timeout','getLogs');},12000);"
        "try{var q=p.invoke('getLogs',undefined);"
        "if(!q||typeof q.then!=='function'){clearTimeout(timer);finish('bad-return',typeof q);return;}"
        "q.then(function(v){if(done)return;done=true;clearTimeout(timer);"
        "var a=Array.isArray(v)?v:[],o=[],first=[],filtered=0;"
        "r.requestSummary=summarize(a);"
        "for(var i=0;i<a.length;i++){var e=a[i];if(!relevant(e))continue;"
        "var args=[],ea=e&&Array.isArray(e.args)?e.args:[];for(var j=0;j<ea.length&&j<12;j++)args.push(shape(ea[j]));"
        "var item={t:Number(e&&e.t||0),src:atom(e&&e.src,24),level:Number(e&&e.level||0),"
        "prefix:atom(e&&e.prefix,80),args:args};filtered++;if(first.length<16)first.push(item);"
        "o.push(item);if(o.length>16)o.shift();}"
        "r.firstEntries=first;r.entries=o;r.filteredTotal=filtered;r.total=a.length;"
        "finish('ok','filtered:'+String(filtered));},"
        "function(x){if(done)return;done=true;clearTimeout(timer);finish('error',x&&x.message||x);});}"
        "catch(x){clearTimeout(timer);finish('throw',x&&x.message||x);}}"
        "function enable(){r.enableAttempts++;var p=window.mtprotoMessagePort;"
        "if(!p||typeof p.invoke!=='function'){if(r.enableAttempts<16){r.enableStatus='waiting-port';"
        "setTimeout(enable,1000);}else{r.enableStatus='missing-port';setTimeout(collect,1000);}return;}"
        "r.enableStatus='pending';try{var q=p.invoke('setLogBufferEnabled',true);"
        "if(q&&typeof q.then==='function')q.then(function(){r.enableStatus='ok';r.enabledAt=Date.now();"
        "setTimeout(function(){probeCrypto(p,r.cryptoProbe.startup);},5000);"
        "setTimeout(function(){probeCrypto(p,r.cryptoProbe.idle);},40000);"
        "setTimeout(collect,55000);},function(x){r.enableStatus='error';r.enableDetail=atom(x&&x.message||x,120);"
        "setTimeout(collect,55000);});else{r.enableStatus='bad-return';setTimeout(collect,55000);}}"
        "catch(x){r.enableStatus='throw';r.enableDetail=atom(x&&x.message||x,120);setTimeout(collect,55000);}}"
        "setTimeout(enable,1000);})();";
    /* Diagnostics must prove that capability objects actually work. Telegram
     * exposes IndexedDB, ServiceWorker and WebCrypto feature objects even on
     * reduced ports, so `typeof` alone misclassified the empty login shell as
     * usable. Run bounded, side-effect-free operations and leave one JSON
     * object for the normal DOM probe to collect. */
    static const char *diagnostic_capability_script =
        "(function(){'use strict';if(window.top!==window||window.__bb10CapabilityProbe)return;"
        "function h(f){try{return !!f();}catch(x){return false;}}"
        "var r={version:5,started:Date.now(),localStorage:{present:h(function(){return window.localStorage;}),status:'pending'},"
        "indexedDB:{present:h(function(){return window.indexedDB;}),status:'pending',cleanupStatus:'not-started'},"
        "webCrypto:{present:h(function(){return window.crypto&&crypto.subtle;}),secureContext:!!window.isSecureContext,status:'pending'},"
        "serviceWorker:{present:h(function(){return navigator.serviceWorker;}),status:'pending'},"
        "worker:{present:typeof Worker==='function',status:'pending'},"
        "webAssembly:{present:typeof WebAssembly==='object',status:'pending'}};window.__bb10CapabilityProbe=r;"
        "function e(x){try{return String(x&&x.message||x&&x.name||x).slice(0,180);}catch(y){return '[unprintable]';}}"
        "function f(){var a=[r.localStorage,r.indexedDB,r.webCrypto,r.serviceWorker,r.worker,r.webAssembly];for(var i=0;i<a.length;i++)if(a[i].status==='pending')return;if(r.indexedDB.cleanupStatus==='pending')return;if(!r.finished)r.finished=Date.now();}"
        "var suffix=Date.now().toString(36)+Math.random().toString(36).slice(2),ls='__bb10_capability_probe__'+suffix;"
        "if(r.localStorage.present){try{localStorage.setItem(ls,'1');r.localStorage.status=localStorage.getItem(ls)==='1'?'ok':'mismatch';localStorage.removeItem(ls);}catch(x){r.localStorage.status='error';r.localStorage.error=e(x);}}else r.localStorage.status='missing';"
        "if(r.indexedDB.present){try{var n='__bb10_capability_probe__'+suffix,q=indexedDB.open(n,1);"
        "q.onupgradeneeded=function(){try{if(!q.result.objectStoreNames.contains('s'))q.result.createObjectStore('s');}catch(x){r.indexedDB.upgradeError=e(x);}};"
        "q.onsuccess=function(){r.indexedDB.status='ok';r.indexedDB.cleanupStatus='pending';try{q.result.close();var d=indexedDB.deleteDatabase(n);d.onsuccess=function(){r.indexedDB.cleanupStatus='ok';f();};d.onerror=function(){r.indexedDB.cleanupStatus='error';r.indexedDB.cleanupError=e(d.error);f();};d.onblocked=function(){r.indexedDB.cleanupStatus='blocked';f();};}catch(x){r.indexedDB.cleanupStatus='error';r.indexedDB.cleanupError=e(x);f();}};"
        "q.onerror=function(){r.indexedDB.status='error';r.indexedDB.cleanupStatus='skipped';r.indexedDB.error=e(q.error);f();};q.onblocked=function(){r.indexedDB.status='blocked';r.indexedDB.cleanupStatus='skipped';f();};}catch(x){r.indexedDB.status='error';r.indexedDB.cleanupStatus='skipped';r.indexedDB.error=e(x);}}else{r.indexedDB.status='missing';r.indexedDB.cleanupStatus='skipped';}"
        "if(r.webCrypto.present){try{var webCryptoStarted=Date.now();crypto.subtle.digest('SHA-256',new Uint8Array(1024)).then(function(v){r.webCrypto.latencyMs=Date.now()-webCryptoStarted;r.webCrypto.status=v&&v.byteLength===32?'ok':'bad-length';f();},function(x){r.webCrypto.latencyMs=Date.now()-webCryptoStarted;r.webCrypto.status='error';r.webCrypto.error=e(x);f();});}catch(x){r.webCrypto.status='error';r.webCrypto.error=e(x);}}else r.webCrypto.status='missing';"
        "if(r.serviceWorker.present&&typeof navigator.serviceWorker.getRegistrations==='function'){try{navigator.serviceWorker.getRegistrations().then(function(v){r.serviceWorker.status=Array.isArray(v)||typeof v.length==='number'?'ok':'bad-result';f();},function(x){r.serviceWorker.status='error';r.serviceWorker.error=e(x);f();});}catch(x){r.serviceWorker.status='error';r.serviceWorker.error=e(x);}}else r.serviceWorker.status=r.serviceWorker.present?'no-getRegistrations':'missing';"
        "if(r.worker.present&&window.Blob&&window.URL&&URL.createObjectURL){try{"
        "var ws=\"onmessage=function(ev){var cfg=ev&&ev.data||{},r={echo:42,secure:!!self.isSecureContext,crypto:!!self.crypto,subtle:!!(self.crypto&&self.crypto.subtle),random:'missing',digest:'pending',indexedDB:!!self.indexedDB,idbStatus:'pending',idbCleanup:'not-started',fetchPresent:typeof self.fetch==='function',fetchStatus:'pending',webSocketPresent:typeof self.WebSocket==='function',webSocketStatus:'pending'},left=4,sent=false,idbDone=false,cryptoDone=false,fetchDone=false,wsDone=false;function done(){left--;if(left<=0&&!sent){sent=true;postMessage(r);}}function finishCrypto(){if(!cryptoDone){cryptoDone=true;done();}}function finishIdb(){if(!idbDone){idbDone=true;done();}}function finishFetch(){if(!fetchDone){fetchDone=true;done();}}function finishWs(){if(!wsDone){wsDone=true;done();}}setTimeout(function(){if(sent)return;sent=true;if(r.digest==='pending')r.digest='timeout';if(r.idbStatus==='pending')r.idbStatus='timeout';if(r.idbCleanup==='pending')r.idbCleanup='timeout';if(r.fetchStatus==='pending')r.fetchStatus='timeout';if(r.webSocketStatus==='pending')r.webSocketStatus='timeout';postMessage(r);},9000);try{if(self.crypto&&self.crypto.getRandomValues){var a=new Uint8Array(4);self.crypto.getRandomValues(a);r.random='ok';}}catch(x){r.random='error:'+String(x&&x.name||x).slice(0,80);}if(r.subtle){try{var digestStarted=Date.now();self.crypto.subtle.digest('SHA-256',new Uint8Array(1024)).then(function(v){r.digestMs=Date.now()-digestStarted;r.digest=v&&v.byteLength===32?'ok':'bad-length';finishCrypto();},function(x){r.digestMs=Date.now()-digestStarted;r.digest='error:'+String(x&&x.name||x).slice(0,80);finishCrypto();});}catch(x){r.digest='error:'+String(x&&x.name||x).slice(0,80);finishCrypto();}}else{r.digest='missing';finishCrypto();}if(r.indexedDB){try{var n='__bb10_worker_capability__'+Date.now().toString(36)+Math.random().toString(36).slice(2),q=self.indexedDB.open(n,1);q.onupgradeneeded=function(){try{if(!q.result.objectStoreNames.contains('s'))q.result.createObjectStore('s');}catch(x){r.idbUpgradeError=String(x&&x.name||x).slice(0,80);}};q.onsuccess=function(){r.idbStatus='ok';try{q.result.close();r.idbCleanup='pending';var d=self.indexedDB.deleteDatabase(n);d.onsuccess=function(){r.idbCleanup='ok';finishIdb();};d.onerror=function(){r.idbCleanup='error:'+String(d.error&&d.error.name||d.error).slice(0,80);finishIdb();};d.onblocked=function(){r.idbCleanup='blocked';finishIdb();};}catch(x){r.idbCleanup='error:'+String(x&&x.name||x).slice(0,80);finishIdb();}};q.onerror=function(){r.idbStatus='error:'+String(q.error&&q.error.name||q.error).slice(0,80);r.idbCleanup='skipped';finishIdb();};q.onblocked=function(){r.idbStatus='blocked';r.idbCleanup='skipped';finishIdb();};}catch(x){r.idbStatus='error:'+String(x&&x.name||x).slice(0,80);r.idbCleanup='skipped';finishIdb();}}else{r.idbStatus='missing';r.idbCleanup='skipped';finishIdb();}if(r.fetchPresent&&cfg.fetchUrl){try{self.fetch(cfg.fetchUrl,{method:'POST',body:new Uint8Array(0),mode:'no-cors'}).then(function(v){r.fetchStatus='ok:'+String(v&&v.type||'unknown')+':'+String(v&&v.status||0);finishFetch();},function(x){r.fetchStatus='error:'+String(x&&x.name||x).slice(0,80);finishFetch();});}catch(x){r.fetchStatus='error:'+String(x&&x.name||x).slice(0,80);finishFetch();}}else{r.fetchStatus=r.fetchPresent?'no-url':'missing';finishFetch();}if(r.webSocketPresent&&cfg.wsUrl){try{var sock=new self.WebSocket(cfg.wsUrl,'binary'),wt=setTimeout(function(){if(wsDone)return;r.webSocketStatus='timeout';try{sock.close();}catch(x){}finishWs();},8000);sock.onopen=function(){clearTimeout(wt);r.webSocketStatus='ok';finishWs();try{sock.close();}catch(x){}};sock.onerror=function(x){clearTimeout(wt);r.webSocketStatus='error';finishWs();};sock.onclose=function(){clearTimeout(wt);if(!wsDone){r.webSocketStatus='closed-before-open';finishWs();}};}catch(x){r.webSocketStatus='error:'+String(x&&x.name||x).slice(0,80);finishWs();}}else{r.webSocketStatus=r.webSocketPresent?'no-url':'missing';finishWs();}}\";"
        "var u=URL.createObjectURL(new Blob([ws],{type:'text/javascript'})),w=new Worker(u),to=setTimeout(function(){r.worker.status='timeout';try{w.terminate();URL.revokeObjectURL(u);}catch(x){}f();},11000);"
        "w.onmessage=function(x){clearTimeout(to);var d=x&&x.data||{};r.worker.status=d.echo===42?'ok':'bad-message';r.worker.secureContext=!!d.secure;r.worker.cryptoPresent=!!d.crypto;r.worker.subtlePresent=!!d.subtle;r.worker.randomStatus=String(d.random||'missing').slice(0,100);r.worker.digestStatus=String(d.digest||'missing').slice(0,100);r.worker.digestLatencyMs=Number(d.digestMs||0);r.worker.indexedDBPresent=!!d.indexedDB;r.worker.indexedDBStatus=String(d.idbStatus||'missing').slice(0,100);r.worker.indexedDBCleanupStatus=String(d.idbCleanup||'missing').slice(0,100);r.worker.fetchPresent=!!d.fetchPresent;r.worker.fetchStatus=String(d.fetchStatus||'missing').slice(0,100);r.worker.webSocketPresent=!!d.webSocketPresent;r.worker.webSocketStatus=String(d.webSocketStatus||'missing').slice(0,100);try{w.terminate();URL.revokeObjectURL(u);}catch(y){}f();};"
        "w.onerror=function(x){clearTimeout(to);r.worker.status='error';r.worker.error=e(x);try{w.terminate();URL.revokeObjectURL(u);}catch(y){}f();};w.postMessage({fetchUrl:'https://venus.web.telegram.org/apiw1',wsUrl:'wss://kws2.web.telegram.org/apiws'});}catch(x){r.worker.status='error';r.worker.error=e(x);}}else r.worker.status=r.worker.present?'no-blob-url':'missing';"
        "if(r.webAssembly.present){try{var b=new Uint8Array([0,97,115,109,1,0,0,0,1,5,1,96,0,1,127,3,2,1,0,7,7,1,3,114,117,110,0,0,10,6,1,4,0,65,42,11]);WebAssembly.instantiate(b).then(function(v){var i=v&&v.instance?v.instance:v,fn=i&&i.exports&&i.exports.run;r.webAssembly.status=typeof fn==='function'&&fn()===42?'ok':'bad-result';f();},function(x){r.webAssembly.status='error';r.webAssembly.error=e(x);f();});}catch(x){r.webAssembly.status='error';r.webAssembly.error=e(x);}}else r.webAssembly.status='missing';"
        "setTimeout(function(){var a=[r.localStorage,r.indexedDB,r.webCrypto,r.serviceWorker,r.worker,r.webAssembly];for(var i=0;i<a.length;i++)if(a[i].status==='pending')a[i].status='timeout';if(r.indexedDB.cleanupStatus==='pending')r.indexedDB.cleanupStatus='timeout';f();},13000);f();})();";
    /* Debug-only, read-only Telegram storage probe. The synthetic capability
     * DB above proves that IndexedDB exists, but Telegram's manager bootstrap
     * opens its already populated common/account databases inside a Worker.
     * Probe only open + readonly getAll, record status/counts (never values),
     * and abort any unexpected upgrade so no user storage is modified. */
    static const char *diagnostic_telegram_worker_storage_script =
        "(function(){'use strict';if(window.top!==window||location.hostname!=='web.telegram.org'||"
        "window.__bb10TelegramWorkerStorageProbe)return;"
        "var r={version:1,status:'scheduled',events:[]};window.__bb10TelegramWorkerStorageProbe=r;"
        "function text(v){try{return String(v||'').replace(/[^A-Za-z0-9_.:-]+/g,'_').slice(0,100);}catch(x){return 'unprintable';}}"
        "function start(){if(typeof Worker!=='function'||!window.Blob||!window.URL||!URL.createObjectURL){r.status='unsupported';return;}"
        "r.status='running';var ws=\"onmessage=function(){function one(name,version,store){return new Promise(function(resolve){"
        "var settled=false,db=null,stage='open',timer=setTimeout(function(){finish(stage+'-timeout','');},8000);"
        "function emit(status,detail){postMessage({kind:'step',name:name,status:status,detail:detail||''});}"
        "function finish(status,detail){if(settled)return;settled=true;clearTimeout(timer);emit(status,detail);try{if(db)db.close();}catch(x){}resolve();}"
        "try{if(!self.indexedDB){finish('missing','');return;}var q=self.indexedDB.open(name,version);"
        "q.onblocked=function(){finish('open-blocked','');};"
        "q.onerror=function(){finish('open-error',String(q.error&&q.error.name||'unknown').slice(0,80));};"
        "q.onupgradeneeded=function(){try{q.transaction.abort();}catch(x){}finish('upgrade-needed-aborted','');};"
        "q.onsuccess=function(){db=q.result;emit('open-ok','stores:'+String(db.objectStoreNames.length));stage='read';"
        "try{var tx=db.transaction([store],'readonly',{durability:'relaxed'}),os=tx.objectStore(store),"
        "useGetAll=typeof os.getAll==='function',req=useGetAll?os.getAll():os.openCursor(),count=0;"
        "tx.onerror=function(){finish('transaction-error',String(tx.error&&tx.error.name||'unknown').slice(0,80));};"
        "tx.onabort=function(){finish('transaction-abort',String(tx.error&&tx.error.name||'unknown').slice(0,80));};"
        "req.onerror=function(){finish('request-error',String(req.error&&req.error.name||'unknown').slice(0,80));};"
        "req.onsuccess=function(e){if(useGetAll){var a=req.result;finish('read-ok','count:'+String(a&&typeof a.length==='number'?a.length:-1));return;}"
        "var c=e&&e.target&&e.target.result;if(c){count++;c.continue();}else finish('cursor-ok','count:'+String(count));};"
        "}catch(x){finish('transaction-throw',String(x&&x.name||x).slice(0,80));}};"
        "}catch(x){finish('open-throw',String(x&&x.name||x).slice(0,80));}});}"
        "one('tweb-common',8,'session').then(function(){return one('tweb-account-1',9,'users');}).then(function(){postMessage({kind:'done'});});};\";"
        "var u=URL.createObjectURL(new Blob([ws],{type:'text/javascript'})),w=new Worker(u),to=setTimeout(function(){"
        "r.status='timeout';try{w.terminate();URL.revokeObjectURL(u);}catch(x){}},30000);"
        "w.onmessage=function(e){var d=e&&e.data||{};if(d.kind==='step'){r.events.push({name:text(d.name),status:text(d.status),detail:text(d.detail),time:Date.now()});"
        "while(r.events.length>12)r.events.shift();return;}if(d.kind==='done'){clearTimeout(to);r.status='done';r.finished=Date.now();"
        "try{w.terminate();URL.revokeObjectURL(u);}catch(x){}}};"
        "w.onerror=function(e){clearTimeout(to);r.status='error';r.error=text(e&&e.message||'Error');"
        "try{w.terminate();URL.revokeObjectURL(u);}catch(x){}};w.postMessage(1);}"
        "setTimeout(start,12000);})();";
    /*
     * Telegram K deliberately awaits one requestAnimationFrame between
     * DOMContentLoaded and its passcode/state bootstrap. A newly committed but
     * not-yet-painting WPE page can suppress that first callback indefinitely,
     * so neither `isLocked` nor the four `state` tasks are ever sent.
     *
     * Keep native rAF as the primary path. Until the chat UI becomes visible,
     * complete callbacks that have received no native frame for 50ms from a
     * timer. Stop two seconds after #page-chats is visibly populated, with a
     * 90-second safety ceiling. The wrapper stays installed afterwards only to
     * preserve opaque cancellation IDs; its inactive path delegates directly
     * to WebKit.
     * noWorker mode is already device-proven and is intentionally untouched.
     */
    static const char *telegram_startup_raf_script =
        "(function(){'use strict';if(window.top!==window||location.hostname!=='web.telegram.org'||"
        "window.__bb10TelegramStartupRaf||location.search.indexOf('noWorker=1')>=0||"
        "typeof requestAnimationFrame!=='function')return;"
        "var nativeRaf=window.requestAnimationFrame.bind(window),"
        "nativeCancel=typeof cancelAnimationFrame==='function'?window.cancelAnimationFrame.bind(window):function(){},"
        "active=true,next=1073741824,pending={},watch=0,safety=0;"
        "var s={version:2,mode:'active',nativeCallbacks:0,fallbackCallbacks:0,"
        "scheduled:0,cancelled:0,createdAt:Date.now(),fallbackMs:50,maxActiveMs:90000};"
        "window.__bb10TelegramStartupRaf=s;"
        "function compatRaf(callback){if(!active)return nativeRaf(callback);var id=next++,item={done:false};"
        "pending[id]=item;s.scheduled++;function finish(ts,native){if(item.done)return;item.done=true;"
        "if(item.timer)clearTimeout(item.timer);delete pending[id];"
        "if(native)s.nativeCallbacks++;else s.fallbackCallbacks++;callback(ts);}"
        "item.nativeId=nativeRaf(function(ts){finish(ts,true);});"
        "item.timer=setTimeout(function(){var now=window.performance&&performance.now?"
        "performance.now():Date.now();finish(now,false);},50);return id;}"
        "function compatCancel(id){var item=pending[id];if(!item)return nativeCancel(id);"
        "item.done=true;if(item.timer)clearTimeout(item.timer);nativeCancel(item.nativeId);"
        "delete pending[id];s.cancelled++;}"
        "function stop(reason){if(!active)return;active=false;s.mode='delegate-native';"
        "s.stopReason=reason;s.deactivatedAt=Date.now();if(watch)clearInterval(watch);"
        "if(safety)clearTimeout(safety);}"
        "function checkUi(){try{var p=document.getElementById('page-chats');"
        "if(!p)return;var cs=getComputedStyle(p),text=String(p.textContent||'').replace(/\\s+/g,'');"
        "if(cs.display!=='none'&&cs.visibility!=='hidden'&&parseFloat(cs.opacity||'1')>0&&"
        "(p.children.length>0||text.length>0)){s.uiReadyAt=s.uiReadyAt||Date.now();"
        "if(!s.stopScheduled){s.stopScheduled=true;setTimeout(function(){stop('ui-visible');},2000);}}}catch(e){}}"
        "try{Object.defineProperty(window,'requestAnimationFrame',{configurable:true,writable:true,value:compatRaf});"
        "Object.defineProperty(window,'cancelAnimationFrame',{configurable:true,writable:true,value:compatCancel});"
        "watch=setInterval(checkUi,250);safety=setTimeout(function(){stop('safety-90s');},90000);}"
        "catch(e){s.mode='hook-error';s.error=String(e&&e.name||e).slice(0,80);}})();";
    /* This build deliberately omits video playback. Telegram Web K performs
     * unconditional HTMLMediaElement.canPlayType() checks and directly names
     * HTMLVideoElement even when this reduced port omits its global binding.
     * Restore only a constructor whose prototype identifies real <video>
     * elements (otherwise fail closed), and normalize missing/throwing codec
     * probes to the standards-compatible unsupported result (empty string).
     * The tiny error watch below marks the source-mapped Telegram IndexedDB
     * watchdog fault; native code decides whether a bounded reload is safe. */
    static const char *telegram_media_compat_script =
        "(function(){'use strict';if(location.hostname!=='web.telegram.org'||window.__bb10TelegramMediaCompat)return;"
        "window.__bb10TelegramMediaCompat=1;var original=document.createElement;"
        "if(!window.__bb10TelegramColdIdbWatch){window.__bb10TelegramColdIdbWatch=1;window.__bb10TelegramColdIdbFault=0;"
        "var coldFault=function(message,source,error){try{var m=String(message||(error&&error.message)||''),"
        "s=String(source||(error&&error.stack)||'');if(m.indexOf('Cannot access uninitialized variable')>=0&&"
        "s.indexOf('https://web.telegram.org/k/index-')>=0)window.__bb10TelegramColdIdbFault=1;}catch(x){}};"
        "addEventListener('error',function(e){coldFault(e.message,e.filename,e.error);},true);"
        "addEventListener('unhandledrejection',function(e){coldFault('', '', e.reason);},true);}"
        "if(typeof window.HTMLVideoElement!=='function'){try{var video=original.call(document,'video'),"
        "audio=original.call(document,'audio'),plain=original.call(document,'div'),proto=Object.getPrototypeOf(video),Ctor=proto&&proto.constructor;"
        "var valid=function(C){try{return typeof C==='function'&&video instanceof C&&!(audio instanceof C)&&!(plain instanceof C);}catch(x){return false;}};"
        "if(proto&&!valid(Ctor)){Ctor=function HTMLVideoElement(){throw new TypeError('Illegal constructor');};Ctor.prototype=proto;}"
        "if(proto&&valid(Ctor)){Object.defineProperty(window,'HTMLVideoElement',{configurable:true,writable:true,value:Ctor});"
        "window.__bb10TelegramVideoCtorCompat=Ctor===proto.constructor?'native-prototype':'prototype-bridge';}else{"
        "Ctor=function HTMLVideoElement(){throw new TypeError('Illegal constructor');};"
        "Object.defineProperty(window,'HTMLVideoElement',{configurable:true,writable:true,value:Ctor});"
        "window.__bb10TelegramVideoCtorCompat='unsupported-sentinel';}}catch(e){window.__bb10TelegramVideoCtorCompat='failed';}}"
        "document.createElement=function(name,options){var el=original.call(this,name,options),tag=String(name||'').toLowerCase();"
        "if(tag!=='video'&&tag!=='audio')return el;var probe=el.canPlayType;"
        "var safe=function(type){try{return typeof probe==='function'?(probe.call(this,type)||''):'';}catch(e){return '';}};"
        "try{el.canPlayType=safe;}catch(e){try{Object.defineProperty(el,'canPlayType',{configurable:true,value:safe});}catch(x){}}return el;};"
        "var NativeImage=window.Image,proto=window.HTMLImageElement&&HTMLImageElement.prototype,src=proto&&Object.getOwnPropertyDescriptor(proto,'src');"
        "if(typeof NativeImage==='function'&&src&&src.get&&src.set){var CompatImage=function(w,h){var img=new NativeImage(w,h);"
        "try{Object.defineProperty(img,'src',{configurable:true,get:function(){return src.get.call(img);},set:function(v){"
        "if(/^data:image\\/(?:jxl|avif);/i.test(String(v))){setTimeout(function(){var f=img.onerror;if(typeof f==='function')f.call(img,{type:'error',target:img});},0);return;}src.set.call(img,v);}});}catch(e){}return img;};"
        "CompatImage.prototype=NativeImage.prototype;try{window.Image=CompatImage;window.__bb10TelegramImageCompat=1;}catch(e){}}})();";
    static const char *touch_feedback_script =
        "(function(){'use strict';if(window.__bb10TouchFeedback)return;"
        "var active=null,timer=0,generation=0;"
        "function remove(){if(active){try{active.removeAttribute('data-bb10-touch-active');}catch(e){}active=null;}}"
        "function clear(delay){var token=++generation;if(timer){clearTimeout(timer);timer=0;}"
        "if(delay>0)timer=setTimeout(function(){if(token===generation)remove();},delay);else remove();}"
        "function actionable(n){var s='a,button,input,select,textarea,label,summary,[role=button],[onclick]';"
        "while(n&&n!==document&&n!==document.documentElement){var m=n.matches||n.webkitMatchesSelector;"
        "if(m&&m.call(n,s))return n;n=n.parentElement;}return null;}"
        "function area(r){return r&&r.width>0&&r.height>0?r.width*r.height:0;}"
        "function compact(raw,action){if(!raw||raw===action||!raw.getBoundingClientRect)return action;"
        "var ar=action.getBoundingClientRect(),aa=area(ar),n=raw,best=null,ba=0;"
        "while(n&&n!==action){if(n.getBoundingClientRect){var r=n.getBoundingClientRect(),a=area(r);"
        "if(r.width>=12&&r.height>=12&&a>ba&&a<aa*.75){best=n;ba=a;}}n=n.parentElement;}"
        "return best&&aa>4096&&aa>ba*3?best:action;}"
        "function show(raw){clear(0);var action=actionable(raw);if(!action)return false;"
        "var n=compact(raw,action);try{n.setAttribute('data-bb10-touch-active','1');active=n;return true;}catch(e){return false;}}"
        "function holdForPaint(){var token=++generation;function arm(){if(token!==generation)return;"
        "if(timer)clearTimeout(timer);timer=setTimeout(function(){if(token===generation)remove();},450);}"
        "if(window.requestAnimationFrame)requestAnimationFrame(function(){requestAnimationFrame(arm);});else setTimeout(arm,66);}"
        "window.__bb10TouchFeedback={clear:clear,showAt:function(x,y){try{return show(document.elementFromPoint(x,y));}catch(e){return false;}}};"
        "function css(){if(document.getElementById('__bb10_touch_feedback'))return;"
        "var s=document.createElement('style');s.id='__bb10_touch_feedback';"
        "s.textContent=\"[data-bb10-touch-active='1']{outline:1px solid rgba(24,160,251,.95)!important;outline-offset:1px!important;box-shadow:none!important;background-color:rgba(24,160,251,.10)!important;}\";"
        "(document.head||document.documentElement).appendChild(s);}css();"
        "document.addEventListener('click',function(e){if(show(e.target))holdForPaint();},true);"
        "document.addEventListener('dragstart',function(){clear(0);},true);})();";
    static const char *logout_fallback_script =
        "(function(){'use strict';if(window.__bb10LogoutFallback)return;window.__bb10LogoutFallback=1;"
        "function action(n){while(n&&n!==document){var t=String(n.tagName||'').toLowerCase();"
        "if(t==='a'||t==='button'||t==='input'||t==='form'||n.getAttribute&&n.getAttribute('role')==='button')return n;n=n.parentNode;}return null;}"
        "function logoutLike(n){if(!n)return false;var h='',x='';try{h=String(n.href||n.action||n.getAttribute('data-href')||'');}catch(e){}"
        "try{x=String(n.innerText||n.value||n.getAttribute('aria-label')||'').replace(/\\s+/g,' ').toLowerCase();}catch(e){}"
        "return /(?:로그아웃|log\\s*out|sign\\s*out)/i.test(x)||/(?:logout|signout)/i.test(h);}"
        "function topGo(u){try{window.top.location.href=u;}catch(e){location.href=u;}}"
        "function naver(){return /(^|\\.)naver\\.com$/i.test(location.hostname);}"
        "document.addEventListener('click',function(e){var n=action(e.target);if(!logoutLike(n))return;"
        "if(naver()){e.preventDefault();e.stopImmediatePropagation();"
        "var u='https://nid.naver.com/nidlogin.logout?returl='+encodeURIComponent('https://m.naver.com/');"
        "console.info('BB10_LOGOUT_NAV target=naver');topGo(u);return;}"
        "var h='';try{h=String(n.href||n.action||n.getAttribute('data-href')||'');}catch(x){}"
        "if(/(?:logout|signout)/i.test(h)&&/^https?:\\/\\//i.test(h)){"
        "setTimeout(function(){if(document.documentElement.contains(n))topGo(h);},1500);}},true);})();";
    static const char *google_basic_search_script =
        "(function(){'use strict';if(window.top!==window||window.__bb10GoogleBasic)return;"
        "if(!/(^|\\.)google\\.(com|co\\.kr)$/i.test(location.hostname))return;"
        "window.__bb10GoogleBasic=1;document.addEventListener('submit',function(e){"
        "var f=e.target,q=f&&f.querySelector&&f.querySelector(\"input[name='q']\");"
        "if(!q||!String(q.value||'').trim())return;var a='';"
        "try{a=String(f.action||'');}catch(x){}if(a&&a.indexOf('/search')<0)return;"
        "e.preventDefault();e.stopImmediatePropagation();"
        "location.assign('https://www.google.com/search?gbv=1&hl=ko&q='+encodeURIComponent(String(q.value).trim()));"
        "},true);})();";
    /* Google reCAPTCHA reaches JSC::mathProtoFuncMax with a null CallFrame on
     * this QNX ARM32 engine in LLInt, Baseline and DFG modes alike. Keep the
     * workaround narrow: Slack documents, their inherited about:srcdoc
     * frames, and Google/reCAPTCHA documents only. The replacement follows
     * ECMAScript Number coercion, NaN, empty-argument and signed-zero rules.
     * recaptcha-math-compat=off is an immediate rollback knob. */
    static const char *recaptcha_math_compat_script =
        "(function(){'use strict';if(window.__bb10RecaptchaMathCompat)return;"
        "var h=String(location.hostname||'').toLowerCase(),p=String(location.pathname||'');"
        "function slack(x){return x==='slack.com'||/(^|\\.)slack\\.com$/.test(x);}"
        "var ok=slack(h)||((/(^|\\.)google\\.(com|co\\.kr)$/.test(h)||/(^|\\.)recaptcha\\.net$/.test(h))&&p.indexOf('/recaptcha/')>=0);"
        "if(!ok&&(!h||location.protocol==='about:')){try{ok=slack(String(window.top.location.hostname||'').toLowerCase());}catch(e){}}"
        "if(!ok)return;var d=Object.getOwnPropertyDescriptor(Math,'max');"
        "function max(a,b){var r=-Infinity,n,i;for(i=0;i<arguments.length;i++){n=Number(arguments[i]);"
        "if(n!==n)return NaN;if(n>r||(n===0&&r===0&&1/n===Infinity))r=n;}return r;}"
        "try{Object.defineProperty(Math,'max',{configurable:d?d.configurable:true,enumerable:d?d.enumerable:false,writable:d?d.writable:true,value:max});"
        "window.__bb10RecaptchaMathCompat={version:1,scope:h||'inherited-slack'};}catch(e){window.__bb10RecaptchaMathCompat={version:1,error:String(e&&e.message||e)};}})();";
    /* The B73 page-realm Math.max replacement proved that reCAPTCHA crashes
     * in a separate Worker realm, where WebKit user scripts are not injected.
     * Hide the Worker capability only inside Google/reCAPTCHA documents so
     * its own feature detection can choose the main-thread fallback. Slack's
     * top-level Worker API and every unrelated site remain untouched. */
    static const char *recaptcha_worker_fallback_script =
        "(function(){'use strict';var h=String(location.hostname||'').toLowerCase(),p=String(location.pathname||'');"
        "var ok=((/(^|\\.)google\\.(com|co\\.kr)$/.test(h)||/(^|\\.)recaptcha\\.net$/.test(h))&&p.indexOf('/recaptcha/')>=0);"
        "if(!ok||window.__bb10RecaptchaWorkerFallback)return;var d=Object.getOwnPropertyDescriptor(window,'Worker');"
        "try{Object.defineProperty(window,'Worker',{configurable:d?d.configurable:true,enumerable:d?d.enumerable:false,writable:d?d.writable:true,value:void 0});"
        "window.__bb10RecaptchaWorkerFallback={version:1,mode:'disabled',scope:h};}catch(e){window.__bb10RecaptchaWorkerFallback={version:1,error:String(e&&e.message||e)};}})();";
    static const char *slack_captcha_probe_gate_script =
        "(function(){'use strict';window.__bb10SlackCaptchaProbeEnabled=true;})();";
    char language_script[2200];
    char recaptcha_handshake_timeout_script[2600];
    char policy_buf[24];
    char preconnect_buf[24];
    char hangul_buf[24];
    char touch_buf[24];
    char pinch_buf[24];
    char performance_buf[24];
    char capability_probe_buf[24];
    char telegram_storage_probe_buf[24];
    char scroll_indicator_buf[24];
    char telegram_retry_buf[24];
    char recaptcha_math_buf[24];
    char recaptcha_worker_buf[24];
    char recaptcha_handshake_timeout_buf[24];
    char slack_probe_buf[24];
    const char *policy_source = NULL;
    const char *preconnect_source = NULL;
    const char *hangul_source = NULL;
    const char *touch_source = NULL;
    const char *pinch_source = NULL;
    const char *performance_source = NULL;
    const char *capability_probe_source = NULL;
    const char *telegram_storage_probe_source = NULL;
    const char *scroll_indicator_source = NULL;
    const char *telegram_retry_source = NULL;
    const char *recaptcha_math_source = NULL;
    const char *recaptcha_worker_source = NULL;
    const char *recaptcha_handshake_timeout_source = NULL;
    const char *slack_probe_source = NULL;
    bool policy_enabled = true;
    bool preconnect_naver = false;
    bool performance_probe_enabled = false;
    bool capability_probe_enabled = true;
    bool telegram_storage_probe_enabled = true;
    bool telegram_retry_enabled = true;
    bool recaptcha_math_enabled = false;
    bool recaptcha_worker_disabled = false;
    int recaptcha_handshake_timeout_ms = 0;
    bool webcore_scroll_indicator =
        g_scroll_indicator_mode == BROWSER_SCROLL_INDICATOR_WEBCORE;
    bool legacy_scroll_indicator =
        g_scroll_indicator_mode == BROWSER_SCROLL_INDICATOR_LEGACY_JS;
    char *input_bridge_script = NULL;
    size_t input_bridge_length = 0;
    char input_bridge_path[768];
    const char *input_bridge_path_used = INPUT_BRIDGE_SCRIPT_FILE;
    char *integration_script = NULL;
    size_t integration_script_length = 0;
    char integration_script_path[768];
    const char *integration_script_path_used =
        BROWSER_INTEGRATION_SCRIPT_FILE;
    void *manager;
    void *content = NULL;

    if (read_config_text(LOG_DIR "/document-start-fast-policy.txt",
                "data/document-start-fast-policy.txt",
                policy_buf, sizeof(policy_buf), &policy_source)) {
        policy_enabled = strcasecmp(policy_buf, "off") != 0 && policy_buf[0] != '0';
    }
    if (read_config_text(LOG_DIR "/preconnect.txt", "data/preconnect.txt",
                preconnect_buf, sizeof(preconnect_buf), &preconnect_source)) {
        preconnect_naver = strcasecmp(preconnect_buf, "naver") == 0 ||
            browser_text_is_true(preconnect_buf);
    }
    if (read_config_text(LOG_DIR "/hangul-input.txt", "data/hangul-input.txt",
                hangul_buf, sizeof(hangul_buf), &hangul_source)) {
        g_hangul_input_feature_enabled = strcasecmp(hangul_buf, "off") != 0 &&
            hangul_buf[0] != '0';
    }
    if (read_config_text(LOG_DIR "/touch-highlight.txt", "data/touch-highlight.txt",
                touch_buf, sizeof(touch_buf), &touch_source)) {
        g_touch_highlight_enabled = strcasecmp(touch_buf, "off") != 0 &&
            touch_buf[0] != '0';
    }
    if (read_config_text(LOG_DIR "/pinch-zoom.txt", "data/pinch-zoom.txt",
                pinch_buf, sizeof(pinch_buf), &pinch_source)) {
        g_pinch_zoom_enabled = strcasecmp(pinch_buf, "off") != 0 &&
            pinch_buf[0] != '0';
    }
    /* The mode was parsed before WPE spawned its child process so the engine
     * received the compositor state-file environment. Read again only to keep
     * the diagnostic source path accurate. */
    read_config_text(LOG_DIR "/scroll-indicator.txt",
            "data/scroll-indicator.txt", scroll_indicator_buf,
            sizeof(scroll_indicator_buf), &scroll_indicator_source);
    if (g_app_diagnostics_enabled &&
            read_config_text(LOG_DIR "/performance-probe.txt",
                "data/performance-probe.txt", performance_buf,
                sizeof(performance_buf), &performance_source)) {
        performance_probe_enabled = browser_text_is_true(performance_buf);
    }
    if (read_config_text(LOG_DIR "/capability-probe.txt",
                "data/capability-probe.txt", capability_probe_buf,
                sizeof(capability_probe_buf), &capability_probe_source)) {
        capability_probe_enabled = browser_text_is_true(capability_probe_buf);
    }
    if (read_config_text(LOG_DIR "/telegram-worker-storage-probe.txt",
                "data/telegram-worker-storage-probe.txt",
                telegram_storage_probe_buf,
                sizeof(telegram_storage_probe_buf),
                &telegram_storage_probe_source)) {
        telegram_storage_probe_enabled =
            browser_text_is_true(telegram_storage_probe_buf);
    }
    if (read_config_text(LOG_DIR "/telegram-cold-idb-retry.txt",
                "data/telegram-cold-idb-retry.txt",
                telegram_retry_buf, sizeof(telegram_retry_buf),
                &telegram_retry_source)) {
        telegram_retry_enabled = strcasecmp(telegram_retry_buf, "off") != 0 &&
            strcmp(telegram_retry_buf, "0") != 0 &&
            strcasecmp(telegram_retry_buf, "disabled") != 0;
    }
    if (read_config_text(LOG_DIR "/recaptcha-math-compat.txt",
                "data/recaptcha-math-compat.txt", recaptcha_math_buf,
                sizeof(recaptcha_math_buf), &recaptcha_math_source)) {
        recaptcha_math_enabled = strcasecmp(recaptcha_math_buf, "off") != 0 &&
            strcmp(recaptcha_math_buf, "0") != 0 &&
            strcasecmp(recaptcha_math_buf, "disabled") != 0;
    }
    if (read_config_text(LOG_DIR "/recaptcha-worker-mode.txt",
                "data/recaptcha-worker-mode.txt", recaptcha_worker_buf,
                sizeof(recaptcha_worker_buf), &recaptcha_worker_source)) {
        recaptcha_worker_disabled =
            strcasecmp(recaptcha_worker_buf, "disabled") == 0 ||
            strcasecmp(recaptcha_worker_buf, "disable") == 0 ||
            strcasecmp(recaptcha_worker_buf, "no-worker") == 0;
    }
    if (read_config_text(LOG_DIR "/recaptcha-handshake-timeout-ms.txt",
                "data/recaptcha-handshake-timeout-ms.txt",
                recaptcha_handshake_timeout_buf,
                sizeof(recaptcha_handshake_timeout_buf),
                &recaptcha_handshake_timeout_source)) {
        char *end = NULL;
        long parsed = strtol(recaptcha_handshake_timeout_buf, &end, 10);
        if (end != recaptcha_handshake_timeout_buf && parsed >= 30000 &&
                parsed <= 120000)
            recaptcha_handshake_timeout_ms = (int)parsed;
    }
    g_slack_captcha_probe_enabled = false;
    if (read_config_text(LOG_DIR "/slack-captcha-probe.txt",
                "data/slack-captcha-probe.txt", slack_probe_buf,
                sizeof(slack_probe_buf), &slack_probe_source)) {
        g_slack_captcha_probe_enabled = browser_text_is_true(slack_probe_buf);
    }
    g_slack_captcha_probe_source = slack_probe_source ? slack_probe_source :
        "default-off";
    app_log("GATE9_HANGUL_INPUT enabled=%d mode=A toggle=Shift+Space source=%s",
            g_hangul_input_feature_enabled ? 1 : 0,
            hangul_source ? hangul_source : "default-on");

    if (!g_webkit_view || !g_webkit_web_view_get_user_content_manager_fn ||
            !g_webkit_user_content_manager_add_style_sheet_fn ||
            !g_webkit_user_content_manager_add_script_fn) {
        app_log("GATE6_DOCUMENT_START_POLICY unavailable view=%p manager_symbol=%p",
                g_webkit_view,
                (void *)g_webkit_web_view_get_user_content_manager_fn);
        return;
    }
    manager = g_webkit_web_view_get_user_content_manager_fn(g_webkit_view);
    if (!manager) {
        app_log("GATE6_DOCUMENT_START_POLICY unavailable manager=null");
        return;
    }

    if ((g_chrome_view_active || !g_web_address_bar_enabled) &&
            g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        static const char *external_chrome_script =
            "(function(){window.__bb10ExternalChromeView=true;})();";
        content = g_webkit_user_script_new_fn(external_chrome_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE9_EXTERNAL_CHROME_SITE_GATE installed=%d frames=top owner=%s",
                content ? 1 : 0,
                g_chrome_view_active ? "wpe" : "native");
    }

    browser_install_content_filters(manager);

    if (g_webkit_user_style_sheet_new_fn && g_webkit_user_style_sheet_unref_fn) {
        content = g_webkit_user_style_sheet_new_fn(
                webcore_scroll_indicator ? scrollbar_style_async :
                scrollbar_style_hidden, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_style_sheet_fn(manager, content);
            g_webkit_user_style_sheet_unref_fn(content);
        }
        app_log("GATE9_PAGE_SCROLLBAR mode=%s width_px=%d frames=all installed=%d source=%s",
                webcore_scroll_indicator ? "webcore" : "hidden",
                webcore_scroll_indicator ? 3 : 0, content ? 1 : 0,
                scroll_indicator_source ? scroll_indicator_source :
                "default-compositor");
    }
    if (legacy_scroll_indicator && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(scroll_indicator_script, 1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE9_SCROLL_INDICATOR installed=%d owner=legacy-js pointer_events=none",
                content ? 1 : 0);
    } else if (g_scroll_indicator_mode ==
            BROWSER_SCROLL_INDICATOR_COMPOSITOR) {
        app_log("GATE9_SCROLL_INDICATOR installed=1 owner=texturemapper-compositor pointer_events=none");
    } else {
        app_log("GATE9_SCROLL_INDICATOR installed=1 owner=webcore-main-commit pointer_events=none-or-3px-hit-strip");
    }

    snprintf(language_script, sizeof(language_script),
            "(function(){'use strict';var l='%s',ls=[l,l.split('-')[0],'en-US','en'];"
            "function d(o,n,v){try{Object.defineProperty(o,n,{configurable:true,get:function(){return v;}});return true;}catch(e){return false;}}"
            "var p=window.Navigator&&Navigator.prototype;if(!p||!d(p,'language',l))d(navigator,'language',l);"
            "if(!p||!d(p,'languages',ls))d(navigator,'languages',ls);"
            "window.__bb10BrowserLanguage=l;"
            "if(/^ko(?:-|$)/i.test(l)&&location.hostname==='nid.naver.com'&&location.pathname==='/nidlogin.login'){"
            "try{var u=new URL(location.href),v=u.searchParams.get('locale')||'';"
            "if(!sessionStorage.getItem('__bb10NaverKo')&&(!v||/^en(?:[-_]?us)?$/i.test(v))){"
            "sessionStorage.setItem('__bb10NaverKo','1');u.searchParams.set('locale','ko_KR');location.replace(u.href);return;}}catch(e){}}"
            "})();", g_browser_language);
    if (g_webkit_user_script_new_fn && g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(language_script, 1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_LANGUAGE_SCRIPT requested=%s installed=%d",
                g_browser_language, content ? 1 : 0);
    }

    /* On this ARM32 Q20 the reCAPTCHA challenge bframe becomes ready after
     * its separate MessagePort handshake rejects. The public
     * anchor-ms/execute-ms loader values do not control that promise.
     *
     * Dynamic provider iframes can execute the document-start user script
     * while their first URL is still about:blank. Do not reject installation
     * from that transient URL. Instead, classify each 10-45s timer at the
     * moment it is scheduled. Prefer the literal `reCAPTCHA Timeout`
     * callback. QNX JSC can omit source text for an optimized closure, so use
     * a second, tightly scoped match only for the current provider handshake
     * call site (recaptcha__*.js line 657) and its 15s timer. Matching every
     * 15s timer in that bundle also delays challenge housekeeping, so the
     * source line is part of the safety gate. No unrelated timer is changed.
     * This neither creates a token nor bypasses validation. */
    if (recaptcha_handshake_timeout_ms > 0 &&
            g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        snprintf(recaptcha_handshake_timeout_script,
                sizeof(recaptcha_handshake_timeout_script),
                "(function(){'use strict';"
                "if(window===window.top||window.__bb10RecaptchaHandshakeTimeout||typeof window.setTimeout!=='function')return;"
                "var n=window.setTimeout,t=%d,m={version:3,targetMs:t,candidates:0,matched:0,exact:0,stack:0,lastOriginalMs:0,lastReason:''};"
                "window.__bb10RecaptchaHandshakeTimeout=m;"
                "function scope(){var h=String(location.hostname||'').toLowerCase(),p=String(location.pathname||'');"
                "return ((/(^|\\.)google\\.[a-z.]+$/.test(h)||/(^|\\.)recaptcha\\.net$/.test(h))&&p.indexOf('/recaptcha/')>=0);}"
                "window.setTimeout=function(f,d){var v=Number(d)||0,s='',k='',x=false,q=false,a;"
                "if(typeof f!=='function'||v<10000||v>=t||!scope())return n.apply(this,arguments);"
                "a=Array.prototype.slice.call(arguments);m.candidates++;"
                "try{s=Function.prototype.toString.call(f);}catch(e){}x=s.indexOf('reCAPTCHA Timeout')>=0;"
                "if(!x&&v===15000){try{k=String((new Error()).stack||'');}catch(e){}"
                "q=/recaptcha__(?:[a-z]{2})?\\.js:657:/i.test(k);}"
                "if(x||q){m.matched++;m.exact+=x?1:0;m.stack+=q?1:0;m.lastOriginalMs=v;"
                "m.lastReason=x?'source':'stack';a[1]=t;"
                "try{window.top.postMessage({__bb10CaptchaFrame:1,provider:'recaptcha',kind:'handshake-timeout-extended',responsePresent:false,responseLength:0,detail:'from='+v+'|to='+t+'|reason='+m.lastReason,atMs:0},'*');}catch(e){}}"
                "return n.apply(this,a);};})();",
                recaptcha_handshake_timeout_ms);
        content = g_webkit_user_script_new_fn(
                recaptcha_handshake_timeout_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_RECAPTCHA_HANDSHAKE_TIMEOUT enabled=1 timeout_ms=%d installed=%d scope=recaptcha-frames source=%s",
                recaptcha_handshake_timeout_ms, content ? 1 : 0,
                recaptcha_handshake_timeout_source ?
                recaptcha_handshake_timeout_source : "config");
    } else {
        app_log("GATE5_RECAPTCHA_HANDSHAKE_TIMEOUT enabled=0 source=%s",
                recaptcha_handshake_timeout_source ?
                recaptcha_handshake_timeout_source : "default-off");
    }

    if (performance_probe_enabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(performance_probe_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE6_PERF_PROBE enabled=1 installed=%d interval_ms=1000 window_ms=30000 phase=post-load-idle source=%s kind=event-loop-delay-not-cpu",
                content ? 1 : 0,
                performance_source ? performance_source : "config-on");
    } else {
        app_log("GATE6_PERF_PROBE enabled=0 source=%s",
                performance_source ? performance_source : "default-off");
    }

    if (g_startup_timing_enabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = NULL;
        content = g_webkit_user_script_new_fn(startup_timing_observer_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        startup_timing_log("event=PAGE_TIMING_OBSERVER installed=%d frames=top timers=0",
                content ? 1 : 0);
    }

    if (g_app_diagnostics_enabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(diagnostic_error_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE6_JS_ERROR_CAPTURE installed=%d max_entries=12 frames=top",
                content ? 1 : 0);

        content = g_webkit_user_script_new_fn(diagnostic_worker_error_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE6_WORKER_ERROR_CAPTURE installed=%d errors=12 message_shapes=32 manager_pending=512 messageport=1 values=omitted frames=top scope=telegram",
                content ? 1 : 0);

        content = g_webkit_user_script_new_fn(
                diagnostic_telegram_worker_log_script, 1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE6_TELEGRAM_WORKER_LOG_PROBE installed=%d mode=enable-early-request-lifecycle-and-startup-idle-crypto-timing-private-values-omitted enable_retry_ms=1000 startup_crypto_ms=5000 idle_crypto_ms=40000 collect_delay_ms=55000 timeout_ms=12000",
                content ? 1 : 0);

        content = NULL;
        if (capability_probe_enabled) {
            content = g_webkit_user_script_new_fn(diagnostic_capability_script,
                    1, 0, NULL, NULL);
            if (content) {
                g_webkit_user_content_manager_add_script_fn(manager, content);
                g_webkit_user_script_unref_fn(content);
            }
        }
        app_log("GATE6_CAPABILITY_PROBE enabled=%d installed=%d operations=idb,webcrypto,serviceworker,worker-crypto-idb-network,wasm-execute source=%s",
                capability_probe_enabled ? 1 : 0, content ? 1 : 0,
                capability_probe_source ? capability_probe_source :
                "default-on");

        content = NULL;
        if (telegram_storage_probe_enabled) {
            content = g_webkit_user_script_new_fn(
                    diagnostic_telegram_worker_storage_script,
                    1, 0, NULL, NULL);
            if (content) {
                g_webkit_user_content_manager_add_script_fn(manager, content);
                g_webkit_user_script_unref_fn(content);
            }
        }
        app_log("GATE6_TELEGRAM_WORKER_STORAGE_PROBE enabled=%d installed=%d mode=readonly values=omitted source=%s",
                telegram_storage_probe_enabled ? 1 : 0, content ? 1 : 0,
                telegram_storage_probe_source ? telegram_storage_probe_source :
                "default-on");
    }

    if (g_webkit_user_script_new_fn && g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(telegram_startup_raf_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_TELEGRAM_STARTUP_RAF installed=%d native_first=1 fallback_ms=50 stop=ui-visible-content safety_ms=90000",
                content ? 1 : 0);

        content = g_webkit_user_script_new_fn(telegram_media_compat_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_TELEGRAM_MEDIA_COMPAT installed=%d scope=web.telegram.org result=unsupported",
                content ? 1 : 0);
    }
    if (recaptcha_math_enabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        /* ALL_FRAMES=0 is required for the cross-origin Google CAPTCHA frame
         * and Slack's inherited about:srcdoc bootstrap frame. */
        content = g_webkit_user_script_new_fn(recaptcha_math_compat_script,
                0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_RECAPTCHA_MATH_COMPAT enabled=1 installed=%d scope=slack,recaptcha frames=all source=%s",
                content ? 1 : 0,
                recaptcha_math_source ? recaptcha_math_source : "default-on");
    } else {
        app_log("GATE5_RECAPTCHA_MATH_COMPAT enabled=0 source=%s",
                recaptcha_math_source ? recaptcha_math_source : "config-off");
    }
    if (recaptcha_worker_disabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(
                recaptcha_worker_fallback_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_RECAPTCHA_WORKER mode=disabled installed=%d scope=recaptcha frames=all source=%s",
                content ? 1 : 0,
                recaptcha_worker_source ? recaptcha_worker_source : "config");
    } else {
        app_log("GATE5_RECAPTCHA_WORKER mode=native source=%s",
                recaptcha_worker_source ? recaptcha_worker_source :
                "config-native");
    }
    app_log("GATE5_SLACK_CAPTCHA_PROBE enabled=%d source=%s transport=ram-only interval_ms=%d-%d max_samples=%d input_rearm=1",
            g_slack_captcha_probe_enabled ? 1 : 0,
            g_slack_captcha_probe_source,
            SLACK_CAPTCHA_PROBE_FAST_INTERVAL_MS,
            SLACK_CAPTCHA_PROBE_INTERVAL_MS,
            SLACK_CAPTCHA_PROBE_MAX_SAMPLES);
    if (g_slack_captcha_probe_enabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = NULL;
        content = g_webkit_user_script_new_fn(
                slack_captcha_probe_gate_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_SLACK_CAPTCHA_PROBE_JS_GATE enabled=1 installed=%d frames=all",
                content ? 1 : 0);
    } else {
        app_log("GATE5_SLACK_CAPTCHA_PROBE_JS_GATE enabled=0 installed=0 frames=none");
    }
    app_log("GATE5_TELEGRAM_COLD_RETRY enabled=%d source=%s fault_samples=2 fault_interval_ms=%d monitor_ms=%d healthy_monitor_ms=%d stall_samples=%d worker_stall_samples=%d worker_pending_min=%d worker_pending_age_ms=%d bootstrap_pending_min=%d bootstrap_pending_age_ms=%d probe_timeout_ms=%d cache_clear_timeout_ms=%d max_samples=%d",
            telegram_retry_enabled ? 1 : 0,
            telegram_retry_source ? telegram_retry_source : "default-auto",
            TELEGRAM_COLD_RETRY_FAULT_SAMPLE_MS,
            TELEGRAM_COLD_RETRY_MONITOR_MS,
            TELEGRAM_COLD_RETRY_HEALTHY_MONITOR_MS,
            TELEGRAM_COLD_RETRY_STALL_SAMPLES,
            TELEGRAM_COLD_RETRY_WORKER_STALL_SAMPLES,
            TELEGRAM_COLD_RETRY_WORKER_PENDING_MIN,
            TELEGRAM_COLD_RETRY_WORKER_PENDING_AGE_MS,
            TELEGRAM_COLD_RETRY_BOOTSTRAP_PENDING_MIN,
            TELEGRAM_COLD_RETRY_BOOTSTRAP_PENDING_AGE_MS,
            TELEGRAM_COLD_RETRY_PROBE_TIMEOUT_MS,
            TELEGRAM_CACHE_CLEAR_TIMEOUT_MS,
            TELEGRAM_COLD_RETRY_MAX_SAMPLES);

    input_bridge_script = read_text_file_allocated(INPUT_BRIDGE_SCRIPT_FILE,
            INPUT_BRIDGE_SCRIPT_MAX_BYTES, &input_bridge_length);
    if (!input_bridge_script) {
        const char *package_name = package_name_from_home(getenv("HOME"));
        if (package_name && package_name[0]) {
            snprintf(input_bridge_path, sizeof(input_bridge_path),
                    "/apps/%s/native/%s", package_name, INPUT_BRIDGE_SCRIPT_FILE);
            input_bridge_script = read_text_file_allocated(input_bridge_path,
                    INPUT_BRIDGE_SCRIPT_MAX_BYTES, &input_bridge_length);
            input_bridge_path_used = input_bridge_path;
        }
    }
    if (input_bridge_script && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        /* ALL_FRAMES=0 is essential: WebKit performs the injection inside
         * every origin, so the bridge can reach cross-origin editor frames
         * without violating same-origin DOM access from the top document. */
        content = g_webkit_user_script_new_fn(input_bridge_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE9_INPUT_BRIDGE installed=%d frames=all bytes=%u path=%s",
                content ? 1 : 0, (unsigned int)input_bridge_length,
                input_bridge_path_used);
    } else {
        app_log("GATE9_INPUT_BRIDGE installed=0 errno=%d path=%s",
                errno, input_bridge_path_used);
    }
    free(input_bridge_script);

    if (g_webkit_user_script_new_fn && g_webkit_user_script_unref_fn) {
        content = NULL;
        content = g_webkit_user_script_new_fn(
                frame_white_bootstrap_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_FRAME_WHITE_BOOTSTRAP installed=%d frames=child-only payload=lightweight",
                content ? 1 : 0);
    }

    integration_script = read_text_file_allocated(
            BROWSER_INTEGRATION_SCRIPT_FILE,
            BROWSER_INTEGRATION_SCRIPT_MAX_BYTES,
            &integration_script_length);
    if (!integration_script) {
        const char *package_name = package_name_from_home(getenv("HOME"));
        if (package_name && package_name[0]) {
            snprintf(integration_script_path, sizeof(integration_script_path),
                    "/apps/%s/native/%s", package_name,
                    BROWSER_INTEGRATION_SCRIPT_FILE);
            integration_script = read_text_file_allocated(
                    integration_script_path,
                    BROWSER_INTEGRATION_SCRIPT_MAX_BYTES,
                    &integration_script_length);
            integration_script_path_used = integration_script_path;
        }
    }
    if (integration_script && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        size_t raw_length = integration_script_length;
        size_t address_removed = 0;
        size_t probe_removed = 0;
        int injected_frames = g_slack_captcha_probe_enabled ? 0 : 1;

        if (!g_web_address_bar_enabled) {
            address_removed = strip_script_section(integration_script,
                    "    /* This is deliberately inside the already-visible Site View.",
                    "    /* Telegram Web K scrolls chat lists and conversations inside nested,");
        }
        if (!g_slack_captcha_probe_enabled) {
            probe_removed = strip_script_section(integration_script,
                    "    /* CAPTCHA instrumentation is observation-only.",
                    "    /* The port intentionally has video playback disabled.");
        }
        integration_script_length = strlen(integration_script);

        /* Normal browsing injects the complete compatibility bundle only in
         * the top document. The tiny child-frame white bootstrap above keeps
         * iframe surfaces safe. Explicit Slack CAPTCHA diagnostics retain the
         * former all-frame bundle because their probes run in provider frames. */
        content = NULL;
        content = g_webkit_user_script_new_fn(integration_script,
                injected_frames, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_BROWSER_INTEGRATION installed=%d frames=%s bytes=%u raw_bytes=%u stripped_address=%u stripped_probe=%u path=%s features=progressive-white,%s,%s,youtube-list",
                content ? 1 : 0,
                injected_frames == 0 ? "all-diagnostic" : "top",
                (unsigned int)integration_script_length,
                (unsigned int)raw_length,
                (unsigned int)address_removed,
                (unsigned int)probe_removed,
                integration_script_path_used,
                g_chrome_view_active ? "external-chrome" :
                (!g_web_address_bar_enabled ? "native-chrome" :
                 "dom-address"),
                g_slack_captcha_probe_enabled ? "slack-probe" :
                "slack-probe-stripped");
    } else {
        app_log("GATE5_BROWSER_INTEGRATION installed=0 errno=%d path=%s",
                errno, integration_script_path_used);
    }
    free(integration_script);

    if (g_webkit_user_script_new_fn && g_webkit_user_script_unref_fn) {
        content = NULL;
        content = g_webkit_user_script_new_fn(logout_fallback_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE9_LOGOUT_FALLBACK installed=%d frames=all", content ? 1 : 0);
    }

    if (g_webkit_user_script_new_fn && g_webkit_user_script_unref_fn) {
        content = NULL;
        content = g_webkit_user_script_new_fn(google_basic_search_script,
                1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE9_GOOGLE_BASIC_SEARCH installed=%d params=gbv1-hlko",
                content ? 1 : 0);
    }

    if (policy_enabled && g_webkit_user_style_sheet_new_fn &&
            g_webkit_user_style_sheet_unref_fn && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        /* enum values in WPE 2.40.5: ALL_FRAMES=0, TOP_FRAME=1;
         * USER_STYLE_LEVEL=0; DOCUMENT_START=0. */
        content = g_webkit_user_style_sheet_new_fn(fast_style, 1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_style_sheet_fn(manager, content);
            g_webkit_user_style_sheet_unref_fn(content);
        }
        content = g_webkit_user_script_new_fn(font_preload_script, 1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE6_DOCUMENT_START_POLICY enabled=1 font=MalgunGothic motion=site-default font_preload=remove source=%s",
                policy_source ? policy_source : "default-on");
    } else {
        app_log("GATE6_DOCUMENT_START_POLICY enabled=0 source=%s",
                policy_source ? policy_source : "config-off");
    }

    if (preconnect_naver && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        content = g_webkit_user_script_new_fn(naver_preconnect_script, 1, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE5_PRECONNECT profile=naver hosts=2 installed=%d source=%s",
                content ? 1 : 0,
                preconnect_source ? preconnect_source : "default");
        startup_timing_log("event=PRECONNECT_CONFIG profile=naver host_scope=naver.com installed=%d source=%s",
                content ? 1 : 0,
                preconnect_source ? preconnect_source : "config");
    } else {
        app_log("GATE5_PRECONNECT profile=off hosts=0 source=%s",
                preconnect_source ? preconnect_source : "default-off");
        startup_timing_log("event=PRECONNECT_CONFIG profile=off installed=0 source=%s",
                preconnect_source ? preconnect_source : "default-off");
    }

    if (g_touch_highlight_enabled && g_webkit_user_script_new_fn &&
            g_webkit_user_script_unref_fn) {
        /* ALL_FRAMES=0: iframe-hosted login/editor controls need the same
         * visual click feedback as the top document. */
        content = g_webkit_user_script_new_fn(touch_feedback_script, 0, 0, NULL, NULL);
        if (content) {
            g_webkit_user_content_manager_add_script_fn(manager, content);
            g_webkit_user_script_unref_fn(content);
        }
        app_log("GATE9_TOUCH_HIGHLIGHT enabled=1 installed=%d source=%s",
                content ? 1 : 0, touch_source ? touch_source : "default-on");
    } else {
        app_log("GATE9_TOUCH_HIGHLIGHT enabled=0 source=%s",
                touch_source ? touch_source : "config-off");
    }
    app_log("GATE9_PINCH_ZOOM enabled=%d mode=screen-compositor min_pct=100 max_pct=300 source=%s",
            g_pinch_zoom_enabled ? 1 : 0,
            pinch_source ? pinch_source : "default-on");
}

/* b85/b100: product-page lightening fallback. Network ad/tracker blocking is
 * now handled before dispatch by WebKit's compiled content filter. This small
 * script keeps media quiescent and single-tab navigation intact without a
 * permanent whole-DOM observer or site-specific selectors. */
static void browser_apply_fast_page_policy(const char *reason)
{
    static const char *script =
        "(function(){try{"
        "var d=document,h=d.head||d.documentElement,s=d.getElementById('__bb10_fast_policy');"
        "if(!s&&h){s=d.createElement('style');s.id='__bb10_fast_policy';"
        "s.textContent=\"html,body,button,input,textarea,select{font-family:'Malgun Gothic',Arial,sans-serif!important;}"
        "video:not([controls]),audio:not([controls]){display:none!important;}\";h.appendChild(s);}"
        "var q=d.querySelectorAll(\"link[rel='preload'][as='font']\");"
        "for(var i=0;i<q.length;i++){if(q[i].parentNode)q[i].parentNode.removeChild(q[i]);}"
        "q=d.querySelectorAll('video,audio');"
        "for(i=0;i<q.length;i++){try{q[i].autoplay=false;q[i].preload='none';q[i].pause();}catch(x){}}"
        "if(!window.__bb10_single_tab_nav){window.__bb10_single_tab_nav=1;"
        "d.addEventListener('click',function(ev){var n=ev.target;"
        "while(n&&n!==d&&String(n.tagName).toLowerCase()!=='a')n=n.parentNode;"
        "if(n&&String(n.target).toLowerCase()==='_blank')n.target='_self';},true);}"
        "window.open=function(u){if(u){window.location.assign(String(u));return window;}return null;};"
        "}catch(e){}})();";

    if (!g_webkit_view || !g_webkit_web_view_run_javascript_fn) {
        app_log("GATE6_FAST_PAGE_POLICY unavailable reason=%s view=%p run_js=%p",
                reason ? reason : "unknown", g_webkit_view,
                (void *)g_webkit_web_view_run_javascript_fn);
        return;
    }

    g_webkit_web_view_run_javascript_fn(g_webkit_view, script, NULL, NULL, NULL);
    app_log("GATE6_FAST_PAGE_POLICY applied reason=%s font=MalgunGothic motion=site-default webfont_preload=remove media=defer ads=network-filter single_tab=1",
            reason ? reason : "unknown");
}

static void browser_startup_timing_finished_cb(void *source_object, void *result,
        void *user_data)
{
    g_error_compat_t *error = NULL;
    void *javascript_result = NULL;
    void *value = NULL;
    char *text = NULL;
    unsigned int generation = (unsigned int)(uintptr_t)user_data;

    if (!g_webkit_web_view_run_javascript_finish_fn ||
            !g_webkit_javascript_result_get_js_value_fn ||
            !g_jsc_value_to_string_fn) {
        startup_timing_log("event=PAGE_TIMING_FAILED generation=%u reason=api-unavailable",
                generation);
        return;
    }
    javascript_result = g_webkit_web_view_run_javascript_finish_fn(
            source_object, result, (void **)&error);
    if (!javascript_result) {
        startup_timing_log("event=PAGE_TIMING_FAILED generation=%u error_code=%d message=%s",
                generation, error ? error->code : 0,
                (error && error->message) ? error->message : "unknown");
        return;
    }
    value = g_webkit_javascript_result_get_js_value_fn(javascript_result);
    if (value) {
        text = g_jsc_value_to_string_fn(value);
    }
    startup_timing_log("event=PAGE_TIMING generation=%u current_generation=%u data=%s",
            generation, g_browser_navigation_generation,
            text && text[0] ? text : "(empty)");
    if (text && g_g_free_fn) {
        g_g_free_fn(text);
    }
    if (g_webkit_javascript_result_unref_fn) {
        g_webkit_javascript_result_unref_fn(javascript_result);
    }
}

/* One query after load-finished replaces the 500ms FCP polling, 250ms event
 * loop probe and full waterfall while producing comparable P0 numbers. */
static void browser_probe_startup_timing(void)
{
    static const char *timing_js =
        "(function(){try{var t=performance.timing||{},nav=t.navigationStart||0;"
        "var s=window.__bb10StartupTiming||{},p=performance.getEntriesByType?performance.getEntriesByType('paint'):[];"
        "var fp=typeof s.firstPaintMs==='number'?s.firstPaintMs:-1;"
        "var fcp=typeof s.firstContentfulPaintMs==='number'?s.firstContentfulPaintMs:-1;"
        "for(var i=0;i<p.length;i++){if(p[i].name==='first-paint')fp=Math.round(p[i].startTime);"
        "if(p[i].name==='first-contentful-paint')fcp=Math.round(p[i].startTime);}"
        "var r=performance.getEntriesByType?performance.getEntriesByType('resource'):[],x=0;"
        "for(i=0;i<r.length;i++)x+=(r[i].transferSize||0);"
        "return JSON.stringify({firstPaintMs:fp,firstContentfulPaintMs:fcp,"
        "domContentMs:t.domContentLoadedEventEnd>0?t.domContentLoadedEventEnd-nav:-1,"
        "loadEventMs:t.loadEventEnd>0?t.loadEventEnd-nav:-1,resourceCount:r.length,"
        "transferKB:Math.round(x/1024)});}catch(e){return 'ERR:'+String(e&&e.message||e);}})()";

    if (!g_startup_timing_enabled || !g_webkit_view ||
            !g_webkit_web_view_run_javascript_fn) {
        return;
    }
    g_webkit_web_view_run_javascript_fn(g_webkit_view, timing_js, NULL,
            browser_startup_timing_finished_cb,
            (void *)(uintptr_t)g_browser_navigation_generation);
}

static void webkit_load_changed_cb(void *web_view, int load_event, void *user_data)
{
    char log_uri[BROWSER_URL_LEN];

    (void)user_data;
    app_log("webkit load-changed view=%p event=%d", web_view, load_event);

    if (web_view == g_chrome_webkit_view) {
        if (load_event == 0) {
            g_chrome_view_ready = false;
        } else if (load_event == 3) {
            g_chrome_view_ready = true;
            app_log("GATE9_CHROME_VIEW_READY view=%p size=%dx%d zorder=%d",
                    web_view, CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT,
                    CHROME_VIEW_ZORDER);
            browser_chrome_sync();
        }
        return;
    }

    if (g_state.browser_ready && web_view == g_webkit_view) {
        browser_refresh_uri(&g_state, web_view);
        browser_refresh_title(&g_state);
        browser_uri_for_log(g_state.browser_committed_url,
                log_uri, sizeof(log_uri));
        if (load_event == 0) {
            browser_end_input_streams(&g_state, false, "navigation-start");
            /* A stale Screen source crop from pinch zoom must never survive
             * into a new loading scene. Otherwise a 240x240 source region can
             * be expanded over the full 720x720 destination and look like a
             * loading-time image/viewport stretch. */
            browser_reset_screen_magnifier(&g_state, "navigation-start");
            g_state.browser_touch_active = false;
            g_state.browser_touch_moved = false;
            g_state.browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
            g_state.browser_touch_axis_samples = 0;
            g_state.browser_touch_chrome_direction_decided = false;
            g_state.browser_trackpad_scroll_active = false;
            g_state.browser_trackpad_fraction_y = 0.0;
            g_state.browser_trackpad_velocity_y = 0.0;
            g_state.browser_trackpad_last_step_ms = 0;
            g_state.browser_trackpad_chrome_accum_y = 0;
            g_state.browser_pinch_active = false;
            g_state.browser_pinch_block_until_release = false;
            memset(g_state.browser_touch_slot_down, 0,
                    sizeof(g_state.browser_touch_slot_down));
            browser_stop_kinetic_scroll(&g_state, false);
            g_state.browser_last_web_point_valid = false;
            g_browser_navigation_generation++;
            if (g_state.browser_telegram_cache_clear_pending) {
                g_state.browser_telegram_cache_clear_pending = false;
                g_state.browser_telegram_cache_clear_due_ms = 0;
                app_log("GATE5_TELEGRAM_CACHE_CLEAR action=cancel reason=navigation-start generation=%u",
                        g_state.browser_telegram_cache_clear_generation);
            }
            browser_reset_slack_captcha_probe(&g_state, "navigation-start");
            g_state.browser_telegram_retry_due_ms = 0;
            g_state.browser_telegram_retry_generation =
                g_browser_navigation_generation;
            g_state.browser_telegram_retry_fault_checks = 0;
            g_state.browser_telegram_retry_stall_checks = 0;
            g_state.browser_telegram_retry_worker_stall_checks = 0;
            g_state.browser_telegram_retry_samples = 0;
            g_state.browser_telegram_retry_pending = false;
            g_state.browser_telegram_retry_pending_started_ms = 0;
            g_timing_navigation_started_ms = now_ms();
            startup_timing_log("event=NAV_START generation=%u uri=%s free_mb=%lld",
                    g_browser_navigation_generation,
                    log_uri,
                    device_free_memory_mb());
            browser_live_benchmark_navigation_state("started", "load-start",
                    g_browser_navigation_generation,
                    g_state.browser_committed_url, false);
            g_idle_prepaint_ready = false;
            g_loading_surface_ready = false;
            browser_publish_scroll_metadata();
            g_state.browser_engine_parked = false;
            browser_prepare_navigation_cover("load-start",
                    g_progressive_white_loading_enabled);
            g_state.browser_load_in_progress = true;
            g_state.browser_load_progress_pct = 5;
            g_state.browser_last_progress_refresh_ms = 0;
            g_state.browser_load_timed_out = false;
            g_state.browser_load_committed = false;
            g_state.browser_perf_followup_due_ms = 0;
            g_state.browser_dom_probes = 0;
            g_state.browser_last_dom_probe_ms = 0;
            g_state.browser_last_heartbeat_ms = 0;
            g_state.browser_editor_active = false;
            g_state.browser_editor_rich = false;
            /* Every navigation owns a fresh timeout/progress clock. b93 kept
             * the first navigation timestamp and reported immediate 120s
             * timeouts on later clicks. */
            g_state.browser_load_started_ms = now_ms();
            browser_ensure_loading_small_tab(&g_state,
                    "main-frame-load-start");
            browser_reserve_loading_chrome_inset(&g_state,
                    "main-frame-load-start");
            set_browser_status(&g_state, "Started %s",
                    g_state.browser_committed_url[0] ? g_state.browser_committed_url : "(unknown)");
            browser_chrome_sync();
        } else if (load_event == 2) {
            g_state.browser_load_committed = true;
            browser_reserve_loading_chrome_inset(&g_state,
                    "main-frame-load-committed");
            /* COMMITTED can be an uninitialised black Screen buffer.  Keep
             * surface_ready false until the document-start visual-content
             * gate (or load-finished) has survived two animation frames. */
            g_loading_surface_ready = false;
            browser_publish_scroll_metadata();
            /* COMMITTED is only a new renderer target, not proof of a painted
             * pixel. Keep the native white cover until the document visual
             * gate, FCP probe, or load-finished fallback retires it. */
            startup_timing_log("event=NAV_COMMIT generation=%u nav_ms=%lld uri=%s free_mb=%lld",
                    g_browser_navigation_generation,
                    g_timing_navigation_started_ms > 0 ?
                    now_ms() - g_timing_navigation_started_ms : -1,
                    log_uri,
                    device_free_memory_mb());
            browser_live_benchmark_navigation_state("committed", "load-commit",
                    g_browser_navigation_generation,
                    g_state.browser_committed_url, false);
            if (g_state.browser_load_progress_pct < 50) {
                g_state.browser_load_progress_pct = 50;
                g_native_overlay_dirty = true;
            }
            set_browser_status(&g_state, "Committed");
            if (g_app_diagnostics_enabled) {
                app_log("GATE8_COMMIT_BEGIN url=%s title_length=%zu freemem_mb=%lld mode=%s",
                        log_uri,
                        strlen(g_state.browser_title),
                        device_free_memory_mb(),
                        browser_mode_name(g_state.browser_mode));
            }
            browser_apply_fast_page_policy("committed");
            browser_arm_slack_captcha_probe(&g_state);
            browser_chrome_sync();
            if (g_app_diagnostics_enabled) {
                app_log("GATE8_COMMIT_PROBE_DEFERRED url=%s title_length=%zu freemem_mb=%lld",
                        log_uri,
                        strlen(g_state.browser_title),
                        device_free_memory_mb());
            }
        } else if (load_event == 3) {
            if (g_loading_cover_failed) {
                app_log("GATE0_LOADING_COVER_KEEP reason=failed-navigation-terminal");
                return;
            }
            if (!g_state.browser_load_committed) {
                app_log("GATE5_LOAD_FINISHED_IGNORED reason=terminal-before-commit");
                browser_live_benchmark_navigation_state("failed",
                        "terminal-before-commit",
                        g_browser_navigation_generation,
                        g_state.browser_committed_url, true);
                return;
            }
            g_state.browser_load_in_progress = false;
            g_state.browser_load_progress_pct = 100;
            g_state.browser_last_load_finish_ms = now_ms();
            g_state.browser_perf_followup_due_ms = g_app_diagnostics_enabled ?
                g_state.browser_last_load_finish_ms + 10000 : 0;
            if (g_state.browser_governor_interaction_grace_until_ms <
                    g_state.browser_last_load_finish_ms + BROWSER_GOV_POST_LOAD_GRACE_MS) {
                g_state.browser_governor_interaction_grace_until_ms =
                    g_state.browser_last_load_finish_ms + BROWSER_GOV_POST_LOAD_GRACE_MS;
            }
            g_state.browser_repaint_nudge_pending = true;
            g_state.browser_post_load_probes = 0;
            g_state.browser_load_timed_out = false;
            g_state.browser_load_committed = true;
            /* The visible area and critical resources have priority until
             * load-finished. From here the engine may retain completed tiles
             * and paint farther viewports one tile at a time while idle. */
            g_idle_prepaint_ready = true;
            browser_request_loading_cover_retire("load-finished", 0);
            set_browser_status(&g_state, "Loaded %s",
                    g_state.browser_title[0] ? g_state.browser_title : "(untitled)");
            app_log("GATE5_LOAD_FINISHED title_length=%zu url=%s",
                    strlen(g_state.browser_title),
                    log_uri);
            startup_timing_log("event=NAV_LOAD_FINISHED generation=%u nav_ms=%lld uri=%s free_mb=%lld",
                    g_browser_navigation_generation,
                    g_timing_navigation_started_ms > 0 ?
                    now_ms() - g_timing_navigation_started_ms : -1,
                    log_uri,
                    device_free_memory_mb());
            browser_live_benchmark_navigation_state("finished", "load-finished",
                    g_browser_navigation_generation,
                    g_state.browser_committed_url, true);
            app_log("GATE9_POST_LOAD_GRACE ms=%d soft_suspend_mb=%d hard_guard_mb=%d",
                    BROWSER_GOV_POST_LOAD_GRACE_MS, browser_governor_suspend_mb(),
                    g_state.browser_mem_guard_mb);
            browser_apply_fast_page_policy("load-finished");
            if (g_app_diagnostics_enabled) {
                /* Heavy Debug probes run from the 10s follow-up only after
                 * two seconds with no touch/trackpad/scroll activity. */
                app_log("GATE6_LOAD_FINISHED_PROBES_DEFERRED due_ms=%lld",
                        g_state.browser_perf_followup_due_ms);
            }
            browser_probe_startup_timing();
            browser_enter_fullscreen_after_load(&g_state);
            browser_chrome_sync();
            if (!g_state.browser_telegram_retry_attempted &&
                    browser_url_is_telegram_web(
                        g_state.browser_committed_url)) {
                const char *retry_source = NULL;
                if (browser_telegram_cold_retry_enabled(&retry_source)) {
                    g_state.browser_telegram_retry_generation =
                        g_browser_navigation_generation;
                    g_state.browser_telegram_retry_fault_checks = 0;
                    g_state.browser_telegram_retry_stall_checks = 0;
                    g_state.browser_telegram_retry_worker_stall_checks = 0;
                    g_state.browser_telegram_retry_samples = 0;
                    g_state.browser_telegram_retry_pending = false;
                    g_state.browser_telegram_retry_pending_started_ms = 0;
                    g_state.browser_telegram_retry_due_ms =
                        now_ms() + TELEGRAM_COLD_RETRY_FAULT_SAMPLE_MS;
                    app_log("GATE5_TELEGRAM_COLD_RETRY action=armed generation=%u source=%s",
                            g_browser_navigation_generation,
                            retry_source ? retry_source : "default-auto");
                } else {
                    app_log("GATE5_TELEGRAM_COLD_RETRY action=disabled source=%s",
                            retry_source ? retry_source : "config-off");
                }
            }
        }
    }
}

static int webkit_load_failed_cb(void *web_view,
        int load_event,
        const char *failing_uri,
        g_error_compat_t *error,
        void *user_data)
{
    bool cancelled = error && error->code == 302;
    char log_uri[BROWSER_URL_LEN];

    (void)user_data;
    browser_uri_for_log(failing_uri, log_uri, sizeof(log_uri));
    app_log("webkit load-failed view=%p event=%d uri=%s error_domain=%u error_code=%d message_present=%d",
            web_view,
            load_event,
            log_uri,
            error ? error->domain : 0,
            error ? error->code : 0,
            error && error->message && error->message[0] ? 1 : 0);
    if (web_view == g_chrome_webkit_view) {
        g_chrome_view_ready = false;
        app_log("GATE9_CHROME_VIEW_FAILED uri=%s message_present=%d",
                log_uri,
                error && error->message && error->message[0] ? 1 : 0);
        return 0;
    }
    if (cancelled) {
        /* A superseded navigation emits load-failed before the replacement
         * starts. It must not retire the replacement's opaque cover. */
        app_log("GATE5_LOAD_CANCELLED_IGNORED uri=%s", log_uri);
        if (g_state.browser_ready && web_view == g_webkit_view) {
            browser_live_benchmark_navigation_cancelled(
                    g_browser_navigation_generation, failing_uri);
        }
        return 0;
    }
    startup_timing_log("event=NAV_FAILED generation=%u nav_ms=%lld load_event=%d error_code=%d uri=%s",
            g_browser_navigation_generation,
            g_timing_navigation_started_ms > 0 ?
            now_ms() - g_timing_navigation_started_ms : -1,
            load_event, error ? error->code : 0,
            log_uri);
    if (g_state.browser_ready && web_view == g_webkit_view) {
        browser_live_benchmark_navigation_state("failed", "load-failed",
                g_browser_navigation_generation, failing_uri, true);
        /* A real failure has no valid replacement surface. Keep the native
         * white cover and its status text above the child rather than
         * revealing the backend's black clear color. */
        browser_end_input_streams(&g_state, false, "load-failed");
        g_idle_prepaint_ready = false;
        g_loading_surface_ready = false;
        browser_reset_loading_cover_retire();
        browser_publish_scroll_motion(0);
        g_state.browser_load_in_progress = false;
        g_state.browser_load_progress_pct = 0;
        g_loading_cover_visible = true;
        g_loading_cover_retired = false;
        g_loading_cover_failed = true;
        g_loading_paint_probe_pending = false;
        browser_set_native_overlay_alpha(255, "load-failed-white-cover");
        g_native_overlay_dirty = true;
        set_browser_status(&g_state, "Load failed: %s",
                (error && error->message) ? error->message : "unknown");
        app_log("GATE5_LOAD_FAILED uri=%s message_present=%d",
                log_uri,
                error && error->message && error->message[0] ? 1 : 0);
    }
    return 0;
}

static int webkit_load_failed_with_tls_errors_cb(void *web_view,
        const char *failing_uri,
        void *certificate,
        unsigned int tls_errors,
        void *user_data)
{
    char log_uri[BROWSER_URL_LEN];

    (void)user_data;
    browser_uri_for_log(failing_uri, log_uri, sizeof(log_uri));
    app_log("webkit load-failed-with-tls-errors view=%p uri=%s certificate=%p tls_errors=0x%x returning_ignore=1",
            web_view,
            log_uri,
            certificate,
            tls_errors);
    if (g_state.browser_ready && web_view == g_webkit_view) {
        set_browser_status(&g_state, "TLS warning ignored: 0x%x", tls_errors);
        app_log("GATE5_TLS_WARNING uri=%s tls_errors=0x%x",
                log_uri, tls_errors);
    }
    return 1;
}

static void browser_check_load_timeout(app_state_t *state)
{
    long long elapsed;

    if (!state->browser_ready || !state->browser_load_in_progress ||
            state->browser_load_timed_out || state->browser_load_started_ms <= 0) {
        return;
    }

    elapsed = now_ms() - state->browser_load_started_ms;
    if (elapsed < BROWSER_LOAD_TIMEOUT_MS) {
        return;
    }

    state->browser_load_timed_out = true;
    browser_live_benchmark_navigation_state("failed", "load-timeout",
            g_browser_navigation_generation,
            state->browser_committed_url, true);
    set_browser_status(state, "Still loading after %ds: %s",
            BROWSER_LOAD_TIMEOUT_MS / 1000,
            state->browser_committed_url[0] ? state->browser_committed_url : "(unknown)");
    app_log("GATE6_LOAD_TIMEOUT_NONDESTRUCTIVE elapsed_ms=%lld url=%s title_length=%zu committed=%d mode=%s",
            elapsed,
            BROWSER_LOG_URI(state->browser_committed_url),
            strlen(state->browser_title),
            state->browser_load_committed ? 1 : 0,
            browser_mode_name(state->browser_mode));
    browser_probe_dom("timeout-nondestructive");
}

static void browser_recover_after_web_process_death(const char *cause)
{
    app_state_t *state = &g_state;
    const char *url = state->browser_committed_url[0] ?
        state->browser_committed_url : BROWSER_DEFAULT_URL;
    long long now = now_ms();

    /* The renderer is already dead: clear local phase/touch ownership without
     * dispatching an End/UP into a stale backend. */
    browser_abandon_input_streams(state, "web-process-death");
    state->browser_load_in_progress = false;
    state->browser_load_committed = false;
    state->browser_page_suspended = false;
    state->browser_engine_parked = true;
    g_loading_cover_visible = true;
    g_loading_cover_retired = false;
    g_loading_surface_ready = false;
    browser_reset_loading_cover_retire();
    g_loading_cover_started_ms = 0;
    g_loading_paint_probe_pending = false;
    g_native_overlay_dirty = true;

    /* Loading the crash page relaunches the WebProcess; if that relaunch also
     * dies, an unbounded loop respawns the process several times a second.
     * Allow only a couple of automatic recoveries per minute, then stop and
     * leave recovery to an explicit user action (R key). */
    if (state->browser_recover_window_start_ms <= 0 ||
            now - state->browser_recover_window_start_ms >= BROWSER_RECOVER_WINDOW_MS) {
        state->browser_recover_window_start_ms = now;
        state->browser_recover_count = 0;
    }
    state->browser_recover_count++;

    set_browser_status(state, "WebProcess died (%s)", cause);
    app_log("WEB_PROCESS_DEAD_FINAL cause=%s url=%s mode=%s freemem_mb=%lld recover_count=%d",
            cause, BROWSER_LOG_URI(url), browser_mode_name(state->browser_mode),
            device_free_memory_mb(), state->browser_recover_count);

    if (state->browser_recover_count > BROWSER_RECOVER_MAX_PER_WINDOW) {
        set_browser_status(state, "WebProcess crash loop: press R to retry");
        app_log("GATE9_RECOVER_BACKOFF count=%d window_ms=%d",
                state->browser_recover_count, BROWSER_RECOVER_WINDOW_MS);
        return;
    }

    /* b47: the overnight logs show the phone kernel-resets at the moment a
     * REPLACEMENT WebProcess brings up its GL context against the driver the
     * previous process just poisoned (the 02:07 run died mid
     * ProcessLauncher::create). Never respawn automatically after a crash:
     * park with a status line and let the user decide (R). auto-recover.txt
     * = on restores the old behavior. */
    if (!state->browser_auto_recover) {
        set_browser_status(state, "Web engine stopped (%s) - press R to reload", cause);
        app_log("GATE9_RECOVER_PARKED cause=%s (auto-recover off; press R)", cause);
        return;
    }

    if (g_webkit_view && g_webkit_web_view_load_html_fn) {
        g_webkit_web_view_load_html_fn(g_webkit_view,
                "<!doctype html><meta charset='utf-8'>"
                "<title>BB10Browser WebProcess Crash</title>"
                "<body style='font:26px sans-serif;padding:32px;'>"
                "<h1 style='color:#b00020;'>Web process crashed</h1>"
                "<p>JavaScript stayed enabled. "
                "Press R to retry, or J to change the JavaScript mode manually.</p>",
                "about:blank");
    }
}

static void webkit_web_process_terminated_cb(void *web_view, int reason, void *user_data)
{
    const char *reason_name = reason == 0 ? "crashed" :
        reason == 1 ? "exceeded-memory-limit" :
        reason == 2 ? "terminated-by-api" : "unknown";

    (void)user_data;
    app_log("GATE7_WEB_PROCESS_TERMINATED view=%p reason=%d name=%s freemem_mb=%lld",
            web_view, reason, reason_name, device_free_memory_mb());
    startup_timing_log("event=WEB_PROCESS_TERMINATED generation=%u reason=%d name=%s free_mb=%lld",
            g_browser_navigation_generation, reason, reason_name,
            device_free_memory_mb());

    if (web_view == g_chrome_webkit_view) {
        g_chrome_view_ready = false;
        app_log("GATE9_CHROME_VIEW_TERMINATED reason=%d name=%s site_preserved=1",
                reason, reason_name);
        return;
    }

    if (g_state.browser_ready && web_view == g_webkit_view) {
        browser_live_benchmark_navigation_state("failed",
                "web-process-terminated", g_browser_navigation_generation,
                g_state.browser_committed_url, true);
        browser_recover_after_web_process_death(reason_name);
    }
}

/* Screen lock moves the whole application into QNX's APS stop partition.
 * A long-running modern page can therefore return with less free RAM than
 * the historical 680/720MB band even though it is still healthy. Keep the
 * soft governor configurable and leave the independent 300MB hard guard as
 * the final safety net. */
static int browser_governor_suspend_mb(void)
{
    static int cached = BROWSER_GOV_SUSPEND_DEFAULT_MB;
    static long long last_read_ms;

    if (now_ms() - last_read_ms >= 5000) {
        char buf[24];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/memory-soft-suspend-mb.txt",
                    "data/memory-soft-suspend-mb.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (end != buf && parsed >= 400 && parsed <= 900)
                cached = (int)parsed;
        }
    }
    return cached;
}

static int browser_governor_resume_mb(void)
{
    static int cached = BROWSER_GOV_RESUME_DEFAULT_MB;
    static long long last_read_ms;
    int suspend_mb = browser_governor_suspend_mb();

    if (now_ms() - last_read_ms >= 5000) {
        char buf[24];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/memory-soft-resume-mb.txt",
                    "data/memory-soft-resume-mb.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (end != buf && parsed >= 420 && parsed <= 1024)
                cached = (int)parsed;
        }
    }
    if (cached < suspend_mb + 20)
        return suspend_mb + 20;
    return cached;
}

static int browser_governor_cache_clear_mb(void)
{
    static int cached = BROWSER_GOV_CACHE_CLEAR_DEFAULT_MB;
    static long long last_read_ms;
    int suspend_mb = browser_governor_suspend_mb();

    if (now_ms() - last_read_ms >= 5000) {
        char buf[24];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/memory-cache-clear-mb.txt",
                    "data/memory-cache-clear-mb.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (end != buf && parsed >= 420 && parsed <= 1024)
                cached = (int)parsed;
        }
    }
    if (cached < suspend_mb + 20)
        return suspend_mb + 20;
    return cached;
}

static int browser_foreground_resume_grace_ms(void)
{
    static int cached = BROWSER_GOV_FOREGROUND_GRACE_DEFAULT_MS;
    static long long last_read_ms;

    if (now_ms() - last_read_ms >= 5000) {
        char buf[24];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/foreground-resume-grace-ms.txt",
                    "data/foreground-resume-grace-ms.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (end != buf && parsed >= 0 && parsed <= 120000)
                cached = (int)parsed;
        }
    }
    return cached;
}

static void browser_governor_suspend_page(app_state_t *state, long long free_mb)
{
    if (state->browser_engine_parked || state->browser_page_suspended ||
            !g_wpe_view_backend ||
            !g_wpe_view_backend_remove_activity_state_fn) {
        return;
    }

    browser_end_input_streams(state, false, "governor-suspend");
    browser_stop_kinetic_scroll(state, false);
    g_wpe_view_backend_remove_activity_state_fn(g_wpe_view_backend,
            WPE_VIEW_ACTIVITY_STATE_VISIBLE);
    state->browser_page_suspended = true;
    set_browser_status(state, "Memory saver: paused (touch to resume)");
    app_log("GATE9_GOVERNOR_SUSPEND freemem_mb=%lld", free_mb);
}

static void browser_governor_resume_page(app_state_t *state, const char *reason)
{
    if (state->browser_engine_parked || !state->browser_page_suspended ||
            !g_wpe_view_backend ||
            !g_wpe_view_backend_add_activity_state_fn) {
        return;
    }

    /* b41: while the drain watchdog holds the page down, neither the memory
     * governor's hysteresis nor a touch may resume it — the resets strike at
     * 800-900MB free, far above the governor's resume threshold. */
    if (state->browser_drain_hold_until_ms > 0 &&
            now_ms() < state->browser_drain_hold_until_ms &&
            strcmp(reason, "drain-stopped") != 0) {
        /* b43: this fires on every loop pass while held — log at most 1/5s. */
        static long long last_held_log_ms;
        if (now_ms() - last_held_log_ms >= 5000) {
            last_held_log_ms = now_ms();
            app_log("GATE9_GOVERNOR_RESUME_HELD reason=%s hold_ms_left=%lld",
                    reason, state->browser_drain_hold_until_ms - now_ms());
        }
        return;
    }

    g_wpe_view_backend_add_activity_state_fn(g_wpe_view_backend,
            WPE_VIEW_ACTIVITY_STATE_VISIBLE);
    state->browser_page_suspended = false;
    browser_force_repaint("governor-resume");
    set_browser_status(state, "Resumed");
    app_log("GATE9_GOVERNOR_RESUME reason=%s freemem_mb=%lld",
            reason, device_free_memory_mb());
}

/* Keep memory usage inside a healthy band instead of running into hard caps:
 * clear WebKit caches when free RAM narrows, pause page activity (timers,
 * animations, rendering) when it narrows further, resume with hysteresis. */
static void browser_run_memory_governor(app_state_t *state, long long free_mb, long long now)
{
    bool post_load_grace;
    bool editor_grace;
    bool foreground_resume_grace;
    bool cache_clear_busy;
    int suspend_mb;
    int resume_mb;
    int cache_clear_mb;

    if (state->browser_engine_parked) {
        return;
    }
    post_load_grace = state->browser_last_load_finish_ms > 0 &&
        now - state->browser_last_load_finish_ms < BROWSER_GOV_POST_LOAD_GRACE_MS;
    editor_grace = state->browser_editor_active ||
        (state->browser_editor_last_activity_ms > 0 &&
         now - state->browser_editor_last_activity_ms < BROWSER_GOV_EDITOR_IDLE_GRACE_MS);
    foreground_resume_grace = state->browser_navigator_active &&
        state->browser_foreground_resume_grace_until_ms > now;
    suspend_mb = browser_governor_suspend_mb();
    resume_mb = browser_governor_resume_mb();
    cache_clear_mb = browser_governor_cache_clear_mb();
    {
        static int logged_cache_clear_mb = -1;
        if (logged_cache_clear_mb != cache_clear_mb) {
            logged_cache_clear_mb = cache_clear_mb;
            app_log("GATE9_GOVERNOR_CACHE_POLICY clear_mb=%d suspend_mb=%d resume_mb=%d busy_defer=1 urgent_below_suspend=1",
                    cache_clear_mb, suspend_mb, resume_mb);
        }
    }
    cache_clear_busy = state->browser_load_in_progress || post_load_grace ||
        editor_grace || foreground_resume_grace ||
        now < state->browser_governor_interaction_grace_until_ms;
    if (free_mb >= BROWSER_MEM_GUARD_EMERGENCY_MB &&
            free_mb < cache_clear_mb && g_webkit_context &&
            (!cache_clear_busy || free_mb < suspend_mb) &&
            (state->browser_last_cache_clear_ms <= 0 ||
             now - state->browser_last_cache_clear_ms >= BROWSER_GOV_CACHE_CLEAR_INTERVAL_MS)) {
        const char *clear_path = NULL;

        if (g_webkit_web_context_clear_cache_fn) {
            g_webkit_web_context_clear_cache_fn(g_webkit_context);
            clear_path = "legacy-context";
        } else if (g_webkit_web_context_get_website_data_manager_fn &&
                g_webkit_website_data_manager_clear_fn) {
            void *manager =
                g_webkit_web_context_get_website_data_manager_fn(g_webkit_context);
            if (manager) {
                /* WEBKIT_WEBSITE_DATA_MEMORY_CACHE = 1 << 0. Cookies,
                 * localStorage and every durable type remain untouched. */
                g_webkit_website_data_manager_clear_fn(manager, 1u, 0,
                        NULL, NULL, NULL);
                clear_path = "website-data-memory-cache";
            }
        } else if (g_webkit_network_session &&
                g_webkit_network_session_get_website_data_manager_fn &&
                g_webkit_website_data_manager_clear_fn) {
            void *manager = g_webkit_network_session_get_website_data_manager_fn(
                    g_webkit_network_session);
            if (manager) {
                /* Same MEMORY_CACHE-only scope as above; this is the branch
                 * the 2.44 engine can actually reach. */
                g_webkit_website_data_manager_clear_fn(manager, 1u, 0,
                        NULL, NULL, NULL);
                clear_path = "network-session-memory-cache";
            }
        }
        if (clear_path) {
            state->browser_last_cache_clear_ms = now;
            app_log("GATE9_GOVERNOR_CLEAR_CACHE freemem_mb=%lld threshold_mb=%d urgent=%d path=%s durable_data_preserved=1",
                    free_mb, cache_clear_mb,
                    free_mb < suspend_mb ? 1 : 0, clear_path);
        }
    }

    /* b96: the normal Q20 working set sits around 700-740MB free. The former
     * 680/720MB band therefore became a one-way black-screen latch as modern
     * sites grew. Keep a loading, recently used, or newly foregrounded page
     * visible; the independent 300MB memory guard still terminates a
     * sustained runaway. */
    /* The page is already invisible while Navigator has the application in
     * the background. Marking it soft-suspended during the ten seconds before
     * APS stops the process used to leave a persistent latch on unlock.
     * Likewise, let the foreground restore and cache trim settle before a
     * low-memory decision can hide the page again. */
    if (state->browser_navigator_active &&
            !foreground_resume_grace &&
            !state->browser_page_suspended &&
            !state->browser_load_in_progress &&
            !post_load_grace &&
            !editor_grace &&
            free_mb < suspend_mb &&
            now >= state->browser_governor_interaction_grace_until_ms) {
        browser_governor_suspend_page(state, free_mb);
    } else if (state->browser_page_suspended && free_mb >= resume_mb) {
        browser_governor_resume_page(state, "memory-recovered");
    }
}

/* b41 drain watchdog. Both kernel resets struck while system-wide free RAM
 * drained at 1.5-2.5MB/s with every browser process small (71MB) and free
 * memory still at 799-865MB — the phone dies long before any absolute
 * threshold. Protect the PHONE first: on a sustained drain stop page
 * activity; if RAM keeps draining anyway, drop the WebProcess. The page may
 * degrade; the phone must survive. The suspend doubles as the discriminating
 * experiment: drain stops => the eater is driven by our rendering path;
 * drain continues => it lives outside the page's control. */
static void browser_run_drain_watchdog(app_state_t *state, long long free_mb, long long now)
{
    long long window_ms;
    long long drop_mb;
    long long threshold_mb = 50;
    long long rate_drop_mb = 0;
    bool rate_trip = false;
    int i;

    if (!state->browser_ready || state->browser_engine_parked) {
        return;
    }

    /* b45: a legit naver load bursts 90MB/23s (3.9MB/s) — the same signature
     * as the historical "fatal drains", so rate detection during the load
     * phase only kills healthy loads (b44 crash loop). While loading (and a
     * settle window after), stand down entirely; the governor's absolute
     * floors (configurable cache clear, <560 suspend, <300 hard guard) still
     * protect the phone from a load that truly runs away. Idle drains stay
     * covered. */
    if (state->browser_load_in_progress ||
            (state->browser_last_load_finish_ms > 0 &&
             now - state->browser_last_load_finish_ms < 45000)) {
        state->browser_drain_anchor_free_mb = free_mb;
        state->browser_drain_anchor_ms = now;
        for (i = 0; i < 8; i++) {
            state->browser_drain_ring_ms[i] = 0;
        }
        if (state->browser_drain_stage == 1) {
            app_log("GATE9_DRAIN_WATCHDOG stage=0 action=release-for-load freemem_mb=%lld", free_mb);
            state->browser_drain_stage = 0;
            state->browser_drain_hold_until_ms = 0;
            browser_governor_resume_page(state, "drain-stopped");
        }
        return;
    }

    /* Rate detector: healthy naver loads drain <1MB/s sustained, the fatal
     * drains run 2.5-3.1MB/s. A >=20MB fall inside 12s (~1.7MB/s) separates
     * them cleanly and trips ~14s into a runaway instead of ~29s. */
    {
        int ring = state->browser_drain_ring_idx % 8;
        state->browser_drain_ring_ms[ring] = now;
        state->browser_drain_ring_free[ring] = free_mb;
        state->browser_drain_ring_idx++;
        for (i = 0; i < 8; i++) {
            if (state->browser_drain_ring_ms[i] <= 0 ||
                    now - state->browser_drain_ring_ms[i] > 12000) {
                continue;
            }
            if (state->browser_drain_ring_free[i] - free_mb > rate_drop_mb) {
                rate_drop_mb = state->browser_drain_ring_free[i] - free_mb;
            }
        }
        rate_trip = rate_drop_mb >= 20;
    }

    if (state->browser_drain_anchor_free_mb <= 0 ||
            free_mb > state->browser_drain_anchor_free_mb) {
        state->browser_drain_anchor_free_mb = free_mb;
        state->browser_drain_anchor_ms = now;
    }
    window_ms = now - state->browser_drain_anchor_ms;
    if (window_ms > 180000) {
        /* Re-anchor so ordinary slow growth never accumulates into a trip. */
        state->browser_drain_anchor_free_mb = free_mb;
        state->browser_drain_anchor_ms = now;
        window_ms = 0;
    }
    drop_mb = state->browser_drain_anchor_free_mb - free_mb;
    if (rate_trip && drop_mb < threshold_mb) {
        drop_mb = threshold_mb; /* rate detector overrides the slow path */
        app_log("GATE9_DRAIN_RATE_TRIP drop12s_mb=%lld freemem_mb=%lld idle=1",
                rate_drop_mb, free_mb);
    }

    if (state->browser_drain_stage == 0) {
        if (drop_mb >= threshold_mb && window_ms <= 150000) {
            state->browser_drain_stage = 1;
            state->browser_drain_stage1_ms = now;
            state->browser_drain_stage1_free_mb = free_mb;
            state->browser_last_memdump_ms = 0; /* allow next pressure-triggered dump */
            app_log("GATE9_DRAIN_WATCHDOG stage=1 action=%s drop_mb=%lld window_ms=%lld freemem_mb=%lld loading=%d",
                    state->browser_drain_policy_terminate ? "terminate" :
                    (state->browser_drain_policy_suspend ? "suspend" : "observe"),
                    drop_mb, window_ms, free_mb,
                    state->browser_load_in_progress ? 1 : 0);
            if (state->browser_drain_policy_terminate) {
                /* drain-policy.txt=terminate: shed the WebProcess the moment
                 * a runaway drain is seen. */
                state->browser_drain_stage = 0;
                state->browser_drain_anchor_free_mb = 0;
                state->browser_drain_hold_until_ms = now + 120000;
                if (g_webkit_view && g_webkit_web_view_terminate_web_process_fn) {
                    g_webkit_web_view_terminate_web_process_fn(g_webkit_view);
                }
            } else if (state->browser_drain_policy_suspend) {
                state->browser_drain_hold_until_ms = now + 90000;
                browser_governor_suspend_page(state, free_mb);
            }
            /* default: observe-only — telemetry logged, page untouched. */
        }
        return;
    }

    if (state->browser_drain_stage == 1) {
        long long since_stage1 = now - state->browser_drain_stage1_ms;

        if (free_mb >= state->browser_drain_stage1_free_mb + 20 ||
                (since_stage1 >= 20000 &&
                 free_mb >= state->browser_drain_stage1_free_mb - 10)) {
            /* Drain stopped after the suspend: rendering-driven consumer. */
            app_log("GATE9_DRAIN_WATCHDOG stage=0 action=recovered freemem_mb=%lld stage1_mb=%lld since_ms=%lld",
                    free_mb, state->browser_drain_stage1_free_mb, since_stage1);
            state->browser_drain_stage = 0;
            state->browser_drain_hold_until_ms = 0;
            state->browser_drain_anchor_free_mb = free_mb;
            state->browser_drain_anchor_ms = now;
            browser_governor_resume_page(state, "drain-stopped");
        } else if (since_stage1 >= 15000 &&
                free_mb < state->browser_drain_stage1_free_mb - 20) {
            state->browser_last_memdump_ms = 0; /* allow next pressure-triggered dump */
            app_log("GATE9_DRAIN_WATCHDOG stage=2 action=%s freemem_mb=%lld stage1_mb=%lld",
                    state->browser_drain_policy_suspend ? "terminate-webprocess" : "observe",
                    free_mb, state->browser_drain_stage1_free_mb);
            state->browser_drain_stage = 0;
            state->browser_drain_anchor_free_mb = 0;
            /* b52: escalate to termination only when the operator opted into
             * active policies; observe-only never touches a healthy session.
             * The 300MB hard guard still covers real OOM. */
            if (state->browser_drain_policy_suspend || state->browser_drain_policy_terminate) {
                state->browser_drain_hold_until_ms = now + 120000;
                if (g_webkit_view && g_webkit_web_view_terminate_web_process_fn) {
                    g_webkit_web_view_terminate_web_process_fn(g_webkit_view);
                }
            }
        }
    }
}

/* b59: a session inheriting a wedged driver fails even 1x1 texture
 * allocations from birth; continuing to submit GL escalates to a watchdog
 * phone reset. Detect the poisoned signature early (0x505 in the child log
 * within 25s of browser start) and stand the renderer down instead. */
static void browser_check_poisoned_session(app_state_t *state)
{
    long long now;
    FILE *child_log;
    static char poison_buf[16384];
    size_t got;
    int fail_count = 0;
    const char *cursor;

    if (!state || !state->browser_ready || state->browser_engine_parked ||
            state->browser_poison_declared ||
            state->browser_load_started_ms <= 0) {
        return;
    }

    now = now_ms();
    if (now - state->browser_load_started_ms > 25000) {
        return; /* window passed - transient fails later self-heal instead */
    }
    if (state->browser_poison_last_check_ms > 0 &&
            now - state->browser_poison_last_check_ms < 3000) {
        return;
    }
    state->browser_poison_last_check_ms = now;

    {
        char child_log_path[256];
        snprintf(child_log_path, sizeof(child_log_path),
                "%s/wpe-child-0-9.stderr.log", g_child_log_dir);
        child_log = fopen(child_log_path, "r");
    }
    if (!child_log) {
        return;
    }
    got = fread(poison_buf, 1, sizeof(poison_buf) - 1, child_log);
    fclose(child_log);
    poison_buf[got] = 0;

    cursor = poison_buf;
    while ((cursor = strstr(cursor, "err=0x505")) != NULL) {
        fail_count++;
        cursor += 9;
    }

    if (fail_count >= 3) {
        state->browser_poison_declared = true;
        state->browser_drain_hold_until_ms = now + 600000;
        browser_governor_suspend_page(state, device_free_memory_mb());
        set_browser_status(state, "GPU driver poisoned - REBOOT PHONE to fix");
        app_log("GATE9_POISONED_SESSION fails=%d - renderer stood down; phone reboot required",
                fail_count);
    }
}

/* b63/b80: three-band adaptive pacing, now carried through a per-session
 * /dev/shmem file that the backend re-reads. The nondeterministic 'dies during first paint'
 * death is a GPU flood: naver's initial tile storm sometimes overruns the
 * driver before load-finished. Throttle the LOAD phase hard (5fps, 200ms/
 * frame) so the first-paint tiles are spread out and can never flood, then
 * 30fps active, 10fps idle. Crispness (1.5x zoom) is untouched — this only
 * paces WHEN tiles go to the GPU, not how many pixels. */
/* b74: force a full relayout+repaint. Pages coming back from the hidden
 * activity state (deep idle, memory governor) show a stale frozen frame:
 * WebKit dropped their tiles while hidden and repaints only on damage -
 * the b58 lesson. A hair's-width zoom toggle damages everything. */
/* Touch/scroll-active interval defaults to 16ms (~60fps). Idle and deep-idle
 * pacing remain adaptive so 60fps interaction does not keep the GPU hot. */
static int browser_active_frame_ms(void)
{
    static int cached = 16;
    static long long last_read_ms;

    if (now_ms() - last_read_ms >= 5000) {
        char buf[16];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/active-frame-ms.txt",
                    "data/active-frame-ms.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (end != buf && parsed >= 16 && parsed <= 100)
                cached = (int)parsed;
        }
    }
    return cached;
}

/* Visible loading also targets 60fps; idle pacing still drops independently. */
static int browser_loading_frame_ms(void)
{
    static int cached = 16;
    static long long last_read_ms;

    if (now_ms() - last_read_ms >= 5000) {
        char buf[16];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/loading-frame-ms.txt",
                    "data/loading-frame-ms.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (end != buf && parsed >= 16 && parsed <= 100) {
                cached = (int)parsed;
            }
        }
    }
    return cached;
}

/* all-frame-ms.txt is the explicit full-session override requested for b93.
 * 16 means loading, active, idle and deep idle all run at roughly 60fps. It is
 * off by default because sustained 60fps removes the proven idle safety band. */
static int browser_all_frame_ms(void)
{
    static int cached;
    static long long last_read_ms;

    if (now_ms() - last_read_ms >= 5000) {
        char buf[16];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/all-frame-ms.txt",
                    "data/all-frame-ms.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (strcasecmp(buf, "off") == 0 || parsed == 0) {
                cached = 0;
            } else if (end != buf && parsed >= 16 && parsed <= 100) {
                cached = (int)parsed;
            }
        }
    }
    return cached;
}

/* Keep visible pages smooth after the ten-second interaction grace expires.
 * Older builds deliberately fell to 100ms and then 600ms, which made CSS
 * animation and delayed page paint look frozen until the next touch. A
 * positive idle-frame-ms value overrides only the idle/deep-idle bands;
 * "adaptive", "off" or 0 restores the historical 10fps/1.7fps policy. */
static int browser_idle_frame_ms(void)
{
    static int cached = 33;
    static long long last_read_ms;

    if (now_ms() - last_read_ms >= 5000) {
        char buf[16];
        const char *src = NULL;
        last_read_ms = now_ms();
        if (read_config_text(LOG_DIR "/idle-frame-ms.txt",
                    "data/idle-frame-ms.txt", buf, sizeof(buf), &src)) {
            char *end = NULL;
            long parsed = strtol(buf, &end, 10);
            if (strcasecmp(buf, "adaptive") == 0 ||
                    strcasecmp(buf, "off") == 0 || parsed == 0) {
                cached = 0;
            } else if (end != buf && parsed >= 16 && parsed <= 600) {
                cached = (int)parsed;
            }
        }
    }
    return cached;
}

static void browser_force_repaint(const char *reason)
{
    uint32_t activity_flags = WPE_VIEW_ACTIVITY_STATE_FOCUSED |
        WPE_VIEW_ACTIVITY_STATE_IN_WINDOW;
    int flush_rc = 0;

    if (!g_wpe_view_backend) {
        return;
    }
    if (g_state.browser_navigator_active &&
            !g_state.browser_page_suspended)
        activity_flags |= WPE_VIEW_ACTIVITY_STATE_VISIBLE;
    if (g_wpe_view_backend_add_activity_state_fn)
        g_wpe_view_backend_add_activity_state_fn(g_wpe_view_backend,
                activity_flags);
    /* A zoom nudge used to wake the compositor here.  On a 150%-zoomed long
     * page that invalidates layout and every retained tile, so foregrounding
     * after a long screen-off can look frozen while the entire page is
     * rebuilt. Same-size backend dispatch is not a harmless wake either: the
     * BB10 renderer target rewrites BUFFER_SIZE, SOURCE_SIZE and destination
     * SIZE on every resize callback. Reassert only activity and Screen
     * composition so the retained frame returns without a resize cascade. */
    g_state.browser_webview_destination_dirty = true;
    if (g_state.browser_navigator_active &&
            g_state.browser_webview_reassert_due_ms <= 0) {
        g_state.browser_webview_reassert_due_ms = now_ms() + 16;
        g_state.browser_webview_reassert_pass = 0;
    }
    g_native_overlay_dirty = true;
    g_native_surface_check_pending = true;
    browser_publish_scroll_metadata();
    if (bbutil_screen_context())
        flush_rc = screen_flush_context(bbutil_screen_context(), 0);
    app_log("GATE9_FORCE_COMPOSITOR_WAKE reason=%s activity=0x%x size=%dx%d flush_rc=%d",
            reason ? reason : "unknown", activity_flags,
            g_state.browser_view_width, g_state.browser_view_height,
            flush_rc);
}

/* b36: Navigator can leave the WebKit child window alive but detached from
 * visible composition while the application is covered. The three WPE
 * processes then continue to accept input with no new visible frame. Mirror
 * the BB10 window lifecycle into WPE, and after Navigator finishes reattaching
 * our group reassert the child window plus a same-size/repaint invalidation.
 * Two delayed passes avoid racing the WINDOW_ACTIVE/COVER_EXIT event burst. */
static void browser_restore_web_windows(app_state_t *state, const char *reason)
{
    /* Navigator lifecycle events must not override the progressive paint
     * gate and re-expose a black WPE child during navigation. */
    int visible = g_loading_surface_ready ? 1 : 0;
    int zorder = 50;
    int restored = 0;
    int i;

    if (!state)
        return;

    for (i = 0; i < state->browser_web_window_count; ++i) {
        screen_window_t window = state->browser_web_windows[i];
        int visible_before = -1;
        int visible_after = -1;
        int zorder_before = -1;
        int zorder_after = -1;
        int visible_rc;
        int zorder_rc;
        int idle_mode = g_keep_awake_enabled ?
            SCREEN_IDLE_MODE_KEEP_AWAKE : SCREEN_IDLE_MODE_NORMAL;
        int idle_rc;

        if (!window)
            continue;
        screen_get_window_property_iv(window, SCREEN_PROPERTY_VISIBLE,
                &visible_before);
        screen_get_window_property_iv(window, SCREEN_PROPERTY_ZORDER,
                &zorder_before);
        errno = 0;
        zorder_rc = screen_set_window_property_iv(window,
                SCREEN_PROPERTY_ZORDER, &zorder);
        visible_rc = screen_set_window_property_iv(window,
                SCREEN_PROPERTY_VISIBLE, &visible);
        idle_rc = screen_set_window_property_iv(window,
                SCREEN_PROPERTY_IDLE_MODE, &idle_mode);
        screen_get_window_property_iv(window, SCREEN_PROPERTY_VISIBLE,
                &visible_after);
        screen_get_window_property_iv(window, SCREEN_PROPERTY_ZORDER,
                &zorder_after);
        if (zorder_rc == 0 && visible_rc == 0)
            restored++;
        app_log("GATE9_NAVIGATOR_WINDOW_RESTORE reason=%s window=%p visible=%d->%d rc=%d zorder=%d->%d rc=%d idle_mode=%d idle_rc=%d errno=%d",
                reason ? reason : "unknown", (void *)window,
                visible_before, visible_after, visible_rc,
                zorder_before, zorder_after, zorder_rc,
                idle_mode, idle_rc,
                (zorder_rc != 0 || visible_rc != 0 || idle_rc != 0) ? errno : 0);
    }

    /* Foreground restore is a Screen translation/reattach operation. Keep the
     * native 720x720 Site buffer untouched and reapply only the compact-chrome
     * compositor inset. */
    browser_sync_webview_destination(state, true,
            reason ? reason : "navigator-restore");

    if (bbutil_screen_context() &&
            screen_flush_context(bbutil_screen_context(), 0) != 0) {
        app_log("GATE9_NAVIGATOR_WINDOW_FLUSH_FAIL reason=%s errno=%d %s",
                reason ? reason : "unknown", errno, strerror(errno));
    }
    app_log("GATE9_NAVIGATOR_WINDOW_RESTORE_DONE reason=%s restored=%d tracked=%d",
            reason ? reason : "unknown", restored,
            state->browser_web_window_count);
    /* Navigator can attach the child window in a later Screen transaction.
     * Reassert POSITION at bounded 16/64/250ms offsets without resizing the
     * WPE buffer or invalidating WebCore tiles. */
    state->browser_webview_destination_dirty = true;
    state->browser_webview_reassert_due_ms = now_ms() + 16;
    state->browser_webview_reassert_pass = 0;
}

static void browser_restore_chrome_window(const char *reason)
{
    int collapsed_height = g_state.browser_load_in_progress ?
        CHROME_VIEW_COLLAPSED_HEIGHT : 0;
    /* Keep only the 9px progress marker strip on-screen while loading and
     * move the toolbar fully off-screen once idle. The local Chrome View
     * itself remains alive, so a top-edge tap can reveal the complete 48px
     * toolbar without recreating a WebProcess or surface. */
    int position[2] = { 0, g_chrome_toolbar_visible ? 0 :
        -(CHROME_VIEW_HEIGHT - collapsed_height) };
    int size[2] = { CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT };
    int zorder = CHROME_VIEW_ZORDER;
    int visible = 1;
    int sensitivity = SCREEN_SENSITIVITY_NEVER;
    int rc_position;
    int rc_size;
    int rc_zorder;
    int rc_visible;

    if (!g_chrome_view_active || !g_chrome_screen_window)
        return;
    rc_position = screen_set_window_property_iv(g_chrome_screen_window,
            SCREEN_PROPERTY_POSITION, position);
    rc_size = screen_set_window_property_iv(g_chrome_screen_window,
            SCREEN_PROPERTY_SIZE, size);
    rc_zorder = screen_set_window_property_iv(g_chrome_screen_window,
            SCREEN_PROPERTY_ZORDER, &zorder);
    rc_visible = screen_set_window_property_iv(g_chrome_screen_window,
            SCREEN_PROPERTY_VISIBLE, &visible);
    screen_set_window_property_iv(g_chrome_screen_window,
            SCREEN_PROPERTY_SENSITIVITY, &sensitivity);
    app_log("GATE9_CHROME_WINDOW_RESTORE reason=%s window=%p toolbar=%s collapsed_height=%d position=%d,%d rc=%d/%d/%d/%d",
            reason ? reason : "unknown", (void *)g_chrome_screen_window,
            g_chrome_toolbar_visible ? "visible" : "hidden",
            collapsed_height,
            position[0], position[1],
            rc_position, rc_size, rc_zorder, rc_visible);
}

static void browser_set_chrome_toolbar_visible(bool visible,
        const char *reason)
{
    const char *script;

    if (!g_chrome_view_active)
        return;
    if (g_chrome_toolbar_visible == visible && g_chrome_screen_window)
        return;
    g_chrome_toolbar_visible = visible;
    browser_restore_chrome_window(reason);
    script = visible ?
        "window.__bb10Chrome&&window.__bb10Chrome.setToolbarVisible(true)" :
        "window.__bb10Chrome&&window.__bb10Chrome.setToolbarVisible(false)";
    if (g_chrome_view_ready && g_chrome_webkit_view &&
            g_webkit_web_view_run_javascript_fn) {
        g_webkit_web_view_run_javascript_fn(g_chrome_webkit_view,
                script, NULL, NULL, NULL);
    }
    if (bbutil_screen_context())
        screen_flush_context(bbutil_screen_context(), 0);
    app_log("GATE9_CHROME_TOOLBAR visible=%d reason=%s",
            visible ? 1 : 0, reason ? reason : "unknown");
}

/* The renderer initially creates every WPE target at a transient Site-sized
 * geometry. Its later 720x50 resize is the reliable Chrome identity. Recheck
 * the tracked windows until that resize arrives, then remove the Chrome
 * window from the Site list so lifecycle restore, pinch and source-rectangle
 * updates can never demote or distort it again. */
static void browser_refresh_chrome_window_tracking(app_state_t *state)
{
    static long long last_size_dispatch_ms;
    static unsigned int size_dispatch_attempts;
    long long current_ms;
    int i;

    if (!state || !g_chrome_view_active || g_chrome_screen_window)
        return;
    current_ms = now_ms();
    /* API2 may drop dispatch_set_size when it is sent before the second
     * renderer target connects. Reissue it at a bounded rate until Screen
     * exposes the requested geometry; this is lifecycle control, not a
     * per-frame resize. */
    if (g_chrome_wpe_view_backend &&
            g_wpe_view_backend_dispatch_set_size_fn &&
            size_dispatch_attempts < 120 &&
            (last_size_dispatch_ms <= 0 ||
             current_ms - last_size_dispatch_ms >= 250)) {
        g_wpe_view_backend_dispatch_set_size_fn(g_chrome_wpe_view_backend,
                CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT);
        if (g_wpe_view_backend_dispatch_set_device_scale_factor_fn) {
            g_wpe_view_backend_dispatch_set_device_scale_factor_fn(
                    g_chrome_wpe_view_backend, 1.0f);
        }
        last_size_dispatch_ms = current_ms;
        size_dispatch_attempts++;
        if (size_dispatch_attempts == 1 ||
                size_dispatch_attempts % 8 == 0) {
            app_log("GATE9_CHROME_SIZE_REDISPATCH size=%dx%d attempt=%u",
                    CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT,
                    size_dispatch_attempts);
        }
    }
    for (i = 0; i < state->browser_web_window_count; ++i) {
        screen_window_t window = state->browser_web_windows[i];
        int size[2] = { 0, 0 };
        int buffer_size[2] = { 0, 0 };
        int size_rc;
        int buffer_rc;
        bool matches;

        if (!window)
            continue;
        size_rc = screen_get_window_property_iv(window,
                SCREEN_PROPERTY_SIZE, size);
        buffer_rc = screen_get_window_property_iv(window,
                SCREEN_PROPERTY_BUFFER_SIZE, buffer_size);
        matches = (size_rc == 0 && size[0] == CHROME_VIEW_WIDTH &&
                size[1] == CHROME_VIEW_HEIGHT) ||
            (buffer_rc == 0 && buffer_size[0] == CHROME_VIEW_WIDTH &&
             buffer_size[1] == CHROME_VIEW_HEIGHT);
        if (!matches)
            continue;

        g_chrome_screen_window = window;
        if (i + 1 < state->browser_web_window_count) {
            memmove(&state->browser_web_windows[i],
                    &state->browser_web_windows[i + 1],
                    sizeof(state->browser_web_windows[0]) *
                    (state->browser_web_window_count - i - 1));
            memmove(&state->browser_web_window_geometry_failures[i],
                    &state->browser_web_window_geometry_failures[i + 1],
                    sizeof(state->browser_web_window_geometry_failures[0]) *
                    (state->browser_web_window_count - i - 1));
        }
        state->browser_web_window_count--;
        state->browser_web_windows[state->browser_web_window_count] = NULL;
        state->browser_web_window_geometry_failures[
            state->browser_web_window_count] = 0;
        browser_restore_chrome_window("late-720x50-classification");
        app_log("GATE9_CHROME_WINDOW_CLASSIFIED window=%p size=%d,%d buffer=%d,%d remaining_site_windows=%d",
                (void *)window, size[0], size[1], buffer_size[0],
                buffer_size[1], state->browser_web_window_count);
        return;
    }
}

static void browser_handle_navigator_lifecycle(app_state_t *state, int code)
{
    uint32_t foreground_flags = WPE_VIEW_ACTIVITY_STATE_FOCUSED |
        WPE_VIEW_ACTIVITY_STATE_IN_WINDOW;
    long long lifecycle_now;

    if (!state)
        return;

    switch (code) {
    case NAVIGATOR_WINDOW_INACTIVE:
    case NAVIGATOR_WINDOW_COVER_ENTER:
        lifecycle_now = now_ms();
        /* End while the navigator/backend still belongs to the foreground.
         * Raw touch termination deliberately refuses to send UP after the
         * navigator becomes inactive, because that could target a replacement
         * page. */
        browser_end_input_streams(state, false, "navigator-background");
        state->browser_navigator_active = false;
        state->browser_background_entered_ms = lifecycle_now;
        state->browser_foreground_resume_grace_until_ms = 0;
        state->browser_foreground_input_wake_pending = false;
        state->browser_navigator_restore_due_ms = 0;
        state->browser_navigator_restore_pass = 0;
        state->browser_webview_reassert_due_ms = 0;
        state->browser_webview_reassert_pass = 0;
        /* Finish both precise-wheel and raw-touch streams while the backend
         * and activity state are still live. Clearing flags first loses the
         * zero-delta End/Touch UP and makes the next gesture start as Changed. */
        state->browser_touch_active = false;
        state->browser_touch_moved = false;
        state->browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
        state->browser_touch_axis_samples = 0;
        state->browser_touch_chrome_direction_decided = false;
        state->browser_native_touch_captured = false;
        state->browser_native_touch_id = -1;
        state->browser_home_pressed_slot = -1;
        state->browser_home_press_inside = false;
        state->browser_home_press_touch_id = -1;
        state->browser_trackpad_scroll_active = false;
        state->browser_trackpad_chrome_direction = 0;
        state->browser_trackpad_chrome_accum_y = 0;
        state->browser_trackpad_fraction_y = 0.0;
        state->browser_trackpad_velocity_y = 0.0;
        state->browser_trackpad_last_step_ms = 0;
        state->browser_scroll_pending_x = 0;
        state->browser_scroll_pending_y = 0;
        state->browser_scroll_pending_time = 0;
        state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
        state->browser_smooth_axis_sequence_active = false;
        state->browser_horizontal_touch_dispatched = false;
        state->browser_horizontal_motion_pending = false;
        state->browser_horizontal_pending_time = 0;
        state->browser_last_web_point_valid = false;
        state->browser_pinch_active = false;
        state->browser_pinch_block_until_release = false;
        g_chrome_touch_captured = false;
        g_chrome_touch_moved = false;
        g_chrome_touch_opened_toolbar = false;
        g_chrome_touch_id = -1;
        browser_set_chrome_toolbar_visible(false, "navigator-background");
        memset(state->browser_touch_slot_down, 0,
                sizeof(state->browser_touch_slot_down));
        browser_stop_kinetic_scroll(state, false);
        if (g_wpe_view_backend &&
                g_wpe_view_backend_remove_activity_state_fn) {
            g_wpe_view_backend_remove_activity_state_fn(g_wpe_view_backend,
                    WPE_VIEW_ACTIVITY_STATE_VISIBLE |
                    WPE_VIEW_ACTIVITY_STATE_FOCUSED);
        }
        if (g_chrome_wpe_view_backend &&
                g_wpe_view_backend_remove_activity_state_fn) {
            g_wpe_view_backend_remove_activity_state_fn(
                    g_chrome_wpe_view_backend,
                    WPE_VIEW_ACTIVITY_STATE_VISIBLE |
                    WPE_VIEW_ACTIVITY_STATE_FOCUSED);
        }
        app_log("GATE9_NAVIGATOR_BACKGROUND code=%d activity_removed=visible,focused",
                code);
        break;

    case NAVIGATOR_WINDOW_ACTIVE:
    case NAVIGATOR_WINDOW_COVER_EXIT:
        lifecycle_now = now_ms();
        state->browser_navigator_active = true;
        state->browser_foreground_resume_grace_until_ms = lifecycle_now +
            browser_foreground_resume_grace_ms();
        if (state->browser_governor_interaction_grace_until_ms <
                state->browser_foreground_resume_grace_until_ms) {
            state->browser_governor_interaction_grace_until_ms =
                state->browser_foreground_resume_grace_until_ms;
        }
        state->browser_last_touch_ms = lifecycle_now;
        state->browser_foreground_input_wake_pending = true;
        /* Undo a stale soft-suspend before calculating the foreground
         * activity flags. Routine cache clearing is also deferred through
         * the foreground grace; the emergency path remains available below
         * the soft-suspend floor. */
        browser_governor_resume_page(state, "navigator-foreground");
        state->browser_navigator_restore_pass = 0;
        state->browser_navigator_restore_due_ms = lifecycle_now;
        if (!state->browser_page_suspended)
            foreground_flags |= WPE_VIEW_ACTIVITY_STATE_VISIBLE;
        if (g_wpe_view_backend &&
                g_wpe_view_backend_add_activity_state_fn) {
            g_wpe_view_backend_add_activity_state_fn(g_wpe_view_backend,
                    foreground_flags);
        }
        if (g_chrome_wpe_view_backend &&
                g_wpe_view_backend_add_activity_state_fn) {
            g_wpe_view_backend_add_activity_state_fn(
                    g_chrome_wpe_view_backend,
                    WPE_VIEW_ACTIVITY_STATE_VISIBLE |
                    WPE_VIEW_ACTIVITY_STATE_FOCUSED |
                    WPE_VIEW_ACTIVITY_STATE_IN_WINDOW);
        }
        /* Reassert both the native window idle policy and the renderer pacing
         * before the delayed repaint passes. A stopped process must not wait
         * for the next ordinary idle-pacing tick to become interactive. */
        configure_native_keep_awake();
        {
            int active_frame_ms = browser_active_frame_ms();
            bool pacing_written = write_wpe_pacing_file(active_frame_ms,
                    "navigator-foreground-immediate");
            state->browser_pacing_ms = active_frame_ms;
            app_log("GATE9_NAVIGATOR_PACING_IMMEDIATE min_frame_ms=%d transport=%s",
                    active_frame_ms,
                    pacing_written ? "ram" : "ram-failed-static");
        }
        app_log("GATE9_NAVIGATOR_FOREGROUND code=%d activity_added=0x%x restore_due_ms=0 grace_ms=%d background_ms=%lld",
                code, foreground_flags, browser_foreground_resume_grace_ms(),
                state->browser_background_entered_ms > 0 ?
                lifecycle_now - state->browser_background_entered_ms : -1);
        break;

    default:
        break;
    }
}

static void browser_reassert_foreground_activity_for_input(app_state_t *state,
        const char *reason)
{
    uint32_t activity_flags;
    long long now;
    long long input_idle_ms;
    bool lifecycle_wake;
    int restore_delay_ms;
    int restore_passes;

    if (!state || !state->browser_navigator_active)
        return;
    now = now_ms();
    input_idle_ms = state->browser_last_touch_ms > 0 ?
        now - state->browser_last_touch_ms : -1;
    lifecycle_wake = state->browser_foreground_input_wake_pending;
    /* Some rooted-ROM screen-off cycles do not deliver a balanced cover
     * event. Reassert once on the first real input after 30s as well as after
     * an explicit foreground event. add_activity_state() is idempotent and
     * does not resize, zoom, repaint or synchronously drain the page. */
    if (!lifecycle_wake && input_idle_ms >= 0 && input_idle_ms < 30000)
        return;

    state->browser_foreground_input_wake_pending = false;
    activity_flags = WPE_VIEW_ACTIVITY_STATE_FOCUSED |
        WPE_VIEW_ACTIVITY_STATE_IN_WINDOW;
    if (!state->browser_page_suspended)
        activity_flags |= WPE_VIEW_ACTIVITY_STATE_VISIBLE;
    if (g_wpe_view_backend && g_wpe_view_backend_add_activity_state_fn)
        g_wpe_view_backend_add_activity_state_fn(g_wpe_view_backend,
                activity_flags);
    if (g_chrome_wpe_view_backend &&
            g_wpe_view_backend_add_activity_state_fn) {
        g_wpe_view_backend_add_activity_state_fn(g_chrome_wpe_view_backend,
                WPE_VIEW_ACTIVITY_STATE_VISIBLE |
                WPE_VIEW_ACTIVITY_STATE_FOCUSED |
                WPE_VIEW_ACTIVITY_STATE_IN_WINDOW);
    }
    /* Keep the expensive repaint outside the input callback. An explicit
     * lifecycle transition retains the four bounded recovery passes. A
     * time-only fallback is ambiguous: it is commonly just a foreground
     * reading pause. Activity state is already reasserted above and the
     * caller restores 16ms pacing immediately, so do not schedule a Screen
     * window/geometry recovery for this case. R10 called one navigator pass,
     * but that pass also scheduled three POSITION reassertions and visibly
     * competed with the first post-idle gesture. */
    if (lifecycle_wake) {
        restore_delay_ms = 0;
        restore_passes = 4;
    } else {
        restore_delay_ms = 0;
        restore_passes = 0;
    }
    app_log("GATE19_FOREGROUND_INPUT_WAKE reason=%s lifecycle=%d idle_ms=%lld activity=0x%x restore_delay_ms=%d restore_passes=%d",
            reason ? reason : "input", lifecycle_wake ? 1 : 0,
            input_idle_ms, activity_flags, restore_delay_ms, restore_passes);
}

static void browser_run_navigator_restore(app_state_t *state)
{
    static const int retry_delays_ms[] = { 32, 96, 256 };
    long long now;
    uint32_t activity_flags = WPE_VIEW_ACTIVITY_STATE_FOCUSED |
        WPE_VIEW_ACTIVITY_STATE_IN_WINDOW;
    int active_frame_ms;
    char restore_reason[48];

    if (!state || !state->browser_navigator_active ||
            state->browser_navigator_restore_due_ms <= 0)
        return;
    now = now_ms();
    if (now < state->browser_navigator_restore_due_ms)
        return;

    state->browser_navigator_restore_pass++;
    if (!state->browser_page_suspended)
        activity_flags |= WPE_VIEW_ACTIVITY_STATE_VISIBLE;
    if (g_wpe_view_backend && g_wpe_view_backend_add_activity_state_fn)
        g_wpe_view_backend_add_activity_state_fn(g_wpe_view_backend,
                activity_flags);
    snprintf(restore_reason, sizeof(restore_reason), "foreground-pass-%d",
            state->browser_navigator_restore_pass);
    browser_restore_web_windows(state, restore_reason);
    browser_restore_chrome_window(restore_reason);
    browser_force_repaint(restore_reason);

    active_frame_ms = browser_active_frame_ms();
    if (state->browser_pacing_ms != active_frame_ms) {
        bool pacing_written = write_wpe_pacing_file(active_frame_ms,
                "navigator-foreground");
        state->browser_pacing_ms = active_frame_ms;
        app_log("GATE9_NAVIGATOR_PACING_WAKE min_frame_ms=%d transport=%s",
                active_frame_ms,
                pacing_written ? "ram" : "ram-failed-static");
    }
    app_log("GATE9_NAVIGATOR_RESTORE pass=%d activity=0x%x size=%dx%d",
            state->browser_navigator_restore_pass, activity_flags,
            state->browser_view_width, state->browser_view_height);

    if (state->browser_navigator_restore_pass <=
            (int)(sizeof(retry_delays_ms) / sizeof(retry_delays_ms[0]))) {
        state->browser_navigator_restore_due_ms = now +
            retry_delays_ms[state->browser_navigator_restore_pass - 1];
    } else {
        state->browser_navigator_restore_due_ms = 0;
    }
}

static void browser_update_idle_pacing(app_state_t *state)
{
    int target_ms;
    const char *phase;
    int active_ms;
    int loading_ms;
    int all_ms;
    int idle_ms;
    int idle_override_ms;
    long long now;

    if (!state || !state->browser_ready) {
        return;
    }

    active_ms = browser_active_frame_ms();
    loading_ms = browser_loading_frame_ms();
    all_ms = browser_all_frame_ms();
    idle_override_ms = browser_idle_frame_ms();
    now = now_ms();
    idle_ms = active_ms * 3;
    if (idle_ms < 100) {
        idle_ms = 100;
    }

    if (all_ms > 0) {
        target_ms = all_ms;
        phase = "all-override";
    } else if (g_keyboard_interaction_enabled &&
            state->browser_keyboard_priority_until_ms > now) {
        target_ms = active_ms;
        phase = "keyboard-active";
    } else if (state->browser_last_touch_ms > 0 &&
            now - state->browser_last_touch_ms <= 10000) {
        /* b118: interaction wins over the loading cap. Without this branch,
         * touch-down published 16ms and the next main-loop pass replaced it
         * with 33ms immediately while a page was still loading. */
        target_ms = active_ms;
        phase = "touch-active";
    } else if (state->browser_load_in_progress) {
        /* b64: back to 30fps during load — the b63 5fps ceiling was the
         * wrong medicine (the burst is inside one frame; frame spacing
         * cannot split it). The lib's upload drain budget bounds it now. */
        target_ms = loading_ms;
        phase = "loading";
    } else if (idle_override_ms > 0) {
        /* App-only smooth-visible policy. This branch intentionally precedes
         * both historical idle bands, while touch and loading retain their
         * independently configurable frame intervals above. */
        target_ms = idle_override_ms;
        phase = "visible-idle-override";
    } else if (state->browser_last_load_finish_ms > 0 &&
            now - state->browser_last_load_finish_ms > 60000 &&
            (state->browser_last_touch_ms <= 0 ||
             now - state->browser_last_touch_ms > 60000)) {
        /* b71/b96: deep idle. The quiet idle killer (b61 30min, E3 13min:
         * watchdog reset with healthy memory and zero GL errors) tracks
         * cumulative frame count — naver's ticker/ads keep 10fps alive
         * forever. The current WPE backend accepts at most 600ms dynamically,
         * so use that real ceiling (~1.7fps) while the page remains visible;
         * a touch restores the active rate on the next pacing tick. */
        target_ms = 600;
        phase = "deep-idle";
    } else if (state->browser_last_load_finish_ms > 0 &&
            now - state->browser_last_load_finish_ms > 10000 &&
            (state->browser_last_touch_ms <= 0 ||
             now - state->browser_last_touch_ms > 10000)) {
        target_ms = idle_ms;
        phase = "idle";
    } else {
        target_ms = active_ms;
        phase = "active";
    }

    if (target_ms == state->browser_pacing_ms) {
        return;
    }
    /* b83/b96: the b72 deep-idle page hide is removed by decision. Hiding
     * dropped the rendered tiles (black screen) and the touch wake never
     * fired (b80 loop rework x pacing state machine interaction). Deep
     * idle now only paces frames at 600ms (~1.7fps), the current backend's
     * dynamic ceiling; the page stays visible.
     * The memory governor's own hide path is unaffected. Trade-off
     * accepted knowingly: idle ad-refresh bursts return; cache-model=0
     * (b82) is the current defense against their I/O. */
    if (state->browser_idle_hidden) {
        /* One-time healing if a previous build left the page hidden. */
        state->browser_idle_hidden = false;
        if (!state->browser_page_suspended &&
                g_wpe_view_backend && g_wpe_view_backend_add_activity_state_fn) {
            g_wpe_view_backend_add_activity_state_fn(g_wpe_view_backend,
                    WPE_VIEW_ACTIVITY_STATE_VISIBLE);
            browser_force_repaint("idle-hide-removed");
        }
    }
    if (!write_wpe_pacing_file(target_ms, phase)) {
        /* Do not turn a missing shmem transport into a new fopen/log storm.
         * Keep the backend's last safe interval and retry only on phase change. */
        state->browser_pacing_ms = target_ms;
        app_log("GATE9_PACING min_frame_ms=%d phase=%s transport=ram-failed-static",
                target_ms, phase);
        return;
    }
    state->browser_pacing_ms = target_ms;
    app_log("GATE9_PACING min_frame_ms=%d phase=%s transport=ram",
            target_ms, phase);
}

/* b60: mid-session GL failure storms escalate to watchdog resets. On a
 * burst (>=25 new 0x505s inside 60s), rest the renderer 20s and resume; a
 * second storm within the session parks with a reboot notice. */
static void browser_check_storm(app_state_t *state)
{
    long long now;
    FILE *child_log;
    struct stat child_log_stat;
    long read_offset = 0;
    static char storm_buf[32768];
    size_t got;
    int fail_count = 0;
    const char *cursor;

    if (!state || !state->browser_ready || state->browser_engine_parked ||
            state->browser_poison_declared) {
        return;
    }

    now = now_ms();
    if (state->browser_storm_suspend_until_ms > 0) {
        if (now >= state->browser_storm_suspend_until_ms) {
            state->browser_storm_suspend_until_ms = 0;
            state->browser_drain_hold_until_ms = 0;
            browser_governor_resume_page(state, "drain-stopped");
            app_log("GATE9_STORM_REST_OVER resuming");
        }
        return;
    }
    if (state->browser_storm_window_start_ms > 0 &&
            now - state->browser_storm_window_start_ms < 5000) {
        return;
    }

    {
        char child_log_path[256];
        snprintf(child_log_path, sizeof(child_log_path),
                "%s/wpe-child-0-9.stderr.log", g_child_log_dir);
        child_log = fopen(child_log_path, "r");
    }
    if (!child_log) {
        return;
    }
    memset(&child_log_stat, 0, sizeof(child_log_stat));
    if (fstat(fileno(child_log), &child_log_stat) == 0 &&
            child_log_stat.st_size > (off_t)(sizeof(storm_buf) - 1)) {
        read_offset = (long)(child_log_stat.st_size -
                (off_t)(sizeof(storm_buf) - 1));
    }
    /* b77: the old negative SEEK_END was invalid while the child log was
     * smaller than 32767 bytes and emitted io-blk EINVAL/lseek noise every
     * storm check. Always seek to a valid absolute offset instead. */
    if (fseek(child_log, read_offset, SEEK_SET) != 0) {
        fclose(child_log);
        return;
    }
    got = fread(storm_buf, 1, sizeof(storm_buf) - 1, child_log);
    fclose(child_log);
    storm_buf[got] = 0;

    cursor = storm_buf;
    while ((cursor = strstr(cursor, "err=0x505")) != NULL) {
        fail_count++;
        cursor += 9;
    }

    if (state->browser_storm_window_start_ms <= 0 ||
            now - state->browser_storm_window_start_ms > 60000) {
        state->browser_storm_window_start_ms = now;
        state->browser_storm_window_base = fail_count;
        return;
    }

    if (fail_count - state->browser_storm_window_base >= 25) {
        state->browser_storm_count++;
        state->browser_storm_window_start_ms = 0;
        if (state->browser_storm_count >= 2) {
            state->browser_poison_declared = true;
            state->browser_drain_hold_until_ms = now + 600000;
            browser_governor_suspend_page(state, device_free_memory_mb());
            set_browser_status(state, "GPU unstable - REBOOT PHONE to fix");
            app_log("GATE9_STORM_PARKED storms=%d - reboot required",
                    state->browser_storm_count);
        } else {
            state->browser_storm_suspend_until_ms = now + 20000;
            state->browser_drain_hold_until_ms = now + 20000;
            browser_governor_suspend_page(state, device_free_memory_mb());
            set_browser_status(state, "GPU resting 20s...");
            app_log("GATE9_STORM_REST fails_in_window=%d",
                    fail_count - state->browser_storm_window_base);
        }
    }
}

static void browser_check_memory_guard(app_state_t *state)
{
    long long now;
    long long free_mb;
    long long prev_free_mb;
    long long drop_mb = 0;
    long long log_interval_ms;
    long long guard_delay_ms;
    const char *trip_reason = NULL;
    bool busy_grace;
    bool prev_set;
    bool interaction_priority;

    if (!state || !state->browser_ready || state->browser_engine_parked ||
            state->browser_mem_guard_mb <= 0) {
        return;
    }

    now = now_ms();
    interaction_priority = g_interaction_scheduling_enabled &&
        browser_interaction_priority_active(state, now);
    /* stat("/proc") plus governor/watchdog work used to run on every 16ms
     * shell iteration. Sample at a bounded cadence and keep only the true
     * emergency path inside a direct/settling gesture. */
    if (state->browser_last_memcheck_ms > 0 &&
            now - state->browser_last_memcheck_ms <
                (interaction_priority ? 500 : 250))
        return;
    state->browser_last_memcheck_ms = now;

    free_mb = device_free_memory_mb();
    if (free_mb < 0) {
        return;
    }

    if (interaction_priority && free_mb >= BROWSER_MEM_GUARD_EMERGENCY_MB) {
        state->browser_prev_free_mb = free_mb;
        return;
    }

    prev_free_mb = state->browser_prev_free_mb;
    prev_set = prev_free_mb > 0;
    if (prev_set && prev_free_mb > free_mb) {
        drop_mb = prev_free_mb - free_mb;
        if (drop_mb >= 40) {
            app_log("GATE8_MEM_DROP prev_mb=%lld now_mb=%lld drop_mb=%lld",
                    prev_free_mb, free_mb, drop_mb);
        }
    }

    /* b40: both kernel resets struck while system-wide free RAM was
     * draining at 1.5-2.5MB/s although every browser process stayed small.
     * Snapshot per-process memory while the drain is happening so the
     * post-mortem can name the consumer. Async, rate-limited, 2 rotations. */
    if (g_app_diagnostics_enabled &&
            (drop_mb >= 15 || free_mb < 820) &&
            (state->browser_last_memdump_ms <= 0 ||
             now - state->browser_last_memdump_ms >= 30000)) {
        char dump_cmd[160];
        int dump_rc;
        state->browser_last_memdump_ms = now;
        snprintf(dump_cmd, sizeof(dump_cmd),
                "pidin mem > data/logs/memdump-%d.txt 2>&1 &",
                state->browser_memdump_seq % 2);
        dump_rc = system(dump_cmd);
        app_log("GATE7_MEM_DRAIN_DUMP seq=%d drop_mb=%lld freemem_mb=%lld rc=%d",
                state->browser_memdump_seq % 2, drop_mb, free_mb, dump_rc);
        state->browser_memdump_seq++;
    }

    log_interval_ms = state->browser_load_in_progress ? 2000 : 10000;
    if (state->browser_last_memlog_ms <= 0 ||
            now - state->browser_last_memlog_ms >= log_interval_ms) {
        state->browser_last_memlog_ms = now;
        app_log("GATE7_MEM_WATCH freemem_mb=%lld guard_mb=%d mode=%s loading=%d url=%s",
                free_mb,
                state->browser_mem_guard_mb,
                browser_mode_name(state->browser_mode),
                state->browser_load_in_progress ? 1 : 0,
                BROWSER_LOG_URI(state->browser_committed_url));
    }

    /* The hard emergency path must win without first hiding the page,
     * cancelling kinetic input, or enqueueing cache work. Those governor and
     * drain actions are useful only while enough RAM remains to recover. */
    if (free_mb >= BROWSER_MEM_GUARD_EMERGENCY_MB) {
        browser_run_memory_governor(state, free_mb, now);
        browser_run_drain_watchdog(state, free_mb, now);
    }

    busy_grace = state->browser_load_in_progress || state->browser_editor_active ||
        (state->browser_last_load_finish_ms > 0 &&
         now - state->browser_last_load_finish_ms < BROWSER_GOV_POST_LOAD_GRACE_MS);
    guard_delay_ms = busy_grace ? BROWSER_MEM_GUARD_BUSY_DEBOUNCE_MS :
        BROWSER_MEM_GUARD_DEBOUNCE_MS;

    if (free_mb < BROWSER_MEM_GUARD_EMERGENCY_MB) {
        trip_reason = "emergency-floor";
    } else if (free_mb < state->browser_mem_guard_mb) {
        if (state->browser_mem_guard_low_since_ms <= 0) {
            state->browser_mem_guard_low_since_ms = now;
            state->browser_mem_guard_lowest_mb = free_mb;
            app_log("GATE7_MEM_GUARD_PENDING freemem_mb=%lld guard_mb=%d delay_ms=%lld busy=%d loading=%d editor=%d",
                    free_mb, state->browser_mem_guard_mb, guard_delay_ms,
                    busy_grace ? 1 : 0,
                    state->browser_load_in_progress ? 1 : 0,
                    state->browser_editor_active ? 1 : 0);
        } else if (free_mb < state->browser_mem_guard_lowest_mb) {
            state->browser_mem_guard_lowest_mb = free_mb;
        }
        if (now - state->browser_mem_guard_low_since_ms >= guard_delay_ms) {
            trip_reason = "configured-sustained";
        }
    } else {
        if (state->browser_mem_guard_low_since_ms > 0) {
            app_log("GATE7_MEM_GUARD_RECOVERED freemem_mb=%lld guard_mb=%d low_ms=%lld lowest_mb=%lld",
                    free_mb, state->browser_mem_guard_mb,
                    now - state->browser_mem_guard_low_since_ms,
                    state->browser_mem_guard_lowest_mb);
        }
        state->browser_mem_guard_low_since_ms = 0;
        state->browser_mem_guard_lowest_mb = 0;
    }

    /* A large one-sample drop during modern page hydration is not itself a
     * reason to kill the renderer. Keep it diagnostic unless it also crosses
     * the emergency floor above. */
    if (!trip_reason && prev_set && drop_mb >= 100) {
        app_log("GATE7_MEM_BURST_OBSERVED drop_mb=%lld freemem_mb=%lld action=debounce",
                drop_mb, free_mb);
    }

    if (!trip_reason) {
        state->browser_prev_free_mb = free_mb;
        return;
    }

    if (state->browser_last_mem_guard_trip_ms > 0 &&
            now - state->browser_last_mem_guard_trip_ms < BROWSER_MEM_GUARD_RETRIP_MS) {
        state->browser_prev_free_mb = free_mb;
        return;
    }
    state->browser_last_mem_guard_trip_ms = now;
    state->browser_prev_free_mb = free_mb;
    state->browser_mem_guard_low_since_ms = 0;
    state->browser_mem_guard_lowest_mb = 0;

    app_log("GATE7_MEM_GUARD_TRIP reason=%s freemem_mb=%lld guard_mb=%d mode=%s url=%s",
            trip_reason,
            free_mb,
            state->browser_mem_guard_mb,
            browser_mode_name(state->browser_mode),
            BROWSER_LOG_URI(state->browser_committed_url));

    if (g_webkit_view && g_webkit_web_view_terminate_web_process_fn) {
        /* The web-process-terminated callback performs the safe-mode reload. */
        g_webkit_web_view_terminate_web_process_fn(g_webkit_view);
        app_log("GATE7_WEB_PROCESS_TERMINATE_REQUESTED");
    } else {
        browser_recover_after_web_process_death("memory-guard");
    }
}

/* The WebKitWebView console-message signal is not part of WPE 2.44. Use the
 * supported UserContentManager message channel for low-frequency focus state.
 * This engine enables the 2022 GLib API, whose signal passes JSCValue
 * directly. The message is a bounded integer and never contains typed text. */
static void webkit_input_focus_message_cb(void *manager,
        void *message_value, void *user_data)
{
    long long now;
    void *value = message_value;
    int focus_kind;
    bool was_active;
    bool was_rich;

    (void)manager;
    (void)user_data;
    if (!value || !g_jsc_value_is_number_fn ||
            !g_jsc_value_is_number_fn(value) ||
            !g_jsc_value_to_int32_fn)
        return;
    focus_kind = (int)g_jsc_value_to_int32_fn(value);
    if (focus_kind < 0 || focus_kind > 2)
        return;

    now = now_ms();
    was_active = g_state.browser_editor_active;
    was_rich = g_state.browser_editor_rich;
    g_state.browser_editor_active = focus_kind != 0;
    g_state.browser_editor_rich = focus_kind == 2;
    if (g_state.browser_editor_active) {
        g_state.browser_editor_last_activity_ms = now;
        g_state.browser_governor_interaction_grace_until_ms =
            now + BROWSER_GOV_INTERACTION_GRACE_MS;
    }
    if (g_app_diagnostics_enabled &&
            (was_active != g_state.browser_editor_active ||
             was_rich != g_state.browser_editor_rich)) {
        app_log("GATE9_INPUT_FOCUS active=%d rich=%d native_ime=%d transport=script-message",
                g_state.browser_editor_active ? 1 : 0,
                g_state.browser_editor_rich ? 1 : 0,
                g_native_input_context_focused ? 1 : 0);
    }
}

#define BROWSER_FILE_CHOOSER_MAX_FILES 8
#define BROWSER_FILE_CHOOSER_PATH_MAX 1024

static int browser_file_chooser_collect_paths(const char *data,
        char paths[BROWSER_FILE_CHOOSER_MAX_FILES][BROWSER_FILE_CHOOSER_PATH_MAX],
        int capacity)
{
    const char *cursor;
    int count = 0;

    if (!data || !data[0] || capacity <= 0) {
        return 0;
    }
    cursor = data;
    while (count < capacity) {
        const char *uri = strstr(cursor, "file://");
        const char *plain = strstr(cursor, "/accounts/");
        const char *start;
        const char *end;

        if (uri && (!plain || uri <= plain)) {
            char encoded[BROWSER_FILE_CHOOSER_PATH_MAX];
            char *decoded;
            size_t length;

            start = uri;
            end = start;
            while (*end && *end != '"' && *end != '\'' && *end != ',' &&
                    *end != ']' && *end != '\r' && *end != '\n' && *end != ' ') {
                ++end;
            }
            length = (size_t)(end - start);
            if (length >= sizeof(encoded)) {
                length = sizeof(encoded) - 1;
            }
            memcpy(encoded, start, length);
            encoded[length] = '\0';
            decoded = navigator_invoke_uri_to_local_path(encoded);
            if (decoded && decoded[0]) {
                snprintf(paths[count], BROWSER_FILE_CHOOSER_PATH_MAX, "%s", decoded);
                ++count;
            }
            if (decoded) {
                bps_free(decoded);
            }
            cursor = *end ? end + 1 : end;
        } else if (plain) {
            size_t length;
            start = plain;
            end = start;
            while (*end && *end != '"' && *end != '\'' && *end != ',' &&
                    *end != ']' && *end != '\r' && *end != '\n') {
                ++end;
            }
            length = (size_t)(end - start);
            if (length >= BROWSER_FILE_CHOOSER_PATH_MAX) {
                length = BROWSER_FILE_CHOOSER_PATH_MAX - 1;
            }
            memcpy(paths[count], start, length);
            paths[count][length] = '\0';
            ++count;
            cursor = *end ? end + 1 : end;
        } else {
            break;
        }
        if (!*cursor) {
            break;
        }
    }
    return count;
}

static int webkit_run_file_chooser_cb(void *web_view, void *request, void *user_data)
{
    navigator_invoke_invocation_t *invocation = NULL;
    const char * const *mime_types = NULL;
    const char *first_mime = "(any)";
    int multiple = 0;
    int rc;

    (void)web_view;
    (void)user_data;
    if (!request || !g_webkit_file_chooser_request_select_files_fn ||
            !g_webkit_file_chooser_request_cancel_fn) {
        app_log("GATE9_FILE_CHOOSER unavailable request=%p select=%p cancel=%p",
                request,
                (void *)g_webkit_file_chooser_request_select_files_fn,
                (void *)g_webkit_file_chooser_request_cancel_fn);
        return 0;
    }
    if (g_webkit_file_chooser_request) {
        g_webkit_file_chooser_request_cancel_fn(g_webkit_file_chooser_request);
        g_object_unref(g_webkit_file_chooser_request);
        g_webkit_file_chooser_request = NULL;
    }
    if (g_webkit_file_chooser_request_get_mime_types_fn) {
        mime_types = g_webkit_file_chooser_request_get_mime_types_fn(request);
        if (mime_types && mime_types[0]) {
            first_mime = mime_types[0];
        }
    }
    if (g_webkit_file_chooser_request_get_select_multiple_fn) {
        multiple = g_webkit_file_chooser_request_get_select_multiple_fn(request);
    }
    g_webkit_file_chooser_request = g_object_ref(request);

    rc = navigator_invoke_invocation_create(&invocation);
    if (rc == BPS_SUCCESS && invocation) {
        navigator_invoke_invocation_set_target(invocation, "sys.filepicker.target");
        navigator_invoke_invocation_set_action(invocation, "bb.action.OPEN");
        navigator_invoke_invocation_set_type(invocation,
                "application/vnd.blackberry.file_picker");
        rc = navigator_invoke_invocation_send(invocation);
        navigator_invoke_invocation_destroy(invocation);
    }
    app_log("GATE9_FILE_CHOOSER_OPEN rc=%d errno=%d multiple=%d mime=%s",
            rc, errno, multiple ? 1 : 0, first_mime);
    if (rc != BPS_SUCCESS) {
        g_webkit_file_chooser_request_cancel_fn(g_webkit_file_chooser_request);
        g_object_unref(g_webkit_file_chooser_request);
        g_webkit_file_chooser_request = NULL;
        set_browser_status(&g_state, "File picker unavailable");
        return 1;
    }
    set_browser_status(&g_state, "Choose a file...");
    browser_governor_suspend_page(&g_state, device_free_memory_mb());
    return 1;
}

static bool browser_handle_file_picker_event(bps_event_t *event)
{
    const char *reason;
    const char *data_type;
    const char *data;
    char paths[BROWSER_FILE_CHOOSER_MAX_FILES][BROWSER_FILE_CHOOSER_PATH_MAX];
    const char *selected[BROWSER_FILE_CHOOSER_MAX_FILES + 1];
    int count;
    int i;
    int allow_multiple = 0;

    if (!g_webkit_file_chooser_request || !event) {
        return false;
    }
    reason = navigator_event_get_card_closed_reason(event);
    data_type = navigator_event_get_card_closed_data_type(event);
    data = navigator_event_get_card_closed_data(event);
    memset(paths, 0, sizeof(paths));
    count = browser_file_chooser_collect_paths(data, paths,
            BROWSER_FILE_CHOOSER_MAX_FILES);
    if (g_webkit_file_chooser_request_get_select_multiple_fn) {
        allow_multiple = g_webkit_file_chooser_request_get_select_multiple_fn(
                g_webkit_file_chooser_request);
    }
    if (!allow_multiple && count > 1) {
        count = 1;
    }
    if (count > 0) {
        for (i = 0; i < count; ++i) {
            selected[i] = paths[i];
        }
        selected[count] = NULL;
        g_webkit_file_chooser_request_select_files_fn(
                g_webkit_file_chooser_request, selected);
        set_browser_status(&g_state, "File selected");
    } else {
        g_webkit_file_chooser_request_cancel_fn(g_webkit_file_chooser_request);
        set_browser_status(&g_state, "File selection canceled");
    }
    app_log("GATE9_FILE_CHOOSER_CLOSE reason=%s type=%s selected=%d data_length=%zu",
            reason ? reason : "(null)", data_type ? data_type : "(null)",
            count, data ? strlen(data) : 0);
    g_object_unref(g_webkit_file_chooser_request);
    g_webkit_file_chooser_request = NULL;
    browser_governor_resume_page(&g_state, "file-picker-closed");
    return true;
}

/* WebKitPolicyDecisionType::NEW_WINDOW_ACTION is 1 in WebKitGTK/WPE 2.44.
 * Keep all target=_blank/window.open navigation in the one product WebView.
 * The document-start JavaScript policy remains useful for early click
 * rewriting, but native policy handling also covers redirects and script
 * requests that bypass that DOM hook. */
static bool browser_load_new_window_action_in_current_view(void *navigation_action,
        const char *reason)
{
    static char last_uri[BROWSER_URL_LEN];
    static long long last_load_ms;
    void *request;
    const char *uri;
    char uri_copy[BROWSER_URL_LEN];
    char log_uri[BROWSER_URL_LEN];
    long long now;

    if (!navigation_action || !g_webkit_navigation_action_get_request_fn ||
            !g_webkit_uri_request_get_uri_fn)
        return false;
    request = g_webkit_navigation_action_get_request_fn(navigation_action);
    uri = request ? g_webkit_uri_request_get_uri_fn(request) : NULL;
    if (!uri || !uri[0]) {
        app_log("GATE5_SINGLE_VIEW_NEW_WINDOW ignored reason=%s uri=(empty)",
                reason ? reason : "unknown");
        return false;
    }
    if (browser_uri_scheme_is(uri, "slack")) {
        set_browser_status(&g_state,
                "Slack app link kept in the current web page");
        app_log("GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack source=%s",
                reason ? reason : "new-window");
        return true;
    }
    snprintf(uri_copy, sizeof(uri_copy), "%s", uri);
    browser_uri_for_log(uri_copy, log_uri, sizeof(log_uri));
    now = now_ms();
    if (last_uri[0] && !strcmp(last_uri, uri_copy) &&
            last_load_ms > 0 && now - last_load_ms < 750) {
        app_log("GATE5_SINGLE_VIEW_NEW_WINDOW duplicate=1 reason=%s uri=%s",
                reason ? reason : "unknown", log_uri);
        return true;
    }
    snprintf(last_uri, sizeof(last_uri), "%s", uri_copy);
    last_load_ms = now;
    browser_load_url(&g_state, uri_copy);
    app_log("GATE5_SINGLE_VIEW_NEW_WINDOW redirected=1 reason=%s uri=%s view=%p",
            reason ? reason : "unknown", log_uri, g_webkit_view);
    return true;
}

static int webkit_decide_policy_cb(void *web_view, void *decision,
        int decision_type, void *user_data)
{
    void *navigation_action = NULL;
    void *request = NULL;
    const char *uri = NULL;
    char compat_uri[BROWSER_URL_LEN];
    char log_uri[BROWSER_URL_LEN];
    char log_compat_uri[BROWSER_URL_LEN];

    (void)user_data;
    if (!decision || (decision_type != 0 && decision_type != 1))
        return 0;
    if (g_webkit_navigation_policy_decision_get_navigation_action_fn) {
        navigation_action =
            g_webkit_navigation_policy_decision_get_navigation_action_fn(decision);
    }
    if (navigation_action && g_webkit_navigation_action_get_request_fn &&
            g_webkit_uri_request_get_uri_fn) {
        request = g_webkit_navigation_action_get_request_fn(navigation_action);
        uri = request ? g_webkit_uri_request_get_uri_fn(request) : NULL;
    }
    if (web_view == g_chrome_webkit_view) {
        if (!uri || !uri[0] || strncmp(uri, "bb10chrome:", 11) != 0)
            return 0;
        if (g_webkit_policy_decision_ignore_fn)
            g_webkit_policy_decision_ignore_fn(decision);
        if (strcmp(uri + 11, "back") == 0)
            browser_go_back(&g_state);
        else if (strcmp(uri + 11, "forward") == 0)
            browser_go_forward(&g_state);
        else if (strcmp(uri + 11, "reload") == 0)
            browser_reload(&g_state);
        app_log("GATE9_CHROME_COMMAND uri=%s", uri);
        return 1;
    }
    if (web_view != g_webkit_view)
        return 0;
    if (uri && uri[0]) {
        const char *slack_fallback_source = NULL;
        if (browser_uri_scheme_is(uri, "slack")) {
            if (g_webkit_policy_decision_ignore_fn)
                g_webkit_policy_decision_ignore_fn(decision);
            set_browser_status(&g_state,
                    "Slack app link kept in the current web page");
            app_log("GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack source=decide-policy decision_type=%d",
                    decision_type);
            return 1;
        }
        if (browser_should_block_slack_cdn_watchdog_reload(uri,
                    &slack_fallback_source)) {
            if (g_webkit_policy_decision_ignore_fn)
                g_webkit_policy_decision_ignore_fn(decision);
            browser_uri_for_log(g_state.browser_committed_url,
                    log_uri, sizeof(log_uri));
            browser_uri_for_log(uri,
                    log_compat_uri, sizeof(log_compat_uri));
            app_log("GATE5_SLACK_CDN_WATCHDOG blocked=1 policy=after-load-finished source=%s since_finish_ms=%lld title_length=%zu from=%s to=%s",
                    slack_fallback_source ? slack_fallback_source : "unknown",
                    now_ms() - g_state.browser_last_load_finish_ms,
                    strlen(g_state.browser_title),
                    log_uri,
                    log_compat_uri);
            return 1;
        }
        snprintf(compat_uri, sizeof(compat_uri), "%s", uri);
        if (browser_apply_youtube_mobile_compat(compat_uri,
                    sizeof(compat_uri), "decide-policy") &&
                strcmp(compat_uri, uri) != 0) {
            if (g_webkit_policy_decision_ignore_fn)
                g_webkit_policy_decision_ignore_fn(decision);
            browser_uri_for_log(uri, log_uri, sizeof(log_uri));
            browser_uri_for_log(compat_uri,
                    log_compat_uri, sizeof(log_compat_uri));
            app_log("GATE5_YOUTUBE_MOBILE redirected=1 from=%s to=%s",
                    log_uri, log_compat_uri);
            browser_load_url(&g_state, compat_uri);
            return 1;
        }
        snprintf(compat_uri, sizeof(compat_uri), "%s", uri);
        if (browser_apply_telegram_worker_compat(compat_uri,
                    sizeof(compat_uri), "decide-policy") &&
                strcmp(compat_uri, uri) != 0) {
            if (g_webkit_policy_decision_ignore_fn)
                g_webkit_policy_decision_ignore_fn(decision);
            browser_uri_for_log(uri, log_uri, sizeof(log_uri));
            browser_uri_for_log(compat_uri,
                    log_compat_uri, sizeof(log_compat_uri));
            app_log("GATE5_TELEGRAM_WORKER redirected=1 from=%s to=%s",
                    log_uri, log_compat_uri);
            browser_load_url(&g_state, compat_uri);
            return 1;
        }
        browser_apply_indexeddb_policy_for_url(uri, "decide-policy", false);
        /* A policy callback may represent a subframe. Promote Slack's UA
         * before its top-level request, but never restore the base UA for
         * Google/about:srcdoc CAPTCHA children here. Top-level
         * notify::uri performs the authoritative restore. */
        if (browser_url_is_slack_web(uri))
            browser_apply_user_agent_policy_for_url(uri,
                    "decide-policy-slack");
    }
    if (decision_type != 1)
        return 0;
    /* Ignore the original new-window decision even if its URI cannot be
     * represented by the single-view shell. This prevents a second WebView. */
    if (g_webkit_policy_decision_ignore_fn)
        g_webkit_policy_decision_ignore_fn(decision);
    browser_load_new_window_action_in_current_view(navigation_action,
            "decide-policy");
    return 1;
}

static void *webkit_create_cb(void *web_view, void *navigation_action,
        void *user_data)
{
    (void)user_data;
    if (web_view == g_webkit_view) {
        browser_load_new_window_action_in_current_view(navigation_action,
                "create-fallback");
    }
    /* Returning NULL is deliberate: this shell owns exactly one WebView. */
    return NULL;
}

static void connect_webkit_load_diagnostics(void *view)
{
    char error[256];
    unsigned long input_focus_signal_id = 0;
    unsigned long policy_signal_id = 0;
    unsigned long create_signal_id = 0;

    if (!view) {
        return;
    }

    if (!g_signal_connect_data_fn) {
        g_gobject_handle = dlopen("libgobject-2.0.so.0", RTLD_NOW | RTLD_GLOBAL);
        if (!g_gobject_handle) {
            app_log("gobject dlopen failed error=%s", dlerror());
            return;
        }

        if (!resolve_jsc_symbol(g_gobject_handle, "g_signal_connect_data",
                    (void **)&g_signal_connect_data_fn, error, sizeof(error))) {
            app_log("gobject symbol failed %s", error);
            return;
        }
        app_log("gobject symbol ok g_signal_connect_data=%p",
                (void *)g_signal_connect_data_fn);
    }

    g_signal_connect_data_fn(view,
            "load-changed",
            (void *)webkit_load_changed_cb,
            NULL,
            NULL,
            0);
    g_signal_connect_data_fn(view,
            "notify::uri",
            (void *)webkit_uri_changed_cb,
            NULL,
            NULL,
            0);
    g_signal_connect_data_fn(view,
            "load-failed",
            (void *)webkit_load_failed_cb,
            NULL,
            NULL,
            0);
    g_signal_connect_data_fn(view,
            "load-failed-with-tls-errors",
            (void *)webkit_load_failed_with_tls_errors_cb,
            NULL,
            NULL,
            0);
    g_signal_connect_data_fn(view,
            "web-process-terminated",
            (void *)webkit_web_process_terminated_cb,
            NULL,
            NULL,
            0);
    if (g_webkit_navigation_policy_decision_get_navigation_action_fn &&
            g_webkit_navigation_action_get_request_fn &&
            g_webkit_uri_request_get_uri_fn &&
            g_webkit_policy_decision_ignore_fn) {
        policy_signal_id = g_signal_connect_data_fn(view,
                "decide-policy",
                (void *)webkit_decide_policy_cb,
                NULL,
                NULL,
                0);
        create_signal_id = g_signal_connect_data_fn(view,
                "create",
                (void *)webkit_create_cb,
                NULL,
                NULL,
                0);
    }
    app_log("GATE5_SINGLE_VIEW_POLICY policy_connected=%d policy_signal_id=%lu create_connected=%d create_signal_id=%lu",
            policy_signal_id ? 1 : 0, policy_signal_id,
            create_signal_id ? 1 : 0, create_signal_id);
    if (g_webkit_file_chooser_request_select_files_fn &&
            g_webkit_file_chooser_request_cancel_fn) {
        unsigned long chooser_signal_id = g_signal_connect_data_fn(view,
                "run-file-chooser",
                (void *)webkit_run_file_chooser_cb,
                NULL,
                NULL,
                0);
        app_log("GATE9_FILE_CHOOSER connected=%d signal_id=%lu target=sys.filepicker.target",
                chooser_signal_id ? 1 : 0, chooser_signal_id);
    } else {
        app_log("GATE9_FILE_CHOOSER connected=0 reason=api-missing");
    }
    if (view == g_webkit_view &&
            g_webkit_web_view_get_user_content_manager_fn &&
            g_webkit_user_content_manager_register_script_message_handler_fn &&
            g_jsc_value_is_number_fn &&
            g_jsc_value_to_int32_fn) {
        void *manager =
            g_webkit_web_view_get_user_content_manager_fn(view);
        int registered = 0;

        if (manager) {
            input_focus_signal_id = g_signal_connect_data_fn(manager,
                    "script-message-received::" INPUT_FOCUS_MESSAGE_HANDLER,
                    (void *)webkit_input_focus_message_cb,
                    NULL,
                    NULL,
                    0);
            if (input_focus_signal_id) {
                registered =
                    g_webkit_user_content_manager_register_script_message_handler_fn(
                            manager, INPUT_FOCUS_MESSAGE_HANDLER, NULL);
            }
        }
        app_log("GATE9_INPUT_FOCUS_BRIDGE registered=%d connected=%d signal_id=%lu transport=script-message value_api=direct-jsc payload=int",
                registered ? 1 : 0,
                input_focus_signal_id ? 1 : 0,
                input_focus_signal_id);
    } else if (view == g_webkit_view) {
        app_log("GATE9_INPUT_FOCUS_BRIDGE registered=0 connected=0 reason=api-missing");
    }
    app_log("webkit load diagnostics connected view=%p", view);
}

static bool wait_for_webkit_title_contains(WebKitWebViewGetTitleFn get_title_fn,
        void *view,
        const char *needle,
        const char *reason,
        unsigned max_wait_passes,
        char *out_title,
        size_t out_title_size,
        unsigned *out_wait_pass)
{
    const char *title = NULL;
    unsigned wait_pass = 0;
    bool matched = false;

    if (out_title && out_title_size > 0) {
        out_title[0] = '\0';
    }

    for (wait_pass = 0; wait_pass < max_wait_passes; wait_pass++) {
        pump_glib_main_context(reason, 4);
        title = get_title_fn(view);
        if (title && out_title && out_title_size > 0) {
            snprintf(out_title, out_title_size, "%s", title);
        }
        if (title && strstr(title, needle)) {
            matched = true;
            break;
        }
        usleep(10000);
    }

    if (out_wait_pass) {
        *out_wait_pass = wait_pass;
    }

    app_log("wpe title wait reason=%s wait_pass=%u matched=%d needle=%s title=%s",
            reason ? reason : "unknown",
            wait_pass,
            matched ? 1 : 0,
            needle ? needle : "(null)",
            title ? title : "(null)");

    return matched;
}

static bool run_wpe_local_html_smoke(app_state_t *state, void *webkit_handle, void *wpe_handle,
        WPERendererHostCreateClientFn wpe_renderer_host_create_client_fn,
        WPERendererBackendEGLCreateFn wpe_renderer_backend_egl_create_fn,
        WPERendererBackendEGLDestroyFn wpe_renderer_backend_egl_destroy_fn,
        WPERendererBackendEGLGetNativeDisplayFn wpe_renderer_backend_egl_get_native_display_fn,
        WPERendererBackendEGLTargetCreateFn wpe_renderer_backend_egl_target_create_fn,
        WPERendererBackendEGLTargetDestroyFn wpe_renderer_backend_egl_target_destroy_fn,
        WPERendererBackendEGLTargetInitializeFn wpe_renderer_backend_egl_target_initialize_fn,
        WPERendererBackendEGLTargetGetNativeWindowFn wpe_renderer_backend_egl_target_get_native_window_fn)
{
    (void)wpe_renderer_backend_egl_create_fn;
    (void)wpe_renderer_backend_egl_destroy_fn;
    (void)wpe_renderer_backend_egl_get_native_display_fn;
    (void)wpe_renderer_backend_egl_target_create_fn;
    (void)wpe_renderer_backend_egl_target_destroy_fn;
    (void)wpe_renderer_backend_egl_target_initialize_fn;
    (void)wpe_renderer_backend_egl_target_get_native_window_fn;
    static const char *html =
        "<!doctype html>"
        "<meta charset='utf-8'>"
        "<title>BB10Browser Loading</title>"
        "<style>"
        "html,body{margin:0;background:#eef1f5;color:#27303a;font:26px 'Malgun Gothic',Arial,sans-serif;}"
        "main{padding:52px 36px;}"
        "h1{font-size:38px;margin:0 0 18px;color:#111820;}"
        "p{margin:12px 0;line-height:1.45;color:#59636f;}"
        ".bar{height:8px;margin-top:28px;background:#d7dde5;border-radius:4px;overflow:hidden;}"
        ".bar:after{content:'';display:block;width:42%;height:100%;background:#2f80ed;}"
        "</style>"
        "<main>"
        "<h1>BB10Browser</h1>"
        "<p>Loading page...</p><div class='bar'></div>"
        "</main>";
    WPEViewBackendCreateWithBackendInterfaceFn wpe_view_backend_create_with_backend_interface_fn = NULL;
    WPEViewBackendDestroyFn wpe_view_backend_destroy_fn = NULL;
    WPEViewBackendDispatchSetSizeFn wpe_view_backend_dispatch_set_size_fn = NULL;
    WPEViewBackendDispatchSetDeviceScaleFactorFn
        wpe_view_backend_dispatch_set_device_scale_factor_fn = NULL;
    WPEViewBackendAddActivityStateFn wpe_view_backend_add_activity_state_fn = NULL;
    WPEViewBackendDispatchPointerEventFn wpe_view_backend_dispatch_pointer_event_fn = NULL;
    WPEViewBackendDispatchAxisEventFn wpe_view_backend_dispatch_axis_event_fn = NULL;
    WPEViewBackendDispatchTouchEventFn wpe_view_backend_dispatch_touch_event_fn = NULL;
    WPEViewBackendDispatchKeyboardEventFn wpe_view_backend_dispatch_keyboard_event_fn = NULL;
    WebKitWebViewBackendNewFn webkit_web_view_backend_new_fn = NULL;
    WebKitWebContextNewFn webkit_web_context_new_fn = NULL;
    WebKitWebContextNewFn webkit_web_context_new_ephemeral_fn = NULL;
    WebKitWebContextSetTLSErrorsPolicyFn webkit_web_context_set_tls_errors_policy_fn = NULL;
    WebKitWebViewNewFn webkit_web_view_new_fn = NULL;
    WebKitWebViewNewWithContextFn webkit_web_view_new_with_context_fn = NULL;
    WebKitWebViewGetTypeFn webkit_web_view_get_type_fn = NULL;
    GObjectNewFn gobject_new_fn = NULL;
    WebKitWebViewLoadHTMLFn webkit_web_view_load_html_fn = NULL;
    WebKitWebViewLoadURIFn webkit_web_view_load_uri_fn = NULL;
    WebKitWebViewGetTitleFn webkit_web_view_get_title_fn = NULL;
    char local_title[128];
    char chrome_title[128];
    char chrome_html_path[768];
    char *chrome_html = NULL;
    size_t chrome_html_length = 0;
    char error[256];
    unsigned wait_pass = 0;
    uint32_t activity_state = WPE_VIEW_ACTIVITY_STATE_VISIBLE |
        WPE_VIEW_ACTIVITY_STATE_FOCUSED |
        WPE_VIEW_ACTIVITY_STATE_IN_WINDOW;

    app_log("wpe local html smoke start");

#define LOAD_LOCAL_WPE_SYMBOL(field, fn_type, exported_name) \
    do { \
        void *symbol = NULL; \
        if (!resolve_jsc_symbol(wpe_handle, exported_name, &symbol, error, sizeof(error))) { \
            set_wpe_status(state, false, "WPE_HTML_FAIL %s", error); \
            return false; \
        } \
        field = (fn_type)symbol; \
        app_log("libwpe symbol ok %s=%p", exported_name, symbol); \
    } while (0)

#define LOAD_LOCAL_WEBKIT_SYMBOL(field, fn_type, exported_name) \
    do { \
        void *symbol = NULL; \
        if (!resolve_jsc_symbol(webkit_handle, exported_name, &symbol, error, sizeof(error))) { \
            set_wpe_status(state, false, "WPE_HTML_FAIL %s", error); \
            return false; \
        } \
        field = (fn_type)symbol; \
        app_log("webkit symbol ok %s=%p", exported_name, symbol); \
    } while (0)

    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_create_with_backend_interface_fn,
            WPEViewBackendCreateWithBackendInterfaceFn,
            "wpe_view_backend_create_with_backend_interface");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_destroy_fn,
            WPEViewBackendDestroyFn,
            "wpe_view_backend_destroy");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_dispatch_set_size_fn,
            WPEViewBackendDispatchSetSizeFn,
            "wpe_view_backend_dispatch_set_size");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_dispatch_set_device_scale_factor_fn,
            WPEViewBackendDispatchSetDeviceScaleFactorFn,
            "wpe_view_backend_dispatch_set_device_scale_factor");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_add_activity_state_fn,
            WPEViewBackendAddActivityStateFn,
            "wpe_view_backend_add_activity_state");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_dispatch_pointer_event_fn,
            WPEViewBackendDispatchPointerEventFn,
            "wpe_view_backend_dispatch_pointer_event");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_dispatch_axis_event_fn,
            WPEViewBackendDispatchAxisEventFn,
            "wpe_view_backend_dispatch_axis_event");
    LOAD_LOCAL_WPE_SYMBOL(wpe_view_backend_dispatch_touch_event_fn,
            WPEViewBackendDispatchTouchEventFn,
            "wpe_view_backend_dispatch_touch_event");
    if (resolve_jsc_symbol(wpe_handle, "wpe_view_backend_dispatch_keyboard_event",
                (void **)&wpe_view_backend_dispatch_keyboard_event_fn, error, sizeof(error))) {
        app_log("wpe symbol ok wpe_view_backend_dispatch_keyboard_event=%p",
                (void *)wpe_view_backend_dispatch_keyboard_event_fn);
    } else {
        app_log("wpe optional symbol missing %s", error);
    }

    LOAD_LOCAL_WEBKIT_SYMBOL(webkit_web_view_backend_new_fn,
            WebKitWebViewBackendNewFn,
            "webkit_web_view_backend_new");
    LOAD_LOCAL_WEBKIT_SYMBOL(webkit_web_context_new_fn,
            WebKitWebContextNewFn,
            "webkit_web_context_new");
    if (resolve_jsc_symbol(webkit_handle, "webkit_web_context_new_ephemeral",
                (void **)&webkit_web_context_new_ephemeral_fn, error, sizeof(error))) {
        app_log("webkit symbol ok webkit_web_context_new_ephemeral=%p",
                (void *)webkit_web_context_new_ephemeral_fn);
    } else {
        app_log("webkit optional symbol missing %s", error);
    }
    if (resolve_jsc_symbol(webkit_handle, "webkit_web_context_set_tls_errors_policy",
                (void **)&webkit_web_context_set_tls_errors_policy_fn, error, sizeof(error))) {
        app_log("webkit symbol ok webkit_web_context_set_tls_errors_policy=%p",
                (void *)webkit_web_context_set_tls_errors_policy_fn);
    } else {
        app_log("webkit optional symbol missing %s", error);
    }
    LOAD_LOCAL_WEBKIT_SYMBOL(webkit_web_view_new_fn,
            WebKitWebViewNewFn,
            "webkit_web_view_new");
    if (resolve_jsc_symbol(webkit_handle, "webkit_web_view_new_with_context",
                (void **)&webkit_web_view_new_with_context_fn, error, sizeof(error))) {
        app_log("webkit symbol ok webkit_web_view_new_with_context=%p api=legacy",
                (void *)webkit_web_view_new_with_context_fn);
    } else {
        app_log("GATE5_API2_VIEW_CONSTRUCTOR legacy_with_context=0 reason=%s", error);
        if (!g_gobject_handle) {
            g_gobject_handle = dlopen("libgobject-2.0.so.0", RTLD_NOW | RTLD_GLOBAL);
        }
        if (!resolve_jsc_symbol(webkit_handle, "webkit_web_view_get_type",
                    (void **)&webkit_web_view_get_type_fn, error, sizeof(error)) ||
                !g_gobject_handle ||
                !resolve_jsc_symbol(g_gobject_handle, "g_object_new",
                    (void **)&gobject_new_fn, error, sizeof(error))) {
            set_wpe_status(state, false, "WPE_HTML_FAIL API2 constructor unavailable: %s", error);
            return false;
        }
        app_log("GATE5_API2_VIEW_CONSTRUCTOR get_type=%p g_object_new=%p",
                (void *)webkit_web_view_get_type_fn, (void *)gobject_new_fn);
    }
    LOAD_LOCAL_WEBKIT_SYMBOL(webkit_web_view_load_html_fn,
            WebKitWebViewLoadHTMLFn,
            "webkit_web_view_load_html");
    LOAD_LOCAL_WEBKIT_SYMBOL(webkit_web_view_load_uri_fn,
            WebKitWebViewLoadURIFn,
            "webkit_web_view_load_uri");
    LOAD_LOCAL_WEBKIT_SYMBOL(webkit_web_view_get_title_fn,
            WebKitWebViewGetTitleFn,
            "webkit_web_view_get_title");

#undef LOAD_LOCAL_WEBKIT_SYMBOL
#undef LOAD_LOCAL_WPE_SYMBOL

    g_wpe_view_backend_dispatch_set_size_fn = wpe_view_backend_dispatch_set_size_fn;
    g_wpe_view_backend_dispatch_set_device_scale_factor_fn =
        wpe_view_backend_dispatch_set_device_scale_factor_fn;
    g_wpe_view_backend_dispatch_pointer_event_fn = wpe_view_backend_dispatch_pointer_event_fn;
    g_wpe_view_backend_dispatch_axis_event_fn = wpe_view_backend_dispatch_axis_event_fn;
    g_wpe_view_backend_dispatch_touch_event_fn = wpe_view_backend_dispatch_touch_event_fn;
    g_wpe_view_backend_dispatch_keyboard_event_fn = wpe_view_backend_dispatch_keyboard_event_fn;
    g_wpe_view_backend_add_activity_state_fn = wpe_view_backend_add_activity_state_fn;
    {
        void *remove_symbol = NULL;
        if (resolve_jsc_symbol(wpe_handle, "wpe_view_backend_remove_activity_state",
                    &remove_symbol, error, sizeof(error))) {
            g_wpe_view_backend_remove_activity_state_fn =
                (WPEViewBackendAddActivityStateFn)remove_symbol;
            app_log("libwpe optional symbol ok wpe_view_backend_remove_activity_state=%p",
                    remove_symbol);
        } else {
            app_log("libwpe optional symbol missing %s", error);
        }
    }
    g_webkit_web_view_load_html_fn = webkit_web_view_load_html_fn;
    g_webkit_web_view_load_uri_fn = webkit_web_view_load_uri_fn;
    g_webkit_web_view_get_title_fn = webkit_web_view_get_title_fn;

#define LOAD_OPTIONAL_WEBKIT_SYMBOL(field, fn_type, exported_name) \
    do { \
        void *symbol = NULL; \
        if (resolve_jsc_symbol(webkit_handle, exported_name, &symbol, error, sizeof(error))) { \
            field = (fn_type)symbol; \
            app_log("webkit optional symbol ok %s=%p", exported_name, symbol); \
        } else { \
            field = NULL; \
            app_log("webkit optional symbol missing %s", error); \
        } \
    } while (0)

    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_reload_fn,
            WebKitWebViewReloadFn,
            "webkit_web_view_reload");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_set_zoom_level_fn,
            WebKitWebViewSetZoomLevelFn,
            "webkit_web_view_set_zoom_level");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_go_back_fn,
            WebKitWebViewGoBackFn,
            "webkit_web_view_go_back");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_go_forward_fn,
            WebKitWebViewGoForwardFn,
            "webkit_web_view_go_forward");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_can_go_back_fn,
            WebKitWebViewCanGoBackFn,
            "webkit_web_view_can_go_back");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_can_go_forward_fn,
            WebKitWebViewCanGoForwardFn,
            "webkit_web_view_can_go_forward");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_get_settings_fn,
            WebKitWebViewGetSettingsFn,
            "webkit_web_view_get_settings");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_get_estimated_load_progress_fn,
            WebKitWebViewGetEstimatedLoadProgressFn,
            "webkit_web_view_get_estimated_load_progress");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_get_uri_fn,
            WebKitWebViewGetURIFn,
            "webkit_web_view_get_uri");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(
            g_webkit_navigation_policy_decision_get_navigation_action_fn,
            WebKitNavigationPolicyDecisionGetNavigationActionFn,
            "webkit_navigation_policy_decision_get_navigation_action");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_navigation_action_get_request_fn,
            WebKitNavigationActionGetRequestFn,
            "webkit_navigation_action_get_request");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_uri_request_get_uri_fn,
            WebKitURIRequestGetURIFn,
            "webkit_uri_request_get_uri");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_policy_decision_ignore_fn,
            WebKitPolicyDecisionIgnoreFn,
            "webkit_policy_decision_ignore");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_get_user_content_manager_fn,
            WebKitWebViewGetUserContentManagerFn,
            "webkit_web_view_get_user_content_manager");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_style_sheet_new_fn,
            WebKitUserStyleSheetNewFn,
            "webkit_user_style_sheet_new");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_style_sheet_unref_fn,
            WebKitUserStyleSheetUnrefFn,
            "webkit_user_style_sheet_unref");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_manager_add_style_sheet_fn,
            WebKitUserContentManagerAddStyleSheetFn,
            "webkit_user_content_manager_add_style_sheet");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_script_new_fn,
            WebKitUserScriptNewFn,
            "webkit_user_script_new");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_script_unref_fn,
            WebKitUserScriptUnrefFn,
            "webkit_user_script_unref");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_manager_add_script_fn,
            WebKitUserContentManagerAddScriptFn,
            "webkit_user_content_manager_add_script");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(
            g_webkit_user_content_manager_register_script_message_handler_fn,
            WebKitUserContentManagerRegisterScriptMessageHandlerFn,
            "webkit_user_content_manager_register_script_message_handler");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_filter_store_new_fn,
            WebKitUserContentFilterStoreNewFn,
            "webkit_user_content_filter_store_new");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_filter_store_load_fn,
            WebKitUserContentFilterStoreLoadFn,
            "webkit_user_content_filter_store_load");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_filter_store_load_finish_fn,
            WebKitUserContentFilterStoreLoadFinishFn,
            "webkit_user_content_filter_store_load_finish");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_filter_store_save_from_file_fn,
            WebKitUserContentFilterStoreSaveFromFileFn,
            "webkit_user_content_filter_store_save_from_file");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_filter_store_save_from_file_finish_fn,
            WebKitUserContentFilterStoreSaveFromFileFinishFn,
            "webkit_user_content_filter_store_save_from_file_finish");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_manager_add_filter_fn,
            WebKitUserContentManagerAddFilterFn,
            "webkit_user_content_manager_add_filter");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_user_content_filter_unref_fn,
            WebKitUserContentFilterUnrefFn,
            "webkit_user_content_filter_unref");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_user_agent_fn,
            WebKitSettingsSetUserAgentFn,
            "webkit_settings_set_user_agent");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_javascript_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_javascript");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_javascript_can_open_windows_automatically_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_javascript_can_open_windows_automatically");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_webgl_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_webgl");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_webaudio_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_webaudio");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_media_stream_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_media_stream");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_mediasource_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_mediasource");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_accelerated_2d_canvas_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_accelerated_2d_canvas");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_html5_database_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_html5_database");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_html5_local_storage_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_html5_local_storage");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_offline_web_application_cache_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_offline_web_application_cache");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_page_cache_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_page_cache");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_developer_extras_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_developer_extras");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_settings_set_enable_write_console_messages_to_stdout_fn,
            WebKitSettingsSetBoolFn,
            "webkit_settings_set_enable_write_console_messages_to_stdout");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_context_set_cache_model_fn,
            WebKitWebContextSetCacheModelFn,
            "webkit_web_context_set_cache_model");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_context_set_preferred_languages_fn,
            WebKitWebContextSetPreferredLanguagesFn,
            "webkit_web_context_set_preferred_languages");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_context_clear_cache_fn,
            WebKitWebContextClearCacheFn,
            "webkit_web_context_clear_cache");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_context_get_website_data_manager_fn,
            WebKitWebContextGetWebsiteDataManagerFn,
            "webkit_web_context_get_website_data_manager");
    /* b59: 2.44 API 2.0 moved the data manager to the network session. The
     * legacy web-context getter above resolves to nothing on this engine, so
     * without this symbol the former 800MB governor cache clear was dead
     * code. */
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_network_session_get_website_data_manager_fn,
            WebKitNetworkSessionGetWebsiteDataManagerFn,
            "webkit_network_session_get_website_data_manager");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_website_data_manager_clear_fn,
            WebKitWebsiteDataManagerClearFn,
            "webkit_website_data_manager_clear");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_website_data_manager_clear_finish_fn,
            WebKitWebsiteDataManagerClearFinishFn,
            "webkit_website_data_manager_clear_finish");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_context_prefetch_dns_fn,
            WebKitWebContextPrefetchDNSFn,
            "webkit_web_context_prefetch_dns");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_get_network_session_fn,
            WebKitWebViewGetNetworkSessionFn,
            "webkit_web_view_get_network_session");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_network_session_new_fn,
            WebKitNetworkSessionNewFn,
            "webkit_network_session_new");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_network_session_get_cookie_manager_fn,
            WebKitNetworkSessionGetCookieManagerFn,
            "webkit_network_session_get_cookie_manager");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_network_session_prefetch_dns_fn,
            WebKitNetworkSessionPrefetchDNSFn,
            "webkit_network_session_prefetch_dns");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_cookie_manager_set_persistent_storage_fn,
            WebKitCookieManagerSetPersistentStorageFn,
            "webkit_cookie_manager_set_persistent_storage");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_terminate_web_process_fn,
            WebKitWebViewTerminateWebProcessFn,
            "webkit_web_view_terminate_web_process");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_input_method_context_get_type_fn,
            WebKitInputMethodContextGetTypeFn,
            "webkit_input_method_context_get_type");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_set_input_method_context_fn,
            WebKitWebViewSetInputMethodContextFn,
            "webkit_web_view_set_input_method_context");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_input_method_underline_new_fn,
            WebKitInputMethodUnderlineNewFn,
            "webkit_input_method_underline_new");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_run_javascript_fn,
            WebKitWebViewRunJavascriptFn,
            "webkit_web_view_run_javascript");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_run_javascript_finish_fn,
            WebKitWebViewRunJavascriptFinishFn,
            "webkit_web_view_run_javascript_finish");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_javascript_result_get_js_value_fn,
            WebKitJavascriptResultGetJSValueFn,
            "webkit_javascript_result_get_js_value");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_javascript_result_unref_fn,
            WebKitJavascriptResultUnrefFn,
            "webkit_javascript_result_unref");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_evaluate_javascript_fn,
            WebKitWebViewEvaluateJavascriptFn,
            "webkit_web_view_evaluate_javascript");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_web_view_evaluate_javascript_finish_fn,
            WebKitWebViewEvaluateJavascriptFinishFn,
            "webkit_web_view_evaluate_javascript_finish");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_jsc_value_to_string_fn,
            JSCValueToStringFn,
            "jsc_value_to_string");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_jsc_value_is_number_fn,
            JSCValueIsNumberFn,
            "jsc_value_is_number");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_jsc_value_to_int32_fn,
            JSCValueToInt32Fn,
            "jsc_value_to_int32");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_file_chooser_request_get_mime_types_fn,
            WebKitFileChooserRequestGetMimeTypesFn,
            "webkit_file_chooser_request_get_mime_types");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_file_chooser_request_get_select_multiple_fn,
            WebKitFileChooserRequestGetSelectMultipleFn,
            "webkit_file_chooser_request_get_select_multiple");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_file_chooser_request_select_files_fn,
            WebKitFileChooserRequestSelectFilesFn,
            "webkit_file_chooser_request_select_files");
    LOAD_OPTIONAL_WEBKIT_SYMBOL(g_webkit_file_chooser_request_cancel_fn,
            WebKitFileChooserRequestCancelFn,
            "webkit_file_chooser_request_cancel");

#undef LOAD_OPTIONAL_WEBKIT_SYMBOL

    if ((!g_webkit_web_view_run_javascript_fn ||
                !g_webkit_web_view_run_javascript_finish_fn ||
                !g_webkit_javascript_result_get_js_value_fn) &&
            g_webkit_web_view_evaluate_javascript_fn &&
            g_webkit_web_view_evaluate_javascript_finish_fn) {
        g_webkit_web_view_run_javascript_fn = browser_evaluate_javascript_adapter;
        g_webkit_web_view_run_javascript_finish_fn =
            browser_evaluate_javascript_finish_adapter;
        g_webkit_javascript_result_get_js_value_fn =
            browser_evaluate_javascript_value_adapter;
        g_webkit_javascript_result_unref_fn =
            browser_evaluate_javascript_unref_adapter;
        app_log("GATE5_API2_JAVASCRIPT_ADAPTER enabled=1 evaluate=%p finish=%p",
                (void *)g_webkit_web_view_evaluate_javascript_fn,
                (void *)g_webkit_web_view_evaluate_javascript_finish_fn);
    } else {
        app_log("GATE5_API2_JAVASCRIPT_ADAPTER enabled=0 legacy=%d evaluate=%p finish=%p",
                g_webkit_web_view_run_javascript_fn &&
                g_webkit_web_view_run_javascript_finish_fn ? 1 : 0,
                (void *)g_webkit_web_view_evaluate_javascript_fn,
                (void *)g_webkit_web_view_evaluate_javascript_finish_fn);
    }

    if (resolve_jsc_symbol(RTLD_DEFAULT, "g_file_new_for_path",
                (void **)&g_file_new_for_path_fn, error, sizeof(error))) {
        app_log("gio optional symbol ok g_file_new_for_path=%p",
                (void *)g_file_new_for_path_fn);
    } else {
        g_file_new_for_path_fn = NULL;
        app_log("gio optional symbol missing %s", error);
    }

    ensure_glib_iteration_symbol();
    g_wpe_renderer_host_create_client_fn = wpe_renderer_host_create_client_fn;

    state->browser_profile = 0;
    state->browser_view_width = browser_profile_size(0);
    state->browser_view_height = browser_profile_height(0);
    g_wpe_html_smoke.renderer_fd = -1;
    g_wpe_html_smoke.width = (uint32_t)state->browser_view_width;
    g_wpe_html_smoke.height = (uint32_t)state->browser_view_height;
    app_log("wpe html renderer host client deferred");
    flush_runtime_logs_if_due(true);

    app_log("GATE0_WPE_HTML stage=view-backend-create-enter");
    flush_runtime_logs_if_due(true);
    g_wpe_view_backend = wpe_view_backend_create_with_backend_interface_fn(
            &g_bb10_wpe_view_backend_interface, &g_wpe_html_smoke);
    if (!g_wpe_view_backend) {
        close(g_wpe_html_smoke.renderer_fd);
        g_wpe_html_smoke.renderer_fd = -1;
        set_wpe_status(state, false, "WPE_HTML_FAIL wpe_view_backend_create returned NULL");
        return false;
    }
    app_log("wpe html view backend=%p", g_wpe_view_backend);
    flush_runtime_logs_if_due(true);

    wpe_view_backend_dispatch_set_device_scale_factor_fn(g_wpe_view_backend,
            g_device_scale_factor);
    wpe_view_backend_dispatch_set_size_fn(g_wpe_view_backend,
            (uint32_t)state->browser_view_width,
            (uint32_t)state->browser_view_height);
    app_log("GATE9_DEVICE_SCALE_APPLIED factor=%.2f size=%dx%d",
            (double)g_device_scale_factor,
            state->browser_view_width,
            state->browser_view_height);
    wpe_view_backend_add_activity_state_fn(g_wpe_view_backend, activity_state);
    app_log("wpe html activity set flags=%u", activity_state);
    flush_runtime_logs_if_due(true);

    app_log("GATE0_WPE_HTML stage=webkit-backend-create-enter");
    flush_runtime_logs_if_due(true);
    g_webkit_view_backend = webkit_web_view_backend_new_fn(g_wpe_view_backend, NULL, NULL);
    if (!g_webkit_view_backend) {
        wpe_view_backend_destroy_fn(g_wpe_view_backend);
        g_wpe_view_backend = NULL;
        close(g_wpe_html_smoke.renderer_fd);
        g_wpe_html_smoke.renderer_fd = -1;
        set_wpe_status(state, false, "WPE_HTML_FAIL webkit_web_view_backend_new returned NULL");
        return false;
    }
    app_log("wpe html webkit backend=%p", g_webkit_view_backend);
    flush_runtime_logs_if_due(true);

    app_log("wpe html context create call mode=default optional_ephemeral=%p",
            (void *)webkit_web_context_new_ephemeral_fn);
    app_log("GATE0_WPE_HTML stage=context-settings-enter");
    flush_runtime_logs_if_due(true);
    {
        /* P2 keeps the newly-correct QNX footprint monitor opt-in until its
         * thresholds have a clean device A/B. This prevents a formerly-dead
         * 256MB configuration from suddenly trimming every 30 seconds. */
        WebKitMemoryPressureSettingsNewFn mps_new_fn = NULL;
        WebKitMemoryPressureSettingsFreeFn mps_free_fn = NULL;
        WebKitMemoryPressureSettingsSetMemoryLimitFn mps_set_limit_fn = NULL;
        WebKitMemoryPressureSettingsSetDoubleFn mps_set_conservative_fn = NULL;
        WebKitMemoryPressureSettingsSetDoubleFn mps_set_strict_fn = NULL;
        WebKitMemoryPressureSettingsSetDoubleFn mps_set_kill_fn = NULL;
        WebKitMemoryPressureSettingsSetDoubleFn mps_set_poll_fn = NULL;
        WebKitWebContextGetTypeFn context_get_type_fn = NULL;
        GObjectNewFn gobject_new_fn = NULL;
        char value_buf[32];
        const char *limit_source = NULL;
        const char *monitor_source = NULL;
        const char *trace_source = NULL;
        const char *kill_source = NULL;
        const char *poll_source = NULL;
        const char *conservative_source = NULL;
        const char *strict_source = NULL;
        const char *kill_threshold_source = NULL;
        int limit_mb = BROWSER_WEBPROC_MEM_LIMIT_MB;
        int poll_seconds = 30;
        int conservative_percent = 33;
        int strict_percent = 50;
        int kill_threshold_percent = 0;
        bool have_explicit_limit = false;
        bool monitor_enabled = false;
        bool trace_enabled = false;
        bool kill_enabled = false;

        if (read_config_text(LOG_DIR "/mem-limit-mb.txt", "data/mem-limit-mb.txt",
                    value_buf, sizeof(value_buf), &limit_source)) {
            char *end = NULL;
            long parsed = strtol(value_buf, &end, 10);
            if (end != value_buf && *end == '\0' && parsed >= 128 && parsed <= 1536) {
                limit_mb = (int)parsed;
                have_explicit_limit = true;
            }
        }
        if (read_config_text(LOG_DIR "/memory-pressure-monitor.txt",
                    "data/memory-pressure-monitor.txt", value_buf,
                    sizeof(value_buf), &monitor_source))
            monitor_enabled = browser_text_is_true(value_buf);
        if (read_config_text(LOG_DIR "/memory-pressure-trace.txt",
                    "data/memory-pressure-trace.txt", value_buf,
                    sizeof(value_buf), &trace_source))
            trace_enabled = browser_text_is_true(value_buf);
        if (read_config_text(LOG_DIR "/memory-kill.txt",
                    "data/memory-kill.txt", value_buf,
                    sizeof(value_buf), &kill_source))
            kill_enabled = browser_text_is_true(value_buf);
        if (read_config_text(LOG_DIR "/memory-pressure-poll-seconds.txt",
                    "data/memory-pressure-poll-seconds.txt", value_buf,
                    sizeof(value_buf), &poll_source)) {
            char *end = NULL;
            long parsed = strtol(value_buf, &end, 10);
            if (end != value_buf && *end == '\0' && parsed >= 5 && parsed <= 300)
                poll_seconds = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/memory-pressure-conservative-percent.txt",
                    "data/memory-pressure-conservative-percent.txt", value_buf,
                    sizeof(value_buf), &conservative_source)) {
            char *end = NULL;
            long parsed = strtol(value_buf, &end, 10);
            if (end != value_buf && *end == '\0' && parsed >= 10 && parsed <= 80)
                conservative_percent = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/memory-pressure-strict-percent.txt",
                    "data/memory-pressure-strict-percent.txt", value_buf,
                    sizeof(value_buf), &strict_source)) {
            char *end = NULL;
            long parsed = strtol(value_buf, &end, 10);
            if (end != value_buf && *end == '\0' && parsed >= 20 && parsed <= 95)
                strict_percent = (int)parsed;
        }
        if (read_config_text(LOG_DIR "/memory-kill-threshold-percent.txt",
                    "data/memory-kill-threshold-percent.txt", value_buf,
                    sizeof(value_buf), &kill_threshold_source)) {
            char *end = NULL;
            long parsed = strtol(value_buf, &end, 10);
            if (end != value_buf && *end == '\0' && parsed >= 21 && parsed <= 300)
                kill_threshold_percent = (int)parsed;
        }
        if (conservative_percent >= strict_percent) {
            app_log("GATE7_MEMPRESSURE_INVALID conservative_pct=%d strict_pct=%d fallback=33,50",
                    conservative_percent, strict_percent);
            conservative_percent = 33;
            strict_percent = 50;
        }
        if (monitor_enabled && !have_explicit_limit) {
            monitor_enabled = false;
            app_log("GATE7_MEMPRESSURE_MONITOR_REJECTED reason=missing-explicit-mem-limit");
        }
        if (kill_enabled && kill_threshold_percent <= strict_percent) {
            kill_enabled = false;
            app_log("GATE7_MEMPRESSURE_KILL_REJECTED threshold_pct=%d strict_pct=%d",
                    kill_threshold_percent, strict_percent);
        }
        setenv("BB10_WPE_MEMORY_PRESSURE_MONITOR", monitor_enabled ? "1" : "0", 1);
        setenv("BB10_WPE_MEMORY_PRESSURE_TRACE", trace_enabled ? "1" : "0", 1);
        setenv("BB10_WPE_MEMORY_KILL", kill_enabled ? "1" : "0", 1);

        /* A disabled P2 monitor must preserve the pre-P2 context exactly.
         * Merely installing a 256MB custom pressure configuration changes
         * currentMemoryUsagePolicy() outside the periodic timer too, so the
         * visible compositor can enter Strict policy even while the timer is
         * explicitly off. */
        if (monitor_enabled && !g_gobject_handle)
            g_gobject_handle = dlopen("libgobject-2.0.so.0", RTLD_NOW | RTLD_GLOBAL);
        if (monitor_enabled &&
                resolve_jsc_symbol(webkit_handle, "webkit_memory_pressure_settings_new",
                    (void **)&mps_new_fn, error, sizeof(error)) &&
                resolve_jsc_symbol(webkit_handle, "webkit_memory_pressure_settings_set_memory_limit",
                    (void **)&mps_set_limit_fn, error, sizeof(error)) &&
                resolve_jsc_symbol(webkit_handle, "webkit_web_context_get_type",
                    (void **)&context_get_type_fn, error, sizeof(error)) &&
                g_gobject_handle &&
                resolve_jsc_symbol(g_gobject_handle, "g_object_new",
                    (void **)&gobject_new_fn, error, sizeof(error))) {
            void *pressure_settings;

            resolve_jsc_symbol(webkit_handle, "webkit_memory_pressure_settings_free",
                    (void **)&mps_free_fn, error, sizeof(error));
            resolve_jsc_symbol(webkit_handle,
                    "webkit_memory_pressure_settings_set_conservative_threshold",
                    (void **)&mps_set_conservative_fn, error, sizeof(error));
            resolve_jsc_symbol(webkit_handle,
                    "webkit_memory_pressure_settings_set_strict_threshold",
                    (void **)&mps_set_strict_fn, error, sizeof(error));
            resolve_jsc_symbol(webkit_handle,
                    "webkit_memory_pressure_settings_set_kill_threshold",
                    (void **)&mps_set_kill_fn, error, sizeof(error));
            resolve_jsc_symbol(webkit_handle,
                    "webkit_memory_pressure_settings_set_poll_interval",
                    (void **)&mps_set_poll_fn, error, sizeof(error));

            app_log("GATE0_WPE_HTML stage=pressure-settings-new-enter");
            flush_runtime_logs_if_due(true);
            pressure_settings = mps_new_fn();
            app_log("GATE0_WPE_HTML stage=pressure-settings-new-return value=%p",
                    pressure_settings);
            flush_runtime_logs_if_due(true);

            if (pressure_settings) {
                double conservative = (double)conservative_percent / 100.0;
                double strict = (double)strict_percent / 100.0;
                double kill_threshold = kill_enabled ?
                    (double)kill_threshold_percent / 100.0 : 0.0;

                mps_set_limit_fn(pressure_settings, (unsigned int)limit_mb);
                if (mps_set_conservative_fn && mps_set_strict_fn) {
                    if (conservative >= 0.5) {
                        mps_set_strict_fn(pressure_settings, strict);
                        mps_set_conservative_fn(pressure_settings, conservative);
                    } else {
                        mps_set_conservative_fn(pressure_settings, conservative);
                        mps_set_strict_fn(pressure_settings, strict);
                    }
                }
                if (mps_set_kill_fn)
                    mps_set_kill_fn(pressure_settings, kill_threshold);
                if (mps_set_poll_fn)
                    mps_set_poll_fn(pressure_settings, (double)poll_seconds);

                app_log("GATE0_WPE_HTML stage=gobject-context-new-enter");
                flush_runtime_logs_if_due(true);
                g_webkit_context = gobject_new_fn(context_get_type_fn(),
                        "memory-pressure-settings", pressure_settings, NULL);
                app_log("GATE7_MEMPRESSURE_CONTEXT monitor=%d trace=%d limit_mb=%d conservative_pct=%d strict_pct=%d kill=%d kill_pct=%d poll_s=%d context=%p sources=%s,%s,%s,%s,%s,%s,%s,%s",
                        monitor_enabled ? 1 : 0, trace_enabled ? 1 : 0,
                        limit_mb, conservative_percent, strict_percent,
                        kill_enabled ? 1 : 0, kill_threshold_percent,
                        poll_seconds, g_webkit_context,
                        monitor_source ? monitor_source : "default-off",
                        trace_source ? trace_source : "default-off",
                        limit_source ? limit_source : "default-inactive-256",
                        conservative_source ? conservative_source : "default-33",
                        strict_source ? strict_source : "default-50",
                        kill_source ? kill_source : "default-off",
                        kill_threshold_source ? kill_threshold_source : "default-none",
                        poll_source ? poll_source : "default-30");
                if (mps_free_fn)
                    mps_free_fn(pressure_settings);
                flush_runtime_logs_if_due(true);
            } else
                app_log("GATE7_MEMPRESSURE_UNAVAILABLE reason=settings-new-null");
        } else if (monitor_enabled)
            app_log("GATE7_MEMPRESSURE_UNAVAILABLE reason=%s", error);
        else
            app_log("GATE7_MEMPRESSURE_INACTIVE context=upstream-default");
    }
    if (!g_webkit_context) {
        app_log("GATE0_WPE_HTML stage=default-context-new-enter");
        flush_runtime_logs_if_due(true);
        g_webkit_context = webkit_web_context_new_fn();
        app_log("GATE0_WPE_HTML stage=default-context-new-return value=%p",
                g_webkit_context);
        flush_runtime_logs_if_due(true);
    }
    if (!g_webkit_context) {
        set_wpe_status(state, false, "WPE_HTML_FAIL webkit_web_context_new returned NULL");
        return false;
    }
    app_log("wpe html context=%p", g_webkit_context);
    flush_runtime_logs_if_due(true);
    browser_configure_language();
    g_browser_cache_model = browser_configured_cache_model();
    browser_prepare_ram_http_cache_session(
            !webkit_web_view_new_with_context_fn &&
            webkit_web_view_get_type_fn && gobject_new_fn);
    if (g_webkit_web_context_set_cache_model_fn) {
        g_webkit_web_context_set_cache_model_fn(g_webkit_context, g_browser_cache_model);
        app_log("GATE6_CACHE_MODEL_SET model=%d name=%s source=%s persistent_website_data=1 remote_resource_cache=%s ram_session=%d",
                g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model),
                g_browser_cache_model_source,
                g_browser_cache_model == 0 ? "off" : "on",
                g_browser_ram_http_cache_active ? 1 : 0);
    } else {
        app_log("GATE5_CACHE_MODEL_UNAVAILABLE requested=%d/%s",
                g_browser_cache_model,
                browser_cache_model_name(g_browser_cache_model));
    }
    if (webkit_web_context_set_tls_errors_policy_fn) {
        webkit_web_context_set_tls_errors_policy_fn(g_webkit_context, 0);
        app_log("wpe html tls errors policy set to ignore value=0");
    }
    app_log("wpe html view create call backend=%p context=%p api=%s",
            g_webkit_view_backend, g_webkit_context,
            webkit_web_view_new_with_context_fn ? "legacy-with-context" : "api2-gobject");
    if (webkit_web_view_new_with_context_fn) {
        g_webkit_view = webkit_web_view_new_with_context_fn(
                g_webkit_view_backend, g_webkit_context);
    } else if (webkit_web_view_get_type_fn && gobject_new_fn) {
        if (g_webkit_requested_network_session) {
            g_webkit_view = gobject_new_fn(webkit_web_view_get_type_fn(),
                    "backend", g_webkit_view_backend,
                    "web-context", g_webkit_context,
                    "network-session", g_webkit_requested_network_session,
                    NULL);
        } else {
            g_webkit_view = gobject_new_fn(webkit_web_view_get_type_fn(),
                    "backend", g_webkit_view_backend,
                    "web-context", g_webkit_context,
                    NULL);
        }
    } else {
        /* Kept as a defensive fallback for unusual API2 builds. The normal
         * API2 path above preserves the configured context. */
        g_webkit_view = webkit_web_view_new_fn(g_webkit_view_backend);
    }
    if (!g_webkit_view) {
        set_wpe_status(state, false, "WPE_HTML_FAIL WebView constructor returned NULL");
        return false;
    }
    app_log("wpe html view=%p", g_webkit_view);
    browser_configure_network_session_and_cookies();
    browser_prefetch_configured_dns();
    browser_setup_native_input_context();

    /* Clean-room two-view smoke: the local 720x50 browser chrome is a
     * separate WPE WebView/renderer target, while the remote Site View stays
     * 720x720 underneath it. Creation failure leaves the existing injected
     * document chrome as the automatic fallback. */
    g_chrome_view_active = false;
    g_chrome_view_ready = false;
    g_chrome_toolbar_visible = false;
    g_chrome_touch_opened_toolbar = false;
    if (g_chrome_view_smoke_enabled) {
        chrome_html = read_text_file_allocated(CHROME_VIEW_HTML_FILE,
                CHROME_VIEW_HTML_MAX_BYTES, &chrome_html_length);
        if (!chrome_html) {
            const char *package_name = package_name_from_home(getenv("HOME"));
            if (package_name && package_name[0]) {
                snprintf(chrome_html_path, sizeof(chrome_html_path),
                        "/apps/%s/native/%s", package_name,
                        CHROME_VIEW_HTML_FILE);
                chrome_html = read_text_file_allocated(chrome_html_path,
                        CHROME_VIEW_HTML_MAX_BYTES, &chrome_html_length);
            }
        }
        if (!chrome_html) {
            app_log("GATE9_CHROME_VIEW_CREATE enabled=0 reason=asset-read errno=%d path=%s",
                    errno, CHROME_VIEW_HTML_FILE);
        } else {
            g_chrome_html_smoke.renderer_fd = -1;
            g_chrome_html_smoke.width = CHROME_VIEW_WIDTH;
            g_chrome_html_smoke.height = CHROME_VIEW_HEIGHT;
            g_chrome_wpe_view_backend =
                wpe_view_backend_create_with_backend_interface_fn(
                    &g_bb10_wpe_view_backend_interface,
                    &g_chrome_html_smoke);
            if (g_chrome_wpe_view_backend) {
                wpe_view_backend_dispatch_set_device_scale_factor_fn(
                        g_chrome_wpe_view_backend, 1.0f);
                wpe_view_backend_dispatch_set_size_fn(g_chrome_wpe_view_backend,
                        CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT);
                wpe_view_backend_add_activity_state_fn(g_chrome_wpe_view_backend,
                        activity_state);
                g_chrome_webkit_view_backend = webkit_web_view_backend_new_fn(
                        g_chrome_wpe_view_backend, NULL, NULL);
            }
            if (g_chrome_webkit_view_backend) {
                if (webkit_web_view_new_with_context_fn) {
                    g_chrome_webkit_view = webkit_web_view_new_with_context_fn(
                            g_chrome_webkit_view_backend, g_webkit_context);
                } else if (webkit_web_view_get_type_fn && gobject_new_fn) {
                    g_chrome_webkit_view = gobject_new_fn(
                            webkit_web_view_get_type_fn(),
                            "backend", g_chrome_webkit_view_backend,
                            "web-context", g_webkit_context,
                            NULL);
                } else {
                    g_chrome_webkit_view = webkit_web_view_new_fn(
                            g_chrome_webkit_view_backend);
                }
            }
            if (g_chrome_webkit_view) {
                g_chrome_view_active = true;
                if (g_webkit_web_view_set_zoom_level_fn)
                    g_webkit_web_view_set_zoom_level_fn(
                            g_chrome_webkit_view, 1.0);
                connect_webkit_load_diagnostics(g_chrome_webkit_view);
                webkit_web_view_load_html_fn(g_chrome_webkit_view,
                        chrome_html, "about:blank");
                if (wait_for_webkit_title_contains(
                            webkit_web_view_get_title_fn,
                            g_chrome_webkit_view,
                            "BB10Browser Chrome",
                            "chrome-view-smoke", 300,
                            chrome_title, sizeof(chrome_title), &wait_pass)) {
                    g_chrome_view_ready = true;
                    browser_chrome_sync();
                    app_log("GATE9_CHROME_VIEW_CREATE enabled=1 ready=1 view=%p backend=%p bytes=%u size=%dx%d zorder=%d",
                            g_chrome_webkit_view,
                            g_chrome_wpe_view_backend,
                            (unsigned int)chrome_html_length,
                            CHROME_VIEW_WIDTH, CHROME_VIEW_HEIGHT,
                            CHROME_VIEW_ZORDER);
                } else {
                    app_log("GATE9_CHROME_VIEW_CREATE enabled=1 ready=0 pending=1 view=%p title=%s",
                            g_chrome_webkit_view,
                            chrome_title[0] ? chrome_title : "(null)");
                }
            } else {
                app_log("GATE9_CHROME_VIEW_CREATE enabled=0 reason=view-create wpe_backend=%p webkit_backend=%p",
                        g_chrome_wpe_view_backend,
                        g_chrome_webkit_view_backend);
                if (g_chrome_wpe_view_backend)
                    wpe_view_backend_destroy_fn(g_chrome_wpe_view_backend);
                g_chrome_wpe_view_backend = NULL;
                g_chrome_webkit_view_backend = NULL;
            }
        }
        free(chrome_html);
        chrome_html = NULL;
    } else {
        app_log("GATE9_CHROME_VIEW_CREATE enabled=0 reason=config-off");
    }
    browser_install_document_start_policy();
    browser_apply_mobile_user_agent();
    connect_webkit_load_diagnostics(g_webkit_view);

    /* b86: local HTML is diagnostics-only again. Production uses the native
     * opaque cover, avoiding both this extra navigation and a black child
     * window while the remote document waits for first contentful paint. */
    if (g_startup_smoke_enabled) {
        webkit_web_view_load_html_fn(g_webkit_view, html, "about:blank");
        app_log("wpe startup diagnostic load_html called");
        if (wait_for_webkit_title_contains(webkit_web_view_get_title_fn,
                    g_webkit_view,
                    "BB10Browser Loading",
                    "startup-placeholder",
                    120,
                    local_title,
                    sizeof(local_title),
                    &wait_pass)) {
            app_log("GATE6_STARTUP_PLACEHOLDER_LOADED wait_pass=%u title=%s viewport=%dx%d",
                    wait_pass,
                    local_title[0] ? local_title : "(null)",
                    state->browser_view_width,
                    state->browser_view_height);
        } else {
            app_log("GATE6_STARTUP_PLACEHOLDER_PENDING wait_pass=%u title=%s viewport=%dx%d",
                    wait_pass,
                    local_title[0] ? local_title : "(null)",
                    state->browser_view_width,
                    state->browser_view_height);
        }
        browser_pump_briefly("gate6-startup-placeholder", 2);
    } else {
        app_log("GATE6_STARTUP_PLACEHOLDER_SKIPPED native-cover=1");
    }

    state->gate = PORT_GATE_WPE;
    set_wpe_status(state, true, "WPE_HTML_OK view=%p renderer_fd=%d",
            g_webkit_view, g_wpe_html_smoke.renderer_fd);
    app_log("WPE_HTML_OK view=%p context=%p renderer_fd=%d",
            g_webkit_view, g_webkit_context, g_wpe_html_smoke.renderer_fd);

    state->gate = PORT_GATE_NETWORK;
    set_wpe_status(state, true, "WPE_NETWORK_SKIPPED product startup");
    app_log("WPE_NETWORK_SKIPPED product_startup=1");
    return true;
}

static void run_jsc_runtime_smoke(app_state_t *state)
{
    static const char *library_candidates[] = {
        "libJavaScriptCore.so.1",
        "lib/libJavaScriptCore.so.1",
        "app/native/lib/libJavaScriptCore.so.1"
    };
    static const char *script =
        "(function(){"
        "const values=[1,2,3].flatMap((x)=>[x,x*x]);"
        "const maybe=({webkit:{port:'JSC'}}).webkit?.port?? 'missing';"
        "const big=40n+2n;"
        "class Gate{#value=42;value(){return this.#value;}}"
        "if(values.join(',')!=='1,1,2,4,3,9')throw new Error('array smoke failed');"
        "if(maybe!=='JSC')throw new Error('optional chaining failed');"
        "if(big!==42n)throw new Error('bigint failed');"
        "if(new Gate().value()!==42)throw new Error('private field failed');"
        "return 'JSC_SMOKE_OK values='+values.length+' bigint='+big.toString();"
        "})()";

    void *handle = NULL;
    const char *last_error = NULL;
    jsc_api_t api;
    JSGlobalContextRef context = NULL;
    JSStringRef source = NULL;
    JSValueRef exception = NULL;
    JSValueRef result = NULL;
    JSStringRef result_string = NULL;
    char error[256];
    char output[256];
    size_t i;

    output[0] = '\0';
    app_log("jsc smoke start");
    set_jsc_status(state, false, "starting");

    for (i = 0; i < sizeof(library_candidates) / sizeof(library_candidates[0]); i++) {
        app_log("jsc dlopen candidate=%s", library_candidates[i]);
        handle = dlopen(library_candidates[i], RTLD_NOW | RTLD_GLOBAL);
        if (handle) {
            app_log("jsc dlopen ok candidate=%s", library_candidates[i]);
            break;
        }

        last_error = dlerror();
        app_log("jsc dlopen failed candidate=%s error=%s",
                library_candidates[i], last_error ? last_error : "unknown");
    }

    if (!handle) {
        set_jsc_status(state, false, "dlopen failed: %s", last_error ? last_error : "unknown");
        return;
    }

    if (!load_jsc_api(handle, &api, error, sizeof(error))) {
        set_jsc_status(state, false, "%s", error);
        dlclose(handle);
        return;
    }
    app_log("jsc symbols resolved");

    context = api.global_context_create(NULL);
    if (!context) {
        set_jsc_status(state, false, "JSGlobalContextCreate returned NULL");
        dlclose(handle);
        return;
    }

    source = api.string_create(script);
    if (!source) {
        set_jsc_status(state, false, "JSStringCreateWithUTF8CString returned NULL");
        api.global_context_release(context);
        dlclose(handle);
        return;
    }

    result = api.evaluate_script((JSContextRef)context, source, NULL, NULL, 1, &exception);
    api.string_release(source);
    app_log("jsc evaluate returned result=%p exception=%p", result, exception);

    if (exception) {
        result_string = api.value_to_string_copy((JSContextRef)context, exception, NULL);
        copy_js_string(&api, result_string, output, sizeof(output));
        if (result_string) {
            api.string_release(result_string);
        }
        set_jsc_status(state, false, "exception: %s", output[0] ? output : "unknown");
        api.global_context_release(context);
        dlclose(handle);
        return;
    }

    if (!result) {
        set_jsc_status(state, false, "JSEvaluateScript returned NULL");
        api.global_context_release(context);
        dlclose(handle);
        return;
    }

    result_string = api.value_to_string_copy((JSContextRef)context, result, NULL);
    copy_js_string(&api, result_string, output, sizeof(output));
    if (result_string) {
        api.string_release(result_string);
    }

    if (strstr(output, "JSC_SMOKE_OK") != output) {
        set_jsc_status(state, false, "unexpected result: %s", output[0] ? output : "empty");
    } else {
        set_jsc_status(state, true, "%s", output);
    }

    api.global_context_release(context);
    dlclose(handle);
    app_log("jsc smoke end ok=%d", state->jsc_smoke_ok ? 1 : 0);
}

static void run_wpe_loader_smoke(app_state_t *state)
{
    static const char *library_candidates[] = {
        "libWPEWebKit-2.0.so.1",
        "lib/libWPEWebKit-2.0.so.1",
        "app/native/lib/libWPEWebKit-2.0.so.1"
    };
    static const char *wpe_core_candidates[] = {
        "libwpe-1.0.so.1",
        "lib/libwpe-1.0.so.1",
        "app/native/lib/libwpe-1.0.so.1"
    };
    static const char *required_symbols[] = {
        "webkit_web_context_new",
        "webkit_web_view_new",
        "webkit_web_view_backend_new",
        "webkit_web_view_get_type"
    };

    void *handle = NULL;
    void *core_handle = NULL;
    const char *last_error = NULL;
    const char *loaded_backend = NULL;
    char error[256];
    size_t i;
    WPELoaderInitFn wpe_loader_init_fn = NULL;
    WPELoaderGetLoadedImplementationLibraryNameFn wpe_loader_get_loaded_fn = NULL;
    WPERendererHostCreateClientFn wpe_renderer_host_create_client_fn = NULL;
    WPERendererBackendEGLCreateFn wpe_renderer_backend_egl_create_fn = NULL;
    WPERendererBackendEGLDestroyFn wpe_renderer_backend_egl_destroy_fn = NULL;
    WPERendererBackendEGLGetNativeDisplayFn wpe_renderer_backend_egl_get_native_display_fn = NULL;
    WPERendererBackendEGLTargetCreateFn wpe_renderer_backend_egl_target_create_fn = NULL;
    WPERendererBackendEGLTargetDestroyFn wpe_renderer_backend_egl_target_destroy_fn = NULL;
    WPERendererBackendEGLTargetInitializeFn wpe_renderer_backend_egl_target_initialize_fn = NULL;
    WPERendererBackendEGLTargetGetNativeWindowFn wpe_renderer_backend_egl_target_get_native_window_fn = NULL;

    app_log("GATE0_WPE_LOADER stage=smoke-start");
    flush_runtime_logs_if_due(true);
    set_wpe_status(state, false, "starting");

    for (i = 0; i < sizeof(library_candidates) / sizeof(library_candidates[0]); i++) {
        app_log("GATE0_WPE_LOADER stage=webkit-dlopen-enter candidate=%s",
                library_candidates[i]);
        flush_runtime_logs_if_due(true);
        handle = dlopen(library_candidates[i], RTLD_NOW | RTLD_GLOBAL);
        if (handle) {
            app_log("GATE0_WPE_LOADER stage=webkit-dlopen-return candidate=%s handle=%p",
                    library_candidates[i], handle);
            flush_runtime_logs_if_due(true);
            break;
        }

        last_error = dlerror();
        app_log("GATE0_WPE_LOADER stage=webkit-dlopen-failed candidate=%s error=%s",
                library_candidates[i], last_error ? last_error : "unknown");
        flush_runtime_logs_if_due(true);
    }

    if (!handle) {
        set_wpe_status(state, false, "dlopen failed: %s", last_error ? last_error : "unknown");
        return;
    }

    for (i = 0; i < sizeof(required_symbols) / sizeof(required_symbols[0]); i++) {
        void *symbol = NULL;

        if (!resolve_jsc_symbol(handle, required_symbols[i], &symbol, error, sizeof(error))) {
            set_wpe_status(state, false, "%s", error);
            dlclose(handle);
            return;
        }

        app_log("wpe symbol ok %s=%p", required_symbols[i], symbol);
    }
    app_log("GATE0_WPE_LOADER stage=webkit-symbols-ready count=%u",
            (unsigned)(sizeof(required_symbols) / sizeof(required_symbols[0])));
    flush_runtime_logs_if_due(true);

    for (i = 0; i < sizeof(wpe_core_candidates) / sizeof(wpe_core_candidates[0]); i++) {
        app_log("GATE0_WPE_LOADER stage=libwpe-dlopen-enter candidate=%s",
                wpe_core_candidates[i]);
        flush_runtime_logs_if_due(true);
        core_handle = dlopen(wpe_core_candidates[i], RTLD_NOW | RTLD_GLOBAL);
        if (core_handle) {
            app_log("GATE0_WPE_LOADER stage=libwpe-dlopen-return candidate=%s handle=%p",
                    wpe_core_candidates[i], core_handle);
            flush_runtime_logs_if_due(true);
            break;
        }

        last_error = dlerror();
        app_log("libwpe dlopen failed candidate=%s error=%s",
                wpe_core_candidates[i], last_error ? last_error : "unknown");
        flush_runtime_logs_if_due(true);
    }

    if (!core_handle) {
        set_wpe_status(state, false, "libwpe dlopen failed: %s", last_error ? last_error : "unknown");
        dlclose(handle);
        return;
    }

#define LOAD_WPE_SYMBOL(field, fn_type, exported_name) \
    do { \
        void *symbol = NULL; \
        if (!resolve_jsc_symbol(core_handle, exported_name, &symbol, error, sizeof(error))) { \
            set_wpe_status(state, false, "%s", error); \
            dlclose(core_handle); \
            dlclose(handle); \
            return; \
        } \
        field = (fn_type)symbol; \
        app_log("libwpe symbol ok %s=%p", exported_name, symbol); \
    } while (0)

    LOAD_WPE_SYMBOL(wpe_loader_init_fn, WPELoaderInitFn, "wpe_loader_init");
    LOAD_WPE_SYMBOL(wpe_loader_get_loaded_fn, WPELoaderGetLoadedImplementationLibraryNameFn,
            "wpe_loader_get_loaded_implementation_library_name");
    LOAD_WPE_SYMBOL(wpe_renderer_host_create_client_fn, WPERendererHostCreateClientFn,
            "wpe_renderer_host_create_client");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_create_fn, WPERendererBackendEGLCreateFn,
            "wpe_renderer_backend_egl_create");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_destroy_fn, WPERendererBackendEGLDestroyFn,
            "wpe_renderer_backend_egl_destroy");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_get_native_display_fn, WPERendererBackendEGLGetNativeDisplayFn,
            "wpe_renderer_backend_egl_get_native_display");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_target_create_fn, WPERendererBackendEGLTargetCreateFn,
            "wpe_renderer_backend_egl_target_create");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_target_destroy_fn, WPERendererBackendEGLTargetDestroyFn,
            "wpe_renderer_backend_egl_target_destroy");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_target_initialize_fn, WPERendererBackendEGLTargetInitializeFn,
            "wpe_renderer_backend_egl_target_initialize");
    LOAD_WPE_SYMBOL(wpe_renderer_backend_egl_target_get_native_window_fn, WPERendererBackendEGLTargetGetNativeWindowFn,
            "wpe_renderer_backend_egl_target_get_native_window");

#undef LOAD_WPE_SYMBOL

    app_log("GATE0_WPE_LOADER stage=libwpe-symbols-ready");
    flush_runtime_logs_if_due(true);
    app_log("GATE0_WPE_LOADER stage=backend-loader-enter library=libWPEBackend-bb10.so");
    flush_runtime_logs_if_due(true);
    if (!wpe_loader_init_fn("libWPEBackend-bb10.so")) {
        set_wpe_status(state, false, "wpe_loader_init(libWPEBackend-bb10.so) failed");
        dlclose(core_handle);
        dlclose(handle);
        return;
    }

    loaded_backend = wpe_loader_get_loaded_fn();
    app_log("GATE0_WPE_LOADER stage=backend-loader-return backend=%s",
            loaded_backend ? loaded_backend : "unknown");
    flush_runtime_logs_if_due(true);

    /* The product path below creates exactly one renderer target through the
     * WebView. A disposable create/initialize/destroy preflight used to make
     * a second QNX Screen window here; WPE 2.44 reaches SIGBUS while tearing
     * that target down, before WebKit can create its context. Loader symbols
     * and the backend implementation are already validated above, so avoid
     * the redundant lifetime and let the real WebView own the only target. */
    app_log("GATE0_WPE_LOADER stage=preflight-target-skipped reason=production-single-target");
    flush_runtime_logs_if_due(true);

    set_wpe_status(state, true, "WPE_LOAD_OK symbols=%u backend=%s preflight=skipped",
            (unsigned)(sizeof(required_symbols) / sizeof(required_symbols[0])),
            loaded_backend ? loaded_backend : "unknown");
    flush_runtime_logs_if_due(true);
    g_wpe_library_handle = handle;
    g_wpe_core_handle = core_handle;
    app_log("wpe dlopen handle retained=%p", g_wpe_library_handle);
    app_log("libwpe dlopen handle retained=%p", g_wpe_core_handle);

    if (state->wpe_smoke_ok) {
        run_wpe_local_html_smoke(state, handle, core_handle,
                wpe_renderer_host_create_client_fn,
                wpe_renderer_backend_egl_create_fn,
                wpe_renderer_backend_egl_destroy_fn,
                wpe_renderer_backend_egl_get_native_display_fn,
                wpe_renderer_backend_egl_target_create_fn,
                wpe_renderer_backend_egl_target_destroy_fn,
                wpe_renderer_backend_egl_target_initialize_fn,
                wpe_renderer_backend_egl_target_get_native_window_fn);
    }

    app_log("wpe load smoke end ok=%d", state->wpe_smoke_ok ? 1 : 0);
}

static void query_surface_size(app_state_t *state)
{
    EGLint width = 0;
    EGLint height = 0;

    eglQuerySurface(egl_disp, egl_surf, EGL_WIDTH, &width);
    eglQuerySurface(egl_disp, egl_surf, EGL_HEIGHT, &height);

    if (state->screen_width != width || state->screen_height != height) {
        app_log("GATE9_NATIVE_SURFACE_SIZE old=%dx%d new=%dx%d",
                state->screen_width, state->screen_height, width, height);
        state->screen_width = width;
        state->screen_height = height;
        state->browser_webview_destination_dirty = true;
        browser_sync_webview_destination(state, false, "surface-size");
        g_native_overlay_dirty = true;
    }
}

static void configure_native_overlay_window(void)
{
    screen_window_t window = bbutil_screen_window();
    int zorder = 100;
    int visible = 1;
    int sensitivity = SCREEN_SENSITIVITY_ALWAYS;
    int transparency = SCREEN_TRANSPARENCY_SOURCE_OVER;
    int alpha = 255;

    if (!window) {
        app_log("GATE6_NATIVE_OVERLAY no bbutil window");
        return;
    }

    if (screen_set_window_property_iv(window, SCREEN_PROPERTY_ZORDER, &zorder) != 0) {
        app_log("GATE6_NATIVE_OVERLAY_ZORDER_FAIL errno=%d %s", errno, strerror(errno));
    } else {
        app_log("GATE6_NATIVE_OVERLAY_ZORDER zorder=%d", zorder);
    }

    if (screen_set_window_property_iv(window, SCREEN_PROPERTY_TRANSPARENCY,
                &transparency) != 0) {
        app_log("GATE9_NATIVE_OVERLAY_TRANSPARENCY_FAIL errno=%d %s",
                errno, strerror(errno));
    } else {
        app_log("GATE9_NATIVE_OVERLAY_TRANSPARENCY mode=%d", transparency);
    }
    if (screen_set_window_property_iv(window, SCREEN_PROPERTY_GLOBAL_ALPHA,
                &alpha) != 0) {
        app_log("GATE9_NATIVE_OVERLAY_ALPHA_FAIL errno=%d %s",
                errno, strerror(errno));
    } else {
        g_native_overlay_alpha = alpha;
        app_log("GATE9_NATIVE_OVERLAY_ALPHA alpha=%d", alpha);
    }

    /* b40: touches over the web content must land on this window once they
     * pass through the webview child window. The default pixel-alpha hit
     * test can drop them; ALWAYS removes that variable. */
    if (screen_set_window_property_iv(window, SCREEN_PROPERTY_SENSITIVITY, &sensitivity) != 0) {
        app_log("GATE9_APP_WINDOW_SENSITIVITY_FAIL errno=%d %s", errno, strerror(errno));
    } else {
        app_log("GATE9_APP_WINDOW_SENSITIVITY sensitivity=%d", sensitivity);
    }

    if (screen_set_window_property_iv(window, SCREEN_PROPERTY_VISIBLE, &visible) != 0) {
        app_log("GATE6_NATIVE_OVERLAY_VISIBLE_FAIL errno=%d %s", errno, strerror(errno));
    } else {
        app_log("GATE6_NATIVE_OVERLAY_VISIBLE visible=%d", visible);
    }
    g_native_overlay_dirty = true;
    g_native_surface_check_pending = true;
}

static void configure_native_keep_awake(void)
{
    screen_window_t window = bbutil_screen_window();
    char buffer[24];
    const char *source_path = NULL;
    int idle_mode;
    int property_rc;
    int flush_rc = 0;

    g_keep_awake_enabled = true;
    g_keep_awake_source = "default-on";
    if (read_config_text(KEEP_AWAKE_FILE, SANDBOX_KEEP_AWAKE_FILE,
                buffer, sizeof(buffer), &source_path)) {
        g_keep_awake_enabled = browser_text_is_true(buffer);
        g_keep_awake_source = source_path ? source_path : "config";
    }
    if (!window) {
        app_log("GATE6_KEEP_AWAKE applied=0 reason=no-window enabled=%d source=%s",
                g_keep_awake_enabled ? 1 : 0, g_keep_awake_source);
        startup_timing_log("event=KEEP_AWAKE enabled=%d applied=0 reason=no-window source=%s",
                g_keep_awake_enabled ? 1 : 0, g_keep_awake_source);
        return;
    }

    idle_mode = g_keep_awake_enabled ?
        SCREEN_IDLE_MODE_KEEP_AWAKE : SCREEN_IDLE_MODE_NORMAL;
    property_rc = screen_set_window_property_iv(window,
            SCREEN_PROPERTY_IDLE_MODE, &idle_mode);
    if (property_rc == 0) {
        flush_rc = screen_flush_context(g_screen_context, 0);
    }
    app_log("GATE6_KEEP_AWAKE enabled=%d mode=%d property_rc=%d flush_rc=%d source=%s errno=%d",
            g_keep_awake_enabled ? 1 : 0, idle_mode, property_rc, flush_rc,
            g_keep_awake_source, property_rc != 0 || flush_rc != 0 ? errno : 0);
    startup_timing_log("event=KEEP_AWAKE enabled=%d mode=%d property_rc=%d flush_rc=%d source=%s",
            g_keep_awake_enabled ? 1 : 0, idle_mode, property_rc, flush_rc,
            g_keep_awake_source);
}

/* BlackBerry Classic/Q20 exposes the optical trackpad as a JOYSTICK Screen
 * event, not as a POINTER event. Bind a matching input session to the native
 * window; ordinary screen_request_events() remains the delivery path. */
static int flush_trackpad_session_property(const char *stage, int set_rc,
        int *error_out)
{
    int flush_rc = -1;
    int saved_errno = set_rc == 0 ? 0 : errno;

    if (set_rc == 0) {
        errno = 0;
        flush_rc = screen_flush_context(g_screen_context, 0);
        if (flush_rc != 0)
            saved_errno = errno;
    }
    if (error_out)
        *error_out = saved_errno;
    app_log("GATE9_TRACKPAD_SESSION_STAGE stage=%s set_rc=%d flush_rc=%d errno=%d",
            stage ? stage : "unknown", set_rc, flush_rc, saved_errno);
    return flush_rc;
}

static void configure_trackpad_joystick_session(const app_state_t *state)
{
    screen_window_t window = bbutil_screen_window();
    void *window_value = (void *)window;
    int create_rc;
    int window_rc;
    int flush_rc;
    int flush_errno;
    int stage_errno;
    int preflush_rc;
    int preflush_errno;
    void *actual_window = NULL;
    int read_window_rc;

    (void)state;
    if (!g_screen_context || !window || g_trackpad_joystick_session)
        return;

    /* Flush pre-existing delayed window properties first so a later failure
     * can be attributed to this input session instead of the native overlay. */
    errno = 0;
    preflush_rc = screen_flush_context(g_screen_context, 0);
    preflush_errno = preflush_rc == 0 ? 0 : errno;

    errno = 0;
    create_rc = screen_create_session_type(&g_trackpad_joystick_session,
            g_screen_context, SCREEN_EVENT_JOYSTICK);
    if (create_rc != 0 || !g_trackpad_joystick_session) {
        app_log("GATE9_TRACKPAD_SESSION available=0 type=joystick create_rc=%d errno=%d %s",
                create_rc, errno, strerror(errno));
        g_trackpad_joystick_session = NULL;
        return;
    }

    window_rc = screen_set_session_property_pv(g_trackpad_joystick_session,
            SCREEN_PROPERTY_WINDOW, &window_value);
    flush_rc = flush_trackpad_session_property("joystick-window", window_rc,
            &flush_errno);
    stage_errno = flush_errno;

    read_window_rc = screen_get_session_property_pv(g_trackpad_joystick_session,
            SCREEN_PROPERTY_WINDOW, &actual_window);

    app_log("GATE9_TRACKPAD_SESSION available=1 type=joystick preflush_rc=%d preflush_errno=%d window_rc=%d flush_rc=%d flush_errno=%d read_window_rc=%d match=%d",
            preflush_rc, preflush_errno, window_rc, flush_rc, stage_errno,
            read_window_rc, actual_window == window_value ? 1 : 0);
}

static void draw_line(const char *text, int x, int y, float r, float g, float b)
{
    if (g_font) {
        bbutil_render_text(g_font, text, (float)x, (float)y, r, g, b, 1.0f);
    }
}

static void draw_indicator_text(font_t *font, const char *text, int x, int y,
        float r, float g, float b)
{
    if (font)
        bbutil_render_text_centered(font, text, (float)x, (float)y,
                24.0f, 24.0f, r, g, b, 1.0f);
}

static void draw_solid_rect(int x, int y, int width, int height,
        float r, float g, float b, float a)
{
    if (width <= 0 || height <= 0) {
        return;
    }
    glEnable(GL_SCISSOR_TEST);
    glScissor(x, y, width, height);
    glClearColor(r, g, b, a);
    glClear(GL_COLOR_BUFFER_BIT);
    glDisable(GL_SCISSOR_TEST);
}

/* Native chrome is independent from page zoom. Keep the compact radius used
 * by the original physical controls without allocating control textures. */
static void draw_rounded_solid_rect(int x, int y, int width, int height,
        float r, float g, float b)
{
    if (width < 8 || height < 8) {
        draw_solid_rect(x, y, width, height, r, g, b, 1.0f);
        return;
    }
    draw_solid_rect(x + 4, y, width - 8, height, r, g, b, 1.0f);
    draw_solid_rect(x + 2, y + 1, width - 4, height - 2, r, g, b, 1.0f);
    draw_solid_rect(x + 1, y + 2, width - 2, height - 4, r, g, b, 1.0f);
    draw_solid_rect(x, y + 4, width, height - 8, r, g, b, 1.0f);
}

static void draw_rounded_bordered_rect(int x, int y, int width, int height,
        float border_r, float border_g, float border_b,
        float fill_r, float fill_g, float fill_b)
{
    draw_rounded_solid_rect(x, y, width, height,
            border_r, border_g, border_b);
    if (width > 4 && height > 4) {
        draw_rounded_solid_rect(x + 1, y + 1, width - 2, height - 2,
                fill_r, fill_g, fill_b);
    }
}

static float point_segment_distance_squared(float px, float py,
        float ax, float ay, float bx, float by)
{
    float vx = bx - ax;
    float vy = by - ay;
    float length_squared = vx * vx + vy * vy;
    float t = length_squared > 0.0f ?
        ((px - ax) * vx + (py - ay) * vy) / length_squared : 0.0f;
    float dx;
    float dy;

    if (t < 0.0f)
        t = 0.0f;
    if (t > 1.0f)
        t = 1.0f;
    dx = px - (ax + t * vx);
    dy = py - (ay + t * vy);
    return dx * dx + dy * dy;
}

static bool chrome_icon_sample_covered(int icon, float px, float py)
{
    const float stroke_radius_squared = 7.0f;

    if (icon == 0) {
        return point_segment_distance_squared(px, py,
                    40.0f, 13.0f, 21.0f, 32.0f) <=
                stroke_radius_squared ||
            point_segment_distance_squared(px, py,
                    21.0f, 32.0f, 40.0f, 51.0f) <=
                stroke_radius_squared;
    }
    if (icon == 1) {
        return point_segment_distance_squared(px, py,
                    24.0f, 13.0f, 43.0f, 32.0f) <=
                stroke_radius_squared ||
            point_segment_distance_squared(px, py,
                    43.0f, 32.0f, 24.0f, 51.0f) <=
                stroke_radius_squared;
    }
    {
        float dx = px - 32.0f;
        float dy = py - 32.0f;
        float radius = sqrtf(dx * dx + dy * dy);
        float angle = atan2f(dy, dx);
        bool arc = fabsf(radius - 18.0f) <= 2.8f &&
            !(angle > -0.72f && angle < 0.18f);
        bool arrow = point_segment_distance_squared(px, py,
                    45.0f, 19.5f, 50.5f, 34.0f) <=
                stroke_radius_squared ||
            point_segment_distance_squared(px, py,
                    50.5f, 34.0f, 38.5f, 30.5f) <=
                stroke_radius_squared;
        return arc || arrow;
    }
}

static bool initialize_chrome_icon_texture(int icon)
{
    enum { TEXTURE_SIZE = 64, SAMPLE_GRID = 4 };
    unsigned char pixels[TEXTURE_SIZE * TEXTURE_SIZE * 4];
    int x;
    int y;

    if (icon < 0 || icon >= 3)
        return false;
    if (g_chrome_icon_textures[icon])
        return true;
    /* Do not attribute a stale error from an earlier UI draw to this upload. */
    {
        int stale_error_count = 0;
        while (stale_error_count < 8 && glGetError() != GL_NO_ERROR)
            stale_error_count++;
    }
    memset(pixels, 0, sizeof(pixels));
    for (y = 0; y < TEXTURE_SIZE; ++y) {
        for (x = 0; x < TEXTURE_SIZE; ++x) {
            int covered = 0;
            int sx;
            int sy;
            size_t offset = ((size_t)y * TEXTURE_SIZE + (size_t)x) * 4;
            float coverage;

            for (sy = 0; sy < SAMPLE_GRID; ++sy) {
                for (sx = 0; sx < SAMPLE_GRID; ++sx) {
                    float px = (float)x +
                        ((float)sx + 0.5f) / SAMPLE_GRID;
                    float py = (float)y +
                        ((float)sy + 0.5f) / SAMPLE_GRID;
                    if (chrome_icon_sample_covered(icon, px, py))
                        covered++;
                }
            }
            coverage = (float)covered /
                (float)(SAMPLE_GRID * SAMPLE_GRID);
            pixels[offset + 0] = (unsigned char)(242.0f * coverage + 0.5f);
            pixels[offset + 1] = (unsigned char)(244.0f * coverage + 0.5f);
            pixels[offset + 2] = (unsigned char)(247.0f * coverage + 0.5f);
            pixels[offset + 3] = (unsigned char)(255.0f * coverage + 0.5f);
        }
    }
    glGenTextures(1, &g_chrome_icon_textures[icon]);
    if (!g_chrome_icon_textures[icon])
        return false;
    glBindTexture(GL_TEXTURE_2D, g_chrome_icon_textures[icon]);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, TEXTURE_SIZE, TEXTURE_SIZE, 0,
            GL_RGBA, GL_UNSIGNED_BYTE, pixels);
    if (glGetError() != GL_NO_ERROR) {
        glDeleteTextures(1, &g_chrome_icon_textures[icon]);
        g_chrome_icon_textures[icon] = 0;
        return false;
    }
    return true;
}

static bool initialize_progress_circle_texture(void)
{
    enum { TEXTURE_SIZE = 64, SAMPLE_GRID = 4 };
    unsigned char pixels[TEXTURE_SIZE * TEXTURE_SIZE * 4];
    const float center = TEXTURE_SIZE * 0.5f;
    const float outer_radius = 30.0f;
    const float inner_radius = 26.25f;
    const float border_r = 0.50f;
    const float border_g = 0.54f;
    const float border_b = 0.57f;
    const float fill_r = 0.88f;
    const float fill_g = 0.92f;
    const float fill_b = 0.94f;
    int x;
    int y;

    if (g_progress_circle_texture)
        return true;
    memset(pixels, 0, sizeof(pixels));
    for (y = 0; y < TEXTURE_SIZE; ++y) {
        for (x = 0; x < TEXTURE_SIZE; ++x) {
            int outer_samples = 0;
            int inner_samples = 0;
            int sx;
            int sy;
            size_t offset = ((size_t)y * TEXTURE_SIZE + (size_t)x) * 4;
            float outer_coverage;
            float inner_coverage;
            float border_coverage;

            for (sy = 0; sy < SAMPLE_GRID; ++sy) {
                for (sx = 0; sx < SAMPLE_GRID; ++sx) {
                    float px = (float)x + ((float)sx + 0.5f) / SAMPLE_GRID;
                    float py = (float)y + ((float)sy + 0.5f) / SAMPLE_GRID;
                    float dx = px - center;
                    float dy = py - center;
                    float distance_squared = dx * dx + dy * dy;

                    if (distance_squared <= outer_radius * outer_radius)
                        outer_samples++;
                    if (distance_squared <= inner_radius * inner_radius)
                        inner_samples++;
                }
            }
            outer_coverage = (float)outer_samples /
                (float)(SAMPLE_GRID * SAMPLE_GRID);
            inner_coverage = (float)inner_samples /
                (float)(SAMPLE_GRID * SAMPLE_GRID);
            border_coverage = outer_coverage - inner_coverage;
            /* Store premultiplied coverage. The existing GLES text shader and
             * GL_ONE blend path then give smooth edges without a new shader or
             * an MSAA EGL configuration on Adreno 225. */
            pixels[offset + 0] = (unsigned char)(255.0f *
                    (border_r * border_coverage + fill_r * inner_coverage) +
                    0.5f);
            pixels[offset + 1] = (unsigned char)(255.0f *
                    (border_g * border_coverage + fill_g * inner_coverage) +
                    0.5f);
            pixels[offset + 2] = (unsigned char)(255.0f *
                    (border_b * border_coverage + fill_b * inner_coverage) +
                    0.5f);
            pixels[offset + 3] = (unsigned char)(255.0f * outer_coverage +
                    0.5f);
        }
    }
    glGenTextures(1, &g_progress_circle_texture);
    if (!g_progress_circle_texture)
        return false;
    glBindTexture(GL_TEXTURE_2D, g_progress_circle_texture);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, TEXTURE_SIZE, TEXTURE_SIZE, 0,
            GL_RGBA, GL_UNSIGNED_BYTE, pixels);
    if (glGetError() != GL_NO_ERROR) {
        glDeleteTextures(1, &g_progress_circle_texture);
        g_progress_circle_texture = 0;
        return false;
    }
    return true;
}

static void initialize_native_ui_textures(void)
{
    const char *icon_name = BB10_BUILD_DIAGNOSTICS ?
        "icon-debug.png" : "icon-release.png";
    const char *icon_path = icon_name;
    char packaged_icon_path[512];
    const char *package_name;
    bool circle_ok = initialize_progress_circle_texture();
    int chrome_icons_ok = 0;
    int icon;

    for (icon = 0; icon < 3; ++icon) {
        if (initialize_chrome_icon_texture(icon))
            chrome_icons_ok++;
    }

    if (bbutil_load_texture(icon_name, &g_app_icon_width,
                &g_app_icon_height, &g_app_icon_tex_x, &g_app_icon_tex_y,
                &g_app_icon_texture) != EXIT_SUCCESS) {
        package_name = package_name_from_home(getenv("HOME"));
        if (package_name && package_name[0]) {
            snprintf(packaged_icon_path, sizeof(packaged_icon_path),
                    "/apps/%s/native/%s", package_name, icon_name);
            icon_path = packaged_icon_path;
        }
        if (!package_name || !package_name[0] ||
                bbutil_load_texture(icon_path, &g_app_icon_width,
                    &g_app_icon_height, &g_app_icon_tex_x,
                    &g_app_icon_tex_y, &g_app_icon_texture) != EXIT_SUCCESS) {
            g_app_icon_texture = 0;
            g_app_icon_width = 0;
            g_app_icon_height = 0;
        }
    }
    app_log("GATE0_NATIVE_TEXTURES circle=%d app_icon=%d chrome_icons=%d/3 icon_path=%s icon_size=%dx%d",
            circle_ok ? 1 : 0, g_app_icon_texture ? 1 : 0,
            chrome_icons_ok, icon_path, g_app_icon_width, g_app_icon_height);
}

static void draw_text_centered(font_t *font, const char *text, int x, int y,
        int width, int height, float r, float g, float b)
{
    float text_width = 0.0f;
    float text_height = 0.0f;

    if (!font || !text || !text[0])
        return;
    bbutil_measure_text(font, text, &text_width, &text_height);
    bbutil_render_text(font, text,
            (float)x + ((float)width - text_width) * 0.5f,
            (float)y + ((float)height - text_height) * 0.5f,
            r, g, b, 1.0f);
}

static void draw_chrome_icon(int icon, int x, int y, int size)
{
    static const char *fallbacks[3] = { "<", ">", "R" };

    if (icon >= 0 && icon < 3 && g_chrome_icon_textures[icon] &&
            bbutil_render_texture(g_chrome_icon_textures[icon], 1.0f, 1.0f,
                (float)x, (float)y, (float)size, (float)size,
                1.0f, 1.0f, 1.0f, 1.0f, 1) == EXIT_SUCCESS) {
        return;
    }
    if (icon >= 0 && icon < 3)
        draw_text_centered(g_font, fallbacks[icon], x, y, size, size,
                0.95f, 0.96f, 0.97f);
}

static int native_y_from_top(const app_state_t *state, int top, int height)
{
    return state ? state->screen_height - top - height : 0;
}

static void draw_native_app_icon(const app_state_t *state, int x, int top,
        int size)
{
    int y = native_y_from_top(state, top, size);

    if (g_app_icon_texture &&
            bbutil_render_texture(g_app_icon_texture, g_app_icon_tex_x,
                g_app_icon_tex_y, (float)x, (float)y, (float)size,
                (float)size, 1.0f, 1.0f, 1.0f, 1.0f, 0) == EXIT_SUCCESS) {
        return;
    }
    draw_rounded_solid_rect(x, y, size, size, 0.055f, 0.07f, 0.09f);
    draw_text_centered(g_font, "BB", x, y, size, size,
            0.15f, 0.75f, 1.0f);
}

static void draw_native_startup_splash(const app_state_t *state)
{
    int progress;
    int fill;
    int bar_y;

    if (!state)
        return;
    glDisable(GL_SCISSOR_TEST);
    glClearColor(0.965f, 0.976f, 0.988f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    draw_native_app_icon(state, (state->screen_width - 192) / 2, 176, 192);
    progress = g_startup_progress_pct;
    if (progress < 4)
        progress = 4;
    if (progress > 100)
        progress = 100;
    bar_y = native_y_from_top(state, 432, 12);
    draw_rounded_solid_rect(110, bar_y, 500, 12,
            0.82f, 0.86f, 0.90f);
    fill = 500 * progress / 100;
    if (fill < 12)
        fill = 12;
    draw_rounded_solid_rect(110, bar_y, fill, 12,
            0.15f, 0.75f, 1.0f);
}

static void draw_native_home_logo(int site_index, int x, int y)
{
    if (site_index == 0) {
        draw_rounded_solid_rect(x, y, 44, 44, 0.01f, 0.78f, 0.35f);
        draw_text_centered(g_font, "N", x, y, 44, 44,
                1.0f, 1.0f, 1.0f);
    } else if (site_index == 1) {
        draw_rounded_solid_rect(x, y, 44, 44, 0.13f, 0.62f, 0.89f);
        draw_text_centered(g_font, "T", x, y, 44, 44,
                1.0f, 1.0f, 1.0f);
    } else if (site_index == 2) {
        draw_rounded_solid_rect(x, y + 5, 44, 34, 1.0f, 0.0f, 0.0f);
        draw_text_centered(g_font, ">", x + 1, y + 5, 44, 34,
                1.0f, 1.0f, 1.0f);
    }
}

static void draw_native_home(const app_state_t *state)
{
    char query_line[64];
    int search_y;
    int slot;

    if (!state)
        return;
    glDisable(GL_SCISSOR_TEST);
    glClearColor(0.965f, 0.976f, 0.988f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);

    draw_native_app_icon(state, 48, 28, 54);
    draw_line("BB10Browser", 118, native_y_from_top(state, 43, 24),
            0.08f, 0.12f, 0.17f);
    draw_line("Native Home", 495, native_y_from_top(state, 43, 24),
            0.38f, 0.45f, 0.53f);

    search_y = native_y_from_top(state, NATIVE_HOME_SEARCH_TOP,
            NATIVE_HOME_SEARCH_HEIGHT);
    draw_rounded_bordered_rect(NATIVE_HOME_SEARCH_X, search_y,
            NATIVE_HOME_SEARCH_WIDTH, NATIVE_HOME_SEARCH_HEIGHT,
            state->browser_home_search_editing ? 0.15f : 0.74f,
            state->browser_home_search_editing ? 0.62f : 0.78f,
            state->browser_home_search_editing ? 0.92f : 0.83f,
            1.0f, 1.0f, 1.0f);
    if (state->browser_home_query[0]) {
        size_t length = strlen(state->browser_home_query);
        if (length > 49) {
            snprintf(query_line, sizeof(query_line), "...%.*s", 49,
                    state->browser_home_query + length - 49);
        } else {
            snprintf(query_line, sizeof(query_line), "%.*s", (int)length,
                    state->browser_home_query);
        }
        if (state->browser_home_search_editing &&
                strlen(query_line) + 1 < sizeof(query_line)) {
            strcat(query_line, "|");
        }
        draw_line(query_line, NATIVE_HOME_SEARCH_X + 20, search_y + 22,
                0.08f, 0.12f, 0.17f);
    } else {
        draw_line(state->browser_home_search_editing ?
                "Search Google |" : "Search Google",
                NATIVE_HOME_SEARCH_X + 20, search_y + 22,
                0.42f, 0.47f, 0.53f);
    }
    draw_text_centered(g_font, "G", NATIVE_HOME_SEARCH_X +
            NATIVE_HOME_SEARCH_WIDTH - 54, search_y + 10, 44, 44,
            0.15f, 0.55f, 0.88f);

    for (slot = 0; slot < NATIVE_HOME_BUTTON_COUNT; ++slot) {
        int column = slot & 1;
        int row = slot / 2;
        int x = column ? NATIVE_HOME_BUTTON_RIGHT_X :
            NATIVE_HOME_BUTTON_LEFT_X;
        int top = NATIVE_HOME_BUTTON_TOP + row *
            (NATIVE_HOME_BUTTON_HEIGHT + NATIVE_HOME_BUTTON_ROW_GAP);
        int y = native_y_from_top(state, top, NATIVE_HOME_BUTTON_HEIGHT);
        const native_home_site_t *site = &g_native_home_sites[slot];
        bool pressed = state->browser_home_pressed_slot == slot &&
            state->browser_home_press_inside;
        int content_y = y - (pressed ? 2 : 0);

        draw_rounded_bordered_rect(x, y, NATIVE_HOME_BUTTON_WIDTH,
                NATIVE_HOME_BUTTON_HEIGHT,
                pressed ? 0.54f : (site->url ? 0.76f : 0.85f),
                pressed ? 0.59f : (site->url ? 0.80f : 0.87f),
                pressed ? 0.66f : (site->url ? 0.85f : 0.90f),
                pressed ? 0.84f : (site->url ? 1.0f : 0.94f),
                pressed ? 0.87f : (site->url ? 1.0f : 0.95f),
                pressed ? 0.91f : (site->url ? 1.0f : 0.97f));
        if (site->url) {
            draw_native_home_logo(slot, x + 14, content_y + 13);
            draw_line(site->name, x + 74, content_y + 25,
                    0.08f, 0.12f, 0.17f);
            draw_solid_rect(x + NATIVE_HOME_BUTTON_WIDTH - 8,
                    content_y + 8,
                    4, NATIVE_HOME_BUTTON_HEIGHT - 16,
                    site->accent_r, site->accent_g, site->accent_b, 1.0f);
        }
    }
}

/* Draw a 32px endpoint marker without a texture or shader allocation. Its X
 * and Y centre are the exact endpoint of the two-pixel progress line. Screen
 * clipping intentionally leaves a half-circle when that centre is at the
 * physical top edge. */
static void draw_progress_endpoint_circle_fallback(int endpoint_x,
        int endpoint_y)
{
    static const unsigned char outer_widths[16] = {
        12, 18, 24, 26, 28, 30, 32, 32,
        32, 32, 30, 28, 26, 24, 18, 12
    };
    static const unsigned char inner_widths[14] = {
        10, 18, 22, 24, 26, 28, 28,
        28, 28, 26, 24, 22, 18, 10
    };
    const int outer_radius = 16;
    int base_y;
    int row;

    base_y = endpoint_y - outer_radius;

    glEnable(GL_SCISSOR_TEST);
    glClearColor(0.50f, 0.54f, 0.57f, 1.0f);
    for (row = 0; row < 16; ++row) {
        int width = outer_widths[row];
        glScissor(endpoint_x - width / 2, base_y + row * 2,
                width, 2);
        glClear(GL_COLOR_BUFFER_BIT);
    }
    glClearColor(0.88f, 0.92f, 0.94f, 1.0f);
    for (row = 0; row < 14; ++row) {
        int width = inner_widths[row];
        glScissor(endpoint_x - width / 2, base_y + 2 + row * 2,
                width, 2);
        glClear(GL_COLOR_BUFFER_BIT);
    }
    glDisable(GL_SCISSOR_TEST);
}

static void draw_progress_endpoint_circle(int endpoint_x, int endpoint_y)
{
    /* 30 texture pixels map to a physical 16px radius; the transparent POT
     * padding prevents CLAMP_TO_EDGE from smearing the antialiased edge. */
    const float draw_size = 34.133333f;

    if (g_progress_circle_texture &&
            bbutil_render_texture(g_progress_circle_texture, 1.0f, 1.0f,
                (float)endpoint_x - draw_size * 0.5f,
                (float)endpoint_y - draw_size * 0.5f,
                draw_size, draw_size, 1.0f, 1.0f, 1.0f, 1.0f, 1) ==
                EXIT_SUCCESS) {
        return;
    }
    draw_progress_endpoint_circle_fallback(endpoint_x, endpoint_y);
}

/* Match Term49's one-font-cell IME badge. The second tiny atlas uses the BB10
 * system Malgun font and maps U+D55C to byte 0x7f, so both A and 한 have the
 * same baseline and the cyan box no longer changes apparent size by mode. */
static void draw_hangul_input_indicator(const app_state_t *state)
{
    int x;
    int y;
    const float ink = 0.03f;

    if (!state || !g_hangul_input_feature_enabled || state->screen_width < 45 ||
            state->screen_height < 40) {
        return;
    }
    x = state->screen_width - 30;
    y = state->screen_height - 30;
    draw_solid_rect(x, y, 24, 24, 0.31f, 0.75f, 0.86f, 1.0f);

    if (!hangul_enabled()) {
        /* The BB10 malgun.ttf is a Hangul-only linked-font component and has
         * no U+0041. Render Latin status text with the normal Arial atlas. */
        draw_indicator_text(g_font, "A", x, y, ink, ink, ink);
        return;
    }
    draw_indicator_text(g_indicator_font, "\x7f", x, y, ink, ink, ink);
}

/* Restore the one-shot Shift/Alt badge that was previously drawn into the
 * parent application surface. That surface sits below WPE after startup, so
 * the state disappeared when browser chrome moved to its Screen child. Keep
 * the proven symbols but place the active modifier beside A/Han at the real
 * top-right of the independent native layer. */
static void draw_keyboard_modifier_indicators(const app_state_t *state)
{
    int x;
    int y;
    const float ink = 0.03f;

    if (!state || state->screen_width < 90 || state->screen_height < 40)
        return;
    x = state->screen_width - 58;
    y = state->screen_height - 30;

    if (g_keyboard_shift_active) {
        draw_solid_rect(x, y, 24, 24, 0.12f, 0.84f, 0.31f, 1.0f);
        draw_solid_rect(x + 10, y + 4, 4, 10, ink, ink, ink, 1.0f);
        draw_solid_rect(x + 5, y + 13, 14, 3, ink, ink, ink, 1.0f);
        draw_solid_rect(x + 7, y + 16, 10, 3, ink, ink, ink, 1.0f);
        draw_solid_rect(x + 9, y + 19, 6, 3, ink, ink, ink, 1.0f);
    } else if (g_keyboard_alt_active) {
        draw_solid_rect(x, y, 24, 24, 0.12f, 0.84f, 0.31f, 1.0f);
        draw_indicator_text(g_font, "a", x, y, ink, ink, ink);
    }
}

static void format_native_url_summary(char *output, size_t output_size,
        const char *url, size_t max_chars)
{
    size_t length;

    if (!output || output_size == 0)
        return;
    if (!url || !url[0])
        url = BROWSER_DEFAULT_URL;
    length = strlen(url);
    if (length <= max_chars || max_chars < 4) {
        snprintf(output, output_size, "%.*s", (int)max_chars, url);
        return;
    }
    snprintf(output, output_size, "%.*s...", (int)(max_chars - 3), url);
}

static void format_native_url_editor(const app_state_t *state, char *output,
        size_t output_size)
{
    const size_t max_chars = 54;
    const size_t content_chars = max_chars - 1; /* reserve the caret */
    const char *url;
    size_t length;
    size_t cursor;
    size_t start;
    size_t left;
    size_t prefix;
    size_t right;
    size_t available;
    bool tail;
    char selected[64];

    if (!output || output_size == 0)
        return;
    output[0] = '\0';
    if (!state)
        return;
    /* An empty edit buffer must stay visibly empty. The v11 renderer replaced
     * it with the default URL, so Backspace did clear the buffer internally
     * while making it look as if deletion had failed. */
    url = state->browser_url;
    length = strlen(url);
    if (state->browser_url_select_all) {
        if (!length) {
            snprintf(output, output_size, "|");
            return;
        }
        format_native_url_summary(selected, sizeof(selected), url,
                max_chars);
        snprintf(output, output_size, "%s", selected);
        return;
    }

    cursor = state->browser_url_cursor;
    if (cursor > length)
        cursor = length;
    /* Keep the beginning visible until the caret itself reaches the field's
     * real display limit. Only then horizontally scroll the text. */
    start = cursor > content_chars ?
        cursor - (content_chars - 3) : 0;
    left = cursor - start;
    prefix = start ? 3 : 0;
    available = content_chars - prefix - left;
    right = length - cursor;
    tail = right > available;
    if (tail && available > 3)
        available -= 3;
    else if (tail)
        available = 0;
    snprintf(output, output_size, "%s%.*s|%.*s%s",
            start ? "..." : "", (int)left, url + start,
            (int)(right < available ? right : available), url + cursor,
            tail ? "..." : "");
}

static void draw_browser_top_tab(const app_state_t *state)
{
    char line[96];
    int height;
    int visible_height;
    int tab_y;
    int control_y;
    int url_width;

    if (!browser_native_chrome_available(state) ||
            !state->browser_top_tab_visible) {
        return;
    }

    height = state->url_editing ? BROWSER_URL_EDIT_HEIGHT :
        BROWSER_TOP_TAB_HEIGHT;
    visible_height = state->url_editing ? height :
        state->browser_top_tab_reveal_px;
    if (visible_height <= 0)
        return;
    if (visible_height > height)
        visible_height = height;
    /* Small chrome slides down from above the 96px sibling surface. Drawing
     * the full 36px panel at H-reveal lets Screen clip it naturally without
     * resizing or relaying out the WPE page. */
    tab_y = state->screen_height - visible_height;
    if (tab_y < 0)
        tab_y = 0;

    draw_solid_rect(0, tab_y, state->screen_width, height,
            0.018f, 0.022f, 0.028f, 0.99f);
    draw_solid_rect(0, tab_y, state->screen_width, 2,
            0.20f, 0.22f, 0.25f, 1.0f);

    if (state->url_editing) {
        control_y = tab_y +
            (BROWSER_URL_EDIT_HEIGHT - BROWSER_CHROME_BUTTON_HEIGHT) / 2;
        url_width = BROWSER_CHROME_URL_RIGHT - BROWSER_CHROME_URL_X;

        draw_rounded_bordered_rect(BROWSER_CHROME_BACK_X, control_y,
                BROWSER_CHROME_BUTTON_WIDTH, BROWSER_CHROME_BUTTON_HEIGHT,
                0.23f, 0.24f, 0.27f, 0.055f, 0.062f, 0.075f);
        draw_rounded_bordered_rect(BROWSER_CHROME_FORWARD_X, control_y,
                BROWSER_CHROME_BUTTON_WIDTH, BROWSER_CHROME_BUTTON_HEIGHT,
                0.23f, 0.24f, 0.27f, 0.055f, 0.062f, 0.075f);
        draw_rounded_bordered_rect(BROWSER_CHROME_RELOAD_X, control_y,
                BROWSER_CHROME_BUTTON_WIDTH, BROWSER_CHROME_BUTTON_HEIGHT,
                0.23f, 0.24f, 0.27f, 0.055f, 0.062f, 0.075f);
        draw_chrome_icon(0, BROWSER_CHROME_BACK_X + 7,
                control_y + 8, 34);
        draw_chrome_icon(1, BROWSER_CHROME_FORWARD_X + 7,
                control_y + 8, 34);
        draw_chrome_icon(2, BROWSER_CHROME_RELOAD_X + 7,
                control_y + 8, 34);

        draw_rounded_bordered_rect(BROWSER_CHROME_URL_X, control_y, url_width,
                BROWSER_CHROME_BUTTON_HEIGHT,
                0.67f, 0.69f, 0.72f,
                0.98f, 0.98f, 0.985f);
        format_native_url_editor(state, line, sizeof(line));
        draw_line(line, BROWSER_CHROME_URL_X + 10, control_y + 16,
                0.045f, 0.05f, 0.06f);
    } else {
        if (state->browser_home_visible) {
            snprintf(line, sizeof(line), "BB10Browser Home");
        } else {
            format_native_url_summary(line, sizeof(line),
                    state->browser_committed_url, 58);
        }
        draw_line("BB10", 13, tab_y + 10, 0.68f, 0.71f, 0.75f);
        draw_line(line, 87, tab_y + 10, 0.92f, 0.93f, 0.95f);
    }
}

/* Keep one native progress indicator visible over the white navigation cover.
 * Its endpoint centre is the centre of the 2px line; at the physical top edge
 * Screen clips the upper half of the 32px circle by design. */
static void draw_loading_cover_progress(const app_state_t *state)
{
    int progress;
    int width;
    int y;
    int top_inset = 0;

    if (!state || !state->browser_load_in_progress ||
            state->browser_load_progress_pct <= 0 ||
            state->screen_width <= 0 || state->screen_height < 2) {
        return;
    }
    progress = state->browser_load_progress_pct;
    if (progress < 2)
        progress = 2;
    if (progress > 100)
        progress = 100;
    width = state->screen_width * progress / 100;
    if (width < 2)
        width = 2;
    if (!g_web_address_bar_enabled && state->browser_top_tab_visible) {
        top_inset = state->url_editing ? BROWSER_URL_EDIT_HEIGHT :
            state->browser_top_tab_reveal_px;
    }
    y = state->screen_height - top_inset - 2;
    if (y < 0)
        return;
    draw_solid_rect(0, y, state->screen_width, 2,
            0.88f, 0.94f, 0.97f, 1.0f);
    draw_solid_rect(0, y, width, 2,
            0.15f, 0.75f, 1.0f, 1.0f);
    draw_progress_endpoint_circle(width, y + 1);
}

/* The application window parents the WPE child, so drawing chrome into that
 * parent cannot place it above the page.  Render the same lightweight GLES
 * UI into a sibling Screen child with an explicit higher z-order instead.
 * The 96px surface leaves room for the 78px editor plus the 16px endpoint
 * marker below its 2px progress line; all unused pixels remain transparent. */
static bool render_native_chrome_overlay(const app_state_t *state)
{
    app_state_t chrome_state;
    static int last_visible = -1;
    static int last_editing = -1;

    if (g_web_address_bar_enabled || !state ||
            !bbutil_chrome_overlay_available()) {
        return false;
    }
    if (bbutil_begin_chrome_overlay() != EXIT_SUCCESS) {
        app_log("GATE9_NATIVE_CHROME_RENDER begin=0");
        return false;
    }

    chrome_state = *state;
    chrome_state.screen_height = NATIVE_CHROME_OVERLAY_HEIGHT;
    glViewport(0, 0, chrome_state.screen_width,
            NATIVE_CHROME_OVERLAY_HEIGHT);
    glDisable(GL_SCISSOR_TEST);
    glClearColor(0.0f, 0.0f, 0.0f, 0.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    draw_browser_top_tab(&chrome_state);
    draw_loading_cover_progress(&chrome_state);
    draw_keyboard_modifier_indicators(&chrome_state);
    draw_hangul_input_indicator(&chrome_state);

    if (bbutil_present_chrome_overlay() != EXIT_SUCCESS) {
        app_log("GATE9_NATIVE_CHROME_RENDER present=0");
        return false;
    }
    if (last_visible != (state->browser_top_tab_visible ? 1 : 0) ||
            last_editing != (state->url_editing ? 1 : 0)) {
        long long presented_ms = now_ms();
        long long latency_ms = g_native_chrome_input_started_ms > 0 ?
            presented_ms - g_native_chrome_input_started_ms : -1;
        last_visible = state->browser_top_tab_visible ? 1 : 0;
        last_editing = state->url_editing ? 1 : 0;
        app_log("GATE9_NATIVE_CHROME_PRESENT visible=%d editing=%d latency_ms=%lld",
                last_visible, last_editing, latency_ms);
        g_native_chrome_input_started_ms = 0;
    }
    return true;
}

static void render_status(const app_state_t *state)
{
    glViewport(0, 0, state->screen_width, state->screen_height);

    if (state->browser_home_visible) {
        if (state->browser_ready)
            draw_native_home(state);
        else
            draw_native_startup_splash(state);
        bbutil_swap();
        render_native_chrome_overlay(state);
        return;
    }

    if (g_loading_cover_visible) {
        glDisable(GL_SCISSOR_TEST);
        glClearColor(1.0f, 1.0f, 1.0f, 1.0f);
        glClear(GL_COLOR_BUFFER_BIT);
        if (!bbutil_chrome_overlay_available() || g_web_address_bar_enabled)
            draw_loading_cover_progress(state);
        /* Normal navigation deliberately remains a clean white canvas. Only
         * actual failure/recovery states carry text; startup is the native
         * icon splash above, never a diagnostic message wall. */
        if (g_loading_cover_failed || state->browser_engine_parked) {
            draw_line("BB10Browser", 38, state->screen_height - 118,
                    0.08f, 0.12f, 0.17f);
            draw_line(state->browser_engine_parked ?
                    "Web engine stopped - press R or tap reload" :
                    "Page load failed",
                    38, state->screen_height - 170, 0.24f, 0.31f, 0.39f);
            draw_line(state->browser_status[0] ? state->browser_status :
                    "Please wait", 38, state->screen_height - 215,
                    0.38f, 0.45f, 0.53f);
            draw_hangul_input_indicator(state);
        }
        bbutil_swap();
        render_native_chrome_overlay(state);
        return;
    }

    if (state->browser_ready) {
        /* Once the Site View is visible the full-size application parent is
         * completely behind WPE.  Swapping it before the native chrome child
         * adds one needless vsync and a 720x720 clear to every toolbar input.
         * Present only the 720x96 child so a top-edge tap costs one frame. */
        if (!g_web_address_bar_enabled &&
                bbutil_chrome_overlay_available()) {
            render_native_chrome_overlay(state);
            return;
        }
        glDisable(GL_SCISSOR_TEST);
        glClearColor(0.0f, 0.0f, 0.0f, 0.0f);
        glClear(GL_COLOR_BUFFER_BIT);
        draw_browser_top_tab(state);
        draw_loading_cover_progress(state);

        bbutil_swap();
        render_native_chrome_overlay(state);
        return;
    }

    draw_native_startup_splash(state);

    bbutil_swap();
    render_native_chrome_overlay(state);
}

/* b80: the WPE page is a separate child Screen window. Re-swapping this
 * native toolbar on every main-loop pass only hammers the system Screen
 * server; present it solely when the visible overlay state changes. */
static bool present_native_overlay(app_state_t *state, bool force)
{
    if (!force && !g_native_overlay_dirty) {
        g_native_overlay_skip_count++;
        return false;
    }

    render_status(state);
    state->frames++;
    g_native_overlay_dirty = false;
    g_native_overlay_swap_count++;
    return true;
}

static void log_native_overlay_stats_if_due(void)
{
    long long now = now_ms();

    if (g_native_overlay_last_stats_ms > 0 &&
            now - g_native_overlay_last_stats_ms < 10000) {
        return;
    }
    g_native_overlay_last_stats_ms = now;
    app_log("GATE9_NATIVE_OVERLAY loops=%llu swaps=%llu skipped=%llu dirty=%d",
            g_native_loop_count, g_native_overlay_swap_count,
            g_native_overlay_skip_count, g_native_overlay_dirty ? 1 : 0);
}

static const char *screen_event_type_name(int type)
{
    switch (type) {
    case SCREEN_EVENT_MTOUCH_PRETOUCH:
        return "MTOUCH_PRETOUCH";
    case SCREEN_EVENT_MTOUCH_TOUCH:
        return "MTOUCH_TOUCH";
    case SCREEN_EVENT_MTOUCH_MOVE:
        return "MTOUCH_MOVE";
    case SCREEN_EVENT_MTOUCH_RELEASE:
        return "MTOUCH_RELEASE";
    case SCREEN_EVENT_POINTER:
        return "POINTER";
    case SCREEN_EVENT_JOYSTICK:
        return "JOYSTICK";
    case SCREEN_EVENT_GESTURE:
        return "GESTURE";
    case SCREEN_EVENT_KEYBOARD:
        return "KEYBOARD";
    default:
        return "OTHER";
    }
}

static bool is_enter_key(int sym, int cap)
{
    return sym == '\r' || sym == '\n' || cap == '\r' || cap == '\n' ||
        sym == KEYCODE_RETURN || cap == KEYCODE_RETURN ||
        sym == BB10_QNX_KEYCODE_RETURN || cap == BB10_QNX_KEYCODE_RETURN;
}

static bool is_backspace_key(int sym, int cap)
{
    return sym == 8 || sym == 127 || cap == 8 || cap == 127 ||
        sym == KEYCODE_BACKSPACE || cap == KEYCODE_BACKSPACE ||
        sym == BB10_QNX_KEYCODE_BACKSPACE || cap == BB10_QNX_KEYCODE_BACKSPACE;
}

static bool is_escape_key(int sym, int cap)
{
    return sym == 27 || cap == 27 ||
        sym == KEYCODE_ESCAPE || cap == KEYCODE_ESCAPE ||
        sym == KEYCODE_MENU_ESCAPE || cap == KEYCODE_MENU_ESCAPE;
}

/* SCREEN_PROPERTY_KEY_SYM carries the actual shifted/alternate character,
 * while KEY_CAP is the physical key label. DOM fallback must prefer SYM so
 * Alt+V becomes '?' instead of the cap label 'v'. */
static char printable_dom_key_char(int sym, int cap, int alternate_sym)
{
    if (sym >= 32 && sym <= 126) {
        return (char)sym;
    }
    if (alternate_sym >= 32 && alternate_sym <= 126) {
        return (char)alternate_sym;
    }
    if (cap >= 32 && cap <= 126) {
        return (char)cap;
    }
    return '\0';
}

/* Term49's proven QWERTY alternate-symbol map. QNX only puts the alternate
 * character in KEY_SYM while Alt is physically held, so a one-shot Alt latch
 * must perform the same cap-to-symbol lookup after Alt has been released. */
static char browser_sticky_alt_char(int cap)
{
    static const char caps[] = "qwertyuiopasdfghjklzxcvbnm0";
    static const char symbols[] = "#123()_-+@*456/:;'\"789?!,.0";
    const char *match = strchr(caps, tolower((unsigned char)cap));

    return match ? symbols[match - caps] : '\0';
}

static bool is_shift_key(int sym, int cap)
{
    return sym == KEYCODE_LEFT_SHIFT || sym == KEYCODE_RIGHT_SHIFT ||
        cap == KEYCODE_LEFT_SHIFT || cap == KEYCODE_RIGHT_SHIFT;
}

static bool is_space_key(int sym, int cap)
{
    return sym == KEYCODE_SPACE || cap == KEYCODE_SPACE || sym == ' ' || cap == ' ';
}

static bool is_alt_key(int sym, int cap)
{
    return sym == KEYCODE_BB_ALT_KEY || cap == KEYCODE_BB_ALT_KEY ||
        sym == KEYCODE_LEFT_ALT || sym == KEYCODE_RIGHT_ALT ||
        cap == KEYCODE_LEFT_ALT || cap == KEYCODE_RIGHT_ALT;
}

static void browser_log_modifier_state(const char *reason)
{
    g_native_overlay_dirty = true;
    app_log("GATE9_KEY_MODIFIERS shift=%d alt=%d mode=one-shot reason=%s",
            g_keyboard_shift_active ? 1 : 0,
            g_keyboard_alt_active ? 1 : 0,
            reason ? reason : "unknown");
}

static bool browser_handle_sticky_modifier(int flags, int sym, int cap)
{
    bool is_shift = is_shift_key(sym, cap);
    bool is_alt = is_alt_key(sym, cap);

    if (!is_shift && !is_alt)
        return false;
    if ((flags & SCREEN_FLAG_KEY_DOWN) == 0)
        return true;
    if ((flags & SCREEN_FLAG_KEY_REPEAT) != 0)
        return true;

    if (is_shift) {
        bool next = !g_keyboard_shift_active;
        g_keyboard_shift_active = next;
        if (next)
            g_keyboard_alt_active = false;
        browser_log_modifier_state(next ? "shift-latched" : "shift-canceled");
    } else {
        bool next = !g_keyboard_alt_active;
        g_keyboard_alt_active = next;
        if (next)
            g_keyboard_shift_active = false;
        browser_log_modifier_state(next ? "alt-latched" : "alt-canceled");
    }
    return true;
}

static void browser_consume_sticky_modifiers(int sym, int cap)
{
    if (!g_keyboard_shift_active && !g_keyboard_alt_active)
        return;
    g_keyboard_shift_active = false;
    g_keyboard_alt_active = false;
    g_native_overlay_dirty = true;
    app_log("GATE9_KEY_MODIFIERS shift=0 alt=0 mode=one-shot reason=consumed sym=%d cap=%d",
            sym, cap);
}

static bb10_native_input_context_data_t *browser_native_input_context_data(void *context)
{
    if (!context || !g_native_input_context_data_quark) {
        return NULL;
    }
    return (bb10_native_input_context_data_t *)g_object_get_qdata(
            G_OBJECT(context), g_native_input_context_data_quark);
}

static void browser_native_input_context_data_free(gpointer pointer)
{
    g_free(pointer);
}

static void browser_native_input_context_instance_init(GTypeInstance *instance,
        gpointer class_data)
{
    bb10_native_input_context_data_t *data;
    (void)class_data;
    data = g_new0(bb10_native_input_context_data_t, 1);
    data->preedit_enabled = true;
    g_object_set_qdata_full(G_OBJECT(instance), g_native_input_context_data_quark,
            data, browser_native_input_context_data_free);
}

static void browser_native_input_context_set_enable_preedit(void *context,
        gboolean enabled)
{
    bb10_native_input_context_data_t *data =
        browser_native_input_context_data(context);
    if (data) {
        data->preedit_enabled = enabled != FALSE;
    }
}

static void browser_native_input_context_get_preedit(void *context, gchar **text,
        GList **underlines, guint *cursor_offset)
{
    bb10_native_input_context_data_t *data =
        browser_native_input_context_data(context);
    const char *preedit = data && data->preedit_enabled ? data->preedit_utf8 : "";
    guint chars = (guint)g_utf8_strlen(preedit, -1);

    if (text) {
        *text = g_strdup(preedit);
    }
    if (underlines) {
        *underlines = NULL;
        if (chars > 0 && g_webkit_input_method_underline_new_fn) {
            *underlines = g_list_append(NULL,
                    g_webkit_input_method_underline_new_fn(0, chars));
        }
    }
    if (cursor_offset) {
        *cursor_offset = chars;
    }
}

static gboolean browser_native_input_context_filter_key_event(void *context,
        void *key_event)
{
    (void)context;
    (void)key_event;
    return FALSE;
}

static void browser_native_input_context_focus_in(void *context)
{
    long long now = now_ms();
    (void)context;
    g_native_input_context_focused = true;
    g_state.browser_editor_active = true;
    g_state.browser_editor_last_activity_ms = now;
    g_state.browser_governor_interaction_grace_until_ms =
        now + BROWSER_GOV_INTERACTION_GRACE_MS;
    app_log("GATE9_NATIVE_IME_FOCUS active=1");
}

static void browser_native_input_context_focus_out(void *context)
{
    (void)context;
    g_native_input_context_focused = false;
    g_state.browser_editor_active = false;
    g_state.browser_editor_rich = false;
    app_log("GATE9_NATIVE_IME_FOCUS active=0");
}

static void browser_native_input_context_reset(void *context)
{
    bb10_native_input_context_data_t *data =
        browser_native_input_context_data(context);
    if (data) {
        data->preedit_utf8[0] = '\0';
        data->preedit_started = false;
    }
    app_log("GATE9_NATIVE_IME_RESET");
}

static void browser_native_input_context_class_init(gpointer g_class,
        gpointer class_data)
{
    webkit_input_method_context_class_compat_t *klass =
        (webkit_input_method_context_class_compat_t *)g_class;
    (void)class_data;
    klass->set_enable_preedit = browser_native_input_context_set_enable_preedit;
    klass->get_preedit = browser_native_input_context_get_preedit;
    klass->filter_key_event = browser_native_input_context_filter_key_event;
    klass->notify_focus_in = browser_native_input_context_focus_in;
    klass->notify_focus_out = browser_native_input_context_focus_out;
    klass->reset = browser_native_input_context_reset;
}

static void browser_setup_native_input_context(void)
{
    static GType bb10_input_context_type;
    GType parent_type;
    GTypeQuery query;

    if (!g_webkit_view || !g_webkit_input_method_context_get_type_fn ||
            !g_webkit_web_view_set_input_method_context_fn) {
        app_log("GATE9_NATIVE_IME_SETUP available=0 fallback=all-frame-dom");
        return;
    }
    parent_type = g_webkit_input_method_context_get_type_fn();
    memset(&query, 0, sizeof(query));
    g_type_query(parent_type, &query);
    if (query.class_size < sizeof(webkit_input_method_context_class_compat_t) ||
            query.instance_size < sizeof(GTypeInstance)) {
        app_log("GATE9_NATIVE_IME_SETUP available=0 reason=abi-size class=%u expected=%u instance=%u",
                (unsigned int)query.class_size,
                (unsigned int)sizeof(webkit_input_method_context_class_compat_t),
                (unsigned int)query.instance_size);
        return;
    }
    if (!g_native_input_context_data_quark) {
        g_native_input_context_data_quark =
            g_quark_from_static_string("bb10-browser-native-input-context-data");
    }
    if (!bb10_input_context_type) {
        bb10_input_context_type = g_type_register_static_simple(parent_type,
                "BB10BrowserInputMethodContext",
                query.class_size,
                browser_native_input_context_class_init,
                query.instance_size,
                browser_native_input_context_instance_init,
                0);
    }
    if (!bb10_input_context_type) {
        app_log("GATE9_NATIVE_IME_SETUP available=0 reason=type-register");
        return;
    }
    g_native_input_context = g_object_new(bb10_input_context_type, NULL);
    if (!g_native_input_context) {
        app_log("GATE9_NATIVE_IME_SETUP available=0 reason=object-new");
        return;
    }
    g_webkit_web_view_set_input_method_context_fn(g_webkit_view,
            g_native_input_context);
    app_log("GATE9_NATIVE_IME_SETUP available=1 context=%p preedit=1 underline=%d fallback=all-frame-dom",
            g_native_input_context,
            g_webkit_input_method_underline_new_fn ? 1 : 0);
}

static int browser_encode_utf8(const hangul_char_t *characters, int count,
        char *output, size_t output_size)
{
    size_t offset = 0;
    int i;

    if (!output || output_size == 0) {
        return 0;
    }
    output[0] = '\0';
    for (i = 0; characters && i < count; ++i) {
        unsigned int ch = characters[i];
        if (ch < 0x80 && offset + 1 < output_size) {
            output[offset++] = (char)ch;
        } else if (ch < 0x800 && offset + 2 < output_size) {
            output[offset++] = (char)(0xc0 | (ch >> 6));
            output[offset++] = (char)(0x80 | (ch & 0x3f));
        } else if (offset + 3 < output_size) {
            output[offset++] = (char)(0xe0 | (ch >> 12));
            output[offset++] = (char)(0x80 | ((ch >> 6) & 0x3f));
            output[offset++] = (char)(0x80 | (ch & 0x3f));
        } else {
            break;
        }
    }
    output[offset] = '\0';
    return (int)offset;
}

static void browser_native_preedit(const hangul_char_t *characters, int count,
        const char *reason)
{
    bb10_native_input_context_data_t *data =
        browser_native_input_context_data(g_native_input_context);
    char utf8[16];
    bool had_preedit;

    if (!data || !g_native_input_context) {
        return;
    }
    had_preedit = data->preedit_utf8[0] != '\0';
    browser_encode_utf8(characters, count, utf8, sizeof(utf8));
    snprintf(data->preedit_utf8, sizeof(data->preedit_utf8), "%s", utf8);
    if (!had_preedit && data->preedit_utf8[0]) {
        data->preedit_started = true;
        g_signal_emit_by_name(g_native_input_context, "preedit-started");
    }
    g_signal_emit_by_name(g_native_input_context, "preedit-changed");
    if (had_preedit && !data->preedit_utf8[0]) {
        data->preedit_started = false;
        g_signal_emit_by_name(g_native_input_context, "preedit-finished");
    }
    if (g_app_diagnostics_enabled) {
        app_log("GATE9_NATIVE_IME_PREEDIT chars=%d focused=%d reason=%s",
                count,
                g_native_input_context_focused ? 1 : 0,
                reason ? reason : "compose");
    }
}

static void browser_native_commit(const hangul_char_t *characters, int count,
        const char *reason)
{
    bb10_native_input_context_data_t *data =
        browser_native_input_context_data(g_native_input_context);
    char utf8[32];
    bool had_preedit;

    if (!data || !g_native_input_context ||
            browser_encode_utf8(characters, count, utf8, sizeof(utf8)) <= 0) {
        return;
    }
    had_preedit = data->preedit_utf8[0] != '\0';
    g_signal_emit_by_name(g_native_input_context, "committed", utf8);
    if (had_preedit) {
        data->preedit_utf8[0] = '\0';
        g_signal_emit_by_name(g_native_input_context, "preedit-changed");
        data->preedit_started = false;
        g_signal_emit_by_name(g_native_input_context, "preedit-finished");
    }
    if (g_app_diagnostics_enabled) {
        app_log("GATE9_NATIVE_IME_COMMIT chars=%d focused=%d reason=%s",
                count,
                g_native_input_context_focused ? 1 : 0,
                reason ? reason : "compose");
    }
}

static void browser_input_bridge_send(const char *operation,
        const hangul_char_t *characters, int count, const char *reason)
{
    char escaped[128];
    char script[420];
    size_t offset = 0;
    unsigned int id;
    int i;

    if (!operation || !g_webkit_view || !g_webkit_web_view_run_javascript_fn) {
        app_log("GATE9_INPUT_BRIDGE_SEND ok=0 op=%s reason=unavailable",
                operation ? operation : "none");
        return;
    }
    escaped[0] = '\0';
    for (i = 0; characters && i < count && offset + 7 < sizeof(escaped); ++i) {
        int written = snprintf(escaped + offset, sizeof(escaped) - offset,
                "\\u%04x", (unsigned int)characters[i]);
        if (written <= 0 || (size_t)written >= sizeof(escaped) - offset) {
            break;
        }
        offset += (size_t)written;
    }
    id = ++g_input_bridge_sequence;
    if (!id) {
        id = ++g_input_bridge_sequence;
    }
    snprintf(script, sizeof(script),
            "window.postMessage({marker:'__bb10InputBridgeCommand',id:%u,op:'%s',text:'%s'},'*')",
            id, operation, escaped);
    g_webkit_web_view_run_javascript_fn(g_webkit_view, script, NULL, NULL, NULL);
    if (g_app_diagnostics_enabled) {
        app_log("GATE9_INPUT_BRIDGE_SEND id=%u op=%s chars=%d reason=%s",
                id, operation, count,
                reason ? reason : "unknown");
    }
}

static void browser_deliver_composed_text(const char *operation,
        const hangul_char_t *characters, int count, const char *reason)
{
    if (g_native_input_context && g_native_input_context_focused) {
        if (strcmp(operation, "preedit") == 0) {
            browser_native_preedit(characters, count, reason);
        } else {
            browser_native_commit(characters, count, reason);
        }
        return;
    }
    browser_input_bridge_send(operation, characters, count, reason);
}

static void browser_insert_hangul_text(const hangul_char_t *characters, int count,
        const char *reason)
{
    browser_deliver_composed_text("commit", characters, count, reason);
}

static void browser_flush_hangul(const char *reason)
{
    hangul_char_t output[4];
    int count;

    if (!hangul_enabled()) {
        return;
    }
    count = hangul_flush(output, (int)(sizeof(output) / sizeof(output[0])));
    if (count > 0) {
        browser_insert_hangul_text(output, count, reason);
    }
}

static void browser_update_hangul_preedit(const char *reason)
{
    hangul_char_t preview[2];
    int count = hangul_get_preedit(preview,
            (int)(sizeof(preview) / sizeof(preview[0])));
    browser_deliver_composed_text("preedit", preview, count, reason);
}

static int browser_e1_keyboard_kind(uint32_t key_code)
{
    if (key_code >= 32 && key_code <= 126)
        return 1; /* printable */
    if (key_code == WPE_KEYSYM_BACKSPACE)
        return 2;
    if (key_code == WPE_KEYSYM_RETURN)
        return 3;
    if (key_code >= 0xff50u && key_code <= 0xff58u)
        return 4; /* navigation */
    if (key_code == 0xff09u)
        return 5; /* tab */
    if (key_code == 0xff1bu)
        return 6; /* escape */
    if (key_code == 0xffffu)
        return 7; /* forward delete */
    return 8;
}

static bool browser_publish_e1_keyboard_input(long long input_ms,
        long long dispatch_ms, int kind)
{
    char buffer[WPE_KEYBOARD_SLOT_SIZE];
    unsigned int publication;
    long long deadline_ms;
    int length;

    if (!g_e1_keyboard_observation_enabled ||
            g_wpe_keyboard_state_fd < 0 ||
            !g_browser_navigation_generation ||
            input_ms <= 0 || dispatch_ms < input_ms ||
            kind < 1 || kind > 8)
        return false;
    deadline_ms = input_ms + g_keyboard_interaction_ms;
    if (dispatch_ms > deadline_ms)
        return false;

    publication = ++g_wpe_keyboard_state_publication;
    if (!publication) {
        publication = ++g_wpe_keyboard_state_publication;
    }
    memset(buffer, 0, sizeof(buffer));
    length = snprintf(buffer, sizeof(buffer),
            "K1 %u %u %lld %lld %lld %u %d %u\n",
            publication, publication, input_ms, dispatch_ms, deadline_ms,
            g_browser_navigation_generation, kind, publication);
    if (length <= 0 || length >= (int)sizeof(buffer))
        return false;
    {
        ssize_t written;
        int write_errno;

        written = e1_pwrite_fixed_slot(g_wpe_keyboard_state_fd, buffer,
                sizeof(buffer), WPE_KEYBOARD_INPUT_OFFSET);
        if (written == (ssize_t)sizeof(buffer))
            return true;
        write_errno = errno ? errno : EIO;
        app_log("GATE21_E1_KEYBOARD_STATE_WRITE_FAIL offset=%d expected_bytes=%d actual_bytes=%ld errno=%d %s policy_cached=1 state_channel=disabled restart_required=1",
                WPE_KEYBOARD_INPUT_OFFSET, WPE_KEYBOARD_SLOT_SIZE,
                (long)written, write_errno, strerror(write_errno));
    }
    close(g_wpe_keyboard_state_fd);
    g_wpe_keyboard_state_fd = -1;
    return false;
}

static bool browser_dispatch_web_key(uint32_t key_code,
        uint32_t hardware_key_code, long long input_ms)
{
    struct wpe_input_keyboard_event event;
    long long dispatch_ms;

    if (!g_wpe_view_backend ||
            !g_wpe_view_backend_dispatch_keyboard_event_fn) {
        return false;
    }
    dispatch_ms = now_ms();
    if (input_ms <= 0 || input_ms > dispatch_ms)
        input_ms = dispatch_ms;
    memset(&event, 0, sizeof(event));
    event.time = (uint32_t)(input_ms & 0xffffffffu);
    event.key_code = key_code;
    event.hardware_key_code = hardware_key_code;
    event.pressed = true;
    /*
     * K1 must describe the exact native event WebKit sees. Keep this full-slot
     * publication immediately adjacent to the real KeyDown dispatch; the
     * following KeyUp is intentionally not published. IME signals and the
     * JavaScript input bridge do not emit a WebKeyboardEvent, so publishing
     * K1 for those paths would risk attributing the slot to a later key.
     */
    browser_publish_e1_keyboard_input(input_ms, dispatch_ms,
            browser_e1_keyboard_kind(key_code));
    g_wpe_view_backend_dispatch_keyboard_event_fn(g_wpe_view_backend, &event);
    event.pressed = false;
    g_wpe_view_backend_dispatch_keyboard_event_fn(g_wpe_view_backend, &event);
    return true;
}

static void browser_delete_backward(int sym, int cap, long long input_ms)
{
    /* QNX reports Backspace as 0xF008, while libwpe expects the XKB keysym
     * 0xFF08. b107 forwarded the QNX value unchanged and b108/b109 then tried
     * a DOM fallback which cannot own Naver Cafe's cross-origin editor model.
     * Send one normalized native key so WebKit performs the edit in the
     * actually focused frame. Active Hangul preedit is consumed earlier. */
    if (browser_dispatch_web_key(WPE_KEYSYM_BACKSPACE, 0, input_ms)) {
        if (g_app_diagnostics_enabled) {
            app_log("GATE9_BACKSPACE_SINGLE method=wpe-keysym key=0x%X raw_sym=%d raw_cap=%d rich=%d native_ime=%d",
                    WPE_KEYSYM_BACKSPACE, sym, cap,
                    g_state.browser_editor_rich ? 1 : 0,
                    g_native_input_context_focused ? 1 : 0);
        }
        return;
    }
    browser_input_bridge_send("delete", NULL, 0, "backspace-no-wpe-backend");
    if (g_app_diagnostics_enabled) {
        app_log("GATE9_BACKSPACE_SINGLE method=all-frame-dom-fallback raw_sym=%d raw_cap=%d",
                sym, cap);
    }
}

static void browser_handle_keyboard(app_state_t *state, int flags, int sym, int cap,
        int alternate_sym, int modifiers, long long input_ms)
{
    char ch;
    char dom_ch;
    char sticky_alt_ch = '\0';
    size_t length;
    bool sticky_shift;
    bool sticky_alt;
    int effective_sym = sym;
    int effective_modifiers = modifiers;

    if (browser_handle_sticky_modifier(flags, sym, cap))
        return;

    if ((flags & SCREEN_FLAG_KEY_DOWN) == 0) {
        return;
    }
    if ((flags & SCREEN_FLAG_KEY_REPEAT) != 0 && !is_backspace_key(sym, cap)) {
        return;
    }

    sticky_shift = g_keyboard_shift_active;
    sticky_alt = g_keyboard_alt_active;
    if (sticky_shift)
        effective_modifiers |= KEYMOD_SHIFT;
    if (sticky_alt) {
        effective_modifiers |= KEYMOD_ALT;
        sticky_alt_ch = browser_sticky_alt_char(cap);
        if (sticky_alt_ch)
            effective_sym = (unsigned char)sticky_alt_ch;
    } else if (sticky_shift && effective_sym >= 'a' && effective_sym <= 'z') {
        effective_sym = effective_sym - 'a' + 'A';
    }
    browser_consume_sticky_modifiers(sym, cap);

    if (!state->url_editing && !state->browser_home_search_editing &&
            !state->browser_engine_parked) {
        long long interaction_now = now_ms();
        state->browser_governor_interaction_grace_until_ms =
            interaction_now + BROWSER_GOV_INTERACTION_GRACE_MS;
        if (state->browser_editor_active || g_native_input_context_focused) {
            state->browser_editor_last_activity_ms = interaction_now;
        }
        browser_governor_resume_page(state, "keyboard");
    }

    ch = printable_dom_key_char(effective_sym, cap, alternate_sym);
    dom_ch = ch;
    if (g_app_diagnostics_enabled) {
        app_log("keyboard event keys=%d flags=0x%x mod=0x%x sticky_shift=%d sticky_alt=%d editing=%d home_search=%d ime=%s",
                state->keys, flags,
                effective_modifiers,
                sticky_shift ? 1 : 0, sticky_alt ? 1 : 0,
                state->url_editing ? 1 : 0,
                state->browser_home_search_editing ? 1 : 0,
                hangul_enabled() ? "han" : "A");
    }

    /* b106: the parked-state status explicitly offered the physical R key,
     * but the generic parked check below discarded it before browser_reload()
     * could ever run. Handle the recovery key first; normal page shortcuts
     * remain disabled so typing an r into web content is unaffected. */
    if (state->browser_engine_parked && !state->url_editing &&
            (sym == 'r' || sym == 'R' || cap == 'r' || cap == 'R')) {
        app_log("GATE9_ENGINE_RESTART_KEY sym=%d cap=%d", sym, cap);
        browser_reload(state);
        return;
    }

    if (g_hangul_input_feature_enabled && is_space_key(sym, cap) &&
            (effective_modifiers & KEYMOD_SHIFT)) {
        browser_flush_hangul("ime-toggle");
        hangul_toggle();
        g_native_overlay_dirty = true;
        app_log("GATE9_HANGUL_TOGGLE mode=%s trigger=Shift+Space",
                hangul_enabled() ? "han" : "A");
        return;
    }

    if (state->url_editing) {
        if (is_enter_key(sym, cap)) {
            if (!state->browser_url[0]) {
                set_browser_status(state, "Enter a web address");
                app_log("GATE9_NATIVE_URL_EDIT action=submit-empty length=0 cursor=0");
                return;
            }
            state->url_editing = false;
            state->browser_url_select_all = false;
            state->browser_url_cursor = strlen(state->browser_url);
            app_log("GATE9_NATIVE_URL_EDIT action=submit length=%u cursor=%u",
                    (unsigned int)strlen(state->browser_url),
                    (unsigned int)state->browser_url_cursor);
            browser_load_url(state, state->browser_url);
            return;
        }
        if (is_escape_key(sym, cap)) {
            state->url_editing = false;
            state->browser_url_select_all = false;
            snprintf(state->browser_url, sizeof(state->browser_url), "%s",
                    state->browser_committed_url[0] ? state->browser_committed_url : BROWSER_DEFAULT_URL);
            state->browser_url_cursor = strlen(state->browser_url);
            set_browser_status(state, "URL edit canceled");
            return;
        }
        if (sym == KEYCODE_LEFT || cap == KEYCODE_LEFT) {
            if (state->browser_url_select_all) {
                state->browser_url_select_all = false;
                state->browser_url_cursor = 0;
            } else if (state->browser_url_cursor > 0) {
                state->browser_url_cursor--;
            }
            set_browser_status(state, "Editing URL");
            return;
        }
        if (sym == KEYCODE_RIGHT || cap == KEYCODE_RIGHT) {
            length = strlen(state->browser_url);
            if (state->browser_url_select_all) {
                state->browser_url_select_all = false;
                state->browser_url_cursor = length;
            } else if (state->browser_url_cursor < length) {
                state->browser_url_cursor++;
            }
            set_browser_status(state, "Editing URL");
            return;
        }
        if (is_backspace_key(sym, cap)) {
            if (state->browser_url_select_all) {
                state->browser_url[0] = '\0';
                state->browser_url_select_all = false;
                state->browser_url_cursor = 0;
            } else {
                length = strlen(state->browser_url);
                if (state->browser_url_cursor > length)
                    state->browser_url_cursor = length;
                if (state->browser_url_cursor > 0) {
                    memmove(state->browser_url + state->browser_url_cursor - 1,
                            state->browser_url + state->browser_url_cursor,
                            length - state->browser_url_cursor + 1);
                    state->browser_url_cursor--;
                }
            }
            app_log("GATE9_NATIVE_URL_EDIT action=backspace length=%u cursor=%u select_all=%d",
                    (unsigned int)strlen(state->browser_url),
                    (unsigned int)state->browser_url_cursor,
                    state->browser_url_select_all ? 1 : 0);
            set_browser_status(state, "Editing URL");
            return;
        }
        if (ch) {
            if (state->browser_url_select_all) {
                state->browser_url[0] = '\0';
                state->browser_url_select_all = false;
                state->browser_url_cursor = 0;
            }
            length = strlen(state->browser_url);
            if (state->browser_url_cursor > length)
                state->browser_url_cursor = length;
            if (length + 1 < sizeof(state->browser_url)) {
                memmove(state->browser_url + state->browser_url_cursor + 1,
                        state->browser_url + state->browser_url_cursor,
                        length - state->browser_url_cursor + 1);
                state->browser_url[state->browser_url_cursor++] = ch;
            }
            app_log("GATE9_NATIVE_URL_EDIT action=insert length=%u cursor=%u",
                    (unsigned int)strlen(state->browser_url),
                    (unsigned int)state->browser_url_cursor);
            set_browser_status(state, "Editing URL");
            return;
        }
        return;
    }

    if (state->browser_home_visible && state->browser_home_search_editing) {
        if (is_enter_key(sym, cap)) {
            char search_url[BROWSER_URL_LEN];
            if (!state->browser_home_query[0]) {
                set_browser_status(state, "Enter a search term");
                return;
            }
            browser_build_google_search_url(state->browser_home_query,
                    search_url, sizeof(search_url));
            state->browser_home_search_editing = false;
            app_log("GATE9_NATIVE_HOME action=search-submit length=%u provider=google",
                    (unsigned int)strlen(state->browser_home_query));
            browser_load_url(state, search_url);
            return;
        }
        if (is_escape_key(sym, cap)) {
            state->browser_home_search_editing = false;
            set_browser_status(state, "Home search canceled");
            return;
        }
        if (is_backspace_key(sym, cap)) {
            length = strlen(state->browser_home_query);
            if (state->browser_home_query_cursor > length)
                state->browser_home_query_cursor = length;
            if (state->browser_home_query_cursor > 0) {
                memmove(state->browser_home_query +
                            state->browser_home_query_cursor - 1,
                        state->browser_home_query +
                            state->browser_home_query_cursor,
                        length - state->browser_home_query_cursor + 1);
                state->browser_home_query_cursor--;
            }
            g_native_overlay_dirty = true;
            return;
        }
        if (ch) {
            length = strlen(state->browser_home_query);
            if (state->browser_home_query_cursor > length)
                state->browser_home_query_cursor = length;
            if (length + 1 < sizeof(state->browser_home_query)) {
                memmove(state->browser_home_query +
                            state->browser_home_query_cursor + 1,
                        state->browser_home_query +
                            state->browser_home_query_cursor,
                        length - state->browser_home_query_cursor + 1);
                state->browser_home_query[
                    state->browser_home_query_cursor++] = ch;
            }
            g_native_overlay_dirty = true;
            return;
        }
        return;
    }

    if (state->browser_engine_parked) {
        app_log("GATE9_KEY_TO_WEB_SKIP reason=engine-parked sym=%d cap=%d",
                sym, cap);
        return;
    }

    /* Physical browser shortcuts are active only when neither WebKit nor the
     * native URL bar owns text input. This restores the visible B/F/R contract
     * without bringing back b61's destructive shortcuts while typing. */
    if (!state->browser_editor_active && !g_native_input_context_focused && ch) {
        switch (tolower((unsigned char)ch)) {
        case 'b':
            app_log("GATE9_NAV_SHORTCUT key=B action=back");
            browser_go_back(state);
            return;
        case 'f':
            app_log("GATE9_NAV_SHORTCUT key=F action=forward");
            browser_go_forward(state);
            return;
        case 'r':
            app_log("GATE9_NAV_SHORTCUT key=R action=reload");
            browser_reload(state);
            return;
        default:
            break;
        }
    }

    if (g_hangul_input_feature_enabled && hangul_enabled()) {
        hangul_char_t output[4];
        int consumed = 0;
        int count = hangul_process_key(sym, effective_modifiers, output,
                (int)(sizeof(output) / sizeof(output[0])), &consumed);

        if (count > 0) {
            browser_deliver_composed_text("commit", output, count, "compose");
        }
        if (consumed) {
            browser_update_hangul_preedit("compose");
            if (g_app_diagnostics_enabled)
                app_log("GATE9_HANGUL_KEY consumed=1 sym=%d output=%d", sym, count);
            return;
        }
    }

    if (is_backspace_key(sym, cap)) {
        if (!state->browser_editor_active && !g_native_input_context_focused) {
            app_log("GATE9_NAV_SHORTCUT key=Backspace action=back");
            browser_go_back(state);
            return;
        }
        browser_delete_backward(sym, cap, input_ms);
        return;
    }

    if (is_enter_key(sym, cap)) {
        /* QNX's 0xF00D is not an XKB Return keysym. Normalize it so a
         * contenteditable inserts a paragraph while a normal form retains
         * its native submit behavior. */
        browser_flush_hangul("enter");
        if (browser_dispatch_web_key(WPE_KEYSYM_RETURN, 0, input_ms)) {
            if (g_app_diagnostics_enabled) {
                app_log("GATE9_ENTER_SINGLE method=wpe-keysym key=0x%X raw_sym=%d raw_cap=%d rich=%d native_ime=%d",
                        WPE_KEYSYM_RETURN, sym, cap,
                        state->browser_editor_rich ? 1 : 0,
                        g_native_input_context_focused ? 1 : 0);
            }
        } else {
            app_log("GATE9_ENTER_SINGLE method=unavailable raw_sym=%d raw_cap=%d",
                    sym, cap);
        }
        return;
    }

    if (state->browser_editor_rich && dom_ch &&
            browser_rich_ascii_uses_bridge(state)) {
        hangul_char_t text = (hangul_char_t)(unsigned char)dom_ch;
        browser_input_bridge_send("insert", &text, 1, "rich-editor-ascii-fallback");
        if (g_app_diagnostics_enabled)
            app_log("GATE9_KEY_TO_WEB method=all-frame-dom rich=1");
        return;
    }

    /* b61: physical keys are TEXT for the focused web page, not app
     * shortcuts. The old single-letter shortcuts ('f' go-forward, 'j'
     * mode-toggle, 'b' go-back) reloaded the page mid-session and crashed
     * the driver — that was the search-box-tap phone death. Forward every
     * key to WebKit and drop the destructive shortcuts entirely. */
    if (browser_dispatch_web_key((uint32_t)effective_sym, (uint32_t)cap,
                input_ms) &&
            g_app_diagnostics_enabled) {
        app_log("GATE9_KEY_TO_WEB method=wpe rich=%d",
                state->browser_editor_rich ? 1 : 0);
    }
}

static int clamp_int(int value, int minimum, int maximum)
{
    if (value < minimum) {
        return minimum;
    }
    if (value > maximum) {
        return maximum;
    }
    return value;
}

static bool browser_screen_to_view_local(const app_state_t *state,
        int screen_x, int screen_y, bool clamp_outside,
        int *local_x, int *local_y)
{
    int destination_x = 0;
    int destination_y;
    int destination_width;
    int destination_height;
    int relative_x;
    int relative_y;

    if (!state || state->browser_view_width <= 0 ||
            state->browser_view_height <= 0)
        return false;
    destination_y = state->browser_webview_destination_y;
    destination_width = state->screen_width > 0 ? state->screen_width :
        BROWSER_DEFAULT_VIEW_WIDTH;
    destination_height = state->browser_webview_destination_height > 0 ?
        state->browser_webview_destination_height :
        state->screen_height - destination_y;
    if (destination_width <= 0 || destination_height <= 0)
        return false;

    relative_x = screen_x - destination_x;
    relative_y = screen_y - destination_y;
    if (relative_x < 0 || relative_y < 0 ||
            relative_x >= destination_width ||
            relative_y >= destination_height) {
        if (!clamp_outside)
            return false;
        relative_x = clamp_int(relative_x, 0, destination_width - 1);
        relative_y = clamp_int(relative_y, 0, destination_height - 1);
    }
    if (local_x) {
        *local_x = clamp_int((int)((long long)relative_x *
                    state->browser_view_width / destination_width),
                0, state->browser_view_width - 1);
    }
    if (local_y) {
        *local_y = clamp_int((int)((long long)relative_y *
                    state->browser_view_height / destination_height),
                0, state->browser_view_height - 1);
    }
    return true;
}

static bool browser_screen_to_web_point(app_state_t *state, int screen_x,
        int screen_y, int *web_x, int *web_y)
{
    int local_x;
    int local_y;
    int source_x;
    int source_y;
    int source_width;
    int source_height;
    int mapped_x;
    int mapped_y;

    if (!state || !state->browser_ready || !g_wpe_view_backend) {
        return false;
    }
    if (!browser_screen_to_view_local(state, screen_x, screen_y,
                state->browser_touch_active || state->browser_pinch_active ||
                state->browser_trackpad_scroll_active,
                &local_x, &local_y)) {
        return false;
    }

    source_x = state->browser_screen_source_x;
    source_y = state->browser_screen_source_y;
    source_width = state->browser_screen_source_width > 0 ?
        state->browser_screen_source_width : state->browser_view_width;
    source_height = state->browser_screen_source_height > 0 ?
        state->browser_screen_source_height : state->browser_view_height;
    mapped_x = source_x + (int)((long long)local_x * source_width /
            state->browser_view_width);
    mapped_y = source_y + (int)((long long)local_y * source_height /
            state->browser_view_height);
    mapped_x = clamp_int(mapped_x, 0, state->browser_view_width - 1);
    mapped_y = clamp_int(mapped_y, 0, state->browser_view_height - 1);

    if (web_x) {
        *web_x = mapped_x;
    }
    if (web_y) {
        *web_y = mapped_y;
    }
    return true;
}

/* Tap classification uses physical Screen coordinates. The two-pixel slop
 * starts scroll promptly without recreating the old 20px dead zone. A
 * separate eight-pixel release tolerance preserves ordinary link taps when
 * a real finger emits a few motion samples before release. */
#define BROWSER_TOUCH_TAP_MAX_MS 700
#define BROWSER_TOUCH_CLICK_SLOP_PX 8
#define BROWSER_TRACKPAD_SETTLE_IDLE_DEFAULT_MS 120
#define BROWSER_TRACKPAD_CAPTURE_HORIZON_DEFAULT_MS 160
#define BROWSER_TRACKPAD_RESAMPLE_FRAME_MS 16
#define BROWSER_TRACKPAD_CATCHUP_MAX_STEPS 3
#define BROWSER_TRACKPAD_DECAY_DEFAULT 0.75
#define BROWSER_TRACKPAD_MAX_PX_PER_MS 3.5
#define BROWSER_TRACKPAD_RESIDUAL_LIMIT_PX 24
#define BROWSER_TRACKPAD_CHROME_THRESHOLD_PX 48
#define BROWSER_SCROLL_KINETIC_MAX_MS 1200
#define BROWSER_SCROLL_KINETIC_MIN_PX_PER_MS 0.15
#define BROWSER_SCROLL_KINETIC_STOP_PX_PER_MS 0.035
#define BROWSER_SCROLL_KINETIC_MAX_PX_PER_MS 2.5
#define BROWSER_PINCH_ZOOM_MIN_PCT 100
#define BROWSER_PINCH_ZOOM_MAX_PCT 300
#define BROWSER_PINCH_ZOOM_APPLY_MS 33

static int browser_scroll_direction(void)
{
    static int cached; /* 0 unknown, 1 natural, -1 inverted */
    char buffer[32];
    const char *source_path = NULL;

    if (cached) {
        return cached;
    }

    /* The QNX WPE 2D axis path follows content-drag direction: +1 matches
     * the user's finger. b86 incorrectly applied desktop wheel semantics. */
    cached = 1;
    if (read_config_text(LOG_DIR "/scroll-invert.txt", "data/scroll-invert.txt",
                buffer, sizeof(buffer), &source_path) &&
            browser_text_is_true(buffer)) {
        cached = -1;
    }
    app_log("GATE9_SCROLL_DIRECTION %s", cached == 1 ? "natural" : "inverted");
    return cached;
}

/* b55: finger deltas were amplified downstream (a light flick flew to the
 * bottom of the page). Scale axis deltas by scroll-scale.txt percent,
 * default 35%. */
static int browser_scroll_scale_percent(void)
{
    static int cached; /* 0 unknown */
    char buffer[32];
    const char *source_path = NULL;

    if (cached) {
        return cached;
    }

    cached = 100; /* b57: pixel-exact deltas — 100 = finger-1:1 */
    if (read_config_text(LOG_DIR "/scroll-scale.txt", "data/scroll-scale.txt",
                buffer, sizeof(buffer), &source_path)) {
        char *end = NULL;
        long parsed = strtol(buffer, &end, 10);
        if (end != buffer && parsed >= 5 && parsed <= 400) {
            cached = (int)parsed;
        }
    }
    app_log("GATE9_SCROLL_SCALE percent=%d", cached);
    return cached;
}

/* Mobile pages enlarged to 150% can expose a horizontally scrollable layout.
 * A nominally vertical finger swipe still carries tens of X pixels, and the
 * WPE 2D smooth-axis path accumulates them. On BB10 that leaves a persistent
 * empty tile column at the left edge. Default to dominant-axis gesture locking
 * so vertical page scrolls cannot drift sideways while clearly horizontal
 * carousels still work. touch-horizontal-scroll.txt=on restores unrestricted
 * 2D panning as an app-only rollback knob. */
static bool browser_touch_horizontal_scroll_enabled(void)
{
    static bool initialized;
    static bool enabled;
    char buffer[16];
    const char *source_path = NULL;

    if (initialized)
        return enabled;
    initialized = true;
    enabled = false;
    if (read_config_text(LOG_DIR "/touch-horizontal-scroll.txt",
                "data/touch-horizontal-scroll.txt", buffer, sizeof(buffer),
                &source_path))
        enabled = browser_text_is_true(buffer);
    app_log("GATE9_TOUCH_HORIZONTAL_SCROLL enabled=%d source=%s",
            enabled ? 1 : 0,
            source_path ? source_path : "default-vertical-lock");
    return enabled;
}

static bool browser_trackpad_scroll_enabled(void)
{
    static bool initialized;
    char buffer[16];
    const char *source_path = NULL;

    if (initialized)
        return g_trackpad_scroll_enabled;
    initialized = true;
    g_trackpad_scroll_enabled = true;
    if (read_config_text(LOG_DIR "/trackpad-scroll.txt",
                "data/trackpad-scroll.txt", buffer, sizeof(buffer),
                &source_path)) {
        g_trackpad_scroll_enabled = browser_text_is_true(buffer);
    }
    app_log("GATE9_TRACKPAD_SCROLL enabled=%d source=%s",
            g_trackpad_scroll_enabled ? 1 : 0,
            source_path ? source_path : "default-on");
    return g_trackpad_scroll_enabled;
}

static int browser_trackpad_scroll_scale_percent(void)
{
    static bool initialized;
    char buffer[32];
    const char *source_path = NULL;

    if (initialized)
        return g_trackpad_scroll_scale_pct;
    initialized = true;
    g_trackpad_scroll_scale_pct = 135;
    if (read_config_text(LOG_DIR "/trackpad-scroll-scale.txt",
                "data/trackpad-scroll-scale.txt", buffer, sizeof(buffer),
                &source_path)) {
        char *end = NULL;
        long parsed = strtol(buffer, &end, 10);
        if (end != buffer && parsed >= 25 && parsed <= 400)
            g_trackpad_scroll_scale_pct = (int)parsed;
    }
    app_log("GATE9_TRACKPAD_SCROLL_SCALE percent=%d source=%s",
            g_trackpad_scroll_scale_pct,
            source_path ? source_path : "default-135");
    return g_trackpad_scroll_scale_pct;
}

static int browser_trackpad_dispatch_interval_ms(void)
{
    static bool initialized;
    char buffer[24];
    const char *source_path = NULL;

    if (initialized)
        return g_trackpad_dispatch_ms;
    initialized = true;
    g_trackpad_dispatch_ms = 8;
    if (read_config_text(LOG_DIR "/trackpad-dispatch-ms.txt",
                "data/trackpad-dispatch-ms.txt", buffer, sizeof(buffer),
                &source_path)) {
        char *end = NULL;
        long parsed = strtol(buffer, &end, 10);
        if (end != buffer && *end == '\0' && parsed >= 4 && parsed <= 16)
            g_trackpad_dispatch_ms = (int)parsed;
    }
    app_log("GATE9_TRACKPAD_DISPATCH interval_ms=%d source=%s",
            g_trackpad_dispatch_ms,
            source_path ? source_path : "default-8");
    return g_trackpad_dispatch_ms;
}

static int browser_trackpad_kinetic_idle_ms(void)
{
    static bool initialized;
    char buffer[24];
    const char *source_path = NULL;

    if (initialized)
        return g_trackpad_kinetic_idle_ms;
    initialized = true;
    g_trackpad_kinetic_idle_ms = BROWSER_TRACKPAD_SETTLE_IDLE_DEFAULT_MS;
    if (read_config_text(LOG_DIR "/trackpad-kinetic-idle-ms.txt",
                "data/trackpad-kinetic-idle-ms.txt", buffer, sizeof(buffer),
                &source_path)) {
        char *end = NULL;
        long parsed = strtol(buffer, &end, 10);
        /* End inside WebCore's capture window. A later sparse Q20 packet
         * cleanly interrupts the native kinetic curve and begins a new phase,
         * which fills the hardware packet gap instead of swallowing it. */
        if (end != buffer && *end == '\0' && parsed >= 80 && parsed <= 600)
            g_trackpad_kinetic_idle_ms = (int)parsed;
    }
    app_log("GATE9_TRACKPAD_KINETIC group_idle_ms=%d engine=webcore-native elastic=off source=%s",
            g_trackpad_kinetic_idle_ms,
            source_path ? source_path : "default-120");
    return g_trackpad_kinetic_idle_ms;
}

static int browser_trackpad_capture_horizon_ms(void)
{
    static bool initialized;
    char buffer[24];
    const char *source_path = NULL;

    if (initialized)
        return g_trackpad_capture_horizon_ms;
    initialized = true;
    g_trackpad_capture_horizon_ms =
        BROWSER_TRACKPAD_CAPTURE_HORIZON_DEFAULT_MS;
    if (read_config_text(LOG_DIR "/trackpad-capture-horizon-ms.txt",
                "data/trackpad-capture-horizon-ms.txt", buffer,
                sizeof(buffer), &source_path)) {
        char *end = NULL;
        long parsed = strtol(buffer, &end, 10);
        if (end != buffer && *end == '\0' && parsed >= 64 && parsed <= 160)
            g_trackpad_capture_horizon_ms = (int)parsed;
    }
    app_log("GATE9_TRACKPAD_CAPTURE horizon_ms=%d source=%s",
            g_trackpad_capture_horizon_ms,
            source_path ? source_path : "default-160");
    return g_trackpad_capture_horizon_ms;
}

static double browser_trackpad_resample_decay(void)
{
    static bool initialized;
    static double decay = BROWSER_TRACKPAD_DECAY_DEFAULT;
    char buffer[32];
    const char *source_path = NULL;

    if (initialized)
        return decay;
    initialized = true;
    if (read_config_text(LOG_DIR "/trackpad-resample-decay.txt",
                "data/trackpad-resample-decay.txt", buffer, sizeof(buffer),
                &source_path)) {
        char *end = NULL;
        double parsed = strtod(buffer, &end);
        if (end != buffer && *end == '\0' && parsed >= 0.65 &&
                parsed <= 0.98)
            decay = parsed;
    }
    app_log("GATE9_TRACKPAD_RESAMPLE decay=%.3f impulse_fraction=%.3f frame_ms=%d source=%s",
            decay, 1.0 - decay, BROWSER_TRACKPAD_RESAMPLE_FRAME_MS,
            source_path ? source_path : "default-0.75");
    return decay;
}

static int browser_trackpad_joystick_direction(void)
{
    static bool initialized;
    static int direction = -1;
    char buffer[32];
    const char *source_path = NULL;

    if (initialized)
        return direction;
    initialized = true;
    if (read_config_text(LOG_DIR "/trackpad-scroll-direction.txt",
                "data/trackpad-scroll-direction.txt", buffer, sizeof(buffer),
                &source_path)) {
        if (strcasecmp(buffer, "raw") == 0 ||
                strcasecmp(buffer, "legacy") == 0 ||
                strcasecmp(buffer, "direct") == 0)
            direction = 1;
        else if (strcasecmp(buffer, "natural") == 0 ||
                strcasecmp(buffer, "reverse") == 0 ||
                strcasecmp(buffer, "inverted") == 0)
            direction = -1;
    }
    app_log("GATE9_TRACKPAD_DIRECTION mode=%s source=%s",
            direction < 0 ? "natural" : "raw",
            source_path ? source_path : "default-natural");
    return direction;
}

static bool browser_profile_switch_enabled(void)
{
    static bool initialized;
    static bool enabled;
    char buffer[16];
    const char *source_path = NULL;

    if (initialized)
        return enabled;
    initialized = true;
    enabled = false;
    if (read_config_text(LOG_DIR "/profile-switch.txt",
                "data/profile-switch.txt", buffer, sizeof(buffer),
                &source_path))
        enabled = browser_text_is_true(buffer);
    app_log("GATE9_PROFILE_SWITCH enabled=%d source=%s",
            enabled ? 1 : 0,
            source_path ? source_path : "default-native720-locked");
    return enabled;
}

static void browser_touch_highlight_clear(int delay_ms)
{
    char script[192];

    if (!g_touch_highlight_enabled || g_state.browser_load_in_progress ||
            !g_webkit_view ||
            !g_webkit_web_view_run_javascript_fn) {
        return;
    }
    snprintf(script, sizeof(script),
            "window.__bb10TouchFeedback&&window.__bb10TouchFeedback.clear(%d)",
            delay_ms > 0 ? delay_ms : 0);
    g_webkit_web_view_run_javascript_fn(g_webkit_view, script, NULL, NULL, NULL);
}

static void browser_touch_highlight_show(int web_x, int web_y)
{
    char script[224];
    int css_x;
    int css_y;

    if (!g_touch_highlight_enabled || g_state.browser_load_in_progress ||
            !g_webkit_view ||
            !g_webkit_web_view_run_javascript_fn) {
        return;
    }
    css_x = web_x * 100 / (g_browser_zoom_pct > 0 ? g_browser_zoom_pct : 100);
    css_y = web_y * 100 / (g_browser_zoom_pct > 0 ? g_browser_zoom_pct : 100);
    snprintf(script, sizeof(script),
            "window.__bb10TouchFeedback&&window.__bb10TouchFeedback.showAt(%d,%d)",
            css_x, css_y);
    g_webkit_web_view_run_javascript_fn(g_webkit_view, script, NULL, NULL, NULL);
}

static int browser_touch_slot_index(app_state_t *state, int touch_id)
{
    int i;
    int effective_id = touch_id >= 0 ? touch_id : 0;

    for (i = 0; i < 2; ++i) {
        if (state->browser_touch_slot_down[i] &&
                state->browser_touch_slot_id[i] == effective_id)
            return i;
    }
    return -1;
}

static int browser_touch_slot_count(app_state_t *state)
{
    return (state->browser_touch_slot_down[0] ? 1 : 0) +
        (state->browser_touch_slot_down[1] ? 1 : 0);
}

static int browser_touch_slot_claim(app_state_t *state, int touch_id, int x, int y)
{
    int i = browser_touch_slot_index(state, touch_id);
    int effective_id = touch_id >= 0 ? touch_id : 0;

    if (i < 0) {
        for (i = 0; i < 2; ++i) {
            if (!state->browser_touch_slot_down[i])
                break;
        }
        if (i >= 2)
            return -1;
        state->browser_touch_slot_down[i] = true;
        state->browser_touch_slot_id[i] = effective_id;
    }
    state->browser_touch_slot_x[i] = x;
    state->browser_touch_slot_y[i] = y;
    return i;
}

static void browser_touch_slot_release(app_state_t *state, int touch_id)
{
    int i = browser_touch_slot_index(state, touch_id);
    if (i >= 0)
        state->browser_touch_slot_down[i] = false;
}

static double browser_pinch_distance(app_state_t *state)
{
    double dx;
    double dy;

    if (!state->browser_touch_slot_down[0] || !state->browser_touch_slot_down[1])
        return 0.0;
    dx = (double)(state->browser_touch_slot_x[0] - state->browser_touch_slot_x[1]);
    dy = (double)(state->browser_touch_slot_y[0] - state->browser_touch_slot_y[1]);
    return sqrt(dx * dx + dy * dy);
}

static void browser_pinch_midpoint(app_state_t *state, int *screen_x, int *screen_y)
{
    if (screen_x)
        *screen_x = (state->browser_touch_slot_x[0] +
                state->browser_touch_slot_x[1]) / 2;
    if (screen_y)
        *screen_y = (state->browser_touch_slot_y[0] +
                state->browser_touch_slot_y[1]) / 2;
}

static bool browser_apply_screen_magnifier(app_state_t *state, int magnify_pct,
        int source_x, int source_y, const char *reason)
{
    int source_size[2];
    int source_position[2];
    int old_width;
    int applied = 0;
    int pruned = 0;
    int i;

    if (!state || state->browser_view_width <= 0 || state->browser_view_height <= 0)
        return false;

    magnify_pct = clamp_int(magnify_pct, BROWSER_PINCH_ZOOM_MIN_PCT,
            BROWSER_PINCH_ZOOM_MAX_PCT);
    source_size[0] = clamp_int((state->browser_view_width * 100 + magnify_pct / 2) /
            magnify_pct, 1, state->browser_view_width);
    source_size[1] = clamp_int((state->browser_view_height * 100 + magnify_pct / 2) /
            magnify_pct, 1, state->browser_view_height);
    source_position[0] = clamp_int(source_x, 0,
            state->browser_view_width - source_size[0]);
    source_position[1] = clamp_int(source_y, 0,
            state->browser_view_height - source_size[1]);
    old_width = state->browser_screen_source_width > 0 ?
        state->browser_screen_source_width : state->browser_view_width;

    for (i = 0; i < state->browser_web_window_count; ++i) {
        screen_window_t window = state->browser_web_windows[i];
        int first_rc;
        int second_rc;

        if (!window)
            continue;
        errno = 0;
        if (source_size[0] < old_width) {
            first_rc = screen_set_window_property_iv(window,
                    SCREEN_PROPERTY_SOURCE_SIZE, source_size);
            second_rc = first_rc == 0 ? screen_set_window_property_iv(window,
                    SCREEN_PROPERTY_SOURCE_POSITION, source_position) : -1;
        } else {
            first_rc = screen_set_window_property_iv(window,
                    SCREEN_PROPERTY_SOURCE_POSITION, source_position);
            second_rc = first_rc == 0 ? screen_set_window_property_iv(window,
                    SCREEN_PROPERTY_SOURCE_SIZE, source_size) : -1;
        }
        if (first_rc == 0 && second_rc == 0) {
            applied++;
            state->browser_web_window_geometry_failures[i] = 0;
        } else {
            int saved_errno = errno;
            if (state->browser_web_window_geometry_failures[i] < 255)
                state->browser_web_window_geometry_failures[i]++;
            app_log("GATE9_SCREEN_MAGNIFIER_WINDOW_FAIL window=%p rc=%d/%d errno=%d reason=%s",
                    (void *)window, first_rc, second_rc, saved_errno,
                    reason ? reason : "unknown");
            if (saved_errno == ESRCH || saved_errno == ENOENT ||
                    state->browser_web_window_geometry_failures[i] >= 3) {
                state->browser_web_windows[i] = NULL;
                pruned++;
            }
        }
    }
    if (pruned > 0)
        browser_compact_web_windows(state);

    if (applied <= 0)
        return false;
    if (bbutil_screen_context() && screen_flush_context(bbutil_screen_context(), 0) != 0) {
        app_log("GATE9_SCREEN_MAGNIFIER_FLUSH_FAIL errno=%d reason=%s",
                errno, reason ? reason : "unknown");
    }
    state->browser_screen_magnify_pct = magnify_pct;
    state->browser_screen_source_x = source_position[0];
    state->browser_screen_source_y = source_position[1];
    state->browser_screen_source_width = source_size[0];
    state->browser_screen_source_height = source_size[1];
    state->browser_trackpad_fraction_y = 0.0;
    state->browser_trackpad_velocity_y = 0.0;
    state->browser_trackpad_last_step_ms = 0;
    state->browser_last_web_point_valid = false;
    return true;
}

static void browser_reset_screen_magnifier(app_state_t *state, const char *reason)
{
    if (!state)
        return;
    if (!browser_apply_screen_magnifier(state, 100, 0, 0, reason)) {
        state->browser_screen_magnify_pct = 100;
        state->browser_screen_source_x = 0;
        state->browser_screen_source_y = 0;
        state->browser_screen_source_width = state->browser_view_width;
        state->browser_screen_source_height = state->browser_view_height;
    }
}

static void browser_register_web_window(app_state_t *state, screen_window_t window)
{
    int size[2] = { 0, 0 };
    int buffer_size[2] = { 0, 0 };
    int source_size[2] = { 0, 0 };
    int position[2] = { 0, 0 };
    int size_rc;
    int buffer_rc;
    int source_rc;
    int position_rc;
    bool matches;
    bool chrome_matches;
    int i;

    if (!state || !window)
        return;
    size_rc = screen_get_window_property_iv(window, SCREEN_PROPERTY_SIZE, size);
    buffer_rc = screen_get_window_property_iv(window, SCREEN_PROPERTY_BUFFER_SIZE,
            buffer_size);
    source_rc = screen_get_window_property_iv(window, SCREEN_PROPERTY_SOURCE_SIZE,
            source_size);
    position_rc = screen_get_window_property_iv(window, SCREEN_PROPERTY_POSITION,
            position);
    matches = (size_rc == 0 && size[0] == state->browser_view_width &&
            size[1] == state->browser_view_height) ||
        (buffer_rc == 0 && buffer_size[0] == state->browser_view_width &&
         buffer_size[1] == state->browser_view_height);
    chrome_matches = g_chrome_view_active &&
        (((size_rc == 0 && size[0] == CHROME_VIEW_WIDTH &&
           size[1] == CHROME_VIEW_HEIGHT) ||
          (buffer_rc == 0 && buffer_size[0] == CHROME_VIEW_WIDTH &&
           buffer_size[1] == CHROME_VIEW_HEIGHT)));
    app_log("GATE9_FOREIGN_WINDOW_GEOMETRY window=%p match=%d chrome=%d pos=%d,%d size=%d,%d buffer=%d,%d source=%d,%d rc=%d/%d/%d/%d",
            (void *)window, matches ? 1 : 0, chrome_matches ? 1 : 0,
            position[0], position[1], size[0], size[1],
            buffer_size[0], buffer_size[1], source_size[0], source_size[1],
            position_rc, size_rc, buffer_rc, source_rc);
    if (chrome_matches) {
        g_chrome_screen_window = window;
        browser_restore_chrome_window("window-create");
        return;
    }
    if (!matches)
        return;
    for (i = 0; i < state->browser_web_window_count; ++i) {
        if (state->browser_web_windows[i] == window)
            return;
    }
    if (state->browser_web_window_count >= BROWSER_WEB_WINDOW_MAX) {
        memmove(&state->browser_web_windows[0], &state->browser_web_windows[1],
                sizeof(state->browser_web_windows[0]) * (BROWSER_WEB_WINDOW_MAX - 1));
        memmove(&state->browser_web_window_geometry_failures[0],
                &state->browser_web_window_geometry_failures[1],
                sizeof(state->browser_web_window_geometry_failures[0]) *
                (BROWSER_WEB_WINDOW_MAX - 1));
        state->browser_web_window_count = BROWSER_WEB_WINDOW_MAX - 1;
    }
    state->browser_web_windows[state->browser_web_window_count] = window;
    state->browser_web_window_geometry_failures[
        state->browser_web_window_count] = 0;
    state->browser_web_window_count++;
    if (state->browser_screen_magnify_pct <= 0) {
        state->browser_screen_magnify_pct = 100;
        state->browser_screen_source_width = state->browser_view_width;
        state->browser_screen_source_height = state->browser_view_height;
    } else if (state->browser_screen_magnify_pct > 100) {
        browser_apply_screen_magnifier(state, state->browser_screen_magnify_pct,
                state->browser_screen_source_x, state->browser_screen_source_y,
                "window-create");
    }
    browser_sync_webview_destination(state, true, "window-create");
}

static bool browser_handle_pinch(app_state_t *state, int screen_event_type,
        int screen_x, int screen_y, int touch_id)
{
    int slot;

    if (!state || !g_pinch_zoom_enabled || !g_webkit_view ||
            state->browser_web_window_count <= 0)
        return false;

    if (screen_event_type == SCREEN_EVENT_MTOUCH_TOUCH) {
        int ignored_x;
        int ignored_y;
        if (!browser_screen_to_web_point(state, screen_x, screen_y,
                    &ignored_x, &ignored_y))
            return false;
        slot = browser_touch_slot_claim(state, touch_id, screen_x, screen_y);
        if (slot < 0)
            return state->browser_pinch_active;
        if (browser_touch_slot_count(state) == 2 && !state->browser_pinch_active) {
            double distance = browser_pinch_distance(state);
            if (distance >= 20.0) {
                int midpoint_x;
                int midpoint_y;
                int anchor_x;
                int anchor_y;
                browser_pinch_midpoint(state, &midpoint_x, &midpoint_y);
                if (!browser_screen_to_web_point(state, midpoint_x, midpoint_y,
                            &anchor_x, &anchor_y))
                    return false;
                browser_end_input_streams(state, false, "pinch-start");
                state->browser_pinch_active = true;
                state->browser_pinch_block_until_release = true;
                state->browser_pinch_start_distance = distance;
                state->browser_pinch_start_magnify_pct =
                    state->browser_screen_magnify_pct > 0 ?
                    state->browser_screen_magnify_pct : 100;
                state->browser_pinch_anchor_buffer_x = anchor_x;
                state->browser_pinch_anchor_buffer_y = anchor_y;
                state->browser_pinch_last_apply_ms = 0;
                state->browser_touch_active = false;
                state->browser_touch_moved = true;
                browser_touch_highlight_clear(0);
                app_log("GATE9_PINCH_START mode=screen-compositor distance=%.1f page_zoom_pct=%d magnify_pct=%d anchor=%d,%d ids=%d,%d",
                        distance, g_browser_zoom_pct,
                        state->browser_pinch_start_magnify_pct, anchor_x, anchor_y,
                        state->browser_touch_slot_id[0], state->browser_touch_slot_id[1]);
                return true;
            }
        }
        return state->browser_pinch_active;
    }

    slot = browser_touch_slot_index(state, touch_id);
    if (slot >= 0) {
        state->browser_touch_slot_x[slot] = screen_x;
        state->browser_touch_slot_y[slot] = screen_y;
    }

    if (state->browser_pinch_active) {
        if (screen_event_type == SCREEN_EVENT_MTOUCH_MOVE &&
                browser_touch_slot_count(state) == 2) {
            double distance = browser_pinch_distance(state);
            long long now = now_ms();
            int magnify_pct;

            if (distance > 0.0 && state->browser_pinch_start_distance > 0.0 &&
                    (state->browser_pinch_last_apply_ms <= 0 ||
                     now - state->browser_pinch_last_apply_ms >= BROWSER_PINCH_ZOOM_APPLY_MS)) {
                int midpoint_x;
                int midpoint_y;
                int local_x;
                int local_y;
                int source_width;
                int source_height;
                int source_x;
                int source_y;
                magnify_pct = (int)((double)state->browser_pinch_start_magnify_pct *
                        distance / state->browser_pinch_start_distance + 0.5);
                magnify_pct = clamp_int(magnify_pct, BROWSER_PINCH_ZOOM_MIN_PCT,
                        BROWSER_PINCH_ZOOM_MAX_PCT);
                browser_pinch_midpoint(state, &midpoint_x, &midpoint_y);
                if (!browser_screen_to_view_local(state, midpoint_x,
                            midpoint_y, true, &local_x, &local_y)) {
                    local_x = state->browser_view_width / 2;
                    local_y = state->browser_view_height / 2;
                }
                source_width = clamp_int((state->browser_view_width * 100 +
                            magnify_pct / 2) / magnify_pct,
                        1, state->browser_view_width);
                source_height = clamp_int((state->browser_view_height * 100 +
                            magnify_pct / 2) / magnify_pct,
                        1, state->browser_view_height);
                source_x = (int)(state->browser_pinch_anchor_buffer_x -
                        (double)local_x * source_width / state->browser_view_width + 0.5);
                source_y = (int)(state->browser_pinch_anchor_buffer_y -
                        (double)local_y * source_height / state->browser_view_height + 0.5);
                browser_apply_screen_magnifier(state, magnify_pct,
                        source_x, source_y, "pinch");
                state->browser_pinch_last_apply_ms = now;
                state->browser_last_touch_ms = now;
                state->browser_governor_interaction_grace_until_ms =
                    now + BROWSER_GOV_INTERACTION_GRACE_MS;
            }
            return true;
        }
        if (screen_event_type == SCREEN_EVENT_MTOUCH_RELEASE) {
            browser_touch_slot_release(state, touch_id);
            state->browser_pinch_active = false;
            state->browser_touch_active = false;
            state->browser_touch_moved = false;
            if (browser_touch_slot_count(state) == 0)
                state->browser_pinch_block_until_release = false;
            app_log("GATE9_PINCH_END mode=screen-compositor page_zoom_pct=%d magnify_pct=%d source=%d,%d/%dx%d remaining=%d",
                    g_browser_zoom_pct, state->browser_screen_magnify_pct,
                    state->browser_screen_source_x, state->browser_screen_source_y,
                    state->browser_screen_source_width,
                    state->browser_screen_source_height,
                    browser_touch_slot_count(state));
            return true;
        }
        return true;
    }

    if (state->browser_pinch_block_until_release) {
        if (screen_event_type == SCREEN_EVENT_MTOUCH_RELEASE) {
            browser_touch_slot_release(state, touch_id);
            if (browser_touch_slot_count(state) == 0)
                state->browser_pinch_block_until_release = false;
        }
        return true;
    }

    if (screen_event_type == SCREEN_EVENT_MTOUCH_RELEASE)
        browser_touch_slot_release(state, touch_id);
    return false;
}

static void browser_dispatch_click_to_backend(void *backend,
        int web_x, int web_y, uint32_t event_time)
{
    struct wpe_input_pointer_event pointer_event;

    if (!backend || !g_wpe_view_backend_dispatch_pointer_event_fn)
        return;

    /* Move the pointer to the tap position first so hover/hit state matches. */
    memset(&pointer_event, 0, sizeof(pointer_event));
    pointer_event.type = WPE_INPUT_POINTER_EVENT_TYPE_MOTION;
    pointer_event.time = event_time;
    pointer_event.x = web_x;
    pointer_event.y = web_y;
    g_wpe_view_backend_dispatch_pointer_event_fn(backend, &pointer_event);

    pointer_event.type = WPE_INPUT_POINTER_EVENT_TYPE_BUTTON;
    pointer_event.button = 1;
    pointer_event.state = 1;
    pointer_event.modifiers = WPE_INPUT_POINTER_MODIFIER_BUTTON1;
    g_wpe_view_backend_dispatch_pointer_event_fn(backend, &pointer_event);

    pointer_event.state = 0;
    pointer_event.modifiers = 0;
    g_wpe_view_backend_dispatch_pointer_event_fn(backend, &pointer_event);
}

static void browser_dispatch_click(int web_x, int web_y, uint32_t event_time)
{
    browser_dispatch_click_to_backend(g_wpe_view_backend,
            web_x, web_y, event_time);
}

static bool browser_handle_chrome_touch(int screen_event_type,
        int screen_x, int screen_y, int touch_id, uint32_t event_time)
{
    int effective_touch_id = touch_id >= 0 ? touch_id : 0;

    if (!g_chrome_view_active || !g_chrome_view_ready ||
            !g_chrome_wpe_view_backend)
        return false;
    if (screen_event_type == SCREEN_EVENT_MTOUCH_TOUCH) {
        if (!g_chrome_toolbar_visible) {
            return false;
        }
        if (screen_y < 0 || screen_y >= CHROME_VIEW_HEIGHT) {
            browser_set_chrome_toolbar_visible(false, "content-touch");
            return false;
        }
        g_chrome_touch_captured = true;
        g_chrome_touch_moved = false;
        g_chrome_touch_opened_toolbar = false;
        g_chrome_touch_id = effective_touch_id;
        g_chrome_touch_start_x = screen_x;
        g_chrome_touch_start_y = screen_y;
        return true;
    }
    if (!g_chrome_touch_captured ||
            g_chrome_touch_id != effective_touch_id)
        return false;
    if (screen_event_type == SCREEN_EVENT_MTOUCH_MOVE) {
        int dx = screen_x - g_chrome_touch_start_x;
        int dy = screen_y - g_chrome_touch_start_y;
        if (dx * dx + dy * dy > 64)
            g_chrome_touch_moved = true;
        return true;
    }
    if (screen_event_type == SCREEN_EVENT_MTOUCH_RELEASE) {
        if (!g_chrome_touch_opened_toolbar && !g_chrome_touch_moved &&
                screen_y >= 0 &&
                screen_y < CHROME_VIEW_HEIGHT) {
            int chrome_x = screen_x;
            int chrome_y = screen_y;
            if (chrome_x < 0)
                chrome_x = 0;
            if (chrome_x >= CHROME_VIEW_WIDTH)
                chrome_x = CHROME_VIEW_WIDTH - 1;
            browser_dispatch_click_to_backend(g_chrome_wpe_view_backend,
                    chrome_x, chrome_y, event_time);
            app_log("GATE9_CHROME_TOUCH_CLICK point=%d,%d",
                    chrome_x, chrome_y);
        }
        g_chrome_touch_captured = false;
        g_chrome_touch_moved = false;
        g_chrome_touch_opened_toolbar = false;
        g_chrome_touch_id = -1;
        return true;
    }
    return false;
}

static bool browser_dispatch_wpe_touch(enum wpe_input_touch_event_type type,
        int touch_id, int web_x, int web_y, uint32_t event_time)
{
    struct wpe_input_touch_event_raw touchpoint;
    struct wpe_input_touch_event event;

    if (!g_wpe_view_backend || !g_wpe_view_backend_dispatch_touch_event_fn)
        return false;

    memset(&touchpoint, 0, sizeof(touchpoint));
    touchpoint.type = type;
    touchpoint.time = event_time;
    touchpoint.id = touch_id;
    touchpoint.x = web_x;
    touchpoint.y = web_y;

    memset(&event, 0, sizeof(event));
    event.touchpoints = &touchpoint;
    event.touchpoints_length = 1;
    event.type = type;
    event.id = touch_id;
    event.time = event_time;
    g_wpe_view_backend_dispatch_touch_event_fn(g_wpe_view_backend, &event);
    return true;
}

static bool browser_flush_pending_horizontal_touch(app_state_t *state,
        bool force)
{
    long long now;
    int web_x;
    int web_y;
    uint32_t event_time;

    if (!state || !state->browser_horizontal_touch_dispatched ||
            !state->browser_horizontal_motion_pending)
        return false;
    now = now_ms();
    if (!force && state->browser_horizontal_last_dispatch_ms > 0 &&
            now - state->browser_horizontal_last_dispatch_ms <
                g_touch_dispatch_ms)
        return false;

    web_x = state->browser_horizontal_pending_x;
    web_y = state->browser_horizontal_pending_y;
    event_time = state->browser_horizontal_pending_time;
    /* Consume before dispatch. WebKit callbacks are synchronous and may
     * start a navigation or background the app; re-entry must not send this
     * MOVE a second time. */
    state->browser_horizontal_motion_pending = false;
    state->browser_horizontal_pending_time = 0;
    state->browser_horizontal_last_dispatch_ms = now;
    state->browser_horizontal_moves_dispatched++;
    browser_mark_interaction_dispatch(state, now);
    browser_dispatch_wpe_touch(WPE_INPUT_TOUCH_EVENT_TYPE_MOTION,
            state->browser_horizontal_touch_id,
            web_x, web_y, event_time);
    browser_mark_interaction_dispatch_return(state, now_ms());
    return true;
}

static bool browser_end_raw_touch_sequence(app_state_t *state, int web_x,
        int web_y, uint32_t event_time)
{
    void *backend;
    unsigned int navigation_generation;
    int touch_id;
    int pending_x;
    int pending_y;
    uint32_t pending_time;
    bool had_pending;

    if (!state || !state->browser_horizontal_touch_dispatched)
        return false;
    backend = g_wpe_view_backend;
    navigation_generation = g_browser_navigation_generation;
    touch_id = state->browser_horizontal_touch_id;
    pending_x = state->browser_horizontal_pending_x;
    pending_y = state->browser_horizontal_pending_y;
    pending_time = state->browser_horizontal_pending_time;
    had_pending = state->browser_horizontal_motion_pending;
    /* Consume the complete sequence before either callback. A pending MOVE
     * can synchronously navigate, background, or kill the WebProcess; nested
     * cleanup must then see no raw owner and the outer call must not deliver
     * a second UP to a replacement page/backend. */
    state->browser_horizontal_touch_dispatched = false;
    state->browser_horizontal_motion_pending = false;
    state->browser_horizontal_pending_time = 0;
    if (had_pending) {
        state->browser_horizontal_last_dispatch_ms = now_ms();
        state->browser_horizontal_moves_dispatched++;
        browser_mark_interaction_dispatch(state,
                state->browser_horizontal_last_dispatch_ms);
        browser_dispatch_wpe_touch(WPE_INPUT_TOUCH_EVENT_TYPE_MOTION,
                touch_id, pending_x, pending_y,
                pending_time ? pending_time : event_time);
        browser_mark_interaction_dispatch_return(state, now_ms());
    }
    if (backend != g_wpe_view_backend ||
            navigation_generation != g_browser_navigation_generation ||
            !state->browser_navigator_active || state->browser_engine_parked ||
            state->browser_page_suspended)
        return true;
    browser_dispatch_wpe_touch(WPE_INPUT_TOUCH_EVENT_TYPE_UP, touch_id,
            web_x, web_y, event_time);
    return true;
}

static uint32_t browser_monotonic_axis_event_time(app_state_t *state,
        uint32_t requested_time)
{
    uint32_t effective_time;

    if (!state)
        return requested_time;
    effective_time = requested_time ? requested_time :
        (uint32_t)(now_ms() & 0xffffffffu);
    /* QNX Screen timestamps have millisecond resolution. Coalesced MOVE and
     * the zero-delta End can therefore carry the same value even though they
     * are distinct ordered events. WebCore V16 correctly rejects
     * non-monotonic kinetic history before velocity division, but clearing
     * the whole history here destroys a valid flick. Preserve wraparound and
     * advance only duplicate/backward values within the live axis stream. */
    if (state->browser_axis_last_event_time &&
            (int32_t)(effective_time -
                state->browser_axis_last_event_time) <= 0) {
        uint32_t requested = effective_time;
        effective_time = state->browser_axis_last_event_time + 1;
        app_log("GATE9_AXIS_TIMESTAMP_CLAMP requested=%u effective=%u policy=strict-monotonic-r1",
                requested, effective_time);
    }
    state->browser_axis_last_event_time = effective_time;
    return effective_time;
}

static bool browser_dispatch_scroll(app_state_t *state, int web_x, int web_y,
        int delta_x, int delta_y, uint32_t event_time)
{
    struct wpe_input_axis_2d_event axis_event;
    int direction = browser_scroll_direction();
    int scale = browser_scroll_scale_percent();
    double scaled_y = (double)(delta_y * scale) / 100.0;
    double scaled_x = (double)(delta_x * scale) / 100.0;

    if (!state || !g_wpe_view_backend ||
            !g_wpe_view_backend_dispatch_axis_event_fn ||
            (scaled_x == 0.0 && scaled_y == 0.0))
        return false;

    /* b57: 2D smooth axis event — deltas are PIXELS, so the page moves
     * exactly as far as the finger did (scroll-scale.txt=100 is 1:1). */
    memset(&axis_event, 0, sizeof(axis_event));
    axis_event.base.type = (enum wpe_input_axis_event_type)
            (WPE_INPUT_AXIS_EVENT_TYPE_MASK_2D | WPE_INPUT_AXIS_EVENT_TYPE_MOTION_SMOOTH);
    axis_event.base.time = browser_monotonic_axis_event_time(state,
            event_time);
    axis_event.base.x = web_x;
    axis_event.base.y = web_y;
    axis_event.x_axis = direction * scaled_x;
    axis_event.y_axis = direction * scaled_y;
    /* Latch before dispatch; native callbacks may synchronously terminate the
     * stream. Setting this afterwards could resurrect an already-ended phase. */
    state->browser_smooth_axis_sequence_active = true;
    g_wpe_view_backend_dispatch_axis_event_fn(g_wpe_view_backend, &axis_event.base);
    return true;
}

static void browser_dispatch_scroll_settle_tick(app_state_t *state)
{
    struct wpe_input_axis_2d_event axis_event;
    long long now;

    if (!state || !state->browser_smooth_axis_sequence_active)
        return;
    /* Consume before dispatch for exact-once End semantics, including the
     * local state when the backend has already disappeared. */
    state->browser_smooth_axis_sequence_active = false;
    if (!g_wpe_view_backend || !g_wpe_view_backend_dispatch_axis_event_fn)
        return;
    now = now_ms();
    memset(&axis_event, 0, sizeof(axis_event));
    axis_event.base.type = (enum wpe_input_axis_event_type)
        (WPE_INPUT_AXIS_EVENT_TYPE_MASK_2D | WPE_INPUT_AXIS_EVENT_TYPE_MOTION_SMOOTH);
    axis_event.base.time = browser_monotonic_axis_event_time(state,
            (uint32_t)(now & 0xffffffffu));
    axis_event.base.x = state->browser_scroll_dispatch_x;
    axis_event.base.y = state->browser_scroll_dispatch_y;
    g_wpe_view_backend_dispatch_axis_event_fn(g_wpe_view_backend, &axis_event.base);
}

static void browser_publish_scroll_state(long long motion_ms,
        long long settle_until_ms)
{
    char buffer[WPE_SCROLL_STATE_RECORD_SIZE];
    unsigned int publication;
    int length;

    g_state.browser_scroll_settle_until_ms = settle_until_ms;
    if (g_wpe_scroll_state_fd < 0)
        return;
    publication = ++g_wpe_scroll_state_publication;
    if (!publication) {
        publication = 1;
        g_wpe_scroll_state_publication = publication;
    }
    memset(buffer, 0, sizeof(buffer));
    length = snprintf(buffer, sizeof(buffer),
            "V9 %u %lld %lld %d %u %d %u %lld %lld %lld %d %d %u\n",
            publication, motion_ms, settle_until_ms,
            g_idle_prepaint_ready ? 1 : 0,
            g_browser_navigation_generation,
            g_loading_surface_ready ? 1 : 0,
            g_state.browser_interaction_sequence,
            g_state.browser_interaction_input_down_ms,
            g_state.browser_interaction_first_move_ms,
            g_state.browser_interaction_first_dispatch_ms,
            g_state.browser_interaction_kind,
            (int)g_state.browser_scroll_transport, publication);
    if (length <= 0 || length >= (int)sizeof(buffer))
        return;
    if (pwrite(g_wpe_scroll_state_fd, buffer, sizeof(buffer), 0) !=
            (ssize_t)sizeof(buffer)) {
        app_log("GATE9_SMOOTH_FIRST_STATE_WRITE_FAIL errno=%d %s",
                errno, strerror(errno));
        close(g_wpe_scroll_state_fd);
        g_wpe_scroll_state_fd = -1;
        g_smooth_first_enabled = false;
    }
}

static void browser_publish_scroll_motion(long long motion_ms)
{
    if (motion_ms > 0) {
        browser_publish_scroll_state(motion_ms,
                motion_ms + g_scroll_smooth_settle_ms);
        return;
    }
    browser_publish_scroll_state(0, 0);
}

/* Navigation/FCP callbacks also publish load-ready and surface-generation
 * metadata. They must not erase a direct/settling window merely because a
 * load transition happened between two finger moves. */
static void browser_publish_scroll_metadata(void)
{
    long long now = now_ms();
    bool active = g_state.browser_touch_active ||
        g_state.browser_trackpad_scroll_active ||
        g_state.browser_scroll_kinetic_active;
    long long settle_until_ms = g_state.browser_scroll_settle_until_ms;

    if (active) {
        long long active_settle_until_ms = now + g_scroll_smooth_settle_ms;
        if (settle_until_ms < active_settle_until_ms)
            settle_until_ms = active_settle_until_ms;
        browser_publish_scroll_state(now, settle_until_ms);
        return;
    }
    if (settle_until_ms > now) {
        browser_publish_scroll_state(0, settle_until_ms);
        return;
    }
    browser_publish_scroll_state(0, 0);
}

static void browser_publish_scroll_settle(void)
{
    long long now = now_ms();
    browser_publish_scroll_state(0,
            now + g_scroll_smooth_settle_ms);
    if (g_state.browser_interaction_metrics_active)
        g_state.browser_interaction_report_due_ms =
            now + g_scroll_smooth_settle_ms + 50;
}

static void browser_stop_kinetic_scroll(app_state_t *state, bool publish_idle)
{
    if (!state)
        return;
    state->browser_scroll_kinetic_active = false;
    state->browser_scroll_kinetic_x = 0.0;
    state->browser_scroll_kinetic_y = 0.0;
    state->browser_scroll_fraction_x = 0.0;
    state->browser_scroll_fraction_y = 0.0;
    if (publish_idle)
        browser_publish_scroll_motion(0);
}

static void browser_flush_pending_scroll(app_state_t *state, bool force)
{
    long long now;
    int delta_x;
    int delta_y;
    int dispatch_interval_ms;
    uint32_t event_time;

    if (!state || (!state->browser_scroll_pending_x &&
                !state->browser_scroll_pending_y))
        return;
    now = now_ms();
    dispatch_interval_ms = state->browser_trackpad_scroll_active ?
        browser_trackpad_dispatch_interval_ms() : g_touch_dispatch_ms;
    if (!force && state->browser_scroll_last_dispatch_ms > 0 &&
            now - state->browser_scroll_last_dispatch_ms <
                dispatch_interval_ms)
        return;

    delta_x = state->browser_scroll_pending_x;
    delta_y = state->browser_scroll_pending_y;
    event_time = state->browser_scroll_pending_time;
    state->browser_scroll_pending_x = 0;
    state->browser_scroll_pending_y = 0;
    state->browser_scroll_pending_time = 0;
    if (state->browser_scroll_transport !=
            BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS)
        return;
    state->browser_scroll_last_dispatch_ms = now;
    state->browser_interaction_present_expected = true;
    browser_mark_interaction_dispatch(state, now);
    /* Publish before dispatch: the axis event can wake the compositor
     * immediately, so its very first scene commit must already see the
     * direct-motion zero-upload budget. */
    browser_publish_scroll_motion(now);
    browser_dispatch_scroll(state, state->browser_scroll_dispatch_x,
            state->browser_scroll_dispatch_y, delta_x, delta_y,
            event_time ? event_time : (uint32_t)(now & 0xffffffffu));
    browser_mark_interaction_dispatch_return(state, now_ms());
}

static void browser_end_input_streams(app_state_t *state, bool settle,
        const char *reason)
{
    bool had_smooth_axis;
    bool had_raw_touch;
    uint32_t event_time;

    if (!state)
        return;
    if (state->browser_scroll_transport ==
            BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS)
        browser_flush_pending_scroll(state, true);
    /* Re-read ownership after dispatch. A synchronous navigation/background
     * callback may already have ended the stream; never resurrect its V9
     * transport or settling window from the pre-dispatch snapshot. */
    had_smooth_axis = state->browser_smooth_axis_sequence_active;
    had_raw_touch = state->browser_horizontal_touch_dispatched;
    if (had_raw_touch) {
        event_time = (uint32_t)(now_ms() & 0xffffffffu);
        browser_end_raw_touch_sequence(state,
                state->browser_touch_last_x,
                state->browser_touch_last_y, event_time);
    }

    if (had_smooth_axis) {
        if (settle) {
            state->browser_scroll_transport =
                BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS;
            browser_publish_scroll_settle();
            browser_dispatch_scroll_settle_tick(state);
        } else {
            state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
            browser_publish_scroll_motion(0);
            browser_dispatch_scroll_settle_tick(state);
        }
    } else if (had_raw_touch ||
            state->browser_scroll_transport != BROWSER_SCROLL_TRANSPORT_NONE ||
            state->browser_scroll_settle_until_ms > 0) {
        state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
        browser_publish_scroll_motion(0);
    }

    state->browser_scroll_pending_x = 0;
    state->browser_scroll_pending_y = 0;
    state->browser_scroll_pending_time = 0;
    state->browser_axis_last_event_time = 0;
    state->browser_horizontal_motion_pending = false;
    state->browser_horizontal_pending_time = 0;
    state->browser_horizontal_touch_dispatched = false;
    if (!settle) {
        state->browser_scroll_settle_until_ms = 0;
        state->browser_touch_active = false;
        state->browser_touch_moved = false;
        state->browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
        state->browser_touch_axis_samples = 0;
        state->browser_touch_chrome_direction_decided = false;
        state->browser_trackpad_scroll_active = false;
        state->browser_trackpad_chrome_direction = 0;
        state->browser_trackpad_chrome_accum_y = 0;
        state->browser_trackpad_fraction_y = 0.0;
        state->browser_trackpad_velocity_y = 0.0;
        state->browser_trackpad_last_step_ms = 0;
        browser_stop_kinetic_scroll(state, false);
    }
    if (had_smooth_axis || had_raw_touch) {
        app_log("GATE9_INPUT_STREAM_END reason=%s smooth=%d raw=%d settle=%d",
                reason ? reason : "unknown", had_smooth_axis ? 1 : 0,
                had_raw_touch ? 1 : 0, settle ? 1 : 0);
    }
}

static void browser_abandon_input_streams(app_state_t *state,
        const char *reason)
{
    bool had_input;

    if (!state)
        return;
    had_input = state->browser_smooth_axis_sequence_active ||
        state->browser_horizontal_touch_dispatched ||
        state->browser_scroll_pending_x || state->browser_scroll_pending_y ||
        state->browser_touch_active || state->browser_trackpad_scroll_active ||
        state->browser_scroll_kinetic_active;
    state->browser_smooth_axis_sequence_active = false;
    state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
    state->browser_scroll_pending_x = 0;
    state->browser_scroll_pending_y = 0;
    state->browser_scroll_pending_time = 0;
    state->browser_axis_last_event_time = 0;
    state->browser_horizontal_touch_dispatched = false;
    state->browser_horizontal_motion_pending = false;
    state->browser_horizontal_pending_time = 0;
    state->browser_horizontal_last_dispatch_ms = 0;
    state->browser_touch_active = false;
    state->browser_touch_moved = false;
    state->browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
    state->browser_touch_axis_samples = 0;
    state->browser_touch_chrome_direction_decided = false;
    state->browser_trackpad_scroll_active = false;
    state->browser_trackpad_chrome_direction = 0;
    state->browser_trackpad_chrome_accum_y = 0;
    state->browser_trackpad_fraction_y = 0.0;
    state->browser_trackpad_velocity_y = 0.0;
    state->browser_trackpad_last_step_ms = 0;
    state->browser_pinch_active = false;
    state->browser_pinch_block_until_release = false;
    state->browser_last_web_point_valid = false;
    memset(state->browser_touch_slot_down, 0,
            sizeof(state->browser_touch_slot_down));
    browser_stop_kinetic_scroll(state, false);
    browser_publish_scroll_motion(0);
    if (had_input)
        app_log("GATE9_INPUT_STREAM_ABANDON reason=%s",
                reason ? reason : "unknown");
}

static void browser_finish_scroll_settle_if_idle(app_state_t *state)
{
    long long now;

    if (!state || state->browser_scroll_transport !=
            BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS ||
            state->browser_smooth_axis_sequence_active ||
            state->browser_touch_active || state->browser_trackpad_scroll_active ||
            state->browser_scroll_kinetic_active)
        return;
    now = now_ms();
    if (state->browser_scroll_settle_until_ms <= 0 ||
            now < state->browser_scroll_settle_until_ms)
        return;
    state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
    browser_publish_scroll_motion(0);
}

static int browser_pending_input_wait_ms(const app_state_t *state,
        int maximum_wait_ms)
{
    long long now;
    long long due;
    long long remaining;
    int wait_ms;

    if (!state || maximum_wait_ms <= 0)
        return 0;
    if (g_glib_main_loop_backlog)
        return 0;
    now = now_ms();
    wait_ms = maximum_wait_ms;
    if (state->browser_trackpad_scroll_active) {
        due = state->browser_trackpad_last_step_ms > 0 ?
            state->browser_trackpad_last_step_ms +
                BROWSER_TRACKPAD_RESAMPLE_FRAME_MS : now;
        remaining = due - now;
        if (remaining <= 0)
            return 0;
        if (remaining < wait_ms)
            wait_ms = (int)remaining;
    }
    if (state->browser_scroll_pending_x || state->browser_scroll_pending_y) {
        int interval = state->browser_trackpad_scroll_active ?
            browser_trackpad_dispatch_interval_ms() : g_touch_dispatch_ms;
        due = state->browser_scroll_last_dispatch_ms > 0 ?
            state->browser_scroll_last_dispatch_ms + interval : now;
        remaining = due - now;
        if (remaining <= 0)
            return 0;
        if (remaining < wait_ms)
            wait_ms = (int)remaining;
    }
    if (state->browser_horizontal_touch_dispatched &&
            state->browser_horizontal_motion_pending) {
        due = state->browser_horizontal_last_dispatch_ms > 0 ?
            state->browser_horizontal_last_dispatch_ms +
                g_touch_dispatch_ms : now;
        remaining = due - now;
        if (remaining <= 0)
            return 0;
        if (remaining < wait_ms)
            wait_ms = (int)remaining;
    }
    return clamp_int(wait_ms, 0, maximum_wait_ms);
}

static void browser_start_kinetic_scroll(app_state_t *state)
{
    double speed;
    long long now;

    if (!state || !g_kinetic_scroll_enabled)
        return;
    now = now_ms();
    if (state->browser_scroll_velocity_sample_ms <= 0 ||
            now - state->browser_scroll_velocity_sample_ms > 80)
        return;
    speed = hypot(state->browser_scroll_velocity_x,
            state->browser_scroll_velocity_y);
    if (speed < BROWSER_SCROLL_KINETIC_MIN_PX_PER_MS)
        return;
    state->browser_scroll_kinetic_x = fmax(-BROWSER_SCROLL_KINETIC_MAX_PX_PER_MS,
            fmin(BROWSER_SCROLL_KINETIC_MAX_PX_PER_MS,
                state->browser_scroll_velocity_x));
    state->browser_scroll_kinetic_y = fmax(-BROWSER_SCROLL_KINETIC_MAX_PX_PER_MS,
            fmin(BROWSER_SCROLL_KINETIC_MAX_PX_PER_MS,
                state->browser_scroll_velocity_y));
    state->browser_scroll_fraction_x = 0.0;
    state->browser_scroll_fraction_y = 0.0;
    state->browser_scroll_kinetic_started_ms = now;
    state->browser_scroll_kinetic_last_ms = state->browser_scroll_kinetic_started_ms;
    state->browser_scroll_kinetic_active = true;
    app_log("GATE9_KINETIC_START velocity=%.3f,%.3f",
            state->browser_scroll_kinetic_x, state->browser_scroll_kinetic_y);
}

static void browser_step_kinetic_scroll(app_state_t *state)
{
    long long now;
    long long elapsed;
    double total_x;
    double total_y;
    double decay;
    int delta_x;
    int delta_y;

    if (!state || !state->browser_scroll_kinetic_active ||
            state->browser_touch_active || !g_wpe_view_backend)
        return;
    now = now_ms();
    elapsed = now - state->browser_scroll_kinetic_last_ms;
    if (elapsed < g_touch_dispatch_ms)
        return;
    if (elapsed > 64)
        elapsed = 64;
    if (now - state->browser_scroll_kinetic_started_ms >
            BROWSER_SCROLL_KINETIC_MAX_MS) {
        browser_stop_kinetic_scroll(state, false);
        browser_publish_scroll_settle();
        browser_dispatch_scroll_settle_tick(state);
        return;
    }

    total_x = state->browser_scroll_kinetic_x * elapsed +
        state->browser_scroll_fraction_x;
    total_y = state->browser_scroll_kinetic_y * elapsed +
        state->browser_scroll_fraction_y;
    delta_x = (int)total_x;
    delta_y = (int)total_y;
    state->browser_scroll_fraction_x = total_x - delta_x;
    state->browser_scroll_fraction_y = total_y - delta_y;
    state->browser_scroll_kinetic_last_ms = now;
    if (delta_x || delta_y) {
        browser_dispatch_scroll(state, state->browser_scroll_dispatch_x,
                state->browser_scroll_dispatch_y, delta_x, delta_y,
                (uint32_t)(now & 0xffffffffu));
        browser_publish_scroll_motion(now);
    }

    decay = pow(0.90, (double)elapsed / g_touch_dispatch_ms);
    state->browser_scroll_kinetic_x *= decay;
    state->browser_scroll_kinetic_y *= decay;
    if (hypot(state->browser_scroll_kinetic_x,
                state->browser_scroll_kinetic_y) <
            BROWSER_SCROLL_KINETIC_STOP_PX_PER_MS) {
        browser_stop_kinetic_scroll(state, false);
        browser_publish_scroll_settle();
        browser_dispatch_scroll_settle_tick(state);
        app_log("GATE9_KINETIC_END elapsed_ms=%lld",
                now - state->browser_scroll_kinetic_started_ms);
    }
}

static bool browser_dispatch_content_touch(app_state_t *state, int screen_event_type,
        int screen_x, int screen_y, int touch_id, long long handler_entry_ms)
{
    uint32_t event_time = (uint32_t)(handler_entry_ms & 0xffffffffu);
    int web_x = 0;
    int web_y = 0;
    int effective_touch_id = touch_id >= 0 ? touch_id : 0;

    if (state && state->browser_engine_parked) {
        if (screen_event_type == SCREEN_EVENT_MTOUCH_TOUCH) {
            app_log("GATE6_TOUCH_DISPATCH_SKIP reason=engine-parked screen=%d,%d",
                    screen_x, screen_y);
        }
        return false;
    }

    if (!state || !g_wpe_view_backend ||
            !g_wpe_view_backend_dispatch_pointer_event_fn ||
            !g_wpe_view_backend_dispatch_axis_event_fn) {
        app_log("GATE6_TOUCH_DISPATCH_SKIP reason=missing-backend type=%d backend=%p",
                screen_event_type, g_wpe_view_backend);
        return false;
    }

    if (screen_event_type == SCREEN_EVENT_MTOUCH_TOUCH)
        browser_reassert_foreground_activity_for_input(state, "touch");

    if (browser_handle_pinch(state, screen_event_type, screen_x, screen_y, touch_id))
        return true;

    if (screen_event_type == SCREEN_EVENT_MTOUCH_TOUCH) {
        /* A lifecycle-loss or an optical-trackpad burst may have left a live
         * precise-wheel phase. Close it before this new finger gesture so the
         * first resolved vertical delta becomes a real PhaseBegan. */
        browser_end_input_streams(state, false, "touch-down-replace");
        state->browser_trackpad_scroll_active = false;
        state->browser_trackpad_fraction_y = 0.0;
        state->browser_trackpad_velocity_y = 0.0;
        state->browser_trackpad_last_step_ms = 0;
        state->browser_trackpad_chrome_accum_y = 0;
        browser_stop_kinetic_scroll(state, false);
        if (!browser_screen_to_web_point(state, screen_x, screen_y, &web_x, &web_y)) {
            state->browser_touch_active = false;
            browser_publish_scroll_motion(0);
            app_log("GATE6_TOUCH_DISPATCH_SKIP reason=outside-web screen=%d,%d view=%dx%d toolbar=%d",
                    screen_x, screen_y,
                    state->browser_view_width,
                    state->browser_view_height,
                    browser_webview_inset());
            return false;
        }
        state->browser_touch_start_ms = handler_entry_ms > 0 ?
            handler_entry_ms : now_ms();
        browser_begin_interaction_metrics(state, 1,
                state->browser_touch_start_ms);
        state->browser_touch_active = true;
        state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
        /* Publish direct priority before IME flush, governor wake and pacing
         * I/O. A first MOVE must never wait behind work triggered by DOWN. */
        browser_publish_scroll_motion(state->browser_touch_start_ms);
        if (hangul_enabled() && hangul_has_preedit()) {
            /* Commit to the old focused editor before the tap moves focus. */
            browser_flush_hangul("touch-focus-change");
        }
        /* b95/b96: b94 could resume a low-memory page on touch-down and suspend
         * it again 2ms later, before release dispatched the actual click.
         * The 400MB guard remains active; the soft pause gets a
         * 15-second sliding grace period so navigation and editor focus can
         * complete before an idle low-memory page is hidden. */
        state->browser_governor_interaction_grace_until_ms =
            now_ms() + BROWSER_GOV_INTERACTION_GRACE_MS;
        browser_governor_resume_page(state, "touch");
        state->browser_last_touch_ms = now_ms();
        /* b117: publish the active interval immediately instead of waiting
         * for the next main-loop idle-pacing pass. This shortens first-touch
         * wake-up when the page was resting at 10fps or deep idle. */
        {
            int active_frame_ms = browser_active_frame_ms();
            if (state->browser_pacing_ms != active_frame_ms) {
                bool pacing_written = write_wpe_pacing_file(active_frame_ms, "touch");
                state->browser_pacing_ms = active_frame_ms;
                app_log("GATE9_PACING_WAKE min_frame_ms=%d transport=%s",
                        active_frame_ms,
                        pacing_written ? "ram" : "ram-failed-static");
            }
        }
        state->browser_touch_moved = false;
        state->browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
        state->browser_touch_axis_samples = 0;
        state->browser_horizontal_touch_dispatched = false;
        state->browser_horizontal_touch_id = effective_touch_id;
        state->browser_horizontal_motion_pending = false;
        state->browser_horizontal_pending_x = 0;
        state->browser_horizontal_pending_y = 0;
        state->browser_horizontal_pending_time = 0;
        state->browser_horizontal_last_dispatch_ms = 0;
        state->browser_horizontal_moves_dispatched = 0;
        state->browser_horizontal_moves_coalesced = 0;
        state->browser_touch_start_x = web_x;
        state->browser_touch_start_y = web_y;
        state->browser_touch_start_screen_x = screen_x;
        state->browser_touch_start_screen_y = screen_y;
        state->browser_touch_last_x = web_x;
        state->browser_touch_last_y = web_y;
        state->browser_scroll_pending_x = 0;
        state->browser_scroll_pending_y = 0;
        state->browser_scroll_pending_time = 0;
        state->browser_axis_last_event_time = 0;
        state->browser_scroll_dispatch_x = web_x;
        state->browser_scroll_dispatch_y = web_y;
        state->browser_scroll_last_dispatch_ms = 0;
        state->browser_scroll_velocity_x = 0.0;
        state->browser_scroll_velocity_y = 0.0;
        state->browser_scroll_velocity_sample_ms = state->browser_touch_start_ms;
        state->browser_last_web_x = web_x;
        state->browser_last_web_y = web_y;
        state->browser_last_web_point_valid = true;
        browser_touch_highlight_show(web_x, web_y);
        app_log("GATE9_TOUCH_DOWN web=%d,%d id=%d", web_x, web_y, effective_touch_id);
    } else if (screen_event_type == SCREEN_EVENT_MTOUCH_MOVE) {
        int delta_x;
        int delta_y;
        int total_x;
        int total_y;
        int absolute_x;
        int absolute_y;
        bool axis_just_decided = false;
        long long motion_ms;
        long long sample_ms;

        if (!state->browser_touch_active) {
            return false;
        }
        if (!browser_screen_to_web_point(state, screen_x, screen_y, &web_x, &web_y))
            return false;
        state->browser_last_web_x = web_x;
        state->browser_last_web_y = web_y;
        state->browser_last_web_point_valid = true;
        delta_x = web_x - state->browser_touch_last_x;
        delta_y = web_y - state->browser_touch_last_y;
        total_x = screen_x - state->browser_touch_start_screen_x;
        total_y = screen_y - state->browser_touch_start_screen_y;
        absolute_x = abs(total_x);
        absolute_y = abs(total_y);

        if (!state->browser_touch_moved) {
            if ((!total_x && !total_y) ||
                    total_x * total_x + total_y * total_y <
                    g_touch_tap_slop_px * g_touch_tap_slop_px) {
                state->browser_touch_last_x = web_x;
                state->browser_touch_last_y = web_y;
                state->browser_scroll_velocity_sample_ms = now_ms();
                return true; /* still a potential tap; ignore jitter */
            }
            state->browser_touch_moved = true;
            browser_mark_interaction_move(state, now_ms());
            browser_touch_highlight_clear(0);
            /* Experimental only: reserve the compositor for direct movement
             * as soon as the gesture is no longer a tap.  Direction and event
             * dispatch still wait for the existing axis lock, so horizontal
             * carousels keep their native TouchEvent path. */
            if (g_touch_early_scroll_priority && g_smooth_first_enabled)
                browser_publish_scroll_motion(now_ms());
        }

        if (!browser_touch_horizontal_scroll_enabled() &&
                state->browser_touch_axis == BROWSER_TOUCH_AXIS_UNDECIDED) {
            const char *decision = "dominant";

            /* R8 uses asymmetric hysteresis. Vertical navigation may lock at
             * 3px/1.25x, but a horizontal carousel needs 16px/1.5x. Device
             * evidence showed a long vertical drag starting at -7,+5 was
             * permanently misclassified as horizontal by the old symmetric
             * rule. Undecided motion is retained from touch-down, so the
             * stronger horizontal gate does not discard carousel distance. */
            state->browser_touch_axis_samples++;
            if (absolute_x < g_touch_axis_min_px &&
                    absolute_y < g_touch_axis_min_px) {
                state->browser_touch_last_x = web_x;
                state->browser_touch_last_y = web_y;
                return true;
            }

            /* Prefer the vertical browser axis immediately when it clearly
             * dominates. Horizontal ownership is intentionally later and
             * stricter because it switches to native TouchEvents for the
             * remainder of the gesture. At the distance cap, ambiguous
             * diagonals resolve vertically instead of translating the page. */
            if (absolute_y >= g_touch_axis_min_px &&
                    absolute_y * 4 >= absolute_x * 5)
                state->browser_touch_axis = BROWSER_TOUCH_AXIS_VERTICAL;
            else if (absolute_x >= g_touch_horizontal_axis_min_px &&
                    absolute_x * 2 >= absolute_y * 3)
                state->browser_touch_axis = BROWSER_TOUCH_AXIS_HORIZONTAL;
            else if (absolute_x >= g_touch_axis_decision_px ||
                    absolute_y >= g_touch_axis_decision_px) {
                decision = "distance-cap";
                state->browser_touch_axis =
                    absolute_x >= g_touch_horizontal_axis_min_px &&
                    absolute_x * 2 >= absolute_y * 3 ?
                        BROWSER_TOUCH_AXIS_HORIZONTAL :
                        BROWSER_TOUCH_AXIS_VERTICAL;
            } else {
                /* Preserve the full displacement from touch-down for the
                 * eventual chosen axis, but show no diagonal motion yet. */
                state->browser_touch_last_x = web_x;
                state->browser_touch_last_y = web_y;
                return true;
            }

            axis_just_decided = true;
            browser_mark_interaction_axis(state, now_ms());
            delta_x = web_x - state->browser_touch_start_x;
            delta_y = web_y - state->browser_touch_start_y;
            app_log("GATE9_TOUCH_AXIS_LOCK axis=%s decision=%s total=%d,%d threshold=%d vertical_ratio=5:4 horizontal_ratio=3:2 samples=%d min_px=%d horizontal_min_px=%d",
                    state->browser_touch_axis == BROWSER_TOUCH_AXIS_HORIZONTAL ?
                        "horizontal" : "vertical",
                    decision, total_x, total_y,
                    g_touch_axis_decision_px,
                    state->browser_touch_axis_samples,
                    g_touch_axis_min_px,
                    g_touch_horizontal_axis_min_px);
        }

        if (axis_just_decided &&
                state->browser_touch_axis == BROWSER_TOUCH_AXIS_VERTICAL &&
                !state->browser_touch_chrome_direction_decided) {
            state->browser_touch_chrome_direction_decided = true;
            if (total_y > 0) {
                browser_animate_small_top_tab(state, true,
                        "touch-scroll-toward-top");
            } else if (total_y < 0) {
                browser_animate_small_top_tab(state, false,
                        "touch-scroll-toward-bottom");
            }
        }

        /* Horizontal mobile carousels consume Touch Events, not wheel-axis
         * events. Once direction is unambiguous, replay the origin and then
         * continue this gesture through libwpe's native touch API. Vertical
         * scrolling stays on the proven smooth-axis path. */
        if (state->browser_touch_axis == BROWSER_TOUCH_AXIS_HORIZONTAL &&
                g_wpe_view_backend_dispatch_touch_event_fn) {
            if (!state->browser_horizontal_touch_dispatched) {
                state->browser_scroll_transport =
                    BROWSER_SCROLL_TRANSPORT_RAW_TOUCH;
                /* Cancel any old smooth-first deadline before handing the
                 * gesture to page JavaScript. Raw carousel TouchEvents must
                 * never inherit CPU-raster or upload suppression. */
                browser_publish_scroll_motion(0);
                state->browser_horizontal_touch_dispatched = true;
                if (!browser_dispatch_wpe_touch(WPE_INPUT_TOUCH_EVENT_TYPE_DOWN,
                        state->browser_horizontal_touch_id,
                        state->browser_touch_start_x,
                        state->browser_touch_start_y, event_time)) {
                    state->browser_horizontal_touch_dispatched = false;
                    state->browser_scroll_transport =
                        BROWSER_SCROLL_TRANSPORT_NONE;
                    browser_publish_scroll_motion(0);
                    return false;
                }
                /* DOWN may synchronously trigger lifecycle cleanup. Do not
                 * queue an orphan MOVE for a sequence that no longer owns
                 * the backend. */
                if (!state->browser_horizontal_touch_dispatched ||
                        !state->browser_touch_active ||
                        state->browser_scroll_transport !=
                            BROWSER_SCROLL_TRANSPORT_RAW_TOUCH)
                    return true;
                state->browser_scroll_pending_x = 0;
                state->browser_scroll_pending_y = 0;
                state->browser_scroll_pending_time = 0;
                app_log("GATE9_HORIZONTAL_TOUCH_BEGIN id=%d origin=%d,%d",
                        state->browser_horizontal_touch_id,
                        state->browser_touch_start_x,
                        state->browser_touch_start_y);
            }
            /* Naver's carousel runs this path on the WebProcess main thread.
             * Raw QNX MOVE can arrive much faster than one display frame and
             * used to queue every intermediate point. Retain only the newest
             * point and submit at most one TouchEvent per 16ms. */
            motion_ms = now_ms();
            state->browser_interaction_present_expected = false;
            state->browser_horizontal_pending_x = web_x;
            state->browser_horizontal_pending_y = web_y;
            state->browser_horizontal_pending_time = event_time;
            if (state->browser_horizontal_motion_pending)
                state->browser_horizontal_moves_coalesced++;
            state->browser_horizontal_motion_pending = true;
            browser_flush_pending_horizontal_touch(state, false);
            state->browser_touch_last_x = web_x;
            state->browser_touch_last_y = web_y;
            state->browser_scroll_dispatch_x = web_x;
            state->browser_scroll_dispatch_y = web_y;
            state->browser_scroll_velocity_x = 0.0;
            state->browser_scroll_velocity_y = 0.0;
            state->browser_scroll_velocity_sample_ms = now_ms();
            return true;
        }

        if (state->browser_touch_axis == BROWSER_TOUCH_AXIS_VERTICAL)
            delta_x = 0;
        else if (state->browser_touch_axis == BROWSER_TOUCH_AXIS_HORIZONTAL)
            delta_y = 0;

        motion_ms = now_ms();
        sample_ms = motion_ms - (axis_just_decided ?
                state->browser_touch_start_ms :
                state->browser_scroll_velocity_sample_ms);
        if (sample_ms > 0 && sample_ms <= 100) {
            double instant_x = (double)delta_x / sample_ms;
            double instant_y = (double)delta_y / sample_ms;
            state->browser_scroll_velocity_x =
                state->browser_scroll_velocity_x * 0.65 + instant_x * 0.35;
            state->browser_scroll_velocity_y =
                state->browser_scroll_velocity_y * 0.65 + instant_y * 0.35;
        } else if (sample_ms > 100) {
            state->browser_scroll_velocity_x = 0.0;
            state->browser_scroll_velocity_y = 0.0;
        }
        state->browser_scroll_velocity_sample_ms = motion_ms;
        state->browser_touch_last_x = web_x;
        state->browser_touch_last_y = web_y;
        state->browser_scroll_dispatch_x = web_x;
        state->browser_scroll_dispatch_y = web_y;
        state->browser_scroll_transport =
            BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS;
        state->browser_scroll_pending_x += delta_x;
        state->browser_scroll_pending_y += delta_y;
        state->browser_scroll_pending_time = event_time;
        /* Keep one WebKit path and publish at most one axis event per 16ms.
         * The compositor can move uploaded tiles while input floods are
         * coalesced into the most recent physical position. */
        browser_flush_pending_scroll(state, false);
    } else if (screen_event_type == SCREEN_EVENT_MTOUCH_RELEASE) {
        int release_total_x;
        int release_total_y;
        bool forgiving_tap;

        if (!state->browser_touch_active) {
            return false;
        }
        if (!browser_screen_to_web_point(state, screen_x, screen_y, &web_x, &web_y)) {
            web_x = state->browser_touch_last_x;
            web_y = state->browser_touch_last_y;
        }
        if (state->browser_horizontal_touch_dispatched) {
            browser_end_raw_touch_sequence(state, web_x, web_y, event_time);
            browser_touch_highlight_clear(0);
            state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
            browser_publish_scroll_motion(0);
            if (state->browser_interaction_metrics_active)
                state->browser_interaction_report_due_ms = now_ms() + 50;
            state->browser_touch_active = false;
            state->browser_touch_moved = false;
            state->browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
            state->browser_touch_axis_samples = 0;
            state->browser_touch_chrome_direction_decided = false;
            state->browser_scroll_pending_x = 0;
            state->browser_scroll_pending_y = 0;
            state->browser_scroll_pending_time = 0;
            state->browser_last_web_x = web_x;
            state->browser_last_web_y = web_y;
            app_log("GATE9_HORIZONTAL_TOUCH_END id=%d web=%d,%d moves_dispatched=%u moves_coalesced=%u interval_ms=%d",
                    state->browser_horizontal_touch_id, web_x, web_y,
                    state->browser_horizontal_moves_dispatched,
                    state->browser_horizontal_moves_coalesced,
                    g_touch_dispatch_ms);
            state->browser_horizontal_last_dispatch_ms = 0;
            state->browser_horizontal_pending_time = 0;
            state->browser_horizontal_moves_dispatched = 0;
            state->browser_horizontal_moves_coalesced = 0;
            return true;
        }
        release_total_x = screen_x - state->browser_touch_start_screen_x;
        release_total_y = screen_y - state->browser_touch_start_screen_y;
        forgiving_tap = state->browser_touch_moved &&
            now_ms() - state->browser_touch_start_ms <=
                BROWSER_TOUCH_TAP_MAX_MS &&
            release_total_x * release_total_x +
                release_total_y * release_total_y <=
                BROWSER_TOUCH_CLICK_SLOP_PX *
                BROWSER_TOUCH_CLICK_SLOP_PX;
        state->browser_scroll_dispatch_x = web_x;
        state->browser_scroll_dispatch_y = web_y;
        {
            bool touch_moved_before_flush = state->browser_touch_moved;
            unsigned int navigation_generation_before_flush =
                g_browser_navigation_generation;

            browser_flush_pending_scroll(state, true);
            if (navigation_generation_before_flush !=
                        g_browser_navigation_generation ||
                    !state->browser_touch_active ||
                    !state->browser_navigator_active ||
                    state->browser_engine_parked ||
                    state->browser_page_suspended) {
                browser_touch_highlight_clear(0);
                browser_abandon_input_streams(state,
                        "touch-release-reentered");
                return true;
            }
            state->browser_touch_moved = touch_moved_before_flush;
        }
        if (forgiving_tap && state->browser_touch_moved) {
            /* Preserve the 2px first-motion response while treating a short,
             * <=8px completed gesture as a tap. End the speculative smooth
             * sequence without kinetic continuation before dispatching the
             * link click. This is particularly important for dense Telegram
             * chat rows on the Q20's jittery capacitive panel. */
            browser_end_input_streams(state, false, "touch-tap-jitter");
        }
        if (!state->browser_touch_moved &&
                now_ms() - state->browser_touch_start_ms <= BROWSER_TOUCH_TAP_MAX_MS) {
            browser_dispatch_click(state->browser_touch_start_x,
                    state->browser_touch_start_y, event_time);
            app_log("GATE9_TOUCH_TAP_CLICK web=%d,%d forgiving=%d movement=%d,%d click_slop_px=%d",
                    state->browser_touch_start_x,
                    state->browser_touch_start_y,
                    forgiving_tap ? 1 : 0,
                    release_total_x, release_total_y,
                    BROWSER_TOUCH_CLICK_SLOP_PX);
        } else if (!state->browser_touch_moved) {
            browser_touch_highlight_clear(0);
            app_log("GATE9_TOUCH_LONG_IGNORED web=%d,%d held_ms=%lld",
                    state->browser_touch_start_x, state->browser_touch_start_y,
                    now_ms() - state->browser_touch_start_ms);
        } else {
            browser_touch_highlight_clear(0);
            app_log("GATE9_TOUCH_SCROLL_END web=%d,%d", web_x, web_y);
        }
        state->browser_touch_active = false;
        if (state->browser_touch_moved) {
            browser_start_kinetic_scroll(state);
            if (!state->browser_scroll_kinetic_active)
                browser_end_input_streams(state, true, "touch-release");
        } else {
            state->browser_scroll_transport = BROWSER_SCROLL_TRANSPORT_NONE;
            browser_publish_scroll_motion(0);
            if (state->browser_interaction_metrics_active)
                state->browser_interaction_report_due_ms = now_ms() + 50;
        }
        state->browser_touch_moved = false;
        state->browser_touch_axis = BROWSER_TOUCH_AXIS_UNDECIDED;
        state->browser_touch_axis_samples = 0;
        state->browser_touch_chrome_direction_decided = false;
        state->browser_horizontal_touch_dispatched = false;
        state->browser_horizontal_motion_pending = false;
        state->browser_horizontal_pending_time = 0;
    } else {
        return false;
    }

    state->browser_last_web_x = web_x;
    state->browser_last_web_y = web_y;
    return true;
}

static bool browser_handle_trackpad_scroll(app_state_t *state,
        const int displacement[2], int wheel, const int position[2],
        int position_rc, bool joystick_input, long long handler_entry_ms)
{
    long long motion_ms;
    int raw_y;
    int delta_y;
    int scale;
    int web_x;
    int web_y;
    double scaled_delta;
    double decay;
    double impulse;

    if (!state || !browser_trackpad_scroll_enabled() ||
            !state->browser_ready || state->browser_touch_active ||
            !g_wpe_view_backend || !g_wpe_view_backend_dispatch_axis_event_fn)
        return false;

    raw_y = displacement ? displacement[1] : 0;
    if (joystick_input)
        raw_y *= browser_trackpad_joystick_direction();
    if (wheel)
        raw_y += wheel * 48;
    if (!raw_y)
        return false;

    motion_ms = handler_entry_ms > 0 ? handler_entry_ms : now_ms();
    browser_reassert_foreground_activity_for_input(state, "trackpad");
    if (!state->browser_trackpad_scroll_active &&
            (state->browser_trackpad_last_motion_ms <= 0 ||
             motion_ms - state->browser_trackpad_last_motion_ms >=
                browser_trackpad_kinetic_idle_ms())) {
        state->browser_trackpad_fraction_y = 0.0;
        state->browser_trackpad_velocity_y = 0.0;
        state->browser_trackpad_last_step_ms = 0;
        state->browser_trackpad_chrome_accum_y = 0;
    }
    scale = browser_trackpad_scroll_scale_percent();
    scaled_delta = (double)raw_y * scale / 100.0;
    if (state->browser_webview_destination_height > 0) {
        int source_height = state->browser_screen_source_height > 0 ?
            state->browser_screen_source_height : state->browser_view_height;
        scaled_delta *= (double)source_height /
            state->browser_webview_destination_height;
    }
    if (scaled_delta > 240.0)
        scaled_delta = 240.0;
    else if (scaled_delta < -240.0)
        scaled_delta = -240.0;
    delta_y = (int)(scaled_delta > 0.0 ? scaled_delta + 0.5 :
        scaled_delta - 0.5);
    state->browser_trackpad_last_motion_ms = motion_ms;
    if (!delta_y && fabs(scaled_delta) < 0.01)
        return true;

    web_x = state->browser_last_web_x;
    web_y = state->browser_last_web_y;
    if (!joystick_input && position_rc == 0 && position &&
            browser_screen_to_web_point(state, position[0], position[1],
                &web_x, &web_y)) {
        state->browser_last_web_x = web_x;
        state->browser_last_web_y = web_y;
        state->browser_last_web_point_valid = true;
    } else {
        if (!state->browser_last_web_point_valid || web_x < 0 ||
                web_x >= state->browser_view_width || web_y < 0 ||
                web_y >= state->browser_view_height) {
            int source_width = state->browser_screen_source_width > 0 ?
                state->browser_screen_source_width : state->browser_view_width;
            int source_height = state->browser_screen_source_height > 0 ?
                state->browser_screen_source_height : state->browser_view_height;
            web_x = clamp_int(state->browser_screen_source_x + source_width / 2,
                    0, state->browser_view_width - 1);
            web_y = clamp_int(state->browser_screen_source_y + source_height / 2,
                    0, state->browser_view_height - 1);
        }
    }

    if (!state->browser_trackpad_scroll_active) {
        /* Do not publish a brief idle/settled state between the old kinetic
         * burst and the first trackpad axis event. That gap let held scene and
         * tile work run ahead of direct input on the WebProcess. */
        browser_stop_kinetic_scroll(state, false);
        browser_begin_interaction_metrics(state, 2, motion_ms);
        state->browser_scroll_transport =
            BROWSER_SCROLL_TRANSPORT_SMOOTH_AXIS;
        browser_publish_scroll_motion(motion_ms);
        state->browser_interaction_present_expected = true;
        browser_mark_interaction_move(state, motion_ms);
        browser_mark_interaction_axis(state, motion_ms);
        state->browser_scroll_pending_x = 0;
        state->browser_scroll_pending_y = 0;
        state->browser_scroll_pending_time = 0;
        state->browser_axis_last_event_time = 0;
        state->browser_scroll_last_dispatch_ms = 0;
        state->browser_trackpad_scroll_active = true;
        /* Admit the first resample in this same outer-loop pass. The old 8ms
         * head start still deferred a small Q20 packet for another BPS cycle. */
        state->browser_trackpad_last_step_ms = motion_ms -
            BROWSER_TRACKPAD_RESAMPLE_FRAME_MS;
        app_log("GATE9_TRACKPAD_SCROLL_START web=%d,%d scale=%d input=%s",
                web_x, web_y, scale, joystick_input ? "joystick" : "relative");
    }

    /* Optical-trackpad packets contain small sign reversals.  Accumulate a
     * deliberate 48px direction before moving browser chrome, otherwise one
     * physical stroke can retarget the address bar several times. */
    state->browser_trackpad_chrome_accum_y = clamp_int(
            state->browser_trackpad_chrome_accum_y + delta_y,
            -BROWSER_TRACKPAD_CHROME_THRESHOLD_PX * 4,
            BROWSER_TRACKPAD_CHROME_THRESHOLD_PX * 4);
    if (abs(state->browser_trackpad_chrome_accum_y) >=
            BROWSER_TRACKPAD_CHROME_THRESHOLD_PX) {
        int direction = state->browser_trackpad_chrome_accum_y > 0 ? 1 : -1;
        if (direction != state->browser_trackpad_chrome_direction ||
                (direction > 0 && state->browser_top_tab_target_px == 0) ||
                (direction < 0 && state->browser_top_tab_target_px > 0)) {
            state->browser_trackpad_chrome_direction = direction;
            browser_animate_small_top_tab(state, direction > 0,
                    direction > 0 ? "trackpad-scroll-toward-top" :
                    "trackpad-scroll-toward-bottom");
        }
        state->browser_trackpad_chrome_accum_y = 0;
    }

    state->browser_governor_interaction_grace_until_ms =
        motion_ms + BROWSER_GOV_INTERACTION_GRACE_MS;
    browser_governor_resume_page(state, "trackpad");
    state->browser_last_touch_ms = motion_ms;
    {
        int active_frame_ms = browser_active_frame_ms();
        if (state->browser_pacing_ms != active_frame_ms) {
            bool pacing_written = write_wpe_pacing_file(active_frame_ms,
                    "trackpad");
            state->browser_pacing_ms = active_frame_ms;
            app_log("GATE9_PACING_WAKE min_frame_ms=%d transport=%s input=trackpad",
                    active_frame_ms,
                    pacing_written ? "ram" : "ram-failed-static");
        }
    }

    state->browser_scroll_dispatch_x = web_x;
    state->browser_scroll_dispatch_y = web_y;
    /* Convert each sparse joystick packet to a velocity impulse.  The main
     * loop resamples that velocity at display cadence and decays it between
     * packets, so rendering stalls cannot turn several packets into one
     * giant jump and a quick stroke keeps coasting naturally. */
    decay = browser_trackpad_resample_decay();
    /* Match the impulse to (1-decay), so an isolated packet keeps the same
     * total displacement while spreading it across more display frames. */
    impulse = scaled_delta * (1.0 - decay) /
        BROWSER_TRACKPAD_RESAMPLE_FRAME_MS;
    if (state->browser_trackpad_velocity_y * impulse < 0.0)
        state->browser_trackpad_velocity_y *= 0.35;
    state->browser_trackpad_velocity_y = fmax(-BROWSER_TRACKPAD_MAX_PX_PER_MS,
        fmin(BROWSER_TRACKPAD_MAX_PX_PER_MS,
            state->browser_trackpad_velocity_y + impulse));

    if (state->browser_trackpad_last_log_ms <= 0 ||
            motion_ms - state->browser_trackpad_last_log_ms >= 1000) {
        state->browser_trackpad_last_log_ms = motion_ms;
        app_log("GATE9_TRACKPAD_SCROLL motion raw_y=%d impulse_y=%d wheel=%d velocity=%.3f",
                raw_y, delta_y, wheel, state->browser_trackpad_velocity_y);
    }
    return true;
}

static void browser_step_trackpad_scroll(app_state_t *state)
{
    long long now;
    long long elapsed;
    long long idle_ms;
    long long timeline_floor_ms;
    long long dropped_ms = 0;
    double total_y;
    double decay;
    double handoff_velocity;
    double residual_y;
    long long handoff_sample_age_ms;
    int residual_delta_y;
    int delta_y;
    int catchup_steps = 0;

    if (!state || !state->browser_trackpad_scroll_active)
        return;
    now = now_ms();
    if (state->browser_trackpad_last_step_ms <= 0)
        state->browser_trackpad_last_step_ms = now -
            BROWSER_TRACKPAD_RESAMPLE_FRAME_MS;
    elapsed = now - state->browser_trackpad_last_step_ms;
    if (elapsed < BROWSER_TRACKPAD_RESAMPLE_FRAME_MS)
        return;
    /* R9 keeps sparse Q20 packet replay inside WebCore's 160ms kinetic
     * capture window. A loading stall still replays only that bounded recent
     * history as 16ms samples. At most three samples are emitted per outer
     * loop, so catch-up cannot monopolize BPS, GLib or compositor work. */
    timeline_floor_ms = now - browser_trackpad_capture_horizon_ms();
    if (state->browser_trackpad_last_step_ms < timeline_floor_ms) {
        dropped_ms = timeline_floor_ms - state->browser_trackpad_last_step_ms;
        state->browser_trackpad_last_step_ms = timeline_floor_ms;
    }
    decay = browser_trackpad_resample_decay();
    while (now - state->browser_trackpad_last_step_ms >=
                BROWSER_TRACKPAD_RESAMPLE_FRAME_MS &&
            catchup_steps < BROWSER_TRACKPAD_CATCHUP_MAX_STEPS) {
        state->browser_trackpad_last_step_ms +=
            BROWSER_TRACKPAD_RESAMPLE_FRAME_MS;
        total_y = state->browser_trackpad_velocity_y *
                BROWSER_TRACKPAD_RESAMPLE_FRAME_MS +
            state->browser_trackpad_fraction_y;
        delta_y = (int)total_y;
        state->browser_trackpad_fraction_y = total_y - delta_y;
        if (delta_y) {
            state->browser_scroll_pending_y += delta_y;
            state->browser_scroll_pending_time = (uint32_t)(
                    state->browser_trackpad_last_step_ms & 0xffffffffu);
            /* Each retained sample must reach WebCore with its own timestamp;
             * normal dispatch coalescing would merge all catch-up samples. */
            browser_flush_pending_scroll(state, true);
        }
        state->browser_trackpad_velocity_y *= decay;
        catchup_steps++;
    }
    if (dropped_ms > 0) {
        static long long last_catchup_log_ms;
        if (last_catchup_log_ms <= 0 || now - last_catchup_log_ms >= 1000) {
            last_catchup_log_ms = now;
            app_log("GATE9_TRACKPAD_CATCHUP dropped_ms=%lld steps=%d remaining_ms=%lld horizon_ms=%d",
                    dropped_ms, catchup_steps,
                    now - state->browser_trackpad_last_step_ms,
                    browser_trackpad_capture_horizon_ms());
        }
    }

    idle_ms = now - state->browser_trackpad_last_motion_ms;
    if (idle_ms < browser_trackpad_kinetic_idle_ms())
        return;

    /* Finish only after the retained timeline has reached the current frame.
     * A second outer-loop pass may be needed after a loading stall. */
    if (now - state->browser_trackpad_last_step_ms >=
            BROWSER_TRACKPAD_RESAMPLE_FRAME_MS)
        return;

    /* End promptly inside WebCore's capture window. Flush the finite
     * geometric tail as one bounded final sample so a faster 0.75 response
     * does not lose distance, while PhaseEnded still contains enough recent
     * history to start native inertia. A later sparse hardware packet simply
     * interrupts that curve and begins the next precise-axis phase. */
    handoff_velocity = state->browser_trackpad_velocity_y;
    handoff_sample_age_ms = state->browser_scroll_last_dispatch_ms > 0 ?
        now - state->browser_scroll_last_dispatch_ms : -1;
    residual_y = state->browser_trackpad_velocity_y *
        BROWSER_TRACKPAD_RESAMPLE_FRAME_MS / (1.0 - decay) +
        state->browser_trackpad_fraction_y;
    residual_delta_y = (int)(residual_y > 0.0 ?
        residual_y + 0.5 : residual_y - 0.5);
    residual_delta_y = clamp_int(residual_delta_y,
            -BROWSER_TRACKPAD_RESIDUAL_LIMIT_PX,
            BROWSER_TRACKPAD_RESIDUAL_LIMIT_PX);
    state->browser_scroll_pending_y += residual_delta_y;
    state->browser_scroll_pending_time =
        (uint32_t)(now & 0xffffffffu);
    browser_flush_pending_scroll(state, true);
    state->browser_trackpad_scroll_active = false;
    state->browser_trackpad_chrome_accum_y = 0;
    state->browser_trackpad_fraction_y = 0.0;
    state->browser_trackpad_velocity_y = 0.0;
    state->browser_trackpad_last_step_ms = 0;
    browser_end_input_streams(state, true, "trackpad-resample-end");
    app_log("GATE18_TRACKPAD_SCROLL_END idle_ms=%lld handoff_velocity=%.3f residual_y=%.3f residual_delta=%d sample_age_ms=%lld catchup_steps=%d resampler=group120-capture160-residual-r6",
            idle_ms, handoff_velocity, residual_y, residual_delta_y,
            handoff_sample_age_ms, catchup_steps);
}

static int browser_native_home_button_at(int x, int y)
{
    int slot;

    for (slot = 0; slot < NATIVE_HOME_BUTTON_COUNT; ++slot) {
        int column = slot & 1;
        int row = slot / 2;
        int button_x = column ? NATIVE_HOME_BUTTON_RIGHT_X :
            NATIVE_HOME_BUTTON_LEFT_X;
        int button_y = NATIVE_HOME_BUTTON_TOP + row *
            (NATIVE_HOME_BUTTON_HEIGHT + NATIVE_HOME_BUTTON_ROW_GAP);

        if (x >= button_x && x < button_x + NATIVE_HOME_BUTTON_WIDTH &&
                y >= button_y && y < button_y + NATIVE_HOME_BUTTON_HEIGHT)
            return slot;
    }
    return -1;
}

static bool browser_handle_native_home_touch(app_state_t *state, int type,
        int x, int y, int touch_id)
{
    int effective_touch_id = touch_id >= 0 ? touch_id : 0;
    int slot;

    if (!state || !state->browser_home_visible)
        return false;
    /* The startup splash intentionally has no controls. Consume the touch so
     * an uninitialised Site View never receives it. */
    if (!state->browser_ready)
        return true;
    if (type == SCREEN_EVENT_MTOUCH_MOVE) {
        if (state->browser_home_pressed_slot >= 0 &&
                state->browser_home_press_touch_id == effective_touch_id) {
            bool inside = browser_native_home_button_at(x, y) ==
                state->browser_home_pressed_slot;
            if (inside != state->browser_home_press_inside) {
                state->browser_home_press_inside = inside;
                g_native_overlay_dirty = true;
                present_native_overlay(state, false);
            }
        }
        return true;
    }
    if (type == SCREEN_EVENT_MTOUCH_RELEASE) {
        slot = state->browser_home_pressed_slot;
        if (slot >= 0 &&
                state->browser_home_press_touch_id == effective_touch_id) {
            bool activate = state->browser_home_press_inside &&
                browser_native_home_button_at(x, y) == slot;
            state->browser_home_pressed_slot = -1;
            state->browser_home_press_inside = false;
            state->browser_home_press_touch_id = -1;
            g_native_overlay_dirty = true;
            if (activate && g_native_home_sites[slot].url) {
                app_log("GATE9_NATIVE_HOME action=open slot=%d site=%s phase=release",
                        slot + 1, g_native_home_sites[slot].name);
                browser_load_url(state, g_native_home_sites[slot].url);
            } else if (activate) {
                app_log("GATE9_NATIVE_HOME action=inactive slot=%d navigation=0 phase=release",
                        slot + 1);
            } else {
                app_log("GATE9_NATIVE_HOME action=press-cancel slot=%d",
                        slot + 1);
            }
        }
        return true;
    }
    if (type != SCREEN_EVENT_MTOUCH_TOUCH)
        return true;

    state->browser_home_pressed_slot = -1;
    state->browser_home_press_inside = false;
    state->browser_home_press_touch_id = -1;
    if (x >= NATIVE_HOME_SEARCH_X &&
            x < NATIVE_HOME_SEARCH_X + NATIVE_HOME_SEARCH_WIDTH &&
            y >= NATIVE_HOME_SEARCH_TOP &&
            y < NATIVE_HOME_SEARCH_TOP + NATIVE_HOME_SEARCH_HEIGHT) {
        state->browser_home_search_editing = true;
        state->browser_home_query_cursor = strlen(state->browser_home_query);
        state->url_editing = false;
        browser_hide_top_tab(state, false, "home-search-focus");
        set_browser_status(state, "Editing home search");
        app_log("GATE9_NATIVE_HOME action=search-focus length=%u",
                (unsigned int)strlen(state->browser_home_query));
        return true;
    }
    slot = browser_native_home_button_at(x, y);
    if (slot >= 0) {
        state->browser_home_search_editing = false;
        state->browser_home_pressed_slot = slot;
        state->browser_home_press_inside = true;
        state->browser_home_press_touch_id = effective_touch_id;
        g_native_overlay_dirty = true;
        /* Paint the pressed frame before a very short tap can queue its
         * RELEASE in the same BPS batch. This is home-only, so it cannot add
         * work to WebKit scrolling or page input. */
        present_native_overlay(state, false);
        app_log("GATE9_NATIVE_HOME action=press slot=%d active=%d phase=down",
                slot + 1, g_native_home_sites[slot].url ? 1 : 0);
        return true;
    }
    if (state->browser_home_search_editing) {
        state->browser_home_search_editing = false;
        g_native_overlay_dirty = true;
    }
    return true;
}

static bool browser_handle_touch_command(app_state_t *state, int type, int x,
        int y, int touch_id)
{
    int top_height;

    if (type != SCREEN_EVENT_MTOUCH_TOUCH) {
        return false;
    }

    if (!state->browser_ready)
        return state->browser_home_visible;

    if (browser_native_chrome_available(state)) {
        if (state->browser_top_tab_visible) {
            top_height = state->url_editing ? BROWSER_URL_EDIT_HEIGHT :
                state->browser_top_tab_reveal_px;
            if (y < top_height) {
                browser_end_input_streams(state, false,
                        "native-chrome-touch");
                browser_stop_kinetic_scroll(state, false);
                if (state->url_editing) {
                    if (x >= BROWSER_CHROME_BACK_X &&
                            x < BROWSER_CHROME_BACK_X +
                                BROWSER_CHROME_BUTTON_WIDTH) {
                        app_log("GATE9_NATIVE_CHROME_COMMAND action=back point=%d,%d",
                                x, y);
                        browser_go_back(state);
                    } else if (x >= BROWSER_CHROME_RELOAD_X &&
                            x < BROWSER_CHROME_RELOAD_X +
                                BROWSER_CHROME_BUTTON_WIDTH) {
                        app_log("GATE9_NATIVE_CHROME_COMMAND action=reload point=%d,%d",
                                x, y);
                        browser_reload(state);
                    } else if (x >= BROWSER_CHROME_FORWARD_X &&
                            x < BROWSER_CHROME_FORWARD_X +
                                BROWSER_CHROME_BUTTON_WIDTH) {
                        app_log("GATE9_NATIVE_CHROME_COMMAND action=forward point=%d,%d",
                                x, y);
                        browser_go_forward(state);
                    } else if (x >= BROWSER_CHROME_URL_X &&
                            x < BROWSER_CHROME_URL_RIGHT) {
                        /* The first transition into the editor selects all,
                         * matching the old HTML input. A field tap must restore
                         * the previous native-editor behavior: collapse that
                         * selection at the URL end so Backspace removes exactly
                         * one character at a time. */
                        if (state->browser_url_select_all) {
                            state->browser_url_select_all = false;
                            state->browser_url_cursor = strlen(state->browser_url);
                        }
                        set_browser_status(state, "Editing URL");
                        app_log("GATE9_NATIVE_URL_EDIT action=field-tap length=%u cursor=%u select_all=%d",
                                (unsigned int)strlen(state->browser_url),
                                (unsigned int)state->browser_url_cursor,
                                state->browser_url_select_all ? 1 : 0);
                    }
                } else {
                    state->url_editing = true;
                    state->browser_home_search_editing = false;
                    /* Enter the large address editor with an ordinary caret,
                     * not a hidden select-all state. This keeps the white
                     * field visually neutral and makes the first Backspace
                     * remove one character, matching the requested editor
                     * behavior. */
                    state->browser_url_select_all = false;
                    if (state->browser_home_visible) {
                        state->browser_url[0] = '\0';
                    } else {
                        snprintf(state->browser_url, sizeof(state->browser_url), "%s",
                                state->browser_committed_url[0] ?
                                state->browser_committed_url : BROWSER_DEFAULT_URL);
                    }
                    state->browser_url_cursor = strlen(state->browser_url);
                    g_native_chrome_input_started_ms = now_ms();
                    set_browser_status(state, "Editing URL");
                    app_log("GATE9_TOP_TAB_EDIT_ENTER trigger=second-tap y=%d", y);
                }
                return true;
            }

            /* A page contact collapses the editor to the small address bar,
             * but does not hide that bar before the gesture direction is
             * known. The first decisive vertical MOVE owns show/hide. */
            if (state->url_editing)
                browser_collapse_large_to_small(state,
                        "content-touch-collapse");
            if (state->browser_home_visible)
                return browser_handle_native_home_touch(state, type, x, y,
                        touch_id);
            return false;
        }

        if (state->browser_home_visible)
            return browser_handle_native_home_touch(state, type, x, y,
                    touch_id);
        return false;
    }

    if (state->browser_home_visible)
        return browser_handle_native_home_touch(state, type, x, y,
                touch_id);

    if (y >= BROWSER_TOOLBAR_HEIGHT) {
        return false;
    }

    browser_end_input_streams(state, false, "legacy-toolbar-touch");
    browser_stop_kinetic_scroll(state, false);

    if (x < 72) {
        browser_go_back(state);
    } else if (x < 144) {
        browser_go_forward(state);
    } else if (x < 216) {
        browser_reload(state);
    } else if (x < 300) {
        if (browser_profile_switch_enabled()) {
            browser_apply_profile(state, (state->browser_profile + 1) % 3);
            set_browser_status(state, "Profile %d",
                    browser_profile_size(state->browser_profile));
        } else {
            set_browser_status(state, "Native 720 locked");
        }
    } else {
        state->url_editing = true;
        set_browser_status(state, "Editing URL");
    }

    app_log("GATE5_TOUCH_COMMAND x=%d y=%d profile=%d editing=%d",
            x, y, state->browser_profile, state->url_editing ? 1 : 0);
    return true;
}

static void handle_screen_event(bps_event_t *event, app_state_t *state)
{
    long long handler_entry_ms = now_ms();
    screen_event_t screen_event = screen_event_get_event(event);
    int type = 0;
    int position[2] = { 0, 0 };
    int displacement[2] = { 0, 0 };
    int displacement_rc = -1;
    int mouse_wheel = 0;
    int mouse_buttons = 0;
    int event_flags = 0;
    int event_device = 0;
    long long event_duration = 0;
    int touch_id = -1;
    int touch_type = -1;
    int pressure = -1;
    int position_rc = 0;
    int touch_id_rc = -1;
    int touch_type_rc = -1;
    int pressure_rc = -1;
    int key_flags = 0;
    int key_sym = 0;
    int key_cap = 0;
    int key_alternate_sym = 0;
    int key_modifiers = 0;
    bool touch_command_handled = false;
    bool native_touch_handled = false;
    const char *type_name = NULL;

    screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_TYPE, &type);
    position_rc = screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_POSITION, position);
    touch_id_rc = screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_TOUCH_ID, &touch_id);
    touch_type_rc = screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_TOUCH_TYPE, &touch_type);
    pressure_rc = screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_TOUCH_PRESSURE, &pressure);
    type_name = screen_event_type_name(type);

    snprintf(state->last_event, sizeof(state->last_event), "%s", type_name);

    switch (type) {
    case SCREEN_EVENT_MTOUCH_PRETOUCH:
        state->last_x = position[0];
        state->last_y = position[1];
        state->last_gl_y = state->screen_height - position[1];
        state->last_touch_id = touch_id;
        state->last_touch_type = touch_type;
        state->last_pressure = pressure;
        break;
    case SCREEN_EVENT_MTOUCH_TOUCH:
        browser_rearm_slack_captcha_probe_on_input(state, "touch");
        state->touches++;
        state->last_x = position[0];
        state->last_y = position[1];
        state->last_gl_y = state->screen_height - position[1];
        state->last_touch_id = touch_id;
        state->last_touch_type = touch_type;
        state->last_pressure = pressure;
        /* A native control owns one contact until its release. Ignore an
         * additional finger instead of replacing the capture and leaking the
         * original MOVE/RELEASE into the page behind the overlay. */
        if (state->browser_native_touch_captured)
            break;
        state->browser_native_touch_captured = false;
        state->browser_native_touch_id = -1;
        touch_command_handled = browser_handle_chrome_touch(type,
                position[0], position[1], touch_id,
                (uint32_t)(handler_entry_ms & 0xffffffffu));
        if (!touch_command_handled) {
            native_touch_handled = browser_handle_touch_command(state, type,
                    position[0], position[1], touch_id);
            touch_command_handled = native_touch_handled;
        }
        if (native_touch_handled) {
            state->browser_native_touch_captured = true;
            state->browser_native_touch_id = touch_id;
        }
        if (!touch_command_handled) {
            browser_dispatch_content_touch(state, type, position[0], position[1],
                    touch_id, handler_entry_ms);
        }
        break;
    case SCREEN_EVENT_MTOUCH_MOVE:
        state->moves++;
        state->last_x = position[0];
        state->last_y = position[1];
        state->last_gl_y = state->screen_height - position[1];
        state->last_touch_id = touch_id;
        state->last_touch_type = touch_type;
        state->last_pressure = pressure;
        if (state->browser_native_touch_captured) {
            if (state->browser_native_touch_id < 0 || touch_id < 0 ||
                    state->browser_native_touch_id == touch_id) {
                if (state->browser_home_visible &&
                        state->browser_home_pressed_slot >= 0) {
                    browser_handle_native_home_touch(state, type, position[0],
                            position[1], touch_id);
                }
            }
            break;
        }
        if (!browser_handle_chrome_touch(type, position[0], position[1],
                    touch_id, (uint32_t)(handler_entry_ms & 0xffffffffu))) {
            browser_dispatch_content_touch(state, type, position[0], position[1],
                    touch_id, handler_entry_ms);
        }
        break;
    case SCREEN_EVENT_MTOUCH_RELEASE:
        state->releases++;
        state->last_x = position[0];
        state->last_y = position[1];
        state->last_gl_y = state->screen_height - position[1];
        state->last_touch_id = touch_id;
        state->last_touch_type = touch_type;
        state->last_pressure = pressure;
        if (state->browser_native_touch_captured) {
            if (state->browser_native_touch_id < 0 || touch_id < 0 ||
                    state->browser_native_touch_id == touch_id) {
                if (state->browser_home_visible &&
                        state->browser_home_pressed_slot >= 0) {
                    browser_handle_native_home_touch(state, type, position[0],
                            position[1], touch_id);
                }
                state->browser_native_touch_captured = false;
                state->browser_native_touch_id = -1;
            }
            break;
        }
        if (!browser_handle_chrome_touch(type, position[0], position[1],
                    touch_id, (uint32_t)(handler_entry_ms & 0xffffffffu))) {
            browser_dispatch_content_touch(state, type, position[0], position[1],
                    touch_id, handler_entry_ms);
        }
        break;
    case SCREEN_EVENT_GESTURE:
        displacement_rc = screen_get_event_property_iv(screen_event,
                SCREEN_PROPERTY_DISPLACEMENT, displacement);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_FLAGS,
                &event_flags);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_DEVICE,
                &event_device);
        screen_get_event_property_llv(screen_event, SCREEN_PROPERTY_DURATION,
                &event_duration);
        if (displacement_rc == 0)
            browser_handle_trackpad_scroll(state, displacement, 0,
                    position, position_rc, false, handler_entry_ms);
        break;
    case SCREEN_EVENT_JOYSTICK:
        displacement_rc = screen_get_event_property_iv(screen_event,
                SCREEN_PROPERTY_DISPLACEMENT, displacement);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_DEVICE,
                &event_device);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_BUTTONS,
                &mouse_buttons);
        if (displacement_rc == 0)
            browser_handle_trackpad_scroll(state, displacement, 0,
                    NULL, -1, true, handler_entry_ms);
        break;
    case SCREEN_EVENT_POINTER:
        displacement_rc = screen_get_event_property_iv(screen_event,
                SCREEN_PROPERTY_DISPLACEMENT, displacement);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_FLAGS,
                &event_flags);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_DEVICE,
                &event_device);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_MOUSE_WHEEL,
                &mouse_wheel);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_BUTTONS,
                &mouse_buttons);
        if (mouse_buttons)
            browser_rearm_slack_captcha_probe_on_input(state, "pointer");
        if (displacement_rc == 0 || mouse_wheel) {
            browser_handle_trackpad_scroll(state, displacement, mouse_wheel,
                    position, position_rc, false, handler_entry_ms);
        }
        break;
    case SCREEN_EVENT_KEYBOARD:
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_KEY_FLAGS, &key_flags);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_KEY_SYM, &key_sym);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_KEY_CAP, &key_cap);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_KEY_ALTERNATE_SYM, &key_alternate_sym);
        screen_get_event_property_iv(screen_event, SCREEN_PROPERTY_KEY_MODIFIERS, &key_modifiers);
        if ((key_flags & SCREEN_FLAG_KEY_DOWN) != 0) {
            int active_frame_ms = browser_active_frame_ms();
            state->browser_last_keyboard_ms = handler_entry_ms;
            if (g_keyboard_interaction_enabled) {
                state->browser_keyboard_priority_until_ms =
                    handler_entry_ms + g_keyboard_interaction_ms;
                if (state->browser_pacing_ms != active_frame_ms) {
                    (void)write_wpe_pacing_file(active_frame_ms, "keyboard");
                    state->browser_pacing_ms = active_frame_ms;
                }
            }
            browser_rearm_slack_captcha_probe_on_input(state, "keyboard");
        }
        state->keys++;
        browser_handle_keyboard(state, key_flags, key_sym, key_cap,
                key_alternate_sym, key_modifiers, handler_entry_ms);
        break;
    case SCREEN_EVENT_CREATE: {
        /* b40: a window joined our group (the WebProcess webview). Historic
         * logs show no touch has EVER reached the app while the webview is
         * up, despite the backend setting sensitivity NEVER on its side.
         * Read the effective value back and force it from the group owner. */
        screen_window_t child_window = NULL;
        int sens_before = -1;
        int sens_after = -1;
        int child_zorder = -1;
        int set_rc = -1;
        int never = SCREEN_SENSITIVITY_NEVER;

        g_native_overlay_dirty = true;
        g_native_surface_check_pending = true;

        if (screen_get_event_property_pv(screen_event, SCREEN_PROPERTY_WINDOW,
                    (void **)&child_window) != 0 || !child_window) {
            app_log("GATE9_FOREIGN_WINDOW_CREATE no window handle errno=%d", errno);
            break;
        }
        if (child_window == bbutil_screen_window() ||
                child_window == bbutil_chrome_overlay_window()) {
            break;
        }
        screen_get_window_property_iv(child_window, SCREEN_PROPERTY_SENSITIVITY, &sens_before);
        screen_get_window_property_iv(child_window, SCREEN_PROPERTY_ZORDER, &child_zorder);
        set_rc = screen_set_window_property_iv(child_window, SCREEN_PROPERTY_SENSITIVITY, &never);
        screen_get_window_property_iv(child_window, SCREEN_PROPERTY_SENSITIVITY, &sens_after);
        app_log("GATE9_FOREIGN_WINDOW_CREATE window=%p zorder=%d sens_before=%d set_rc=%d errno=%d sens_after=%d",
                (void *)child_window, child_zorder, sens_before, set_rc,
                set_rc != 0 ? errno : 0, sens_after);
        browser_register_web_window(state, child_window);
        break;
    }
    default:
        break;
    }

    if (!state->browser_ready) {
        g_native_overlay_dirty = true;
    }

    /* b88: raw MOVE logging used to format and buffer 100+ lines/sec while
     * scrolling. Preserve down/up evidence and sample MOVE at 1Hz. */
    if ((type == SCREEN_EVENT_MTOUCH_PRETOUCH ||
             type == SCREEN_EVENT_MTOUCH_TOUCH ||
             type == SCREEN_EVENT_MTOUCH_RELEASE) ||
            (type == SCREEN_EVENT_MTOUCH_MOVE &&
             (g_touch_move_last_log_ms <= 0 ||
              now_ms() - g_touch_move_last_log_ms >= 1000)) ||
            ((type == SCREEN_EVENT_POINTER || type == SCREEN_EVENT_GESTURE ||
              type == SCREEN_EVENT_JOYSTICK) &&
             (state->browser_trackpad_last_log_ms <= 0 ||
              now_ms() - state->browser_trackpad_last_log_ms >= 1000))) {
        if (type == SCREEN_EVENT_MTOUCH_MOVE) {
            g_touch_move_last_log_ms = now_ms();
        }
        touch_log("type=%s(%d) pos_rc=%d raw=%d,%d gl=%d,%d displacement=%d,%d rc=%d wheel=%d buttons=%d flags=0x%x device=%d duration_ns=%lld touch_id=%d rc=%d touch_type=%d rc=%d pressure=%d rc=%d counts=%d/%d/%d gate=%s",
                type_name, type, position_rc, position[0], position[1],
                position[0], state->screen_height - position[1],
                displacement[0], displacement[1], displacement_rc,
                mouse_wheel, mouse_buttons, event_flags, event_device,
                event_duration,
                touch_id, touch_id_rc, touch_type, touch_type_rc, pressure, pressure_rc,
                state->touches, state->moves, state->releases, gate_name(state->gate));
    }
}

static int initialize_native_shell(app_state_t *state)
{
    memset(state, 0, sizeof(*state));
    state->browser_navigator_active = true;
    state->browser_home_visible = true;
    state->browser_home_search_editing = false;
    state->browser_home_query_cursor = 0;
    state->browser_home_query[0] = '\0';
    state->browser_native_touch_captured = false;
    state->browser_native_touch_id = -1;
    state->browser_home_pressed_slot = -1;
    state->browser_home_press_inside = false;
    state->browser_home_press_touch_id = -1;
    state->browser_top_tab_reveal_px = 0;
    state->browser_top_tab_target_px = 0;
    state->browser_top_tab_animation_from_px = 0;
    state->browser_top_tab_animation_started_ms = 0;
    state->browser_top_tab_animation_last_frame_ms = 0;
    state->browser_touch_chrome_direction_decided = false;
    state->browser_webview_destination_y = 0;
    state->browser_webview_destination_height = 0;
    state->browser_webview_destination_dirty = true;
    state->browser_webview_destination_retry_after_ms = 0;
    state->browser_webview_reassert_due_ms = 0;
    state->browser_webview_reassert_pass = 0;
    state->browser_trackpad_chrome_direction = 0;
    state->browser_trackpad_chrome_accum_y = 0;
    state->browser_trackpad_velocity_y = 0.0;
    state->browser_trackpad_last_step_ms = 0;
    state->gate = PORT_GATE_JSC;
    state->last_touch_id = -1;
    state->last_touch_type = -1;
    state->last_pressure = -1;
    snprintf(state->jsc_status, sizeof(state->jsc_status), "not run");
    state->browser_mode = BROWSER_MODE_COMPAT_JS;
    snprintf(state->browser_ua, sizeof(state->browser_ua), "%s", BROWSER_MOBILE_UA);
    snprintf(state->browser_url, sizeof(state->browser_url), "%s", BROWSER_DEFAULT_URL);
    snprintf(state->browser_committed_url, sizeof(state->browser_committed_url), "%s", BROWSER_DEFAULT_URL);
    snprintf(state->browser_status, sizeof(state->browser_status), "Starting");

    app_log("initialize start");
    if (screen_create_context(&g_screen_context, 0) != 0) {
        app_log("screen_create_context failed errno=%d %s", errno, strerror(errno));
        return EXIT_FAILURE;
    }
    app_log("screen context created");

    if (bps_initialize() != BPS_SUCCESS) {
        app_log("bps_initialize failed");
        return EXIT_FAILURE;
    }
    app_log("bps initialized");

    if (bbutil_init_egl(g_screen_context) != EXIT_SUCCESS) {
        app_log("bbutil_init_egl failed");
        return EXIT_FAILURE;
    }
    app_log("egl initialized");

    query_surface_size(state);
    app_log("surface size %dx%d", state->screen_width, state->screen_height);
    configure_native_overlay_window();
    configure_native_keep_awake();

    if (bbutil_create_chrome_overlay(state->screen_width,
                NATIVE_CHROME_OVERLAY_HEIGHT,
                NATIVE_CHROME_OVERLAY_ZORDER) == EXIT_SUCCESS) {
        /* Post a fully transparent first buffer before any WPE child joins;
         * otherwise an uninitialized RGBA buffer can flash black at startup. */
        if (bbutil_begin_chrome_overlay() == EXIT_SUCCESS) {
            glViewport(0, 0, state->screen_width,
                    NATIVE_CHROME_OVERLAY_HEIGHT);
            glDisable(GL_SCISSOR_TEST);
            glClearColor(0.0f, 0.0f, 0.0f, 0.0f);
            glClear(GL_COLOR_BUFFER_BIT);
            bbutil_present_chrome_overlay();
        }
        app_log("GATE9_NATIVE_CHROME_CREATE ok=1 size=%dx%d zorder=%d sensitivity=never owner=app",
                state->screen_width, NATIVE_CHROME_OVERLAY_HEIGHT,
                NATIVE_CHROME_OVERLAY_ZORDER);
    } else {
        app_log("GATE9_NATIVE_CHROME_CREATE ok=0 fallback=parent-overlay");
    }

    g_font = bbutil_load_font(BBUTIL_DEFAULT_FONT, 18, 72);
    if (!g_font) {
        app_log("bbutil_load_font failed; continuing without text");
    } else {
        app_log("font loaded");
    }
    g_indicator_font = bbutil_load_font_with_extra_glyph(BB10_INDICATOR_FONT,
            18, 72, 0xd55c);
    app_log("GATE9_IME_INDICATOR_FONT loaded=%d path=%s glyph=U+D55C cell=24",
            g_indicator_font ? 1 : 0, BB10_INDICATOR_FONT);
    initialize_native_ui_textures();
    if (screen_request_events(g_screen_context) != BPS_SUCCESS) {
        app_log("screen_request_events failed");
        return EXIT_FAILURE;
    }
    app_log("screen events requested");
    configure_trackpad_joystick_session(state);

    if (navigator_request_events(0) != BPS_SUCCESS) {
        app_log("navigator_request_events failed");
        return EXIT_FAILURE;
    }
    app_log("navigator events requested");

    if (virtualkeyboard_request_events(0) != BPS_SUCCESS) {
        app_log("virtualkeyboard_request_events failed (continuing)");
    } else {
        app_log("virtualkeyboard events requested");
    }

    navigator_rotation_lock(false);
    app_log("rotation unlocked");

    return EXIT_SUCCESS;
}

static void shutdown_native_shell(void)
{
    app_log("shutdown start");
    browser_end_input_streams(&g_state, false, "shutdown");
    browser_stop_kinetic_scroll(&g_state, false);
    browser_finish_interaction_metrics(&g_state, "shutdown", now_ms());
    if (g_interaction_metrics_fd >= 0) {
        close(g_interaction_metrics_fd);
        g_interaction_metrics_fd = -1;
    }
    if (g_wpe_keyboard_state_fd >= 0) {
        close(g_wpe_keyboard_state_fd);
        g_wpe_keyboard_state_fd = -1;
    }
    if (g_wpe_keyboard_state_file[0]) {
        unlink(g_wpe_keyboard_state_file);
        g_wpe_keyboard_state_file[0] = '\0';
    }
    if (g_wpe_keyboard_metrics_file[0]) {
        unlink(g_wpe_keyboard_metrics_file);
        g_wpe_keyboard_metrics_file[0] = '\0';
    }
    if (g_trackpad_joystick_session) {
        int rc = screen_destroy_session(g_trackpad_joystick_session);
        app_log("GATE9_TRACKPAD_SESSION_DESTROY rc=%d errno=%d", rc,
                rc == 0 ? 0 : errno);
        g_trackpad_joystick_session = NULL;
    }
    screen_stop_events(g_screen_context);

    if (g_wpe_surface_ack_fd >= 0) {
        close(g_wpe_surface_ack_fd);
        g_wpe_surface_ack_fd = -1;
    }
    if (g_wpe_surface_ack_file[0]) {
        unlink(g_wpe_surface_ack_file);
        g_wpe_surface_ack_file[0] = '\0';
    }
    if (g_wpe_scroll_state_fd >= 0) {
        close(g_wpe_scroll_state_fd);
        g_wpe_scroll_state_fd = -1;
    }
    if (g_wpe_scroll_state_file[0]) {
        unlink(g_wpe_scroll_state_file);
        g_wpe_scroll_state_file[0] = '\0';
    }
    if (g_wpe_scrollbar_state_file[0]) {
        unlink(g_wpe_scrollbar_state_file);
        g_wpe_scrollbar_state_file[0] = '\0';
    }
    if (g_wpe_pacing_file[0]) {
        unlink(g_wpe_pacing_file);
        g_wpe_pacing_file[0] = '\0';
    }

    if (g_wpe_html_smoke.renderer_fd >= 0) {
        close(g_wpe_html_smoke.renderer_fd);
        g_wpe_html_smoke.renderer_fd = -1;
    }
    if (g_chrome_html_smoke.renderer_fd >= 0) {
        close(g_chrome_html_smoke.renderer_fd);
        g_chrome_html_smoke.renderer_fd = -1;
    }
    g_chrome_screen_window = NULL;

    if (g_progress_circle_texture) {
        glDeleteTextures(1, &g_progress_circle_texture);
        g_progress_circle_texture = 0;
    }
    if (g_app_icon_texture) {
        glDeleteTextures(1, &g_app_icon_texture);
        g_app_icon_texture = 0;
    }
    if (g_chrome_icon_textures[0] || g_chrome_icon_textures[1] ||
            g_chrome_icon_textures[2]) {
        glDeleteTextures(3, g_chrome_icon_textures);
        memset(g_chrome_icon_textures, 0, sizeof(g_chrome_icon_textures));
    }

    if (g_font) {
        bbutil_destroy_font(g_font);
        g_font = NULL;
    }
    if (g_indicator_font) {
        bbutil_destroy_font(g_indicator_font);
        g_indicator_font = NULL;
    }
    if (g_native_input_context) {
        g_object_unref(g_native_input_context);
        g_native_input_context = NULL;
    }

    bbutil_terminate();
    bps_shutdown();

    if (g_screen_context) {
        screen_destroy_context(g_screen_context);
        g_screen_context = NULL;
    }
}

/*
 * The E2 PGO package sets LLVM_PROFILE_FILE for the UI and both auxiliary
 * processes. Returning from main is enough to flush the UI profile, but the
 * WebProcess and NetworkProcess only reach their own atexit handlers when the
 * UI process first closes its WebKit objects and gives the GLib run loop time
 * to deliver the queued Close/ShutDown IPC messages.
 *
 * Keep this path scoped to the training package. The normal browser retains
 * the long-proven suspend-only shutdown until this teardown has completed its
 * device validation, and E3 has no LLVM_PROFILE_FILE setting.
 */
#define PGO_VIEW_CLOSE_DRAIN_MS 750LL
#define PGO_PROCESS_CLOSE_DRAIN_MS 120000LL
#define PGO_SHUTDOWN_PUMP_SLICE_US 20000
#define PGO_SHUTDOWN_DRAIN_FALLBACK_SLICES 64U
#define PGO_PROFILE_SCAN_INTERVAL_SLICES 50U
#define PGO_PROFILE_STABLE_SAMPLES 3U
#define PGO_PROFILE_EXPECTED_MIN_COUNT 5U
#define PGO_PROFILE_EXPECTED_MAX_COUNT 6U
#define PGO_PROFILE_EXPECTED_PID_COUNT 3U
#define PGO_PROFILE_EXPECTED_LARGE_COUNT 3U
#define PGO_PROFILE_LARGE_MIN_BYTES (20ULL * 1024ULL * 1024ULL)

typedef struct {
    unsigned profile_count;
    unsigned large_profile_count;
    uint64_t profile_bytes;
    uint64_t state_hash;
    unsigned pid_count;
    unsigned long pids[PGO_PROFILE_EXPECTED_PID_COUNT];
    unsigned profiles_per_pid[PGO_PROFILE_EXPECTED_PID_COUNT];
    unsigned large_profiles_per_pid[PGO_PROFILE_EXPECTED_PID_COUNT];
    bool valid;
} pgo_profile_inventory_t;

static void drain_glib_for_pgo_shutdown(const char *stage,
        long long budget_ms)
{
    long long started_ms = now_ms();
    unsigned max_slices = (unsigned)(budget_ms /
            (PGO_SHUTDOWN_PUMP_SLICE_US / 1000)) +
        PGO_SHUTDOWN_DRAIN_FALLBACK_SLICES;
    unsigned slice;

    for (slice = 0; slice < max_slices; slice++) {
        long long current_ms = now_ms();

        if (started_ms > 0 && current_ms > 0 &&
                current_ms - started_ms >= budget_ms)
            break;
        pump_glib_main_context(stage, 4);
        usleep(PGO_SHUTDOWN_PUMP_SLICE_US);
    }
}

static bool pgo_profile_directory_from_pattern(const char *pattern,
        char *directory, size_t directory_size)
{
    static const char suffix[] = "/%p-%m.profraw";
    size_t pattern_length;
    size_t suffix_length = sizeof(suffix) - 1;
    size_t directory_length;

    if (!pattern || !directory || directory_size < 2)
        return false;
    pattern_length = strlen(pattern);
    if (pattern_length <= suffix_length ||
            strcmp(pattern + pattern_length - suffix_length, suffix) != 0)
        return false;
    directory_length = pattern_length - suffix_length;
    if (directory_length == 0 || directory_length >= directory_size)
        return false;
    memcpy(directory, pattern, directory_length);
    directory[directory_length] = '\0';
    return true;
}

static uint64_t pgo_profile_item_hash(const char *name, uint64_t bytes)
{
    uint64_t hash = UINT64_C(14695981039346656037);
    size_t index;

    for (index = 0; name[index]; index++) {
        hash ^= (unsigned char)name[index];
        hash *= UINT64_C(1099511628211);
    }
    for (index = 0; index < sizeof(bytes); index++) {
        hash ^= (unsigned char)(bytes >> (index * 8));
        hash *= UINT64_C(1099511628211);
    }
    return hash;
}

static bool get_pgo_profile_inventory(const char *profile_pattern,
        pgo_profile_inventory_t *inventory)
{
    char directory_path[768];
    char profile_path[1024];
    DIR *directory;
    struct dirent *entry;

    if (!inventory ||
            !pgo_profile_directory_from_pattern(profile_pattern,
                directory_path, sizeof(directory_path)))
        return false;
    memset(inventory, 0, sizeof(*inventory));
    inventory->valid = true;
    directory = opendir(directory_path);
    if (!directory)
        return false;
    while ((entry = readdir(directory)) != NULL) {
        struct stat metadata;
        size_t name_length = strlen(entry->d_name);
        char *pid_end = NULL;
        unsigned long profile_pid;
        unsigned pid_index;
        int written;

        if (name_length <= sizeof(".profraw") - 1 ||
                strcmp(entry->d_name + name_length -
                    (sizeof(".profraw") - 1), ".profraw") != 0)
            continue;
        inventory->profile_count++;
        written = snprintf(profile_path, sizeof(profile_path),
                "%s/%s", directory_path, entry->d_name);
        if (written <= 0 || (size_t)written >= sizeof(profile_path) ||
                lstat(profile_path, &metadata) != 0 ||
                !S_ISREG(metadata.st_mode) || metadata.st_size < 0) {
            inventory->valid = false;
            continue;
        }
        errno = 0;
        profile_pid = strtoul(entry->d_name, &pid_end, 10);
        if (errno == ERANGE || pid_end == entry->d_name ||
                !pid_end || *pid_end != '-' || profile_pid == 0) {
            inventory->valid = false;
            continue;
        }
        for (pid_index = 0; pid_index < inventory->pid_count;
                pid_index++) {
            if (inventory->pids[pid_index] == profile_pid)
                break;
        }
        if (pid_index == inventory->pid_count) {
            if (inventory->pid_count >=
                    PGO_PROFILE_EXPECTED_PID_COUNT) {
                inventory->valid = false;
                continue;
            }
            inventory->pids[pid_index] = profile_pid;
            inventory->pid_count++;
        }
        inventory->profiles_per_pid[pid_index]++;
        inventory->profile_bytes += (uint64_t)metadata.st_size;
        inventory->state_hash ^= pgo_profile_item_hash(
                entry->d_name, (uint64_t)metadata.st_size);
        if ((uint64_t)metadata.st_size >
                PGO_PROFILE_LARGE_MIN_BYTES) {
            inventory->large_profile_count++;
            inventory->large_profiles_per_pid[pid_index]++;
        }
    }
    closedir(directory);
    return true;
}

static bool pgo_profile_process_exited(unsigned long pid)
{
    char process_path[64];
    struct stat metadata;
    int written = snprintf(process_path, sizeof(process_path),
            "/proc/%lu", pid);

    if (written <= 0 || (size_t)written >= sizeof(process_path))
        return false;
    if (lstat(process_path, &metadata) == 0)
        return false;
    return errno == ENOENT;
}

static bool pgo_profile_inventory_matches_contract(
        const pgo_profile_inventory_t *inventory, unsigned long ui_pid,
        bool *required_children_exited)
{
    unsigned index;
    unsigned child_count_1 = 0;
    unsigned child_count_2 = 0;
    unsigned child_count_3 = 0;
    unsigned ui_groups = 0;
    unsigned child_groups = 0;
    bool required_exited = true;

    if (required_children_exited)
        *required_children_exited = false;
    if (!inventory || !inventory->valid ||
            inventory->profile_count < PGO_PROFILE_EXPECTED_MIN_COUNT ||
            inventory->profile_count > PGO_PROFILE_EXPECTED_MAX_COUNT ||
            inventory->pid_count != PGO_PROFILE_EXPECTED_PID_COUNT ||
            inventory->large_profile_count <
                PGO_PROFILE_EXPECTED_LARGE_COUNT)
        return false;
    for (index = 0; index < inventory->pid_count; index++) {
        if (inventory->pids[index] == ui_pid) {
            ui_groups++;
            if (inventory->profiles_per_pid[index] != 1 ||
                    inventory->large_profiles_per_pid[index] < 1)
                return false;
            continue;
        }
        child_groups++;
        if (inventory->large_profiles_per_pid[index] < 1)
            return false;
        if (inventory->profiles_per_pid[index] == 1)
            child_count_1++;
        else if (inventory->profiles_per_pid[index] == 2)
            child_count_2++;
        else if (inventory->profiles_per_pid[index] == 3) {
            child_count_3++;
            /*
             * The WebProcess is the only child with three instrumented
             * modules. It must finish its normal close before the UI exits.
             * NetworkProcess has one required pre-TERM libWPE profile and an
             * optional tiny entry profile. It cannot close its parent IPC
             * until this UI process returns, so waiting for that PID here
             * would recreate the UI/Network circular shutdown wait.
             */
            if (!pgo_profile_process_exited(inventory->pids[index]))
                required_exited = false;
        } else {
            return false;
        }
    }
    if (required_children_exited)
        *required_children_exited = required_exited;
    return ui_groups == 1 && child_groups == 2 &&
        child_count_3 == 1 && child_count_1 + child_count_2 == 1;
}

static bool drain_glib_for_pgo_profile_completion(const char *stage,
        long long budget_ms, const char *profile_pattern)
{
    long long started_ms = now_ms();
    unsigned max_slices = (unsigned)(budget_ms /
            (PGO_SHUTDOWN_PUMP_SLICE_US / 1000)) +
        PGO_SHUTDOWN_DRAIN_FALLBACK_SLICES;
    unsigned slice;
    pgo_profile_inventory_t inventory;
    pgo_profile_inventory_t previous_inventory;
    unsigned stable_samples = 0;
    bool have_previous = false;
    bool complete = false;
    bool contract_matches = false;
    bool required_children_exited = false;
    unsigned long ui_pid = (unsigned long)getpid();

    memset(&inventory, 0, sizeof(inventory));
    memset(&previous_inventory, 0, sizeof(previous_inventory));

    for (slice = 0; slice < max_slices; slice++) {
        long long current_ms = now_ms();

        if (started_ms > 0 && current_ms > 0 &&
                current_ms - started_ms >= budget_ms)
            break;
        pump_glib_main_context(stage, 4);
        if (slice % PGO_PROFILE_SCAN_INTERVAL_SLICES == 0) {
            if (!get_pgo_profile_inventory(profile_pattern,
                        &inventory)) {
                have_previous = false;
                stable_samples = 0;
                usleep(PGO_SHUTDOWN_PUMP_SLICE_US);
                continue;
            }
            contract_matches =
                pgo_profile_inventory_matches_contract(
                        &inventory, ui_pid,
                        &required_children_exited);
            if (contract_matches && required_children_exited) {
                if (have_previous &&
                        inventory.profile_count ==
                            previous_inventory.profile_count &&
                        inventory.large_profile_count ==
                            previous_inventory.large_profile_count &&
                        inventory.profile_bytes ==
                            previous_inventory.profile_bytes &&
                        inventory.state_hash ==
                            previous_inventory.state_hash)
                    stable_samples++;
                else
                    stable_samples = 1;
                if (stable_samples >= PGO_PROFILE_STABLE_SAMPLES) {
                    complete = true;
                    break;
                }
                previous_inventory = inventory;
                have_previous = true;
            } else {
                stable_samples = 0;
                have_previous = false;
            }
        }
        usleep(PGO_SHUTDOWN_PUMP_SLICE_US);
    }
    app_log("GATE22_PGO_PROFILE_DRAIN complete=%d elapsed_ms=%lld max_ms=%lld profiles=%u large_profiles=%u pids=%u bytes=%llu state=%016llx contract=%d required_children_exited=%d stable_samples=%u",
            complete ? 1 : 0,
            now_ms() - started_ms, budget_ms,
            inventory.profile_count, inventory.large_profile_count,
            inventory.pid_count,
            (unsigned long long)inventory.profile_bytes,
            (unsigned long long)inventory.state_hash,
            contract_matches ? 1 : 0,
            required_children_exited ? 1 : 0, stable_samples);
    flush_runtime_logs_if_due(true);
    return complete;
}

static bool shutdown_webkit_for_pgo_training(void)
{
    const char *profile_file = getenv("LLVM_PROFILE_FILE");
    void *chrome_network_session = NULL;
    void *chrome_view;
    void *site_view;
    void *requested_network_session;
    void *context;
    guint profile_dump_signal_id = 0;
    gint profile_dump_result = -1;
    bool profile_dump_ok = false;
    bool profile_drain_ok = false;
    bool session_ownership_verified;
    long long teardown_started_ms;

    if (!profile_file || !profile_file[0])
        return true;
    if (g_webkit_shutdown_started)
        return false;
    g_webkit_shutdown_started = true;

    if (g_chrome_webkit_view &&
            g_webkit_web_view_get_network_session_fn) {
        chrome_network_session =
            g_webkit_web_view_get_network_session_fn(
                    g_chrome_webkit_view);
    }
    session_ownership_verified =
        g_webkit_requested_network_session &&
        g_webkit_network_session ==
            g_webkit_requested_network_session &&
        (!g_chrome_webkit_view ||
            chrome_network_session ==
                g_webkit_requested_network_session);
    if (!session_ownership_verified) {
        /*
         * A failed construct-only NetworkSession attachment leaves the Site
         * View on its context-owned default session and the separately
         * requested session on our own constructor reference. Both remain
         * safe to release through their respective owners. Skipping the
         * entire teardown here made Release exit before either auxiliary
         * process could reach its LLVM atexit flush.
         */
        app_log("GATE22_PGO_WEBKIT_TEARDOWN degraded reason=session-ownership requested=%p site=%p chrome=%p chrome_view=%p action=continue-owned-release",
                g_webkit_requested_network_session,
                g_webkit_network_session, chrome_network_session,
                g_chrome_webkit_view);
        flush_runtime_logs_if_due(true);
    }

    teardown_started_ms = now_ms();
    app_log("GATE22_PGO_WEBKIT_TEARDOWN begin profile=%s chrome=%p site=%p session=%p context=%p",
            profile_file, g_chrome_webkit_view, g_webkit_view,
            g_webkit_requested_network_session, g_webkit_context);
    flush_runtime_logs_if_due(true);

    /*
     * This is a permanent shutdown latch for every callback reached while the
     * GLib queue drains. Existing callbacks already use browser_ready and the
     * global view pointers as their rescheduling guards.
     */
    g_state.browser_ready = false;
    browser_cancel_content_filter_installs_for_shutdown();
    if (g_native_input_context &&
            g_webkit_web_view_set_input_method_context_fn &&
            g_webkit_view) {
        g_webkit_web_view_set_input_method_context_fn(g_webkit_view, NULL);
    }

    g_chrome_view_active = false;
    g_chrome_view_ready = false;
    chrome_view = g_chrome_webkit_view;
    g_chrome_webkit_view = NULL;
    g_chrome_webkit_view_backend = NULL;
    g_chrome_wpe_view_backend = NULL;
    if (chrome_view)
        g_object_unref(chrome_view);

    site_view = g_webkit_view;
    g_webkit_view = NULL;
    g_webkit_view_backend = NULL;
    g_wpe_view_backend = NULL;
    if (site_view)
        g_object_unref(site_view);

    /*
     * WebPageProxy::close() queues its final page-close work on the current
     * GLib-backed run loop. Drain that work before releasing the context and
     * custom NetworkSession that own the remaining process-pool state.
     */
    drain_glib_for_pgo_shutdown("pgo-webkit-view-close",
            PGO_VIEW_CLOSE_DRAIN_MS);

    requested_network_session = g_webkit_requested_network_session;
    g_webkit_requested_network_session = NULL;
    g_webkit_network_session = NULL;
    if (requested_network_session)
        g_object_unref(requested_network_session);

    context = g_webkit_context;
    g_webkit_context = NULL;
    if (context) {
        profile_dump_signal_id = g_signal_lookup(
                "bb10-e2-pgo-dump-ui-profile",
                G_OBJECT_TYPE(context));
        if (profile_dump_signal_id) {
            g_signal_emit(context, profile_dump_signal_id, 0,
                    &profile_dump_result);
            profile_dump_ok = profile_dump_result == 0;
        }
    }
    app_log("GATE22_PGO_UI_PROFILE_DUMP signal=%u rc=%d ok=%d context=%p",
            profile_dump_signal_id, profile_dump_result,
            profile_dump_ok ? 1 : 0, context);
    flush_runtime_logs_if_due(true);
    if (context)
        g_object_unref(context);

    /*
     * Collector V2 asks the fixed NetworkProcess PID to dump its large engine
     * profile while the UI connection is still alive. The WebProcess must
     * finish normally, while the NetworkProcess may retain its optional tiny
     * entry profile until this UI returns and closes the parent IPC. Accept
     * the exact per-PID UI=1, Network=1..2, Web=3 shape once every process has
     * a large profile, the WebProcess has exited, and all files have remained
     * stable across three one-second samples. The collector then verifies the
     * final NetworkProcess exit before copying any profile.
     */
    profile_drain_ok = drain_glib_for_pgo_profile_completion(
            "pgo-webkit-process-close",
            PGO_PROCESS_CLOSE_DRAIN_MS, profile_file);

    app_log("GATE22_PGO_WEBKIT_TEARDOWN done elapsed_ms=%lld session_ownership_verified=%d",
            now_ms() - teardown_started_ms,
            session_ownership_verified ? 1 : 0);
    flush_runtime_logs_if_due(true);
    return profile_dump_ok && profile_drain_ok;
}

/* GLES2 core lacks these; values match GL_EXT_unpack_subimage. */
#ifndef GL_UNPACK_ROW_LENGTH_EXT
#define GL_UNPACK_ROW_LENGTH_EXT 0x0CF2
#endif
#ifndef GL_UNPACK_SKIP_ROWS_EXT
#define GL_UNPACK_SKIP_ROWS_EXT 0x0CF3
#endif
#ifndef GL_UNPACK_SKIP_PIXELS_EXT
#define GL_UNPACK_SKIP_PIXELS_EXT 0x0CF4
#endif

/* Controlled reproduction of the suspected GPU-driver kill: partial-rect
 * glTexSubImage2D uploads with cairo-style padded strides through
 * GL_EXT_unpack_subimage, exercised from the app's own GL context with no
 * WebKit involved. Enabled via gl-repro.txt=on; diagnostic output follows the
 * b77 buffered logging policy. Surviving 20k iterations argues against the
 * driver bug.
 * Returns true when the repro ran (browser startup is skipped). */
static bool run_gl_upload_repro(app_state_t *state)
{
    static unsigned char source_buffer[600 * 4 * 640];
    static const int widths[] = { 37, 101, 253, 509, 511, 127, 63, 255 };
    char config_buf[64];
    const char *config_source = NULL;
    const unsigned char *extensions;
    int has_unpack;
    GLuint texture = 0;
    GLuint fbo = 0;
    unsigned iteration = 0;
    size_t i;

    bool full_rect_mode;
    bool skip_readpixels;

    if (!read_config_text(LOG_DIR "/gl-repro.txt", "data/gl-repro.txt",
                config_buf, sizeof(config_buf), &config_source)) {
        return false;
    }
    /* Modes isolate the driver-kill ingredient:
     *   on/partial : sub-rect uploads (+unpack ext) + readpixels  [proven fatal]
     *   full       : full-tile uploads only, same rate — if this SURVIVES,
     *                the sub-rect destination is the killer
     *   noread     : sub-rect uploads without readpixels — isolates readback */
    full_rect_mode = strcasecmp(config_buf, "full") == 0;
    skip_readpixels = strcasecmp(config_buf, "noread") == 0;
    if (!full_rect_mode && !skip_readpixels && !browser_text_is_true(config_buf) &&
            strcasecmp(config_buf, "partial") != 0 &&
            strcasecmp(config_buf, "alloc") != 0) {
        return false;
    }

    extensions = glGetString(GL_EXTENSIONS);
    has_unpack = extensions &&
        strstr((const char *)extensions, "GL_EXT_unpack_subimage") != NULL;
    app_log("GATE10_GLREPRO_START unpack_ext=%d mode=%s full_rect=%d skip_read=%d",
            has_unpack, config_buf, full_rect_mode ? 1 : 0, skip_readpixels ? 1 : 0);
    set_browser_status(state, "GL repro running...");
    render_status(state);

    /* alloc mode: the real browser death is glTexImage2D returning 0x505 on
     * fresh textures once ~29 live — reproduce by allocating many textures
     * and record the exact live-count / width where allocation starts to
     * fail, without any WebKit. */
    if (strcasecmp(config_buf, "alloc") == 0) {
        static GLuint textures[512];
        int alloc_widths[] = { 512, 256, 128, 64, 512, 256, 512, 128 };
        GLint max_tex = 0;
        int n;

        glGetIntegerv(GL_MAX_TEXTURE_SIZE, &max_tex);
        app_log("GATE10_ALLOC_START max_texture_size=%d", max_tex);
        for (n = 0; n < 512 && !state->exit_requested &&
                !g_graceful_termination_signal; ++n) {
            int w = alloc_widths[n % 8];
            int h = 16 + (n % 500);
            unsigned err_gen;
            unsigned err_img;

            glGenTextures(1, &textures[n]);
            err_gen = glGetError();
            glBindTexture(GL_TEXTURE_2D, textures[n]);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, w, h, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
            err_img = glGetError();
            app_log("GATE10_ALLOC n=%d w=%d h=%d id=%u gen_err=0x%x img_err=0x%x",
                    n, w, h, textures[n], err_gen, err_img);
            if (err_img != 0) {
                app_log("GATE10_ALLOC_FIRST_FAIL n=%d w=%d h=%d img_err=0x%x live_before=%d",
                        n, w, h, err_img, n);
                break;
            }
            usleep(20000);
        }
        app_log("GATE10_ALLOC_DONE allocated=%d", n);
        set_browser_status(state, "GL alloc probe done: %d textures", n);
        return true;
    }

    for (i = 0; i < sizeof(source_buffer); ++i) {
        source_buffer[i] = (unsigned char)(i * 31u);
    }

    glGenTextures(1, &texture);
    glBindTexture(GL_TEXTURE_2D, texture);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, 512, 512, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
    glGenFramebuffers(1, &fbo);
    glBindFramebuffer(GL_FRAMEBUFFER, fbo);
    glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, texture, 0);
    app_log("GATE10_GLREPRO_SETUP fbo_status=0x%x err=0x%x",
            glCheckFramebufferStatus(GL_FRAMEBUFFER), glGetError());

    for (iteration = 0; iteration < 20000 && !state->exit_requested &&
            !g_graceful_termination_signal; ++iteration) {
        int width = full_rect_mode ? 512 : widths[iteration % 8];
        int height = full_rect_mode ? 512 : 16 + (int)(iteration % 64);
        int stride_px = (int)(((unsigned)(width * 4) + 31u) & ~31u) / 4;
        int x = full_rect_mode ? 0 : (int)(iteration % 400);
        int y = full_rect_mode ? 0 : (int)((iteration * 7) % 400);
        int skip_rows = full_rect_mode ? 0 : (int)(iteration % 3);
        int skip_pixels = full_rect_mode ? 0 : (int)(iteration % 5);
        unsigned char pixel[4] = { 0, 0, 0, 0 };
        unsigned gl_error;

        if (has_unpack && !full_rect_mode) {
            glPixelStorei(GL_UNPACK_ROW_LENGTH_EXT, stride_px);
            glPixelStorei(GL_UNPACK_SKIP_ROWS_EXT, skip_rows);
            glPixelStorei(GL_UNPACK_SKIP_PIXELS_EXT, skip_pixels);
        }
        glTexSubImage2D(GL_TEXTURE_2D, 0, x, y, width, height,
                GL_RGBA, GL_UNSIGNED_BYTE, source_buffer);
        if (has_unpack && !full_rect_mode) {
            glPixelStorei(GL_UNPACK_ROW_LENGTH_EXT, 0);
            glPixelStorei(GL_UNPACK_SKIP_ROWS_EXT, 0);
            glPixelStorei(GL_UNPACK_SKIP_PIXELS_EXT, 0);
        }
        if (!skip_readpixels) {
            /* Force the driver to actually resolve the upload. */
            glReadPixels(x, y, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);
        }
        gl_error = glGetError();

        if (gl_error != 0 || iteration < 200 || (iteration % 100) == 0) {
            app_log("GATE10_GLREPRO iter=%u w=%d h=%d stride_px=%d skip=%d,%d err=0x%x px=%02x%02x%02x%02x",
                    iteration, width, height, stride_px, skip_rows, skip_pixels,
                    gl_error, pixel[0], pixel[1], pixel[2], pixel[3]);
        }
    }

    glBindFramebuffer(GL_FRAMEBUFFER, 0);
    glDeleteFramebuffers(1, &fbo);
    glDeleteTextures(1, &texture);
    app_log("GATE10_GLREPRO_DONE iterations=%u survived=1", iteration);
    set_browser_status(state, "GL repro survived %u iterations", iteration);
    return true;
}

int main(int argc, char *argv[])
{
    (void)argc;
    (void)argv;

    g_process_started_ms = now_ms();
    configure_app_diagnostics();
    configure_startup_timing();
    configure_live_benchmark_control();
    open_app_logs();
    open_startup_timing_log();
    /* b132: must precede the first WPE/GLib call so a launch-time g_error
     * (child spawn failure family) is captured before _g_log_abort. */
    g_log_set_writer_func(app_glib_log_writer, NULL, NULL);
    app_log("GATE0_APP_DIAGNOSTICS enabled=%d source=%s performance_probe_requires_master=1",
            g_app_diagnostics_enabled ? 1 : 0,
            g_app_diagnostics_source ? g_app_diagnostics_source : "default-off");
    startup_timing_log("event=CONFIG diagnostics=%d startup_timing=1",
            g_app_diagnostics_enabled ? 1 : 0);

    /* b52: single-instance guard. A second concurrent instance attaching its
     * GL context while the first is compositing is a proven phone-killer
     * (11:37 double-launch reset). fcntl locks die with the process, so a
     * crashed instance never wedges the lock. */
    {
        struct flock fl;
        int lock_fd = open("data/instance.lock", O_CREAT | O_RDWR, 0644);
        if (lock_fd >= 0) {
            memset(&fl, 0, sizeof(fl));
            fl.l_type = F_WRLCK;
            fl.l_whence = SEEK_SET;
            {
                /* b57: a close-then-reopen races the dying instance for the
                 * lock; wait up to 3s before concluding another instance is
                 * genuinely alive. */
                int lock_tries = 0;
                while (fcntl(lock_fd, F_SETLK, &fl) != 0 && lock_tries < 30) {
                    lock_tries++;
                    usleep(100000);
                }
                if (lock_tries >= 30) {
                    app_log("GATE0_SECOND_INSTANCE lock held after 3s (errno=%d) - exiting before any GL",
                            errno);
                    close_app_logs();
                    return EXIT_SUCCESS;
                }
                if (lock_tries > 0) {
                    app_log("GATE0_INSTANCE_LOCK acquired after %d retries", lock_tries);
                }
            }
            /* keep lock_fd open for the process lifetime */
            app_log("GATE0_INSTANCE_LOCK acquired fd=%d", lock_fd);
        } else {
            app_log("GATE0_INSTANCE_LOCK open failed errno=%d (continuing)", errno);
        }
    }

    reset_wpe_child_logs();
    install_crash_signal_handlers();
    /* This must run after the single-instance lock and before WPE creates its
     * NetworkProcess/WebProcess, otherwise the legacy database may already be
     * open and can no longer be quarantined atomically. */
    browser_quarantine_telegram_legacy_indexeddb();
    app_log("main start argc=%d", argc);
    flush_runtime_logs_if_due(true);
    if (initialize_native_shell(&g_state) != EXIT_SUCCESS) {
        shutdown_native_shell();
        close_app_logs();
        return EXIT_FAILURE;
    }
    if (consume_graceful_termination("native-shell-ready")) {
        goto app_shutdown;
    }
    app_log("GATE0_STARTUP_CHECKPOINT stage=native-shell-ready");
    startup_timing_log("event=STARTUP_CHECKPOINT stage=native-shell-ready free_mb=%lld",
            device_free_memory_mb());
    flush_runtime_logs_if_due(true);

    query_surface_size(&g_state);
    g_native_surface_check_pending = false;
    browser_set_startup_progress(18, "native-shell-ready");
    set_browser_status(&g_state, "Loading browser runtime...");
    present_native_overlay(&g_state, true);
    app_log("GATE0_NATIVE_LOADING_FRAME before_prefault=1");
    flush_runtime_logs_if_due(true);

    browser_prefault_runtime();
    if (consume_graceful_termination("prefault-return")) {
        goto app_shutdown;
    }
    browser_set_startup_progress(38, "prefault-ready");
    app_log("GATE0_STARTUP_CHECKPOINT stage=prefault-ready");
    startup_timing_log("event=STARTUP_CHECKPOINT stage=prefault-ready free_mb=%lld",
            device_free_memory_mb());
    flush_runtime_logs_if_due(true);
    configure_wpe_child_environment();
    run_nettle_benchmark_if_requested();
    browser_set_startup_progress(52, "child-env-ready");
    app_log("GATE0_STARTUP_CHECKPOINT stage=child-env-ready");
    startup_timing_log("event=STARTUP_CHECKPOINT stage=child-env-ready free_mb=%lld",
            device_free_memory_mb());
    flush_runtime_logs_if_due(true);
    set_browser_status(&g_state, "Starting WebKit...");
    present_native_overlay(&g_state, true);
    app_log("first frame rendered before jsc smoke");

    if (run_gl_upload_repro(&g_state)) {
        /* Pure-GL driver reproduction ran instead of the browser: keep the
         * shell alive so the operator can read the on-screen verdict. */
        present_native_overlay(&g_state, true);
    } else {

    if (g_startup_smoke_enabled) {
        run_jsc_runtime_smoke(&g_state);
    } else {
        snprintf(g_state.jsc_status, sizeof(g_state.jsc_status),
                "skipped (startup-smoke.txt=on to run)");
        app_log("GATE3_JSC_SMOKE_SKIPPED production-startup");
    }
    browser_set_startup_progress(66, "jsc-ready");
    present_native_overlay(&g_state, true);
    app_log("post-jsc frame rendered");
    flush_runtime_logs_if_due(true);

    app_log("GATE0_STARTUP_CHECKPOINT stage=wpe-loader-enter");
    browser_set_startup_progress(74, "wpe-loader-enter");
    present_native_overlay(&g_state, true);
    flush_runtime_logs_if_due(true);
    run_wpe_loader_smoke(&g_state);
    if (consume_graceful_termination("wpe-loader-return")) {
        goto app_shutdown;
    }
    browser_set_startup_progress(92, "wpe-loader-return");
    app_log("GATE0_STARTUP_CHECKPOINT stage=wpe-loader-return");
    flush_runtime_logs_if_due(true);
    browser_start_gate5(&g_state);
    if (consume_graceful_termination("gate5-return")) {
        goto app_shutdown;
    }
    app_log("GATE0_STARTUP_CHECKPOINT stage=gate5-return");
    startup_timing_log("event=STARTUP_CHECKPOINT stage=gate5-return free_mb=%lld",
            device_free_memory_mb());
    flush_runtime_logs_if_due(true);
    }
    present_native_overlay(&g_state, true);
    app_log("post-wpe frame rendered");
    flush_runtime_logs_if_due(true);

    while (!g_state.exit_requested) {
        bps_event_t *event = NULL;
        int events_processed = 0;
        long long loop_started_ms = now_ms();
        long long loop_gap_ms = g_state.browser_main_loop_last_ms > 0 ?
            loop_started_ms - g_state.browser_main_loop_last_ms : 0;
        bool interaction_priority;
        bool metrics_active_at_loop_start =
            g_state.browser_interaction_metrics_active;

        g_state.browser_main_loop_last_ms = loop_started_ms;
        g_native_loop_count++;

        for (;;) {
            int wait_ms = events_processed == 0 ?
                browser_pending_input_wait_ms(&g_state, 16) : 0;

            if (bps_get_event(&event, wait_ms) != BPS_SUCCESS) {
                app_log("bps_get_event failed");
                break;
            }

            if (!event) {
                break;
            }

            const int domain = bps_event_get_domain(event);
            const int code = bps_event_get_code(event);

            if (domain == screen_get_domain()) {
                handle_screen_event(event, &g_state);
            } else if (domain == virtualkeyboard_get_domain()) {
                g_native_overlay_dirty = true;
                g_native_surface_check_pending = true;
                /* b60: the system keyboard is another GL client; pause our
                 * compositor while it animates so the driver never juggles
                 * both under load (the search-box-tap death). */
                if (code == VIRTUALKEYBOARD_EVENT_VISIBLE ||
                        code == VIRTUALKEYBOARD_EVENT_HIDDEN) {
                    app_log("GATE9_VKB_EVENT code=%d quiesce=800ms", code);
                    browser_governor_suspend_page(&g_state, device_free_memory_mb());
                    g_state.browser_vkb_resume_ms = now_ms() + 800;
                }
            } else if (domain == navigator_get_domain()) {
                g_native_overlay_dirty = true;
                g_native_surface_check_pending = true;
                app_log("NAVIGATOR_EVENT code=%d", code);
                browser_handle_navigator_lifecycle(&g_state, code);
                if (code == NAVIGATOR_CHILD_CARD_CLOSED &&
                        browser_handle_file_picker_event(event)) {
                    app_log("GATE9_FILE_CHOOSER_EVENT handled=1");
                } else if (code == NAVIGATOR_EXIT) {
                    app_log("NAVIGATOR_EXIT_RECEIVED");
                    browser_end_input_streams(&g_state, false,
                            "navigator-exit");
                    browser_stop_kinetic_scroll(&g_state, false);
                    g_state.exit_requested = true;
                }
            }

            events_processed++;
            /* Once a touch/trackpad gesture is active, do not let an input
             * flood monopolize the shell thread. Return to WebKit/compositor
             * servicing after at most eight events or roughly two ms; the
             * next outer iteration immediately resumes the BPS queue. */
            if (g_interaction_scheduling_enabled &&
                    browser_interaction_priority_active(&g_state, now_ms()) &&
                    (events_processed >= 8 ||
                     now_ms() - loop_started_ms >= 2)) {
                break;
            }
            if (events_processed >= 32) {
                break;
            }
        }
        if (consume_graceful_termination("main-loop")) {
            break;
        }

        /* Foreground window/activity restoration is lifecycle work, not
         * optional diagnostics. Run it even if the user touches immediately
         * after unlock; the former interaction-priority gate could postpone
         * both restore passes until the gesture had already felt broken. */
        browser_flush_pending_horizontal_touch(&g_state, false);
        browser_flush_pending_scroll(&g_state, false);
        browser_step_trackpad_scroll(&g_state);
        browser_step_kinetic_scroll(&g_state);
        browser_finish_scroll_settle_if_idle(&g_state);
        browser_refresh_chrome_window_tracking(&g_state);
        browser_run_navigator_restore(&g_state);
        pump_glib_main_context("main-loop", 2);
        interaction_priority = g_interaction_scheduling_enabled &&
            browser_interaction_priority_active(&g_state, now_ms());
        if (!interaction_priority) {
            browser_poll_live_benchmark_control(&g_state);
            browser_probe_address_chrome_if_due();
            browser_finish_telegram_cold_recovery(&g_state);
            browser_refresh_title(&g_state);
            browser_refresh_load_progress(&g_state);
            browser_probe_loading_paint(&g_state);
            browser_log_loading_heartbeat(&g_state);
            browser_probe_performance_followup(&g_state);
            browser_probe_telegram_cold_retry(&g_state);
            browser_probe_slack_captcha(&g_state);
            /* The DOM probe serializes the whole page and is never allowed to
             * enter the direct/settling interaction window. */
            if (g_browser_dom_debug_enabled &&
                    !g_state.browser_load_in_progress &&
                    browser_diagnostics_interaction_idle(&g_state, 2000)) {
                /* Retain the helper as a no-op compatibility gate; loading
                 * DOM serialization is intentionally deferred in V10. */
                browser_probe_dom_progress(&g_state);
                browser_probe_dom_post_load(&g_state);
            }
            g_state.browser_repaint_nudge_pending = false;
            browser_check_load_timeout(&g_state);
            browser_check_poisoned_session(&g_state);
            browser_check_storm(&g_state);
            browser_update_idle_pacing(&g_state);
        }
        browser_finish_loading_cover_retire();
        browser_step_top_tab_animation(&g_state);
        browser_sync_webview_destination(&g_state, false, "top-tab");
        browser_step_webview_destination_reassert(&g_state);
        if (g_state.browser_vkb_resume_ms > 0 && now_ms() >= g_state.browser_vkb_resume_ms) {
            g_state.browser_vkb_resume_ms = 0;
            browser_governor_resume_page(&g_state, "drain-stopped");
        }
        browser_check_memory_guard(&g_state);
        if (g_native_surface_check_pending) {
            query_surface_size(&g_state);
            g_native_surface_check_pending = false;
        }
        present_native_overlay(&g_state, false);
        if (!interaction_priority) {
            log_native_overlay_stats_if_due();
            flush_runtime_logs_if_due(false);
        }
        browser_observe_interaction_loop(&g_state,
                metrics_active_at_loop_start ? loop_gap_ms : 0,
                g_last_glib_pump_duration_ms, g_last_glib_pump_events,
                now_ms() - ((!metrics_active_at_loop_start &&
                    g_state.browser_interaction_input_down_ms > loop_started_ms) ?
                    g_state.browser_interaction_input_down_ms : loop_started_ms));
        browser_finish_interaction_metrics_if_due(&g_state, now_ms());
    }

app_shutdown:
    /* b59: quiesce before exit — stop the compositor (activity-state) and
     * drain briefly so less in-flight GL is orphaned when the process dies.
     * Unlike the removed b54 unref-teardown this uses only the suspend path
     * that has run safely hundreds of times. */
    if (g_state.browser_ready) {
        browser_end_input_streams(&g_state, false, "main-exit");
        browser_stop_kinetic_scroll(&g_state, false);
        browser_governor_suspend_page(&g_state, device_free_memory_mb());
        {
            long long quiesce_start = now_ms();
            while (now_ms() - quiesce_start < 400) {
                pump_glib_main_context("exit-quiesce", 2);
                usleep(50000);
            }
        }
        app_log("GATE9_EXIT_QUIESCE done");
    }
    if (g_webkit_file_chooser_request) {
        if (g_webkit_file_chooser_request_cancel_fn) {
            g_webkit_file_chooser_request_cancel_fn(g_webkit_file_chooser_request);
        }
        g_object_unref(g_webkit_file_chooser_request);
        g_webkit_file_chooser_request = NULL;
    }
    {
        bool pgo_shutdown_ok =
            shutdown_webkit_for_pgo_training();
        shutdown_native_shell();
        close_app_logs();
        return pgo_shutdown_ok ? EXIT_SUCCESS : EXIT_FAILURE;
    }
}
