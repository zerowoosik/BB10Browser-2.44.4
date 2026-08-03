#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
/* QNX: <sys/resource.h> uses struct timeval but does not pull it in itself. */
#include <sys/time.h>
#include <sys/resource.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

static const char *base_name(const char *path)
{
    const char *slash = strrchr(path, '/');
    return slash ? slash + 1 : path;
}

static int copy_directory(char *dst, size_t dst_size, const char *path)
{
    const char *slash = strrchr(path, '/');
    size_t length;

    if (!slash) {
        if (dst_size < 2u)
            return -1;
        dst[0] = '.';
        dst[1] = '\0';
        return 0;
    }
    length = slash == path ? 1u : (size_t)(slash - path);
    if (length >= dst_size)
        return -1;
    memcpy(dst, path, length);
    dst[length] = '\0';
    return 0;
}

static void copy_span(char *dst, size_t dst_size, const char *src, size_t len)
{
    if (len >= dst_size)
        len = dst_size - 1u;
    memcpy(dst, src, len);
    dst[len] = '\0';
}

static void set_env_value(const char *name, const char *value)
{
    if (setenv(name, value, 1) != 0)
        fprintf(stderr, "wpe-wrapper: setenv %s failed: %s\n", name, strerror(errno));
}

static int format_buffer(char *dst, size_t dst_size, const char *format, ...)
{
    va_list args;
    int written;

    if (!dst || dst_size == 0 || !format)
        return -1;
    va_start(args, format);
    written = vsnprintf(dst, dst_size, format, args);
    va_end(args);
    if (written < 0 || (size_t)written >= dst_size) {
        dst[0] = '\0';
        return -1;
    }
    return 0;
}

/* b67: default only - do NOT override what the app configured. The old
 * unconditional JSC_useJIT=false here silently defeated every JIT setting
 * since b56 (the web process ran pure interpreter while the app logged
 * baseline=1). Safe default stays false when nothing is inherited. */
static void set_env_default(const char *name, const char *value)
{
    if (setenv(name, value, 0) != 0)
        fprintf(stderr, "wpe-wrapper: setenv %s failed: %s\n", name, strerror(errno));
}

static int diagnostic_trace_enabled(void)
{
    const char *value = getenv("BB10_WPE_DIAGNOSTIC_TRACE");
    return value && value[0] == '1';
}

static void mkdir_if_needed(const char *path)
{
    if (mkdir(path, 0777) != 0 && errno != EEXIST)
        fprintf(stderr, "wpe-wrapper: mkdir %s failed: %s\n", path, strerror(errno));
}

static int environment_is_enabled(const char *name)
{
    const char *value = getenv(name);
    return value && value[0] == '1';
}

static int environment_is_true(const char *name)
{
    const char *value = getenv(name);
    return value && (!strcmp(value, "true") || !strcmp(value, "1") ||
            !strcmp(value, "on"));
}

/*
 * E1 allocator routing is private to the real WebProcess executable. The app
 * publishes only a wrapper policy; neither the UI process nor NetworkProcess
 * ever receives the engine's BB10_WPE_PROCESS_ALLOCATOR selector. LD_PRELOAD
 * is explicitly cleared because allocator interposition is outside this
 * validated FastMalloc-only contract.
 */
static void configure_process_private_environment(const char *base)
{
#if defined(BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY) \
        && BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY == 1
    /*
     * E2/E3 train and use only the system allocator. Keep the variable names
     * solely so stale inherited policy can be removed before exec; never
     * translate a public proxy into a private child selector.
     */
    unsetenv("LD_PRELOAD");
    unsetenv("BB10_WPE_PROCESS_ALLOCATOR");
    unsetenv("BB10_WPE_MIMALLOC_COLLECT");
    unsetenv("BB10_WPE_WEBPROCESS_ALLOCATOR");
    unsetenv("BB10_WPE_WEBPROCESS_MIMALLOC_COLLECT");
    if (diagnostic_trace_enabled())
        fprintf(stderr,
            "wpe-wrapper: BB10_WPE_PGO_ALLOCATOR_CLEAR_ONLY_V1 base=%s\n",
            base);
#else
    const char *allocator = getenv("BB10_WPE_WEBPROCESS_ALLOCATOR");
    const char *collect = getenv("BB10_WPE_WEBPROCESS_MIMALLOC_COLLECT");
    int is_web_process = strcmp(base, "WPEWebProcess") == 0;
    int use_mimalloc = allocator && !strcmp(allocator, "mimalloc");
    int collect_enabled = collect && collect[0] == '1' && !collect[1];

    unsetenv("LD_PRELOAD");
    unsetenv("BB10_WPE_PROCESS_ALLOCATOR");
    unsetenv("BB10_WPE_MIMALLOC_COLLECT");
    if (is_web_process) {
        if (use_mimalloc)
            set_env_value("BB10_WPE_PROCESS_ALLOCATOR", "mimalloc");
        else
            set_env_value("BB10_WPE_PROCESS_ALLOCATOR", "system");
        set_env_value("BB10_WPE_MIMALLOC_COLLECT",
                collect_enabled ? "1" : "0");
    }
    unsetenv("BB10_WPE_WEBPROCESS_ALLOCATOR");
    unsetenv("BB10_WPE_WEBPROCESS_MIMALLOC_COLLECT");
#endif
}

/* Rooted Release launches inherit /dev/null for stdout/stderr. Redirect only
 * when an explicit RAM-backed trace is requested; phase or slow-script
 * telemetry alone opens only WebProcess stderr. Production-off and
 * NetworkProcess telemetry-only runs retain the zero-I/O /dev/null path. */
static void redirect_child_stdio_if_tracing(const char *base)
{
    const char *log_dir;
    const char *stem;
    char path[1200];
    int fd;
    int general_trace = diagnostic_trace_enabled()
        || environment_is_enabled("BB10_WPE_MEMORY_PRESSURE_TRACE")
        || environment_is_enabled("BB10_WPE_NETWORK_TRACE")
        || environment_is_enabled("BB10_WPE_IPC_TRACE");
    int phase_telemetry = strcmp(base, "WPEWebProcess") == 0
        && environment_is_enabled("BB10_WPE_WEBCORE_PHASE_TELEMETRY");
    int slow_script_telemetry = strcmp(base, "WPEWebProcess") == 0
        && environment_is_enabled("BB10_WPE_SLOW_SCRIPT_TELEMETRY");

    if (!general_trace && !phase_telemetry && !slow_script_telemetry)
        return;
    /*
     * WebCore-only telemetry is deliberately RAM-only even when the general
     * diagnostic destination was configured as flash. This prevents an E1
     * A/B run from turning phase or slow-script samples into persistent I/O.
     */
    log_dir = (phase_telemetry || slow_script_telemetry) && !general_trace
        ? "/dev/shmem"
        : getenv("BB10_WPE_CHILD_LOG_DIR");
    if (!log_dir || !log_dir[0])
        return;
    if (strcmp(base, "WPENetworkProcess") == 0)
        stem = "wpe-child-0-9";
    else if (strcmp(base, "WPEWebProcess") == 0)
        stem = "wpe-child-1-12";
    else
        return;

    mkdir_if_needed(log_dir);
    if (general_trace &&
            format_buffer(path, sizeof(path), "%s/%s.stdout.log",
                log_dir, stem) == 0) {
        fd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0666);
        if (fd >= 0) {
            if (fd != STDOUT_FILENO) {
                dup2(fd, STDOUT_FILENO);
                close(fd);
            }
        }
    }
    if (format_buffer(path, sizeof(path), "%s/%s.stderr.log", log_dir, stem) == 0) {
        fd = open(path, O_WRONLY | O_CREAT | O_APPEND, 0666);
        if (fd >= 0) {
            if (fd != STDERR_FILENO) {
                dup2(fd, STDERR_FILENO);
                close(fd);
            }
        }
    }
}

static void write_fontconfig_file(const char *path, const char *cache_dir)
{
    FILE *file = fopen(path, "w");
    if (!file) {
        fprintf(stderr, "wpe-wrapper: fopen %s failed: %s\n", path, strerror(errno));
        return;
    }

    fprintf(file,
        "<?xml version=\"1.0\"?>\n"
        "<!DOCTYPE fontconfig SYSTEM \"fonts.dtd\">\n"
        "<fontconfig>\n"
        "  <dir>/usr/share/fonts</dir>\n"
        "  <dir>/base/usr/share/fonts</dir>\n"
        "  <dir>/base/usr/fonts</dir>\n"
        "  <dir>/accounts/1000/shared/fonts</dir>\n"
        "  <cachedir>%s</cachedir>\n"
        "</fontconfig>\n",
        cache_dir);
    fclose(file);
}

static int prepend_library_path(const char *native_dir)
{
    char lib_dir[1024];
    const char *old_value = getenv("LD_LIBRARY_PATH");

    if (format_buffer(lib_dir, sizeof(lib_dir), "%s/lib", native_dir) != 0)
        return -1;
    if (old_value && old_value[0]) {
        char joined[2048];
        if (format_buffer(joined, sizeof(joined), "%s:%s", lib_dir, old_value) != 0)
            return -1;
        set_env_value("LD_LIBRARY_PATH", joined);
    } else {
        set_env_value("LD_LIBRARY_PATH", lib_dir);
    }
    return 0;
}

/* Read an env var as a limit in MB, falling back to fallback_mb when unset or
 * malformed. A value of 0 means "disable this limit" and is returned as-is.
 * Values <=0 (other than 0) or >4096 are rejected in favour of the fallback. */
static long limit_mb_from_env(const char *name, long fallback_mb)
{
    const char *value = getenv(name);
    char *end = NULL;
    long parsed;

    if (!value || !value[0])
        return fallback_mb;

    errno = 0;
    parsed = strtol(value, &end, 10);
    if (errno != 0 || end == value || (end && *end != '\0'))
        return fallback_mb;
    if (parsed == 0)
        return 0;
    if (parsed < 0 || parsed > 4096)
        return fallback_mb;
    return parsed;
}

/* Parse a permille (0.1% units, range 1..1000) env override for
 * RLIMIT_FREEMEM. 0 disables; malformed/out-of-range values fall back. */
#if defined(RLIMIT_FREEMEM)
static long limit_permille_from_env(const char *name, long fallback_permille)
{
    const char *value = getenv(name);
    char *end = NULL;
    long parsed;

    if (!value || !value[0])
        return fallback_permille;

    errno = 0;
    parsed = strtol(value, &end, 10);
    if (errno != 0 || end == value || (end && *end != '\0'))
        return fallback_permille;
    if (parsed == 0)
        return 0;
    if (parsed < 0 || parsed > 1000)
        return fallback_permille;
    return parsed;
}
#endif

/* Apply a single RLIMIT_* cap in MB. Normal success/disabled status is quiet;
 * only an actual failure belongs in the always-on child error log. */
static void apply_rlimit(int resource, const char *label, long mb)
{
    struct rlimit rl;
    int rc;

    if (mb <= 0)
        return;

    rl.rlim_cur = (rlim_t)((unsigned long)mb * 1024ul * 1024ul);
    rl.rlim_max = rl.rlim_cur;
    rc = setrlimit(resource, &rl);
    if (rc != 0)
        fprintf(stderr, "wpe-wrapper: rlimit %s=%ldMB failed errno=%d\n",
            label, mb, errno);
}

int main(int argc, char **argv)
{
    static const char suffix[] = "/libexec/wpe-webkit-1.0";
    const char *argv0 = (argc > 0 && argv[0] && argv[0][0]) ? argv[0] : "WPEWebProcess";
    const char *base = base_name(argv0);
    char dir[1024];
    char native_dir[1024];
    char target[1200];
    char icu_data_dir[1200];
    char gio_modules_dir[1200];
    char ca_cert_file[1200];
    char xdg_cache_home[1200];
    char fontconfig_cache_dir[1200];
    char fontconfig_file[1200];
    char dbus_session_address[1200];
    char dbus_system_address[1200];
    const char *home = getenv("HOME");
    char **child_argv;
    int i;

    configure_process_private_environment(base);
    redirect_child_stdio_if_tracing(base);
    if (copy_directory(dir, sizeof(dir), argv0) != 0) {
        fprintf(stderr, "wpe-wrapper: executable directory is too long\n");
        return 127;
    }

    if (strlen(dir) > strlen(suffix) &&
        strcmp(dir + strlen(dir) - strlen(suffix), suffix) == 0) {
        copy_span(native_dir, sizeof(native_dir), dir, strlen(dir) - strlen(suffix));
    } else {
        if (format_buffer(native_dir, sizeof(native_dir), "%s/../..", dir) != 0) {
            fprintf(stderr, "wpe-wrapper: native directory is too long\n");
            return 127;
        }
    }

    if (prepend_library_path(native_dir) != 0) {
        fprintf(stderr, "wpe-wrapper: library path is too long\n");
        return 127;
    }
    set_env_value("WEBKIT_EXEC_PATH", dir);
    set_env_value("WEBKIT_DISABLE_SANDBOX_THIS_IS_DANGEROUS", "1");
    set_env_default("JSC_useJIT", "false");
    set_env_default("JSC_useBaselineJIT", "false");
    set_env_default("JSC_useDFGJIT", "false");
    set_env_default("JSC_useFTLJIT", "false");
    set_env_default("JSC_useOMGJIT", "false");
    set_env_default("JSC_useRegExpJIT", "false");
    set_env_default("JSC_useConcurrentJIT", "false");
    /* QNX ARM32 compiles JSC without ENABLE_JIT. Its Wasm LLInt depends on
     * JIT-gated callee setup and crashes when exposed, so a standalone child
     * must fail closed just like the app. An isolated rebuilt engine may still
     * opt in by supplying JSC_useWebAssembly=true explicitly. */
    set_env_default("JSC_useWebAssembly", "false");
    /* Keep the public alias consistent with the canonical knob. */
    set_env_default("JSC_enableWebAssembly",
            environment_is_true("JSC_useWebAssembly") ? "true" : "false");
    set_env_default("JSC_useWebAssemblyFastMemory", "false");
    set_env_default("JSC_useWasmFaultSignalHandler", "false");
    set_env_default("JSC_useWasmLLInt",
            environment_is_true("JSC_useWebAssembly") ? "true" : "false");
    set_env_default("JSC_useWasmIPInt", "false");
    set_env_default("JSC_useBBQJIT", "false");
    set_env_default("JSC_useOMGJIT", "false");
    set_env_default("JSC_useWebAssemblyOSR", "false");
    set_env_default("JSC_wasmLLIntTiersUpToBBQ", "false");
    set_env_default("JSC_useWasmLLIntPrologueOSR", "false");
    set_env_default("JSC_useWasmLLIntLoopOSR", "false");
    set_env_default("JSC_useWasmLLIntEpilogueOSR", "false");
    set_env_default("JSC_useWasmIPIntPrologueOSR", "false");
    set_env_default("JSC_useWasmIPIntLoopOSR", "false");
    set_env_default("JSC_useWasmIPIntEpilogueOSR", "false");
    set_env_default("JSC_useWebAssemblyThreading", "false");
    set_env_default("JSC_useSharedArrayBuffer", "false");
    set_env_default("JSC_useWebAssemblySIMD", "false");
    set_env_default("JSC_useWebAssemblyRelaxedSIMD", "false");
    set_env_default("JSC_numberOfWasmCompilerThreads", "1");
    set_env_value("LANG", "en_US.UTF-8");
    set_env_value("LC_ALL", "en_US.UTF-8");
    set_env_value("LC_CTYPE", "en_US.UTF-8");
    set_env_value("CHARSET", "UTF-8");
    set_env_value("G_FILENAME_ENCODING", "UTF-8");
    if (format_buffer(icu_data_dir, sizeof(icu_data_dir), "%s/lib", native_dir) != 0 ||
        format_buffer(gio_modules_dir, sizeof(gio_modules_dir),
            "%s/lib/gio/modules", native_dir) != 0 ||
        format_buffer(ca_cert_file, sizeof(ca_cert_file), "%s",
            "/accounts/1000/shared/misc/BB10Browser44/cacert.pem") != 0 ||
        format_buffer(xdg_cache_home, sizeof(xdg_cache_home), "%s/data/cache",
            home && home[0] ? home : native_dir) != 0 ||
        format_buffer(fontconfig_cache_dir, sizeof(fontconfig_cache_dir),
            "%s/fontconfig", xdg_cache_home) != 0 ||
        format_buffer(fontconfig_file, sizeof(fontconfig_file),
            "%s/fonts.conf", xdg_cache_home) != 0) {
        fprintf(stderr, "wpe-wrapper: runtime path is too long\n");
        return 127;
    }
    mkdir_if_needed(xdg_cache_home);
    mkdir_if_needed(fontconfig_cache_dir);
    write_fontconfig_file(fontconfig_file, fontconfig_cache_dir);
    set_env_value("ICU_DATA", icu_data_dir);
    set_env_value("GIO_USE_VFS", "local");
    set_env_value("GIO_USE_TLS", "openssl");
    set_env_value("GIO_EXTRA_MODULES", gio_modules_dir);
    set_env_value("GIO_MODULE_DIR", gio_modules_dir);
    set_env_value("XDG_CACHE_HOME", xdg_cache_home);
    set_env_value("FONTCONFIG_CACHE_PATH", fontconfig_cache_dir);
    set_env_value("FONTCONFIG_FILE", fontconfig_file);
    set_env_value("FC_CACHEDIR", fontconfig_cache_dir);
    set_env_value("SSL_CERT_FILE", ca_cert_file);
    set_env_value("G_TLS_CA_FILE", ca_cert_file);
    set_env_value("GSETTINGS_BACKEND", "memory");
    if (format_buffer(dbus_session_address, sizeof(dbus_session_address),
            "unix:path=%s/data/no-dbus-session",
            home && home[0] ? home : native_dir) != 0 ||
        format_buffer(dbus_system_address, sizeof(dbus_system_address),
            "unix:path=%s/data/no-dbus-system",
            home && home[0] ? home : native_dir) != 0) {
        fprintf(stderr, "wpe-wrapper: D-Bus path is too long\n");
        return 127;
    }
    set_env_value("DBUS_SESSION_BUS_ADDRESS", dbus_session_address);
    set_env_value("DBUS_SYSTEM_BUS_ADDRESS", dbus_system_address);

    if (format_buffer(target, sizeof(target), "%s/%s.bin", dir, base) != 0) {
        fprintf(stderr, "wpe-wrapper: child executable path is too long\n");
        return 127;
    }
    if (diagnostic_trace_enabled())
        fprintf(stderr,
#if defined(BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY) \
        && BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY == 1
        "wpe-wrapper: base=%s target=%s native=%s ld=%s allocator=system-clear-only-v1 icu=%s cache=%s fontconfig_file=%s fontcache=%s jsc_jit=%s jsc_dfg=%s jsc_regexp=%s jsc_concurrent=%s jsc_wasm=%s jsc_wasm_alias=%s jsc_wasm_llint=%s gio_tls=%s gio_modules=%s ssl_cert=%s dbus=%s lang=%s\n",
#else
        "wpe-wrapper: base=%s target=%s native=%s ld=%s allocator=%s mimalloc_collect=%s icu=%s cache=%s fontconfig_file=%s fontcache=%s jsc_jit=%s jsc_dfg=%s jsc_regexp=%s jsc_concurrent=%s jsc_wasm=%s jsc_wasm_alias=%s jsc_wasm_llint=%s gio_tls=%s gio_modules=%s ssl_cert=%s dbus=%s lang=%s\n",
#endif
        base,
        target,
        native_dir,
        getenv("LD_LIBRARY_PATH") ? getenv("LD_LIBRARY_PATH") : "",
#if !defined(BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY) \
        || BB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY != 1
        getenv("BB10_WPE_PROCESS_ALLOCATOR") ?
            getenv("BB10_WPE_PROCESS_ALLOCATOR") : "",
        getenv("BB10_WPE_MIMALLOC_COLLECT") ?
            getenv("BB10_WPE_MIMALLOC_COLLECT") : "",
#endif
        getenv("ICU_DATA") ? getenv("ICU_DATA") : "",
        getenv("XDG_CACHE_HOME") ? getenv("XDG_CACHE_HOME") : "",
        getenv("FONTCONFIG_FILE") ? getenv("FONTCONFIG_FILE") : "",
        getenv("FONTCONFIG_CACHE_PATH") ? getenv("FONTCONFIG_CACHE_PATH") : "",
        getenv("JSC_useJIT") ? getenv("JSC_useJIT") : "",
        getenv("JSC_useDFGJIT") ? getenv("JSC_useDFGJIT") : "",
        getenv("JSC_useRegExpJIT") ? getenv("JSC_useRegExpJIT") : "",
        getenv("JSC_useConcurrentJIT") ? getenv("JSC_useConcurrentJIT") : "",
        getenv("JSC_useWebAssembly") ? getenv("JSC_useWebAssembly") : "",
        getenv("JSC_enableWebAssembly") ? getenv("JSC_enableWebAssembly") : "",
        getenv("JSC_useWasmLLInt") ? getenv("JSC_useWasmLLInt") : "",
        getenv("GIO_USE_TLS") ? getenv("GIO_USE_TLS") : "",
        getenv("GIO_EXTRA_MODULES") ? getenv("GIO_EXTRA_MODULES") : "",
        getenv("SSL_CERT_FILE") ? getenv("SSL_CERT_FILE") : "",
        getenv("DBUS_SESSION_BUS_ADDRESS") ? getenv("DBUS_SESSION_BUS_ADDRESS") : "",
        getenv("LANG") ? getenv("LANG") : "");
    child_argv = calloc((size_t)argc + 1u, sizeof(char *));
    if (!child_argv) {
        fprintf(stderr, "wpe-wrapper: calloc failed\n");
        return 127;
    }

    child_argv[0] = target;
    for (i = 1; i < argc; ++i)
        child_argv[i] = argv[i];

    /* Cap the WebProcess address space/data segment so a runaway JS
     * memory-mapping burst fails with ENOMEM (and the process crashes)
     * long before it takes down the QNX kernel. The NetworkProcess shares
     * this wrapper but must not be capped, so gate on the target basename. */
    if (strcmp(base, "WPEWebProcess") == 0) {
#if defined(RLIMIT_AS)
        apply_rlimit(RLIMIT_AS, "AS",
            limit_mb_from_env("BB10_WPE_RLIMIT_AS_MB", 1024));
#elif defined(RLIMIT_VMEM)
        apply_rlimit(RLIMIT_VMEM, "AS",
            limit_mb_from_env("BB10_WPE_RLIMIT_AS_MB", 1024));
#else
        fprintf(stderr, "wpe-wrapper: rlimit AS unsupported on this platform\n");
#endif
#if defined(RLIMIT_DATA)
        apply_rlimit(RLIMIT_DATA, "DATA",
            limit_mb_from_env("BB10_WPE_RLIMIT_DATA_MB", 640));
#else
        fprintf(stderr, "wpe-wrapper: rlimit DATA unsupported on this platform\n");
#endif
#if defined(RLIMIT_FREEMEM)
        {
            long permille = limit_permille_from_env("BB10_WPE_RLIMIT_FREEMEM_PERMILLE", 350);
            if (permille > 0) {
                struct rlimit lim;
                lim.rlim_cur = (rlim_t)permille;
                lim.rlim_max = (rlim_t)permille;
                int rc = setrlimit(RLIMIT_FREEMEM, &lim);
                if (rc != 0)
                    fprintf(stderr, "wpe-wrapper: rlimit FREEMEM=%ld permille failed errno=%d\n",
                            permille, errno);
            }
        }
#endif
    }

    execv(target, child_argv);
    fprintf(stderr, "wpe-wrapper: execv %s failed: %s\n", target, strerror(errno));
    return 127;
}
