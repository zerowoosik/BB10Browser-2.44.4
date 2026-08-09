#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-openmax-frame-kick-e25-r10.sh SOURCE_ROOT}
cpp="$root/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
parent_cpp_sha256=0894ea7dd26ffd08b17cc1f72bf3b880184c9aa753553c98dc0572f6d29455de
legacy_cpp_sha256=1ae97d562eab24a48affdbcb6ef0ed3f13d269f1ad47ea16db0c9602f4097b40
cpp_sha256=dff507f2b2a40d203c4142c20c9b60df3004365e07648388a63a2ce8f6e7626c
parent_marker=BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9
marker=BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10

test -s "$cpp"
actual=$(sha256sum "$cpp" | awk '{print $1}')
if test "$actual" = "$cpp_sha256"; then
    test "$(grep -Fc "$parent_marker" "$cpp")" = 1
    test "$(grep -Fc "$marker" "$cpp")" = 1
    test "$(grep -Fc 'BB10_QNX_OPENMAX_E25_R10 stage=playback-summary' "$cpp")" = 1
    echo "E25_QNX_OPENMAX_FRAME_KICK_R10_PATCH_OK=1 already_applied=1 cpp_sha256=$actual"
    exit 0
fi

if test "$actual" = "$legacy_cpp_sha256"; then
python3 - "$cpp" <<'PY'
from pathlib import Path
import os
import sys
import tempfile

path = Path(sys.argv[1])
text = path.read_text()
old = "// BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10: the proxy owns"
new = "// BB10_OPENMAX_FRAME_KICK_E25_R10: the proxy owns"
if text.count(old) != 1:
    raise SystemExit("E25 R10 legacy comment normalization mismatch")
text = text.replace(old, new)
directory = str(path.parent)
fd, temporary = tempfile.mkstemp(prefix=path.name + ".", dir=directory)
try:
    with os.fdopen(fd, "w", newline="\n") as stream:
        stream.write(text)
        stream.flush()
        os.fsync(stream.fileno())
    os.chmod(temporary, path.stat().st_mode)
    os.replace(temporary, path)
finally:
    if os.path.exists(temporary):
        os.unlink(temporary)
PY
else
test "$actual" = "$parent_cpp_sha256"

python3 - "$cpp" <<'PY'
from pathlib import Path
import os
import sys
import tempfile

path = Path(sys.argv[1])
text = path.read_text()

def replace_once(old: str, new: str, label: str) -> None:
    global text
    count = text.count(old)
    if count != 1:
        raise SystemExit(f"E25 R10 anchor mismatch label={label} count={count}")
    text = text.replace(old, new)

contract_anchor = '''static const char qnxOpenMAXHeartbeatR9Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9|contract=v1|"
    "compositor-heartbeat=poll-ms|empty-callback=delayed-rearm|"
    "main-poll-priority=-10|stop=pause-hidden-eos-teardown|"
    "metrics=heartbeat-posts-empty-callbacks";
'''
contract_replacement = contract_anchor + '''
static const char qnxOpenMAXFrameKickR10Contract[] __attribute__((used)) =
    "BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10|contract=v1|"
    "frame-arrival=restart-pending-compositor-timer-zero|"
    "heartbeat=idle-fallback|proxy=single-function-single-timer";
'''
replace_once(contract_anchor, contract_replacement, "contract")

guard_anchor = '''        if (qnxOpenMAXCompositorPumpEnabled()) {
            if (m_compositorUploadPending)
                return true;
            m_compositorUploadPending = true;
        }
'''
guard_replacement = '''        if (qnxOpenMAXCompositorPumpEnabled()) {
            // BB10_OPENMAX_FRAME_KICK_E25_R10: the proxy owns
            // one update function and one one-shot timer. Reposting at zero
            // replaces an idle heartbeat and prevents a fresh frame from
            // waiting behind the delayed timer's coarse QNX wake-up.
            if (!m_compositorUploadPending)
                m_compositorUploadPending = true;
        }
'''
replace_once(guard_anchor, guard_replacement, "frame kick")

replace_once(
    "BB10_QNX_OPENMAX_E24_R9 stage=playback-summary",
    "BB10_QNX_OPENMAX_E25_R10 stage=playback-summary",
    "summary identity")

directory = str(path.parent)
fd, temporary = tempfile.mkstemp(prefix=path.name + ".", dir=directory)
try:
    with os.fdopen(fd, "w", newline="\n") as stream:
        stream.write(text)
        stream.flush()
        os.fsync(stream.fileno())
    os.chmod(temporary, path.stat().st_mode)
    os.replace(temporary, path)
finally:
    if os.path.exists(temporary):
        os.unlink(temporary)
PY
fi

actual=$(sha256sum "$cpp" | awk '{print $1}')
test "$actual" = "$cpp_sha256"
test "$(grep -Fc "$parent_marker" "$cpp")" = 1
test "$(grep -Fc "$marker" "$cpp")" = 1
test "$(grep -Fc 'BB10_QNX_OPENMAX_E25_R10 stage=playback-summary' "$cpp")" = 1
echo "E25_QNX_OPENMAX_FRAME_KICK_R10_PATCH_OK=1 cpp_sha256=$actual"
