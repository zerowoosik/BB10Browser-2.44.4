#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-media-eos-lifecycle-e29-r1.sh SOURCE_ROOT}

python3 - "$root" <<'PY'
from __future__ import annotations

import hashlib
import os
import sys
from pathlib import Path

root = Path(sys.argv[1])
cpp = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
header = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
complete = root / ".bb10-e29-qnx-media-eos-lifecycle-r1-complete"

parent_cpp_sha256 = "cf7b864282aca5171eca1287a86c426250e83fc2398e08a7d5fef2849c4c562b"
parent_header_sha256 = "b463650e6d79c91848d531514f1335465cec607e157abc6bc20c20d3efea1086"
marker = "BB10_WPE2444_QNX_MEDIA_EOS_E29_R1"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E29 EOS anchor mismatch label={label} count={count}")
    return text.replace(old, new, 1)


def atomic_write(path: Path, text: str) -> None:
    temporary = path.with_name(path.name + ".e29-new")
    temporary.write_text(text, encoding="utf-8", newline="\n")
    os.chmod(temporary, path.stat().st_mode)
    os.replace(temporary, path)


for required in (cpp, header):
    if not required.is_file():
        raise SystemExit(f"missing E29 source: {required}")

cpp_text = cpp.read_text(encoding="utf-8")
header_text = header.read_text(encoding="utf-8")

already_applied = marker in cpp_text
if already_applied:
    if cpp_text.count(marker) != 1:
        raise SystemExit("E29 EOS marker count is not one")
    if header_text.count("bool ended() const final { return m_endReached; }") != 1:
        raise SystemExit("E29 EOS header contract is incomplete")
else:
    actual_cpp_sha256 = digest(cpp)
    actual_header_sha256 = digest(header)
    if actual_cpp_sha256 != parent_cpp_sha256:
        raise SystemExit(
            f"unexpected E29 parent cpp sha256: {actual_cpp_sha256}")
    if actual_header_sha256 != parent_header_sha256:
        raise SystemExit(
            f"unexpected E29 parent header sha256: {actual_header_sha256}")

    cpp_text = replace_once(
        cpp_text,
        "static std::atomic<uint32_t> qnxMediaGeometrySequence { 0 };\n",
        "static const char qnxNativeMediaEOSContract[] __attribute__((used)) =\n"
        "    \"BB10_WPE2444_QNX_MEDIA_EOS_E29_R1|contract=v1|\"\n"
        "    \"eos=html-media-ended|loop=seek-zero-resume|\"\n"
        "    \"source-transition=renderer-reload|last-frame=retained|\"\n"
        "    \"javascript-playback-bridge=off\";\n\n"
        "static std::atomic<uint32_t> qnxMediaGeometrySequence { 0 };\n",
        "EOS contract marker",
    )
    cpp_text = replace_once(
        cpp_text,
        "    (void)qnxNativeMediaContract[0];\n",
        "    (void)qnxNativeMediaContract[0];\n"
        "    (void)qnxNativeMediaEOSContract[0];\n",
        "EOS contract retention",
    )
    cpp_text = replace_once(
        cpp_text,
        "    destroyRenderer();\n"
        "    m_url = url;\n",
        "    destroyRenderer();\n"
        "    m_url = url;\n"
        "    m_endReached = false;\n",
        "load clears EOS",
    )
    cpp_text = replace_once(
        cpp_text,
        "    destroyRenderer();\n"
        "    m_url = { };\n",
        "    destroyRenderer();\n"
        "    m_url = { };\n"
        "    m_endReached = false;\n",
        "cancel clears EOS",
    )
    cpp_text = replace_once(
        cpp_text,
        "    m_paused = true;\n"
        "    m_seeking = false;\n"
        "    resetDownload();\n",
        "    m_paused = true;\n"
        "    m_seeking = false;\n"
        "    m_endReached = false;\n"
        "    resetDownload();\n",
        "renderer teardown clears EOS",
    )

    old_error_block = """        if (event->type == MMR_EVENT_ERROR) {
            unsigned errorCode = static_cast<unsigned>(
                event->details.error.info.error_code);
            m_paused = true;
            if (auto player = m_player.get()) {
                player->playbackStateChanged();
                player->timeChanged();
            }
            if (errorCode == MMR_ERROR_NONE) {
                if (m_duration <= 0 || !std::isfinite(m_duration)) {
                    m_duration = m_currentTime;
                    if (auto player = m_player.get())
                        player->durationChanged();
                }
            } else
                setNetworkState(MediaPlayer::NetworkState::DecodeError);
            publishHiddenGeometry();
            m_pollTimer.stop();
            return;
        }
"""
    new_error_block = """        if (event->type == MMR_EVENT_ERROR) {
            unsigned errorCode = static_cast<unsigned>(
                event->details.error.info.error_code);
            RefPtr player = m_player.get();
            if (errorCode == MMR_ERROR_NONE) {
                bool looping = player && player->isLooping();
                if (m_duration <= 0 || !std::isfinite(m_duration)) {
                    m_duration = m_currentTime;
                    if (player)
                        player->durationChanged();
                }
                if (std::isfinite(m_duration) && m_duration > 0)
                    m_currentTime = m_duration;
                m_endReached = true;
                std::fprintf(stderr,
                    "BB10_QNX_NATIVE_MEDIA stage=eos status=observed position_ms=%.0f duration_ms=%.0f looping=%d\\n",
                    m_currentTime * 1000.0, m_duration * 1000.0,
                    looping ? 1 : 0);
                std::fflush(stderr);

                if (looping) {
                    bool restartFailed = mmr_seek(m_context, "0")
                        || (mmr_speed_set(m_context, 1000)
                            && mmr_play(m_context));
                    if (restartFailed) {
                        m_playWhenReady = false;
                        m_paused = true;
                        setNetworkState(MediaPlayer::NetworkState::DecodeError);
                        publishHiddenGeometry();
                        m_pollTimer.stop();
                        std::fprintf(stderr,
                            "BB10_QNX_NATIVE_MEDIA stage=eos-loop status=fail\\n");
                        std::fflush(stderr);
                        if (player) {
                            player->playbackStateChanged();
                            player->timeChanged();
                        }
                        return;
                    }
                    m_currentTime = 0;
                    m_seeking = true;
                    m_endReached = false;
                    m_paused = false;
                    m_playWhenReady = true;
                    pushNextHolePunchBuffer();
                    if (player) {
                        player->timeChanged();
                        player->playbackStateChanged();
                    }
                    std::fprintf(stderr,
                        "BB10_QNX_NATIVE_MEDIA stage=eos-loop status=pass\\n");
                    std::fflush(stderr);
                    return;
                }

                m_playWhenReady = false;
                m_paused = true;
                if (player) {
                    player->playbackStateChanged();
                    player->timeChanged();
                }
                // Retain the last decoded frame. A later src/load transition
                // owns renderer teardown and publishes hidden geometry.
                m_pollTimer.stop();
                return;
            }

            m_endReached = false;
            m_playWhenReady = false;
            m_paused = true;
            setNetworkState(MediaPlayer::NetworkState::DecodeError);
            if (player) {
                player->playbackStateChanged();
                player->timeChanged();
            }
            std::fprintf(stderr,
                "BB10_QNX_NATIVE_MEDIA stage=renderer-error status=fail code=%u\\n",
                errorCode);
            std::fflush(stderr);
            publishHiddenGeometry();
            m_pollTimer.stop();
            return;
        }
"""
    cpp_text = replace_once(
        cpp_text, old_error_block, new_error_block, "EOS event handling")

    cpp_text = replace_once(
        cpp_text,
        "    m_paused = false;\n"
        "    m_readyState = MediaPlayer::ReadyState::HaveEnoughData;\n",
        "    m_paused = false;\n"
        "    m_endReached = false;\n"
        "    m_readyState = MediaPlayer::ReadyState::HaveEnoughData;\n",
        "play clears EOS",
    )
    cpp_text = replace_once(
        cpp_text,
        "    m_seeking = true;\n"
        "    if (mmr_seek(m_context, milliseconds)) {\n"
        "        m_seeking = false;\n"
        "        return;\n"
        "    }\n"
        "    m_currentTime = seconds;\n",
        "    m_seeking = true;\n"
        "    if (mmr_seek(m_context, milliseconds)) {\n"
        "        m_seeking = false;\n"
        "        return;\n"
        "    }\n"
        "    m_endReached = false;\n"
        "    m_currentTime = seconds;\n"
        "    m_pollTimer.startRepeating(20_ms);\n",
        "seek restarts EOS polling",
    )

    header_text = replace_once(
        header_text,
        "    bool paused() const final { return m_paused; }\n",
        "    bool paused() const final { return m_paused; }\n"
        "    bool ended() const final { return m_endReached; }\n",
        "ended state interface",
    )
    header_text = replace_once(
        header_text,
        "    bool m_pageVisible { true };\n"
        "    bool m_seeking { false };\n",
        "    bool m_pageVisible { true };\n"
        "    bool m_seeking { false };\n"
        "    bool m_endReached { false };\n",
        "ended state storage",
    )

    atomic_write(cpp, cpp_text)
    atomic_write(header, header_text)

checks = {
    "marker": cpp.read_text(encoding="utf-8").count(marker) == 1,
    "ended interface": header.read_text(encoding="utf-8").count(
        "bool ended() const final { return m_endReached; }") == 1,
    "ended storage": header.read_text(encoding="utf-8").count(
        "bool m_endReached { false };") == 1,
    "loop pass": cpp.read_text(encoding="utf-8").count(
        "stage=eos-loop status=pass") == 1,
    "loop failure": cpp.read_text(encoding="utf-8").count(
        "stage=eos-loop status=fail") == 1,
    "renderer error": cpp.read_text(encoding="utf-8").count(
        "stage=renderer-error status=fail") == 1,
    "seek polling": cpp.read_text(encoding="utf-8").count(
        "m_pollTimer.startRepeating(20_ms);") == 2,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E29 EOS postcondition failed: " + ", ".join(failed))

cpp_sha256 = digest(cpp)
header_sha256 = digest(header)
complete.write_text(
    "schema=wpe2444-e29-qnx-media-eos-lifecycle-r1\n"
    f"parent_cpp_sha256={parent_cpp_sha256}\n"
    f"parent_header_sha256={parent_header_sha256}\n"
    f"cpp_output_sha256={cpp_sha256}\n"
    f"header_output_sha256={header_sha256}\n"
    "status=pass\n",
    encoding="ascii",
    newline="\n",
)
print(
    "E29_QNX_MEDIA_EOS_LIFECYCLE_PATCH_OK "
    f"cpp_sha256={cpp_sha256} header_sha256={header_sha256} "
    f"already_applied={1 if already_applied else 0}"
)
PY
