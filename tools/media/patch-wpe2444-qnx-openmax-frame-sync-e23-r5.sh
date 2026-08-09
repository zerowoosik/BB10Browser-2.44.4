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

parent_cpp_sha256 = "74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db"
parent_header_sha256 = "6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937"
r4_marker = "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4"
r5_marker = "BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def atomic_write(path, data):
    temporary = path.with_name(path.name + f".e23-r5-{os.getpid()}.tmp")
    try:
        temporary.write_bytes(data)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


for path in (cpp, header, media_player, template_cpp, template_header):
    if not path.is_file():
        raise SystemExit(f"missing E23 R5 input: {path}")

if media_player.read_text().count(r4_marker) != 1:
    raise SystemExit("E23 R5 requires the complete E23 R4 MediaPlayer source")
if sha256(cpp) != parent_cpp_sha256:
    raise SystemExit(f"unexpected E23 R5 parent C++ hash: {sha256(cpp)}")
if sha256(header) != parent_header_sha256:
    raise SystemExit(f"unexpected E23 R5 parent header hash: {sha256(header)}")

cpp_text = template_cpp.read_text()
header_text = template_header.read_text()
checks = {
    "R5 contract": cpp_text.count(r5_marker) == 1,
    "runtime frame sync": cpp_text.count("BB10_WPE_E23_FRAME_SYNC") == 1,
    "runtime repaint": cpp_text.count("BB10_WPE_E23_PLAYER_REPAINT") == 1,
    "finish mode": cpp_text.count("QNXOpenMAXFrameSyncMode::Finish") >= 2,
    "flush mode": cpp_text.count("QNXOpenMAXFrameSyncMode::Flush") >= 2,
    "none mode": cpp_text.count("QNXOpenMAXFrameSyncMode::None") >= 2,
    "uploaded metric": cpp_text.count("m_uploadedFrames") >= 4,
    "header uploaded metric": header_text.count("m_uploadedFrames") == 1,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R5 template postcondition failed: " + ", ".join(failed))

atomic_write(cpp, template_cpp.read_bytes())
atomic_write(header, template_header.read_bytes())

if sha256(cpp) != sha256(template_cpp) or sha256(header) != sha256(template_header):
    raise SystemExit("E23 R5 template copy verification failed")

print("E23_QNX_OPENMAX_FRAME_SYNC_R5_PATCH_OK "
      f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
      "modes=finish,flush,none repaint=on,off metrics=uploaded")
PY
