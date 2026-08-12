#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-native-media-alpha-clear-e32-r1.sh SOURCE_ROOT}

python3 - "$root" <<'PY'
from __future__ import annotations

import hashlib
import os
import sys
from pathlib import Path

root = Path(sys.argv[1])
cpp = root / (
    "Source/WebKit/Shared/CoordinatedGraphics/threadedcompositor/"
    "ThreadedCompositor.cpp"
)
complete = root / ".bb10-e32-qnx-native-media-alpha-clear-r1-complete"

parent_cpp_sha256 = "e938bdc0ce16ddb8e414e5126ba703c831d5dc44083323df849b29401a321aa6"
marker = "BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1"
knob = "BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR"


def digest(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E32 alpha-clear anchor mismatch label={label} count={count}")
    return text.replace(old, new, 1)


def atomic_write(path: Path, text: str) -> None:
    temporary = path.with_name(path.name + ".e32-new")
    temporary.write_text(text, encoding="utf-8", newline="\n")
    os.chmod(temporary, path.stat().st_mode)
    os.replace(temporary, path)


if not cpp.is_file():
    raise SystemExit(f"missing E32 source: {cpp}")

cpp_text = cpp.read_text(encoding="utf-8")
already_applied = marker in cpp_text
if already_applied:
    if cpp_text.count(marker) != 1 or cpp_text.count(knob) != 2:
        raise SystemExit("E32 alpha-clear contract is incomplete or duplicated")
else:
    actual_cpp_sha256 = digest(cpp)
    if actual_cpp_sha256 != parent_cpp_sha256:
        raise SystemExit(
            f"unexpected E32 parent ThreadedCompositor.cpp sha256: {actual_cpp_sha256}"
        )

    cpp_text = replace_once(
        cpp_text,
        "struct BB10InteractionFrameState {\n",
        "static const char bb10QNXNativeMediaAlphaClearContract[] "
        "__attribute__((used)) =\n"
        "    \"BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1|\"\n"
        "    \"contract=v1|scope=qnx-final-framebuffer-clear|\"\n"
        "    \"knob=BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR|\"\n"
        "    \"site-composition=source-over|default=opaque-white|\"\n"
        "    \"javascript-playback-bridge=off|app-overlay=off\";\n\n"
        "static bool bb10QNXNativeMediaAlphaClearEnabled()\n"
        "{\n"
        "    static const bool enabled = [] {\n"
        "        const char* value = std::getenv(\n"
        "            \"BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR\");\n"
        "        return value && value[0] == '1' && !value[1];\n"
        "    }();\n"
        "    return enabled;\n"
        "}\n\n"
        "struct BB10InteractionFrameState {\n",
        "QNX native-media alpha-clear helper",
    )
    cpp_text = replace_once(
        cpp_text,
        "#if OS(QNX)\n"
        "    // BB10_WPE2444_WHITE_UNRENDERED_V1: visible movement may intentionally\n"
        "    // outrun tile painting, so expose a white page background meanwhile.\n"
        "    glClearColor(1, 1, 1, 1);\n"
        "#else\n"
        "    glClearColor(0, 0, 0, 0);\n"
        "#endif\n"
        "    glClear(GL_COLOR_BUFFER_BIT);\n",
        "#if OS(QNX)\n"
        "    // BB10_WPE2444_WHITE_UNRENDERED_V1: visible movement may intentionally\n"
        "    // outrun tile painting, so expose a white page background meanwhile.\n"
        "    // Native video is a QNX child below the RGBA site surface. When the\n"
        "    // explicit E32 contract is enabled, preserve zero alpha from WebCore's\n"
        "    // hole-punch layer through the final framebuffer instead of replacing\n"
        "    // it with opaque white. Ordinary page pixels and DOM controls still\n"
        "    // paint normally above the child window.\n"
        "    if (bb10QNXNativeMediaAlphaClearEnabled())\n"
        "        glClearColor(0, 0, 0, 0);\n"
        "    else\n"
        "        glClearColor(1, 1, 1, 1);\n"
        "#else\n"
        "    glClearColor(0, 0, 0, 0);\n"
        "#endif\n"
        "    glClear(GL_COLOR_BUFFER_BIT);\n",
        "QNX final framebuffer clear",
    )

    atomic_write(cpp, cpp_text)

final_text = cpp.read_text(encoding="utf-8")
checks = {
    "marker": final_text.count(marker) == 1,
    "knob": final_text.count(knob) == 2,
    "helper": final_text.count("bb10QNXNativeMediaAlphaClearEnabled()") == 2,
    "transparent clear": final_text.count("glClearColor(0, 0, 0, 0);") >= 2,
    "opaque fallback": final_text.count("glClearColor(1, 1, 1, 1);") == 1,
    "E31 retained": final_text.count(
        "BB10_WPE2444_QNX_MEDIA_EOS_LIFETIME_E31_R1"
    ) == 0,
}
# The E31 lifetime marker lives in a different translation unit. Its absence
# here is expected and protects the E32 patch from accidentally touching it.
checks["E31 separate translation unit"] = checks.pop("E31 retained")
failed = [name for name, passed in checks.items() if not passed]
if failed:
    raise SystemExit("E32 alpha-clear postcondition failed: " + ", ".join(failed))

cpp_sha256 = digest(cpp)
complete.write_text(
    "schema=wpe2444-e32-qnx-native-media-alpha-clear-r1\n"
    f"parent_cpp_sha256={parent_cpp_sha256}\n"
    f"cpp_output_sha256={cpp_sha256}\n"
    "changed_translation_unit=Source/WebKit/Shared/CoordinatedGraphics/"
    "threadedcompositor/ThreadedCompositor.cpp\n"
    "site_composition=rgba8888-source-over\n"
    "default_clear=opaque-white\n"
    "enabled_clear=transparent\n"
    "status=pass\n",
    encoding="ascii",
    newline="\n",
)
print(
    "E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_PATCH_OK "
    f"cpp_sha256={cpp_sha256} already_applied={1 if already_applied else 0}"
)
PY
