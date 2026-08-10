/*
 * Explicit BB10 final-display capture probe.
 *
 * This uses the public BPS Screen Capture service and therefore requires the
 * use_camera_desktop permission in its temporary BAR descriptor. It writes
 * one fixed PNG and one status log, then exits.
 */

#include <bps/bps.h>
#include <bps/screencapture.h>

#include <errno.h>
#include <stdio.h>
#include <string.h>

#define CAPTURE_PATH \
    "/accounts/1000/shared/misc/BB10Browser44/screenshots/" \
    "b237-engine-stopped.png"
#define RESULT_PATH \
    "/accounts/1000/shared/misc/BB10Browser44/screenshots/" \
    "b237-engine-stopped-capture.log"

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
    if (bps_initialize() != BPS_SUCCESS) {
        fprintf(result, "SCREENSHOT_RESULT status=error stage=bps-init "
            "errno=%d message=%s\n", errno, strerror(errno));
        fclose(result);
        return 11;
    }
    rc = screencapture_grab(CAPTURE_PATH, SCREENCAPTURE_FORMAT_PNG,
        &capture_result);
    if (capture_result) {
        capture_error = screencapture_result_get_error_code(capture_result);
        error_message = screencapture_result_get_error_message(capture_result);
        saved_path = screencapture_result_get_filename(capture_result);
    }
    if (rc == BPS_SUCCESS) {
        fprintf(result, "SCREENSHOT_RESULT status=pass path=%s\n",
            saved_path ? saved_path : CAPTURE_PATH);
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
