#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <webkit-source-root>" >&2
    exit 64
fi

source_root=$1
file="$source_root/Source/WebCore/platform/graphics/texmap/BitmapTexture.cpp"
expected_input_sha256=6aecedf3a2a7e15916b048b8c6897c97c46b395ebc6445024d0ebfd4d578ca5d
failed_egl_input_sha256=443bfea85e865ff2d182c7e26fc3284b9bb5762ce30f171252852e992d674e61
expected_output_sha256=d57350979cc9664291e791a079b37dafae7e25a2e31df74c9e67e04ee3dc057f
marker=BB10_WPE2444_QNX_DEFERRED_GL_DELETE_E27_R1
complete="$source_root/.bb10-e27-deferred-gl-delete-r1-complete"

test -f "$file"
actual_input_sha256=$(sha256sum "$file" | awk '{print $1}')
if [[ "$actual_input_sha256" == "$expected_output_sha256" ]]; then
    grep -Fq "$marker" "$file"
    grep -Fq 'if (!GLContext::current())' "$file"
    test -s "$complete"
    grep -Fxq status=pass "$complete"
    echo "WPE2444_E27_DEFERRED_GL_DELETE_PATCH_OK=1 output_sha256=$actual_input_sha256 already_applied=1"
    exit 0
fi
case "$actual_input_sha256" in
    "$expected_input_sha256"|"$failed_egl_input_sha256") ;;
    *)
        echo "unexpected BitmapTexture.cpp input hash: $actual_input_sha256" >&2
        exit 65
        ;;
esac

python3 - "$file" "$actual_input_sha256" "$failed_egl_input_sha256" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
input_sha256 = sys.argv[2]
failed_egl_input_sha256 = sys.argv[3]
text = path.read_text()

def replace_once(old: str, new: str) -> None:
    global text
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E27 patch anchor count mismatch ({count}): {old[:80]!r}")
    text = text.replace(old, new, 1)

if input_sha256 == failed_egl_input_sha256:
    replace_once('#include <EGL/egl.h>\n', '')
    replace_once('eglGetCurrentContext() == EGL_NO_CONTEXT', '!GLContext::current()')
    replace_once('eglGetCurrentContext() != EGL_NO_CONTEXT', 'GLContext::current()')
    path.write_text(text)
    raise SystemExit(0)

replace_once(
'''#if OS(QNX)
#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstdlib>
#endif
''',
'''#if OS(QNX)
#include <algorithm>
#include <atomic>
#include <cstdio>
#include <cstdlib>
#include <wtf/Lock.h>
#include <wtf/NeverDestroyed.h>
#include <wtf/Vector.h>
#endif
''')

replace_once(
'''static void bb10AccountTextureStorage(long long& accountedBytes, const IntSize& size, GLenum error)
{
    if (error != GL_NO_ERROR) {
        bb10NoteTextureBudgetFailure(error);
        fprintf(stderr, "[WEBKIT] bb10 gpu texture-allocation-failed size=%dx%d error=0x%x\\n",
            size.width(), size.height(), error);
        fflush(stderr);
        return;
    }

    long long newBytes = 4LL * size.width() * size.height();
    if (!accountedBytes)
        bb10LiveTextureCount.fetch_add(1, std::memory_order_relaxed);
    bb10LiveTextureBytes.fetch_add(newBytes - accountedBytes, std::memory_order_relaxed);
    accountedBytes = newBytes;
}
#endif
''',
'''static void bb10AccountTextureStorage(long long& accountedBytes, const IntSize& size, GLenum error)
{
    if (error != GL_NO_ERROR) {
        bb10NoteTextureBudgetFailure(error);
        fprintf(stderr, "[WEBKIT] bb10 gpu texture-allocation-failed size=%dx%d error=0x%x\\n",
            size.width(), size.height(), error);
        fflush(stderr);
        return;
    }

    long long newBytes = 4LL * size.width() * size.height();
    if (!accountedBytes)
        bb10LiveTextureCount.fetch_add(1, std::memory_order_relaxed);
    bb10LiveTextureBytes.fetch_add(newBytes - accountedBytes, std::memory_order_relaxed);
    accountedBytes = newBytes;
}

// BB10_WPE2444_QNX_DEFERRED_GL_DELETE_E27_R1: a YouTube ad-to-main
// transition can destroy CoordinatedBackingStore tiles after the compositor
// has released its EGL context. Calling epoxy-backed glDelete* in that state
// aborts while resolving GL entry points. Keep the resource IDs and their
// budget accounting alive until the compositor next owns a valid context.
struct BB10DeferredGLResources {
    GLuint texture { 0 };
    GLuint colorRenderbuffer { 0 };
    GLuint framebuffer { 0 };
    GLuint depthRenderbuffer { 0 };
    GLuint stencilRenderbuffer { 0 };
    long long accountedBytes { 0 };
};

static Lock& bb10DeferredGLDeleteLock()
{
    static NeverDestroyed<Lock> lock;
    return lock;
}

static Vector<BB10DeferredGLResources>& bb10DeferredGLDeletes()
{
    static NeverDestroyed<Vector<BB10DeferredGLResources>> resources;
    return resources;
}

static void bb10DeleteGLResources(const BB10DeferredGLResources& resources)
{
    if (resources.texture)
        glDeleteTextures(1, &resources.texture);
    if (resources.colorRenderbuffer)
        glDeleteRenderbuffers(1, &resources.colorRenderbuffer);
    if (resources.framebuffer)
        glDeleteFramebuffers(1, &resources.framebuffer);
    if (resources.depthRenderbuffer)
        glDeleteRenderbuffers(1, &resources.depthRenderbuffer);
    if (resources.stencilRenderbuffer)
        glDeleteRenderbuffers(1, &resources.stencilRenderbuffer);
    if (resources.accountedBytes) {
        bb10LiveTextureCount.fetch_sub(1, std::memory_order_relaxed);
        bb10LiveTextureBytes.fetch_sub(resources.accountedBytes, std::memory_order_relaxed);
    }
}

static void bb10DrainDeferredGLDeletes()
{
    if (!GLContext::current())
        return;

    Vector<BB10DeferredGLResources> pending;
    {
        Locker locker { bb10DeferredGLDeleteLock() };
        if (bb10DeferredGLDeletes().isEmpty())
            return;
        pending.swap(bb10DeferredGLDeletes());
    }

    long long releasedBytes = 0;
    for (const auto& resources : pending) {
        releasedBytes += resources.accountedBytes;
        bb10DeleteGLResources(resources);
    }
    if (bb10TextureTraceEnabled()) {
        fprintf(stderr, "[WEBKIT] bb10 gpu deferred-delete-drain resources=%zu bytes=%lld\\n",
            pending.size(), releasedBytes);
        fflush(stderr);
    }
}

static void bb10DeleteOrDeferGLResources(const BB10DeferredGLResources& resources)
{
    if (GLContext::current()) {
        bb10DrainDeferredGLDeletes();
        bb10DeleteGLResources(resources);
        return;
    }

    size_t pendingCount = 0;
    {
        Locker locker { bb10DeferredGLDeleteLock() };
        bb10DeferredGLDeletes().append(resources);
        pendingCount = bb10DeferredGLDeletes().size();
    }
    if (bb10TextureTraceEnabled()) {
        fprintf(stderr, "[WEBKIT] bb10 gpu deferred-delete-queue pending=%zu bytes=%lld\\n",
            pendingCount, resources.accountedBytes);
        fflush(stderr);
    }
}
#endif
''')

replace_once(
'''{
    glGenTextures(1, &m_id);
''',
'''{
#if OS(QNX)
    bb10DrainDeferredGLDeletes();
#endif
    glGenTextures(1, &m_id);
''')

replace_once(
'''void BitmapTexture::reset(const IntSize& size, OptionSet<Flags> flags)
{
    m_flags = flags;
''',
'''void BitmapTexture::reset(const IntSize& size, OptionSet<Flags> flags)
{
#if OS(QNX)
    bb10DrainDeferredGLDeletes();
#endif
    m_flags = flags;
''')

replace_once(
'''bool BitmapTexture::bindAsSurface()
{
    glBindTexture(GL_TEXTURE_2D, 0);
''',
'''bool BitmapTexture::bindAsSurface()
{
#if OS(QNX)
    bb10DrainDeferredGLDeletes();
#endif
    glBindTexture(GL_TEXTURE_2D, 0);
''')

replace_once(
'''BitmapTexture::~BitmapTexture()
{
    glDeleteTextures(1, &m_id);
#if OS(QNX)
    if (m_bb10AccountedBytes) {
        bb10LiveTextureCount.fetch_sub(1, std::memory_order_relaxed);
        bb10LiveTextureBytes.fetch_sub(m_bb10AccountedBytes, std::memory_order_relaxed);
    }
    if (m_bb10ColorBufferObject)
        glDeleteRenderbuffers(1, &m_bb10ColorBufferObject);
#endif

    if (m_fbo)
        glDeleteFramebuffers(1, &m_fbo);

    if (m_depthBufferObject)
        glDeleteRenderbuffers(1, &m_depthBufferObject);

    if (m_stencilBufferObject)
        glDeleteRenderbuffers(1, &m_stencilBufferObject);
}
''',
'''BitmapTexture::~BitmapTexture()
{
#if OS(QNX)
    bb10DeleteOrDeferGLResources({ m_id, m_bb10ColorBufferObject, m_fbo,
        m_depthBufferObject, m_stencilBufferObject, m_bb10AccountedBytes });
#else
    glDeleteTextures(1, &m_id);
    if (m_fbo)
        glDeleteFramebuffers(1, &m_fbo);
    if (m_depthBufferObject)
        glDeleteRenderbuffers(1, &m_depthBufferObject);
    if (m_stencilBufferObject)
        glDeleteRenderbuffers(1, &m_stencilBufferObject);
#endif
}
''')

path.write_text(text)
PY

grep -Fq "$marker" "$file"
grep -Fq 'if (!GLContext::current())' "$file"
grep -Fq 'bb10DrainDeferredGLDeletes();' "$file"
grep -Fq 'bb10DeleteOrDeferGLResources({ m_id' "$file"

output_sha256=$(sha256sum "$file" | awk '{print $1}')
cat > "$complete" <<EOF
schema=wpe2444-e27-deferred-gl-delete-patch-r1
input_sha256=$actual_input_sha256
base_input_sha256=$expected_input_sha256
output_sha256=$output_sha256
marker=$marker
status=pass
EOF
echo "WPE2444_E27_DEFERRED_GL_DELETE_PATCH_OK=1 output_sha256=$output_sha256"
