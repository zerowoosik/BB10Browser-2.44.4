#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-native-underlay-e26-r1.sh SOURCE_ROOT E9_SOURCE_ROOT}
e9_root=${2:?usage: patch-wpe2444-qnx-native-underlay-e26-r1.sh SOURCE_ROOT E9_SOURCE_ROOT}

python3 - "$root" "$e9_root" <<'PY'
from __future__ import annotations

import hashlib
import shutil
import sys
from pathlib import Path

root = Path(sys.argv[1])
e9_root = Path(sys.argv[2])

paths = {
    "platform": root / "Source/WebCore/PlatformWPE.cmake",
    "media_player": root / "Source/WebCore/platform/graphics/MediaPlayer.cpp",
    "download": root / "Source/WebCore/platform/graphics/holepunch/MediaDownloadQNX.c",
    "cpp": root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp",
    "header": root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h",
    "texture_mapper": root / "Source/WebCore/platform/graphics/texmap/TextureMapper.cpp",
}
e9_paths = {
    "cpp": e9_root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp",
    "header": e9_root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h",
}

expected = {
    paths["platform"]: "ea64e4bcf81a77921261bcab166d6979ce5a22e1b36eb641d1687771fbbaec06",
    paths["media_player"]: "e3eb1b619f1cbe39644f4e721eae87ac313a0c94973dff383a1b158f9206c462",
    paths["download"]: "260f8a2187274631988740b923784191257d51abd0567626e990721167208cd4",
    paths["texture_mapper"]: "efed8e063017dc39ee5cb0808d5dab0d1380d9dee72c3fc182387a6d7382d8b4",
    e9_paths["cpp"]: "c642f7300101317f0106f68660eb8e2172a674e8a66f54faaa90b91a39177de3",
    e9_paths["header"]: "36b398a49ad728d29863c79ccd106d3f05fe39539774c5e2fd28ad9562113646",
}


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


for path, wanted in expected.items():
    actual = digest(path)
    if actual != wanted:
        raise SystemExit(f"unexpected E26 input hash: {path}: {actual} != {wanted}")


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8").replace("\r\n", "\n").replace("\r", "\n")


def write(path: Path, text: str) -> None:
    path.write_text(text, encoding="utf-8", newline="\n")


def replace_exact(text: str, old: str, new: str, label: str, count: int = 1) -> str:
    actual = text.count(old)
    if actual != count:
        raise SystemExit(f"E26 anchor mismatch {label}: expected={count} actual={actual}")
    return text.replace(old, new)


# Restore only the proven E9 WebCore/mm-renderer implementation. All unrelated
# E10-E24 WebCore, JSC, image, input, PGO and stability changes stay in place.
shutil.copyfile(e9_paths["cpp"], paths["cpp"])
shutil.copyfile(e9_paths["header"], paths["header"])

cpp = read(paths["cpp"])
cpp = cpp.replace("USE(QNX_MEDIA)", "USE(QNX_OPENMAX_VIDEO)")
cpp = replace_exact(
    cpp,
    'static const char qnxNativeMediaContract[] __attribute__((used)) =\n'
    '    "BB10_WPE2444_QNX_NATIVE_MEDIA_E9|contract=v1|html-media-element=webcore|decoder=mm-renderer|geometry=texturemapper-holepunch|transport=/dev/shmem|javascript-playback-bridge=off|youtube-fallback=libsoup3-shmem|video=on|web-audio=on";',
    'static const char qnxNativeMediaContract[] __attribute__((used)) =\n'
    '    "BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1|contract=v1|"\n'
    '    "html-media-element=webcore|decoder=mm-renderer-hardware|"\n'
    '    "composition=screen-underlay-rgba-site|geometry=texturemapper-shmem|"\n'
    '    "javascript-playback-bridge=off|mse=runtime-disabled|"\n'
    '    "codecs=h264-aac-mp3|target-max=720x720|target-fps=30-60";',
    "native media contract",
)
cpp = replace_exact(
    cpp,
    '    auto containerType = parameters.type.containerType();\n'
    '    if (containerType.isEmpty())',
    '    if (parameters.isMediaSource || parameters.isMediaStream)\n'
    '        return MediaPlayer::SupportsType::IsNotSupported;\n'
    '    auto containerType = parameters.type.containerType();\n'
    '    if (containerType.isEmpty())',
    "MSE and stream rejection",
)
cpp = replace_exact(
    cpp,
    '        if (normalizedCodec.contains("vp9"_s)\n'
    '            || normalizedCodec.contains("vp09"_s)\n'
    '            || normalizedCodec.contains("av01"_s)\n'
    '            || normalizedCodec.contains("opus"_s)\n'
    '            || normalizedCodec.contains("vorbis"_s))\n'
    '            return MediaPlayer::SupportsType::IsNotSupported;',
    '        bool supportedVideo = normalizedCodec.startsWith("avc1"_s)\n'
    '            || normalizedCodec.startsWith("avc3"_s)\n'
    '            || normalizedCodec.startsWith("h264"_s);\n'
    '        bool supportedAudio = normalizedCodec.startsWith("mp4a"_s)\n'
    '            || normalizedCodec.startsWith("aac"_s)\n'
    '            || normalizedCodec.startsWith("mp3"_s)\n'
    '            || normalizedCodec.startsWith("mpeg"_s);\n'
    '        if (!supportedVideo && !supportedAudio)\n'
    '            return MediaPlayer::SupportsType::IsNotSupported;',
    "H264 AAC codec allowlist",
)
write(paths["cpp"], cpp)

header = read(paths["header"])
header = header.replace("USE(QNX_MEDIA)", "USE(QNX_OPENMAX_VIDEO)")
header = replace_exact(
    header,
    '    bool supportsAcceleratedRendering() const final { return true; }\n'
    '    bool shouldIgnoreIntrinsicSize() final { return true; }',
    '    bool supportsFullscreen() const final { return true; }\n'
    '    bool supportsAcceleratedRendering() const final { return true; }\n'
    '    bool shouldIgnoreIntrinsicSize() final { return false; }',
    "standard fullscreen and intrinsic size",
)
write(paths["header"], header)

platform = read(paths["platform"])
platform = replace_exact(
    platform,
    "if (USE_QNX_MEDIA)\n",
    "# E26 keeps the historical option bit only as an incremental-build ABI\n"
    "# activation flag. The implementation below is QNX mm-renderer, not OpenMAX.\n"
    "if (USE_QNX_OPENMAX_VIDEO)\n",
    "QNX native platform activation",
)
platform = replace_exact(
    platform,
    '\nif (USE_QNX_OPENMAX_VIDEO)\n'
    '    list(APPEND WebCore_SOURCES\n'
    '        platform/graphics/holepunch/MediaDownloadQNX.c\n'
    '    )\n'
    '    list(APPEND WebCore_LIBRARIES\n'
    '        OpenMAXAL\n'
    '        screen\n'
    '        EGL\n'
    '        GLESv2\n'
    '    )\n'
    'endif ()\n',
    "\n",
    "remove OpenMAX linker branch",
)
write(paths["platform"], platform)

media_player = read(paths["media_player"])
media_player = media_player.replace("OpenMAX backend", "QNX native underlay backend")
media_player = media_player.replace("direct MP4.", "direct H.264/AAC media.")
media_player = media_player.replace(
    "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4",
    "BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1",
)
media_player = media_player.replace(
    "direct-mp4=openmax|other-url=gstreamer-fallback",
    "direct-h264-aac=mmrenderer|other-url=unsupported",
)
media_player = media_player.replace(
    "BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R3",
    "BB10_WPE2444_QNX_NATIVE_ENGINE_SELECTION_E26_R1",
)
write(paths["media_player"], media_player)

download = read(paths["download"])
download = replace_exact(
    download,
    "#define DOWNLOAD_LIMIT (96ULL * 1024ULL * 1024ULL)",
    "#define DOWNLOAD_LIMIT (192ULL * 1024ULL * 1024ULL)",
    "bounded 720p fallback size",
)
download = replace_exact(
    download,
    '    "BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23|contract=v1|"\n'
    '    "scope=public-progressive-h264-aac-mp4|transport=libsoup3|"\n'
    '    "storage=/dev/shmem|limit-mb=96|decoder=openmaxal";',
    '    "BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1|contract=v1|"\n'
    '    "scope=public-progressive-h264-aac-mp4|transport=libsoup3|"\n'
    '    "storage=/dev/shmem|limit-mb=192|decoder=mm-renderer";',
    "download contract",
)
download = replace_exact(
    download,
    '"/dev/shmem/bb10-wpe-openmax-%ld-%u.mp4"',
    '"/dev/shmem/bb10-wpe-native-e26-%ld-%u.mp4"',
    "download path",
)
write(paths["download"], download)

texture_mapper = read(paths["texture_mapper"])
texture_mapper = replace_exact(
    texture_mapper,
    '    if (clipStack().isRoundedRectClipEnabled()) {\n'
    '        options.add(TextureMapperShaderProgram::RoundedRectClip);\n'
    '        flags.add(TextureMapperFlags::ShouldBlend);\n'
    '    }\n\n'
    '    Ref<TextureMapperShaderProgram> program = data().getShaderProgram(options);\n'
    '    glUseProgram(program->programID());\n\n'
    '    if (clipStack().isRoundedRectClipEnabled())\n'
    '        prepareRoundedRectClip(program.get(), clipStack().roundedRectComponents(), clipStack().roundedRectInverseTransformComponents(), clipStack().roundedRectCount());\n\n'
    '    auto [r, g, b, a] = premultiplied(color.toColorTypeLossy<SRGBA<float>>()).resolved();',
    '    if (clipStack().isRoundedRectClipEnabled()) {\n'
    '        options.add(TextureMapperShaderProgram::RoundedRectClip);\n'
    '        // A hole-punch draw must replace destination alpha with zero.\n'
    '        // Blending transparent black leaves the opaque page untouched,\n'
    '        // which was the cause of the earlier all-white underlay result.\n'
    '        if (isBlendingAllowed)\n'
    '            flags.add(TextureMapperFlags::ShouldBlend);\n'
    '    }\n\n'
    '    static const char qnxNativeUnderlayAlphaContract[] __attribute__((used)) =\n'
    '        "BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1|"\n'
    '        "transparent-black=replace|rounded-clip=no-source-over";\n'
    '    (void)qnxNativeUnderlayAlphaContract[0];\n\n'
    '    Ref<TextureMapperShaderProgram> program = data().getShaderProgram(options);\n'
    '    glUseProgram(program->programID());\n\n'
    '    if (clipStack().isRoundedRectClipEnabled())\n'
    '        prepareRoundedRectClip(program.get(), clipStack().roundedRectComponents(), clipStack().roundedRectInverseTransformComponents(), clipStack().roundedRectCount());\n\n'
    '    auto [r, g, b, a] = premultiplied(color.toColorTypeLossy<SRGBA<float>>()).resolved();',
    "transparent alpha replacement",
)
write(paths["texture_mapper"], texture_mapper)

for name, path in paths.items():
    print(f"E26_SOURCE_SHA256 {name}={digest(path)}")
PY

printf '%s\n' \
  'schema=wpe2444-e26-qnx-native-underlay-source-r1' \
  'parent=e24-openmax-heartbeat-r9' \
  'decoder=mm-renderer-hardware' \
  'composition=screen-underlay-rgba-site' \
  'html-media-element=webcore-standard' \
  'javascript-playback-bridge=off' \
  'mse=runtime-disabled' \
  'target_max=720x720' \
  'target_fps=30-60' \
  'status=pass' > "$root/.bb10-e26-native-underlay-r1-complete"
