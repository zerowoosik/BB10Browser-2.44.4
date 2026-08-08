#!/usr/bin/env bash
set -euo pipefail

source_root=${1:-${WEBKIT_SOURCE:-/source}}
template_cpp=${2:?MediaPlayerPrivateHolePunch.cpp template is required}

python3 - "$source_root" "$template_cpp" <<'PY'
from pathlib import Path
import os
import shutil
import sys

root = Path(sys.argv[1])
template_cpp = Path(sys.argv[2])
holepunch = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
media_player = root / "Source/WebCore/platform/graphics/MediaPlayer.cpp"
gstreamer = root / "Source/WebCore/platform/graphics/gstreamer/MediaPlayerPrivateGStreamer.cpp"

for path in (template_cpp, holepunch, media_player, gstreamer):
    if not path.is_file():
        raise SystemExit(f"missing E23 R2 input: {path}")

r1_marker = "BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23"
r2_marker = "BB10_WPE2444_QNX_OPENMAX_ROUTING_E23_R2"
selection_marker = "BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R2"

if r1_marker not in holepunch.read_text():
    raise SystemExit("E23 R2 requires the E23 R1 source")
if r2_marker not in template_cpp.read_text():
    raise SystemExit("E23 R2 template marker is missing")


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E23 R2 anchor mismatch {label}: {count}")
    return text.replace(old, new, 1)


def atomic_write(path, text):
    temporary = path.with_name(path.name + f".e23-r2-{os.getpid()}.tmp")
    try:
        temporary.write_text(text)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


media_player_text = media_player.read_text()
if selection_marker not in media_player_text:
    media_player_text = replace_once(
        media_player_text,
        "    if (!m_contentType.isEmpty() || MEDIASTREAM || MEDIASOURCE)\n"
        "        engine = nextBestMediaEngine(current);",
        "    // BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R2: permit a\n"
        "    // direct MP4 URL to select OpenMAX before a response MIME exists.\n"
        "    if (!m_contentType.isEmpty() || !m_url.isEmpty() || MEDIASTREAM || MEDIASOURCE)\n"
        "        engine = nextBestMediaEngine(current);",
        "MediaPlayer URL-aware engine selection",
    )

gstreamer_text = gstreamer.read_text()
if "BB10_WPE2444_QNX_OPENMAX_ROUTING_E23" not in gstreamer_text:
    raise SystemExit("E23 R2 requires the E23 R1 GStreamer routing guard")

shutil.copyfile(template_cpp, holepunch)
atomic_write(media_player, media_player_text)

checks = {
    "R1 compositor marker": holepunch.read_text().count(r1_marker) == 1,
    "R2 routing marker": holepunch.read_text().count(r2_marker) == 1,
    "R2 runtime marker": holepunch.read_text().count("BB10_QNX_OPENMAX_E23_R2") >= 2,
    "URL-aware selection": media_player.read_text().count(selection_marker) == 1,
    "GStreamer fallback": gstreamer_text.count("BB10_WPE2444_QNX_OPENMAX_ROUTING_E23") == 1,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R2 postcondition failed: " + ", ".join(failed))

print("E23_QNX_OPENMAX_ROUTING_R2_PATCH_OK direct_mp4=url-aware "
      "typed_mp4=h264-aac fallback=gstreamer")
PY
