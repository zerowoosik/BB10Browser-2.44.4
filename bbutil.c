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
#include <ctype.h>
#include <limits.h>
#include <stdint.h>
#include <unistd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/keycodes.h>
#include <time.h>
#include <stdbool.h>
#include <math.h>

#include "bbutil.h"

#ifdef USING_GL11
#include <GLES/gl.h>
#include <GLES/glext.h>
#elif defined(USING_GL20)
#include <GLES2/gl2.h>
#else
#error bbutil must be compiled with either USING_GL11 or USING_GL20 flags
#endif

#include <ft2build.h>
#include FT_FREETYPE_H

#include "png.h"

EGLDisplay egl_disp;
EGLSurface egl_surf;

static EGLConfig egl_conf;
static EGLContext egl_ctx;
static EGLSurface egl_chrome_surf = EGL_NO_SURFACE;

static screen_context_t screen_ctx;
static screen_window_t screen_win;
static screen_window_t screen_chrome_win;
static screen_display_t screen_disp;
static int nbuffers = 2;
static int initialized = 0;

/* BB10_NATIVE_UI_GPU_BATCH_V1
 *
 * The Q20 Adreno driver aborts after the native chrome submits one large
 * command set (observed as clear(50) draw(11)).  The product overlay is only
 * 720x96, so bounded glFinish checkpoints are cheaper than leaving a poisoned
 * KGSL queue that later kills WebProcess and the UI process.  Safe defaults
 * apply to the startup frame before settings.conf has been parsed. */
static unsigned native_gpu_command_batch = 16;
static unsigned native_gpu_commands_in_batch;
static int native_gpu_present_fence = 1;
static unsigned long long native_gpu_batch_fences;
static unsigned long long native_gpu_present_fences;

#ifdef USING_GL20
static GLuint text_rendering_program;
static int text_program_initialized = 0;
static GLint positionLoc;
static GLint texcoordLoc;
static GLint textureLoc;
static GLint colorLoc;
#endif

struct font_t {
    unsigned int font_texture;
    float pt;
    float advance[128];
    float width[128];
    float height[128];
    float tex_x1[128];
    float tex_x2[128];
    float tex_y1[128];
    float tex_y2[128];
    float offset_x[128];
    float offset_y[128];
    int initialized;
};


static void
bbutil_egl_perror(const char *msg) {
    static const char *errmsg[] = {
        "function succeeded",
        "EGL is not initialized, or could not be initialized, for the specified display",
        "cannot access a requested resource",
        "failed to allocate resources for the requested operation",
        "an unrecognized attribute or attribute value was passed in an attribute list",
        "an EGLConfig argument does not name a valid EGLConfig",
        "an EGLContext argument does not name a valid EGLContext",
        "the current surface of the calling thread is no longer valid",
        "an EGLDisplay argument does not name a valid EGLDisplay",
        "arguments are inconsistent",
        "an EGLNativePixmapType argument does not refer to a valid native pixmap",
        "an EGLNativeWindowType argument does not refer to a valid native window",
        "one or more argument values are invalid",
        "an EGLSurface argument does not name a valid surface configured for rendering",
        "a power management event has occurred",
        "unknown error code"
    };

    int message_index = eglGetError() - EGL_SUCCESS;

    if (message_index < 0 || message_index > 14)
        message_index = 15;

    fprintf(stderr, "%s: %s\n", msg, errmsg[message_index]);
}

/**
 * Use the PID to set the window group id.
 */
static const char *
get_window_group_id()
{
    static char s_window_group_id[16] = "";

    if (s_window_group_id[0] == '\0') {
        snprintf(s_window_group_id, sizeof(s_window_group_id), "%d", getpid());
    }

    return s_window_group_id;
}

int
bbutil_init_egl(screen_context_t ctx) {
    int usage;
    int format = SCREEN_FORMAT_RGBA8888;
    EGLint interval = 1;
    int rc, num_configs;

    EGLint attrib_list[]= { EGL_RED_SIZE,        8,
                            EGL_GREEN_SIZE,      8,
                            EGL_BLUE_SIZE,       8,
                            EGL_ALPHA_SIZE,      8,
                            EGL_SURFACE_TYPE,    EGL_WINDOW_BIT,
                            EGL_RENDERABLE_TYPE, 0,
                            EGL_NONE};

#ifdef USING_GL11
    usage = SCREEN_USAGE_OPENGL_ES1 | SCREEN_USAGE_ROTATION;
    attrib_list[11] = EGL_OPENGL_ES_BIT;
#elif defined(USING_GL20)
    usage = SCREEN_USAGE_OPENGL_ES2 | SCREEN_USAGE_ROTATION;
    attrib_list[11] = EGL_OPENGL_ES2_BIT;
    EGLint attributes[] = { EGL_CONTEXT_CLIENT_VERSION, 2, EGL_NONE };
#else
    fprintf(stderr, "bbutil should be compiled with either USING_GL11 or USING_GL20 -D flags\n");
    return EXIT_FAILURE;
#endif

    //Simple egl initialization
    screen_ctx = ctx;

    egl_disp = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    if (egl_disp == EGL_NO_DISPLAY) {
        bbutil_egl_perror("eglGetDisplay");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = eglInitialize(egl_disp, NULL, NULL);
    if (rc != EGL_TRUE) {
        bbutil_egl_perror("eglInitialize");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = eglBindAPI(EGL_OPENGL_ES_API);

    if (rc != EGL_TRUE) {
        bbutil_egl_perror("eglBindApi");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    if(!eglChooseConfig(egl_disp, attrib_list, &egl_conf, 1, &num_configs)) {
        bbutil_terminate();
        return EXIT_FAILURE;
    }

#ifdef USING_GL20
        egl_ctx = eglCreateContext(egl_disp, egl_conf, EGL_NO_CONTEXT, attributes);
#elif defined(USING_GL11)
        egl_ctx = eglCreateContext(egl_disp, egl_conf, EGL_NO_CONTEXT, NULL);
#endif

    if (egl_ctx == EGL_NO_CONTEXT) {
        bbutil_egl_perror("eglCreateContext");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = screen_create_window(&screen_win, screen_ctx);
    if (rc) {
        perror("screen_create_window");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = screen_create_window_group(screen_win, get_window_group_id());
    if (rc) {
        perror("screen_create_window_group");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = screen_set_window_property_iv(screen_win, SCREEN_PROPERTY_FORMAT, &format);
    if (rc) {
        perror("screen_set_window_property_iv(SCREEN_PROPERTY_FORMAT)");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = screen_set_window_property_iv(screen_win, SCREEN_PROPERTY_USAGE, &usage);
    if (rc) {
        perror("screen_set_window_property_iv(SCREEN_PROPERTY_USAGE)");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = screen_get_window_property_pv(screen_win, SCREEN_PROPERTY_DISPLAY, (void **)&screen_disp);
    if (rc) {
        perror("screen_get_window_property_pv");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    int display_size[2] = { 0, 0 };
    rc = screen_get_display_property_iv(screen_disp, SCREEN_PROPERTY_SIZE, display_size);
    if (rc) {
        perror("screen_get_display_property_iv(SCREEN_PROPERTY_SIZE)");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    const char *env = getenv("WIDTH");
    int width = env ? atoi(env) : display_size[0];

    env = getenv("HEIGHT");
    int height = env ? atoi(env) : display_size[1];

    if (width <= 0 || height <= 0) {
        fprintf(stderr, "Invalid screen size %dx%d\n", width, height);
        bbutil_terminate();
        return EXIT_FAILURE;
    }
    int size[2] = { width, height };

    rc = screen_set_window_property_iv(screen_win, SCREEN_PROPERTY_BUFFER_SIZE, size);
    if (rc) {
        perror("screen_set_window_property_iv");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = screen_create_window_buffers(screen_win, nbuffers);
    if (rc) {
        perror("screen_create_window_buffers");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    egl_surf = eglCreateWindowSurface(egl_disp, egl_conf, screen_win, NULL);
    if (egl_surf == EGL_NO_SURFACE) {
        bbutil_egl_perror("eglCreateWindowSurface");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = eglMakeCurrent(egl_disp, egl_surf, egl_surf, egl_ctx);
    if (rc != EGL_TRUE) {
        bbutil_egl_perror("eglMakeCurrent");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    rc = eglSwapInterval(egl_disp, interval);
    if (rc != EGL_TRUE) {
        bbutil_egl_perror("eglSwapInterval");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    initialized = 1;

    return EXIT_SUCCESS;
}

void
bbutil_terminate() {
    //Typical EGL cleanup
    if (egl_disp != EGL_NO_DISPLAY) {
#ifdef USING_GL20
        if (text_rendering_program && eglGetCurrentContext() != EGL_NO_CONTEXT) {
            glDeleteProgram(text_rendering_program);
        }
        text_rendering_program = 0;
        text_program_initialized = 0;
#endif
        eglMakeCurrent(egl_disp, EGL_NO_SURFACE, EGL_NO_SURFACE, EGL_NO_CONTEXT);
        if (egl_chrome_surf != EGL_NO_SURFACE) {
            eglDestroySurface(egl_disp, egl_chrome_surf);
            egl_chrome_surf = EGL_NO_SURFACE;
        }
        if (egl_surf != EGL_NO_SURFACE) {
            eglDestroySurface(egl_disp, egl_surf);
            egl_surf = EGL_NO_SURFACE;
        }
        if (egl_ctx != EGL_NO_CONTEXT) {
            eglDestroyContext(egl_disp, egl_ctx);
            egl_ctx = EGL_NO_CONTEXT;
        }
        if (screen_chrome_win != NULL) {
            screen_destroy_window(screen_chrome_win);
            screen_chrome_win = NULL;
        }
        if (screen_win != NULL) {
            screen_destroy_window(screen_win);
            screen_win = NULL;
        }
        eglTerminate(egl_disp);
        egl_disp = EGL_NO_DISPLAY;
    }
    eglReleaseThread();

    initialized = 0;
}

void
bbutil_swap() {
    int rc;

    if (native_gpu_present_fence) {
        glFinish();
        native_gpu_present_fences++;
    }
    native_gpu_commands_in_batch = 0;
    rc = eglSwapBuffers(egl_disp, egl_surf);
    if (rc != EGL_TRUE) {
        bbutil_egl_perror("eglSwapBuffers");
    }
}

void
bbutil_native_gpu_configure(int command_batch, int present_fence) {
    if (command_batch < 0)
        command_batch = 0;
    if (command_batch > 64)
        command_batch = 64;
    native_gpu_command_batch = (unsigned)command_batch;
    native_gpu_present_fence = present_fence ? 1 : 0;
    native_gpu_commands_in_batch = 0;
}

void
bbutil_native_gpu_frame_begin(void) {
    native_gpu_commands_in_batch = 0;
}

void
bbutil_native_gpu_command_checkpoint(void) {
    if (!native_gpu_command_batch)
        return;
    native_gpu_commands_in_batch++;
    if (native_gpu_commands_in_batch < native_gpu_command_batch)
        return;
    glFinish();
    native_gpu_commands_in_batch = 0;
    native_gpu_batch_fences++;
}

unsigned long long
bbutil_native_gpu_batch_fence_count(void) {
    return native_gpu_batch_fences;
}

unsigned long long
bbutil_native_gpu_present_fence_count(void) {
    return native_gpu_present_fences;
}

int
bbutil_create_chrome_overlay(int width, int height, int zorder) {
    int rc;
    int format = SCREEN_FORMAT_RGBA8888;
    int usage;
    int size[2];
    int position[2] = { 0, 0 };
    int visible = 1;
    int sensitivity = SCREEN_SENSITIVITY_NEVER;
    int transparency = SCREEN_TRANSPARENCY_SOURCE_OVER;
    int alpha = 255;
    const char *id = "BB10Browser44-NativeChrome";

#ifdef USING_GL11
    usage = SCREEN_USAGE_OPENGL_ES1 | SCREEN_USAGE_ROTATION;
#elif defined(USING_GL20)
    usage = SCREEN_USAGE_OPENGL_ES2 | SCREEN_USAGE_ROTATION;
#endif

    if (!initialized || !screen_ctx || !screen_win ||
            egl_disp == EGL_NO_DISPLAY || egl_ctx == EGL_NO_CONTEXT ||
            width <= 0 || height <= 0) {
        fprintf(stderr, "Native chrome overlay prerequisites are unavailable\n");
        return EXIT_FAILURE;
    }
    if (screen_chrome_win && egl_chrome_surf != EGL_NO_SURFACE)
        return EXIT_SUCCESS;

    size[0] = width;
    size[1] = height;
    rc = screen_create_window_type(&screen_chrome_win, screen_ctx,
            SCREEN_CHILD_WINDOW);
    if (rc != 0) {
        perror("screen_create_window_type(native chrome)");
        goto fail;
    }
    rc = screen_join_window_group(screen_chrome_win, get_window_group_id());
    if (rc != 0) {
        perror("screen_join_window_group(native chrome)");
        goto fail;
    }
    rc = screen_set_window_property_cv(screen_chrome_win,
            SCREEN_PROPERTY_ID_STRING, (int)strlen(id), id);
    if (rc != 0) {
        perror("SCREEN_PROPERTY_ID_STRING(native chrome)");
        goto fail;
    }
    if (screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_FORMAT, &format) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_USAGE, &usage) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_BUFFER_SIZE, size) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_SOURCE_SIZE, size) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_SIZE, size) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_POSITION, position) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_ZORDER, &zorder) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_TRANSPARENCY, &transparency) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_GLOBAL_ALPHA, &alpha) != 0 ||
            screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_SENSITIVITY, &sensitivity) != 0) {
        perror("screen_set_window_property(native chrome)");
        goto fail;
    }
    if (screen_create_window_buffers(screen_chrome_win, nbuffers) != 0) {
        perror("screen_create_window_buffers(native chrome)");
        goto fail;
    }
    if (screen_set_window_property_iv(screen_chrome_win,
                SCREEN_PROPERTY_VISIBLE, &visible) != 0) {
        perror("SCREEN_PROPERTY_VISIBLE(native chrome)");
        goto fail;
    }
    if (screen_flush_context(screen_ctx, 0) != 0) {
        perror("screen_flush_context(native chrome)");
        goto fail;
    }

    egl_chrome_surf = eglCreateWindowSurface(egl_disp, egl_conf,
            screen_chrome_win, NULL);
    if (egl_chrome_surf == EGL_NO_SURFACE) {
        bbutil_egl_perror("eglCreateWindowSurface(native chrome)");
        goto fail;
    }
    return EXIT_SUCCESS;

fail:
    if (egl_chrome_surf != EGL_NO_SURFACE) {
        eglDestroySurface(egl_disp, egl_chrome_surf);
        egl_chrome_surf = EGL_NO_SURFACE;
    }
    if (screen_chrome_win) {
        screen_destroy_window(screen_chrome_win);
        screen_chrome_win = NULL;
    }
    return EXIT_FAILURE;
}

int
bbutil_begin_chrome_overlay(void) {
    if (!screen_chrome_win || egl_chrome_surf == EGL_NO_SURFACE)
        return EXIT_FAILURE;
    if (eglMakeCurrent(egl_disp, egl_chrome_surf, egl_chrome_surf,
                egl_ctx) != EGL_TRUE) {
        bbutil_egl_perror("eglMakeCurrent(native chrome)");
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}

int
bbutil_present_chrome_overlay(void) {
    int result = EXIT_SUCCESS;

    if (!screen_chrome_win || egl_chrome_surf == EGL_NO_SURFACE)
        return EXIT_FAILURE;
    if (native_gpu_present_fence) {
        glFinish();
        native_gpu_present_fences++;
    }
    native_gpu_commands_in_batch = 0;
    if (eglSwapBuffers(egl_disp, egl_chrome_surf) != EGL_TRUE) {
        bbutil_egl_perror("eglSwapBuffers(native chrome)");
        result = EXIT_FAILURE;
    }
    if (eglMakeCurrent(egl_disp, egl_surf, egl_surf, egl_ctx) != EGL_TRUE) {
        bbutil_egl_perror("eglMakeCurrent(default app)");
        result = EXIT_FAILURE;
    }
    return result;
}

int
bbutil_chrome_overlay_available(void) {
    return screen_chrome_win && egl_chrome_surf != EGL_NO_SURFACE;
}

screen_window_t
bbutil_chrome_overlay_window(void) {
    return screen_chrome_win;
}

screen_window_t
bbutil_screen_window(void) {
    return screen_win;
}

screen_context_t
bbutil_screen_context(void) {
    return screen_ctx;
}

/* Finds the next power of 2 */
static inline int
nextp2(int x)
{
    int val = 1;
    if (x <= 1) {
        return 1;
    }
    while (val < x) {
        if (val > INT_MAX / 2) {
            return 0;
        }
        val <<= 1;
    }
    return val;
}

static font_t* bbutil_load_font_internal(const char* path, int point_size, int dpi,
        unsigned long extra_codepoint) {
    FT_Library library = NULL;
    FT_Face face = NULL;
    int c;
    int i, j;
    font_t* font = NULL;
    GLubyte* font_texture_data = NULL;

    if (!initialized) {
        fprintf(stderr, "EGL has not been initialized\n");
        return NULL;
    }

    if (!path){
        fprintf(stderr, "Invalid path to font file\n");
        return NULL;
    }

    if(FT_Init_FreeType(&library)) {
        fprintf(stderr, "Error loading Freetype library\n");
        return NULL;
    }
    if (FT_New_Face(library, path,0,&face)) {
        fprintf(stderr, "Error loading font %s\n", path);
        goto fail;
    }

    if(FT_Set_Char_Size ( face, point_size * 64, point_size * 64, dpi, dpi)) {
        fprintf(stderr, "Error initializing character parameters\n");
        goto fail;
    }

    if (extra_codepoint && FT_Get_Char_Index(face, extra_codepoint) == 0) {
        fprintf(stderr, "Font %s is missing requested glyph U+%04lx\n",
                path, extra_codepoint);
        FT_Done_Face(face);
        FT_Done_FreeType(library);
        return NULL;
    }

    font = (font_t*) calloc(1, sizeof(font_t));

    if (!font) {
        fprintf(stderr, "Unable to allocate memory for font structure\n");
        goto fail;
    }

    font->initialized = 0;
    font->pt = point_size;

    glGenTextures(1, &(font->font_texture));

    //Let each glyph reside in 32x32 section of the font texture
    int segment_size_x = 0, segment_size_y = 0;
    int num_segments_x = 16;
    int num_segments_y = 8;

    FT_GlyphSlot slot;
    FT_Bitmap bmp;
    int glyph_width, glyph_height;

    //First calculate the max width and height of a character in a passed font
    for(c = 0; c < 128; c++) {
        unsigned long codepoint = c == 127 && extra_codepoint ? extra_codepoint : (unsigned long)c;
        if(FT_Load_Char(face, codepoint, FT_LOAD_RENDER)) {
            fprintf(stderr, "FT_Load_Char failed\n");
            goto fail;
        }

        slot = face->glyph;
        bmp = slot->bitmap;

        glyph_width = bmp.width;
        glyph_height = bmp.rows;

        if (glyph_width > segment_size_x) {
            segment_size_x = glyph_width;
        }

        if (glyph_height > segment_size_y) {
            segment_size_y = glyph_height;
        }
    }

    int font_tex_width = nextp2(num_segments_x * segment_size_x);
    int font_tex_height = nextp2(num_segments_y * segment_size_y);

    int bitmap_offset_x = 0, bitmap_offset_y = 0;

    if (font_tex_width <= 0 || font_tex_height <= 0 ||
            (size_t)font_tex_width > SIZE_MAX / (size_t)font_tex_height / 2u) {
        fprintf(stderr, "Invalid font texture dimensions\n");
        goto fail;
    }
    font_texture_data = (GLubyte*) calloc(
            (size_t)font_tex_width * (size_t)font_tex_height, 2u);

    if (!font_texture_data) {
        fprintf(stderr, "Failed to allocate memory for font texture\n");
        goto fail;
    }

    // Fill font texture bitmap with individual bmp data and record appropriate size, texture coordinates and offsets for every glyph
    for(c = 0; c < 128; c++) {
        unsigned long codepoint = c == 127 && extra_codepoint ? extra_codepoint : (unsigned long)c;
        if(FT_Load_Char(face, codepoint, FT_LOAD_RENDER)) {
            fprintf(stderr, "FT_Load_Char failed\n");
            goto fail;
        }

        slot = face->glyph;
        bmp = slot->bitmap;

        glyph_width = bmp.width;
        glyph_height = bmp.rows;

        div_t temp = div(c, num_segments_x);

        bitmap_offset_x = segment_size_x * temp.rem;
        bitmap_offset_y = segment_size_y * temp.quot;

        for (j = 0; j < glyph_height; j++) {
            for (i = 0; i < glyph_width; i++) {
                font_texture_data[2 * ((bitmap_offset_x + i) + (j + bitmap_offset_y) * font_tex_width) + 0] =
                font_texture_data[2 * ((bitmap_offset_x + i) + (j + bitmap_offset_y) * font_tex_width) + 1] =
                    bmp.buffer[(size_t)i + (size_t)bmp.width * (size_t)j];
            }
        }

        font->advance[c] = (float)(slot->advance.x >> 6);
        font->tex_x1[c] = (float)bitmap_offset_x / (float) font_tex_width;
        font->tex_x2[c] = (float)(bitmap_offset_x + bmp.width) / (float)font_tex_width;
        font->tex_y1[c] = (float)bitmap_offset_y / (float) font_tex_height;
        font->tex_y2[c] = (float)(bitmap_offset_y + bmp.rows) / (float)font_tex_height;
        font->width[c] = bmp.width;
        font->height[c] = bmp.rows;
        font->offset_x[c] = (float)slot->bitmap_left;
        font->offset_y[c] =  (float)((slot->metrics.horiBearingY-face->glyph->metrics.height) >> 6);
    }

    glBindTexture(GL_TEXTURE_2D, font->font_texture);
    glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MAG_FILTER,GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D,GL_TEXTURE_MIN_FILTER,GL_LINEAR);

    glTexImage2D(GL_TEXTURE_2D, 0, GL_LUMINANCE_ALPHA, font_tex_width, font_tex_height, 0, GL_LUMINANCE_ALPHA , GL_UNSIGNED_BYTE, font_texture_data);

    free(font_texture_data);
    font_texture_data = NULL;

    FT_Done_Face(face);
    FT_Done_FreeType(library);

    font->initialized = 1;
    return font;

fail:
    free(font_texture_data);
    if (font) {
        if (font->font_texture) {
            glDeleteTextures(1, &(font->font_texture));
        }
        free(font);
    }
    if (face) {
        FT_Done_Face(face);
    }
    if (library) {
        FT_Done_FreeType(library);
    }
    return NULL;
}

font_t* bbutil_load_font(const char* path, int point_size, int dpi) {
    return bbutil_load_font_internal(path, point_size, dpi, 0);
}

font_t* bbutil_load_font_with_extra_glyph(const char* path, int point_size,
        int dpi, unsigned long extra_codepoint) {
    return bbutil_load_font_internal(path, point_size, dpi, extra_codepoint);
}

#ifdef USING_GL20
static int bbutil_init_text_program(void)
{
    static const char* v_source =
            "precision mediump float;"
            "attribute vec2 a_position;"
            "attribute vec2 a_texcoord;"
            "varying vec2 v_texcoord;"
            "void main()"
            "{"
            "   gl_Position = vec4(a_position, 0.0, 1.0);"
            "   v_texcoord = a_texcoord;"
            "}";
    static const char* f_source =
            "precision lowp float;"
            "varying vec2 v_texcoord;"
            "uniform sampler2D u_font_texture;"
            "uniform vec4 u_col;"
            "void main()"
            "{"
            "   vec4 temp = texture2D(u_font_texture, v_texcoord);"
            "   gl_FragColor = u_col * temp;"
            "}";
    GLuint vs = 0;
    GLuint fs = 0;
    GLint status = GL_FALSE;

    if (text_program_initialized) {
        return 1;
    }
    vs = glCreateShader(GL_VERTEX_SHADER);
    if (!vs) {
        fprintf(stderr, "Failed to create vertex shader: %d\n", glGetError());
        goto fail;
    }
    glShaderSource(vs, 1, &v_source, 0);
    glCompileShader(vs);
    glGetShaderiv(vs, GL_COMPILE_STATUS, &status);
    if (status == GL_FALSE) {
        GLchar log[256];
        glGetShaderInfoLog(vs, sizeof(log), NULL, log);
        fprintf(stderr, "Failed to compile vertex shader: %s\n", log);
        goto fail;
    }

    fs = glCreateShader(GL_FRAGMENT_SHADER);
    if (!fs) {
        fprintf(stderr, "Failed to create fragment shader: %d\n", glGetError());
        goto fail;
    }
    glShaderSource(fs, 1, &f_source, 0);
    glCompileShader(fs);
    glGetShaderiv(fs, GL_COMPILE_STATUS, &status);
    if (status == GL_FALSE) {
        GLchar log[256];
        glGetShaderInfoLog(fs, sizeof(log), NULL, log);
        fprintf(stderr, "Failed to compile fragment shader: %s\n", log);
        goto fail;
    }

    text_rendering_program = glCreateProgram();
    if (!text_rendering_program) {
        fprintf(stderr, "Failed to create a shader program\n");
        goto fail;
    }
    glAttachShader(text_rendering_program, vs);
    glAttachShader(text_rendering_program, fs);
    glLinkProgram(text_rendering_program);
    glGetProgramiv(text_rendering_program, GL_LINK_STATUS, &status);
    if (status == GL_FALSE) {
        GLchar log[256];
        glGetProgramInfoLog(text_rendering_program, sizeof(log), NULL, log);
        fprintf(stderr, "Failed to link text rendering shader program: %s\n", log);
        goto fail;
    }

    glDeleteShader(fs);
    glDeleteShader(vs);
    positionLoc = glGetAttribLocation(text_rendering_program, "a_position");
    texcoordLoc = glGetAttribLocation(text_rendering_program, "a_texcoord");
    textureLoc = glGetUniformLocation(text_rendering_program, "u_font_texture");
    colorLoc = glGetUniformLocation(text_rendering_program, "u_col");
    if (positionLoc < 0 || texcoordLoc < 0 || textureLoc < 0 || colorLoc < 0) {
        fprintf(stderr, "Text shader is missing required attributes or uniforms\n");
        glDeleteProgram(text_rendering_program);
        text_rendering_program = 0;
        return 0;
    }
    text_program_initialized = 1;
    return 1;

fail:
    if (text_rendering_program) {
        glDeleteProgram(text_rendering_program);
        text_rendering_program = 0;
    }
    if (fs) {
        glDeleteShader(fs);
    }
    if (vs) {
        glDeleteShader(vs);
    }
    return 0;
}
#endif


/* b174: the glyph atlas holds 128 ASCII cells (plus one optional extra), so
 * Korean text rendered as replacement marks in the native editors. Rasterize
 * arbitrary UTF-8 through FreeType into a small cached texture instead. The
 * strings involved are short single-line editor fields, so one texture per
 * distinct string is cheaper than a general glyph atlas. */
#define BBUTIL_UTF8_CACHE 4
#define BBUTIL_UTF8_MAX_TEXT 256

typedef struct {
    char text[BBUTIL_UTF8_MAX_TEXT];
    GLuint texture;
    int width;
    int height;
    int pot_width;
    int pot_height;
    unsigned long long stamp;
} bbutil_utf8_entry_t;

static bbutil_utf8_entry_t bbutil_utf8_cache[BBUTIL_UTF8_CACHE];
static FT_Library bbutil_utf8_library;
static FT_Face bbutil_utf8_face;
static FT_Face bbutil_utf8_fallback_face;
static int bbutil_utf8_state;          /* 0 unknown, 1 ready, -1 unavailable */
static int bbutil_utf8_ascent;
static int bbutil_utf8_line_height;
static unsigned long long bbutil_utf8_clock;

static int bbutil_utf8_decode(const char *text, size_t length, size_t *offset,
        unsigned long *codepoint)
{
    const unsigned char *bytes = (const unsigned char *)text;
    unsigned char lead;
    unsigned long value;
    unsigned long minimum;
    int extra;
    int index;

    if (*offset >= length)
        return 0;
    lead = bytes[*offset];
    if (lead < 0x80) {
        *codepoint = lead;
        *offset += 1;
        return 1;
    }
    if ((lead & 0xe0) == 0xc0) {
        value = lead & 0x1f;
        minimum = 0x80;
        extra = 1;
    } else if ((lead & 0xf0) == 0xe0) {
        value = lead & 0x0f;
        minimum = 0x800;
        extra = 2;
    } else if ((lead & 0xf8) == 0xf0) {
        value = lead & 0x07;
        minimum = 0x10000;
        extra = 3;
    } else {
        *codepoint = 0xfffd;
        *offset += 1;
        return 1;
    }
    if (*offset + (size_t)extra >= length) {
        *codepoint = 0xfffd;
        *offset += 1;
        return 1;
    }
    for (index = 1; index <= extra; ++index) {
        unsigned char next = bytes[*offset + (size_t)index];

        if ((next & 0xc0) != 0x80) {
            *codepoint = 0xfffd;
            *offset += 1;
            return 1;
        }
        value = (value << 6) | (next & 0x3f);
    }
    if (value < minimum || value > 0x10ffff ||
            (value >= 0xd800 && value <= 0xdfff))
        value = 0xfffd;
    *codepoint = value;
    *offset += (size_t)extra + 1;
    return 1;
}

int bbutil_utf8_text_available(void)
{
    return bbutil_utf8_state == 1;
}

static FT_Face bbutil_utf8_face_for_codepoint(unsigned long codepoint)
{
    if (bbutil_utf8_face && FT_Get_Char_Index(bbutil_utf8_face, codepoint))
        return bbutil_utf8_face;
    if (bbutil_utf8_fallback_face &&
            FT_Get_Char_Index(bbutil_utf8_fallback_face, codepoint))
        return bbutil_utf8_fallback_face;
    /* Preserve FreeType's .notdef rendering only when neither face owns the
     * character. This is preferable to silently collapsing its advance. */
    return bbutil_utf8_fallback_face ? bbutil_utf8_fallback_face :
        bbutil_utf8_face;
}

int bbutil_init_utf8_text(const char *path, const char *fallback_path,
        int point_size, int dpi)
{
    int fallback_ready = 0;

    if (bbutil_utf8_state)
        return bbutil_utf8_state == 1;
    bbutil_utf8_state = -1;
    if (!initialized || !path)
        return 0;
    if (FT_Init_FreeType(&bbutil_utf8_library))
        return 0;
    if (FT_New_Face(bbutil_utf8_library, path, 0, &bbutil_utf8_face) ||
            FT_Set_Char_Size(bbutil_utf8_face, point_size * 64,
                point_size * 64, (FT_UInt)dpi, (FT_UInt)dpi)) {
        if (bbutil_utf8_face) {
            FT_Done_Face(bbutil_utf8_face);
            bbutil_utf8_face = NULL;
        }
        FT_Done_FreeType(bbutil_utf8_library);
        bbutil_utf8_library = NULL;
        return 0;
    }
    if (fallback_path && fallback_path[0] &&
            strcmp(path, fallback_path) != 0 &&
            !FT_New_Face(bbutil_utf8_library, fallback_path, 0,
                &bbutil_utf8_fallback_face)) {
        if (!FT_Set_Char_Size(bbutil_utf8_fallback_face, point_size * 64,
                    point_size * 64, (FT_UInt)dpi, (FT_UInt)dpi)) {
            fallback_ready = 1;
        } else {
            FT_Done_Face(bbutil_utf8_fallback_face);
            bbutil_utf8_fallback_face = NULL;
        }
    }
    bbutil_utf8_ascent = (int)(bbutil_utf8_face->size->metrics.ascender >> 6);
    bbutil_utf8_line_height =
        (int)(bbutil_utf8_face->size->metrics.height >> 6);
    if (fallback_ready) {
        int fallback_ascent = (int)(
                bbutil_utf8_fallback_face->size->metrics.ascender >> 6);
        int fallback_height = (int)(
                bbutil_utf8_fallback_face->size->metrics.height >> 6);

        if (fallback_ascent > bbutil_utf8_ascent)
            bbutil_utf8_ascent = fallback_ascent;
        if (fallback_height > bbutil_utf8_line_height)
            bbutil_utf8_line_height = fallback_height;
    }
    if (bbutil_utf8_line_height < 4)
        bbutil_utf8_line_height = point_size * 2;
    bbutil_utf8_state = 1;
    return 1;
}

void bbutil_shutdown_utf8_text(void)
{
    int index;

    for (index = 0; index < BBUTIL_UTF8_CACHE; ++index) {
        if (bbutil_utf8_cache[index].texture)
            glDeleteTextures(1, &bbutil_utf8_cache[index].texture);
    }
    memset(bbutil_utf8_cache, 0, sizeof(bbutil_utf8_cache));
    if (bbutil_utf8_fallback_face) {
        FT_Done_Face(bbutil_utf8_fallback_face);
        bbutil_utf8_fallback_face = NULL;
    }
    if (bbutil_utf8_face) {
        FT_Done_Face(bbutil_utf8_face);
        bbutil_utf8_face = NULL;
    }
    if (bbutil_utf8_library) {
        FT_Done_FreeType(bbutil_utf8_library);
        bbutil_utf8_library = NULL;
    }
    bbutil_utf8_state = 0;
    bbutil_utf8_ascent = 0;
    bbutil_utf8_line_height = 0;
    bbutil_utf8_clock = 0;
}

static int bbutil_utf8_pot(int value)
{
    int result = 1;

    while (result < value)
        result <<= 1;
    return result;
}

static bbutil_utf8_entry_t *bbutil_utf8_lookup(const char *text)
{
    int index;
    int victim = 0;
    size_t offset = 0;
    unsigned long codepoint;
    int pen = 0;
    int width;
    int height;
    size_t text_length;
    GLubyte *pixels;

    text_length = strlen(text);

    for (index = 0; index < BBUTIL_UTF8_CACHE; ++index) {
        if (bbutil_utf8_cache[index].texture &&
                strcmp(bbutil_utf8_cache[index].text, text) == 0) {
            bbutil_utf8_cache[index].stamp = ++bbutil_utf8_clock;
            return &bbutil_utf8_cache[index];
        }
        if (!bbutil_utf8_cache[index].texture ||
                bbutil_utf8_cache[index].stamp <
                    bbutil_utf8_cache[victim].stamp)
            victim = index;
    }

    /* Measure. */
    while (bbutil_utf8_decode(text, text_length, &offset, &codepoint)) {
        FT_Face face = bbutil_utf8_face_for_codepoint(codepoint);

        if (!face || FT_Load_Char(face, codepoint, FT_LOAD_RENDER))
            continue;
        pen += (int)(face->glyph->advance.x >> 6);
    }
    if (pen <= 0)
        return NULL;
    width = pen + 2;
    height = bbutil_utf8_line_height + 2;
    pixels = (GLubyte *)calloc((size_t)bbutil_utf8_pot(width) *
            (size_t)bbutil_utf8_pot(height) * 4, 1);
    if (!pixels)
        return NULL;

    /* Blit. */
    {
        int pot_width = bbutil_utf8_pot(width);
        int pot_height = bbutil_utf8_pot(height);

        offset = 0;
        pen = 0;
        while (bbutil_utf8_decode(text, text_length, &offset, &codepoint)) {
            FT_Face face = bbutil_utf8_face_for_codepoint(codepoint);
            FT_GlyphSlot slot;
            int row;
            int column;

            if (!face || FT_Load_Char(face, codepoint, FT_LOAD_RENDER))
                continue;
            slot = face->glyph;
            for (row = 0; row < (int)slot->bitmap.rows; ++row) {
                int y = bbutil_utf8_ascent - slot->bitmap_top + row;
                int sink_y;

                if (y < 0 || y >= height)
                    continue;
                /* FreeType's first bitmap row is the visual top, while the
                 * generic texture quad maps v=0 to its visual bottom. Store
                 * logical rows bottom-up so Korean is not vertically flipped. */
                sink_y = height - 1 - y;
                for (column = 0; column < (int)slot->bitmap.width; ++column) {
                    int x = pen + slot->bitmap_left + column;
                    GLubyte coverage;
                    size_t sink;

                    if (x < 0 || x >= pot_width)
                        continue;
                    coverage = slot->bitmap.buffer[row * slot->bitmap.pitch +
                        column];
                    if (!coverage)
                        continue;
                    sink = ((size_t)sink_y * (size_t)pot_width +
                            (size_t)x) * 4;
                    pixels[sink + 0] = 255;
                    pixels[sink + 1] = 255;
                    pixels[sink + 2] = 255;
                    pixels[sink + 3] = coverage;
                }
            }
            pen += (int)(slot->advance.x >> 6);
        }

        if (bbutil_utf8_cache[victim].texture) {
            glDeleteTextures(1, &bbutil_utf8_cache[victim].texture);
            bbutil_utf8_cache[victim].texture = 0;
        }
        /* A stale error from unrelated overlay drawing must not make this
         * successful upload look like a missing glyph and fall back to boxes. */
        (void)glGetError();
        glGenTextures(1, &bbutil_utf8_cache[victim].texture);
        if (!bbutil_utf8_cache[victim].texture) {
            free(pixels);
            return NULL;
        }
        glBindTexture(GL_TEXTURE_2D, bbutil_utf8_cache[victim].texture);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
        glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
        glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA, pot_width, pot_height, 0,
                GL_RGBA, GL_UNSIGNED_BYTE, pixels);
        free(pixels);
        if (glGetError() != GL_NO_ERROR) {
            glDeleteTextures(1, &bbutil_utf8_cache[victim].texture);
            bbutil_utf8_cache[victim].texture = 0;
            return NULL;
        }
        snprintf(bbutil_utf8_cache[victim].text,
                sizeof(bbutil_utf8_cache[victim].text), "%s", text);
        bbutil_utf8_cache[victim].width = width;
        bbutil_utf8_cache[victim].height = height;
        bbutil_utf8_cache[victim].pot_width = pot_width;
        bbutil_utf8_cache[victim].pot_height = pot_height;
        bbutil_utf8_cache[victim].stamp = ++bbutil_utf8_clock;
    }
    return &bbutil_utf8_cache[victim];
}

int bbutil_render_utf8_text(const char *msg, float x, float y,
        float r, float g, float b, float a)
{
    bbutil_utf8_entry_t *entry;

    if (bbutil_utf8_state != 1 || !msg || !msg[0] ||
            strlen(msg) >= BBUTIL_UTF8_MAX_TEXT)
        return EXIT_FAILURE;
    entry = bbutil_utf8_lookup(msg);
    if (!entry || !entry->texture)
        return EXIT_FAILURE;
    return bbutil_render_texture(entry->texture,
            (float)entry->width / (float)entry->pot_width,
            (float)entry->height / (float)entry->pot_height,
            x, y - (float)(entry->height - bbutil_utf8_ascent),
            (float)entry->width, (float)entry->height, r, g, b, a, 0);
}

int bbutil_measure_utf8_text(const char *msg, float *width)
{
    bbutil_utf8_entry_t *entry;

    if (bbutil_utf8_state != 1 || !msg || strlen(msg) >= BBUTIL_UTF8_MAX_TEXT)
        return EXIT_FAILURE;
    if (!msg[0]) {
        if (width)
            *width = 0.0f;
        return EXIT_SUCCESS;
    }
    entry = bbutil_utf8_lookup(msg);
    if (!entry)
        return EXIT_FAILURE;
    if (width)
        *width = (float)entry->width;
    return EXIT_SUCCESS;
}

void bbutil_render_text(font_t* font, const char* msg, float x, float y, float r, float g, float b, float a) {
    size_t i;
    size_t msg_len;
    GLfloat *vertices;
    GLfloat *texture_coords;
    GLushort* indices;

    float pen_x = 0.0f;

    if (!font) {
        fprintf(stderr, "Font must not be null\n");
        return;
    }

    if (!font->initialized) {
        fprintf(stderr, "Font has not been loaded\n");
        return;
    }

    if (!msg) {
        return;
    }

    msg_len = strlen(msg);
    if (msg_len == 0) {
        return;
    }
    if (msg_len > (size_t)USHRT_MAX / 4u) {
        fprintf(stderr, "Text is too long to render: %lu bytes\n",
                (unsigned long)msg_len);
        return;
    }
#ifdef USING_GL20
    if (!bbutil_init_text_program()) {
        return;
    }
#endif

    vertices = (GLfloat*) malloc(sizeof(GLfloat) * 8 * msg_len);
    texture_coords = (GLfloat*) malloc(sizeof(GLfloat) * 8 * msg_len);
    indices = (GLushort*) malloc(sizeof(GLushort) * 6 * msg_len);
    if (!vertices || !texture_coords || !indices) {
        fprintf(stderr, "Unable to allocate text rendering buffers\n");
        free(vertices);
        free(texture_coords);
        free(indices);
        return;
    }

    for(i = 0; i < msg_len; ++i) {
        unsigned int c = (unsigned char)msg[i];
        if (c >= 128u) {
            c = (unsigned int)'?';
        }

        vertices[8 * i + 0] = x + pen_x + font->offset_x[c];
        vertices[8 * i + 1] = y + font->offset_y[c];
        vertices[8 * i + 2] = vertices[8 * i + 0] + font->width[c];
        vertices[8 * i + 3] = vertices[8 * i + 1];
        vertices[8 * i + 4] = vertices[8 * i + 0];
        vertices[8 * i + 5] = vertices[8 * i + 1] + font->height[c];
        vertices[8 * i + 6] = vertices[8 * i + 2];
        vertices[8 * i + 7] = vertices[8 * i + 5];

        texture_coords[8 * i + 0] = font->tex_x1[c];
        texture_coords[8 * i + 1] = font->tex_y2[c];
        texture_coords[8 * i + 2] = font->tex_x2[c];
        texture_coords[8 * i + 3] = font->tex_y2[c];
        texture_coords[8 * i + 4] = font->tex_x1[c];
        texture_coords[8 * i + 5] = font->tex_y1[c];
        texture_coords[8 * i + 6] = font->tex_x2[c];
        texture_coords[8 * i + 7] = font->tex_y1[c];

        indices[i * 6 + 0] = 4 * i + 0;
        indices[i * 6 + 1] = 4 * i + 1;
        indices[i * 6 + 2] = 4 * i + 2;
        indices[i * 6 + 3] = 4 * i + 2;
        indices[i * 6 + 4] = 4 * i + 1;
        indices[i * 6 + 5] = 4 * i + 3;

        //Assume we are only working with typewriter fonts
        pen_x += font->advance[c];
    }
#ifdef USING_GL11
    glEnable(GL_TEXTURE_2D);
    glEnable(GL_BLEND);

    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

    glEnableClientState(GL_VERTEX_ARRAY);
    glEnableClientState(GL_TEXTURE_COORD_ARRAY);

    glColor4f(r, g, b, a);

    glVertexPointer(2, GL_FLOAT, 0, vertices);
    glTexCoordPointer(2, GL_FLOAT, 0, texture_coords);
    glBindTexture(GL_TEXTURE_2D, font->font_texture);

    glDrawElements(GL_TRIANGLES, 6 * msg_len, GL_UNSIGNED_SHORT, indices);
    bbutil_native_gpu_command_checkpoint();

    glDisableClientState(GL_TEXTURE_COORD_ARRAY);
    glDisableClientState(GL_VERTEX_ARRAY);
    glDisable(GL_TEXTURE_2D);
    glDisable(GL_BLEND);
#elif defined USING_GL20
    glEnable(GL_BLEND);

    //Map text coordinates from (0...surface width, 0...surface height) to (-1...1, -1...1)
    //this make our vertex shader very simple and also works irrespective of orientation changes
    EGLint surface_width, surface_height;

    {
        EGLSurface draw_surface = eglGetCurrentSurface(EGL_DRAW);
        if (draw_surface == EGL_NO_SURFACE ||
            !eglQuerySurface(egl_disp, draw_surface, EGL_WIDTH, &surface_width) ||
            !eglQuerySurface(egl_disp, draw_surface, EGL_HEIGHT, &surface_height) ||
            surface_width <= 0 || surface_height <= 0) {
            fprintf(stderr, "Unable to query EGL surface size\n");
            free(vertices);
            free(texture_coords);
            free(indices);
            return;
        }
    }

    for(i = 0; i < 4 * msg_len; ++i) {
        vertices[2 * i + 0] = 2 * vertices[2 * i + 0] / surface_width - 1.0f;
        vertices[2 * i + 1] = 2 * vertices[2 * i + 1] / surface_height - 1.0f;
    }

    //Render text
    glUseProgram(text_rendering_program);

    glBlendFunc(GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

    glBindBuffer(GL_ARRAY_BUFFER, 0);

    glActiveTexture(GL_TEXTURE0);
    glBindTexture(GL_TEXTURE_2D, font->font_texture);
    glUniform1i(textureLoc, 0);

    glUniform4f(colorLoc, r, g, b, a);

    glEnableVertexAttribArray(positionLoc);
    glVertexAttribPointer(positionLoc, 2, GL_FLOAT, GL_FALSE, 0, vertices);

    glEnableVertexAttribArray(texcoordLoc);
    glVertexAttribPointer(texcoordLoc, 2, GL_FLOAT, GL_FALSE, 0, texture_coords);

       //Draw the string
    glDrawElements(GL_TRIANGLES, (GLsizei)(6u * msg_len), GL_UNSIGNED_SHORT, indices);
    bbutil_native_gpu_command_checkpoint();

    glDisableVertexAttribArray(positionLoc);
    glDisableVertexAttribArray(texcoordLoc);
#else
    fprintf(stderr, "bbutil should be compiled with either USING_GL11 or USING_GL20 -D flags\n");
#endif

    free(vertices);
    free(texture_coords);
    free(indices);
}

int bbutil_render_texture(unsigned int tex, float tex_x, float tex_y,
        float x, float y, float width, float height,
        float r, float g, float b, float a, int premultiplied_alpha) {
    if (!tex || width <= 0.0f || height <= 0.0f ||
            tex_x <= 0.0f || tex_y <= 0.0f) {
        return EXIT_FAILURE;
    }
    (void)glGetError();
#ifdef USING_GL11
    {
        const GLfloat vertices[] = {
            x, y,
            x + width, y,
            x, y + height,
            x + width, y + height
        };
        const GLfloat texture_coords[] = {
            0.0f, 0.0f,
            tex_x, 0.0f,
            0.0f, tex_y,
            tex_x, tex_y
        };
        const GLushort indices[] = { 0, 1, 2, 2, 1, 3 };

        glEnable(GL_TEXTURE_2D);
        glEnable(GL_BLEND);
        glBlendFunc(premultiplied_alpha ? GL_ONE : GL_SRC_ALPHA,
                GL_ONE_MINUS_SRC_ALPHA);
        glEnableClientState(GL_VERTEX_ARRAY);
        glEnableClientState(GL_TEXTURE_COORD_ARRAY);
        glColor4f(r, g, b, a);
        glVertexPointer(2, GL_FLOAT, 0, vertices);
        glTexCoordPointer(2, GL_FLOAT, 0, texture_coords);
        glBindTexture(GL_TEXTURE_2D, tex);
        glDrawElements(GL_TRIANGLES, 6, GL_UNSIGNED_SHORT, indices);
        bbutil_native_gpu_command_checkpoint();
        glDisableClientState(GL_TEXTURE_COORD_ARRAY);
        glDisableClientState(GL_VERTEX_ARRAY);
        glDisable(GL_TEXTURE_2D);
        glDisable(GL_BLEND);
    }
#elif defined USING_GL20
    {
        EGLint surface_width = 0;
        EGLint surface_height = 0;
        EGLSurface draw_surface = eglGetCurrentSurface(EGL_DRAW);
        GLfloat vertices[8];
        const GLfloat texture_coords[] = {
            0.0f, 0.0f,
            tex_x, 0.0f,
            0.0f, tex_y,
            tex_x, tex_y
        };
        const GLushort indices[] = { 0, 1, 2, 2, 1, 3 };

        if (!bbutil_init_text_program() || draw_surface == EGL_NO_SURFACE ||
                !eglQuerySurface(egl_disp, draw_surface, EGL_WIDTH,
                    &surface_width) ||
                !eglQuerySurface(egl_disp, draw_surface, EGL_HEIGHT,
                    &surface_height) ||
                surface_width <= 0 || surface_height <= 0) {
            return EXIT_FAILURE;
        }
        vertices[0] = 2.0f * x / surface_width - 1.0f;
        vertices[1] = 2.0f * y / surface_height - 1.0f;
        vertices[2] = 2.0f * (x + width) / surface_width - 1.0f;
        vertices[3] = vertices[1];
        vertices[4] = vertices[0];
        vertices[5] = 2.0f * (y + height) / surface_height - 1.0f;
        vertices[6] = vertices[2];
        vertices[7] = vertices[5];

        glUseProgram(text_rendering_program);
        glEnable(GL_BLEND);
        glBlendFunc(premultiplied_alpha ? GL_ONE : GL_SRC_ALPHA,
                GL_ONE_MINUS_SRC_ALPHA);
        glBindBuffer(GL_ARRAY_BUFFER, 0);
        glActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, tex);
        glUniform1i(textureLoc, 0);
        glUniform4f(colorLoc, r, g, b, a);
        glEnableVertexAttribArray(positionLoc);
        glEnableVertexAttribArray(texcoordLoc);
        glVertexAttribPointer(positionLoc, 2, GL_FLOAT, GL_FALSE, 0,
                vertices);
        glVertexAttribPointer(texcoordLoc, 2, GL_FLOAT, GL_FALSE, 0,
                texture_coords);
        glDrawElements(GL_TRIANGLES, 6, GL_UNSIGNED_SHORT, indices);
        bbutil_native_gpu_command_checkpoint();
        glDisableVertexAttribArray(texcoordLoc);
        glDisableVertexAttribArray(positionLoc);
        glDisable(GL_BLEND);
    }
#else
    return EXIT_FAILURE;
#endif
    return glGetError() == GL_NO_ERROR ? EXIT_SUCCESS : EXIT_FAILURE;
}

void bbutil_destroy_font(font_t* font) {
    if (!font) {
        return;
    }

    glDeleteTextures(1, &(font->font_texture));

    free(font);
}

void bbutil_render_text_centered(font_t* font, const char* msg,
        float x, float y, float width, float height,
        float r, float g, float b, float a) {
    float pen_x = 0.0f;
    float min_x = 0.0f;
    float min_y = 0.0f;
    float max_x = 0.0f;
    float max_y = 0.0f;
    int first = 1;
    int i;

    if (!font || !msg || !msg[0]) {
        return;
    }
    for (i = 0; msg[i]; ++i) {
        int c = (unsigned char)msg[i];
        if (c >= 128) c = '?';
        float left = pen_x + font->offset_x[c];
        float bottom = font->offset_y[c];
        float right = left + font->width[c];
        float top = bottom + font->height[c];

        if (first || left < min_x) min_x = left;
        if (first || bottom < min_y) min_y = bottom;
        if (first || right > max_x) max_x = right;
        if (first || top > max_y) max_y = top;
        first = 0;
        pen_x += font->advance[c];
    }
    bbutil_render_text(font, msg,
            x + (width - (max_x - min_x)) * 0.5f - min_x,
            y + (height - (max_y - min_y)) * 0.5f - min_y,
            r, g, b, a);
}

void bbutil_measure_text(font_t* font, const char* msg, float* width, float* height) {
    size_t i;
    size_t msg_len;

    if (!font || !msg) {
        return;
    }

    msg_len = strlen(msg);

    if (width) {
        //Width of a text rectangle is a sum advances for every glyph in a string
        *width = 0.0f;

        for(i = 0; i < msg_len; ++i) {
            unsigned int c = (unsigned char)msg[i];
            if (c >= 128u) c = (unsigned int)'?';
            *width += font->advance[c];
        }
    }

    if (height) {
        //Height of a text rectangle is a high of a tallest glyph in a string
        *height = 0.0f;

        for(i = 0; i < msg_len; ++i) {
            unsigned int c = (unsigned char)msg[i];
            if (c >= 128u) c = (unsigned int)'?';

            if (*height < font->height[c]) {
                *height = font->height[c];
            }
        }
    }
}

int bbutil_load_texture(const char* filename, int* width, int* height, float* tex_x, float* tex_y, unsigned int *tex) {
    FILE *fp = NULL;
    png_structp png_ptr = NULL;
    png_infop info_ptr = NULL;
    png_infop end_info = NULL;
    png_byte * volatile image_data = NULL;
    png_bytep * volatile row_pointers = NULL;
    png_byte header[8];
    png_uint_32 image_width = 0;
    png_uint_32 image_height = 0;
    png_uint_32 i;
    png_size_t rowbytes;
    GLuint format;
    GLint gl_error;
    int bit_depth;
    int color_type;
    int tex_width;
    int tex_height;
    volatile int result = EXIT_FAILURE;

    if (!filename || !tex) {
        return EXIT_FAILURE;
    }
    *tex = 0;
    fp = fopen(filename, "rb");
    if (!fp || fread(header, 1, sizeof(header), fp) != sizeof(header) ||
            png_sig_cmp(header, 0, sizeof(header)) != 0) {
        goto cleanup;
    }

    png_ptr = png_create_read_struct(PNG_LIBPNG_VER_STRING, NULL, NULL, NULL);
    if (!png_ptr) goto cleanup;
    info_ptr = png_create_info_struct(png_ptr);
    end_info = png_create_info_struct(png_ptr);
    if (!info_ptr || !end_info) goto cleanup;
    if (setjmp(png_jmpbuf(png_ptr))) {
        fprintf(stderr, "libpng failed while reading texture: %s\n", filename);
        goto cleanup;
    }

    png_init_io(png_ptr, fp);
    png_set_sig_bytes(png_ptr, sizeof(header));
    png_read_info(png_ptr, info_ptr);
    png_get_IHDR(png_ptr, info_ptr, &image_width, &image_height,
            &bit_depth, &color_type, NULL, NULL, NULL);
    if (image_width == 0 || image_height == 0 ||
            image_width > (png_uint_32)INT_MAX ||
            image_height > (png_uint_32)INT_MAX) {
        fprintf(stderr, "Invalid PNG dimensions for texture: %s\n", filename);
        goto cleanup;
    }
    switch (color_type) {
    case PNG_COLOR_TYPE_RGBA:
        format = GL_RGBA;
        break;
    case PNG_COLOR_TYPE_RGB:
        format = GL_RGB;
        break;
    default:
        fprintf(stderr, "Unsupported PNG color type (%d) for texture: %s\n",
                color_type, filename);
        goto cleanup;
    }

    png_read_update_info(png_ptr, info_ptr);
    rowbytes = png_get_rowbytes(png_ptr, info_ptr);
    if (rowbytes == 0 || (size_t)image_height > SIZE_MAX / (size_t)rowbytes ||
            (size_t)image_height > SIZE_MAX / sizeof(*row_pointers)) {
        fprintf(stderr, "PNG texture allocation would overflow: %s\n", filename);
        goto cleanup;
    }
    image_data = (png_byte*)malloc((size_t)rowbytes * (size_t)image_height);
    row_pointers = (png_bytep*)malloc(sizeof(*row_pointers) * (size_t)image_height);
    if (!image_data || !row_pointers) {
        fprintf(stderr, "Unable to allocate PNG texture buffers: %s\n", filename);
        goto cleanup;
    }
    for (i = 0; i < image_height; ++i) {
        row_pointers[image_height - 1u - i] = image_data + (size_t)i * rowbytes;
    }
    png_read_image(png_ptr, row_pointers);
    png_read_end(png_ptr, end_info);

    tex_width = nextp2((int)image_width);
    tex_height = nextp2((int)image_height);
    if (tex_width <= 0 || tex_height <= 0) {
        fprintf(stderr, "PNG texture dimensions exceed OpenGL limits: %s\n", filename);
        goto cleanup;
    }
    glGenTextures(1, tex);
    glBindTexture(GL_TEXTURE_2D, *tex);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    if (tex_width != (int)image_width || tex_height != (int)image_height) {
        glTexImage2D(GL_TEXTURE_2D, 0, format, tex_width, tex_height, 0,
                format, GL_UNSIGNED_BYTE, NULL);
        glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, (GLsizei)image_width,
                (GLsizei)image_height, format, GL_UNSIGNED_BYTE, image_data);
    } else {
        glTexImage2D(GL_TEXTURE_2D, 0, format, tex_width, tex_height, 0,
                format, GL_UNSIGNED_BYTE, image_data);
    }
    gl_error = glGetError();
    if (gl_error != GL_NO_ERROR || *tex == 0) {
        fprintf(stderr, "GL texture upload failed error=%d file=%s\n",
                gl_error, filename);
        goto cleanup;
    }

    if (width) *width = (int)image_width;
    if (height) *height = (int)image_height;
    if (tex_x) *tex_x = ((float)image_width - 0.5f) / (float)tex_width;
    if (tex_y) *tex_y = ((float)image_height - 0.5f) / (float)tex_height;
    result = EXIT_SUCCESS;

cleanup:
    if (result != EXIT_SUCCESS && tex && *tex) {
        glDeleteTextures(1, tex);
        *tex = 0;
    }
    if (png_ptr) {
        png_destroy_read_struct(&png_ptr,
                info_ptr ? &info_ptr : (png_infopp)NULL,
                end_info ? &end_info : (png_infopp)NULL);
    }
    free(image_data);
    free(row_pointers);
    if (fp) fclose(fp);
    return result;
}

int bbutil_calculate_dpi(screen_context_t ctx) {
    int rc;
    int screen_phys_size[2];

    (void)ctx;

    rc = screen_get_display_property_iv(screen_disp, SCREEN_PROPERTY_PHYSICAL_SIZE, screen_phys_size);
    if (rc) {
        perror("screen_get_display_property_iv");
        bbutil_terminate();
        return EXIT_FAILURE;
    }

    //Simulator will return 0,0 for physical size of the screen, so use 170 as default dpi
    if ((screen_phys_size[0] == 0) && (screen_phys_size[1] == 0)) {
        return 170;
    } else {
        int screen_resolution[2];
        rc = screen_get_display_property_iv(screen_disp, SCREEN_PROPERTY_SIZE, screen_resolution);
        if (rc) {
            perror("screen_get_display_property_iv");
            bbutil_terminate();
            return EXIT_FAILURE;
        }
        double diagonal_pixels = sqrt(screen_resolution[0] * screen_resolution[0] + screen_resolution[1] * screen_resolution[1]);
        double diagonal_inches = 0.0393700787 * sqrt(screen_phys_size[0] * screen_phys_size[0] + screen_phys_size[1] * screen_phys_size[1]);
        return (int)(diagonal_pixels / diagonal_inches + 0.5);

    }
}

int bbutil_rotate_screen_surface(int angle) {
    int rc, rotation, skip = 1, temp;;
    EGLint interval = 1;
    int size[2];

    if ((angle != 0) && (angle != 90) && (angle != 180) && (angle != 270)) {
        fprintf(stderr, "Invalid angle\n");
        return EXIT_FAILURE;
    }

    rc = screen_get_window_property_iv(screen_win, SCREEN_PROPERTY_ROTATION, &rotation);
    if (rc) {
        perror("screen_set_window_property_iv");
        return EXIT_FAILURE;
    }

    rc = screen_get_window_property_iv(screen_win, SCREEN_PROPERTY_BUFFER_SIZE, size);
    if (rc) {
        perror("screen_set_window_property_iv");
        return EXIT_FAILURE;
    }

    switch (angle - rotation) {
        case -270:
        case -90:
        case 90:
        case 270:
            temp = size[0];
            size[0] = size[1];
            size[1] = temp;
            skip = 0;
            break;
    }

    if (!skip) {
        rc = eglMakeCurrent(egl_disp, NULL, NULL, NULL);
        if (rc != EGL_TRUE) {
            bbutil_egl_perror("eglMakeCurrent");
            return EXIT_FAILURE;
        }

        rc = eglDestroySurface(egl_disp, egl_surf);
        if (rc != EGL_TRUE) {
            bbutil_egl_perror("eglMakeCurrent");
            return EXIT_FAILURE;
        }

        rc = screen_set_window_property_iv(screen_win, SCREEN_PROPERTY_SOURCE_SIZE, size);
        if (rc) {
            perror("screen_set_window_property_iv");
            return EXIT_FAILURE;
        }

        rc = screen_set_window_property_iv(screen_win, SCREEN_PROPERTY_BUFFER_SIZE, size);
        if (rc) {
            perror("screen_set_window_property_iv");
            return EXIT_FAILURE;
        }
        egl_surf = eglCreateWindowSurface(egl_disp, egl_conf, screen_win, NULL);
        if (egl_surf == EGL_NO_SURFACE) {
            bbutil_egl_perror("eglCreateWindowSurface");
            return EXIT_FAILURE;
        }

        rc = eglMakeCurrent(egl_disp, egl_surf, egl_surf, egl_ctx);
        if (rc != EGL_TRUE) {
            bbutil_egl_perror("eglMakeCurrent");
            return EXIT_FAILURE;
        }

        rc = eglSwapInterval(egl_disp, interval);
        if (rc != EGL_TRUE) {
            bbutil_egl_perror("eglSwapInterval");
            return EXIT_FAILURE;
        }
    }

    rc = screen_set_window_property_iv(screen_win, SCREEN_PROPERTY_ROTATION, &angle);
    if (rc) {
        perror("screen_set_window_property_iv");
        return EXIT_FAILURE;
    }

    return EXIT_SUCCESS;
}
