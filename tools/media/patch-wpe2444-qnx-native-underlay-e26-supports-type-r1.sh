#!/usr/bin/env bash
set -euo pipefail

root=${1:?usage: patch-wpe2444-qnx-native-underlay-e26-supports-type-r1.sh SOURCE_ROOT}

python3 - "$root" <<'PY'
from __future__ import annotations

import hashlib
import sys
from pathlib import Path

root = Path(sys.argv[1])
header = root / "Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
old_sha256 = "bfb785d56ae1d48f2e23e000685d395a307c848854ab480e1925cdedb67a34c5"
new_sha256 = "b463650e6d79c91848d531514f1335465cec607e157abc6bc20c20d3efea1086"


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


raw = header.read_bytes()
actual = digest(raw)
if actual == new_sha256:
    print(f"E26_SUPPORTS_TYPE_COMPAT_ALREADY_APPLIED=1 header_sha256={actual}")
    raise SystemExit(0)
if actual != old_sha256:
    raise SystemExit(
        f"unexpected E26 supportsType compatibility input hash: {actual}"
    )

text = raw.decode("utf-8").replace("\r\n", "\n").replace("\r", "\n")
old = (
    "    static void getSupportedTypes(HashSet<String>&);\n"
    "\n"
    "private:\n"
    "    friend class MediaPlayerFactoryHolePunch;\n"
    "    static MediaPlayer::SupportsType supportsType(const MediaEngineSupportParameters&);\n"
)
new = (
    "    static void getSupportedTypes(HashSet<String>&);\n"
    "    static MediaPlayer::SupportsType supportsType(const MediaEngineSupportParameters&);\n"
    "\n"
    "private:\n"
    "    friend class MediaPlayerFactoryHolePunch;\n"
)
if text.count(old) != 1:
    raise SystemExit(
        f"E26 supportsType compatibility anchor mismatch: {text.count(old)}"
    )

output = text.replace(old, new).encode("utf-8")
actual = digest(output)
if actual != new_sha256:
    raise SystemExit(
        f"unexpected E26 supportsType compatibility output hash: {actual}"
    )
header.write_bytes(output)
print(f"E26_SUPPORTS_TYPE_COMPAT_APPLIED=1 header_sha256={actual}")
PY

printf '%s\n' \
  'schema=wpe2444-e26-supports-type-compat-r1' \
  'reason=gstreamer-fallback-calls-public-supports-type' \
  'status=pass' > "$root/.bb10-e26-supports-type-compat-r1-complete"
