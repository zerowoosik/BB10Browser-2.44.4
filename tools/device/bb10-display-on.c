#include <screen/screen.h>

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int fail(const char *operation)
{
    fprintf(stderr, "%s failed: errno=%d (%s)\n",
            operation, errno, strerror(errno));
    return 1;
}

int main(void)
{
    screen_context_t context = NULL;
    screen_display_t *displays = NULL;
    int display_count = 0;
    int index = 0;
    int mode = SCREEN_POWER_MODE_ON;
    int rc = 1;

    if (screen_create_context(&context, SCREEN_POWER_MANAGER_CONTEXT) != 0)
        return fail("screen_create_context(POWER_MANAGER)");

    if (screen_get_context_property_iv(context,
            SCREEN_PROPERTY_DISPLAY_COUNT, &display_count) != 0) {
        fail("screen_get_context_property_iv(DISPLAY_COUNT)");
        goto out;
    }
    if (display_count < 1) {
        fprintf(stderr, "expected at least one Screen display\n");
        goto out;
    }

    displays = calloc((size_t)display_count, sizeof(*displays));
    if (!displays) {
        fail("calloc(displays)");
        goto out;
    }
    if (screen_get_context_property_pv(context, SCREEN_PROPERTY_DISPLAYS,
            (void **)displays) != 0) {
        fail("screen_get_context_property_pv(DISPLAYS)");
        goto out;
    }
    for (index = 0; index < display_count; index++) {
        if (screen_set_display_property_iv(displays[index],
                SCREEN_PROPERTY_POWER_MODE, &mode) != 0) {
            fail("screen_set_display_property_iv(POWER_MODE_ON)");
            goto out;
        }
    }
    if (screen_flush_context(context, 0) != 0) {
        fail("screen_flush_context");
        goto out;
    }

    printf("DISPLAY_ON_OK displays=%d mode=%d\n", display_count, mode);
    rc = 0;

out:
    free(displays);
    if (context)
        screen_destroy_context(context);
    return rc;
}
