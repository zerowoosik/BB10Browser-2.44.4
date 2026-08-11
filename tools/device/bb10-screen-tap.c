#include <screen/screen.h>

#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <unistd.h>

static int parse_positive_int(const char *text, int minimum, int maximum,
        const char *name)
{
    char *end = NULL;
    long value;

    errno = 0;
    value = strtol(text, &end, 10);
    if (errno || !end || *end || value < minimum || value > maximum) {
        fprintf(stderr, "invalid %s: %s\n", name, text ? text : "(null)");
        exit(64);
    }
    return (int)value;
}

static int set_iv(screen_event_t event, int property, const int *value,
        const char *name)
{
    if (screen_set_event_property_iv(event, property, value) == 0)
        return 0;
    fprintf(stderr, "screen_set_event_property_iv failed property=%s "
            "errno=%d error=%s\n", name, errno, strerror(errno));
    return -1;
}

static int send_touch(screen_context_t context, screen_event_t event,
        pid_t pid, int type, int x, int y, int sequence, int pressed)
{
    int position[2] = { x, y };
    int contact_size[2] = { 1, 1 };
    int touch_id = 0;
    int pressure = pressed ? 1 : 0;
    int touch_type = SCREEN_TOUCH_FINGER;
    int buttons = pressed ? 1 : 0;

    if (set_iv(event, SCREEN_PROPERTY_TYPE, &type, "type") ||
            set_iv(event, SCREEN_PROPERTY_POSITION, position, "position") ||
            set_iv(event, SCREEN_PROPERTY_SOURCE_POSITION, position,
                "source-position") ||
            set_iv(event, SCREEN_PROPERTY_SIZE, contact_size, "size") ||
            set_iv(event, SCREEN_PROPERTY_SOURCE_SIZE, contact_size,
                "source-size") ||
            set_iv(event, SCREEN_PROPERTY_TOUCH_ID, &touch_id, "touch-id") ||
            set_iv(event, SCREEN_PROPERTY_TOUCH_PRESSURE, &pressure,
                "touch-pressure") ||
            set_iv(event, SCREEN_PROPERTY_TOUCH_TYPE, &touch_type,
                "touch-type") ||
            set_iv(event, SCREEN_PROPERTY_BUTTONS, &buttons, "buttons") ||
            set_iv(event, SCREEN_PROPERTY_SEQUENCE_ID, &sequence,
                "sequence-id"))
        return -1;

    if (screen_send_event(context, event, pid) != 0) {
        fprintf(stderr, "screen_send_event failed type=%d pid=%ld errno=%d "
                "error=%s\n", type, (long)pid, errno, strerror(errno));
        return -1;
    }
    return 0;
}

int main(int argc, char **argv)
{
    screen_context_t context = NULL;
    screen_event_t event = NULL;
    int pid_value;
    int x;
    int y;
    int result = 1;

    if (argc != 4) {
        fprintf(stderr, "usage: %s PID X Y\n", argv[0]);
        return 64;
    }
    pid_value = parse_positive_int(argv[1], 2, INT_MAX, "pid");
    x = parse_positive_int(argv[2], 0, 8191, "x");
    y = parse_positive_int(argv[3], 0, 8191, "y");

    if (screen_create_context(&context, SCREEN_INPUT_PROVIDER_CONTEXT) != 0) {
        fprintf(stderr, "screen_create_context failed errno=%d error=%s\n",
                errno, strerror(errno));
        goto done;
    }
    if (screen_create_event(&event) != 0) {
        fprintf(stderr, "screen_create_event failed errno=%d error=%s\n",
                errno, strerror(errno));
        goto done;
    }
    if (send_touch(context, event, (pid_t)pid_value,
                SCREEN_EVENT_MTOUCH_TOUCH, x, y, 1, 1) != 0)
        goto done;
    usleep(80000);
    if (send_touch(context, event, (pid_t)pid_value,
                SCREEN_EVENT_MTOUCH_RELEASE, x, y, 2, 0) != 0)
        goto done;

    printf("BB10_SCREEN_TAP_OK pid=%d x=%d y=%d transport=screen-send-event\n",
            pid_value, x, y);
    result = 0;

done:
    if (event)
        screen_destroy_event(event);
    if (context)
        screen_destroy_context(context);
    return result;
}
