#!/usr/bin/env bash
set -euo pipefail

# Keep QNX GStreamer compositor callbacks from retaining a raw player pointer
# across an adaptive-stream/player teardown. MediaPlayerPrivateGStreamer
# already owns an eager WeakPtr factory because samples arrive off-main-thread;
# use that existing lifetime contract and promote the weak pointer to RefPtr on
# the compositor thread before touching the player.

source_root=${1:-${WEBKIT_SOURCE:-/source}}

python3 - "$source_root" <<'PY'
from pathlib import Path
import os
import sys

root = Path(sys.argv[1])
cpp = root / "Source/WebCore/platform/graphics/gstreamer/MediaPlayerPrivateGStreamer.cpp"
if not cpp.is_file():
    raise SystemExit(f"missing WPE 2.44.4 GStreamer source: {cpp}")

marker = "BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21"
text = cpp.read_text()

if marker in text:
    if text.count(marker) != 5:
        raise SystemExit("partial E21 compositor lifetime patch detected")
    if text.count("scheduleUpdateOnCompositorThread([this]") != 1:
        raise SystemExit("E21 marker is present with an unexpected raw callback count")
    print("E21_GSTREAMER_COMPOSITOR_LIFETIME_PATCH_OK already_applied=1")
    raise SystemExit(0)

required_parent = "BB10_WPE2444_QNX_GSTREAMER_FRAME_COALESCE_E11"
if required_parent not in text:
    raise SystemExit("E21 requires the E11 QNX frame scheduler source")


def replace_once(old, new, label):
    global text
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E21 anchor mismatch {label}: {count}")
    text = text.replace(old, new, 1)


replace_once(
    '''void MediaPlayerPrivateGStreamer::pushTextureToCompositor()
{
    GRefPtr<GstSample> sampleForUpload; // BB10_WPE2444_QNX_GSTREAMER_FRAME_COALESCE_E11
''',
    '''void MediaPlayerPrivateGStreamer::pushTextureToCompositor()
{
#if OS(QNX)
    if (isPlayerShuttingDown()) { // BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21
        if (bb10GStreamerFrameTraceEnabled()) {
            fprintf(stderr, "[WEBKIT] BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21 callback=dropped-shutdown\\n");
            fflush(stderr);
        }
        return;
    }
#endif
    GRefPtr<GstSample> sampleForUpload; // BB10_WPE2444_QNX_GSTREAMER_FRAME_COALESCE_E11
''',
    "compositor shutdown guard",
)

replace_once(
    '''            return proxy.scheduleUpdateOnCompositorThread(
                [this] { this->pushTextureToCompositor(); });
''',
    '''            return proxy.scheduleUpdateOnCompositorThread(
                [weakThis = WeakPtr { *this }] { // BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21
                    RefPtr player = weakThis.get();
                    if (!player || player->isPlayerShuttingDown())
                        return;
                    player->pushTextureToCompositor();
                });
''',
    "coalesced compositor callback",
)

replace_once(
    '''void MediaPlayerPrivateGStreamer::triggerRepaint(GRefPtr<GstSample>&& sample)
{
    ASSERT(!isMainThread());

    GstBuffer* buffer = gst_sample_get_buffer(sample.get());
''',
    '''void MediaPlayerPrivateGStreamer::triggerRepaint(GRefPtr<GstSample>&& sample)
{
    ASSERT(!isMainThread());

#if OS(QNX)
    if (isPlayerShuttingDown()) // BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21
        return;
#endif

    GstBuffer* buffer = gst_sample_get_buffer(sample.get());
''',
    "streaming-thread shutdown guard",
)

replace_once(
    '''            [this](TextureMapperPlatformLayerProxyGL& proxy)
            {
                return proxy.scheduleUpdateOnCompositorThread([this] { this->pushTextureToCompositor(); });
            };
''',
    '''            [this](TextureMapperPlatformLayerProxyGL& proxy)
            {
#if OS(QNX)
                return proxy.scheduleUpdateOnCompositorThread(
                    [weakThis = WeakPtr { *this }] { // BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21
                        RefPtr player = weakThis.get();
                        if (!player || player->isPlayerShuttingDown())
                            return;
                        player->pushTextureToCompositor();
                    });
#else
                return proxy.scheduleUpdateOnCompositorThread([this] { this->pushTextureToCompositor(); });
#endif
            };
''',
    "parent fallback compositor callback",
)

if text.count(marker) != 5:
    raise SystemExit(f"E21 marker count mismatch: {text.count(marker)}")
if text.count("scheduleUpdateOnCompositorThread([this]") != 1:
    raise SystemExit("unexpected raw callback count after E21 patch")
if "callback=dropped-shutdown" not in text:
    raise SystemExit("E21 retained diagnostic marker is missing")

temporary = cpp.with_name(cpp.name + f".e21-{os.getpid()}.tmp")
try:
    temporary.write_text(text)
    os.replace(temporary, cpp)
finally:
    if temporary.exists():
        temporary.unlink()

print("E21_GSTREAMER_COMPOSITOR_LIFETIME_PATCH_OK weak_callbacks=2 shutdown_guards=2")
PY
