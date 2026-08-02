/*
 * Minimal BB10/QNX mm-renderer hardware playback probe.
 *
 * This is deliberately independent of WebKit.  It proves that the device can
 * open the exact URL, select its codecs, create a Screen video output in the
 * browser window group, and enter PLAYING before an engine build is attempted.
 */
#include <errno.h>
#include <mm/renderer.h>
#include <mm/renderer/events.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static void print_context_error(const char *operation, mmr_context_t *context)
{
    const mmr_error_info_t *info = context ? mmr_error_info(context) : NULL;

    if (info) {
        fprintf(stderr,
                "MMR_SMOKE_ERROR operation=%s errno=%d code=%u extra_type=%s extra_value=%lld extra_text=%s\n",
                operation, errno, (unsigned)info->error_code, info->extra_type,
                (long long)info->extra_value, info->extra_text);
    } else {
        fprintf(stderr, "MMR_SMOKE_ERROR operation=%s errno=%d message=%s\n",
                operation, errno, strerror(errno));
    }
}

static long long monotonic_ms(void)
{
    struct timespec value;

    if (clock_gettime(CLOCK_MONOTONIC, &value) != 0)
        return 0;
    return (long long)value.tv_sec * 1000LL + value.tv_nsec / 1000000LL;
}

int main(int argc, char **argv)
{
    mmr_connection_t *connection = NULL;
    mmr_context_t *context = NULL;
    char context_name[96];
    char video_output[512];
    const char *window_group;
    const char *input_url;
    int duration_seconds = 20;
    int video_output_id = -1;
    int audio_output_id = -1;
    int result = EXIT_FAILURE;
    int saw_playing = 0;
    long long deadline;

    if (argc < 3 || argc > 4) {
        fprintf(stderr, "usage: %s WINDOW_GROUP INPUT_URL [SECONDS]\n",
                argv[0]);
        return EXIT_FAILURE;
    }
    window_group = argv[1];
    input_url = argv[2];
    if (argc == 4) {
        duration_seconds = atoi(argv[3]);
        if (duration_seconds < 2 || duration_seconds > 300) {
            fprintf(stderr, "MMR_SMOKE_ERROR operation=arguments duration=%d\n",
                    duration_seconds);
            return EXIT_FAILURE;
        }
    }
    if (snprintf(context_name, sizeof(context_name),
                "bb10browser44-media-smoke-%ld", (long)getpid()) >=
            (int)sizeof(context_name) ||
            snprintf(video_output, sizeof(video_output),
                "screen:?wingrp=%s&winid=BB10Browser44-MediaSmoke-%ld",
                window_group, (long)getpid()) >= (int)sizeof(video_output)) {
        fprintf(stderr, "MMR_SMOKE_ERROR operation=arguments reason=too-long\n");
        return EXIT_FAILURE;
    }

    printf("MMR_SMOKE_BEGIN group=%s context=%s duration=%d url=%s\n",
            window_group, context_name, duration_seconds, input_url);
    fflush(stdout);

    connection = mmr_connect(NULL);
    if (!connection) {
        print_context_error("connect", NULL);
        goto cleanup;
    }
    context = mmr_context_create(connection, context_name, 0,
            S_IRUSR | S_IWUSR | S_IXUSR);
    if (!context) {
        print_context_error("context-create", NULL);
        goto cleanup;
    }
    video_output_id = mmr_output_attach(context, video_output, "video");
    if (video_output_id < 0) {
        print_context_error("video-output-attach", context);
        goto cleanup;
    }
    audio_output_id = mmr_output_attach(context, "audio:default", "audio");
    if (audio_output_id < 0) {
        print_context_error("audio-output-attach", context);
        goto cleanup;
    }
    if (mmr_input_attach(context, input_url, "track") != 0) {
        print_context_error("input-attach", context);
        goto cleanup;
    }
    if (mmr_play(context) != 0) {
        print_context_error("play", context);
        goto cleanup;
    }

    deadline = monotonic_ms() + (long long)duration_seconds * 1000LL;
    while (monotonic_ms() < deadline) {
        const mmr_event_t *event = mmr_event_get(context);

        if (!event) {
            print_context_error("event-get", context);
            goto cleanup;
        }
        if (event->type != MMR_EVENT_NONE) {
            printf("MMR_SMOKE_EVENT type=%d state=%d speed=%d position=%s object=%s\n",
                    (int)event->type, (int)event->state, event->speed,
                    event->pos_str ? event->pos_str : "-",
                    event->objname ? event->objname : "-");
            fflush(stdout);
        }
        if (event->state == MMR_STATE_PLAYING && event->speed != 0)
            saw_playing = 1;
        if (event->type == MMR_EVENT_ERROR) {
            fprintf(stderr,
                    "MMR_SMOKE_PLAYBACK_ERROR code=%u extra_type=%s extra_value=%lld extra_text=%s\n",
                    (unsigned)event->details.error.info.error_code,
                    event->details.error.info.extra_type,
                    (long long)event->details.error.info.extra_value,
                    event->details.error.info.extra_text);
            goto cleanup;
        }
        usleep(20000);
    }
    if (!saw_playing) {
        fprintf(stderr, "MMR_SMOKE_ERROR operation=verify reason=no-playing-event\n");
        goto cleanup;
    }
    printf("MMR_SMOKE_OK video_output=%d audio_output=%d playing=1\n",
            video_output_id, audio_output_id);
    result = EXIT_SUCCESS;

cleanup:
    if (context) {
        (void)mmr_stop(context);
        (void)mmr_context_destroy(context);
        context = NULL;
    }
    if (connection)
        mmr_disconnect(connection);
    return result;
}
