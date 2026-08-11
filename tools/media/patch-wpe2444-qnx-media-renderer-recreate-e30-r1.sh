#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-media-renderer-recreate-e30-r1.sh SOURCE_ROOT}

python3 - "$root" <<'PY'
from __future__ import annotations

import hashlib
import os
import sys
from pathlib import Path

root = Path(sys.argv[1])
cpp = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
header = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
complete = root / ".bb10-e30-qnx-media-renderer-recreate-r1-complete"

parent_cpp_sha256 = "8c85cecf8b1bb4cb7838c7bf2af7e111379eda28b1845d64d50e111a109f8675"
parent_header_sha256 = "dcfe6154e6537cdd8dae2933d2fd9253b7e1f27173479ae29bc704f07ae6aa0d"
marker = "BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E30 recreate anchor mismatch label={label} count={count}")
    return text.replace(old, new, 1)


def atomic_write(path: Path, text: str) -> None:
    temporary = path.with_name(path.name + ".e30-new")
    temporary.write_text(text, encoding="utf-8", newline="\n")
    os.chmod(temporary, path.stat().st_mode)
    os.replace(temporary, path)


for required in (cpp, header):
    if not required.is_file():
        raise SystemExit(f"missing E30 source: {required}")

cpp_text = cpp.read_text(encoding="utf-8")
header_text = header.read_text(encoding="utf-8")

already_applied = marker in cpp_text
if already_applied:
    if cpp_text.count(marker) != 1:
        raise SystemExit("E30 recreate marker count is not one")
    if header_text.count("bool m_restartRendererAfterEnd { false };") != 1:
        raise SystemExit("E30 recreate header contract is incomplete")
else:
    actual_cpp_sha256 = digest(cpp)
    actual_header_sha256 = digest(header)
    if actual_cpp_sha256 != parent_cpp_sha256:
        raise SystemExit(
            f"unexpected E30 parent cpp sha256: {actual_cpp_sha256}")
    if actual_header_sha256 != parent_header_sha256:
        raise SystemExit(
            f"unexpected E30 parent header sha256: {actual_header_sha256}")

    cpp_text = replace_once(
        cpp_text,
        "static std::atomic<uint32_t> qnxMediaGeometrySequence { 0 };\n",
        "static const char qnxNativeMediaRecreateContract[] __attribute__((used)) =\n"
        "    \"BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1|contract=v1|\"\n"
        "    \"eos=deferred-renderer-recreate|event-lifetime=next-poll|\"\n"
        "    \"local-media=retained|replay=renderer-recreate|\"\n"
        "    \"javascript-playback-bridge=off\";\n\n"
        "static std::atomic<uint32_t> qnxMediaGeometrySequence { 0 };\n",
        "recreate contract marker",
    )
    cpp_text = replace_once(
        cpp_text,
        "    (void)qnxNativeMediaEOSContract[0];\n",
        "    (void)qnxNativeMediaEOSContract[0];\n"
        "    (void)qnxNativeMediaRecreateContract[0];\n",
        "recreate contract retention",
    )

    header_text = replace_once(
        header_text,
        "    bool finishDownloadIfNeeded();\n"
        "    void destroyRenderer();\n",
        "    bool finishDownloadIfNeeded();\n"
        "    void releaseRendererContext();\n"
        "    bool applyPendingRestartSeek();\n"
        "    bool recreateRendererAfterEnd();\n"
        "    void destroyRenderer();\n",
        "recreate helper declarations",
    )
    header_text = replace_once(
        header_text,
        "    bool m_endReached { false };\n",
        "    bool m_endReached { false };\n"
        "    bool m_restartRendererAfterEnd { false };\n"
        "    bool m_restartSeekPending { false };\n"
        "    double m_restartSeekTime { 0 };\n",
        "recreate state storage",
    )

    attempt_begin = cpp_text.index(
        "bool MediaPlayerPrivateHolePunch::createRendererAttempt(")
    attempt_end = cpp_text.index(
        "bool MediaPlayerPrivateHolePunch::finishDownloadIfNeeded()",
        attempt_begin,
    )
    attempt_text = cpp_text[attempt_begin:attempt_end]
    if attempt_text.count("            destroyRenderer();\n") != 5:
        raise SystemExit("E30 createRendererAttempt cleanup count mismatch")
    attempt_text = attempt_text.replace(
        "            destroyRenderer();\n",
        "            releaseRendererContext();\n",
    )
    cpp_text = cpp_text[:attempt_begin] + attempt_text + cpp_text[attempt_end:]

    old_destroy = """void MediaPlayerPrivateHolePunch::destroyRenderer()
{
    m_pollTimer.stop();
    publishHiddenGeometry();
    if (m_context) {
        mmr_stop(m_context);
        mmr_context_destroy(m_context);
        m_context = nullptr;
    }
    m_videoOutputID = -1;
    m_audioOutputID = -1;
    m_windowID = { };
    m_paused = true;
    m_seeking = false;
    m_endReached = false;
    resetDownload();
}
"""
    new_destroy = """void MediaPlayerPrivateHolePunch::releaseRendererContext()
{
    m_pollTimer.stop();
    publishHiddenGeometry();
    if (m_context) {
        mmr_stop(m_context);
        mmr_context_destroy(m_context);
        m_context = nullptr;
    }
    m_videoOutputID = -1;
    m_audioOutputID = -1;
    m_windowID = { };
    m_paused = true;
    m_seeking = false;
}

bool MediaPlayerPrivateHolePunch::applyPendingRestartSeek()
{
    if (!m_restartSeekPending)
        return true;
    if (!m_context)
        return false;
    if (m_restartSeekTime <= 0) {
        m_restartSeekPending = false;
        m_currentTime = 0;
        m_seeking = false;
        return true;
    }
    char milliseconds[32];
    if (std::snprintf(milliseconds, sizeof(milliseconds), "%.0f",
            m_restartSeekTime * 1000.0)
            >= static_cast<int>(sizeof(milliseconds))
        || mmr_seek(m_context, milliseconds))
        return false;
    m_currentTime = m_restartSeekTime;
    m_restartSeekPending = false;
    m_seeking = true;
    return true;
}

bool MediaPlayerPrivateHolePunch::recreateRendererAfterEnd()
{
    bool useLocalMedia = m_localMediaPath[0]
        && !access(m_localMediaPath, R_OK);
    bool shouldPlay = m_playWhenReady;
    bool hadPendingSeek = m_restartSeekPending;
    bool attached = false;

    m_restartRendererAfterEnd = false;
    releaseRendererContext();
    if (useLocalMedia) {
        char inputURI[sizeof(m_localMediaPath) + 16];
        if (std::snprintf(inputURI, sizeof(inputURI), "file://%s",
                m_localMediaPath) < static_cast<int>(sizeof(inputURI)))
            attached = createRendererAttempt(inputURI, false);
    } else
        attached = createRenderer();
    if (!attached)
        return false;

    m_playWhenReady = shouldPlay;
    if (m_context && (!applyPendingRestartSeek()
            || (shouldPlay && mmr_play(m_context)))) {
        releaseRendererContext();
        return false;
    }
    if (!hadPendingSeek)
        m_currentTime = 0;
    m_endReached = false;
    m_paused = !shouldPlay;
    m_pollTimer.startRepeating(20_ms);
    std::fprintf(stderr,
        "BB10_QNX_NATIVE_MEDIA stage=eos-recreate status=%s input=%s\\n",
        m_context ? "pass" : "pending",
        useLocalMedia ? "local" : "url");
    std::fflush(stderr);
    return true;
}

void MediaPlayerPrivateHolePunch::destroyRenderer()
{
    releaseRendererContext();
    m_endReached = false;
    m_restartRendererAfterEnd = false;
    m_restartSeekPending = false;
    m_restartSeekTime = 0;
    resetDownload();
}
"""
    cpp_text = replace_once(
        cpp_text, old_destroy, new_destroy, "renderer context separation")

    cpp_text = replace_once(
        cpp_text,
        "void MediaPlayerPrivateHolePunch::pollRenderer()\n"
        "{\n"
        "    if (m_downloadPending) {\n",
        "void MediaPlayerPrivateHolePunch::pollRenderer()\n"
        "{\n"
        "    if (m_restartRendererAfterEnd) {\n"
        "        RefPtr player = m_player.get();\n"
        "        if (!recreateRendererAfterEnd()) {\n"
        "            m_playWhenReady = false;\n"
        "            m_paused = true;\n"
        "            m_endReached = false;\n"
        "            setNetworkState(MediaPlayer::NetworkState::DecodeError);\n"
        "            publishHiddenGeometry();\n"
        "            m_pollTimer.stop();\n"
        "            std::fprintf(stderr,\n"
        "                \"BB10_QNX_NATIVE_MEDIA stage=eos-recreate status=fail\\n\");\n"
        "            std::fflush(stderr);\n"
        "            if (player) {\n"
        "                player->playbackStateChanged();\n"
        "                player->timeChanged();\n"
        "            }\n"
        "            return;\n"
        "        }\n"
        "        if (player) {\n"
        "            player->timeChanged();\n"
        "            player->playbackStateChanged();\n"
        "        }\n"
        "        if (m_downloadPending || !m_context)\n"
        "            return;\n"
        "    }\n"
        "    if (m_downloadPending) {\n",
        "deferred recreate poll",
    )

    old_loop = """                if (looping) {
                    bool restartFailed = mmr_seek(m_context, "0")
                        || mmr_speed_set(m_context, 1000);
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
"""
    new_loop = """                if (looping) {
                    // mm-renderer reports a successful seek on an ended
                    // context but produces no more Screen posts. Leave the
                    // event-owned context alive until this poll returns and
                    // recreate it on the next timer tick.
                    m_restartRendererAfterEnd = true;
                    m_endReached = false;
                    m_paused = false;
                    m_playWhenReady = true;
                    m_restartSeekPending = false;
                    m_restartSeekTime = 0;
                    std::fprintf(stderr,
                        "BB10_QNX_NATIVE_MEDIA stage=eos-loop status=scheduled\\n");
                    std::fflush(stderr);
                    return;
                }
"""
    cpp_text = replace_once(
        cpp_text, old_loop, new_loop, "deferred loop recreation")

    old_play = """void MediaPlayerPrivateHolePunch::play()
{
#if USE(QNX_OPENMAX_VIDEO)
    bool rendererAlreadyExisted = m_context;
    if (!createRenderer()) {
        m_paused = true;
        setNetworkState(MediaPlayer::NetworkState::DecodeError);
        return;
    }
    m_playWhenReady = true;
    if (m_context && (rendererAlreadyExisted
            ? mmr_speed_set(m_context, 1000)
            : mmr_play(m_context))) {
        m_paused = true;
        setNetworkState(MediaPlayer::NetworkState::DecodeError);
        return;
    }
    m_paused = false;
    m_endReached = false;
    m_readyState = MediaPlayer::ReadyState::HaveEnoughData;
    setNetworkState(MediaPlayer::NetworkState::Loaded);
    m_pollTimer.startRepeating(20_ms);
#else
    m_paused = false;
#endif
    if (auto player = m_player.get()) {
        player->readyStateChanged();
        player->playbackStateChanged();
    }
}
"""
    new_play = """void MediaPlayerPrivateHolePunch::play()
{
#if USE(QNX_OPENMAX_VIDEO)
    if (m_endReached || m_restartRendererAfterEnd) {
        if (m_endReached) {
            m_restartSeekPending = false;
            m_restartSeekTime = 0;
        }
        m_restartRendererAfterEnd = true;
        m_playWhenReady = true;
        m_paused = false;
        m_endReached = false;
        m_pollTimer.startRepeating(20_ms);
    } else {
        bool rendererAlreadyExisted = m_context;
        if (!createRenderer()) {
            m_paused = true;
            setNetworkState(MediaPlayer::NetworkState::DecodeError);
            return;
        }
        m_playWhenReady = true;
        if (m_context && (rendererAlreadyExisted
                ? mmr_speed_set(m_context, 1000)
                : mmr_play(m_context))) {
            m_paused = true;
            setNetworkState(MediaPlayer::NetworkState::DecodeError);
            return;
        }
        m_paused = false;
        m_endReached = false;
        m_readyState = MediaPlayer::ReadyState::HaveEnoughData;
        setNetworkState(MediaPlayer::NetworkState::Loaded);
        m_pollTimer.startRepeating(20_ms);
    }
#else
    m_paused = false;
#endif
    if (auto player = m_player.get()) {
        player->readyStateChanged();
        player->playbackStateChanged();
    }
}
"""
    cpp_text = replace_once(
        cpp_text, old_play, new_play, "replay recreation")

    cpp_text = replace_once(
        cpp_text,
        "    m_playWhenReady = false;\n"
        "    if (m_context)\n"
        "        mmr_speed_set(m_context, 0);\n",
        "    m_playWhenReady = false;\n"
        "    if (m_restartRendererAfterEnd) {\n"
        "        m_restartRendererAfterEnd = false;\n"
        "        m_endReached = true;\n"
        "    }\n"
        "    if (m_context)\n"
        "        mmr_speed_set(m_context, 0);\n",
        "pause cancels pending recreation",
    )

    cpp_text = replace_once(
        cpp_text,
        "    m_seeking = true;\n"
        "    if (mmr_seek(m_context, milliseconds)) {\n",
        "    if (m_endReached || m_restartRendererAfterEnd) {\n"
        "        m_restartRendererAfterEnd = true;\n"
        "        m_restartSeekTime = seconds;\n"
        "        m_restartSeekPending = seconds > 0;\n"
        "        m_endReached = false;\n"
        "        m_currentTime = seconds;\n"
        "        m_seeking = m_restartSeekPending;\n"
        "        m_pollTimer.startRepeating(20_ms);\n"
        "        return;\n"
        "    }\n"
        "    m_seeking = true;\n"
        "    if (mmr_seek(m_context, milliseconds)) {\n",
        "ended seek schedules recreation",
    )

    cpp_text = replace_once(
        cpp_text,
        "        return false;\n"
        "    }\n"
        "    if (m_playWhenReady && mmr_play(m_context)) {\n",
        "        return false;\n"
        "    }\n"
        "    if (!applyPendingRestartSeek()) {\n"
        "        destroyRenderer();\n"
        "        setNetworkState(MediaPlayer::NetworkState::DecodeError);\n"
        "        return false;\n"
        "    }\n"
        "    if (m_playWhenReady && mmr_play(m_context)) {\n",
        "downloaded replay applies pending seek",
    )

    atomic_write(cpp, cpp_text)
    atomic_write(header, header_text)

checks = {
    "marker": cpp.read_text(encoding="utf-8").count(marker) == 1,
    "helper declaration": header.read_text(encoding="utf-8").count(
        "bool recreateRendererAfterEnd();") == 1,
    "restart storage": header.read_text(encoding="utf-8").count(
        "bool m_restartRendererAfterEnd { false };") == 1,
    "restart seek storage": header.read_text(encoding="utf-8").count(
        "bool m_restartSeekPending { false };") == 1,
    "scheduled loop": cpp.read_text(encoding="utf-8").count(
        "stage=eos-loop status=scheduled") == 1,
    "recreate pass": cpp.read_text(encoding="utf-8").count(
        "stage=eos-recreate status=%s") == 1,
    "recreate failure": cpp.read_text(encoding="utf-8").count(
        "stage=eos-recreate status=fail") == 1,
    "retired false pass": "stage=eos-loop status=pass" not in
        cpp.read_text(encoding="utf-8"),
    "retired ended seek": "mmr_seek(m_context, \"0\")" not in
        cpp.read_text(encoding="utf-8"),
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E30 recreate postcondition failed: " + ", ".join(failed))

cpp_sha256 = digest(cpp)
header_sha256 = digest(header)
complete.write_text(
    "schema=wpe2444-e30-qnx-media-renderer-recreate-r1\n"
    f"parent_cpp_sha256={parent_cpp_sha256}\n"
    f"parent_header_sha256={parent_header_sha256}\n"
    f"cpp_output_sha256={cpp_sha256}\n"
    f"header_output_sha256={header_sha256}\n"
    "status=pass\n",
    encoding="ascii",
    newline="\n",
)
print(
    "E30_QNX_MEDIA_RENDERER_RECREATE_PATCH_OK "
    f"cpp_sha256={cpp_sha256} header_sha256={header_sha256} "
    f"already_applied={1 if already_applied else 0}"
)
PY
