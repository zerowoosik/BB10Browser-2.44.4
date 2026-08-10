/*
 * Explicit BB10 final-display capture probe.
 *
 * This uses the public BPS Screen Capture service and therefore requires the
 * use_camera_desktop permission in its temporary BAR descriptor. It writes
 * one camera-roll PNG and one status log, then exits.
 */

#include <bps/bps.h>
#include <bps/screencapture.h>
#include <screen/screen.h>

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define RESULT_PATH "/dev/shmem/b237-engine-stopped-capture.log"

static int request_display_on(void)
{
    screen_context_t context = NULL;
    screen_display_t display = NULL;
    screen_display_t *displays = NULL;
    int display_count = 0;
    int power_mode = SCREEN_POWER_MODE_ON;
    int rc = -1;

    if (screen_create_context(&context, SCREEN_POWER_MANAGER_CONTEXT) != 0)
        goto out;
    if (screen_get_context_property_iv(context,
            SCREEN_PROPERTY_DISPLAY_COUNT, &display_count) != 0 ||
            display_count != 1)
        goto out;
    displays = calloc((size_t)display_count, sizeof(*displays));
    if (!displays)
        goto out;
    if (screen_get_context_property_pv(context, SCREEN_PROPERTY_DISPLAYS,
            (void **)displays) != 0)
        goto out;
    display = displays[0];
    if (screen_set_display_property_iv(display, SCREEN_PROPERTY_POWER_MODE,
            &power_mode) != 0 || screen_flush_context(context, 0) != 0)
        goto out;
    rc = 0;

out:
    free(displays);
    if (context)
        screen_destroy_context(context);
    return rc;
}

int main(void)
{
    screencapture_result_t *capture_result = NULL;
    const char *saved_path = NULL;
    const char *error_message = NULL;
    FILE *result = fopen(RESULT_PATH, "w");
    int capture_error = 0;
    int rc;

    if (!result)
        return 10;
    rc = request_display_on();
    fprintf(result, "DISPLAY_ON_RESULT status=%s errno=%d message=%s\n",
        rc == 0 ? "pass" : "error", errno, strerror(errno));
    if (rc == 0)
        usleep(750000);
    if (bps_initialize() != BPS_SUCCESS) {
        fprintf(result, "SCREENSHOT_RESULT status=error stage=bps-init "
            "errno=%d message=%s\n", errno, strerror(errno));
        fclose(result);
        return 11;
    }
    /* Let the BB10 service choose a valid camera-roll path. Passing a custom
     * absolute shared path is rejected as CAMERA_EINVAL on 10.3.3. */
    rc = screencapture_grab(NULL, SCREENCAPTURE_FORMAT_PNG, &capture_result);
    if (capture_result) {
        capture_error = screencapture_result_get_error_code(capture_result);
        error_message = screencapture_result_get_error_message(capture_result);
        saved_path = screencapture_result_get_filename(capture_result);
    }
    if (rc == BPS_SUCCESS) {
        fprintf(result, "SCREENSHOT_RESULT status=pass path=%s\n",
            saved_path ? saved_path : "camera-roll-path-unreported");
    } else {
        fprintf(result,
            "SCREENSHOT_RESULT status=error stage=grab rc=%d errno=%d "
            "capture_error=%d message=%s\n",
            rc, errno, capture_error,
            error_message ? error_message : strerror(errno));
    }
    if (capture_result)
        (void)screencapture_destroy_result(capture_result);
    bps_shutdown();
    if (fclose(result) != 0)
        return 12;
    return rc == BPS_SUCCESS ? 0 : 13;
}
