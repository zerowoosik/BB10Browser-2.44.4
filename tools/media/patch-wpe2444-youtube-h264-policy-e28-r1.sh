#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <webkit-source-root>" >&2
    exit 64
fi

source_root=$1
regular="$source_root/Source/WebCore/platform/graphics/gstreamer/MediaPlayerPrivateGStreamer.cpp"
mse="$source_root/Source/WebCore/platform/graphics/gstreamer/mse/MediaPlayerPrivateGStreamerMSE.cpp"
capabilities="$source_root/Source/WebCore/platform/graphics/gstreamer/MediaEngineConfigurationFactoryGStreamer.cpp"
complete="$source_root/.bb10-e28-youtube-h264-policy-r1-complete"
marker=BB10_WPE2444_YOUTUBE_H264_POLICY_E28_R1

expected_regular_sha256=9bd96494a385b8524b25d9e88c6fb24cc24e16cc2df2ccd33fae52f72d04170d
expected_mse_sha256=57f313fd82de6a8a584771207e80a0cb83770a502dec3efa9bf1481e8da70a00
expected_capabilities_sha256=551481773d76ac3358bd6242599d2230592ad33433112b03ce5ef6210996db33

for file in "$regular" "$mse" "$capabilities"; do
    test -f "$file"
done

if grep -Fq "$marker" "$regular" &&
        grep -Fq "$marker" "$mse" &&
        grep -Fq "$marker" "$capabilities"; then
    test -s "$complete"
    grep -Fxq status=pass "$complete"
    echo "WPE2444_E28_YOUTUBE_H264_POLICY_PATCH_OK=1 already_applied=1"
    exit 0
fi

test "$(sha256sum "$regular" | awk '{print $1}')" = "$expected_regular_sha256"
test "$(sha256sum "$mse" | awk '{print $1}')" = "$expected_mse_sha256"
test "$(sha256sum "$capabilities" | awk '{print $1}')" = "$expected_capabilities_sha256"

python3 - "$regular" "$mse" "$capabilities" <<'PY'
from pathlib import Path
import sys

regular_path, mse_path, capabilities_path = map(Path, sys.argv[1:])


def replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E28 patch anchor count mismatch ({count}) for {label}")
    return text.replace(old, new, 1)


policy_helper = r'''// BB10_WPE2444_YOUTUBE_H264_POLICY_E28_R1: the decoder-rank knob is
// not enough because sites select a codec from WebCore capability answers
// before GStreamer creates a decoder. Keep those answers consistent with
// Q20's reliable hardware path.
static bool bb10H264OnlyPolicyRejects(const ContentType& contentType)
{
    const char* policy = std::getenv("BB10_WPE_MEDIA_CODEC_POLICY");
    if (!policy || std::strcmp(policy, "h264-only"))
        return false;

    auto containerType = contentType.containerType().convertToASCIILowercase();
    if (containerType.endsWith("webm"_s))
        return true;

    for (const auto& codec : contentType.codecs()) {
        auto normalizedCodec = codec.convertToASCIILowercase();
        if (normalizedCodec.startsWith("vp8"_s)
            || normalizedCodec.startsWith("vp9"_s)
            || normalizedCodec.startsWith("vp09"_s)
            || normalizedCodec.startsWith("av1"_s)
            || normalizedCodec.startsWith("av01"_s))
            return true;
    }
    return false;
}
'''

regular = regular_path.read_text()
regular = replace_once(
    regular,
    "namespace WebCore {\nusing namespace std;\n\n#if OS(QNX)\n",
    "namespace WebCore {\nusing namespace std;\n\n#if OS(QNX)\n" + policy_helper + "\n",
    "regular capability helper",
)
regular = replace_once(
    regular,
    '''    // This player doesn't support pictures rendering.
    if (parameters.type.raw().startsWith("image"_s))
        return result;

#if USE(EXTERNAL_HOLEPUNCH)
''',
    '''    // This player doesn't support pictures rendering.
    if (parameters.type.raw().startsWith("image"_s))
        return result;

#if OS(QNX)
    if (bb10H264OnlyPolicyRejects(parameters.type))
        return result;
#endif

#if USE(EXTERNAL_HOLEPUNCH)
''',
    "regular supportsType policy",
)
regular_path.write_text(regular)

mse = mse_path.read_text()
mse = replace_once(
    mse,
    '''#include "WebKitMediaSourceGStreamer.h"

#include <gst/app/gstappsink.h>
''',
    '''#include "WebKitMediaSourceGStreamer.h"

#include <cstdlib>
#include <cstring>
#include <gst/app/gstappsink.h>
''',
    "MSE policy standard headers",
)
mse_helper = policy_helper.replace(
    "static bool bb10H264OnlyPolicyRejects(",
    "static bool bb10MSEH264OnlyPolicyRejects(",
).replace(
    "    auto containerType = contentType.containerType().convertToASCIILowercase();\n",
    "    if (contentType.isEmpty())\n        return true;\n\n"
    "    auto containerType = contentType.containerType().convertToASCIILowercase();\n",
)
mse = replace_once(
    mse,
    "namespace WebCore {\n\nclass MediaPlayerFactoryGStreamerMSE final",
    "namespace WebCore {\n\n#if OS(QNX)\n" + mse_helper +
    "#endif\n\nclass MediaPlayerFactoryGStreamerMSE final",
    "MSE capability helper",
)
mse = replace_once(
    mse,
    '''    if (!parameters.isMediaSource)
        return result;

    if (!ensureGStreamerInitialized())
''',
    '''    if (!parameters.isMediaSource)
        return result;

#if OS(QNX)
    if (bb10MSEH264OnlyPolicyRejects(parameters.type))
        return result;
#endif

    if (!ensureGStreamerInitialized())
''',
    "MSE supportsType policy",
)
mse_path.write_text(mse)

capabilities = capabilities_path.read_text()
capabilities = replace_once(
    capabilities,
    '''#include "GStreamerRegistryScanner.h"
#include "MediaCapabilitiesDecodingInfo.h"
''',
    '''#include "ContentType.h"
#include "GStreamerRegistryScanner.h"
#include "MediaCapabilitiesDecodingInfo.h"
''',
    "ContentType include",
)
capabilities = replace_once(
    capabilities,
    '''#include "MediaPlayer.h"
#include <wtf/Function.h>
''',
    '''#include "MediaPlayer.h"
#include <cstdlib>
#include <cstring>
#include <wtf/Function.h>
''',
    "MediaCapabilities policy standard headers",
)
capabilities_helper = policy_helper.replace(
    "static bool bb10H264OnlyPolicyRejects(const ContentType& contentType)",
    "static bool bb10MediaCapabilitiesH264OnlyPolicyRejects(const MediaDecodingConfiguration& configuration)",
).replace(
    "    auto containerType = contentType.containerType().convertToASCIILowercase();\n",
    "    if (!configuration.video)\n        return false;\n"
    "    ContentType contentType(configuration.video->contentType);\n"
    "    auto containerType = contentType.containerType().convertToASCIILowercase();\n",
)
capabilities = replace_once(
    capabilities,
    "namespace WebCore {\n\nvoid createMediaPlayerDecodingConfigurationGStreamer",
    "namespace WebCore {\n\n#if OS(QNX)\n" + capabilities_helper +
    "#endif\n\nvoid createMediaPlayerDecodingConfigurationGStreamer",
    "MediaCapabilities helper",
)
capabilities = replace_once(
    capabilities,
    '''void createMediaPlayerDecodingConfigurationGStreamer(MediaDecodingConfiguration&& configuration, Function<void(MediaCapabilitiesDecodingInfo&&)>&& callback)
{
    bool isMediaSource = configuration.type == MediaDecodingType::MediaSource;
''',
    '''void createMediaPlayerDecodingConfigurationGStreamer(MediaDecodingConfiguration&& configuration, Function<void(MediaCapabilitiesDecodingInfo&&)>&& callback)
{
#if OS(QNX)
    if (bb10MediaCapabilitiesH264OnlyPolicyRejects(configuration)) {
        callback({{ }, WTFMove(configuration)});
        return;
    }
#endif
    bool isMediaSource = configuration.type == MediaDecodingType::MediaSource;
''',
    "MediaCapabilities decoding policy",
)
capabilities_path.write_text(capabilities)
PY

regular_output=$(sha256sum "$regular" | awk '{print $1}')
mse_output=$(sha256sum "$mse" | awk '{print $1}')
capabilities_output=$(sha256sum "$capabilities" | awk '{print $1}')

grep -Fq "$marker" "$regular"
grep -Fq "$marker" "$mse"
grep -Fq "$marker" "$capabilities"
grep -Fq 'bb10H264OnlyPolicyRejects(parameters.type)' "$regular"
grep -Fq 'bb10MSEH264OnlyPolicyRejects(parameters.type)' "$mse"
grep -Fq 'bb10MediaCapabilitiesH264OnlyPolicyRejects(configuration)' "$capabilities"

{
    echo schema=wpe2444-e28-youtube-h264-policy-patch-r1
    echo regular_input_sha256=$expected_regular_sha256
    echo regular_output_sha256=$regular_output
    echo mse_input_sha256=$expected_mse_sha256
    echo mse_output_sha256=$mse_output
    echo capabilities_input_sha256=$expected_capabilities_sha256
    echo capabilities_output_sha256=$capabilities_output
    echo codec_policy=h264-aac-only-when-env-enabled
    echo media_capability_surfaces=canplaytype-mediasource-mediacapabilities
    echo status=pass
} > "$complete"
sync

echo "WPE2444_E28_YOUTUBE_H264_POLICY_PATCH_OK=1 regular_sha256=$regular_output mse_sha256=$mse_output capabilities_sha256=$capabilities_output"
