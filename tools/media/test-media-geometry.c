#include <assert.h>
#include <stdio.h>

#include "../../media_geometry.h"

static void expect_fit(int slot_x, int slot_y, int slot_width,
        int slot_height, int source_width, int source_height,
        bb10_media_aspect_fit_t expected_fit,
        int expected_x, int expected_y, int expected_width,
        int expected_height)
{
    int x = -1;
    int y = -1;
    int width = -1;
    int height = -1;
    bb10_media_aspect_fit_t fit = bb10_media_fit_contain(
            slot_x, slot_y, slot_width, slot_height,
            source_width, source_height,
            &x, &y, &width, &height);

    assert(fit == expected_fit);
    assert(x == expected_x);
    assert(y == expected_y);
    assert(width == expected_width);
    assert(height == expected_height);
}

int main(void)
{
    int x = 11;
    int y = 12;
    int width = 13;
    int height = 14;

    /* The Site surface stays 720px high and is translated below 36px chrome.
     * Native media must contain inside the 684px that remains physically
     * visible rather than extending 36px below the display. */
    assert(bb10_media_visible_slot_height(36, 720, 720) == 684);
    assert(bb10_media_visible_slot_height(0, 720, 720) == 720);
    assert(bb10_media_visible_slot_height(36, 684, 720) == 684);
    assert(bb10_media_visible_slot_height(36, 720, 768) == 720);
    assert(bb10_media_visible_slot_height(720, 720, 720) == 0);
    assert(bb10_media_visible_slot_height(36, 720, 0) == 720);

    /* YouTube Shorts: preserve a 1:2 portrait frame in a square Q20 view. */
    expect_fit(0, 0, 720, 720, 360, 720,
            BB10_MEDIA_ASPECT_FIT_WIDTH, 180, 0, 360, 720);
    expect_fit(0, 0, 720, 720, 1080, 1920,
            BB10_MEDIA_ASPECT_FIT_WIDTH, 157, 0, 405, 720);
    /* Landscape fullscreen and an already matching inline rectangle. */
    expect_fit(0, 0, 720, 720, 1280, 720,
            BB10_MEDIA_ASPECT_FIT_HEIGHT, 0, 157, 720, 405);
    expect_fit(10, 20, 720, 405, 1920, 1080,
            BB10_MEDIA_ASPECT_UNCHANGED, 10, 20, 720, 405);
    /* B269 visible Shorts slot excludes the 36px browser strip. Portrait
     * fills its 684px height; landscape fills its complete 720px width. */
    expect_fit(0, 36, 720, 684, 360, 640,
            BB10_MEDIA_ASPECT_FIT_WIDTH, 167, 36, 385, 684);
    expect_fit(0, 36, 720, 684, 360, 360,
            BB10_MEDIA_ASPECT_FIT_WIDTH, 18, 36, 684, 684);
    expect_fit(0, 36, 720, 684, 1280, 720,
            BB10_MEDIA_ASPECT_FIT_HEIGHT, 0, 175, 720, 405);
    expect_fit(0, 36, 720, 684, 640, 480,
            BB10_MEDIA_ASPECT_FIT_HEIGHT, 0, 108, 720, 540);
    assert(bb10_media_fit_contain(0, 0, 720, 720, 0, 720,
                &x, &y, &width, &height) == BB10_MEDIA_ASPECT_INVALID);
    assert(x == 11 && y == 12 && width == 13 && height == 14);
    puts("BB10_MEDIA_GEOMETRY_TEST_OK aspect_cases=9 visible_slot_cases=6 marker=BB10_YOUTUBE_SHORTS_INTRINSIC_VISIBLE_CONTAIN_B269_R2");
    return 0;
}
