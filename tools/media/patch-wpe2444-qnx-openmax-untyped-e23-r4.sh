#!/usr/bin/env bash
set -euo pipefail

source_root=${1:-${WEBKIT_SOURCE:-/source}}

python3 - "$source_root" <<'PY'
from pathlib import Path
import os
import sys

root = Path(sys.argv[1])
media_player = root / "Source/WebCore/platform/graphics/MediaPlayer.cpp"

if not media_player.is_file():
    raise SystemExit(f"missing E23 R4 input: {media_player}")

r3_selection = "BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R3"
r4_marker = "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4"


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E23 R4 anchor mismatch {label}: {count}")
    return text.replace(old, new, 1)


def atomic_write(path, text):
    temporary = path.with_name(path.name + f".e23-r4-{os.getpid()}.tmp")
    try:
        temporary.write_text(text)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


text = media_player.read_text()
if text.count(r3_selection) != 2:
    raise SystemExit("E23 R4 requires the complete E23 R3 MediaPlayer source")

if r4_marker not in text:
    text = replace_once(
        text,
        "    if (parameters.type.isEmpty() && !parameters.isMediaSource && !parameters.isMediaStream)\n"
        "        return nullptr;",
        "    // A parser-created <video> can reach this function before MIME\n"
        "    // inference is available. Keep a concrete URL eligible so the\n"
        "    // URL-aware OpenMAX backend can reserve ordinary direct MP4.\n"
        "    static const char bb10QNXOpenMAXUntypedR4Contract[]\n"
        "        __attribute__((used)) =\n"
        "        \"BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4|contract=v1|\"\n"
        "        \"empty-type=allow-concrete-url|direct-mp4=openmax|\"\n"
        "        \"other-url=gstreamer-fallback\";\n"
        "    (void)bb10QNXOpenMAXUntypedR4Contract[0];\n"
        "    if (parameters.type.isEmpty() && parameters.url.isEmpty()\n"
        "        && !parameters.isMediaSource && !parameters.isMediaStream)\n"
        "        return nullptr;",
        "URL-aware empty type selection",
    )

atomic_write(media_player, text)

checks = {
    "R3 selection parent": media_player.read_text().count(r3_selection) == 2,
    "R4 contract": media_player.read_text().count(r4_marker) == 1,
    "URL-aware guard": media_player.read_text().count(
        "parameters.type.isEmpty() && parameters.url.isEmpty()") == 1,
    "obsolete guard removed": media_player.read_text().count(
        "parameters.type.isEmpty() && !parameters.isMediaSource") == 0,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R4 postcondition failed: " + ", ".join(failed))

print("E23_QNX_OPENMAX_UNTYPED_R4_PATCH_OK "
      "empty_type=concrete-url direct_mp4=openmax fallback=gstreamer")
PY
