/*
 * BB10/QNX OpenMAX AL -> Screen buffer -> EGLImage playback probe.
 *
 * This deliberately lives outside WebKit.  It establishes whether the Q20
 * hardware AVC decoder can deliver a bounded 720-class stream, whether the
 * returned screen_buffer_t can be imported without a CPU copy, and whether
 * buffer ownership remains valid until the GPU has consumed the frame.
 */
#define GL_GLEXT_PROTOTYPES 1

#include <EGL/egl.h>
#include <EGL/eglext.h>
#include <GLES2/gl2.h>
#include <GLES2/gl2ext.h>
#include <OMXAL/OpenMAXAL.h>
#include <OMXAL/OpenMAXAL_Android.h>
#include <OMXAL/OpenMAXAL_QNX.h>
#include <bps/bps.h>
#include <bps/navigator.h>
#include <screen/screen.h>

#include <errno.h>
#include <signal.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <sys/resource.h>
#include <time.h>
#include <unistd.h>

#ifdef E22_BUILD_DEBUG
#define E22_BUILD_FLAVOR "Debug"
#else
#define E22_BUILD_FLAVOR "Release"
#endif

#define E22_DISPLAY_WIDTH 720
#define E22_DISPLAY_HEIGHT 720
#define E22_MAX_FRAMES 4096

typedef EGLImageKHR(EGLAPIENTRYP E22CreateImageProc)(
    EGLDisplay, EGLContext, EGLenum, EGLClientBuffer, const EGLint *);
typedef EGLBoolean(EGLAPIENTRYP E22DestroyImageProc)(EGLDisplay, EGLImageKHR);
typedef void(GL_APIENTRYP E22ImageTargetTextureProc)(GLenum, GLeglImageOES);

typedef struct {
    screen_context_t screen_context;
    screen_window_t render_window;
    screen_display_t screen_display;
    EGLDisplay egl_display;
    EGLConfig egl_config;
    EGLContext egl_context;
    EGLSurface egl_surface;
    E22CreateImageProc create_image;
    E22DestroyImageProc destroy_image;
    E22ImageTargetTextureProc image_target_texture;
    GLuint external_program;
    GLuint texture_program;
    GLuint texture;
    bool external_texture_supported;
    int display_width;
    int display_height;
    char window_group[64];
} RenderState;

typedef struct {
    const char *file_name;
    int expected_width;
    int expected_height;
    int expected_fps;
    int expected_frames;
    bool has_audio;
} Fixture;

typedef struct {
    volatile sig_atomic_t reached_end;
    volatile sig_atomic_t stalled;
} PlaybackSignals;

static volatile sig_atomic_t g_stop_requested;

static void log_line(const char *format, ...)
{
    va_list arguments;

    va_start(arguments, format);
    vfprintf(stdout, format, arguments);
    va_end(arguments);
    fputc('\n', stdout);
    fflush(stdout);
}

static int64_t monotonic_ns(void)
{
    struct timespec value;

    if (clock_gettime(CLOCK_MONOTONIC, &value) != 0)
        return 0;
    return (int64_t)value.tv_sec * 1000000000LL + value.tv_nsec;
}

static double timeval_seconds(const struct timeval *value)
{
    return (double)value->tv_sec + (double)value->tv_usec / 1000000.0;
}

static void handle_signal(int signal_number)
{
    (void)signal_number;
    g_stop_requested = 1;
}

static void handle_realize_alarm(int signal_number)
{
    static const char message[] =
        "E22_REALIZE_WATCHDOG status=timeout stage=sync-prequeued\n";

    (void)signal_number;
    (void)write(STDOUT_FILENO, message, sizeof(message) - 1);
    _exit(124);
}

static void XAAPIENTRY play_callback(
    XAPlayItf caller, void *context, XAuint32 event)
{
    PlaybackSignals *signals = (PlaybackSignals *)context;

    (void)caller;
    if (!signals)
        return;
    if (event & XA_PLAYEVENT_HEADATEND)
        signals->reached_end = 1;
    if (event & XA_PLAYEVENT_HEADSTALLED)
        signals->stalled = 1;
}

static bool xa_ok(XAresult result, const char *operation)
{
    if (result == XA_RESULT_SUCCESS)
        return true;
    log_line("E22_XA_ERROR operation=%s result=0x%08x", operation,
        (unsigned)result);
    return false;
}

static void log_buffer_metadata(const Fixture *fixture, int frame_index,
    const XAQNXBufferItem *item)
{
    const unsigned char *cursor;
    unsigned metadata_index = 0;

    if (frame_index >= 4 || !item)
        return;
    log_line("E22_BUFFER_METADATA file=%s frame=%d items=%u pointer=%p",
        fixture->file_name, frame_index, (unsigned)item->itemsLength,
        (const void *)item->pItems);
    if (!item->pItems || !item->itemsLength)
        return;

    cursor = (const unsigned char *)item->pItems;
    while (metadata_index < item->itemsLength && metadata_index < 16) {
        const XAAndroidBufferItem *metadata =
            (const XAAndroidBufferItem *)cursor;
        size_t total_size = sizeof(XAAndroidBufferItem) + metadata->itemSize;
        char hexadecimal[65];
        size_t displayed = metadata->itemSize < 16 ? metadata->itemSize : 16;
        size_t index;

        if (metadata->itemSize > 1024) {
            log_line("E22_BUFFER_METADATA_ERROR file=%s frame=%d index=%u "
                "key=%u size=%u reason=oversize", fixture->file_name,
                frame_index, metadata_index, (unsigned)metadata->itemKey,
                (unsigned)metadata->itemSize);
            break;
        }
        for (index = 0; index < displayed; ++index)
            (void)snprintf(hexadecimal + index * 2,
                sizeof(hexadecimal) - index * 2, "%02x",
                (unsigned)metadata->itemData[index]);
        hexadecimal[displayed * 2] = '\0';
        if (metadata->itemKey == XAQ_ITEMKEY_TIMESTAMP &&
            metadata->itemSize >= sizeof(XAAint64)) {
            XAAint64 timestamp = 0;

            memcpy(&timestamp, metadata->itemData, sizeof(timestamp));
            log_line("E22_BUFFER_METADATA_ITEM file=%s frame=%d index=%u "
                "key=timestamp size=%u value=%lld hex=%s",
                fixture->file_name, frame_index, metadata_index,
                (unsigned)metadata->itemSize, (long long)timestamp,
                hexadecimal);
        } else {
            log_line("E22_BUFFER_METADATA_ITEM file=%s frame=%d index=%u "
                "key=%u size=%u hex=%s", fixture->file_name, frame_index,
                metadata_index, (unsigned)metadata->itemKey,
                (unsigned)metadata->itemSize, hexadecimal);
        }
        cursor += (total_size + 3U) & ~3U;
        ++metadata_index;
    }
}

static void log_egl_error(const char *operation)
{
    log_line("E22_EGL_ERROR operation=%s error=0x%04x", operation,
        (unsigned)eglGetError());
}

static GLuint compile_shader(GLenum type, const char *source, const char *name)
{
    GLuint shader = glCreateShader(type);
    GLint status = GL_FALSE;

    if (!shader)
        return 0;
    glShaderSource(shader, 1, &source, NULL);
    glCompileShader(shader);
    glGetShaderiv(shader, GL_COMPILE_STATUS, &status);
    if (status != GL_TRUE) {
        char message[1024];
        GLsizei length = 0;
        glGetShaderInfoLog(shader, sizeof(message), &length, message);
        log_line("E22_GL_SHADER_ERROR name=%s message=%.*s", name,
            (int)length, message);
        glDeleteShader(shader);
        return 0;
    }
    return shader;
}

static GLuint create_program(bool external_texture)
{
    static const char vertex_source[] =
        "attribute vec2 a_position;\n"
        "attribute vec2 a_texcoord;\n"
        "varying vec2 v_texcoord;\n"
        "void main() {\n"
        "  gl_Position = vec4(a_position, 0.0, 1.0);\n"
        "  v_texcoord = a_texcoord;\n"
        "}\n";
    static const char external_fragment_source[] =
        "#extension GL_OES_EGL_image_external : require\n"
        "precision mediump float;\n"
        "varying vec2 v_texcoord;\n"
        "uniform samplerExternalOES u_texture;\n"
        "void main() { gl_FragColor = texture2D(u_texture, v_texcoord); }\n";
    static const char texture_fragment_source[] =
        "precision mediump float;\n"
        "varying vec2 v_texcoord;\n"
        "uniform sampler2D u_texture;\n"
        "void main() { gl_FragColor = texture2D(u_texture, v_texcoord); }\n";
    GLuint vertex_shader = 0;
    GLuint fragment_shader = 0;
    GLuint program = 0;
    GLint status = GL_FALSE;

    vertex_shader = compile_shader(GL_VERTEX_SHADER, vertex_source,
        external_texture ? "external-vertex" : "texture-vertex");
    fragment_shader = compile_shader(GL_FRAGMENT_SHADER,
        external_texture ? external_fragment_source : texture_fragment_source,
        external_texture ? "external-fragment" : "texture-fragment");
    if (!vertex_shader || !fragment_shader)
        goto cleanup;

    program = glCreateProgram();
    if (!program)
        goto cleanup;
    glAttachShader(program, vertex_shader);
    glAttachShader(program, fragment_shader);
    glBindAttribLocation(program, 0, "a_position");
    glBindAttribLocation(program, 1, "a_texcoord");
    glLinkProgram(program);
    glGetProgramiv(program, GL_LINK_STATUS, &status);
    if (status != GL_TRUE) {
        char message[1024];
        GLsizei length = 0;
        glGetProgramInfoLog(program, sizeof(message), &length, message);
        log_line("E22_GL_PROGRAM_ERROR external=%d message=%.*s",
            external_texture ? 1 : 0, (int)length, message);
        glDeleteProgram(program);
        program = 0;
    }

cleanup:
    if (vertex_shader)
        glDeleteShader(vertex_shader);
    if (fragment_shader)
        glDeleteShader(fragment_shader);
    return program;
}

static bool initialize_renderer(RenderState *state)
{
    EGLint config_count = 0;
    EGLint format = SCREEN_FORMAT_RGBA8888;
    EGLint context_attributes[] = {
        EGL_CONTEXT_CLIENT_VERSION, 2,
        EGL_NONE
    };
    EGLint config_attributes[] = {
        EGL_RED_SIZE, 8,
        EGL_GREEN_SIZE, 8,
        EGL_BLUE_SIZE, 8,
        EGL_ALPHA_SIZE, 8,
        EGL_SURFACE_TYPE, EGL_WINDOW_BIT,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_ES2_BIT,
        EGL_NONE
    };
    int usage = SCREEN_USAGE_OPENGL_ES2 | SCREEN_USAGE_NATIVE;
    int buffer_size[2] = { E22_DISPLAY_WIDTH, E22_DISPLAY_HEIGHT };
    int visible = 1;
    const char *extensions;

    memset(state, 0, sizeof(*state));
    state->egl_display = EGL_NO_DISPLAY;
    state->egl_context = EGL_NO_CONTEXT;
    state->egl_surface = EGL_NO_SURFACE;
    state->display_width = E22_DISPLAY_WIDTH;
    state->display_height = E22_DISPLAY_HEIGHT;

    if (screen_create_context(&state->screen_context,
            SCREEN_APPLICATION_CONTEXT) != 0) {
        log_line("E22_SCREEN_ERROR operation=create-context errno=%d", errno);
        return false;
    }
    if (screen_create_window(&state->render_window,
            state->screen_context) != 0) {
        log_line("E22_SCREEN_ERROR operation=create-render-window errno=%d", errno);
        return false;
    }
    (void)snprintf(state->window_group, sizeof(state->window_group),
        "BB10Browser44-E22-%ld", (long)getpid());
    if (screen_create_window_group(state->render_window,
            state->window_group) != 0) {
        log_line("E22_SCREEN_ERROR operation=create-window-group errno=%d", errno);
        return false;
    }
    if (screen_set_window_property_iv(state->render_window,
            SCREEN_PROPERTY_FORMAT, &format) != 0 ||
        screen_set_window_property_iv(state->render_window,
            SCREEN_PROPERTY_USAGE, &usage) != 0 ||
        screen_set_window_property_iv(state->render_window,
            SCREEN_PROPERTY_BUFFER_SIZE, buffer_size) != 0 ||
        screen_set_window_property_iv(state->render_window,
            SCREEN_PROPERTY_VISIBLE, &visible) != 0 ||
        screen_create_window_buffers(state->render_window, 2) != 0) {
        log_line("E22_SCREEN_ERROR operation=configure-render-window errno=%d", errno);
        return false;
    }
    if (screen_get_window_property_pv(state->render_window,
            SCREEN_PROPERTY_DISPLAY, (void **)&state->screen_display) == 0) {
        int actual_size[2] = { 0, 0 };
        if (screen_get_display_property_iv(state->screen_display,
                SCREEN_PROPERTY_SIZE, actual_size) == 0 &&
            actual_size[0] > 0 && actual_size[1] > 0) {
            state->display_width = actual_size[0];
            state->display_height = actual_size[1];
        }
    }

    state->egl_display = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    if (state->egl_display == EGL_NO_DISPLAY ||
        eglInitialize(state->egl_display, NULL, NULL) != EGL_TRUE ||
        eglBindAPI(EGL_OPENGL_ES_API) != EGL_TRUE ||
        eglChooseConfig(state->egl_display, config_attributes,
            &state->egl_config, 1, &config_count) != EGL_TRUE ||
        config_count != 1) {
        log_egl_error("initialize-display-config");
        return false;
    }
    state->egl_context = eglCreateContext(state->egl_display,
        state->egl_config, EGL_NO_CONTEXT, context_attributes);
    if (state->egl_context == EGL_NO_CONTEXT) {
        log_egl_error("create-context");
        return false;
    }
    state->egl_surface = eglCreateWindowSurface(state->egl_display,
        state->egl_config, (EGLNativeWindowType)state->render_window, NULL);
    if (state->egl_surface == EGL_NO_SURFACE ||
        eglMakeCurrent(state->egl_display, state->egl_surface,
            state->egl_surface, state->egl_context) != EGL_TRUE) {
        log_egl_error("create-or-bind-surface");
        return false;
    }
    (void)eglSwapInterval(state->egl_display, 1);

    state->create_image = (E22CreateImageProc)eglGetProcAddress(
        "eglCreateImageKHR");
    state->destroy_image = (E22DestroyImageProc)eglGetProcAddress(
        "eglDestroyImageKHR");
    state->image_target_texture = (E22ImageTargetTextureProc)eglGetProcAddress(
        "glEGLImageTargetTexture2DOES");
    extensions = (const char *)glGetString(GL_EXTENSIONS);
    state->external_texture_supported = extensions &&
        strstr(extensions, "GL_OES_EGL_image_external");
    log_line("E22_GL_INFO vendor=%s renderer=%s version=%s external=%d "
        "egl_image=%d display=%dx%d",
        glGetString(GL_VENDOR), glGetString(GL_RENDERER),
        glGetString(GL_VERSION), state->external_texture_supported ? 1 : 0,
        state->create_image && state->destroy_image &&
            state->image_target_texture ? 1 : 0,
        state->display_width, state->display_height);

    if (state->external_texture_supported)
        state->external_program = create_program(true);
    state->texture_program = create_program(false);
    glGenTextures(1, &state->texture);
    if ((!state->external_program && !state->texture_program) ||
        !state->texture || !state->create_image || !state->destroy_image ||
        !state->image_target_texture) {
        log_line("E22_GL_ERROR operation=required-capabilities");
        return false;
    }

    glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT);
    (void)eglSwapBuffers(state->egl_display, state->egl_surface);
    return true;
}

static void destroy_renderer(RenderState *state)
{
    if (state->egl_display != EGL_NO_DISPLAY &&
        state->egl_context != EGL_NO_CONTEXT)
        (void)eglMakeCurrent(state->egl_display, state->egl_surface,
            state->egl_surface, state->egl_context);
    if (state->texture)
        glDeleteTextures(1, &state->texture);
    if (state->external_program)
        glDeleteProgram(state->external_program);
    if (state->texture_program)
        glDeleteProgram(state->texture_program);
    if (state->egl_display != EGL_NO_DISPLAY)
        (void)eglMakeCurrent(state->egl_display, EGL_NO_SURFACE,
            EGL_NO_SURFACE, EGL_NO_CONTEXT);
    if (state->egl_surface != EGL_NO_SURFACE)
        (void)eglDestroySurface(state->egl_display, state->egl_surface);
    if (state->egl_context != EGL_NO_CONTEXT)
        (void)eglDestroyContext(state->egl_display, state->egl_context);
    if (state->egl_display != EGL_NO_DISPLAY)
        (void)eglTerminate(state->egl_display);
    (void)eglReleaseThread();
    if (state->render_window)
        (void)screen_destroy_window(state->render_window);
    if (state->screen_context)
        (void)screen_destroy_context(state->screen_context);
    memset(state, 0, sizeof(*state));
}

static void set_aspect_viewport(RenderState *state, int width, int height)
{
    int viewport_width = state->display_width;
    int viewport_height = state->display_height;
    int viewport_x = 0;
    int viewport_y = 0;

    if (width > 0 && height > 0) {
        if ((int64_t)state->display_width * height >
            (int64_t)state->display_height * width) {
            viewport_width = (int)((int64_t)state->display_height * width /
                height);
            viewport_x = (state->display_width - viewport_width) / 2;
        } else {
            viewport_height = (int)((int64_t)state->display_width * height /
                width);
            viewport_y = (state->display_height - viewport_height) / 2;
        }
    }
    glViewport(viewport_x, viewport_y, viewport_width, viewport_height);
}

static bool render_screen_buffer(RenderState *state, screen_buffer_t buffer,
    int width, int height, bool *used_external)
{
    static const GLfloat vertices[] = {
        -1.0f, -1.0f, 0.0f, 1.0f,
         1.0f, -1.0f, 1.0f, 1.0f,
        -1.0f,  1.0f, 0.0f, 0.0f,
         1.0f,  1.0f, 1.0f, 0.0f
    };
    screen_pixmap_t pixmap = NULL;
    EGLImageKHR image = EGL_NO_IMAGE_KHR;
    EGLint image_attributes[] = { EGL_IMAGE_PRESERVED_KHR, EGL_TRUE, EGL_NONE };
    GLenum target = GL_TEXTURE_2D;
    GLuint program = state->texture_program;
    int usage = SCREEN_USAGE_OPENGL_ES2 | SCREEN_USAGE_NATIVE;
    bool success = false;

    *used_external = false;
    if (screen_create_pixmap(&pixmap, state->screen_context) != 0 ||
        screen_set_pixmap_property_iv(pixmap, SCREEN_PROPERTY_USAGE,
            &usage) != 0 ||
        screen_attach_pixmap_buffer(pixmap, buffer) != 0) {
        log_line("E22_SCREEN_ERROR operation=attach-pixmap errno=%d", errno);
        goto cleanup;
    }
    image = state->create_image(state->egl_display, EGL_NO_CONTEXT,
        EGL_NATIVE_PIXMAP_KHR, (EGLClientBuffer)pixmap, image_attributes);
    if (image == EGL_NO_IMAGE_KHR) {
        log_egl_error("create-image-from-screen-buffer");
        goto cleanup;
    }

    if (state->external_program) {
        target = GL_TEXTURE_EXTERNAL_OES;
        program = state->external_program;
        *used_external = true;
    }
    glBindTexture(target, state->texture);
    glTexParameteri(target, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(target, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(target, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(target, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    state->image_target_texture(target, (GLeglImageOES)image);
    if (glGetError() != GL_NO_ERROR) {
        log_line("E22_GL_ERROR operation=image-target target=0x%04x",
            (unsigned)target);
        goto cleanup;
    }

    glViewport(0, 0, state->display_width, state->display_height);
    glClear(GL_COLOR_BUFFER_BIT);
    set_aspect_viewport(state, width, height);
    glUseProgram(program);
    glActiveTexture(GL_TEXTURE0);
    glUniform1i(glGetUniformLocation(program, "u_texture"), 0);
    glEnableVertexAttribArray(0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE,
        4 * (GLsizei)sizeof(GLfloat), vertices);
    glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE,
        4 * (GLsizei)sizeof(GLfloat), vertices + 2);
    glDrawArrays(GL_TRIANGLE_STRIP, 0, 4);
    glDisableVertexAttribArray(0);
    glDisableVertexAttribArray(1);
    if (glGetError() != GL_NO_ERROR) {
        log_line("E22_GL_ERROR operation=draw-frame");
        goto cleanup;
    }
    if (eglSwapBuffers(state->egl_display, state->egl_surface) != EGL_TRUE) {
        log_egl_error("swap-frame");
        goto cleanup;
    }

    /* The probe favors an explicit ownership proof over throughput tricks.
     * Done() is called only after the GPU has completed sampling this buffer. */
    glFinish();
    if (glGetError() != GL_NO_ERROR) {
        log_line("E22_GL_ERROR operation=finish-frame");
        goto cleanup;
    }
    success = true;

cleanup:
    glBindTexture(target, 0);
    if (image != EGL_NO_IMAGE_KHR)
        (void)state->destroy_image(state->egl_display, image);
    if (pixmap)
        (void)screen_destroy_pixmap(pixmap);
    return success;
}

static bool create_decoder_window(RenderState *state,
    screen_window_t *decoder_window)
{
    int usage = SCREEN_USAGE_VIDEO | SCREEN_USAGE_NATIVE |
        SCREEN_USAGE_OPENGL_ES2;
    int format = SCREEN_FORMAT_NV12;
    int size[2] = { E22_DISPLAY_WIDTH, E22_DISPLAY_HEIGHT };
    int visible = 0;
    int zorder = -10;

    if (screen_create_window_type(decoder_window, state->screen_context,
            SCREEN_CHILD_WINDOW) != 0 ||
        screen_join_window_group(*decoder_window, state->window_group) != 0 ||
        screen_set_window_property_iv(*decoder_window,
            SCREEN_PROPERTY_USAGE, &usage) != 0 ||
        screen_set_window_property_iv(*decoder_window,
            SCREEN_PROPERTY_FORMAT, &format) != 0 ||
        screen_set_window_property_iv(*decoder_window,
            SCREEN_PROPERTY_BUFFER_SIZE, size) != 0 ||
        screen_set_window_property_iv(*decoder_window,
            SCREEN_PROPERTY_VISIBLE, &visible) != 0 ||
        screen_set_window_property_iv(*decoder_window,
            SCREEN_PROPERTY_ZORDER, &zorder) != 0) {
        log_line("E22_SCREEN_ERROR operation=create-decoder-window errno=%d",
            errno);
        return false;
    }
    return true;
}

static bool make_fixture_uri(const char *file_name, char *uri,
    size_t uri_capacity)
{
    static const char data_suffix[] = "/data";
    const char *home = getenv("HOME");
    const char *package_start = NULL;
    const char *package_end = NULL;
    char fixture_path[1280];
    char working_directory[1024];
    int length;

    /* Navigator starts a native BB10 app in its writable appdata directory,
     * while immutable BAR assets live under /apps/<dname>/native.  Resolve
     * the installed package name from HOME before considering a development
     * cwd fallback. */
    if (home) {
        size_t home_length = strlen(home);
        size_t suffix_length = sizeof(data_suffix) - 1;

        if (home_length > suffix_length &&
            strcmp(home + home_length - suffix_length, data_suffix) == 0) {
            package_end = home + home_length - suffix_length;
            package_start = package_end;
            while (package_start > home && package_start[-1] != '/')
                --package_start;
        }
    }
    if (package_start && package_end > package_start) {
        length = snprintf(fixture_path, sizeof(fixture_path),
            "/apps/%.*s/native/fixtures/%s",
            (int)(package_end - package_start), package_start, file_name);
        if (length >= 0 && (size_t)length < sizeof(fixture_path)) {
            if (access(fixture_path, R_OK) == 0) {
                length = snprintf(uri, uri_capacity, "file://%s",
                    fixture_path);
                if (length >= 0 && (size_t)length < uri_capacity) {
                    log_line("E22_FIXTURE_PATH source=installed-native "
                        "path=%s", fixture_path);
                    return true;
                }
                log_line("E22_IO_ERROR operation=installed-fixture-uri "
                    "reason=too-long");
            } else {
                log_line("E22_IO_ERROR operation=installed-fixture-access "
                    "path=%s errno=%d", fixture_path, errno);
            }
        } else {
            log_line("E22_IO_ERROR operation=installed-fixture-path "
                "reason=too-long");
        }
    }

    if (!getcwd(working_directory, sizeof(working_directory))) {
        log_line("E22_IO_ERROR operation=getcwd errno=%d", errno);
        return false;
    }
    length = snprintf(fixture_path, sizeof(fixture_path), "%s/fixtures/%s",
        working_directory, file_name);
    if (length < 0 || (size_t)length >= sizeof(fixture_path) ||
        access(fixture_path, R_OK) != 0) {
        log_line("E22_IO_ERROR operation=cwd-fixture-access path=%s errno=%d",
            fixture_path, errno);
        return false;
    }
    length = snprintf(uri, uri_capacity, "file://%s", fixture_path);
    if (length < 0 || (size_t)length >= uri_capacity) {
        log_line("E22_IO_ERROR operation=fixture-uri reason=too-long");
        return false;
    }
    log_line("E22_FIXTURE_PATH source=cwd path=%s", fixture_path);
    return true;
}

static bool run_fixture(RenderState *state, XAEngineItf engine,
    XAObjectItf output_mix, const Fixture *fixture, bool buffer_source)
{
    XAObjectItf player_object = NULL;
    XAPlayItf play = NULL;
    XASeekItf seek = NULL;
    XAVolumeItf volume = NULL;
    XAQNXBufferQueueSinkItf queue = NULL;
    XAAndroidBufferQueueItf input_queue = NULL;
    screen_window_t decoder_window = NULL;
    XADataLocator_URI uri_locator;
    XADataLocator_AndroidBufferQueue input_locator;
    XADataFormat_MIME mime_format;
    XADataFormat_MIME input_mime_format;
    XADataSource data_source;
    XADataLocator_OutputMix audio_locator;
    XADataSink audio_sink;
    XADataLocator_QNXScreenBufferQueue video_locator;
    XADataSink video_sink;
    XAInterfaceID interfaces[5];
    XAboolean required[5] = {
        XA_BOOLEAN_TRUE, XA_BOOLEAN_TRUE, XA_BOOLEAN_FALSE,
        XA_BOOLEAN_FALSE, XA_BOOLEAN_TRUE
    };
    XAAndroidBufferItem eos_item;
    PlaybackSignals signals;
    char uri[1400];
    unsigned char *input_bytes = NULL;
    size_t input_size = 0;
    int64_t frame_times[E22_MAX_FRAMES];
    int frame_count = 0;
    int import_failures = 0;
    int invalid_buffers = 0;
    int first_width = 0;
    int first_height = 0;
    int first_format = 0;
    int logical_width = 0;
    int logical_height = 0;
    unsigned logical_fps = 0;
    int external_frames = 0;
    int drained_after_expected_frames = 0;
    int64_t start_ns = 0;
    int64_t end_ns = 0;
    int64_t hard_deadline_ns = 0;
    struct rusage usage_start;
    struct rusage usage_end;
    bool passed = false;
    XAresult seek_interface_result = XA_RESULT_FEATURE_UNSUPPORTED;
    XAresult volume_interface_result = XA_RESULT_FEATURE_UNSUPPORTED;

    memset(&signals, 0, sizeof(signals));
    memset(frame_times, 0, sizeof(frame_times));
    memset(&usage_start, 0, sizeof(usage_start));
    memset(&usage_end, 0, sizeof(usage_end));

    if (!make_fixture_uri(fixture->file_name, uri, sizeof(uri)) ||
        !create_decoder_window(state, &decoder_window))
        goto cleanup;

    mime_format.formatType = XA_DATAFORMAT_MIME;
    mime_format.pMimeType = (const XAchar *)"video/mp4";
    mime_format.containerType = XA_CONTAINERTYPE_MP4;
    if (buffer_source) {
        FILE *input_file;
        long file_size;

        if (strncmp(uri, "file://", 7) != 0) {
            log_line("E22_IO_ERROR operation=buffer-source-uri uri=%s", uri);
            goto cleanup;
        }
        input_file = fopen(uri + 7, "rb");
        if (!input_file || fseek(input_file, 0, SEEK_END) != 0 ||
                (file_size = ftell(input_file)) <= 0 ||
                file_size > 64 * 1024 * 1024L ||
                fseek(input_file, 0, SEEK_SET) != 0) {
            log_line("E22_IO_ERROR operation=buffer-source-open path=%s errno=%d",
                uri + 7, errno);
            if (input_file)
                fclose(input_file);
            goto cleanup;
        }
        input_size = (size_t)file_size;
        input_bytes = malloc(input_size);
        if (!input_bytes ||
                fread(input_bytes, 1, input_size, input_file) != input_size) {
            log_line("E22_IO_ERROR operation=buffer-source-read path=%s bytes=%u errno=%d",
                uri + 7, (unsigned)input_size, errno);
            fclose(input_file);
            goto cleanup;
        }
        fclose(input_file);
        input_locator.locatorType = XA_DATALOCATOR_ANDROIDBUFFERQUEUE;
        input_locator.numBuffers = 2;
        input_mime_format.formatType = XA_DATAFORMAT_MIME;
        input_mime_format.pMimeType = (const XAchar *)"video/mp2t";
        input_mime_format.containerType = XA_CONTAINERTYPE_MPEG_TS;
        data_source.pLocator = &input_locator;
        data_source.pFormat = &input_mime_format;
    } else {
        uri_locator.locatorType = XA_DATALOCATOR_URI;
        uri_locator.pURI = (const XAchar *)uri;
        data_source.pLocator = &uri_locator;
        data_source.pFormat = &mime_format;
    }
    video_locator.locatorType = XAQ_DATALOCATOR_SCREENBUFFERQUEUE;
    video_locator.hWindowContext = (XANativeHandle)state->screen_context;
    video_locator.hWindow = (XANativeHandle)decoder_window;
    video_sink.pLocator = &video_locator;
    video_sink.pFormat = NULL;
    audio_locator.locatorType = XA_DATALOCATOR_OUTPUTMIX;
    audio_locator.outputMix = output_mix;
    audio_sink.pLocator = &audio_locator;
    audio_sink.pFormat = NULL;
    interfaces[0] = XA_IID_PLAY;
    interfaces[1] = XA_IID_QNXVIDEOBUFFERQUEUESINK;
    interfaces[2] = XA_IID_SEEK;
    interfaces[3] = XA_IID_VOLUME;
    /* The generic queue accepts encoded audio/video packets.  The VIDEO
     * queue source is for already-decoded Screen/Camera video buffers. */
    interfaces[4] = XA_IID_ANDROIDBUFFERQUEUESOURCE;

    log_line("E22_FIXTURE_BEGIN file=%s expected=%dx%d@%d source=%s uri=%s",
        fixture->file_name, fixture->expected_width,
        fixture->expected_height, fixture->expected_fps,
        buffer_source ? "qnx-buffer-queue" : "uri", uri);
    if (!xa_ok((*engine)->CreateMediaPlayer(engine, &player_object,
            &data_source, NULL, &audio_sink, &video_sink, NULL, NULL,
            buffer_source ? 5 : 4, interfaces, required),
            "create-media-player"))
        goto cleanup;
    log_line("E22_PLAYER_CREATED file=%s source=%s",
        fixture->file_name, buffer_source ? "buffer-queue" : "uri");

    if (buffer_source) {
        XAresult interface_result;

        memset(&eos_item, 0, sizeof(eos_item));
        eos_item.itemKey = XA_ANDROID_ITEMKEY_EOS;
        interface_result = (*player_object)->GetInterface(player_object,
            XA_IID_ANDROIDBUFFERQUEUESOURCE, &input_queue);
        log_line("E22_INPUT_INTERFACE file=%s phase=pre-realize result=0x%08x available=%d",
            fixture->file_name, (unsigned)interface_result,
            interface_result == XA_RESULT_SUCCESS ? 1 : 0);
        if (!xa_ok(interface_result, "get-video-input-buffer-queue") ||
            !xa_ok((*input_queue)->Enqueue(input_queue, input_bytes,
                input_bytes, (XAuint32)input_size, NULL, 0),
                "enqueue-video-input-pre-realize") ||
            !xa_ok((*input_queue)->Enqueue(input_queue, NULL, NULL, 0,
                &eos_item, sizeof(eos_item)),
                "enqueue-video-eos-pre-realize"))
            goto cleanup;
        log_line("E22_INPUT_QUEUE file=%s bytes=%u buffers=2 format=mpeg2ts-avc phase=pre-realize",
            fixture->file_name, (unsigned)input_size);

        /* This BB10 implementation exposes the encoded source queue before
         * Realize but returns FEATURE_UNSUPPORTED for asynchronous Realize.
         * Prequeue the complete bounded fixture, then use synchronous
         * Realize.  SIGALRM exits this disposable probe if the vendor stack
         * ever blocks despite having input, so it cannot remain hot in the
         * background again. */
        log_line("E22_REALIZE_SYNC file=%s status=starting watchdog_s=12 input=prequeued",
            fixture->file_name);
        alarm(12);
        interface_result = (*player_object)->Realize(player_object,
            XA_BOOLEAN_FALSE);
        alarm(0);
        if (!xa_ok(interface_result, "realize-media-player-prequeued"))
            goto cleanup;
        log_line("E22_REALIZE_COMPLETE file=%s mode=sync-prequeued",
            fixture->file_name);
    } else if (!xa_ok((*player_object)->Realize(player_object,
            XA_BOOLEAN_FALSE), "realize-media-player")) {
        goto cleanup;
    }

    if (!xa_ok((*player_object)->GetInterface(player_object, XA_IID_PLAY,
            &play), "get-play-interface") ||
        !xa_ok((*player_object)->GetInterface(player_object,
            XA_IID_QNXVIDEOBUFFERQUEUESINK, &queue),
            "get-video-buffer-queue") ||
        !xa_ok((*play)->RegisterCallback(play, play_callback, &signals),
            "register-play-callback") ||
        !xa_ok((*play)->SetCallbackEventsMask(play,
            XA_PLAYEVENT_HEADATEND | XA_PLAYEVENT_HEADSTALLED),
            "set-play-callback-mask"))
        goto cleanup;
    seek_interface_result = (*player_object)->GetInterface(player_object,
        XA_IID_SEEK, &seek);
    volume_interface_result = (*player_object)->GetInterface(player_object,
        XA_IID_VOLUME, &volume);
    log_line("E22_PLAYER_INTERFACES file=%s seek_result=0x%08x seek=%d "
        "volume_result=0x%08x volume=%d audio_track=%d output_mix=%d",
        fixture->file_name, (unsigned)seek_interface_result,
        seek_interface_result == XA_RESULT_SUCCESS ? 1 : 0,
        (unsigned)volume_interface_result,
        volume_interface_result == XA_RESULT_SUCCESS ? 1 : 0,
        fixture->has_audio ? 1 : 0, output_mix ? 1 : 0);
    if (volume) {
        XAmillibel maximum_volume = 0;

        (void)(*volume)->GetMaxVolumeLevel(volume, &maximum_volume);
        (void)(*volume)->SetMute(volume, XA_BOOLEAN_TRUE);
        log_line("E22_VOLUME file=%s muted=1 maximum_millibel=%d",
            fixture->file_name, (int)maximum_volume);
    }
    (void)getrusage(RUSAGE_SELF, &usage_start);
    start_ns = monotonic_ns();
    hard_deadline_ns = start_ns + 30000000000LL;
    if (!xa_ok((*play)->SetPlayState(play, XA_PLAYSTATE_PLAYING),
            "set-playing"))
        goto cleanup;

    while (!g_stop_requested && monotonic_ns() < hard_deadline_ns) {
        errno = 0;
        XAQNXBufferItem *item = (*queue)->Get(queue);
        screen_buffer_t buffer;
        int buffer_size[2] = { 0, 0 };
        int buffer_format = 0;
        bool used_external = false;
        bool rendered;

        if (!item) {
            if (signals.reached_end)
                break;
            usleep(1000);
            continue;
        }
        buffer = (screen_buffer_t)item->pBufferData;
        /*
         * QNX's Screen buffer queue returns an item with a null buffer after
         * the final decoded frame on this device.  It does not set errno and
         * the play callback does not necessarily report HEADATEND first.
         * Accept the empty item only after the fixture's exact expected frame
         * count; the same item before then remains a hard failure.
         */
        if (!buffer && frame_count >= fixture->expected_frames) {
            drained_after_expected_frames = 1;
            log_line("E22_DRAIN file=%s frames=%d condition=expected-frames-empty-item",
                fixture->file_name, frame_count);
            if (!xa_ok((*queue)->Done(queue, item),
                    "return-video-drain-item")) {
                drained_after_expected_frames = 0;
                ++invalid_buffers;
            }
            break;
        }
        if (!buffer || screen_get_buffer_property_iv(buffer,
                SCREEN_PROPERTY_BUFFER_SIZE, buffer_size) != 0 ||
            screen_get_buffer_property_iv(buffer,
                SCREEN_PROPERTY_FORMAT, &buffer_format) != 0) {
            ++invalid_buffers;
            log_line("E22_BUFFER_ERROR file=%s frame=%d pointer=%p errno=%d",
                fixture->file_name, frame_count, item->pBufferData, errno);
            (void)(*queue)->Done(queue, item);
            break;
        }
        if (frame_count == 0) {
            XADataFormat_QNXEncoded output_format;

            first_width = buffer_size[0];
            first_height = buffer_size[1];
            first_format = buffer_format;
            memset(&output_format, 0, sizeof(output_format));
            if ((*queue)->GetFormat(queue, &output_format) ==
                    XA_RESULT_SUCCESS) {
                logical_width = (int)output_format.video_info.width;
                logical_height = (int)output_format.video_info.height;
                logical_fps = (unsigned)output_format.video_info.frameRate;
            }
            if (logical_width <= 0 || logical_height <= 0) {
                logical_width = fixture->expected_width;
                logical_height = fixture->expected_height;
            }
            log_line("E22_FIRST_BUFFER file=%s buffer=%dx%d logical=%dx%d "
                "reported_fps=%u format=%d data_size=%u data_used=%u "
                "context=%p data=%p",
                fixture->file_name, first_width, first_height,
                logical_width, logical_height, logical_fps, first_format,
                (unsigned)item->dataSize, (unsigned)item->dataUsed,
                item->pBufferContext, item->pBufferData);
        }
        log_buffer_metadata(fixture, frame_count, item);
        rendered = render_screen_buffer(state, buffer, logical_width,
            logical_height, &used_external);
        if (!rendered)
            ++import_failures;
        else if (used_external)
            ++external_frames;
        if (!xa_ok((*queue)->Done(queue, item), "return-video-buffer"))
            break;
        if (!rendered)
            break;

        if (frame_count < E22_MAX_FRAMES)
            frame_times[frame_count] = monotonic_ns();
        ++frame_count;
        if (frame_count % 60 == 0) {
            double elapsed = (double)(monotonic_ns() - start_ns) / 1e9;
            log_line("E22_PROGRESS file=%s frames=%d elapsed_s=%.3f fps=%.3f",
                fixture->file_name, frame_count, elapsed,
                elapsed > 0.0 ? frame_count / elapsed : 0.0);
        }
        if (signals.reached_end && frame_count >= fixture->expected_frames - 2)
            break;
    }
    end_ns = monotonic_ns();
    (void)getrusage(RUSAGE_SELF, &usage_end);

    if (play)
        (void)(*play)->SetPlayState(play, XA_PLAYSTATE_STOPPED);
    {
        XAmillisecond position = XA_TIME_UNKNOWN;
        XAmillisecond duration = XA_TIME_UNKNOWN;
        double wall_seconds = (double)(end_ns - start_ns) / 1e9;
        double cpu_seconds =
            timeval_seconds(&usage_end.ru_utime) +
            timeval_seconds(&usage_end.ru_stime) -
            timeval_seconds(&usage_start.ru_utime) -
            timeval_seconds(&usage_start.ru_stime);
        double render_fps = wall_seconds > 0.0 ? frame_count / wall_seconds : 0.0;
        double span_fps = 0.0;
        int stored_frames = frame_count < E22_MAX_FRAMES ? frame_count : E22_MAX_FRAMES;

        if (stored_frames > 1 && frame_times[stored_frames - 1] > frame_times[0])
            span_fps = (double)(stored_frames - 1) * 1e9 /
                (double)(frame_times[stored_frames - 1] - frame_times[0]);
        if (play) {
            (void)(*play)->GetPosition(play, &position);
            (void)(*play)->GetDuration(play, &duration);
        }
        passed = frame_count >= fixture->expected_frames * 9 / 10 &&
            import_failures == 0 && invalid_buffers == 0 &&
            logical_width == fixture->expected_width &&
            logical_height == fixture->expected_height &&
            (fixture->expected_fps < 60 || span_fps >= 55.0);
        log_line("E22_FIXTURE_RESULT file=%s status=%s frames=%d "
            "expected_frames=%d wall_s=%.3f render_fps=%.3f span_fps=%.3f "
            "cpu_s=%.3f cpu_pct=%.1f logical=%dx%d buffer=%dx%d "
            "reported_fps=%u format=%d "
            "external_frames=%d import_failures=%d invalid_buffers=%d "
            "stalled=%d ended=%d drained=%d position_ms=%u duration_ms=%u "
            "seek=%d volume=%d audio_track=%d",
            fixture->file_name, passed ? "pass" : "fail", frame_count,
            fixture->expected_frames, wall_seconds, render_fps, span_fps,
            cpu_seconds, wall_seconds > 0.0 ? cpu_seconds * 100.0 / wall_seconds : 0.0,
            logical_width, logical_height, first_width, first_height,
            logical_fps, first_format, external_frames,
            import_failures, invalid_buffers, signals.stalled ? 1 : 0,
            signals.reached_end ? 1 : 0, drained_after_expected_frames,
            (unsigned)position, (unsigned)duration,
            seek_interface_result == XA_RESULT_SUCCESS ? 1 : 0,
            volume_interface_result == XA_RESULT_SUCCESS ? 1 : 0,
            fixture->has_audio ? 1 : 0);
    }

cleanup:
    alarm(0);
    if (play)
        (void)(*play)->SetPlayState(play, XA_PLAYSTATE_STOPPED);
    if (player_object)
        (*player_object)->Destroy(player_object);
    if (decoder_window)
        (void)screen_destroy_window(decoder_window);
    free(input_bytes);
    return passed;
}

static bool create_engine(XAObjectItf *engine_object, XAEngineItf *engine)
{
    if (!xa_ok(xaCreateEngine(engine_object, 0, NULL, 0, NULL, NULL),
            "create-engine") ||
        !xa_ok((**engine_object)->Realize(*engine_object, XA_BOOLEAN_FALSE),
            "realize-engine") ||
        !xa_ok((**engine_object)->GetInterface(*engine_object, XA_IID_ENGINE,
            engine), "get-engine-interface"))
        return false;
    return true;
}

static bool create_output_mix(XAEngineItf engine, XAObjectItf *output_mix,
    XAVolumeItf *output_volume)
{
    XAInterfaceID interface_id = XA_IID_VOLUME;
    XAboolean required = XA_BOOLEAN_FALSE;
    XAresult volume_result;

    if (!xa_ok((*engine)->CreateOutputMix(engine, output_mix, 1,
            &interface_id, &required),
            "create-output-mix") ||
        !xa_ok((**output_mix)->Realize(*output_mix, XA_BOOLEAN_FALSE),
            "realize-output-mix"))
        return false;
    volume_result = (**output_mix)->GetInterface(*output_mix, XA_IID_VOLUME,
        output_volume);
    if (volume_result == XA_RESULT_SUCCESS && *output_volume)
        (void)(**output_volume)->SetMute(*output_volume, XA_BOOLEAN_TRUE);
    log_line("E22_OUTPUT_MIX status=ready volume_result=0x%08x volume=%d",
        (unsigned)volume_result,
        volume_result == XA_RESULT_SUCCESS ? 1 : 0);
    return true;
}

static void initialize_log(void)
{
    static const char debug_log[] =
        "/accounts/1000/shared/misc/BB10Browser44/e22-openmax-egl-debug.log";
    static const char release_log[] =
        "/accounts/1000/shared/misc/BB10Browser44/e22-openmax-egl-release.log";
    const char *path = strcmp(E22_BUILD_FLAVOR, "Debug") == 0 ?
        debug_log : release_log;
    FILE *log = freopen(path, "w", stdout);

    if (log)
        (void)dup2(fileno(stdout), fileno(stderr));
    setvbuf(stdout, NULL, _IOLBF, 0);
}

int main(void)
{
    static const Fixture fixtures[] = {
        { "square-720x720-60.mp4", 720, 720, 60, 360, false },
        { "landscape-720x404-60.mp4", 720, 404, 60, 360, false },
        { "portrait-404x720-60.mp4", 404, 720, 60, 360, false },
        { "square-720x720-30.mp4", 720, 720, 30, 180, false },
        { "webkit-test-av-320x240-30.mp4", 320, 240, 30, 182, true }
    };
    static const Fixture buffer_fixture = {
        "square-720x720-60.ts", 720, 720, 60, 360, false
    };
    RenderState renderer = { 0 };
    XAObjectItf engine_object = NULL;
    XAEngineItf engine = NULL;
    XAObjectItf output_mix = NULL;
    XAVolumeItf output_volume = NULL;
    size_t index;
    int passed = 0;
    int bps_ready = 0;
    int run_known_unsupported_buffer_source = 0;
    unsigned expected_total =
        (unsigned)(sizeof(fixtures) / sizeof(fixtures[0]));

    initialize_log();
    signal(SIGINT, handle_signal);
    signal(SIGTERM, handle_signal);
    signal(SIGALRM, handle_realize_alarm);
    log_line("E22_PROBE_BEGIN flavor=%s pid=%ld target_max=720x720 "
        "target_fps=60 ownership=gpu-finish-before-done audio=output-mix",
        E22_BUILD_FLAVOR, (long)getpid());

    if (bps_initialize() != BPS_SUCCESS) {
        log_line("E22_BPS_ERROR operation=initialize");
        goto cleanup;
    }
    bps_ready = 1;
    (void)navigator_request_events(0);
    if (!initialize_renderer(&renderer) ||
        !create_engine(&engine_object, &engine) ||
        !create_output_mix(engine, &output_mix, &output_volume))
        goto cleanup;

    for (index = 0; index < sizeof(fixtures) / sizeof(fixtures[0]); ++index) {
        if (g_stop_requested)
            break;
        if (run_fixture(&renderer, engine, output_mix, &fixtures[index],
                false))
            ++passed;
        else
            log_line("E22_FIXTURE_ABORT index=%u", (unsigned)index);
    }
    run_known_unsupported_buffer_source =
        getenv("E22_RUN_KNOWN_UNSUPPORTED_BUFFER_SOURCE") &&
        !strcmp(getenv("E22_RUN_KNOWN_UNSUPPORTED_BUFFER_SOURCE"), "1");
    if (!g_stop_requested && run_known_unsupported_buffer_source) {
        ++expected_total;
        if (run_fixture(&renderer, engine, output_mix, &buffer_fixture, true))
            ++passed;
        else
            log_line("E22_FIXTURE_ABORT index=%u source=qnx-buffer-queue",
                (unsigned)(sizeof(fixtures) / sizeof(fixtures[0])));
    } else
        log_line("E22_BUFFER_SOURCE status=skipped reason=feature-unsupported-known");

cleanup:
    if (output_mix)
        (*output_mix)->Destroy(output_mix);
    if (engine_object)
        (*engine_object)->Destroy(engine_object);
    destroy_renderer(&renderer);
    if (bps_ready) {
        (void)navigator_stop_events(0);
        bps_shutdown();
    }
    log_line("E22_PROBE_RESULT status=%s passed=%d total=%u stop=%d",
        passed == (int)expected_total ? "pass" : "fail",
        passed, expected_total,
        g_stop_requested ? 1 : 0);
    return passed == (int)expected_total ?
        EXIT_SUCCESS : EXIT_FAILURE;
}
