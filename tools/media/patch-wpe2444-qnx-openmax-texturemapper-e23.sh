#!/usr/bin/env bash
set -euo pipefail

source_root=${1:-${WEBKIT_SOURCE:-/source}}
template_cpp=${2:?MediaPlayerPrivateHolePunch.cpp template is required}
template_header=${3:?MediaPlayerPrivateHolePunch.h template is required}

python3 - "$source_root" "$template_cpp" "$template_header" <<'PY'
from pathlib import Path
import os
import shutil
import sys

root = Path(sys.argv[1])
template_cpp = Path(sys.argv[2])
template_header = Path(sys.argv[3])
cpp = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
header = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
download = root / "Source/WebCore/platform/graphics/holepunch/MediaDownloadQNX.c"
options = root / "Source/cmake/OptionsWPE.cmake"
platform = root / "Source/WebCore/PlatformWPE.cmake"
gstreamer = root / "Source/WebCore/platform/graphics/gstreamer/MediaPlayerPrivateGStreamer.cpp"

for path in (cpp, header, download, options, platform, gstreamer, template_cpp,
             template_header):
    if not path.is_file():
        raise SystemExit(f"missing E23 input: {path}")

marker = "BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23"
option = "USE_QNX_OPENMAX_VIDEO"

if marker not in template_cpp.read_text():
    raise SystemExit("E23 C++ template marker is missing")
if "QNX_OPENMAX_VIDEO" not in template_header.read_text():
    raise SystemExit("E23 header template option guard is missing")


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E23 anchor mismatch {label}: {count}")
    return text.replace(old, new, 1)


def atomic_write(path, text):
    temporary = path.with_name(path.name + f".e23-{os.getpid()}.tmp")
    try:
        temporary.write_text(text)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


if marker in cpp.read_text():
    checks = {
        "option define": options.read_text().count(
            'WEBKIT_OPTION_DEFINE(USE_QNX_OPENMAX_VIDEO') == 1,
        "option depend": options.read_text().count(
            'WEBKIT_OPTION_DEPEND(USE_QNX_OPENMAX_VIDEO ENABLE_VIDEO)') == 1,
        "platform block": platform.read_text().count(
            'if (USE_QNX_OPENMAX_VIDEO)') == 1,
        "download marker": download.read_text().count(
            'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23') == 1,
        "routing marker": gstreamer.read_text().count(
            'BB10_WPE2444_QNX_OPENMAX_ROUTING_E23') == 1,
    }
    failed = [name for name, passed in checks.items() if not passed]
    if failed:
        raise SystemExit("partial E23 patch: " + ", ".join(failed))
    updated = 0
    if cpp.read_bytes() != template_cpp.read_bytes():
        shutil.copyfile(template_cpp, cpp)
        updated += 1
    if header.read_bytes() != template_header.read_bytes():
        shutil.copyfile(template_header, header)
        updated += 1
    print("E23_QNX_OPENMAX_TEXTUREMAPPER_PATCH_OK already_applied=1 "
          f"templates_updated={updated}")
    raise SystemExit(0)

if "BB10_WPE2444_QNX_NATIVE_MEDIA_E9" not in cpp.read_text():
    raise SystemExit("E23 requires the prior E9 native-media source")
options_text = options.read_text()
options_text = replace_once(
    options_text,
    'WEBKIT_OPTION_DEFINE(USE_QNX_MEDIA "Whether to enable the BB10 QNX native media and WebAudio backends" PRIVATE OFF)\n',
    'WEBKIT_OPTION_DEFINE(USE_QNX_MEDIA "Whether to enable the BB10 QNX native media and WebAudio backends" PRIVATE OFF)\n'
    'WEBKIT_OPTION_DEFINE(USE_QNX_OPENMAX_VIDEO "Whether to enable BB10 OpenMAX video composited by TextureMapper" PRIVATE OFF)\n',
    "option define",
)
options_text = replace_once(
    options_text,
    'WEBKIT_OPTION_DEPEND(USE_EXTERNAL_HOLEPUNCH ENABLE_VIDEO)\n',
    'WEBKIT_OPTION_DEPEND(USE_EXTERNAL_HOLEPUNCH ENABLE_VIDEO)\n'
    'WEBKIT_OPTION_DEPEND(USE_QNX_OPENMAX_VIDEO ENABLE_VIDEO)\n',
    "option dependency",
)

platform_text = platform.read_text()
platform_anchor = '''endif ()

list(APPEND WebCore_UNIFIED_SOURCE_LIST_FILES
'''
platform_block = '''endif ()

if (USE_QNX_OPENMAX_VIDEO)
    list(APPEND WebCore_SOURCES
        platform/graphics/holepunch/MediaDownloadQNX.c
    )
    list(APPEND WebCore_LIBRARIES
        OpenMAXAL
        screen
        EGL
        GLESv2
    )
endif ()

list(APPEND WebCore_UNIFIED_SOURCE_LIST_FILES
'''
platform_text = replace_once(platform_text, platform_anchor, platform_block,
    "platform libraries")

download_text = download.read_text()
download_text = replace_once(
    download_text,
    '#define DOWNLOAD_LIMIT (192ULL * 1024ULL * 1024ULL)',
    '#define DOWNLOAD_LIMIT (96ULL * 1024ULL * 1024ULL)',
    "download limit",
)
download_text = replace_once(
    download_text,
    '''static const char downloadContract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_NATIVE_MEDIA_DOWNLOAD_E9|contract=v1|"
    "scope=googlevideo-progressive-mp4|transport=libsoup3|storage=/dev/shmem|"
    "limit-mb=192|decoder=mm-renderer";''',
    '''static const char downloadContract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23|contract=v1|"
    "scope=public-progressive-h264-aac-mp4|transport=libsoup3|"
    "storage=/dev/shmem|limit-mb=96|decoder=openmaxal";''',
    "download contract",
)
download_text = replace_once(
    download_text,
    '''static const RequestProfile requestProfiles[] = {
    { "mweb-range", "https://m.youtube.com/", "https://m.youtube.com", true, true },
    { "web-range", "https://www.youtube.com/", "https://www.youtube.com", true, true },
    { "mweb-range-no-origin", "https://m.youtube.com/", NULL, true, false },
    { "legacy-web", "https://www.youtube.com/", NULL, false, false }
};''',
    '''static const RequestProfile requestProfiles[] = {
    { "generic-range", NULL, NULL, true, false },
    { "generic-direct", NULL, NULL, false, false },
    { "mweb-range", "https://m.youtube.com/", "https://m.youtube.com", true, true },
    { "web-range", "https://www.youtube.com/", "https://www.youtube.com", true, true },
    { "mweb-range-no-origin", "https://m.youtube.com/", NULL, true, false },
    { "legacy-web", "https://www.youtube.com/", NULL, false, false }
};''',
    "request profiles",
)
download_text = replace_once(
    download_text,
    '    soup_message_headers_replace(headers, "Referer", profile->referer);\n',
    '    if (profile->referer)\n'
    '        soup_message_headers_replace(headers, "Referer", profile->referer);\n',
    "optional referer",
)
download_text = replace_once(
    download_text,
    '        if (status != 403 && status != 429)\n',
    '        if (status != 403 && status != 416 && status != 429)\n',
    "retry statuses",
)
download_text = replace_once(
    download_text,
    '        "/dev/shmem/bb10-wpe-googlevideo-%ld-%u.mp4",\n',
    '        "/dev/shmem/bb10-wpe-openmax-%ld-%u.mp4",\n',
    "temporary filename",
)

gstreamer_text = gstreamer.read_text()
gstreamer_text = replace_once(
    gstreamer_text,
    '''#if USE(EXTERNAL_HOLEPUNCH)
    HashSet<String> externalHolePunchTypes;
    MediaPlayerPrivateHolePunch::getSupportedTypes(externalHolePunchTypes);
    if (externalHolePunchTypes.contains(parameters.type.containerType()))
        return result;
#endif''',
    '''#if USE(EXTERNAL_HOLEPUNCH)
    // BB10_WPE2444_QNX_OPENMAX_ROUTING_E23: reserve only direct H.264/AAC
    // file and HTTP(S) MP4 URLs for OpenMAX. Blob, MSE, streams and other
    // codecs remain available to the regular GStreamer engines.
    if (MediaPlayerPrivateHolePunch::supportsType(parameters)
        != MediaPlayer::SupportsType::IsNotSupported)
        return result;
#endif''',
    "GStreamer media-engine routing",
)

atomic_write(options, options_text)
atomic_write(platform, platform_text)
atomic_write(download, download_text)
atomic_write(gstreamer, gstreamer_text)
shutil.copyfile(template_cpp, cpp)
shutil.copyfile(template_header, header)

checks = {
    "cpp marker": cpp.read_text().count(marker) == 1,
    "header guard": header.read_text().count("#if USE(QNX_OPENMAX_VIDEO)") >= 3,
    "option define": options.read_text().count(
        'WEBKIT_OPTION_DEFINE(USE_QNX_OPENMAX_VIDEO') == 1,
    "option depend": options.read_text().count(
        'WEBKIT_OPTION_DEPEND(USE_QNX_OPENMAX_VIDEO ENABLE_VIDEO)') == 1,
    "platform block": platform.read_text().count(
        'if (USE_QNX_OPENMAX_VIDEO)') == 1,
    "OpenMAX link": platform.read_text().count("        OpenMAXAL\n") == 1,
    "download marker": download.read_text().count(
        'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23') == 1,
    "routing marker": gstreamer.read_text().count(
        'BB10_WPE2444_QNX_OPENMAX_ROUTING_E23') == 1,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 postcondition failed: " + ", ".join(failed))

print("E23_QNX_OPENMAX_TEXTUREMAPPER_PATCH_OK compositor=external-oes "
      "clock=openmax-position pts=microseconds target=720x720@60")
PY
