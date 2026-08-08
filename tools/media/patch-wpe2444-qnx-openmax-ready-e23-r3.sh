#!/usr/bin/env bash
set -euo pipefail

source_root=${1:-${WEBKIT_SOURCE:-/source}}
template_cpp=${2:?MediaPlayerPrivateHolePunch.cpp template is required}
template_header=${3:?MediaPlayerPrivateHolePunch.h template is required}

python3 - "$source_root" "$template_cpp" "$template_header" <<'PY'
from pathlib import Path
import os
import shutil
import sys

root = Path(sys.argv[1])
template_cpp = Path(sys.argv[2])
template_header = Path(sys.argv[3])
holepunch_cpp = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
holepunch_header = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
media_player = root / "Source/WebCore/platform/graphics/MediaPlayer.cpp"

for path in (template_cpp, template_header, holepunch_cpp, holepunch_header, media_player):
    if not path.is_file():
        raise SystemExit(f"missing E23 R3 input: {path}")

r2_selection = "BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R2"
r3_marker = "BB10_WPE2444_QNX_OPENMAX_READY_E23_R3"
r3_selection = "BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R3"

if (r2_selection not in media_player.read_text()
        and r3_selection not in media_player.read_text()):
    raise SystemExit("E23 R3 requires the E23 R2 MediaPlayer source")
if r3_marker not in template_cpp.read_text():
    raise SystemExit("E23 R3 C++ template marker is missing")
if "void prepareToPlay() final;" not in template_header.read_text():
    raise SystemExit("E23 R3 header prepare-to-play contract is missing")


def replace_once(text, old, new, label):
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E23 R3 anchor mismatch {label}: {count}")
    return text.replace(old, new, 1)


def atomic_write(path, text):
    temporary = path.with_name(path.name + f".e23-r3-{os.getpid()}.tmp")
    try:
        temporary.write_text(text)
        os.replace(temporary, path)
    finally:
        if temporary.exists():
            temporary.unlink()


text = media_player.read_text()
if r3_selection not in text:
    text = replace_once(
        text,
        "    // Protect against MediaPlayer being destroyed during a MediaPlayerClient callback.\n"
        "    Ref<MediaPlayer> protectedThis(*this);\n\n"
        "    m_contentType = contentType;",
        "    // Protect against MediaPlayer being destroyed during a MediaPlayerClient callback.\n"
        "    Ref<MediaPlayer> protectedThis(*this);\n\n"
        "    // BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R3: an empty\n"
        "    // parser-created media element must not poison later URL routing.\n"
        "    m_attemptedEngines.clear();\n\n"
        "    m_contentType = contentType;",
        "new URL clears attempted media engines",
    )
    text = replace_once(
        text,
        "    // BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R2: permit a\n"
        "    // direct MP4 URL to select OpenMAX before a response MIME exists.\n"
        "    if (!m_contentType.isEmpty() || !m_url.isEmpty() || MEDIASTREAM || MEDIASOURCE)\n"
        "        engine = nextBestMediaEngine(current);\n\n"
        "    // Exhaust all remaining engines\n"
        "    if (!engine)\n"
        "        engine = nextMediaEngine(current);",
        "    // BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R3: wait for a\n"
        "    // real URL/type/stream before constructing or exhausting engines.\n"
        "    // Otherwise the parser's initial empty <video> marks every backend\n"
        "    // attempted before the actual src attribute is assigned.\n"
        "    const bool hasSelectionContext = !m_contentType.isEmpty()\n"
        "        || !m_url.isEmpty() || MEDIASTREAM || MEDIASOURCE;\n"
        "    if (hasSelectionContext)\n"
        "        engine = nextBestMediaEngine(current);\n\n"
        "    // Exhaust remaining engines only for a concrete media request.\n"
        "    if (!engine && hasSelectionContext)\n"
        "        engine = nextMediaEngine(current);",
        "empty media element selection guard",
    )
    text = replace_once(
        text,
        "    } else {\n"
        "        m_private = NullMediaPlayerPrivate::create(*this);\n"
        "        if (!m_activeEngineIdentifier\n"
        "            && installedMediaEngines().size() > 1\n"
        "            && (nextBestMediaEngine(m_currentMediaEngine) || nextMediaEngine(m_currentMediaEngine)))",
        "    } else {\n"
        "        m_private = NullMediaPlayerPrivate::create(*this);\n"
        "        if (!m_activeEngineIdentifier && hasSelectionContext\n"
        "            && installedMediaEngines().size() > 1\n"
        "            && (nextBestMediaEngine(m_currentMediaEngine) || nextMediaEngine(m_currentMediaEngine)))",
        "empty media element reload guard",
    )

shutil.copyfile(template_cpp, holepunch_cpp)
shutil.copyfile(template_header, holepunch_header)
atomic_write(media_player, text)

checks = {
    "R2 selection parent": media_player.read_text().count(r2_selection) == 0,
    "R3 selection marker": media_player.read_text().count(r3_selection) == 2,
    "attempt reset": media_player.read_text().count("m_attemptedEngines.clear();") == 1,
    "context guard": media_player.read_text().count("const bool hasSelectionContext") == 1,
    "R3 backend marker": holepunch_cpp.read_text().count(r3_marker) == 1,
    "prepare-to-play": holepunch_cpp.read_text().count(
        "MediaPlayerPrivateHolePunch::prepareToPlay()") == 1,
    "preload override": holepunch_header.read_text().count(
        "void setPreload(MediaPlayer::Preload) final;") == 1,
}
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E23 R3 postcondition failed: " + ", ".join(failed))

print("E23_QNX_OPENMAX_READY_R3_PATCH_OK empty_player=deferred "
      "new_load=attempts-cleared preload=auto prepare=play-ready")
PY
