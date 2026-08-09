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
proxy = root / "Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.cpp"

parent_cpp_sha256 = "b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec"
parent_header_sha256 = "6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8"
parent_proxy_sha256 = "a372062e0530c27616cb646bf0d6d325a388c9dd822f562a654e788f4c858b10"
r4_marker = "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4"
r7_marker = "BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7"
r8_marker = "BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def atomic_write(path, data):
    temporary = path.with_name(path.name + f".e23-r8-{os.getpid()}.tmp")
    try:
        temporary.write_bytes(data)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


for path in (cpp, header, media_player, proxy, template_cpp, template_header):
    if not path.is_file():
        raise SystemExit(f"missing E23 R8 input: {path}")

if media_player.read_text().count(r4_marker) != 1:
    raise SystemExit("E23 R8 requires the complete E23 R4 MediaPlayer source")
if cpp.read_text().count(r7_marker) != 1:
    raise SystemExit("E23 R8 requires the complete E23 R7 hole-punch source")
if sha256(cpp) != parent_cpp_sha256:
    raise SystemExit(f"unexpected E23 R8 parent C++ hash: {sha256(cpp)}")
if sha256(header) != parent_header_sha256:
    raise SystemExit(f"unexpected E23 R8 parent header hash: {sha256(header)}")
if sha256(proxy) != parent_proxy_sha256:
    raise SystemExit(f"unexpected E23 R8 parent proxy hash: {sha256(proxy)}")

cpp_text = template_cpp.read_text()
header_text = template_header.read_text()
checks = {
    "R7 parent contract retained": cpp_text.count(r7_marker) == 1,
    "R8 contract": cpp_text.count(r8_marker) == 1,
    "queue wait total": cpp_text.count("queue_wait_us=%llu") == 1,
    "queue wait maximum": cpp_text.count("queue_wait_max_us=%llu") == 1,
    "queue wait samples": cpp_text.count("queue_wait_samples=%llu") == 1,
    "queue wait header metrics": all(value in header_text for value in (
        "m_compositorPostedAtUS", "m_compositorQueueWaitUS",
        "m_compositorQueueWaitMaxUS", "m_compositorQueueWaitSamples")),
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R8 template postcondition failed: " + ", ".join(failed))

proxy_text = proxy.read_text()
proxy_anchor = """    if (!m_compositorThreadUpdateTimer)\n        return false;\n\n    m_compositorThreadUpdateTimer->startOneShot(0_s);\n"""
proxy_replacement = """    if (!m_compositorThreadUpdateTimer)\n        return false;\n\n#if USE(GLIB_EVENT_LOOP) && OS(QNX)\n    // BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8: external\n    // texture imports must run before the ordinary compositor update timer.\n    m_compositorThreadUpdateTimer->setPriority(-10);\n#endif\n    m_compositorThreadUpdateTimer->startOneShot(0_s);\n"""
if proxy_text.count(proxy_anchor) != 1:
    raise SystemExit("E23 R8 proxy priority anchor mismatch")
proxy_text = proxy_text.replace(proxy_anchor, proxy_replacement)
if proxy_text.count(r8_marker) != 1 or proxy_text.count("setPriority(-10)") != 1:
    raise SystemExit("E23 R8 proxy priority postcondition failed")

atomic_write(cpp, template_cpp.read_bytes())
atomic_write(header, template_header.read_bytes())
atomic_write(proxy, proxy_text.encode())

if sha256(cpp) != sha256(template_cpp) or sha256(header) != sha256(template_header):
    raise SystemExit("E23 R8 template copy verification failed")

print("E23_QNX_OPENMAX_COMPOSITOR_PRIORITY_R8_PATCH_OK "
      f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
      f"proxy_sha256={sha256(proxy)} priority=-10 metrics=queue-wait")
PY
