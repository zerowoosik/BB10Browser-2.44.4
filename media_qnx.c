/*
 * BB10 native media bridge.
 *
 * WebCore remains responsible for the document and controls while QNX
 * mm-renderer owns decoding, audio/video synchronisation, and the hardware
 * Screen output. Keeping this adapter independent from main.c also makes the
 * media lifetime auditable: one connection, at most one context and one input.
 */
#include "media_qnx.h"
#include "media_download_qnx.h"

#include <errno.h>
#include <mm/renderer.h>
#include <mm/renderer/events.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/strm.h>
#include <sys/stat.h>
#include <unistd.h>

#define BB10_MEDIA_URL_MAX 4096
#define BB10_MEDIA_WINDOW_ID_MAX 96
#define BB10_MEDIA_TRANSPORT_MAX 40
#define BB10_MEDIA_LOCAL_PATH_MAX 192

struct bb10_media_player {
    mmr_connection_t *connection;
    mmr_context_t *context;
    bb10_media_download_t *download;
    unsigned int sequence;
    int video_output_id;
    int audio_output_id;
    char url[BB10_MEDIA_URL_MAX];
    char window_id[BB10_MEDIA_WINDOW_ID_MAX];
    char transport_policy[BB10_MEDIA_TRANSPORT_MAX];
    char pending_window_group[80];
    char local_media_path[BB10_MEDIA_LOCAL_PATH_MAX];
    uint64_t download_bytes;
    bool play_when_ready;
};

static const char g_bb10_media_contract[] __attribute__((used)) =
    "BB10_QNX_MEDIA_BRIDGE_V1";

static void media_set_error(char *error, size_t error_size,
        const char *operation, mmr_context_t *context)
{
    const mmr_error_info_t *info = context ? mmr_error_info(context) : NULL;

    if (!error || !error_size)
        return;
    if (info) {
        snprintf(error, error_size,
                "%s:code=%u:errno=%d:extra=%s",
                operation ? operation : "unknown",
                (unsigned int)info->error_code, errno,
                info->extra_type ? info->extra_type : "-");
    } else {
        snprintf(error, error_size, "%s:errno=%d:%s",
                operation ? operation : "unknown", errno,
                strerror(errno));
    }
}

static bool media_group_is_safe(const char *group)
{
    const unsigned char *cursor;
    size_t length;

    if (!group)
        return false;
    length = strlen(group);
    if (!length || length >= 80)
        return false;
    for (cursor = (const unsigned char *)group; *cursor; ++cursor) {
        if ((*cursor >= 'a' && *cursor <= 'z') ||
                (*cursor >= 'A' && *cursor <= 'Z') ||
                (*cursor >= '0' && *cursor <= '9') ||
                *cursor == '.' || *cursor == '_' || *cursor == '-')
            continue;
        return false;
    }
    return true;
}

static bool media_url_is_safe(const char *url)
{
    const unsigned char *cursor;
    size_t length;

    if (!url || (strncmp(url, "https://", 8) != 0 &&
            strncmp(url, "http://", 7) != 0))
        return false;
    length = strlen(url);
    if (length < 10 || length >= BB10_MEDIA_URL_MAX)
        return false;
    for (cursor = (const unsigned char *)url; *cursor; ++cursor) {
        if (*cursor < 0x20 || *cursor == 0x7f)
            return false;
    }
    return true;
}

static bool media_url_has_host_suffix(const char *url, const char *suffix)
{
    const char *host;
    const char *host_end;
    size_t host_length;
    size_t suffix_length;

    if (!url || !suffix)
        return false;
    host = strstr(url, "://");
    if (!host)
        return false;
    host += 3;
    host_end = strchr(host, '/');
    if (!host_end)
        host_end = host + strlen(host);
    host_length = (size_t)(host_end - host);
    suffix_length = strlen(suffix);
    if (host_length < suffix_length ||
            strncmp(host + host_length - suffix_length,
                suffix, suffix_length) != 0)
        return false;
    return host_length == suffix_length ||
        host[host_length - suffix_length - 1] == '.';
}

static bool media_url_needs_youtube_parameters(const char *url)
{
    return media_url_has_host_suffix(url, "googlevideo.com");
}

static strm_dict_t *media_youtube_http_parameters(void)
{
    static const char user_agent[] =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 16_6 like Mac OS X) "
        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 "
        "Mobile/15E148 Safari/604.1";
    const char *ca_info = getenv("BB10_MEDIA_CAINFO");
    strm_dict_t *parameters = strm_dict_new();

    if (!parameters)
        return NULL;
#define BB10_MEDIA_SET_PARAMETER(name, value) do { \
        strm_dict_t *updated = strm_dict_set(parameters, (name), (value)); \
        if (!updated) { \
            (void)strm_dict_destroy(parameters); \
            return NULL; \
        } \
        parameters = updated; \
    } while (0)
    BB10_MEDIA_SET_PARAMETER("OPT_USERAGENT", user_agent);
    BB10_MEDIA_SET_PARAMETER("OPT_CONNECTTIMEOUT_MS", "15000");
    BB10_MEDIA_SET_PARAMETER("OPT_LOW_SPEED_LIMIT", "1");
    BB10_MEDIA_SET_PARAMETER("OPT_LOW_SPEED_TIME", "30");
    /* mm-renderer's private curl stack does not inherit GIO's packaged CA
     * file. Use the same audited Mozilla bundle as WebKit so current Google
     * media certificates are verified instead of looking unavailable. */
    if (!ca_info || !ca_info[0])
        ca_info = "/accounts/1000/shared/misc/BB10Browser44/cacert.pem";
    BB10_MEDIA_SET_PARAMETER("OPT_CAINFO", ca_info);
    BB10_MEDIA_SET_PARAMETER("OPT_HTTPHEADER",
            "Referer: https://www.youtube.com/");
#undef BB10_MEDIA_SET_PARAMETER
    return parameters;
}

static void media_close_renderer(bb10_media_player_t *player)
{
    if (!player)
        return;
    if (player->context) {
        (void)mmr_stop(player->context);
        (void)mmr_context_destroy(player->context);
        player->context = NULL;
    }
    player->video_output_id = -1;
    player->audio_output_id = -1;
    player->window_id[0] = '\0';
}

static void media_close_context(bb10_media_player_t *player)
{
    if (!player)
        return;
    media_close_renderer(player);
    bb10_media_download_cancel(player->download);
    if (player->local_media_path[0])
        (void)unlink(player->local_media_path);
    player->url[0] = '\0';
    player->transport_policy[0] = '\0';
    player->pending_window_group[0] = '\0';
    player->local_media_path[0] = '\0';
    player->download_bytes = 0;
    player->play_when_ready = false;
}

bb10_media_player_t *bb10_media_player_create(void)
{
    bb10_media_player_t *player = calloc(1, sizeof(*player));

    if (!player)
        return NULL;
    player->download = bb10_media_download_create();
    if (!player->download) {
        free(player);
        return NULL;
    }
    player->video_output_id = -1;
    player->audio_output_id = -1;
    /* Keep an inspectable product marker even under whole-program stripping. */
    if (!g_bb10_media_contract[0])
        abort();
    return player;
}

void bb10_media_player_destroy(bb10_media_player_t *player)
{
    if (!player)
        return;
    media_close_context(player);
    bb10_media_download_destroy(player->download);
    player->download = NULL;
    if (player->connection)
        mmr_disconnect(player->connection);
    memset(player, 0, sizeof(*player));
    free(player);
}

static bool media_player_load_once(bb10_media_player_t *player,
        const char *window_group, const char *url,
        bool use_youtube_parameters,
        char *error, size_t error_size)
{
    char context_name[96];
    char video_output[512];
    strm_dict_t *http_parameters;

    if (!player->connection) {
        player->connection = mmr_connect(NULL);
        if (!player->connection) {
            media_set_error(error, error_size, "connect", NULL);
            return false;
        }
    }
    player->sequence++;
    if (!player->sequence)
        player->sequence = 1;
    if (snprintf(context_name, sizeof(context_name),
                "bb10browser44-media-%ld-%u", (long)getpid(),
                player->sequence) >= (int)sizeof(context_name) ||
            snprintf(player->window_id, sizeof(player->window_id),
                "BB10Browser44-Media-%ld-%u", (long)getpid(),
                player->sequence) >= (int)sizeof(player->window_id) ||
            snprintf(video_output, sizeof(video_output),
                "screen:?wingrp=%s&winid=%s&nodstviewport=1&initflags=invisible",
                window_group, player->window_id) >= (int)sizeof(video_output)) {
        errno = ENAMETOOLONG;
        media_set_error(error, error_size, "output-url", NULL);
        media_close_renderer(player);
        return false;
    }

    player->context = mmr_context_create(player->connection, context_name, 0,
            S_IRUSR | S_IWUSR | S_IXUSR);
    if (!player->context) {
        media_set_error(error, error_size, "context-create", NULL);
        media_close_renderer(player);
        return false;
    }
    player->video_output_id = mmr_output_attach(player->context,
            video_output, "video");
    if (player->video_output_id < 0) {
        media_set_error(error, error_size, "video-output", player->context);
        media_close_renderer(player);
        return false;
    }
    player->audio_output_id = mmr_output_attach(player->context,
            "audio:default", "audio");
    if (player->audio_output_id < 0) {
        media_set_error(error, error_size, "audio-output", player->context);
        media_close_renderer(player);
        return false;
    }
    if (use_youtube_parameters) {
        http_parameters = media_youtube_http_parameters();
        if (!http_parameters) {
            media_set_error(error, error_size,
                    "http-parameters-create", NULL);
            media_close_renderer(player);
            return false;
        }
        /* mmr_input_parameters() consumes the dictionary even on error. */
        if (mmr_input_parameters(player->context, http_parameters) != 0) {
            media_set_error(error, error_size, "http-parameters",
                    player->context);
            media_close_renderer(player);
            return false;
        }
    }
    if (mmr_input_attach(player->context, url, "track") != 0) {
        media_set_error(error, error_size, "input-attach", player->context);
        media_close_renderer(player);
        return false;
    }
    snprintf(player->url, sizeof(player->url), "%s", url);
    snprintf(player->transport_policy, sizeof(player->transport_policy),
            "%s", use_youtube_parameters ?
            "googlevideo-parameters" : "renderer-default");
    return true;
}

bool bb10_media_player_load(bb10_media_player_t *player,
        const char *window_group, const char *url,
        char *error, size_t error_size)
{
    char parameter_error[192];
    char fallback_error[192];
    char download_error[192];

    if (error && error_size)
        error[0] = '\0';
    if (!player || !media_group_is_safe(window_group) ||
            !media_url_is_safe(url)) {
        errno = EINVAL;
        media_set_error(error, error_size, "arguments", NULL);
        return false;
    }
    if (bb10_media_player_has_url(player, url))
        return true;

    media_close_context(player);
    if (!media_url_needs_youtube_parameters(url))
        return media_player_load_once(player, window_group, url, false,
                error, error_size);

    parameter_error[0] = '\0';
    if (media_player_load_once(player, window_group, url, true,
                parameter_error, sizeof(parameter_error)))
        return true;

    /* QNX's older curl input plug-in does not accept every modern option on
     * every device image. Recreate the context and retry the signed URL with
     * the renderer defaults; generic MP4 never pays for this path. */
    if (media_player_load_once(player, window_group, url, false,
                error, error_size)) {
        snprintf(player->transport_policy,
                sizeof(player->transport_policy),
                "googlevideo-default-fallback");
        return true;
    }
    snprintf(fallback_error, sizeof(fallback_error), "%s",
            error && error[0] ? error : "unknown");
    download_error[0] = '\0';
    if (bb10_media_download_start(player->download, url,
                download_error, sizeof(download_error))) {
        snprintf(player->url, sizeof(player->url), "%s", url);
        snprintf(player->pending_window_group,
                sizeof(player->pending_window_group), "%s", window_group);
        snprintf(player->transport_policy,
                sizeof(player->transport_policy),
                "googlevideo-download-pending");
        player->download_bytes = 0;
        player->play_when_ready = false;
        if (error && error_size)
            error[0] = '\0';
        return true;
    }
    if (error && error_size) {
        snprintf(error, error_size,
                "params=%.48s;fallback=%.48s;download=%.48s",
                parameter_error, fallback_error,
                download_error[0] ? download_error : "unavailable");
    }
    return false;
}

bool bb10_media_player_play(bb10_media_player_t *player,
        char *error, size_t error_size)
{
    bb10_media_download_state_t download_state;

    if (error && error_size)
        error[0] = '\0';
    if (!player) {
        errno = EINVAL;
        media_set_error(error, error_size, "play-state", NULL);
        return false;
    }
    download_state = bb10_media_download_state(player->download);
    if (download_state == BB10_MEDIA_DOWNLOAD_ACTIVE ||
            download_state == BB10_MEDIA_DOWNLOAD_READY) {
        player->play_when_ready = true;
        return true;
    }
    if (!player->context) {
        errno = EINVAL;
        media_set_error(error, error_size, "play-state", NULL);
        return false;
    }
    if (mmr_play(player->context) != 0) {
        media_set_error(error, error_size, "play", player->context);
        return false;
    }
    return true;
}

bool bb10_media_player_pause(bb10_media_player_t *player,
        char *error, size_t error_size)
{
    bb10_media_download_state_t download_state;

    if (error && error_size)
        error[0] = '\0';
    if (!player) {
        errno = EINVAL;
        media_set_error(error, error_size, "pause-state", NULL);
        return false;
    }
    download_state = bb10_media_download_state(player->download);
    if (download_state == BB10_MEDIA_DOWNLOAD_ACTIVE ||
            download_state == BB10_MEDIA_DOWNLOAD_READY) {
        player->play_when_ready = false;
        return true;
    }
    if (!player->context) {
        errno = EINVAL;
        media_set_error(error, error_size, "pause-state", NULL);
        return false;
    }
    if (mmr_speed_set(player->context, 0) != 0) {
        media_set_error(error, error_size, "pause", player->context);
        return false;
    }
    return true;
}

void bb10_media_player_stop(bb10_media_player_t *player)
{
    media_close_context(player);
}

static int media_finish_download(bb10_media_player_t *player,
        bb10_media_event_t *event, char *error, size_t error_size)
{
    bb10_media_download_state_t state =
        bb10_media_download_state(player->download);
    char path[BB10_MEDIA_LOCAL_PATH_MAX];
    char download_error[192];
    char remote_url[BB10_MEDIA_URL_MAX];
    char window_group[80];
    char input_uri[BB10_MEDIA_LOCAL_PATH_MAX + 16];
    uint64_t bytes = 0;

    if (state == BB10_MEDIA_DOWNLOAD_ACTIVE) {
        player->download_bytes =
            bb10_media_download_bytes(player->download);
        return 0;
    }
    if (state != BB10_MEDIA_DOWNLOAD_READY &&
            state != BB10_MEDIA_DOWNLOAD_FAILED)
        return player->context ? 1 : 0;

    path[0] = '\0';
    download_error[0] = '\0';
    if (!bb10_media_download_take(player->download,
                path, sizeof(path), &bytes,
                download_error, sizeof(download_error))) {
        snprintf(player->transport_policy,
                sizeof(player->transport_policy),
                "googlevideo-download-failed");
        snprintf(error, error_size, "download:%s",
                download_error[0] ? download_error : "unknown");
        event->kind = BB10_MEDIA_EVENT_ERROR;
        event->error_code = MMR_ERROR_MEDIA_UNAVAILABLE;
        return -1;
    }
    snprintf(remote_url, sizeof(remote_url), "%s", player->url);
    snprintf(window_group, sizeof(window_group), "%s",
            player->pending_window_group);
    if (snprintf(input_uri, sizeof(input_uri), "file://%s", path) >=
            (int)sizeof(input_uri)) {
        (void)unlink(path);
        snprintf(error, error_size, "download:path-too-long");
        event->kind = BB10_MEDIA_EVENT_ERROR;
        event->error_code = MMR_ERROR_MEDIA_UNAVAILABLE;
        return -1;
    }
    if (!media_player_load_once(player, window_group, input_uri, false,
                error, error_size)) {
        (void)unlink(path);
        snprintf(player->transport_policy,
                sizeof(player->transport_policy),
                "googlevideo-local-attach-failed");
        event->kind = BB10_MEDIA_EVENT_ERROR;
        event->error_code = MMR_ERROR_MEDIA_UNAVAILABLE;
        return -1;
    }
    snprintf(player->url, sizeof(player->url), "%s", remote_url);
    snprintf(player->local_media_path, sizeof(player->local_media_path),
            "%s", path);
    snprintf(player->transport_policy,
            sizeof(player->transport_policy),
            "googlevideo-libsoup-local");
    player->download_bytes = bytes;
    player->pending_window_group[0] = '\0';
    if (player->play_when_ready && mmr_play(player->context) != 0) {
        media_set_error(error, error_size,
                "downloaded-play", player->context);
        event->kind = BB10_MEDIA_EVENT_ERROR;
        event->error_code = MMR_ERROR_MEDIA_UNAVAILABLE;
        return -1;
    }
    return 1;
}

int bb10_media_player_poll(bb10_media_player_t *player,
        bb10_media_event_t *event, char *error, size_t error_size)
{
    const mmr_event_t *renderer_event;

    if (event)
        memset(event, 0, sizeof(*event));
    if (error && error_size)
        error[0] = '\0';
    if (!player || !event)
        return 0;
    {
        int download_result = media_finish_download(player, event,
                error, error_size);

        if (download_result < 0)
            return -1;
        if (!player->context)
            return 0;
    }
    renderer_event = mmr_event_get(player->context);
    if (!renderer_event) {
        media_set_error(error, error_size, "event-get", player->context);
        event->kind = BB10_MEDIA_EVENT_ERROR;
        return -1;
    }
    if (renderer_event->type == MMR_EVENT_NONE)
        return 0;

    event->renderer_event_type = (int)renderer_event->type;
    event->renderer_state = (int)renderer_event->state;
    event->speed = renderer_event->speed;
    if (renderer_event->pos_str)
        snprintf(event->position, sizeof(event->position), "%s",
                renderer_event->pos_str);
    if (renderer_event->type == MMR_EVENT_ERROR) {
        event->error_code = (unsigned int)
            renderer_event->details.error.info.error_code;
        event->kind = event->error_code == MMR_ERROR_NONE ?
            BB10_MEDIA_EVENT_ENDED : BB10_MEDIA_EVENT_ERROR;
    } else if (renderer_event->type == MMR_EVENT_STATE) {
        event->kind = BB10_MEDIA_EVENT_STATE;
    } else if (renderer_event->type == MMR_EVENT_STATUS) {
        event->kind = BB10_MEDIA_EVENT_STATUS;
    } else {
        event->kind = BB10_MEDIA_EVENT_STATE;
    }
    return 1;
}

bool bb10_media_player_is_loaded(const bb10_media_player_t *player)
{
    bb10_media_download_state_t state;

    if (!player || !player->url[0])
        return false;
    state = bb10_media_download_state(player->download);
    return player->context || state == BB10_MEDIA_DOWNLOAD_ACTIVE ||
        state == BB10_MEDIA_DOWNLOAD_READY ||
        state == BB10_MEDIA_DOWNLOAD_FAILED;
}

bool bb10_media_player_has_url(const bb10_media_player_t *player,
        const char *url)
{
    return bb10_media_player_is_loaded(player) && url &&
        strcmp(player->url, url) == 0;
}

const char *bb10_media_player_window_id(const bb10_media_player_t *player)
{
    return player && player->window_id[0] ? player->window_id : NULL;
}

const char *bb10_media_player_transport_policy(
        const bb10_media_player_t *player)
{
    return player && player->transport_policy[0] ?
        player->transport_policy : "none";
}

bool bb10_media_player_is_pending(const bb10_media_player_t *player)
{
    bb10_media_download_state_t state;

    if (!player)
        return false;
    state = bb10_media_download_state(player->download);
    return state == BB10_MEDIA_DOWNLOAD_ACTIVE ||
        state == BB10_MEDIA_DOWNLOAD_READY;
}

uint64_t bb10_media_player_download_bytes(
        const bb10_media_player_t *player)
{
    if (!player)
        return 0;
    if (bb10_media_player_is_pending(player))
        return bb10_media_download_bytes(player->download);
    return player->download_bytes;
}
