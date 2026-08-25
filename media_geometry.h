#ifndef BB10_MEDIA_GEOMETRY_H
#define BB10_MEDIA_GEOMETRY_H

typedef enum {
    BB10_MEDIA_ASPECT_INVALID = 0,
    BB10_MEDIA_ASPECT_UNCHANGED,
    BB10_MEDIA_ASPECT_FIT_WIDTH,
    BB10_MEDIA_ASPECT_FIT_HEIGHT
} bb10_media_aspect_fit_t;

/* A translated WebView keeps its full native buffer height so page pixels are
 * never rescaled when the compact browser chrome is visible.  The physical
 * display clips the bottom of that buffer.  Native video must use the clipped
 * visible height as its outer contain slot, otherwise a square or portrait
 * frame can extend below the display even though its internal aspect math is
 * correct. */
static inline int bb10_media_visible_slot_height(
        int slot_y, int slot_height, int screen_height)
{
    long long slot_bottom;

    if (slot_y < 0 || slot_height <= 0)
        return 0;
    if (screen_height <= 0)
        return slot_height;
    if (slot_y >= screen_height)
        return 0;
    slot_bottom = (long long)slot_y + slot_height;
    if (slot_bottom > screen_height)
        return screen_height - slot_y;
    return slot_height;
}

/* Fit a decoded video frame inside the DOM-requested Screen rectangle without
 * cropping or stretching. The caller retains ownership of the outer slot; the
 * returned rectangle is centered within it. Keeping this arithmetic free of
 * Screen/QNX types makes the critical portrait/landscape cases host-testable. */
static inline bb10_media_aspect_fit_t bb10_media_fit_contain(
        int slot_x, int slot_y, int slot_width, int slot_height,
        int source_width, int source_height,
        int *output_x, int *output_y, int *output_width, int *output_height)
{
    long long source_cross;
    long long slot_cross;

    if (!output_x || !output_y || !output_width || !output_height ||
            slot_width <= 0 || slot_height <= 0 ||
            source_width <= 0 || source_height <= 0)
        return BB10_MEDIA_ASPECT_INVALID;

    *output_x = slot_x;
    *output_y = slot_y;
    *output_width = slot_width;
    *output_height = slot_height;
    source_cross = (long long)source_width * slot_height;
    slot_cross = (long long)source_height * slot_width;
    if (source_cross == slot_cross)
        return BB10_MEDIA_ASPECT_UNCHANGED;

    if (source_cross > slot_cross) {
        long long fitted_height =
            ((long long)slot_width * source_height + source_width / 2) /
            source_width;

        if (fitted_height < 1)
            fitted_height = 1;
        if (fitted_height > slot_height)
            fitted_height = slot_height;
        *output_height = (int)fitted_height;
        *output_y = slot_y + (slot_height - *output_height) / 2;
        return BB10_MEDIA_ASPECT_FIT_HEIGHT;
    }

    {
        long long fitted_width =
            ((long long)slot_height * source_width + source_height / 2) /
            source_height;

        if (fitted_width < 1)
            fitted_width = 1;
        if (fitted_width > slot_width)
            fitted_width = slot_width;
        *output_width = (int)fitted_width;
        *output_x = slot_x + (slot_width - *output_width) / 2;
    }
    return BB10_MEDIA_ASPECT_FIT_WIDTH;
}

#endif
