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

parent_cpp_sha256 = "f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6"
parent_header_sha256 = "b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6"
r4_marker = "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4"
r6_marker = "BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6"
r7_marker = "BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def atomic_write(path, data):
    temporary = path.with_name(path.name + f".e23-r7-{os.getpid()}.tmp")
    try:
        temporary.write_bytes(data)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


for path in (cpp, header, media_player, template_cpp, template_header):
    if not path.is_file():
        raise SystemExit(f"missing E23 R7 input: {path}")

if media_player.read_text().count(r4_marker) != 1:
    raise SystemExit("E23 R7 requires the complete E23 R4 MediaPlayer source")
if cpp.read_text().count(r6_marker) != 1:
    raise SystemExit("E23 R7 requires the complete E23 R6 hole-punch source")
if sha256(cpp) != parent_cpp_sha256:
    raise SystemExit(f"unexpected E23 R7 parent C++ hash: {sha256(cpp)}")
if sha256(header) != parent_header_sha256:
    raise SystemExit(f"unexpected E23 R7 parent header hash: {sha256(header)}")

cpp_text = template_cpp.read_text()
header_text = template_header.read_text()
checks = {
    "R6 parent contract retained": cpp_text.count(r6_marker) == 1,
    "R7 contract": cpp_text.count(r7_marker) == 1,
    "runtime clock": cpp_text.count("BB10_WPE_E23_CLOCK_MODE") == 1,
    "runtime poll": cpp_text.count("BB10_WPE_E23_POLL_MS") == 1,
    "runtime position period": cpp_text.count(
        "BB10_WPE_E23_POSITION_PERIOD_MS") == 1,
    "runtime lateness": cpp_text.count(
        "BB10_WPE_E23_MAX_LATENESS_MS") == 1,
    "runtime window": cpp_text.count("BB10_WPE_E23_WINDOW_MODE") == 1,
    "PTS clock": cpp_text.count("QNXOpenMAXClockMode::PTS") >= 5,
    "OpenMAX clock": cpp_text.count("QNXOpenMAXClockMode::OpenMAX") >= 3,
    "queue clock": cpp_text.count("QNXOpenMAXClockMode::Queue") >= 3,
    "first-frame metric": cpp_text.count("stage=first-frame") == 1,
    "no-frame metric": cpp_text.count("stage=no-frame") == 1,
    "queue EOS": cpp_text.count("stage=queue-eos") == 1,
    "session metrics": all(value in cpp_text for value in (
        "queue_gets=%llu", "position_calls=%llu", "duration_calls=%llu")),
    "header PTS anchor": header_text.count("m_ptsClockAnchorUS") == 1,
    "header poll metric": header_text.count("m_pollCalls") == 1,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R7 template postcondition failed: " + ", ".join(failed))

atomic_write(cpp, template_cpp.read_bytes())
atomic_write(header, template_header.read_bytes())

if sha256(cpp) != sha256(template_cpp) or sha256(header) != sha256(template_header):
    raise SystemExit("E23 R7 template copy verification failed")

print("E23_QNX_OPENMAX_PTS_CLOCK_R7_PATCH_OK "
      f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
      "clock=pts,openmax,queue poll_ms=1,2,4,8,16 "
      "position_period_ms=0..250 window=grouped,standalone")
PY
