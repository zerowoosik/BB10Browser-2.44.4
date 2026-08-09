#!/usr/bin/env bash
set -euo pipefail

source_root=${1:-${WEBKIT_SOURCE:-/source}}
template_cpp=${2:?MediaPlayerPrivateHolePunch.cpp template is required}
template_header=${3:?MediaPlayerPrivateHolePunch.h template is required}

python3 - "$source_root" "$template_cpp" "$template_header" <<'PY'
from pathlib import Path
import hashlib
import os
import sys

root = Path(sys.argv[1])
template_cpp = Path(sys.argv[2])
template_header = Path(sys.argv[3])
cpp = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
header = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
media_player = root / "Source/WebCore/platform/graphics/MediaPlayer.cpp"

parent_cpp_sha256 = "831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d"
parent_header_sha256 = "19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303"
r4_marker = "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4"
r5_marker = "BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5"
r6_marker = "BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def atomic_write(path, data):
    temporary = path.with_name(path.name + f".e23-r6-{os.getpid()}.tmp")
    try:
        temporary.write_bytes(data)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


for path in (cpp, header, media_player, template_cpp, template_header):
    if not path.is_file():
        raise SystemExit(f"missing E23 R6 input: {path}")

if media_player.read_text().count(r4_marker) != 1:
    raise SystemExit("E23 R6 requires the complete E23 R4 MediaPlayer source")
if cpp.read_text().count(r5_marker) != 1:
    raise SystemExit("E23 R6 requires the complete E23 R5 hole-punch source")
if sha256(cpp) != parent_cpp_sha256:
    raise SystemExit(f"unexpected E23 R6 parent C++ hash: {sha256(cpp)}")
if sha256(header) != parent_header_sha256:
    raise SystemExit(f"unexpected E23 R6 parent header hash: {sha256(header)}")

cpp_text = template_cpp.read_text()
header_text = template_header.read_text()
checks = {
    "R5 parent contract retained": cpp_text.count(r5_marker) == 1,
    "R6 contract": cpp_text.count(r6_marker) == 1,
    "runtime compositor pump": cpp_text.count("BB10_WPE_E23_COMPOSITOR_PUMP") == 1,
    "guarded and legacy modes": all(value in cpp_text for value in (
        '"guarded"', '"legacy"', 'pump=%s')),
    "single pending post": cpp_text.count("m_compositorUploadPending") >= 5,
    "schedule helper": cpp_text.count("scheduleCompositorUpload") >= 3,
    "completion helper": cpp_text.count("completeCompositorUpload") >= 3,
    "weak compositor callback": cpp_text.count("weakThis = WeakPtr { *this }") >= 1,
    "post metric": cpp_text.count("m_compositorPosts") >= 3,
    "callback metric": cpp_text.count("m_compositorCallbacks") >= 3,
    "callback duration metric": cpp_text.count("m_compositorCallbackUS") >= 3,
    "summary metrics": all(value in cpp_text for value in (
        "posts=%llu", "callbacks=%llu", "callback_us=%llu")),
    "header pending state": header_text.count("m_compositorUploadPending") == 1,
    "header post metric": header_text.count("m_compositorPosts") == 1,
    "header callback metric": header_text.count("m_compositorCallbacks") == 1,
    "header duration metric": header_text.count("m_compositorCallbackUS") == 1,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R6 template postcondition failed: " + ", ".join(failed))

atomic_write(cpp, template_cpp.read_bytes())
atomic_write(header, template_header.read_bytes())

if sha256(cpp) != sha256(template_cpp) or sha256(header) != sha256(template_header):
    raise SystemExit("E23 R6 template copy verification failed")

print("E23_QNX_OPENMAX_COMPOSITOR_PUMP_R6_PATCH_OK "
      f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
      "modes=guarded,legacy metrics=posts,callbacks,callback_us")
PY
