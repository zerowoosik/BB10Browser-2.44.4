#!/usr/bin/env bash
set -euo pipefail

mode=${1:-}
source_root=${2:-}
build_root=${3:-}
artifact_root=${4:-}
parent_artifact_root=${5:-}
expected_engine_sha=${6:-}
build_parallelism=${BB10_WPE2444_E34_BUILD_PARALLELISM:-unknown}
build_elapsed_seconds=${BB10_WPE2444_E34_BUILD_ELAPSED_SECONDS:-unknown}
build_plan_steps=${BB10_WPE2444_E34_BUILD_PLAN_STEPS:-unknown}

if [[ $mode != graph && $mode != full ]] \
        || [[ ! -d $source_root || ! -d $build_root \
            || ! -d $artifact_root || ! -d $parent_artifact_root ]]; then
    echo 'usage: audit-wpe2444-clean-release-o2-gc-e34-r3.sh graph|full SOURCE BUILD ARTIFACT PARENT_ARTIFACT [EXPECTED_ENGINE_SHA256]' >&2
    exit 64
fi
if [[ -n $expected_engine_sha \
        && ! $expected_engine_sha =~ ^[0-9a-f]{64}$ ]]; then
    echo 'E34 expected engine SHA-256 must be 64 lowercase hex characters' >&2
    exit 64
fi

parent_engine_sha=459a904ae8ce8e519786f97925dc6986b9afaac0e0499c03a0cc860372d60069
patch_sha=e5d114cf4922ba326a419095dd79850c0c17d5087b0b0f9d9ee6ad01e76c6bf6
policy_sha=176367c96d61800a236d9925ef4623b092cbd7ac34b0fd7da94609bc7731bbdb
runtime_tree_sha=daa82f60e0a88f9dfec8e78f87d3eb8b67c015ed2dbcf2a073dd9e621355cacd
complete="$source_root/.bb10-e34-clean-release-o2-gc-r1-complete"
policy="$source_root/.bb10-e34-clean-release-o2-gc-r1-toolchain.cmake"
cache="$build_root/CMakeCache.txt"
engine_rel=lib/libWPEWebKit-2.0.so.1.3.5
engine="$artifact_root/install/$engine_rel"
parent_engine="$parent_artifact_root/install/$engine_rel"
commands="$artifact_root/e34-ninja-commands.txt"
compile_commands="$artifact_root/e34-c-cxx-compile-commands.txt"
link_commands="$artifact_root/e34-final-link-commands.txt"
no_cache_manifest="$artifact_root/e34-no-cache-driver-shim.txt"

test -s "$source_root/.bb10-e34-r1-volume-ready"
grep -Fxq role=source "$source_root/.bb10-e34-r1-volume-ready"
grep -Fxq mode=source-clone "$source_root/.bb10-e34-r1-volume-ready"
test -s "$build_root/../.bb10-e34-r1-volume-ready"
grep -Fxq role=build "$build_root/../.bb10-e34-r1-volume-ready"
grep -Fxq mode=clean-empty "$build_root/../.bb10-e34-r1-volume-ready"
test -s "$artifact_root/../.bb10-e34-r1-volume-ready"
grep -Fxq role=artifacts "$artifact_root/../.bb10-e34-r1-volume-ready"
grep -Fxq mode=runtime-only "$artifact_root/../.bb10-e34-r1-volume-ready"

test -s "$complete"
grep -Fxq schema=wpe2444-e34-clean-release-o2-gc-source-r1 "$complete"
grep -Fxq parent=e33-qnx-native-media-intermediate-hole-r1 "$complete"
grep -Fxq "patch_sha256=$patch_sha" "$complete"
grep -Fxq "policy_sha256=$policy_sha" "$complete"
grep -Fxq source_code_changes=none "$complete"
grep -Fxq pgo=off-correctness-baseline "$complete"
grep -Fxq ccache=off-full-rebuild "$complete"
grep -Fxq dfg_jit=retained-on "$complete"
grep -Fxq webassembly=retained-on "$complete"
grep -Fxq qnx_media_e33=retained "$complete"
grep -Fxq status=pass "$complete"
test "$(sha256sum "$policy" | awk '{ print $1 }')" = "$policy_sha"

test -s "$cache"
test -s "$build_root/build.ninja"
test -s "$no_cache_manifest"
grep -Fxq schema=wpe2444-e34-no-cache-driver-shim-r1 "$no_cache_manifest"
grep -Fxq path=/tmp/e34-no-cache/ccache "$no_cache_manifest"
grep -Fxq sha256=c2712482f68b16554b6bfabb9ced583739b6334399e0b251eea43d1b8bacdf23 \
    "$no_cache_manifest"
grep -Fxq behavior=exec-compiler-directly "$no_cache_manifest"
grep -Fxq outer_webkit_ccache=off "$no_cache_manifest"
grep -Fxq cache_volume=not-mounted "$no_cache_manifest"
grep -Fxq status=pass "$no_cache_manifest"
grep -Fxq CMAKE_BUILD_TYPE:STRING=Release "$cache"
toolchain_cache=$(sed -n 's/^CMAKE_TOOLCHAIN_FILE:[^=]*=//p' "$cache")
test "$toolchain_cache" = "$policy"
grep -Fxq 'CMAKE_C_FLAGS_RELEASE:STRING=-O2 -DNDEBUG -fno-slp-vectorize -ffunction-sections -fdata-sections' "$cache"
grep -Fxq 'CMAKE_CXX_FLAGS_RELEASE:STRING=-O2 -DNDEBUG -fno-slp-vectorize -ffunction-sections -fdata-sections' "$cache"
grep -Fxq BB10_WPE2444_E34_CLEAN_RELEASE_O2_GC:INTERNAL=TRUE "$cache"

for row in \
    ENABLE_JIT:BOOL=ON \
    ENABLE_DFG_JIT:BOOL=ON \
    ENABLE_FTL_JIT:BOOL=OFF \
    ENABLE_C_LOOP:BOOL=OFF \
    ENABLE_WEBASSEMBLY:BOOL=ON \
    ENABLE_WEBASSEMBLY_BBQJIT:BOOL=OFF \
    ENABLE_WEBASSEMBLY_OMGJIT:BOOL=OFF \
    ENABLE_VIDEO:BOOL=ON \
    ENABLE_WEB_AUDIO:BOOL=ON \
    ENABLE_MEDIA_SOURCE:BOOL=ON \
    ENABLE_PERIODIC_MEMORY_MONITOR:BOOL=ON \
    ENABLE_REMOTE_INSPECTOR:BOOL=ON \
    ENABLE_FULLSCREEN_API:BOOL=ON \
    ENABLE_VIDEO_USES_ELEMENT_FULLSCREEN:BOOL=ON \
    ENABLE_MODERN_MEDIA_CONTROLS:BOOL=ON \
    ENABLE_SERVICE_WORKER:UNINITIALIZED=OFF \
    ENABLE_WEBGL:BOOL=OFF \
    ENABLE_GPU_PROCESS:BOOL=OFF \
    USE_SYSTEM_MALLOC:BOOL=ON \
    USE_SOUP2:BOOL=OFF \
    USE_GBM:BOOL=OFF \
    USE_LIBDRM:BOOL=OFF \
    USE_EXTERNAL_HOLEPUNCH:BOOL=ON \
    USE_QNX_OPENMAX_VIDEO:BOOL=ON \
    USE_QNX_MEDIA:BOOL=OFF \
    USE_GSTREAMER_GL:BOOL=ON \
    USE_GSTREAMER_HOLEPUNCH:BOOL=OFF \
    USE_GSTREAMER_NATIVE_AUDIO:BOOL=OFF \
    USE_GSTREAMER_NATIVE_VIDEO:BOOL=OFF; do
    grep -Fxq "$row" "$cache"
done

for link_var in CMAKE_EXE_LINKER_FLAGS CMAKE_SHARED_LINKER_FLAGS \
        CMAKE_MODULE_LINKER_FLAGS; do
    link_value=$(sed -n "s/^${link_var}:STRING=//p" "$cache")
    test -n "$link_value"
    [[ $link_value == *'-Wl,--gc-sections'* ]]
    [[ $link_value == *'-Wl,-z,noexecstack'* ]]
    [[ $link_value == *'-lsocket'* ]]
done

ninja -C "$build_root" -t commands > "$commands"
grep -E '/project/tools/clang17/qnx-clang17-(cc|cxx).* -c ' \
    "$commands" > "$compile_commands"
grep -E '/project/tools/clang17/qnx-clang17-(cc|cxx).* -o ' \
    "$commands" | grep -v ' -c ' > "$link_commands"

compile_total=$(wc -l < "$compile_commands")
c_total=$(grep -F -c '/project/tools/clang17/qnx-clang17-cc ' \
    "$compile_commands" || true)
cxx_total=$(grep -F -c '/project/tools/clang17/qnx-clang17-cxx ' \
    "$compile_commands" || true)
link_total=$(wc -l < "$link_commands")
test "$compile_total" -eq 1660
test "$c_total" -eq 19
test "$cxx_total" -eq 1641
test "$link_total" -eq 8

for token in \
    -O2 \
    -DNDEBUG \
    -fno-slp-vectorize \
    -ffunction-sections \
    -fdata-sections \
    -march=armv7-a \
    -mthumb \
    -mfpu=neon \
    -mfloat-abi=softfp \
    -fvisibility=hidden \
    -fno-exceptions; do
    count=$(grep -F -c -- "$token" "$compile_commands" || true)
    test "$count" -eq "$compile_total"
done

for token in -fvisibility-inlines-hidden -fno-rtti; do
    count=$(grep -F -c -- "$token" "$compile_commands" || true)
    test "$count" -eq "$cxx_total"
done

if grep -Eq '(^| )-(O0|O1|O3|Os|Oz|Ofast)( |$)' "$compile_commands" \
        || grep -Eq -- '-fprofile-(generate|use)|__LLVM_INSTR_PROFILE_' \
            "$compile_commands" \
        || grep -Fq '/usr/bin/ccache ' "$compile_commands" \
        || grep -Eq '(^| )-flto(=| |$)' "$compile_commands"; then
    echo 'E34 compile graph retained a forbidden optimization, PGO, ccache or LTO flag' >&2
    exit 68
fi

for token in -Wl,--gc-sections -Wl,-z,noexecstack; do
    count=$(grep -F -c -- "$token" "$link_commands" || true)
    test "$count" -eq "$link_total"
done
if grep -Eq -- '-fprofile-(generate|use)|__LLVM_INSTR_PROFILE_' \
        "$link_commands"; then
    echo 'E34 final link graph retained old PGO state' >&2
    exit 69
fi

engine_link_count=$(grep -F -c " -o $engine_rel " "$link_commands" || true)
version_script_count=$(grep -F -c -- '--version-script' "$link_commands" || true)
test "$engine_link_count" -eq 1
test "$version_script_count" -eq 1
grep -F " -o $engine_rel " "$link_commands" \
    | grep -Fq -- '--version-script,/source/Source/WebKit/webkitglib-symbols.map'
grep -F " -o $engine_rel " "$link_commands" \
    | grep -Fq '@CMakeFiles/WebKit.rsp'

commands_sha=$(sha256sum "$commands" | awk '{ print $1 }')
compile_commands_sha=$(sha256sum "$compile_commands" | awk '{ print $1 }')
link_commands_sha=$(sha256sum "$link_commands" | awk '{ print $1 }')
{
    echo schema=wpe2444-e34-clean-release-o2-gc-graph-audit-r3
    echo compile_total="$compile_total"
    echo c_total="$c_total"
    echo cxx_total="$cxx_total"
    echo final_link_total="$link_total"
    echo commands_sha256="$commands_sha"
    echo compile_commands_sha256="$compile_commands_sha"
    echo link_commands_sha256="$link_commands_sha"
    echo release_flags=O2,DNDEBUG,no-slp-vectorize,function-sections,data-sections
    echo final_link_flags=gc-sections,noexecstack
    echo pgo=off
    echo ccache=off
    echo ccache_driver_resolution=pass-through-exec-shim
    echo status=pass
} > "$artifact_root/E34_CLEAN_RELEASE_O2_GC_GRAPH_AUDIT.txt"

if [[ $mode == graph ]]; then
    echo WPE2444_E34_CLEAN_RELEASE_O2_GC_GRAPH_AUDIT_OK=1 \
        compile_total="$compile_total" final_link_total="$link_total"
    exit 0
fi

post_plan="$artifact_root/e34-post-build-plan.txt"
ninja -C "$build_root" -n > "$post_plan"
post_plan_steps=$(grep -Ec '^\[[0-9]+/[0-9]+\]' "$post_plan" || true)
# WebKit 2.44's WebCoreBindings phony target is a known always-run generator.
# A settled tree therefore reports the same 524-step conservative dry-run used
# by the established E21+ engine audits. The native-media source object must
# not be among those generated-binding dependents.
test "$post_plan_steps" -eq 524
grep -Fq 'Generate bindings (WebCoreBindings)' "$post_plan"
grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "$post_plan"
! grep -Fq 'platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp.o' \
    "$post_plan"

test -s "$engine"
test -s "$parent_engine"
test "$(sha256sum "$parent_engine" | awk '{ print $1 }')" = \
    "$parent_engine_sha"
engine_sha=$(sha256sum "$engine" | awk '{ print $1 }')
test "$engine_sha" != "$parent_engine_sha"
if [[ -n $expected_engine_sha ]]; then
    test "$engine_sha" = "$expected_engine_sha"
fi
engine_size=$(stat -c %s "$engine")
file "$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'

threaded_source="$source_root/Source/WebKit/Shared/CoordinatedGraphics/threadedcompositor/ThreadedCompositor.cpp"
media_source="$source_root/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp"
media_header="$source_root/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h"
mapper_source="$source_root/Source/WebCore/platform/graphics/texmap/TextureMapper.cpp"
test "$(sha256sum "$threaded_source" | awk '{ print $1 }')" = \
    751320766a1a05bc54c3b65c23edcf96a0236d771b2d029d1f53fbf5fa701254
test "$(sha256sum "$media_source" | awk '{ print $1 }')" = \
    7f01c9c56fe9b76473192502958d0580f8d04dee325bb80e262dd1189ceaed31
test "$(sha256sum "$media_header" | awk '{ print $1 }')" = \
    252ace5424ea3fae995f5f29e31b7004d4f2aa16346fc90cbcc57f032d566085
test "$(sha256sum "$mapper_source" | awk '{ print $1 }')" = \
    d6999a4a668314fbddc3d37097d72c6c33c6f2d06b19df03bda468ddcf82dc73

mapfile -t threaded_unified_sources < <(grep -RFl --include='UnifiedSource-*.cpp' \
    'ThreadedCompositor.cpp' \
    "$build_root/DerivedSources/WebKit/unified-sources")
test "${#threaded_unified_sources[@]}" -eq 1
threaded_unified_source=${threaded_unified_sources[0]}
threaded_object="$build_root/Source/WebKit/CMakeFiles/WebKit.dir/__/__/DerivedSources/WebKit/unified-sources/$(basename "$threaded_unified_source").o"
media_object="$build_root/Source/WebCore/CMakeFiles/WebCore.dir/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp.o"
mapper_object="$build_root/Source/WebCore/CMakeFiles/WebCore.dir/platform/graphics/texmap/TextureMapper.cpp.o"
test -s "$threaded_object"
test -s "$media_object"
test -s "$mapper_object"

# -fdata-sections/--gc-sections intentionally discards unreferenced diagnostic
# contract strings. Prove the exact E26/E30/E31/E32/E33 sources were compiled,
# are direct final-link graph inputs, and that their live behavior symbols made
# the engine instead of requiring dead marker data to survive the linker.
grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1 \
    "$threaded_object"
grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1 \
    "$mapper_object"
for marker in \
    BB10_WPE2444_QNX_MEDIA_EOS_LIFETIME_E31_R1 \
    BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1 \
    BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1; do
    grep -aFq "$marker" "$media_object"
done

link_query="$artifact_root/e34-engine-link-query.txt"
ninja -C "$build_root" -t query "$engine_rel" > "$link_query"
threaded_object_rel=${threaded_object#"$build_root/"}
media_object_rel=${media_object#"$build_root/"}
mapper_object_rel=${mapper_object#"$build_root/"}
grep -Fq "$threaded_object_rel" "$link_query"
grep -Fq "$media_object_rel" "$link_query"
grep -Fq "$mapper_object_rel" "$link_query"

engine_symbols="$artifact_root/e34-engine-defined-demangled.txt"
nm -C --defined-only "$engine" > "$engine_symbols"
for symbol in \
    'guard variable for WebKit::bb10QNXNativeMediaAlphaClearEnabled()::enabled' \
    'WebKit::bb10QNXNativeMediaAlphaClearEnabled()::enabled' \
    'WebKit::ThreadedCompositor::renderLayerTree()' \
    'WebCore::MediaPlayerPrivateHolePunch::recreateRendererAfterEnd()' \
    'WebCore::MediaPlayerPrivateHolePunch::pollRenderer()' \
    'WebCore::MediaPlayerPrivateHolePunch::play()' \
    'WebCore::MediaPlayerPrivateHolePunch::supportsAcceleratedRendering() const' \
    'WebCore::MediaPlayerPrivateHolePunch::shouldIgnoreIntrinsicSize()'; do
    grep -Fq "$symbol" "$engine_symbols"
done
grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1 "$engine"
grep -aFq BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR "$engine"
grep -aFq BB10_WPE_MEDIA_CODEC_POLICY "$engine"

threaded_object_sha=$(sha256sum "$threaded_object" | awk '{ print $1 }')
media_object_sha=$(sha256sum "$media_object" | awk '{ print $1 }')
mapper_object_sha=$(sha256sum "$mapper_object" | awk '{ print $1 }')
link_query_sha=$(sha256sum "$link_query" | awk '{ print $1 }')

abi=arm-blackberry-qnx8eabi
$abi-readelf -d "$parent_engine" \
    | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' \
    | sort -u > "$artifact_root/e34-parent-needed.txt"
$abi-readelf -d "$engine" \
    | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' \
    | sort -u > "$artifact_root/e34-candidate-needed.txt"
diff -u "$artifact_root/e34-parent-needed.txt" \
    "$artifact_root/e34-candidate-needed.txt" \
    > "$artifact_root/e34-needed-delta.txt" || true
test ! -s "$artifact_root/e34-needed-delta.txt"

nm -D --defined-only "$parent_engine" | awk '{ print $3 }' | sort -u \
    > "$artifact_root/e34-parent-defined.txt"
nm -D --defined-only "$engine" | awk '{ print $3 }' | sort -u \
    > "$artifact_root/e34-candidate-defined.txt"
diff -u "$artifact_root/e34-parent-defined.txt" \
    "$artifact_root/e34-candidate-defined.txt" \
    > "$artifact_root/e34-defined-delta.txt" || true
test ! -s "$artifact_root/e34-defined-delta.txt"

$abi-readelf -A "$parent_engine" > "$artifact_root/e34-parent-arm-attributes.txt"
$abi-readelf -A "$engine" > "$artifact_root/e34-candidate-arm-attributes.txt"
diff -u "$artifact_root/e34-parent-arm-attributes.txt" \
    "$artifact_root/e34-candidate-arm-attributes.txt" \
    > "$artifact_root/e34-arm-attributes-delta.txt" || true
test ! -s "$artifact_root/e34-arm-attributes-delta.txt"
grep -Fq 'Tag_CPU_arch: v7' "$artifact_root/e34-candidate-arm-attributes.txt"
grep -Fq 'Tag_THUMB_ISA_use: Thumb-2' \
    "$artifact_root/e34-candidate-arm-attributes.txt"
grep -Fq 'Tag_FP_arch: VFPv3' "$artifact_root/e34-candidate-arm-attributes.txt"
grep -Fq 'Tag_Advanced_SIMD_arch: NEONv1' \
    "$artifact_root/e34-candidate-arm-attributes.txt"
! grep -Fq 'Tag_ABI_VFP_args: VFP registers' \
    "$artifact_root/e34-candidate-arm-attributes.txt"

$abi-readelf -d "$engine" > "$artifact_root/e34-engine-dynamic.txt"
grep -Fq 'Library soname: [libWPEWebKit-2.0.so.1]' \
    "$artifact_root/e34-engine-dynamic.txt"
! grep -Fq '(TEXTREL)' "$artifact_root/e34-engine-dynamic.txt"
$abi-readelf -W -l "$engine" > "$artifact_root/e34-engine-program-headers.txt"
grep -Eq 'GNU_STACK .* RW +0x' "$artifact_root/e34-engine-program-headers.txt"
! grep -Eq 'GNU_STACK .* RWE ' "$artifact_root/e34-engine-program-headers.txt"
$abi-readelf -S "$engine" | grep -Fq '.symtab'

for installed in \
    "$artifact_root/install/libexec/wpe-webkit-2.0/WPEWebProcess" \
    "$artifact_root/install/libexec/wpe-webkit-2.0/WPENetworkProcess"; do
    test -s "$installed"
    file "$installed" | grep -Eq 'ELF 32-bit LSB (pie )?executable, ARM'
    $abi-readelf -W -l "$installed" | grep -Eq 'GNU_STACK .* RW +0x'
    ! $abi-readelf -W -l "$installed" | grep -Eq 'GNU_STACK .* RWE '
done

test -d "$artifact_root/gstreamer-runtime"
actual_runtime_tree_sha=$(cd "$artifact_root" \
    && find gstreamer-runtime -type f -print0 | sort -z \
    | xargs -0 sha256sum | sha256sum | awk '{ print $1 }')
test "$actual_runtime_tree_sha" = "$runtime_tree_sha"

parent_size=$(stat -c %s "$parent_engine")
defined_count=$(wc -l < "$artifact_root/e34-candidate-defined.txt")
needed_count=$(wc -l < "$artifact_root/e34-candidate-needed.txt")
{
    echo schema=wpe2444-e34-clean-release-o2-gc-engine-r1
    echo stage=e34-clean-release-o2-gc-r1
    echo parent=e33-qnx-native-media-intermediate-hole-r1
    echo parent_engine_sha256="$parent_engine_sha"
    echo parent_engine_size_bytes="$parent_size"
    echo engine_sha256="$engine_sha"
    echo engine_size_bytes="$engine_size"
    echo patch_sha256="$patch_sha"
    echo policy_sha256="$policy_sha"
    echo source_code_changes=none
    echo clean_source_volume=yes-e33-clone
    echo clean_build_volume=yes
    echo clean_artifact_volume=yes-runtime-only-seed
    echo build_type=Release
    echo release_flags=O2,DNDEBUG,no-slp-vectorize,function-sections,data-sections
    echo final_link_flags=gc-sections,noexecstack
    echo pgo=off
    echo ccache=off
    echo ccache_driver_resolution=pass-through-exec-shim
    echo jit=on
    echo dfg_jit=on
    echo wasm=on-interpreter-only-jits-off
    echo qnx_media=openmax-video-on-external-holepunch-on
    echo media_source=on
    echo compile_total="$compile_total"
    echo c_total="$c_total"
    echo cxx_total="$cxx_total"
    echo final_link_total="$link_total"
    echo post_build_plan_steps="$post_plan_steps"
    echo post_build_dirty_policy=generated-bindings-known-always-run
    echo post_build_native_media_object_dirty=false
    echo retained_media_contract=source-hash,object-marker,link-graph,live-symbol
    echo link_gc_dead_contract_markers=allowed
    echo threaded_compositor_object_sha256="$threaded_object_sha"
    echo media_player_object_sha256="$media_object_sha"
    echo texture_mapper_object_sha256="$mapper_object_sha"
    echo engine_link_query_sha256="$link_query_sha"
    echo build_parallelism="$build_parallelism"
    echo build_plan_steps="$build_plan_steps"
    echo build_elapsed_seconds="$build_elapsed_seconds"
    echo needed_count="$needed_count"
    echo defined_dynamic_symbol_count="$defined_count"
    echo abi_needed_delta=0
    echo abi_defined_delta=0
    echo arm_attribute_delta=0
    echo status=pass
} > "$artifact_root/E34_CLEAN_RELEASE_O2_GC_ENGINE_MANIFEST.txt"

(cd "$artifact_root" && find install gstreamer-runtime -type f -print0 \
    | sort -z | xargs -0 sha256sum \
    > E34_CLEAN_RELEASE_O2_GC_COMPLETE.sha256)
(cd "$artifact_root" \
    && sha256sum -c E34_CLEAN_RELEASE_O2_GC_COMPLETE.sha256)

echo WPE2444_E34_CLEAN_RELEASE_O2_GC_FULL_AUDIT_OK=1 \
    engine_sha256="$engine_sha" engine_size_bytes="$engine_size" \
    compile_total="$compile_total" final_link_total="$link_total" \
    post_build_plan_steps="$post_plan_steps"
