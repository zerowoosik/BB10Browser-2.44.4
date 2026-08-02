#ifndef BB10_MEDIA_QNX_H
#define BB10_MEDIA_QNX_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef struct bb10_media_player bb10_media_player_t;

typedef enum {
    BB10_MEDIA_EVENT_NONE = 0,
    BB10_MEDIA_EVENT_STATE,
    BB10_MEDIA_EVENT_STATUS,
    BB10_MEDIA_EVENT_ENDED,
    BB10_MEDIA_EVENT_ERROR
} bb10_media_event_kind_t;

typedef struct {
    bb10_media_event_kind_t kind;
    int renderer_event_type;
    int renderer_state;
    int speed;
    unsigned int error_code;
    char position[64];
} bb10_media_event_t;

bb10_media_player_t *bb10_media_player_create(void);
void bb10_media_player_destroy(bb10_media_player_t *player);

bool bb10_media_player_load(bb10_media_player_t *player,
        const char *window_group, const char *url,
        char *error, size_t error_size);
bool bb10_media_player_play(bb10_media_player_t *player,
        char *error, size_t error_size);
bool bb10_media_player_pause(bb10_media_player_t *player,
        char *error, size_t error_size);
void bb10_media_player_stop(bb10_media_player_t *player);

int bb10_media_player_poll(bb10_media_player_t *player,
        bb10_media_event_t *event, char *error, size_t error_size);
bool bb10_media_player_is_loaded(const bb10_media_player_t *player);
bool bb10_media_player_has_url(const bb10_media_player_t *player,
        const char *url);
const char *bb10_media_player_window_id(const bb10_media_player_t *player);
const char *bb10_media_player_transport_policy(
        const bb10_media_player_t *player);
bool bb10_media_player_is_pending(const bb10_media_player_t *player);
uint64_t bb10_media_player_download_bytes(
        const bb10_media_player_t *player);

#endif
