#ifndef BB10_MEDIA_DOWNLOAD_QNX_H
#define BB10_MEDIA_DOWNLOAD_QNX_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct bb10_media_download bb10_media_download_t;

typedef enum {
    BB10_MEDIA_DOWNLOAD_IDLE = 0,
    BB10_MEDIA_DOWNLOAD_ACTIVE,
    BB10_MEDIA_DOWNLOAD_READY,
    BB10_MEDIA_DOWNLOAD_FAILED
} bb10_media_download_state_t;

bb10_media_download_t *bb10_media_download_create(void);
void bb10_media_download_destroy(bb10_media_download_t *download);
void bb10_media_download_cancel(bb10_media_download_t *download);

bool bb10_media_download_start(bb10_media_download_t *download,
        const char *url, char *error, size_t error_size);
bb10_media_download_state_t bb10_media_download_state(
        bb10_media_download_t *download);
uint64_t bb10_media_download_bytes(bb10_media_download_t *download);

/* Joins a completed worker. READY transfers ownership of the RAM-file path
 * to the caller; FAILED returns the bounded diagnostic and removes a partial
 * file. ACTIVE is not consumable. */
bool bb10_media_download_take(bb10_media_download_t *download,
        char *path, size_t path_size, uint64_t *bytes,
        char *error, size_t error_size);

#endif
