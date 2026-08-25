#!/usr/bin/env bash
set -euo pipefail

mode=apply
if [[ ${1:-} == --check-only ]]; then
    mode=check
    shift
fi

source_root=${1:-}
if [[ -z $source_root || ! -d $source_root || -L $source_root ]]; then
    echo 'usage: patch-wpe2444-clean-release-o2-gc-e34-r1.sh [--check-only] SOURCE_ROOT' >&2
    exit 64
fi

source_root=${source_root%/}
complete="$source_root/.bb10-e34-clean-release-o2-gc-r1-complete"
policy="$source_root/.bb10-e34-clean-release-o2-gc-r1-toolchain.cmake"
patch_sha=$(sha256sum "$0" | awk '{ print $1 }')

require_marker() {
    local marker=$1
    local schema=$2
    test -s "$source_root/$marker"
    grep -Fxq "schema=$schema" "$source_root/$marker"
    grep -Fxq status=pass "$source_root/$marker"
}

require_sha() {
    local relative=$1
    local expected=$2
    local actual
    test -f "$source_root/$relative"
    test ! -L "$source_root/$relative"
    actual=$(sha256sum "$source_root/$relative" | awk '{ print $1 }')
    if [[ $actual != "$expected" ]]; then
        echo "E34 source anchor mismatch: $relative expected=$expected actual=$actual" >&2
        exit 65
    fi
}

# The E34 correctness build intentionally changes no WebKit source. Pin the
# final E33 source lineage before adding only the clean-build policy overlay.
require_marker .bb10-e17-qnx-llint-safe-complete \
    wpe2444-e17-qnx-llint-safe-source-v1
require_marker .bb10-e26-native-underlay-r1-complete \
    wpe2444-e26-qnx-native-underlay-source-r1
require_marker .bb10-e27-deferred-gl-delete-r1-complete \
    wpe2444-e27-deferred-gl-delete-patch-r1
require_marker .bb10-e28-youtube-h264-policy-r1-complete \
    wpe2444-e28-youtube-h264-policy-patch-r1
require_marker .bb10-e29-qnx-media-eos-lifecycle-r1-complete \
    wpe2444-e29-qnx-media-eos-lifecycle-r1
require_marker .bb10-e30-qnx-media-renderer-recreate-r1-complete \
    wpe2444-e30-qnx-media-renderer-recreate-r1
require_marker .bb10-e31-qnx-media-eos-lifetime-r1-complete \
    wpe2444-e31-qnx-media-eos-lifetime-r1
require_marker .bb10-e32-qnx-native-media-alpha-clear-r1-complete \
    wpe2444-e32-qnx-native-media-alpha-clear-r1
require_marker .bb10-e33-qnx-native-media-intermediate-hole-r1-complete \
    wpe2444-e33-qnx-native-media-intermediate-hole-r1

grep -Fxq qnx_arm_property_ics=compiled-out \
    "$source_root/.bb10-e17-qnx-llint-safe-complete"
grep -Fxq qnx_arm_call_ics=virtual-only \
    "$source_root/.bb10-e17-qnx-llint-safe-complete"
grep -Fxq decoder=mm-renderer-hardware \
    "$source_root/.bb10-e26-native-underlay-r1-complete"
grep -Fxq codec_policy=h264-aac-only-when-env-enabled \
    "$source_root/.bb10-e28-youtube-h264-policy-r1-complete"
grep -Fxq geometry_space=root \
    "$source_root/.bb10-e33-qnx-native-media-intermediate-hole-r1-complete"
grep -Fxq intermediate_commit=transparent-clear-then-source-over \
    "$source_root/.bb10-e33-qnx-native-media-intermediate-hole-r1-complete"

require_sha Source/cmake/OptionsWPE.cmake \
    0b000f837f2c4d27f51b5708d9bedaaa2cebc3eaeab69f9f4ed99904f09afe33
require_sha Source/cmake/GStreamerChecks.cmake \
    7ec84578eb728b3edd44748507bcae48c060e44d9e67d86b5af56e25788741b7
require_sha Source/WebCore/PlatformWPE.cmake \
    5eace7f08aa715396e701f6e4c5e579d12c09fc852767077902d1c837d1eb376
require_sha Source/JavaScriptCore/CMakeLists.txt \
    37bef29345d6f937ec07c80097deaa63a3c7faed9f7048c78d217dfb9b7d2a87
require_sha Source/JavaScriptCore/llint/LLIntSlowPaths.cpp \
    44b14656336fd006dddb1c8634d16246870c9218d7d41383067bb9222fadc0fb
require_sha Source/JavaScriptCore/bytecode/CallLinkInfo.cpp \
    1d00a8599e65f353a0273f2b2d3453daa739f946326436dcc12752b996adc1a1
require_sha Source/WTF/wtf/PlatformHave.h \
    fe1be74e0a47bd5461fda9352464e4b07ddff91398bd479825368e09828e4171
require_sha Source/WTF/wtf/PlatformEnable.h \
    0161974a90425acf09d165714ceba3c56ad4246578dd2b7a99d8446741ce56b3
require_sha Source/WebKit/webkitglib-symbols.map \
    709a9a9a423c6c53394b1ecff361ca73fd2b3767ff3b28ad6c7e83339b0787d3
require_sha Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp \
    7f01c9c56fe9b76473192502958d0580f8d04dee325bb80e262dd1189ceaed31
require_sha Source/WebKit/Shared/CoordinatedGraphics/threadedcompositor/ThreadedCompositor.cpp \
    751320766a1a05bc54c3b65c23edcf96a0236d771b2d029d1f53fbf5fa701254
require_sha Source/WebCore/platform/graphics/texmap/TextureMapper.h \
    aae4144f159cfe38182c3495507312527598970f7130dff40da1d7f064ff7a5c
require_sha Source/WebCore/platform/graphics/texmap/TextureMapper.cpp \
    d6999a4a668314fbddc3d37097d72c6c33c6f2d06b19df03bda468ddcf82dc73
require_sha Source/WebCore/platform/graphics/texmap/TextureMapperLayer.cpp \
    443b55404148d370cade0c73b8cadc2c7edd2fee903c3ca3f93f804f77fe6135
require_sha Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerBuffer.cpp \
    540804b17f6ca0430f528708e36ab282fa4d89d64efeb25bef80a1d5fe0c04d3

work=$(mktemp -d)
cleanup() { rm -rf -- "$work"; }
trap cleanup EXIT
candidate_policy="$work/e34-toolchain.cmake"
candidate_complete="$work/e34-complete"

cat > "$candidate_policy" <<'POLICY'
# WPE 2.44.4 / BB10 E34 clean Release correctness policy.
# The canonical compiler, ABI, SLP safety and QNX link settings remain owned
# by the pinned tool volume. This overlay only hard-fails a wrong build mode
# and restores noexecstack alongside the canonical GC-sections flags.
if (NOT "$ENV{BB10_WPE2444_RELEASE60_JIT}" STREQUAL "1")
    message(FATAL_ERROR "E34 requires BB10_WPE2444_RELEASE60_JIT=1")
endif ()
if (NOT "$ENV{BB10_WPE2444_GC_SECTIONS}" STREQUAL "1")
    message(FATAL_ERROR "E34 requires BB10_WPE2444_GC_SECTIONS=1")
endif ()
if (NOT "$ENV{BB10_WPE2444_PGO_STAGE}" STREQUAL "e1-off")
    message(FATAL_ERROR "E34 correctness build requires PGO stage e1-off")
endif ()
if (NOT "$ENV{BB10_WPE2444_PGO_MODE}" STREQUAL "off")
    message(FATAL_ERROR "E34 correctness build requires PGO mode off")
endif ()

include("/project/tools/wpe/qnx-clang17-toolchain.cmake")

foreach (_bb10_e34_link_var
        CMAKE_EXE_LINKER_FLAGS
        CMAKE_SHARED_LINKER_FLAGS
        CMAKE_MODULE_LINKER_FLAGS)
    set(_bb10_e34_link_value "${${_bb10_e34_link_var}}")
    string(FIND "${_bb10_e34_link_value}" "-Wl,--gc-sections"
        _bb10_e34_gc_index)
    if (_bb10_e34_gc_index EQUAL -1)
        message(FATAL_ERROR "E34 canonical toolchain omitted --gc-sections")
    endif ()
    string(FIND "${_bb10_e34_link_value}" "-Wl,-z,noexecstack"
        _bb10_e34_noexec_index)
    if (_bb10_e34_noexec_index EQUAL -1)
        string(APPEND _bb10_e34_link_value " -Wl,-z,noexecstack")
    endif ()
    set(${_bb10_e34_link_var} "${_bb10_e34_link_value}"
        CACHE STRING "E34 clean Release link policy" FORCE)
endforeach ()

set(BB10_WPE2444_E34_CLEAN_RELEASE_O2_GC TRUE
    CACHE INTERNAL "Pinned E34 clean Release correctness policy")
unset(_bb10_e34_link_var)
unset(_bb10_e34_link_value)
unset(_bb10_e34_gc_index)
unset(_bb10_e34_noexec_index)
POLICY

policy_sha=$(sha256sum "$candidate_policy" | awk '{ print $1 }')
cat > "$candidate_complete" <<EOF
schema=wpe2444-e34-clean-release-o2-gc-source-r1
parent=e33-qnx-native-media-intermediate-hole-r1
patch_sha256=$patch_sha
policy_sha256=$policy_sha
source_code_changes=none
build_directory=clean-empty-volume
artifact_directory=new-runtime-seeded-volume
release_optimization=O2
release_ndebug=on
slp_vectorization=off-correctness
function_sections=on
data_sections=on
gc_sections=on
noexecstack=on
pgo=off-correctness-baseline
ccache=off-full-rebuild
dfg_jit=retained-on
webassembly=retained-on
qnx_media_e33=retained
status=pass
EOF

if [[ $mode == check ]]; then
    printf 'WPE2444_E34_CLEAN_RELEASE_O2_GC_PATCH_CHECK_OK=1 policy_sha256=%s\n' \
        "$policy_sha"
    exit 0
fi

if [[ -e $policy ]]; then
    cmp -s "$candidate_policy" "$policy" || {
        echo "E34 policy already exists with different content: $policy" >&2
        exit 66
    }
else
    policy_tmp=$(mktemp "$source_root/.bb10-e34-policy.XXXXXX")
    cp "$candidate_policy" "$policy_tmp"
    chmod 0444 "$policy_tmp"
    mv "$policy_tmp" "$policy"
fi

if [[ -e $complete ]]; then
    cmp -s "$candidate_complete" "$complete" || {
        echo "E34 marker already exists with different content: $complete" >&2
        exit 67
    }
else
    complete_tmp=$(mktemp "$source_root/.bb10-e34-complete.XXXXXX")
    cp "$candidate_complete" "$complete_tmp"
    chmod 0444 "$complete_tmp"
    mv "$complete_tmp" "$complete"
fi

test "$(sha256sum "$policy" | awk '{ print $1 }')" = "$policy_sha"
grep -Fxq status=pass "$complete"
sync
printf 'WPE2444_E34_CLEAN_RELEASE_O2_GC_PATCH_OK=1 policy_sha256=%s\n' \
    "$policy_sha"
