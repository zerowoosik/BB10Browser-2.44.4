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


def normalized_bytes(path):
    return path.read_text().replace("\r\n", "\n").replace("\r", "\n").encode()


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
cpp_bytes = normalized_bytes(template_cpp)
header_bytes = normalized_bytes(template_header)
cpp_text = cpp_bytes.decode()
header_text = header_bytes.decode()
cpp_sha256 = hashlib.sha256(cpp_bytes).hexdigest()
header_sha256 = hashlib.sha256(header_bytes).hexdigest()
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

current = {
    "cpp": sha256(cpp),
    "header": sha256(header),
    "proxy_cpp": sha256(proxy_cpp),
    "proxy_header": sha256(proxy_header),
}
parent_state = (
    current["cpp"] == parent_cpp_sha256
    and current["header"] == parent_header_sha256
    and current["proxy_cpp"] == parent_proxy_cpp_sha256
    and current["proxy_header"] == parent_proxy_header_sha256
)
final_state = (
    current["cpp"] == cpp_sha256
    and current["header"] == header_sha256
    and current["proxy_cpp"]
        == "a4fbd495d3919df72f6d3a40e7432fcb02219612fbf595771c616239a4aa383b"
    and current["proxy_header"]
        == "50f0b7a0871ecd8884067f5bae732ad4f17ffb25bfc99884bf84965620e45ecb"
)
partial_crlf_state = (
    current["cpp"] == "005aa095e58c922815f06454e5d15e5f0017f9b98ebd70583b3c6bfb7fbd826f"
    and current["header"] == "856f88960dfaef7f00df870463021606e2fb86010893f1839f98c025b19aec67"
    and current["proxy_cpp"]
        == "a4fbd495d3919df72f6d3a40e7432fcb02219612fbf595771c616239a4aa383b"
    and current["proxy_header"]
        == "50f0b7a0871ecd8884067f5bae732ad4f17ffb25bfc99884bf84965620e45ecb"
)
if final_state:
    print("E24_QNX_OPENMAX_HEARTBEAT_R9_PATCH_ALREADY_APPLIED=1")
    raise SystemExit(0)
if not parent_state and not partial_crlf_state:
    raise SystemExit(
        "unexpected E24 R9 source state: "
        + " ".join(f"{name}={digest}" for name, digest in current.items()))

if cpp.read_text().count(r8_marker) != 1:
    raise SystemExit("E24 R9 requires the complete E23 R8 hole-punch source")
if proxy_cpp.read_text().count(r8_marker) != 1:
    raise SystemExit("E24 R9 requires the complete E23 R8 proxy source")

if partial_crlf_state:
    atomic_write(cpp, cpp_bytes)
    atomic_write(header, header_bytes)
    print("E24_QNX_OPENMAX_HEARTBEAT_R9_CRLF_RECOVERY_OK=1")
    print("E24_QNX_OPENMAX_HEARTBEAT_R9_PATCH_OK "
          f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
          f"proxy_cpp_sha256={sha256(proxy_cpp)} "
          f"proxy_header_sha256={sha256(proxy_header)} "
          "priority=-10 heartbeat=poll-ms")
    raise SystemExit(0)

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

atomic_write(cpp, cpp_bytes)
atomic_write(header, header_bytes)
atomic_write(proxy_cpp, proxy_cpp_text.encode())
atomic_write(proxy_header, proxy_header_text.encode())

if sha256(cpp) != cpp_sha256 or sha256(header) != header_sha256:
    raise SystemExit("E24 R9 template copy verification failed")

print("E24_QNX_OPENMAX_HEARTBEAT_R9_PATCH_OK "
      f"cpp_sha256={sha256(cpp)} header_sha256={sha256(header)} "
      f"proxy_cpp_sha256={sha256(proxy_cpp)} "
      f"proxy_header_sha256={sha256(proxy_header)} "
      "priority=-10 heartbeat=poll-ms")
PY
