/*
 * Bounded Googlevideo HTTPS fallback for the BB10 media bridge.
 *
 * The device mm-renderer uses an older private HTTP plug-in which cannot open
 * current signed Googlevideo URLs. The bundled WebKit runtime already ships
 * libsoup 3, GIO's OpenSSL module, OpenSSL 1.1 and an audited CA bundle. A
 * worker therefore downloads only the selected progressive MP4 into RAM;
 * mm-renderer still owns H.264/AAC decoding and the Screen output.
 */
#include "media_download_qnx.h"

#include <errno.h>
#include <fcntl.h>
#include <gio/gio.h>
#include <libsoup/soup.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

#define BB10_MEDIA_DOWNLOAD_URL_MAX 4096
#define BB10_MEDIA_DOWNLOAD_PATH_MAX 192
#define BB10_MEDIA_DOWNLOAD_ERROR_MAX 192
#define BB10_MEDIA_DOWNLOAD_CHUNK (64U * 1024U)
#define BB10_MEDIA_DOWNLOAD_LIMIT (192ULL * 1024ULL * 1024ULL)

struct bb10_media_download {
    pthread_mutex_t mutex;
    pthread_t thread;
    bool thread_started;
    unsigned int sequence;
    bb10_media_download_state_t state;
    GCancellable *cancellable;
    uint64_t bytes;
    char url[BB10_MEDIA_DOWNLOAD_URL_MAX];
    char path[BB10_MEDIA_DOWNLOAD_PATH_MAX];
    char error[BB10_MEDIA_DOWNLOAD_ERROR_MAX];
};

static const char g_bb10_media_download_contract[] __attribute__((used)) =
    "BB10_QNX_MEDIA_DOWNLOAD_V2";

typedef struct {
    const char *name;
    const char *referer;
    const char *origin;
    bool range_request;
    bool fetch_metadata;
} bb10_media_request_profile_t;

static const bb10_media_request_profile_t g_media_request_profiles[] = {
    {
        "mweb-range",
        "https://m.youtube.com/",
        "https://m.youtube.com",
        true,
        true
    },
    {
        "web-range",
        "https://www.youtube.com/",
        "https://www.youtube.com",
        true,
        true
    },
    {
        "mweb-range-no-origin",
        "https://m.youtube.com/",
        NULL,
        true,
        false
    },
    {
        "legacy-web",
        "https://www.youtube.com/",
        NULL,
        false,
        false
    }
};

static void download_copy_text(char *target, size_t target_size,
        const char *value)
{
    if (!target || !target_size)
        return;
    snprintf(target, target_size, "%s", value ? value : "");
}

static void download_finish(bb10_media_download_t *download,
        bb10_media_download_state_t state, uint64_t bytes,
        const char *stage, int code)
{
    pthread_mutex_lock(&download->mutex);
    download->bytes = bytes;
    download->state = state;
    if (state == BB10_MEDIA_DOWNLOAD_FAILED) {
        snprintf(download->error, sizeof(download->error),
                "%s:code=%d:bytes=%llu",
                stage ? stage : "unknown", code,
                (unsigned long long)bytes);
    } else {
        download->error[0] = '\0';
    }
    pthread_mutex_unlock(&download->mutex);
}

static bool download_write_all(int fd, const unsigned char *buffer,
        size_t length)
{
    size_t offset = 0;

    while (offset < length) {
        ssize_t written = write(fd, buffer + offset, length - offset);

        if (written > 0) {
            offset += (size_t)written;
            continue;
        }
        if (written < 0 && errno == EINTR)
            continue;
        return false;
    }
    return true;
}

static SoupMessage *download_message_new(const char *url,
        const bb10_media_request_profile_t *profile)
{
    SoupMessage *message = soup_message_new("GET", url);
    SoupMessageHeaders *headers;

    if (!message || !profile)
        return message;
    headers = soup_message_get_request_headers(message);
    soup_message_headers_replace(headers, "Accept",
            "video/mp4,video/*;q=0.9,*/*;q=0.5");
    soup_message_headers_replace(headers, "Referer", profile->referer);
    if (profile->origin)
        soup_message_headers_replace(headers, "Origin", profile->origin);
    if (profile->range_request) {
        soup_message_headers_replace(headers, "Range", "bytes=0-");
        soup_message_headers_replace(headers, "Accept-Encoding", "identity");
    }
    if (profile->fetch_metadata) {
        soup_message_headers_replace(headers, "Sec-Fetch-Dest", "video");
        soup_message_headers_replace(headers, "Sec-Fetch-Mode", "no-cors");
        soup_message_headers_replace(headers, "Sec-Fetch-Site", "cross-site");
    }
    return message;
}

static void *download_thread_main(void *opaque)
{
    static const char user_agent[] =
        "Mozilla/5.0 (iPhone; CPU iPhone OS 16_6 like Mac OS X) "
        "AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 "
        "Mobile/15E148 Safari/604.1";
    bb10_media_download_t *download = opaque;
    SoupSession *session = NULL;
    SoupMessage *message = NULL;
    GInputStream *stream = NULL;
    GTlsDatabase *tls_database = NULL;
    GError *glib_error = NULL;
    unsigned char *buffer = NULL;
    const char *ca_file;
    int fd = -1;
    uint64_t total = 0;
    const char *failure_stage = "setup";
    char failure_stage_buffer[64];
    int failure_code = 0;
    unsigned int request_index;

    session = soup_session_new();
    if (!session) {
        failure_stage = "session";
        failure_code = ENOMEM;
        goto failed;
    }
    g_object_set(G_OBJECT(session),
            "user-agent", user_agent,
            "timeout", 45U,
            (void *)0);
    ca_file = getenv("BB10_MEDIA_CAINFO");
    if (ca_file && ca_file[0]) {
        tls_database = g_tls_file_database_new(ca_file, &glib_error);
        if (!tls_database) {
            failure_stage = "tls-database";
            failure_code = glib_error ? glib_error->code : EIO;
            goto failed;
        }
        g_object_set(G_OBJECT(session),
                "tls-database", tls_database, (void *)0);
    }
    for (request_index = 0;
            request_index < sizeof(g_media_request_profiles) /
                sizeof(g_media_request_profiles[0]);
            ++request_index) {
        const bb10_media_request_profile_t *profile =
            &g_media_request_profiles[request_index];
        unsigned int status;
        goffset content_length;

        if (glib_error) {
            g_error_free(glib_error);
            glib_error = NULL;
        }
        message = download_message_new(download->url, profile);
        if (!message) {
            failure_stage = "message";
            failure_code = EINVAL;
            goto failed;
        }
        stream = soup_session_send(session, message,
                download->cancellable, &glib_error);
        if (!stream) {
            failure_stage = "send";
            failure_code = glib_error ? glib_error->code : EIO;
            goto failed;
        }
        status = soup_message_get_status(message);
        content_length = soup_message_headers_get_content_length(
                soup_message_get_response_headers(message));
        if (status >= 200 && status < 300) {
            if (content_length > (goffset)BB10_MEDIA_DOWNLOAD_LIMIT) {
                failure_stage = "content-length";
                failure_code = EFBIG;
                goto failed;
            }
            break;
        }
        (void)g_input_stream_close(stream, NULL, NULL);
        g_object_unref(stream);
        stream = NULL;
        g_object_unref(message);
        message = NULL;
        snprintf(failure_stage_buffer, sizeof(failure_stage_buffer),
                "http-status-%s", profile->name);
        failure_stage = failure_stage_buffer;
        failure_code = (int)status;
        if (status != 403 && status != 429)
            goto failed;
    }
    if (!stream) {
        if (!failure_code)
            failure_code = EIO;
        goto failed;
    }
    fd = open(download->path, O_CREAT | O_TRUNC | O_WRONLY,
            S_IRUSR | S_IWUSR | S_IRGRP | S_IROTH);
    if (fd < 0) {
        failure_stage = "open";
        failure_code = errno;
        goto failed;
    }
    buffer = malloc(BB10_MEDIA_DOWNLOAD_CHUNK);
    if (!buffer) {
        failure_stage = "buffer";
        failure_code = ENOMEM;
        goto failed;
    }
    for (;;) {
        gssize received = g_input_stream_read(stream, buffer,
                BB10_MEDIA_DOWNLOAD_CHUNK, download->cancellable,
                &glib_error);

        if (received == 0)
            break;
        if (received < 0) {
            failure_stage = "read";
            failure_code = glib_error ? glib_error->code : EIO;
            goto failed;
        }
        if (total + (uint64_t)received > BB10_MEDIA_DOWNLOAD_LIMIT) {
            failure_stage = "size-limit";
            failure_code = EFBIG;
            goto failed;
        }
        if (!download_write_all(fd, buffer, (size_t)received)) {
            failure_stage = "write";
            failure_code = errno ? errno : EIO;
            goto failed;
        }
        total += (uint64_t)received;
        pthread_mutex_lock(&download->mutex);
        download->bytes = total;
        pthread_mutex_unlock(&download->mutex);
    }
    if (total < 1024U) {
        failure_stage = "short-file";
        failure_code = EIO;
        goto failed;
    }
    close(fd);
    fd = -1;
    (void)g_input_stream_close(stream, NULL, NULL);
    download_finish(download, BB10_MEDIA_DOWNLOAD_READY,
            total, NULL, 0);
    goto cleanup;

failed:
    if (fd >= 0)
        close(fd);
    (void)unlink(download->path);
    download_finish(download, BB10_MEDIA_DOWNLOAD_FAILED,
            total, failure_stage, failure_code);

cleanup:
    free(buffer);
    if (stream)
        g_object_unref(stream);
    if (message)
        g_object_unref(message);
    if (tls_database)
        g_object_unref(tls_database);
    if (session)
        g_object_unref(session);
    if (glib_error)
        g_error_free(glib_error);
    return NULL;
}

bb10_media_download_t *bb10_media_download_create(void)
{
    bb10_media_download_t *download = calloc(1, sizeof(*download));

    if (!download)
        return NULL;
    if (pthread_mutex_init(&download->mutex, NULL) != 0) {
        free(download);
        return NULL;
    }
    if (!g_bb10_media_download_contract[0])
        abort();
    return download;
}

void bb10_media_download_cancel(bb10_media_download_t *download)
{
    GCancellable *cancellable = NULL;
    bool join_thread = false;
    char path[BB10_MEDIA_DOWNLOAD_PATH_MAX];

    if (!download)
        return;
    path[0] = '\0';
    pthread_mutex_lock(&download->mutex);
    join_thread = download->thread_started;
    if (download->cancellable)
        cancellable = g_object_ref(download->cancellable);
    download_copy_text(path, sizeof(path), download->path);
    pthread_mutex_unlock(&download->mutex);
    if (cancellable) {
        g_cancellable_cancel(cancellable);
        g_object_unref(cancellable);
    }
    if (join_thread)
        (void)pthread_join(download->thread, NULL);
    pthread_mutex_lock(&download->mutex);
    if (download->cancellable) {
        g_object_unref(download->cancellable);
        download->cancellable = NULL;
    }
    download->thread_started = false;
    download->state = BB10_MEDIA_DOWNLOAD_IDLE;
    download->bytes = 0;
    download->url[0] = '\0';
    download->path[0] = '\0';
    download->error[0] = '\0';
    pthread_mutex_unlock(&download->mutex);
    if (path[0])
        (void)unlink(path);
}

void bb10_media_download_destroy(bb10_media_download_t *download)
{
    if (!download)
        return;
    bb10_media_download_cancel(download);
    pthread_mutex_destroy(&download->mutex);
    memset(download, 0, sizeof(*download));
    free(download);
}

bool bb10_media_download_start(bb10_media_download_t *download,
        const char *url, char *error, size_t error_size)
{
    int thread_error;

    if (error && error_size)
        error[0] = '\0';
    if (!download || !url || !url[0] ||
            strlen(url) >= sizeof(download->url)) {
        download_copy_text(error, error_size, "download-arguments");
        return false;
    }
    bb10_media_download_cancel(download);
    pthread_mutex_lock(&download->mutex);
    download->sequence++;
    if (!download->sequence)
        download->sequence = 1;
    download_copy_text(download->url, sizeof(download->url), url);
    snprintf(download->path, sizeof(download->path),
            "/dev/shmem/bb10browser44-googlevideo-%ld-%u.mp4",
            (long)getpid(), download->sequence);
    download->cancellable = g_cancellable_new();
    if (!download->cancellable) {
        download->url[0] = '\0';
        download->path[0] = '\0';
        pthread_mutex_unlock(&download->mutex);
        download_copy_text(error, error_size, "download-cancellable");
        return false;
    }
    download->state = BB10_MEDIA_DOWNLOAD_ACTIVE;
    download->bytes = 0;
    download->error[0] = '\0';
    pthread_mutex_unlock(&download->mutex);

    thread_error = pthread_create(&download->thread, NULL,
            download_thread_main, download);
    if (thread_error != 0) {
        pthread_mutex_lock(&download->mutex);
        g_object_unref(download->cancellable);
        download->cancellable = NULL;
        download->state = BB10_MEDIA_DOWNLOAD_IDLE;
        download->url[0] = '\0';
        download->path[0] = '\0';
        pthread_mutex_unlock(&download->mutex);
        snprintf(error, error_size, "download-thread:code=%d",
                thread_error);
        return false;
    }
    pthread_mutex_lock(&download->mutex);
    download->thread_started = true;
    pthread_mutex_unlock(&download->mutex);
    return true;
}

bb10_media_download_state_t bb10_media_download_state(
        bb10_media_download_t *download)
{
    bb10_media_download_state_t state;

    if (!download)
        return BB10_MEDIA_DOWNLOAD_IDLE;
    pthread_mutex_lock(&download->mutex);
    state = download->state;
    pthread_mutex_unlock(&download->mutex);
    return state;
}

uint64_t bb10_media_download_bytes(bb10_media_download_t *download)
{
    uint64_t bytes;

    if (!download)
        return 0;
    pthread_mutex_lock(&download->mutex);
    bytes = download->bytes;
    pthread_mutex_unlock(&download->mutex);
    return bytes;
}

bool bb10_media_download_take(bb10_media_download_t *download,
        char *path, size_t path_size, uint64_t *bytes,
        char *error, size_t error_size)
{
    bb10_media_download_state_t state;
    bool join_thread;
    char failed_path[BB10_MEDIA_DOWNLOAD_PATH_MAX];

    if (path && path_size)
        path[0] = '\0';
    if (bytes)
        *bytes = 0;
    if (error && error_size)
        error[0] = '\0';
    if (!download)
        return false;
    failed_path[0] = '\0';
    pthread_mutex_lock(&download->mutex);
    state = download->state;
    join_thread = download->thread_started;
    pthread_mutex_unlock(&download->mutex);
    if (state != BB10_MEDIA_DOWNLOAD_READY &&
            state != BB10_MEDIA_DOWNLOAD_FAILED)
        return false;
    if (join_thread)
        (void)pthread_join(download->thread, NULL);

    pthread_mutex_lock(&download->mutex);
    state = download->state;
    if (bytes)
        *bytes = download->bytes;
    if (state == BB10_MEDIA_DOWNLOAD_READY) {
        download_copy_text(path, path_size, download->path);
    } else {
        download_copy_text(error, error_size, download->error);
        download_copy_text(failed_path, sizeof(failed_path), download->path);
    }
    if (download->cancellable) {
        g_object_unref(download->cancellable);
        download->cancellable = NULL;
    }
    download->thread_started = false;
    download->state = BB10_MEDIA_DOWNLOAD_IDLE;
    download->bytes = 0;
    download->url[0] = '\0';
    download->path[0] = '\0';
    download->error[0] = '\0';
    pthread_mutex_unlock(&download->mutex);
    if (failed_path[0])
        (void)unlink(failed_path);
    return state == BB10_MEDIA_DOWNLOAD_READY;
}
