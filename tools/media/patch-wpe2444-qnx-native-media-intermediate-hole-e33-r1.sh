#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-native-media-intermediate-hole-e33-r1.sh SOURCE_ROOT}

python3 - "$root" <<'PY'
from __future__ import annotations

import hashlib
import os
import sys
from pathlib import Path

root = Path(sys.argv[1])
paths = {
    "header": root / "Source/WebCore/platform/graphics/texmap/TextureMapper.h",
    "mapper": root / "Source/WebCore/platform/graphics/texmap/TextureMapper.cpp",
    "layer": root / "Source/WebCore/platform/graphics/texmap/TextureMapperLayer.cpp",
    "platform": root / "Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerBuffer.cpp",
}
parent_sha256 = {
    "header": "147d5bfb151ffba2acfa69d68916c33d7c20166e1d20039d4cd9353866da75c5",
    "mapper": "c36bd08de5974f3b5c440f88dd328b0ad3a24190bfeff70c829399f8cc7015c6",
    "layer": "549891f595030902a41aa4c10b442dfac82afa27f577ee642891e8f152eb3390",
    "platform": "1bdb1d013f10a60d5d06b8c528436069cc9ef48157f8a3efd3c1caf132697d2b",
}
complete = root / ".bb10-e33-qnx-native-media-intermediate-hole-r1-complete"
marker = "BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1_PATCH"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E33 intermediate-hole anchor mismatch label={label} count={count}")
    return text.replace(old, new, 1)


def atomic_write(path: Path, text: str) -> None:
    temporary = path.with_name(path.name + ".e33-new")
    temporary.write_text(text, encoding="utf-8", newline="\n")
    os.chmod(temporary, path.stat().st_mode)
    os.replace(temporary, path)


for name, path in paths.items():
    if not path.is_file():
        raise SystemExit(f"missing E33 source: {path}")

already_applied = all(marker in path.read_text(encoding="utf-8") for path in paths.values())
if already_applied:
    for name, path in paths.items():
        if path.read_text(encoding="utf-8").count(marker) != 1:
            raise SystemExit(f"E33 marker is incomplete or duplicated in {name}")
else:
    partial = [name for name, path in paths.items() if marker in path.read_text(encoding="utf-8")]
    if partial:
        raise SystemExit("partial E33 patch present: " + ", ".join(partial))
    for name, path in paths.items():
        actual = digest(path)
        if actual != parent_sha256[name]:
            raise SystemExit(
                f"unexpected E33 parent {name} sha256: {actual}"
            )

    header = paths["header"].read_text(encoding="utf-8")
    header = replace_once(
        header,
        "    void clearColor(const Color&);\n\n"
        "    // makes a surface the target for the following drawTexture calls.\n",
        "    void clearColor(const Color&);\n\n"
        "#if OS(QNX)\n"
        "    // BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1:\n"
        "    // carry native-video alpha holes and root coordinates through\n"
        "    // TextureMapper intermediate surfaces.\n"
        "    IntRect bb10NativeVideoRectInRoot(const IntRect&);\n"
        "    void bb10PrepareNativeVideoSurface(BitmapTexture&, BitmapTexture*, const IntRect&);\n"
        "    void bb10TransferNativeVideoSurface(BitmapTexture&, BitmapTexture&);\n"
        "    void bb10RecordNativeVideoHole(const IntRect&);\n"
        "    IntRect bb10PrepareNativeVideoSurfaceCommit(BitmapTexture&, const IntRect&);\n"
        "    void bb10FinishNativeVideoSurfaceCommit(const IntRect&);\n"
        "#endif\n\n"
        "    // makes a surface the target for the following drawTexture calls.\n",
        "TextureMapper native-video API",
    )
    header = replace_once(
        header,
        "#include <wtf/Vector.h>\n",
        "#include <wtf/Vector.h>\n\n"
        "// BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1_PATCH\n",
        "TextureMapper header marker",
    )
    atomic_write(paths["header"], header)

    mapper = paths["mapper"].read_text(encoding="utf-8")
    mapper = replace_once(
        mapper,
        "#include <wtf/SetForScope.h>\n\n"
        "#if USE(CAIRO)\n",
        "#include <wtf/SetForScope.h>\n\n"
        "#if OS(QNX)\n"
        "// BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1_PATCH\n"
        "#include <cstdio>\n"
        "#include <cstdlib>\n"
        "#endif\n\n"
        "#if USE(CAIRO)\n",
        "TextureMapper QNX diagnostics includes",
    )
    mapper = replace_once(
        mapper,
        "namespace WebCore {\n\n"
        "class TextureMapperGLData {\n",
        "namespace WebCore {\n\n"
        "#if OS(QNX)\n"
        "static const char bb10QNXNativeMediaIntermediateHoleContract[] __attribute__((used)) =\n"
        "    \"BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1|\"\n"
        "    \"contract=v1|surface-origin=root-space|\"\n"
        "    \"intermediate-commit=clear-then-source-over|\"\n"
        "    \"geometry=root-space|controls=preserved|\"\n"
        "    \"diagnostics=one-frame-one-pixel-debug-only\";\n\n"
        "static bool bb10QNXNativeMediaIntermediateHoleEnabled()\n"
        "{\n"
        "    static const bool enabled = [] {\n"
        "        const char* value = std::getenv(\n"
        "            \"BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR\");\n"
        "        return value && value[0] == '1' && !value[1];\n"
        "    }();\n"
        "    return enabled;\n"
        "}\n\n"
        "static bool bb10QNXNativeMediaDiagnosticsEnabled()\n"
        "{\n"
        "    static const bool enabled = [] {\n"
        "        const char* value = std::getenv(\n"
        "            \"BB10_WPE_QNX_NATIVE_MEDIA_DIAGNOSTICS\");\n"
        "        return value && value[0] == '1' && !value[1];\n"
        "    }();\n"
        "    return enabled;\n"
        "}\n\n"
        "struct BB10NativeVideoSurfaceState {\n"
        "    BitmapTexture* surface { nullptr };\n"
        "    IntPoint rootOrigin;\n"
        "};\n\n"
        "struct BB10NativeVideoHoleState {\n"
        "    BitmapTexture* surface { nullptr };\n"
        "    IntRect rect;\n"
        "};\n"
        "#endif\n\n"
        "class TextureMapperGLData {\n",
        "TextureMapper native-video contract and state types",
    )
    mapper = replace_once(
        mapper,
        "#if OS(QNX)\n"
        "    bool currentTargetValid { true }; // BB10_WPE2444_FBO_RECOVERY_V2\n"
        "#endif\n"
        "    GLint previousScissorState { 0 };\n",
        "#if OS(QNX)\n"
        "    bool currentTargetValid { true }; // BB10_WPE2444_FBO_RECOVERY_V2\n"
        "    Vector<BB10NativeVideoSurfaceState> bb10NativeVideoSurfaces;\n"
        "    Vector<BB10NativeVideoHoleState> bb10NativeVideoHoles;\n"
        "    bool bb10NativeVideoDiagnosticReadDone { false };\n"
        "    bool bb10NativeVideoDiagnosticSawIntermediate { false };\n"
        "    IntRect bb10NativeVideoDiagnosticLocalRect;\n"
        "    IntRect bb10NativeVideoDiagnosticRootRect;\n"
        "    IntSize bb10NativeVideoDiagnosticSurfaceSize;\n"
        "    unsigned bb10NativeVideoDiagnosticCommitDepth { 0 };\n"
        "#endif\n"
        "    GLint previousScissorState { 0 };\n",
        "TextureMapper GL data state",
    )
    mapper = replace_once(
        mapper,
        "    data().flipY = flipY;\n"
        "    bindSurface(surface);\n",
        "    data().flipY = flipY;\n"
        "#if OS(QNX)\n"
        "    data().bb10NativeVideoSurfaces.clear();\n"
        "    data().bb10NativeVideoHoles.clear();\n"
        "    if (!data().bb10NativeVideoDiagnosticReadDone) {\n"
        "        data().bb10NativeVideoDiagnosticSawIntermediate = false;\n"
        "        data().bb10NativeVideoDiagnosticLocalRect = { };\n"
        "        data().bb10NativeVideoDiagnosticRootRect = { };\n"
        "        data().bb10NativeVideoDiagnosticSurfaceSize = { };\n"
        "        data().bb10NativeVideoDiagnosticCommitDepth = 0;\n"
        "    }\n"
        "#endif\n"
        "    bindSurface(surface);\n",
        "TextureMapper per-frame native-video reset",
    )
    mapper = replace_once(
        mapper,
        "BitmapTexture* TextureMapper::currentSurface()\n"
        "{\n"
        "    return data().currentSurface.get();\n"
        "}\n\n"
        "bool TextureMapper::beginScissorClip",
        "BitmapTexture* TextureMapper::currentSurface()\n"
        "{\n"
        "    return data().currentSurface.get();\n"
        "}\n\n"
        "#if OS(QNX)\n"
        "IntRect TextureMapper::bb10NativeVideoRectInRoot(const IntRect& rect)\n"
        "{\n"
        "    IntRect rootRect(rect);\n"
        "    if (!bb10QNXNativeMediaIntermediateHoleEnabled())\n"
        "        return rootRect;\n"
        "    auto* surface = currentSurface();\n"
        "    if (!surface)\n"
        "        return rootRect;\n"
        "    for (size_t i = data().bb10NativeVideoSurfaces.size(); i--;) {\n"
        "        auto& state = data().bb10NativeVideoSurfaces[i];\n"
        "        if (state.surface != surface)\n"
        "            continue;\n"
        "        rootRect.move(state.rootOrigin.x(), state.rootOrigin.y());\n"
        "        break;\n"
        "    }\n"
        "    return rootRect;\n"
        "}\n\n"
        "void TextureMapper::bb10PrepareNativeVideoSurface(\n"
        "    BitmapTexture& surface, BitmapTexture* parentSurface,\n"
        "    const IntRect& targetRect)\n"
        "{\n"
        "    if (!bb10QNXNativeMediaIntermediateHoleEnabled())\n"
        "        return;\n"
        "    for (size_t i = data().bb10NativeVideoSurfaces.size(); i--;) {\n"
        "        if (data().bb10NativeVideoSurfaces[i].surface == &surface)\n"
        "            data().bb10NativeVideoSurfaces.remove(i);\n"
        "    }\n"
        "    for (size_t i = data().bb10NativeVideoHoles.size(); i--;) {\n"
        "        if (data().bb10NativeVideoHoles[i].surface == &surface)\n"
        "            data().bb10NativeVideoHoles.remove(i);\n"
        "    }\n"
        "    IntPoint parentOrigin;\n"
        "    if (parentSurface) {\n"
        "        for (size_t i = data().bb10NativeVideoSurfaces.size(); i--;) {\n"
        "            auto& state = data().bb10NativeVideoSurfaces[i];\n"
        "            if (state.surface == parentSurface) {\n"
        "                parentOrigin = state.rootOrigin;\n"
        "                break;\n"
        "            }\n"
        "        }\n"
        "    }\n"
        "    data().bb10NativeVideoSurfaces.append({ &surface,\n"
        "        { parentOrigin.x() + targetRect.x(),\n"
        "            parentOrigin.y() + targetRect.y() } });\n"
        "}\n\n"
        "void TextureMapper::bb10TransferNativeVideoSurface(\n"
        "    BitmapTexture& source, BitmapTexture& destination)\n"
        "{\n"
        "    if (!bb10QNXNativeMediaIntermediateHoleEnabled()\n"
        "        || &source == &destination)\n"
        "        return;\n"
        "    for (size_t i = data().bb10NativeVideoSurfaces.size(); i--;) {\n"
        "        auto& state = data().bb10NativeVideoSurfaces[i];\n"
        "        if (state.surface == &destination)\n"
        "            data().bb10NativeVideoSurfaces.remove(i);\n"
        "    }\n"
        "    for (auto& state : data().bb10NativeVideoSurfaces) {\n"
        "        if (state.surface == &source)\n"
        "            state.surface = &destination;\n"
        "    }\n"
        "    for (auto& state : data().bb10NativeVideoHoles) {\n"
        "        if (state.surface == &source)\n"
        "            state.surface = &destination;\n"
        "    }\n"
        "}\n\n"
        "void TextureMapper::bb10RecordNativeVideoHole(const IntRect& rect)\n"
        "{\n"
        "    if (!bb10QNXNativeMediaIntermediateHoleEnabled()\n"
        "        || rect.isEmpty())\n"
        "        return;\n"
        "    auto* surface = currentSurface();\n"
        "    if (!surface)\n"
        "        return;\n"
        "    data().bb10NativeVideoHoles.append({ surface, rect });\n"
        "    if (!data().bb10NativeVideoDiagnosticReadDone\n"
        "        && !data().bb10NativeVideoDiagnosticSawIntermediate) {\n"
        "        data().bb10NativeVideoDiagnosticSawIntermediate = true;\n"
        "        data().bb10NativeVideoDiagnosticLocalRect = rect;\n"
        "        data().bb10NativeVideoDiagnosticRootRect =\n"
        "            bb10NativeVideoRectInRoot(rect);\n"
        "        data().bb10NativeVideoDiagnosticSurfaceSize = surface->size();\n"
        "    }\n"
        "}\n\n"
        "IntRect TextureMapper::bb10PrepareNativeVideoSurfaceCommit(\n"
        "    BitmapTexture& source, const IntRect& targetRect)\n"
        "{\n"
        "    IntRect firstParentRect;\n"
        "    if (!bb10QNXNativeMediaIntermediateHoleEnabled())\n"
        "        return firstParentRect;\n"
        "    Vector<IntRect> sourceHoles;\n"
        "    for (size_t i = data().bb10NativeVideoHoles.size(); i--;) {\n"
        "        auto& state = data().bb10NativeVideoHoles[i];\n"
        "        if (state.surface != &source)\n"
        "            continue;\n"
        "        sourceHoles.append(state.rect);\n"
        "        data().bb10NativeVideoHoles.remove(i);\n"
        "    }\n"
        "    auto* parentSurface = currentSurface();\n"
        "    for (auto& sourceRect : sourceHoles) {\n"
        "        IntRect parentRect(sourceRect);\n"
        "        parentRect.move(targetRect.x(), targetRect.y());\n"
        "        drawSolidColor(FloatRect(parentRect), TransformationMatrix(),\n"
        "            Color::transparentBlack, false);\n"
        "        if (parentSurface)\n"
        "            data().bb10NativeVideoHoles.append(\n"
        "                { parentSurface, parentRect });\n"
        "        if (firstParentRect.isEmpty())\n"
        "            firstParentRect = parentRect;\n"
        "    }\n"
        "    if (!sourceHoles.isEmpty()\n"
        "        && !data().bb10NativeVideoDiagnosticReadDone)\n"
        "        ++data().bb10NativeVideoDiagnosticCommitDepth;\n"
        "    return firstParentRect;\n"
        "}\n\n"
        "void TextureMapper::bb10FinishNativeVideoSurfaceCommit(\n"
        "    const IntRect& rect)\n"
        "{\n"
        "    if (currentSurface() || rect.isEmpty()\n"
        "        || data().bb10NativeVideoDiagnosticReadDone\n"
        "        || !bb10QNXNativeMediaDiagnosticsEnabled())\n"
        "        return;\n"
        "    data().bb10NativeVideoDiagnosticReadDone = true;\n"
        "    GLint framebuffer = 0;\n"
        "    GLint viewport[4] = { 0, 0, 0, 0 };\n"
        "    glGetIntegerv(GL_FRAMEBUFFER_BINDING, &framebuffer);\n"
        "    glGetIntegerv(GL_VIEWPORT, viewport);\n"
        "    int x = rect.x() + rect.width() / 2;\n"
        "    int topY = rect.y() + rect.height() / 2;\n"
        "    if (x < viewport[0])\n"
        "        x = viewport[0];\n"
        "    if (x >= viewport[0] + viewport[2])\n"
        "        x = viewport[0] + viewport[2] - 1;\n"
        "    if (topY < 0)\n"
        "        topY = 0;\n"
        "    if (topY >= viewport[3])\n"
        "        topY = viewport[3] - 1;\n"
        "    int readY = data().flipY == FlipY::Yes\n"
        "        ? topY : viewport[3] - 1 - topY;\n"
        "    GLubyte pixel[4] = { 0, 0, 0, 0 };\n"
        "    glReadPixels(x, readY, 1, 1, GL_RGBA, GL_UNSIGNED_BYTE, pixel);\n"
        "    if (FILE* file = std::fopen(\n"
        "            \"/var/tmp/bb10browser44-e33-native-hole.log\", \"w\")) {\n"
        "        auto& local = data().bb10NativeVideoDiagnosticLocalRect;\n"
        "        auto& root = data().bb10NativeVideoDiagnosticRootRect;\n"
        "        auto& size = data().bb10NativeVideoDiagnosticSurfaceSize;\n"
        "        std::fprintf(file,\n"
        "            \"marker=BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1 \"\n"
        "            \"intermediate=%d local=%d,%d,%d,%d root=%d,%d,%d,%d \"\n"
        "            \"surface=%d,%d commits=%u final=%d,%d,%d,%d \"\n"
        "            \"sample=%d,%d rgba=%u,%u,%u,%u fbo=%d \"\n"
        "            \"viewport=%d,%d,%d,%d flip=%d\\n\",\n"
        "            data().bb10NativeVideoDiagnosticSawIntermediate,\n"
        "            local.x(), local.y(), local.width(), local.height(),\n"
        "            root.x(), root.y(), root.width(), root.height(),\n"
        "            size.width(), size.height(),\n"
        "            data().bb10NativeVideoDiagnosticCommitDepth,\n"
        "            rect.x(), rect.y(), rect.width(), rect.height(),\n"
        "            x, readY, static_cast<unsigned>(pixel[0]),\n"
        "            static_cast<unsigned>(pixel[1]),\n"
        "            static_cast<unsigned>(pixel[2]),\n"
        "            static_cast<unsigned>(pixel[3]),\n"
        "            framebuffer, viewport[0], viewport[1], viewport[2],\n"
        "            viewport[3], data().flipY == FlipY::Yes);\n"
        "        std::fclose(file);\n"
        "    }\n"
        "}\n"
        "#endif\n\n"
        "bool TextureMapper::beginScissorClip",
        "TextureMapper native-video implementation",
    )
    atomic_write(paths["mapper"], mapper)

    layer = paths["layer"].read_text(encoding="utf-8")
    layer = replace_once(
        layer,
        "    options.textureMapper.bindSurface(options.surface.get());\n"
        "    options.textureMapper.drawTexture(surface, targetRect, { }, opacity);\n"
        "}\n\n"
        "void TextureMapperLayer::paintWithIntermediateSurface",
        "    options.textureMapper.bindSurface(options.surface.get());\n"
        "#if OS(QNX)\n"
        "    IntRect bb10NativeVideoHoleRect =\n"
        "        options.textureMapper.bb10PrepareNativeVideoSurfaceCommit(\n"
        "            surface, targetRect);\n"
        "#endif\n"
        "    options.textureMapper.drawTexture(surface, targetRect, { }, opacity);\n"
        "#if OS(QNX)\n"
        "    options.textureMapper.bb10FinishNativeVideoSurfaceCommit(\n"
        "        bb10NativeVideoHoleRect);\n"
        "#endif\n"
        "}\n\n"
        "void TextureMapperLayer::paintWithIntermediateSurface",
        "TextureMapper intermediate commit",
    )
    layer = replace_once(
        layer,
        "void TextureMapperLayer::paintWithIntermediateSurface(TextureMapperPaintOptions& options, const IntRect& rect)\n"
        "{\n"
        "    auto surface = options.textureMapper.acquireTextureFromPool(rect.size(), { BitmapTexture::Flags::SupportsAlpha });\n"
        "    {\n"
        "        SetForScope scopedSurface(options.surface, surface);\n",
        "void TextureMapperLayer::paintWithIntermediateSurface(TextureMapperPaintOptions& options, const IntRect& rect)\n"
        "{\n"
        "    auto surface = options.textureMapper.acquireTextureFromPool(rect.size(), { BitmapTexture::Flags::SupportsAlpha });\n"
        "#if OS(QNX)\n"
        "    IntRect bb10SurfaceTargetRect(rect);\n"
        "    bb10SurfaceTargetRect.move(options.offset);\n"
        "    options.textureMapper.bb10PrepareNativeVideoSurface(\n"
        "        *surface, options.surface.get(), bb10SurfaceTargetRect);\n"
        "#endif\n"
        "    {\n"
        "        SetForScope scopedSurface(options.surface, surface);\n",
        "paintWithIntermediateSurface registration",
    )
    second_anchor = (
        "void TextureMapperLayer::paintSelfAndChildrenWithIntermediateSurface(TextureMapperPaintOptions& options, const IntRect& rect)\n"
        "{\n"
        "    auto surface = options.textureMapper.acquireTextureFromPool(rect.size(), { BitmapTexture::Flags::SupportsAlpha });\n"
        "    {\n"
        "        SetForScope scopedSurface(options.surface, surface);\n"
    )
    layer = replace_once(
        layer,
        second_anchor,
        "void TextureMapperLayer::paintSelfAndChildrenWithIntermediateSurface(TextureMapperPaintOptions& options, const IntRect& rect)\n"
        "{\n"
        "    auto surface = options.textureMapper.acquireTextureFromPool(rect.size(), { BitmapTexture::Flags::SupportsAlpha });\n"
        "#if OS(QNX)\n"
        "    IntRect bb10SurfaceTargetRect(rect);\n"
        "    bb10SurfaceTargetRect.move(options.offset);\n"
        "    options.textureMapper.bb10PrepareNativeVideoSurface(\n"
        "        *surface, options.surface.get(), bb10SurfaceTargetRect);\n"
        "    RefPtr<BitmapTexture> bb10OriginalSurface = surface;\n"
        "#endif\n"
        "    {\n"
        "        SetForScope scopedSurface(options.surface, surface);\n",
        "paintSelfAndChildrenWithIntermediateSurface registration",
    )
    layer = replace_once(
        layer,
        "        paintIntoSurface(options);\n"
        "        surface = options.surface;\n"
        "    }\n\n"
        "    commitSurface(options, *surface, rect, options.opacity);\n",
        "        paintIntoSurface(options);\n"
        "        surface = options.surface;\n"
        "    }\n"
        "#if OS(QNX)\n"
        "    if (surface.get() != bb10OriginalSurface.get())\n"
        "        options.textureMapper.bb10TransferNativeVideoSurface(\n"
        "            *bb10OriginalSurface, *surface);\n"
        "#endif\n\n"
        "    commitSurface(options, *surface, rect, options.opacity);\n",
        "filtered intermediate surface transfer",
    )
    layer = replace_once(
        layer,
        "                auto surface = options.textureMapper.acquireTextureFromPool(tileRect.size(), { BitmapTexture::Flags::SupportsAlpha, BitmapTexture::Flags::DepthBuffer });\n"
        "                {\n"
        "                    SetForScope scopedSurface(options.surface, surface);\n",
        "                auto surface = options.textureMapper.acquireTextureFromPool(tileRect.size(), { BitmapTexture::Flags::SupportsAlpha, BitmapTexture::Flags::DepthBuffer });\n"
        "#if OS(QNX)\n"
        "                IntRect bb10SurfaceTargetRect(tileRect);\n"
        "                bb10SurfaceTargetRect.move(options.offset);\n"
        "                options.textureMapper.bb10PrepareNativeVideoSurface(\n"
        "                    *surface, options.surface.get(), bb10SurfaceTargetRect);\n"
        "#endif\n"
        "                {\n"
        "                    SetForScope scopedSurface(options.surface, surface);\n",
        "3D intermediate surface registration",
    )
    layer = replace_once(
        layer,
        "#include <wtf/SetForScope.h>\n",
        "#include <wtf/SetForScope.h>\n\n"
        "// BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1_PATCH\n",
        "TextureMapperLayer marker",
    )
    atomic_write(paths["layer"], layer)

    platform = paths["platform"].read_text(encoding="utf-8")
    platform = replace_once(
        platform,
        "    if (m_extraFlags.contains(TextureMapperFlags::ShouldNotBlend)) {\n"
        "        ASSERT(!m_texture);\n"
        "        if (m_holePunchClient)\n"
        "            m_holePunchClient->setVideoRectangle(enclosingIntRect(modelViewMatrix.mapRect(targetRect)));\n"
        "        textureMapper.drawSolidColor(targetRect, modelViewMatrix, Color::transparentBlack, false);\n"
        "        return;\n"
        "    }\n",
        "    if (m_extraFlags.contains(TextureMapperFlags::ShouldNotBlend)) {\n"
        "        ASSERT(!m_texture);\n"
        "        IntRect bb10LocalVideoRect =\n"
        "            enclosingIntRect(modelViewMatrix.mapRect(targetRect));\n"
        "#if OS(QNX)\n"
        "        IntRect bb10RootVideoRect =\n"
        "            textureMapper.bb10NativeVideoRectInRoot(bb10LocalVideoRect);\n"
        "        textureMapper.bb10RecordNativeVideoHole(bb10LocalVideoRect);\n"
        "        if (m_holePunchClient)\n"
        "            m_holePunchClient->setVideoRectangle(bb10RootVideoRect);\n"
        "#else\n"
        "        if (m_holePunchClient)\n"
        "            m_holePunchClient->setVideoRectangle(bb10LocalVideoRect);\n"
        "#endif\n"
        "        textureMapper.drawSolidColor(targetRect, modelViewMatrix, Color::transparentBlack, false);\n"
        "        return;\n"
        "    }\n",
        "platform video geometry and hole record",
    )
    platform = replace_once(
        platform,
        "#include \"NotImplemented.h\"\n",
        "#include \"NotImplemented.h\"\n\n"
        "// BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1_PATCH\n",
        "TextureMapperPlatformLayerBuffer marker",
    )
    atomic_write(paths["platform"], platform)

for name, path in paths.items():
    text = path.read_text(encoding="utf-8")
    if text.count(marker) != 1:
        raise SystemExit(f"E33 marker postcondition failed in {name}")

output_sha256 = {name: digest(path) for name, path in paths.items()}
complete.write_text(
    "schema=wpe2444-e33-qnx-native-media-intermediate-hole-r1\n"
    + "\n".join(
        f"parent_{name}_sha256={parent_sha256[name]}\n"
        f"output_{name}_sha256={output_sha256[name]}"
        for name in paths
    )
    + "\nchanged_translation_units=TextureMapper.cpp,TextureMapperLayer.cpp,"
      "TextureMapperPlatformLayerBuffer.cpp\n"
      "changed_header=TextureMapper.h\n"
      "geometry_space=root\n"
      "intermediate_commit=transparent-clear-then-source-over\n"
      "diagnostics=one-frame-one-pixel-debug-only\n"
      "status=pass\n",
    encoding="ascii",
    newline="\n",
)
print(
    "E33_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_PATCH_OK "
    + " ".join(f"{name}_sha256={value}" for name, value in output_sha256.items())
    + f" already_applied={1 if already_applied else 0}"
)
PY
