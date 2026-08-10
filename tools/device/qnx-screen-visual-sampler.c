/*
 * BB10 display-only visual sampler.
 *
 * Captures the final Screen composition in memory and prints aggregate
 * brightness/motion statistics. Screenshot pixels are not written by
 * default. An explicit --ppm PATH request or package-owned
 * BB10_SCREENSHOT_PATH writes the first captured frame so an authorized
 * visual investigation can inspect the final composition.
 */

#include <screen/screen.h>

#include <errno.h>
#include <stdint.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#define SAMPLE_FRAMES 3
#define SAMPLE_DELAY_US 250000
#define GRID_COLUMNS 6
#define GRID_ROWS 6
#define RESULT_PATH \
    "/accounts/1000/shared/misc/bb10browser44-visual-sampler.log"
#define SCREENSHOT_DIRECTORY \
    "/accounts/1000/shared/misc/BB10Browser44/screenshots/"
#define SCREENSHOT_DIRECTORY_LENGTH (sizeof(SCREENSHOT_DIRECTORY) - 1U)

typedef struct {
    screen_context_t context;
    screen_display_t display;
    screen_pixmap_t pixmap;
    screen_buffer_t buffer;
    uint8_t *pixels;
    int width;
    int height;
    int stride;
} Capture;

typedef struct {
    uint64_t pixels;
    uint64_t luma_sum;
    uint64_t luma_squared_sum;
    uint64_t white_pixels;
    uint64_t changed_pixels;
    uint64_t hash;
} Statistics;

static FILE *g_result;
static int fail(const char *operation);

static int save_ppm(const Capture *capture, const char *path)
{
    FILE *output;
    int y;

    if (!path || strncmp(path, SCREENSHOT_DIRECTORY,
            SCREENSHOT_DIRECTORY_LENGTH) != 0 ||
            !path[SCREENSHOT_DIRECTORY_LENGTH] ||
            strchr(path + SCREENSHOT_DIRECTORY_LENGTH, '/') ||
            strstr(path + SCREENSHOT_DIRECTORY_LENGTH, "..")) {
        errno = EINVAL;
        return fail("validate-ppm-path");
    }
    output = fopen(path, "wb");
    if (!output)
        return fail("open-ppm");
    if (fprintf(output, "P6\n%d %d\n255\n",
            capture->width, capture->height) < 0) {
        (void)fclose(output);
        return fail("write-ppm-header");
    }
    for (y = 0; y < capture->height; ++y) {
        const uint8_t *row = capture->pixels + (size_t)y * capture->stride;
        int x;

        for (x = 0; x < capture->width; ++x) {
            if (fwrite(row + (size_t)x * 4U, 1, 3, output) != 3) {
                (void)fclose(output);
                return fail("write-ppm-pixels");
            }
        }
    }
    if (fclose(output) != 0)
        return fail("close-ppm");
    return 0;
}

static void result_line(const char *format, ...)
{
    va_list arguments;

    va_start(arguments, format);
    vprintf(format, arguments);
    va_end(arguments);
    putchar('\n');
    fflush(stdout);
    if (g_result) {
        va_start(arguments, format);
        vfprintf(g_result, format, arguments);
        va_end(arguments);
        fputc('\n', g_result);
        fflush(g_result);
    }
}

static int fail(const char *operation)
{
    fprintf(stderr, "VISUAL_SAMPLE_ERROR operation=%s errno=%d message=%s\n",
        operation, errno, strerror(errno));
    if (g_result) {
        fprintf(g_result,
            "VISUAL_SAMPLE_ERROR operation=%s errno=%d message=%s\n",
            operation, errno, strerror(errno));
        fflush(g_result);
    }
    return 1;
}

static void destroy_capture(Capture *capture)
{
    if (capture->pixmap) {
        (void)screen_destroy_pixmap_buffer(capture->pixmap);
        (void)screen_destroy_pixmap(capture->pixmap);
    }
    if (capture->context)
        (void)screen_destroy_context(capture->context);
    memset(capture, 0, sizeof(*capture));
}

static int create_capture(Capture *capture)
{
    screen_display_t displays[4] = { NULL, NULL, NULL, NULL };
    int display_count = 0;
    int size[2] = { 0, 0 };
    int format = SCREEN_FORMAT_RGBA8888;
    int usage = SCREEN_USAGE_READ | SCREEN_USAGE_NATIVE;

    memset(capture, 0, sizeof(*capture));
    if (screen_create_context(&capture->context,
            SCREEN_DISPLAY_MANAGER_CONTEXT) != 0)
        return fail("create-display-manager-context");
    if (screen_get_context_property_iv(capture->context,
            SCREEN_PROPERTY_DISPLAY_COUNT, &display_count) != 0 ||
        display_count < 1 || display_count > 4)
        return fail("get-display-count");
    if (screen_get_context_property_pv(capture->context,
            SCREEN_PROPERTY_DISPLAYS, (void **)displays) != 0 ||
        !displays[0])
        return fail("get-displays");
    capture->display = displays[0];
    if (screen_get_display_property_iv(capture->display,
            SCREEN_PROPERTY_SIZE, size) != 0 ||
        size[0] <= 0 || size[1] <= 0 ||
        size[0] > 4096 || size[1] > 4096)
        return fail("get-display-size");
    capture->width = size[0];
    capture->height = size[1];
    if (screen_create_pixmap(&capture->pixmap, capture->context) != 0 ||
        screen_set_pixmap_property_iv(capture->pixmap,
            SCREEN_PROPERTY_FORMAT, &format) != 0 ||
        screen_set_pixmap_property_iv(capture->pixmap,
            SCREEN_PROPERTY_USAGE, &usage) != 0 ||
        screen_set_pixmap_property_iv(capture->pixmap,
            SCREEN_PROPERTY_BUFFER_SIZE, size) != 0 ||
        screen_create_pixmap_buffer(capture->pixmap) != 0 ||
        screen_get_pixmap_property_pv(capture->pixmap,
            SCREEN_PROPERTY_RENDER_BUFFERS,
            (void **)&capture->buffer) != 0 || !capture->buffer ||
        screen_get_buffer_property_pv(capture->buffer,
            SCREEN_PROPERTY_POINTER, (void **)&capture->pixels) != 0 ||
        !capture->pixels ||
        screen_get_buffer_property_iv(capture->buffer,
            SCREEN_PROPERTY_STRIDE, &capture->stride) != 0 ||
        capture->stride < capture->width * 4)
        return fail("create-capture-buffer");
    return 0;
}

static unsigned luma(const uint8_t *pixel)
{
    return ((unsigned)pixel[0] * 77U +
        (unsigned)pixel[1] * 150U +
        (unsigned)pixel[2] * 29U) >> 8;
}

static int pixel_changed(const uint8_t *current, const uint8_t *previous)
{
    unsigned distance = 0;
    int channel;

    for (channel = 0; channel < 3; ++channel) {
        int delta = (int)current[channel] - (int)previous[channel];
        distance += (unsigned)(delta < 0 ? -delta : delta);
    }
    return distance > 24U;
}

static void collect_statistics(const Capture *capture,
    const uint8_t *previous, int left, int top, int right, int bottom,
    Statistics *statistics)
{
    int y;

    memset(statistics, 0, sizeof(*statistics));
    statistics->hash = UINT64_C(1469598103934665603);
    for (y = top; y < bottom; ++y) {
        const uint8_t *row = capture->pixels + (size_t)y * capture->stride;
        const uint8_t *previous_row = previous ?
            previous + (size_t)y * capture->stride : NULL;
        int x;

        for (x = left; x < right; ++x) {
            const uint8_t *pixel = row + (size_t)x * 4U;
            unsigned value = luma(pixel);
            int channel;

            ++statistics->pixels;
            statistics->luma_sum += value;
            statistics->luma_squared_sum += (uint64_t)value * value;
            if (pixel[0] >= 240U && pixel[1] >= 240U && pixel[2] >= 240U)
                ++statistics->white_pixels;
            if (previous_row && pixel_changed(pixel,
                    previous_row + (size_t)x * 4U))
                ++statistics->changed_pixels;
            for (channel = 0; channel < 3; ++channel) {
                statistics->hash ^= pixel[channel];
                statistics->hash *= UINT64_C(1099511628211);
            }
        }
    }
}

static void print_statistics(const char *kind, int frame, int row, int column,
    const Statistics *statistics)
{
    uint64_t mean = statistics->pixels ?
        statistics->luma_sum / statistics->pixels : 0;
    uint64_t variance = statistics->pixels ?
        statistics->luma_squared_sum / statistics->pixels - mean * mean : 0;
    uint64_t white_permille = statistics->pixels ?
        statistics->white_pixels * 1000U / statistics->pixels : 0;
    uint64_t changed_permille = statistics->pixels ?
        statistics->changed_pixels * 1000U / statistics->pixels : 0;

    result_line("VISUAL_SAMPLE_%s frame=%d row=%d column=%d mean=%llu variance=%llu white_permille=%llu changed_permille=%llu hash=%016llx",
        kind, frame, row, column,
        (unsigned long long)mean, (unsigned long long)variance,
        (unsigned long long)white_permille,
        (unsigned long long)changed_permille,
        (unsigned long long)statistics->hash);
}

int main(int argc, char **argv)
{
    Capture capture;
    uint8_t *previous = NULL;
    const char *ppm_path = NULL;
    size_t capture_bytes;
    int frame;
    int result = 1;

    if (argc == 3 && strcmp(argv[1], "--ppm") == 0)
        ppm_path = argv[2];
    else if (argc == 1) {
        ppm_path = getenv("BB10_SCREENSHOT_PATH");
        if (ppm_path && !*ppm_path)
            ppm_path = NULL;
    } else {
        fprintf(stderr, "usage: %s [--ppm PATH]\n", argv[0]);
        return 2;
    }
    g_result = fopen(RESULT_PATH, "w");
    if (create_capture(&capture) != 0)
        goto done;
    capture_bytes = (size_t)capture.stride * capture.height;
    previous = malloc(capture_bytes);
    if (!previous) {
        (void)fail("allocate-previous-frame");
        goto done;
    }
    memset(previous, 0, capture_bytes);
    result_line("VISUAL_SAMPLE_START width=%d height=%d stride=%d frames=%d delay_us=%d grid=%dx%d pixels_persisted=%d",
        capture.width, capture.height, capture.stride, SAMPLE_FRAMES,
        SAMPLE_DELAY_US, GRID_COLUMNS, GRID_ROWS, ppm_path ? 1 : 0);
    for (frame = 0; frame < SAMPLE_FRAMES; ++frame) {
        Statistics overall;
        int row;

        if (screen_read_display(capture.display, capture.buffer,
                0, NULL, 0) != 0) {
            (void)fail("read-display");
            goto done;
        }
        if (frame == 0 && ppm_path && save_ppm(&capture, ppm_path) != 0)
            goto done;
        collect_statistics(&capture, frame ? previous : NULL,
            0, 0, capture.width, capture.height, &overall);
        print_statistics("FRAME", frame, -1, -1, &overall);
        for (row = 0; row < GRID_ROWS; ++row) {
            int top = row * capture.height / GRID_ROWS;
            int bottom = (row + 1) * capture.height / GRID_ROWS;
            int column;

            for (column = 0; column < GRID_COLUMNS; ++column) {
                Statistics tile;
                int left = column * capture.width / GRID_COLUMNS;
                int right = (column + 1) * capture.width / GRID_COLUMNS;

                collect_statistics(&capture, frame ? previous : NULL,
                    left, top, right, bottom, &tile);
                print_statistics("TILE", frame, row, column, &tile);
            }
        }
        memcpy(previous, capture.pixels, capture_bytes);
        if (frame + 1 < SAMPLE_FRAMES)
            usleep(SAMPLE_DELAY_US);
    }
    result_line("VISUAL_SAMPLE_RESULT status=pass pixels_persisted=%d",
        ppm_path ? 1 : 0);
    result = 0;

done:
    free(previous);
    destroy_capture(&capture);
    if (g_result) {
        (void)fclose(g_result);
        g_result = NULL;
    }
    return result;
}
