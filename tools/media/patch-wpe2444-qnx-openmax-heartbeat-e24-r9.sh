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
proxy_cpp = root / "Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.cpp"
proxy_header = root / "Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.h"

parent_cpp_sha256 = "e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175"
parent_header_sha256 = "b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31"
parent_proxy_cpp_sha256 = "f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578"
parent_proxy_header_sha256 = "b4a9632ef1991428f353481d0244be9a17a589fb56fadc0681ff844077adb377"
r4_marker = "BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4"
r8_marker = "BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8"
r9_marker = "BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9"


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def atomic_write(path, data):
    temporary = path.with_name(path.name + f".e24-r9-{os.getpid()}.tmp")
    try:
        temporary.write_bytes(data)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


for path in (cpp, header, media_player, proxy_cpp, proxy_header,
             template_cpp, template_header):
    if not path.is_file():
        raise SystemExit(f"missing E24 R9 input: {path}")

if media_player.read_text().count(r4_marker) != 1:
    raise SystemExit("E24 R9 requires the complete E23 R4 MediaPlayer source")
if cpp.read_text().count(r8_marker) != 1:
    raise SystemExit("E24 R9 requires the complete E23 R8 hole-punch source")
if proxy_cpp.read_text().count(r8_marker) != 1:
    raise SystemExit("E24 R9 requires the complete E23 R8 proxy source")
expected = (
    (cpp, parent_cpp_sha256, "C++"),
    (header, parent_header_sha256, "header"),
    (proxy_cpp, parent_proxy_cpp_sha256, "proxy C++"),
    (proxy_header, parent_proxy_header_sha256, "proxy header"),
)
for path, digest, label in expected:
    if sha256(path) != digest:
        raise SystemExit(
            f"unexpected E24 R9 parent {label} hash: {sha256(path)}")

cpp_text = template_cpp.read_text()
header_text = template_header.read_text()
checks = {
    "R8 parent contract retained": cpp_text.count(r8_marker) == 1,
    "R9 contract": cpp_text.count(r9_marker) == 1,
    "heartbeat summary": all(value in cpp_text for value in (
        "heartbeat_ms=%u", "heartbeat_posts=%llu",
        "empty_callbacks=%llu")),
    "delayed compositor call":
        "Seconds { static_cast<double>(delayMilliseconds) / 1000.0 }"
        in cpp_text,
    "heartbeat header state": all(value in header_text for value in (
        "m_compositorHeartbeatPosts", "m_compositorEmptyCallbacks",
        "m_compositorHeartbeatActive")),
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit(
        "E24 R9 template postcondition failed: " + ", ".join(failed))

proxy_header_text = proxy_header.read_text()
header_anchor = (
    "    bool scheduleUpdateOnCompositorThread(Function<void()>&&);\n")
header_replacement = (
    "    bool scheduleUpdateOnCompositorThread(Function<void()>&&);\n"
    "    bool scheduleUpdateOnCompositorThread(Function<void()>&&, Seconds);\n")
if proxy_header_text.count(header_anchor) != 1:
    raise SystemExit("E24 R9 proxy header overload anchor mismatch")
proxy_header_text = proxy_header_text.replace(
    header_anchor, header_replacement)

proxy_cpp_text = proxy_cpp.read_text()
cpp_anchor = """bool TextureMapperPlatformLayerProxyGL::scheduleUpdateOnCompositorThread(Function<void()>&& updateFunction)
{
    Locker locker { m_lock };
    m_compositorThreadUpdateFunction = WTFMove(updateFunction);

    if (!m_compositorThreadUpdateTimer)
        return false;

#if USE(GLIB_EVENT_LOOP) && OS(QNX)
    // BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8: external
    // texture imports must run before the ordinary compositor update timer.
    m_compositorThreadUpdateTimer->setPriority(-10);
#endif
    m_compositorThreadUpdateTimer->startOneShot(0_s);
    return true;
}
"""
cpp_replacement = """bool TextureMapperPlatformLayerProxyGL::scheduleUpdateOnCompositorThread(Function<void()>&& updateFunction)
{
    return scheduleUpdateOnCompositorThread(WTFMove(updateFunction), 0_s);
}

bool TextureMapperPlatformLayerProxyGL::scheduleUpdateOnCompositorThread(Function<void()>&& updateFunction, Seconds delay)
{
    Locker locker { m_lock };
    m_compositorThreadUpdateFunction = WTFMove(updateFunction);

    if (!m_compositorThreadUpdateTimer)
        return false;

#if USE(GLIB_EVENT_LOOP) && OS(QNX)
    // BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8: external
    // texture imports must run before the ordinary compositor update timer.
    m_compositorThreadUpdateTimer->setPriority(-10);
#endif
    // BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9: retain one delayed
    // compositor callback between decoded frames without restarting it from
    // the WebCore main thread.
    m_compositorThreadUpdateTimer->startOneShot(delay);
    return true;
}
"""
if proxy_cpp_text.count(cpp_anchor) != 1:
    raise SystemExit("E24 R9 delayed proxy method anchor mismatch")
proxy_cpp_text = proxy_cpp_text.replace(cpp_anchor, cpp_replacement)
if (proxy_cpp_text.count(r8_marker) != 1
        or proxy_cpp_text.count(r9_marker) != 1
        or proxy_cpp_text.count("startOneShot(delay)") != 1
        or proxy_header_text.count(
            "scheduleUpdateOnCompositorThread(Function<void()>&&, Seconds)")
            != 1):
    raise SystemExit("E24 R9 proxy delayed scheduling postcondition failed")

atomic_write(cpp, template_cpp.read_bytes())
atomic_write(header, template_header.read_bytes())
atomic_write(proxy_cpp, proxy_cpp_text.encode())
atomic_write(proxy_header, proxy_header_text.encode())

if sha256(cpp) != sha256(template_cpp) or sha256(header) != sha256(template_header):
    raise SystemExit("E24 R9 template copy verification failed")

print("E24_QNX_OPENMAX_HEARTBEAT_R9_PATCH_OK "
      f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
      f"proxy_cpp_sha256={sha256(proxy_cpp)} "
      f"proxy_header_sha256={sha256(proxy_header)} "
      "priority=-10 heartbeat=poll-ms")
PY
