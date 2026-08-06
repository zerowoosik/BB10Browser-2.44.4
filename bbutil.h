/*
 * Copyright (c) 2011-2015 BlackBerry Limited.
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 * http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

#ifndef _UTILITY_H_INCLUDED
#define _UTILITY_H_INCLUDED

#include <EGL/egl.h>
#include <screen/screen.h>
#include <sys/platform.h>

extern EGLDisplay egl_disp;
extern EGLSurface egl_surf;

typedef struct font_t font_t;

#define BBUTIL_DEFAULT_FONT "/usr/fonts/font_repository/monotype/arial.ttf"

#ifdef __cplusplus
extern "C" {
#endif

/**
 * Initializes EGL
 *
 * @param libscreen context that will be used for EGL setup
 * @return EXIT_SUCCESS if initialization succeeded otherwise EXIT_FAILURE
 */
int bbutil_init_egl(screen_context_t ctx);

/**
 * Terminates EGL
 */
void bbutil_terminate();

/**
 * Swaps default bbutil window surface to the screen
 */
void bbutil_swap();

/**
 * Bounds the number of native UI GLES operations submitted as one command
 * set. A zero batch disables mid-frame fences; present_fence drains the
 * remaining work before swapping either native surface.
 */
void bbutil_native_gpu_configure(int command_batch, int present_fence);

/** Starts a fresh native UI command batch for the current EGL surface. */
void bbutil_native_gpu_frame_begin(void);

/** Accounts for one native UI clear/draw and fences when the batch is full. */
void bbutil_native_gpu_command_checkpoint(void);

/** Cumulative native UI fence counters used by the low-rate runtime log. */
unsigned long long bbutil_native_gpu_batch_fence_count(void);
unsigned long long bbutil_native_gpu_present_fence_count(void);

/**
 * Creates a small RGBA child window in the default application's Screen
 * group.  It uses the existing EGL context and is intended for independent
 * native browser chrome drawn above renderer child windows.
 */
int bbutil_create_chrome_overlay(int width, int height, int zorder);

/** Makes the native chrome surface current for GLES rendering. */
int bbutil_begin_chrome_overlay(void);

/** Swaps the native chrome surface, then restores the default app surface. */
int bbutil_present_chrome_overlay(void);

/** Returns whether the independent native chrome surface is available. */
int bbutil_chrome_overlay_available(void);

/** Returns the native chrome Screen window, or NULL when unavailable. */
screen_window_t bbutil_chrome_overlay_window(void);

/**
 * Returns the default bbutil screen window.
 */
screen_window_t bbutil_screen_window(void);

/** Returns the Screen context used by the default bbutil window. */
screen_context_t bbutil_screen_context(void);

/**
 * Loads the font from the specified font file.
 * NOTE: should be called after a successful return from bbutil_init() or bbutil_init_egl() call
 * @param font_file string indicating the absolute path of the font file
 * @param point_size used for glyph generation
 * @param dpi used for glyph generation
 * @return pointer to font_t structure on success or NULL on failure
 */
font_t* bbutil_load_font(const char* font_file, int point_size, int dpi);

/**
 * Loads the normal ASCII atlas and maps one extra Unicode glyph to byte 0x7f.
 * This keeps the tiny native overlay renderer byte-oriented while allowing a
 * single system-font status glyph such as Korean "han" to be rendered.
 */
font_t* bbutil_load_font_with_extra_glyph(const char* font_file, int point_size,
        int dpi, unsigned long extra_codepoint);

/**
 * Destroys the passed font
 * @param font to be destroyed
 */
void bbutil_destroy_font(font_t* font);

/** Renders byte-oriented atlas text centered in the supplied rectangle. */
void bbutil_render_text_centered(font_t* font, const char* msg,
        float x, float y, float width, float height,
        float r, float g, float b, float a);

/**
 * Renders the specified message using current font starting from the specified
 * bottom left coordinates.
 * NOTE: must be called after a successful return from bbutil_init() or bbutil_init_egl() call

 *
 * @param font to use for rendering
 * @param msg the message to display
 * @param x, y position of the bottom-left corner of text string in world coordinate space
 * @param rgba color for the text to render with
 */
void bbutil_render_text(font_t* font, const char* msg, float x, float y, float r, float g, float b, float a);

/**
 * Returns the non-scaled width and height of a string
 * NOTE: must be called after a successful return from bbutil_init() or bbutil_init_egl() call

 *
 * @param font to use for measurement of a string size
 * @param msg the message to get the size of
 * @param return pointer for width of a string
 * @param return pointer for height of a string
 */
void bbutil_measure_text(font_t* font, const  char* msg, float* width, float* height);

/**
 * Rasterizes arbitrary UTF-8 (Korean included) through FreeType, bypassing
 * the 128-cell ASCII glyph atlas. Returns EXIT_FAILURE when unavailable so
 * callers can fall back to bbutil_render_text.
 */
int bbutil_init_utf8_text(const char* path, const char* fallback_path,
        int point_size, int dpi);
int bbutil_utf8_text_available(void);
void bbutil_shutdown_utf8_text(void);
int bbutil_render_utf8_text(const char* msg, float x, float y,
        float r, float g, float b, float a);
int bbutil_measure_utf8_text(const char* msg, float* width);

/**
 * Creates and loads a texture from a png file
 * NOTE: must be called after a successful return from bbutil_init() or bbutil_init_egl() call

 *
 * @param filename path to texture png
 * @param return width of texture
 * @param return height of texture
 * @param return gl texture handle
 * @return EXIT_SUCCESS if texture loading succeeded otherwise EXIT_FAILURE
 */

int bbutil_load_texture(const char* filename, int* width, int* height, float* tex_x, float* tex_y, unsigned int* tex);

/**
 * Draws an RGBA texture into the current EGL surface.  Texture coordinates
 * are supplied separately because bbutil_load_texture() may pad an image to a
 * power-of-two allocation.  Set premultiplied_alpha when the source RGB has
 * already been multiplied by alpha (for example a procedural coverage mask).
 */
int bbutil_render_texture(unsigned int tex, float tex_x, float tex_y,
        float x, float y, float width, float height,
        float r, float g, float b, float a, int premultiplied_alpha);

/**
 * Returns dpi for a given screen

 *
 * @param ctx path libscreen context that corresponds to display of interest
 * @return dpi for a given screen
 */

int bbutil_calculate_dpi(screen_context_t ctx);

/**
 * Rotates the screen to a given angle

 *
 * @param angle to rotate screen surface to, must by 0, 90, 180, or 270
 * @return EXIT_SUCCESS if texture loading succeeded otherwise EXIT_FAILURE
 */

int bbutil_rotate_screen_surface(int angle);

#ifdef __cplusplus
}
#endif

#endif
