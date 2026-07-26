#!/usr/bin/env bash
set -euo pipefail

runtime=/runtime
deps=/deps/prefix
artifacts=/artifacts/bootstrap/install
toolchain=/toolchain/qnx800
qnx_target="$toolchain/arm-blackberry-qnx8eabi"
qnx_host="$toolchain/x86_64-linux"
gcc_lib="$qnx_host/arm-blackberry-qnx8eabi/lib64/gcc/arm-blackberry-qnx8eabi/9.3.0"
cc="$toolchain/bin/arm-blackberry-qnx8eabi-gcc"
readelf="$toolchain/bin/arm-blackberry-qnx8eabi-readelf"
strip="$toolchain/bin/arm-blackberry-qnx8eabi-strip"
build_flavor=${BB10_BUILD_FLAVOR:-Debug}
require_wasm_llint=${BB10_REQUIRE_WASM_LLINT:-0}
require_brotli=${BB10_REQUIRE_BROTLI:-0}
require_worker_runtime_r2=${BB10_REQUIRE_WORKER_RUNTIME_R2:-0}
require_scroll_priority_v12=${BB10_REQUIRE_SCROLL_PRIORITY_V12:-0}
require_qnx_interactive_qos_v13=${BB10_REQUIRE_QNX_INTERACTIVE_QOS_V13:-0}
require_kinetic_recovery_v14=${BB10_REQUIRE_KINETIC_RECOVERY_V14:-0}
require_idle_compositor_v15=${BB10_REQUIRE_IDLE_COMPOSITOR_V15:-0}
require_kinetic_progress_v16=${BB10_REQUIRE_KINETIC_PROGRESS_V16:-0}
require_input_priority_v17=${BB10_REQUIRE_INPUT_PRIORITY_V17:-0}
require_motion_isolation_v18=${BB10_REQUIRE_MOTION_ISOLATION_V18:-0}
require_scroll_queue_v19=${BB10_REQUIRE_SCROLL_QUEUE_V19:-0}
require_input_gate_v20=${BB10_REQUIRE_INPUT_GATE_V20:-0}
require_worker_microtask_fairness_v1=${BB10_REQUIRE_WORKER_MICROTASK_FAIRNESS_V1:-0}
require_qnx_messageport_dispatch_v1=${BB10_REQUIRE_QNX_MESSAGEPORT_DISPATCH_V1:-0}
require_qnx_short_digest_v1=${BB10_REQUIRE_QNX_SHORT_DIGEST_V1:-0}
require_qnx_flat_shm_cache_v1=${BB10_REQUIRE_QNX_FLAT_SHM_CACHE_V1:-0}
require_jsc_o3_v1=${BB10_REQUIRE_JSC_O3_V1:-0}
require_qnx_arm_jit_gate_v1=${BB10_REQUIRE_QNX_ARM_JIT_GATE_V1:-0}
require_qnx_launch_failure_v1=${BB10_REQUIRE_QNX_LAUNCH_FAILURE_V1:-0}
require_qnx_softfp_jit_abi_v1=${BB10_REQUIRE_QNX_SOFTFP_JIT_ABI_V1:-0}
require_e1_integrated=${BB10_REQUIRE_E1_INTEGRATED:-0}

case "$require_wasm_llint:$require_brotli" in
    0:0|0:1|1:0|1:1) ;;
    *) echo "Capability requirements must be 0 or 1" >&2; exit 36 ;;
esac
case "$require_worker_runtime_r2" in
    0|1) ;;
    *) echo "Worker runtime R2 requirement must be 0 or 1" >&2; exit 40 ;;
esac
case "$require_scroll_priority_v12" in
    0|1) ;;
    *) echo "Scroll-priority V12 requirement must be 0 or 1" >&2; exit 43 ;;
esac
case "$require_qnx_interactive_qos_v13" in
    0|1) ;;
    *) echo "QNX interactive QoS V13 requirement must be 0 or 1" >&2; exit 46 ;;
esac
case "$require_kinetic_recovery_v14" in
    0|1) ;;
    *) echo "Kinetic recovery V14 requirement must be 0 or 1" >&2; exit 50 ;;
esac
case "$require_idle_compositor_v15" in
    0|1) ;;
    *) echo "Idle compositor V15 requirement must be 0 or 1" >&2; exit 54 ;;
esac
case "$require_kinetic_progress_v16" in
    0|1) ;;
    *) echo "Kinetic progress V16 requirement must be 0 or 1" >&2; exit 58 ;;
esac
case "$require_input_priority_v17" in
    0|1) ;;
    *) echo "Input priority V17 requirement must be 0 or 1" >&2; exit 62 ;;
esac
case "$require_motion_isolation_v18" in
    0|1) ;;
    *) echo "Motion isolation V18 requirement must be 0 or 1" >&2; exit 66 ;;
esac
case "$require_scroll_queue_v19" in
    0|1) ;;
    *) echo "Scroll queue V19 requirement must be 0 or 1" >&2; exit 70 ;;
esac
case "$require_input_gate_v20" in
    0|1) ;;
    *) echo "Input gate V20 requirement must be 0 or 1" >&2; exit 74 ;;
esac
case "$require_worker_microtask_fairness_v1" in
    0|1) ;;
    *) echo "Worker microtask fairness V1 requirement must be 0 or 1" >&2; exit 78 ;;
esac
case "$require_qnx_messageport_dispatch_v1" in
    0|1) ;;
    *) echo "QNX MessagePort dispatch V1 requirement must be 0 or 1" >&2; exit 82 ;;
esac
case "$require_qnx_short_digest_v1" in
    0|1) ;;
    *) echo "QNX short-digest V1 requirement must be 0 or 1" >&2; exit 86 ;;
esac
case "$require_qnx_flat_shm_cache_v1" in
    0|1) ;;
    *) echo "QNX flat-shm cache V1 requirement must be 0 or 1" >&2; exit 90 ;;
esac
case "$require_jsc_o3_v1" in
    0|1) ;;
    *) echo "JSC O3 V1 requirement must be 0 or 1" >&2; exit 94 ;;
esac
case "$require_qnx_arm_jit_gate_v1" in
    0|1) ;;
    *) echo "QNX ARM JIT gate V1 requirement must be 0 or 1" >&2; exit 98 ;;
esac
case "$require_qnx_launch_failure_v1" in
    0|1) ;;
    *) echo "QNX launch-failure V1 requirement must be 0 or 1" >&2; exit 100 ;;
esac
case "$require_qnx_softfp_jit_abi_v1" in
    0|1) ;;
    *) echo "QNX softfp JIT ABI V1 requirement must be 0 or 1" >&2; exit 102 ;;
esac
case "$require_e1_integrated" in
    0|1) ;;
    *) echo "E1 integrated requirement must be 0 or 1" >&2; exit 104 ;;
esac
if [[ "$require_qnx_interactive_qos_v13" == 1 \
    && "$require_scroll_priority_v12" != 1 ]]; then
    echo "QNX interactive QoS V13 requires the V12 scroll lineage" >&2
    exit 46
fi
if [[ "$require_kinetic_recovery_v14" == 1 \
    && "$require_qnx_interactive_qos_v13" != 1 ]]; then
    echo "Kinetic recovery V14 requires the V13 QNX interactive lineage" >&2
    exit 50
fi
if [[ "$require_idle_compositor_v15" == 1 \
    && "$require_kinetic_recovery_v14" != 1 ]]; then
    echo "Idle compositor V15 requires the V14 kinetic recovery lineage" >&2
    exit 54
fi
if [[ "$require_kinetic_progress_v16" == 1 \
    && "$require_idle_compositor_v15" != 1 ]]; then
    echo "Kinetic progress V16 requires the V15R2 idle compositor lineage" >&2
    exit 58
fi
if [[ "$require_input_priority_v17" == 1 \
    && "$require_kinetic_progress_v16" != 1 ]]; then
    echo "Input priority V17 requires the V16R1 kinetic progress lineage" >&2
    exit 62
fi
if [[ "$require_motion_isolation_v18" == 1 \
    && "$require_input_priority_v17" != 1 ]]; then
    echo "Motion isolation V18 requires the V17R1 input priority lineage" >&2
    exit 66
fi
if [[ "$require_scroll_queue_v19" == 1 \
    && "$require_motion_isolation_v18" != 1 ]]; then
    echo "Scroll queue V19 requires the V18R1 motion-isolation lineage" >&2
    exit 70
fi
if [[ "$require_input_gate_v20" == 1 \
    && "$require_scroll_queue_v19" != 1 ]]; then
    echo "Input gate V20 requires the V19R2 scroll-queue lineage" >&2
    exit 74
fi
if [[ "$require_worker_microtask_fairness_v1" == 1 \
    && "$require_input_gate_v20" != 1 ]]; then
    echo "Worker microtask fairness V1 requires the V20 input-gate lineage" >&2
    exit 78
fi
if [[ "$require_qnx_messageport_dispatch_v1" == 1 \
    && "$require_worker_microtask_fairness_v1" != 1 ]]; then
    echo "QNX MessagePort dispatch V1 requires the Worker microtask fairness lineage" >&2
    exit 82
fi
if [[ "$require_qnx_short_digest_v1" == 1 \
    && "$require_qnx_messageport_dispatch_v1" != 1 ]]; then
    echo "QNX short-digest V1 requires the MessagePort V1 lineage" >&2
    exit 86
fi
if [[ "$require_qnx_flat_shm_cache_v1" == 1 \
    && "$require_qnx_short_digest_v1" != 1 ]]; then
    echo "QNX flat-shm cache V1 requires the short-digest V1 lineage" >&2
    exit 90
fi
if [[ "$require_jsc_o3_v1" == 1 \
    && "$require_qnx_flat_shm_cache_v1" != 1 ]]; then
    echo "JSC O3 V1 requires the QNX flat-shm cache V1 lineage" >&2
    exit 94
fi
if [[ "$require_qnx_arm_jit_gate_v1" == 1 \
    && "$require_qnx_flat_shm_cache_v1" != 1 ]]; then
    echo "QNX ARM JIT gate V1 requires the QNX flat-shm cache V1 lineage" >&2
    exit 98
fi
if [[ "$require_qnx_launch_failure_v1" == 1 \
    && "$require_qnx_flat_shm_cache_v1" != 1 ]]; then
    echo "QNX launch-failure V1 requires the QNX flat-shm cache V1 lineage" >&2
    exit 100
fi
if [[ "$require_qnx_softfp_jit_abi_v1" == 1 \
    && "$require_qnx_arm_jit_gate_v1" != 1 ]]; then
    echo "QNX softfp JIT ABI V1 requires the QNX ARM JIT gate V1 lineage" >&2
    exit 102
fi
if [[ "$require_e1_integrated" == 1 \
    && "$require_qnx_softfp_jit_abi_v1" != 1 ]]; then
    echo "E1 integrated requires the QNX softfp JIT ABI V1 lineage" >&2
    exit 104
fi
if [[ "$require_e1_integrated" == 1 \
    && "$require_qnx_launch_failure_v1" != 1 ]]; then
    echo "E1 integrated requires the QNX launch-failure V1 lineage" >&2
    exit 105
fi

export QNX_HOST="$qnx_host"
export QNX_TARGET="$qnx_target"
export QNX_PREBUILT="$qnx_host/arm-blackberry-qnx8eabi"
export QNX_PREBUILT_GCCLIB="$gcc_lib"
export QNX_INC="$toolchain/include"
export LD_LIBRARY_PATH="$qnx_host/arm-blackberry-qnx8eabi/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PATH="$toolchain/bin:$PATH"

find "$runtime" -mindepth 1 -maxdepth 1 -exec rm -rf -- {} +
mkdir -p \
    "$runtime/lib" \
    "$runtime/lib/wpe-webkit-2.0/injected-bundle" \
    "$runtime/libexec/wpe-webkit-2.0"

copy_soname() {
    local source=$1
    local soname
    soname=$("$readelf" -d "$source" | awk '/\(SONAME\)/ { gsub(/[][]/, "", $5); print $5; exit }')
    if [[ -z "$soname" ]]; then
        soname=$(basename "$source")
    fi
    cp -L "$source" "$runtime/lib/$soname"
}

for library in "$deps"/lib/*.so*; do
    if [[ -f "$library" && ! -L "$library" ]]; then
        copy_soname "$library"
    fi
done

epoxy_runtime="$runtime/lib/libepoxy.so.0"
test -f "$epoxy_runtime" \
    || { echo "Runtime libepoxy is missing" >&2; exit 30; }
grep -aFq 'libGLESv2.so.1' "$epoxy_runtime" \
    || { echo "Runtime libepoxy does not reference the BB10 GLESv2 SONAME" >&2; exit 31; }
if grep -aFq 'libGLESv2.so.2' "$epoxy_runtime"; then
    echo "Runtime libepoxy references the unavailable Linux GLESv2 SONAME" >&2
    exit 32
fi

icu_data_runtime="$runtime/lib/libicudata.so.66"
test -f "$icu_data_runtime" \
    || { echo "Runtime ICU data library is missing" >&2; exit 33; }
icu_data_size=$(wc -c < "$icu_data_runtime")
if (( icu_data_size < 1024 * 1024 )); then
    echo "Runtime ICU data library is only a stub: $icu_data_runtime size=$icu_data_size" >&2
    exit 34
fi

copy_soname "$qnx_target/usr/lib/libz.so.2"
copy_soname "$gcc_lib/libstdc++.so.6"
copy_soname "$gcc_lib/libgcc_s.so.1"
copy_soname "$artifacts/lib/libWPEWebKit-2.0.so.1.3.5"
active_artifact_engine_hash=$(sha256sum \
    "$artifacts/lib/libWPEWebKit-2.0.so.1.3.5" \
    | awk '{ print tolower($1) }')

# Keep the engine truth gates inside the BAR so a packaged/device library can
# be traced back to the exact isolated profile without trusting a volume name.
mkdir -p "$runtime/lib/build-provenance"
for manifest in \
    P2_MEMORY_BUILD_MANIFEST.txt \
    P3_NETWORK_CACHE_BUILD_MANIFEST.txt \
    P4_GC_SECTIONS_BUILD_MANIFEST.txt \
    P4_TUNE_CPU_BUILD_MANIFEST.txt \
    P234_INTEGRATED_BUILD_MANIFEST.txt \
    RELEASE60_JIT_BUILD_MANIFEST.txt \
    WASM_LLINT_BUILD_MANIFEST.txt \
    QNX_WORKER_STACK_BUILD_MANIFEST.txt \
    QNX_WORKER_RUNTIME_R2_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V10_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V12_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V13_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V14_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V15_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V16_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V17_BUILD_MANIFEST.txt \
    SCROLL_PRIORITY_V18_BUILD_MANIFEST.txt \
    SCROLL_QUEUE_V19_BUILD_MANIFEST.txt \
    INPUT_GATE_V20_BUILD_MANIFEST.txt \
    QNX_WORKER_MICROTASK_FAIRNESS_V1_BUILD_MANIFEST.txt \
    QNX_MESSAGEPORT_DISPATCH_V1_BUILD_MANIFEST.txt \
    QNX_SHORT_DIGEST_V1_BUILD_MANIFEST.txt \
    QNX_FLAT_SHM_CACHE_V1_BUILD_MANIFEST.txt \
    JSC_O3_V1_BUILD_MANIFEST.txt \
    QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt \
    QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt \
    QNX_SOFTFP_JIT_ABI_V1_BUILD_MANIFEST.txt \
    E1_INTEGRATED_BUILD_MANIFEST.txt \
    E1_INTEGRATED_ARTIFACT_GATE.txt \
    QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt \
    QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt \
    KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt \
    WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt \
    WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt \
    QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt \
    scroll-priority-v11-sha256.txt \
    scroll-priority-v12-sha256.txt \
    scroll-priority-v13-sha256.txt \
    scroll-priority-v14-sha256.txt \
    scroll-priority-v15-sha256.txt \
    scroll-priority-v16-sha256.txt \
    scroll-priority-v17-sha256.txt \
    scroll-priority-v18-sha256.txt \
    scroll-queue-v19-sha256.txt \
    input-gate-v20-sha256.txt \
    qnx-worker-microtask-fairness-v1-sha256.txt \
    qnx-messageport-dispatch-v1-sha256.txt \
    qnx-short-digest-v1-sha256.txt \
    qnx-flat-shm-cache-v1-sha256.txt \
    jsc-o3-v1-sha256.txt \
    qnx-arm-jit-gate-v1-sha256.txt \
    qnx-launch-failure-v1-sha256.txt \
    qnx-softfp-jit-abi-v1-sha256.txt \
    qnx-worker-scheduling-e1-sha256.txt \
    qnx-dom-loading-fastpath-e1-sha256.txt \
    keyboard-priority-e1-sha256.txt \
    webcore-phase-telemetry-v1-sha256.txt \
    webprocess-mimalloc-e1-sha256.txt \
    qnx-release-hotpath-pruning-e1-sha256.txt \
    e1-integrated-library-sha256.txt \
    e1-integrated-tools-sha256.txt \
    p2-memory-sha256.txt \
    p3-network-cache-sha256.txt \
    qnx-worker-stack-sha256.txt \
    qnx-worker-runtime-r2-sha256.txt \
    install-sha256.txt; do
    if [[ -f "/artifacts/bootstrap/$manifest" ]]; then
        cp "/artifacts/bootstrap/$manifest" \
            "$runtime/lib/build-provenance/$manifest"
    fi
done

# Select exactly one active engine profile. V12 artifacts can intentionally
# retain V11 lineage files, so profile selection must happen before comparing
# a source manifest with the new DSO. Never test a V12 DSO against the V11
# source hash and never write a V12 staged hash under a V11 filename.
active_scroll_priority_version=
active_scroll_priority_profile=
active_scroll_priority_manifest_name=
active_scroll_priority_source_hash_name=
v12_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V12_BUILD_MANIFEST.txt"
v12_source_hash="$runtime/lib/build-provenance/scroll-priority-v12-sha256.txt"
v11_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt"
v11_source_hash="$runtime/lib/build-provenance/scroll-priority-v11-sha256.txt"
if [[ "$require_scroll_priority_v12" == 1 ]]; then
    test -f "$runtime/lib/build-provenance/SCROLL_PRIORITY_V12_BUILD_MANIFEST.txt" \
        || { echo "V12 build manifest is missing" >&2; exit 44; }
    test -f "$runtime/lib/build-provenance/scroll-priority-v12-sha256.txt" \
        || { echo "V12 source SHA256 manifest is missing" >&2; exit 44; }
    active_scroll_priority_version=12
    active_scroll_priority_profile=bb10browser-2444-scroll-priority-v12
    active_scroll_priority_manifest_name=SCROLL_PRIORITY_V12_BUILD_MANIFEST.txt
    active_scroll_priority_source_hash_name=scroll-priority-v12-sha256.txt
else
    if [[ -f "$v12_manifest" || -f "$v12_source_hash" ]]; then
        echo "V12 provenance is present but BB10_REQUIRE_SCROLL_PRIORITY_V12 is not enabled" >&2
        exit 45
    fi
fi
if [[ -z "$active_scroll_priority_version" \
    && ( -f "$v11_manifest" || -f "$v11_source_hash" ) ]]; then
    test -f "$runtime/lib/build-provenance/SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt" \
        || { echo "V11 build manifest is missing" >&2; exit 44; }
    test -f "$runtime/lib/build-provenance/scroll-priority-v11-sha256.txt" \
        || { echo "V11 source SHA256 manifest is missing" >&2; exit 44; }
    active_scroll_priority_version=11
    active_scroll_priority_profile=bb10browser-2444-scroll-priority-v11
    active_scroll_priority_manifest_name=SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt
    active_scroll_priority_source_hash_name=scroll-priority-v11-sha256.txt
fi
if [[ -n "$active_scroll_priority_version" ]]; then
    active_source_hash_manifest="$runtime/lib/build-provenance/$active_scroll_priority_source_hash_name"
    mapfile -t active_source_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$active_source_hash_manifest"
    )
    if [[ ${#active_source_engine_hashes[@]} -ne 1 ]]; then
        echo "Active V$active_scroll_priority_version source SHA256 manifest has no unique engine DSO hash" >&2
        exit 41
    fi
    if [[ ! ${active_source_engine_hashes[0]} =~ ^[0-9a-f]{64}$ ]]; then
        echo "Active V$active_scroll_priority_version source SHA256 manifest has no unique engine DSO hash" >&2
        exit 41
    fi
    if [[ "$require_worker_microtask_fairness_v1" != 1 \
        && "$require_qnx_messageport_dispatch_v1" != 1 \
        && "$require_qnx_short_digest_v1" != 1 \
        && "$active_artifact_engine_hash" != "${active_source_engine_hashes[0]}" ]]; then
        echo "Active V$active_scroll_priority_version artifact engine does not match its source SHA256 manifest" >&2
        exit 42
    fi
fi

v13_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V13_BUILD_MANIFEST.txt"
v13_source_hash="$runtime/lib/build-provenance/scroll-priority-v13-sha256.txt"
if [[ "$require_qnx_interactive_qos_v13" == 1 ]]; then
    test -f "$v13_manifest" \
        || { echo "Required QNX interactive QoS V13 manifest is missing" >&2; exit 47; }
    test -f "$v13_source_hash" \
        || { echo "Required QNX interactive QoS V13 SHA256 manifest is missing" >&2; exit 47; }
    grep -Fxq 'profile=bb10browser-2444-scroll-priority-v13' "$v13_manifest"
    grep -Fxq 'parent=bb10browser-2444-scroll-priority-v12-r3' "$v13_manifest"
    grep -Fxq 'qnx_userinteractive=priority-11-fifo-default' "$v13_manifest"
    mapfile -t v13_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v13_source_hash"
    )
    if [[ ${#v13_engine_hashes[@]} -ne 1 ]]; then
        echo "QNX interactive QoS V13 source SHA256 has no unique engine DSO" >&2
        exit 48
    fi
    if [[ ! ${v13_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v13_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "QNX interactive QoS V13 source SHA256 does not identify the active lineage engine" >&2
        exit 48
    fi
elif [[ -f "$v13_manifest" || -f "$v13_source_hash" ]]; then
    echo "QNX interactive QoS V13 provenance is present without an explicit requirement" >&2
    exit 49
fi

v14_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V14_BUILD_MANIFEST.txt"
v14_source_hash="$runtime/lib/build-provenance/scroll-priority-v14-sha256.txt"
if [[ "$require_kinetic_recovery_v14" == 1 ]]; then
    test -f "$v14_manifest" \
        || { echo "Required kinetic recovery V14 manifest is missing" >&2; exit 51; }
    test -f "$v14_source_hash" \
        || { echo "Required kinetic recovery V14 SHA256 manifest is missing" >&2; exit 51; }
    grep -Fxq 'profile=bb10browser-2444-scroll-priority-v14' "$v14_manifest"
    grep -Fxq 'parent=bb10browser-2444-scroll-priority-v13-r1' "$v14_manifest"
    grep -Fxq 'native_kinetic_watchdog=default-4000ms-runtime-2000..12000' "$v14_manifest"
    grep -Fxq 'native_kinetic_lease=default-5000ms-runtime-2500..15000' "$v14_manifest"
    grep -Fxq 'qnx_display_refresh=active-animation-single-display-fallback' "$v14_manifest"
    mapfile -t v14_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v14_source_hash"
    )
    if [[ ${#v14_engine_hashes[@]} -ne 1 ]]; then
        echo "Kinetic recovery V14 source SHA256 has no unique engine DSO" >&2
        exit 52
    fi
    if [[ ! ${v14_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v14_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Kinetic recovery V14 source SHA256 does not identify the active lineage engine" >&2
        exit 52
    fi
elif [[ -f "$v14_manifest" || -f "$v14_source_hash" ]]; then
    echo "Kinetic recovery V14 provenance is present without an explicit requirement" >&2
    exit 53
fi

v15_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V15_BUILD_MANIFEST.txt"
v15_source_hash="$runtime/lib/build-provenance/scroll-priority-v15-sha256.txt"
if [[ "$require_idle_compositor_v15" == 1 ]]; then
    test -f "$v15_manifest" \
        || { echo "Required idle compositor V15 manifest is missing" >&2; exit 55; }
    test -f "$v15_source_hash" \
        || { echo "Required idle compositor V15 SHA256 manifest is missing" >&2; exit 55; }
    grep -Fxq 'profile=bb10browser-2444-scroll-priority-v15' "$v15_manifest"
    grep -Fxq 'parent=bb10browser-2444-scroll-priority-v14-r1' "$v15_manifest"
    grep -Fxq 'source_marker_count=6' "$v15_manifest"
    grep -Fxq 'pending_upload_completion=queue-front-buffer-to-compositor-schedule-v3' "$v15_manifest"
    grep -Fxq 'pending_upload_watchdog=single-1000ms-per-stall-epoch' "$v15_manifest"
    grep -Fxq 'idle_animation=default-33ms-runtime-0-or-16..100' "$v15_manifest"
    mapfile -t v15_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v15_source_hash"
    )
    if [[ ${#v15_engine_hashes[@]} -ne 1 ]]; then
        echo "Idle compositor V15 source SHA256 must identify one engine" >&2
        exit 56
    fi
    if [[ ! ${v15_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v15_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Idle compositor V15 source SHA256 does not identify the active lineage engine" >&2
        exit 56
    fi
elif [[ -f "$v15_manifest" || -f "$v15_source_hash" ]]; then
    echo "Idle compositor V15 provenance is present without an explicit requirement" >&2
    exit 57
fi

v16_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V16_BUILD_MANIFEST.txt"
v16_source_hash="$runtime/lib/build-provenance/scroll-priority-v16-sha256.txt"
if [[ "$require_kinetic_progress_v16" == 1 ]]; then
    test -f "$v16_manifest" \
        || { echo "Required kinetic progress V16 manifest is missing" >&2; exit 59; }
    test -f "$v16_source_hash" \
        || { echo "Required kinetic progress V16 SHA256 manifest is missing" >&2; exit 59; }
    grep -Fxq 'profile=bb10browser-2444-scroll-priority-v16' "$v16_manifest"
    grep -Fxq 'parent=bb10browser-2444-scroll-priority-v15-r2' "$v16_manifest"
    grep -Fxq 'source_marker_count=3' "$v16_manifest"
    grep -Fxq 'scroll_animation_fallback=qnx-scrolling-thread-16ms' "$v16_manifest"
    grep -Fxq 'normal_refresh_guard=12ms' "$v16_manifest"
    grep -Fxq 'fallback_lifetime=active-animation-only' "$v16_manifest"
    grep -Fxq 'kinetic_history=reject-nonmonotonic-before-division' "$v16_manifest"
    mapfile -t v16_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v16_source_hash"
    )
    if [[ ${#v16_engine_hashes[@]} -ne 1 ]]; then
        echo "Kinetic progress V16 source SHA256 must identify one engine" >&2
        exit 60
    fi
    if [[ ! ${v16_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v16_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Kinetic progress V16 source SHA256 does not identify the active lineage engine" >&2
        exit 60
    fi
elif [[ -f "$v16_manifest" || -f "$v16_source_hash" ]]; then
    echo "Kinetic progress V16 provenance is present without an explicit requirement" >&2
    exit 61
fi

v17_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V17_BUILD_MANIFEST.txt"
v17_source_hash="$runtime/lib/build-provenance/scroll-priority-v17-sha256.txt"
if [[ "$require_input_priority_v17" == 1 ]]; then
    test -f "$v17_manifest" \
        || { echo "Required input priority V17 manifest is missing" >&2; exit 63; }
    test -f "$v17_source_hash" \
        || { echo "Required input priority V17 SHA256 manifest is missing" >&2; exit 63; }
    grep -Fxq 'profile=bb10browser-2444-scroll-priority-v17' "$v17_manifest"
    grep -Fxq 'parent=bb10browser-2444-kinetic-progress-v16-r1' "$v17_manifest"
    grep -Fxq 'source_marker_count=2' "$v17_manifest"
    grep -Fxq 'page_animation=default-33ms-runtime-0-or-16..100' "$v17_manifest"
    grep -Fxq 'input_scroll_compositor=unchanged-16ms-independent' "$v17_manifest"
    grep -Fxq 'loading_direct_kinetic_page_animation=timer-paced' "$v17_manifest"
    grep -Fxq 'kinetic_duplicate_tick=no-progress-stop-min-8ms' "$v17_manifest"
    grep -Fxq 'synchronous_scrolling_reasons=unchanged' "$v17_manifest"
    if [[ $(wc -l < "$v17_source_hash") -ne 3 ]]; then
        echo "Input priority V17 SHA256 manifest must contain two sources and one engine" >&2
        exit 64
    fi
    mapfile -t v17_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v17_source_hash"
    )
    if [[ ${#v17_engine_hashes[@]} -ne 1 ]]; then
        echo "Input priority V17 source SHA256 must identify one engine" >&2
        exit 64
    fi
    if [[ ! ${v17_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v17_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Input priority V17 source SHA256 does not identify the active lineage engine" >&2
        exit 64
    fi
elif [[ -f "$v17_manifest" || -f "$v17_source_hash" ]]; then
    echo "Input priority V17 provenance is present without an explicit requirement" >&2
    exit 65
fi

v18_manifest="$runtime/lib/build-provenance/SCROLL_PRIORITY_V18_BUILD_MANIFEST.txt"
v18_source_hash="$runtime/lib/build-provenance/scroll-priority-v18-sha256.txt"
if [[ "$require_motion_isolation_v18" == 1 ]]; then
    test -f "$v18_manifest" \
        || { echo "Required motion isolation V18 manifest is missing" >&2; exit 67; }
    test -f "$v18_source_hash" \
        || { echo "Required motion isolation V18 SHA256 manifest is missing" >&2; exit 67; }
    grep -Fxq 'profile=bb10browser-2444-scroll-priority-v18' "$v18_manifest"
    grep -Fxq 'parent=bb10browser-2444-input-priority-v17-r1' "$v18_manifest"
    grep -Fxq 'source_marker_count=2' "$v18_manifest"
    grep -Fxq 'direct_raster=zero-retained-frame-only' "$v18_manifest"
    grep -Fxq 'kinetic_raster=zero-retained-frame-only' "$v18_manifest"
    grep -Fxq 'direct_upload=zero' "$v18_manifest"
    grep -Fxq 'kinetic_upload=zero' "$v18_manifest"
    grep -Fxq 'interaction_page_animation=default-100ms-runtime-0-or-16..100' "$v18_manifest"
    grep -Fxq 'settling_page_animation=default-66ms-runtime-0-or-16..100' "$v18_manifest"
    grep -Fxq 'input_scroll_compositor=unchanged-16ms-independent' "$v18_manifest"
    grep -Fxq 'unrendered_motion_surface=retained-or-white' "$v18_manifest"
    if [[ $(wc -l < "$v18_source_hash") -ne 3 ]]; then
        echo "Motion isolation V18 SHA256 manifest must contain two sources and one engine" >&2
        exit 68
    fi
    mapfile -t v18_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v18_source_hash"
    )
    if [[ ${#v18_engine_hashes[@]} -ne 1 ]]; then
        echo "Motion isolation V18 source SHA256 must identify one engine" >&2
        exit 68
    fi
    if [[ ! ${v18_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v18_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Motion isolation V18 source SHA256 does not identify the active lineage engine" >&2
        exit 68
    fi
elif [[ -f "$v18_manifest" || -f "$v18_source_hash" ]]; then
    echo "Motion isolation V18 provenance is present without an explicit requirement" >&2
    exit 69
fi

v19_manifest="$runtime/lib/build-provenance/SCROLL_QUEUE_V19_BUILD_MANIFEST.txt"
v19_source_hash="$runtime/lib/build-provenance/scroll-queue-v19-sha256.txt"
if [[ "$require_scroll_queue_v19" == 1 ]]; then
    test -f "$v19_manifest" \
        || { echo "Required scroll queue V19 manifest is missing" >&2; exit 71; }
    test -f "$v19_source_hash" \
        || { echo "Required scroll queue V19 SHA256 manifest is missing" >&2; exit 71; }
    grep -Fxq 'profile=bb10browser-2444-scroll-queue-v19' "$v19_manifest"
    grep -Fxq 'parent=bb10browser-2444-scroll-priority-v18-r1' "$v19_manifest"
    grep -Fxq 'source_marker_count=3' "$v19_manifest"
    grep -Fxq 'display_refresh_queue=single-pending-latest-frame' "$v19_manifest"
    grep -Fxq 'obsolete_display_refresh=coalesced' "$v19_manifest"
    grep -Fxq 'event_dispatcher_map_lock=lookup-copy-only' "$v19_manifest"
    grep -Fxq 'synchronous_scrolling_reasons=unchanged' "$v19_manifest"
    if [[ $(wc -l < "$v19_source_hash") -ne 4 ]]; then
        echo "Scroll queue V19 SHA256 manifest must contain three sources and one engine" >&2
        exit 72
    fi
    mapfile -t v19_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v19_source_hash"
    )
    if [[ ${#v19_engine_hashes[@]} -ne 1 ]]; then
        echo "Scroll queue V19 source SHA256 must identify one engine" >&2
        exit 72
    fi
    if [[ ! ${v19_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v19_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Scroll queue V19 source SHA256 does not identify the active lineage engine" >&2
        exit 72
    fi
elif [[ -f "$v19_manifest" || -f "$v19_source_hash" ]]; then
    echo "Scroll queue V19 provenance is present without an explicit requirement" >&2
    exit 73
fi

v20_manifest="$runtime/lib/build-provenance/INPUT_GATE_V20_BUILD_MANIFEST.txt"
v20_source_hash="$runtime/lib/build-provenance/input-gate-v20-sha256.txt"
if [[ "$require_input_gate_v20" == 1 ]]; then
    test -f "$v20_manifest" \
        || { echo "Required input gate V20 manifest is missing" >&2; exit 75; }
    test -f "$v20_source_hash" \
        || { echo "Required input gate V20 SHA256 manifest is missing" >&2; exit 75; }
    grep -Fxq 'profile=bb10browser-2444-input-gate-v20' "$v20_manifest"
    grep -Fxq 'parent=bb10browser-2444-scroll-queue-v19-r2' "$v20_manifest"
    grep -Fxq 'source_marker_count=3' "$v20_manifest"
    grep -Fxq 'physical_wheel_pending=atomic-count-before-fifo-dispatch' "$v20_manifest"
    grep -Fxq 'queued_display_refresh=skip-while-physical-wheel-pending' "$v20_manifest"
    grep -Fxq 'fallback_animation_tick=skip-while-physical-wheel-pending' "$v20_manifest"
    grep -Fxq 'synchronous_scrolling_reasons=unchanged' "$v20_manifest"
    if [[ $(wc -l < "$v20_source_hash") -ne 4 ]]; then
        echo "Input gate V20 SHA256 manifest must contain three sources and one engine" >&2
        exit 76
    fi
    mapfile -t v20_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$v20_source_hash"
    )
    if [[ ${#v20_engine_hashes[@]} -ne 1 ]]; then
        echo "Input gate V20 source SHA256 must identify one engine" >&2
        exit 76
    fi
    if [[ ! ${v20_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${v20_engine_hashes[0]} != "${active_source_engine_hashes[0]}" ]]; then
        echo "Input gate V20 source SHA256 does not identify the active lineage engine" >&2
        exit 76
    fi
elif [[ -f "$v20_manifest" || -f "$v20_source_hash" ]]; then
    echo "Input gate V20 provenance is present without an explicit requirement" >&2
    exit 77
fi

worker_fairness_manifest="$runtime/lib/build-provenance/QNX_WORKER_MICROTASK_FAIRNESS_V1_BUILD_MANIFEST.txt"
worker_fairness_source_hash="$runtime/lib/build-provenance/qnx-worker-microtask-fairness-v1-sha256.txt"
if [[ "$require_worker_microtask_fairness_v1" == 1 ]]; then
    test -f "$worker_fairness_manifest" \
        || { echo "Required Worker microtask fairness V1 manifest is missing" >&2; exit 79; }
    test -f "$worker_fairness_source_hash" \
        || { echo "Required Worker microtask fairness V1 SHA256 manifest is missing" >&2; exit 79; }
    grep -Fxq 'profile=bb10browser-2444-qnx-worker-microtask-fairness-v1' "$worker_fairness_manifest"
    grep -Fxq 'parent=bb10browser-2444-input-gate-v20-r1' "$worker_fairness_manifest"
    grep -Fxq 'worker_only=1' "$worker_fairness_manifest"
    grep -Fxq 'microtasks_per_turn=512' "$worker_fairness_manifest"
    grep -Fxq 'continuation=explicit-active-group-microtask-wakeup-v1' "$worker_fairness_manifest"
    grep -Fxq 'document_microtasks=unchanged' "$worker_fairness_manifest"
    if [[ $(wc -l < "$worker_fairness_source_hash") -ne 2 ]]; then
        echo "Worker microtask fairness V1 SHA256 manifest must contain one source and one engine" >&2
        exit 80
    fi
    mapfile -t worker_fairness_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$worker_fairness_source_hash"
    )
    if [[ ${#worker_fairness_engine_hashes[@]} -ne 1 ]]; then
        echo "Worker microtask fairness V1 SHA256 must identify one engine" >&2
        exit 80
    fi
    if [[ ! ${worker_fairness_engine_hashes[0]} =~ ^[0-9a-f]{64}$ ]]; then
        echo "Worker microtask fairness V1 SHA256 has an invalid engine hash" >&2
        exit 80
    fi
    if [[ "$require_qnx_messageport_dispatch_v1" != 1 \
        && ${worker_fairness_engine_hashes[0]} != "$active_artifact_engine_hash" ]]; then
        echo "Worker microtask fairness V1 SHA256 does not identify the active engine" >&2
        exit 80
    fi
    # E1 preserves the inherited V1 provenance but intentionally removes its
    # hot-path log strings, so validate the active replacement witness.
    if [[ "$require_e1_integrated" == 1 ]]; then
        grep -aFq 'BB10_WPE_WORKER_MICROTASK_BUDGET' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "E1 Worker microtask budget binary marker is missing" >&2; exit 80; }
    else
        grep -aFq 'BB10_WPE2444_QNX_WORKER_MICROTASK_FAIRNESS_V1' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Worker microtask fairness V1 binary marker is missing" >&2; exit 80; }
        grep -aFq 'BB10_WPE2444_QNX_WORKER_MICROTASK_WAKEUP_V1' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Worker microtask wakeup V1 binary marker is missing" >&2; exit 80; }
    fi
elif [[ -f "$worker_fairness_manifest" || -f "$worker_fairness_source_hash" ]]; then
    echo "Worker microtask fairness V1 provenance is present without an explicit requirement" >&2
    exit 81
fi

messageport_manifest="$runtime/lib/build-provenance/QNX_MESSAGEPORT_DISPATCH_V1_BUILD_MANIFEST.txt"
messageport_source_hash="$runtime/lib/build-provenance/qnx-messageport-dispatch-v1-sha256.txt"
if [[ "$require_qnx_messageport_dispatch_v1" == 1 ]]; then
    test -f "$messageport_manifest" \
        || { echo "Required QNX MessagePort dispatch V1 manifest is missing" >&2; exit 83; }
    test -f "$messageport_source_hash" \
        || { echo "Required QNX MessagePort dispatch V1 SHA256 manifest is missing" >&2; exit 83; }
    grep -Fxq 'profile=bb10browser-2444-qnx-messageport-dispatch-v1' "$messageport_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-worker-microtask-v1-r3' "$messageport_manifest"
    grep -Fxq 'scope=WebCore.MessagePort+ScriptExecutionContext' "$messageport_manifest"
    grep -Fxq 'dispatch=available-port-identifiers-only' "$messageport_manifest"
    grep -Fxq 'resume_dispatch=all-started-ports' "$messageport_manifest"
    grep -Fxq 'qnx_recovery_wakeup=every-post-coalesced' "$messageport_manifest"
    grep -Fxq 'public_abi=must-match-parent' "$messageport_manifest"
    if [[ $(wc -l < "$messageport_source_hash") -ne 5 ]]; then
        echo "QNX MessagePort dispatch V1 SHA256 manifest must contain four sources and one engine" >&2
        exit 84
    fi
    mapfile -t messageport_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$messageport_source_hash"
    )
    if [[ ${#messageport_engine_hashes[@]} -ne 1 ]]; then
        echo "QNX MessagePort dispatch V1 SHA256 must identify one engine" >&2
        exit 84
    fi
    if [[ ! ${messageport_engine_hashes[0]} =~ ^[0-9a-f]{64}$ ]]; then
        echo "QNX MessagePort dispatch V1 SHA256 has an invalid engine hash" >&2
        exit 84
    fi
    if [[ "$require_qnx_short_digest_v1" != 1 \
        && ${messageport_engine_hashes[0]} != "$active_artifact_engine_hash" ]]; then
        echo "QNX MessagePort dispatch V1 SHA256 does not identify the active engine" >&2
        exit 84
    fi
    # E1 removes the V1 recovery log while retaining the dispatch behavior.
    if [[ "$require_e1_integrated" == 1 ]]; then
        grep -aFq 'BB10_WPE_MESSAGEPORT_HANDLER_COALESCING' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "E1 MessagePort coalescing binary marker is missing" >&2; exit 84; }
    else
        grep -aFq 'BB10_WPE2444_QNX_MESSAGEPORT_DISPATCH_V1' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "QNX MessagePort dispatch V1 binary marker is missing" >&2; exit 84; }
    fi
elif [[ -f "$messageport_manifest" || -f "$messageport_source_hash" ]]; then
    echo "QNX MessagePort dispatch V1 provenance is present without an explicit requirement" >&2
    exit 85
fi

short_digest_manifest="$runtime/lib/build-provenance/QNX_SHORT_DIGEST_V1_BUILD_MANIFEST.txt"
short_digest_source_hash="$runtime/lib/build-provenance/qnx-short-digest-v1-sha256.txt"
if [[ "$require_qnx_short_digest_v1" == 1 ]]; then
    test -f "$short_digest_manifest" \
        || { echo "Required QNX short-digest V1 manifest is missing" >&2; exit 87; }
    test -f "$short_digest_source_hash" \
        || { echo "Required QNX short-digest V1 SHA256 manifest is missing" >&2; exit 87; }
    grep -Fxq 'profile=bb10browser-2444-qnx-short-digest-v1' "$short_digest_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-messageport-v1-r1' "$short_digest_manifest"
    grep -Fxq 'scope=WebCore.WebCrypto.SHA1+SHA256' "$short_digest_manifest"
    grep -Fxq 'qnx_inline_limit_bytes=65536' "$short_digest_manifest"
    grep -Fxq 'large_digest_path=existing-serial-crypto-workqueue' "$short_digest_manifest"
    grep -Fxq 'promise_reactions=existing-microtask-semantics' "$short_digest_manifest"
    grep -Fxq 'public_abi=must-match-parent' "$short_digest_manifest"
    if [[ $(wc -l < "$short_digest_source_hash") -ne 4 ]]; then
        echo "QNX short-digest V1 SHA256 manifest must contain three sources and one engine" >&2
        exit 88
    fi
    mapfile -t short_digest_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$short_digest_source_hash"
    )
    if [[ ${#short_digest_engine_hashes[@]} -ne 1 \
        || ! ${short_digest_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ( "$require_qnx_flat_shm_cache_v1" != 1 \
            && ${short_digest_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX short-digest V1 SHA256 does not identify the active engine" >&2
        exit 88
    fi
    grep -aFq 'BB10_WPE2444_QNX_SHORT_DIGEST_V1' \
        "$runtime/lib/libWPEWebKit-2.0.so.1" \
        || { echo "QNX short-digest V1 binary marker is missing" >&2; exit 88; }
elif [[ -f "$short_digest_manifest" || -f "$short_digest_source_hash" ]]; then
    echo "QNX short-digest V1 provenance is present without an explicit requirement" >&2
    exit 89
fi

flat_shm_cache_manifest="$runtime/lib/build-provenance/QNX_FLAT_SHM_CACHE_V1_BUILD_MANIFEST.txt"
flat_shm_cache_source_hash="$runtime/lib/build-provenance/qnx-flat-shm-cache-v1-sha256.txt"
if [[ "$require_qnx_flat_shm_cache_v1" == 1 ]]; then
    test -f "$flat_shm_cache_manifest" \
        || { echo "Required QNX flat-shm cache V1 manifest is missing" >&2; exit 91; }
    test -f "$flat_shm_cache_source_hash" \
        || { echo "Required QNX flat-shm cache V1 SHA256 manifest is missing" >&2; exit 91; }
    grep -Fxq 'profile=bb10browser-2444-qnx-flat-shm-cache-v1' "$flat_shm_cache_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-short-digest-v1-r1' "$flat_shm_cache_manifest"
    grep -Fxq 'scope=NetworkProcess.NetworkCache.QNX-flat-shm' "$flat_shm_cache_manifest"
    grep -Fxq 'namespace=/dev/shmem/bb10browser44-http-cache-*' "$flat_shm_cache_manifest"
    grep -Fxq 'capacity_env=BB10_WPE_RAM_HTTP_CACHE_MB' "$flat_shm_cache_manifest"
    grep -Fxq 'default_capacity_mb=192' "$flat_shm_cache_manifest"
    grep -Fxq 'bodies=inline-no-blob-subdirectories' "$flat_shm_cache_manifest"
    grep -Fxq 'normal_filesystem_paths=unchanged' "$flat_shm_cache_manifest"
    grep -Fxq 'public_abi=must-match-parent' "$flat_shm_cache_manifest"
    if [[ $(wc -l < "$flat_shm_cache_source_hash") -ne 4 ]]; then
        echo "QNX flat-shm cache V1 SHA256 manifest must contain three sources and one engine" >&2
        exit 92
    fi
    mapfile -t flat_shm_cache_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$flat_shm_cache_source_hash"
    )
    if [[ ${#flat_shm_cache_engine_hashes[@]} -ne 1 \
        || ! ${flat_shm_cache_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ( "$require_jsc_o3_v1" != 1 \
            && "$require_qnx_arm_jit_gate_v1" != 1 \
            && ${flat_shm_cache_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX flat-shm cache V1 SHA256 does not identify the active engine" >&2
        exit 92
    fi
    grep -aFq 'BB10_WPE2444_QNX_FLAT_SHM_CACHE_V1' \
        "$runtime/lib/libWPEWebKit-2.0.so.1" \
        || { echo "QNX flat-shm cache V1 binary marker is missing" >&2; exit 92; }
elif [[ -f "$flat_shm_cache_manifest" || -f "$flat_shm_cache_source_hash" ]]; then
    echo "QNX flat-shm cache V1 provenance is present without an explicit requirement" >&2
    exit 93
fi

jsc_o3_manifest="$runtime/lib/build-provenance/JSC_O3_V1_BUILD_MANIFEST.txt"
jsc_o3_source_hash="$runtime/lib/build-provenance/jsc-o3-v1-sha256.txt"
if [[ "$require_jsc_o3_v1" == 1 ]]; then
    test -f "$jsc_o3_manifest" \
        || { echo "Required JSC O3 V1 manifest is missing" >&2; exit 95; }
    test -f "$jsc_o3_source_hash" \
        || { echo "Required JSC O3 V1 SHA256 manifest is missing" >&2; exit 95; }
    grep -Fxq 'profile=bb10browser-2444-jsc-o3-v1' "$jsc_o3_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-flat-shm-cache-v1-r1' "$jsc_o3_manifest"
    grep -Fxq 'scope=JavaScriptCore+LowLevelInterpreterLib-only' "$jsc_o3_manifest"
    grep -Fxq 'jsc_optimization=-O3' "$jsc_o3_manifest"
    grep -Fxq 'vectorization=-fno-vectorize,-fno-slp-vectorize' "$jsc_o3_manifest"
    grep -Fxq 'webcore_optimization=unchanged-O2' "$jsc_o3_manifest"
    grep -Fxq 'public_abi=must-match-parent' "$jsc_o3_manifest"
    if [[ $(wc -l < "$jsc_o3_source_hash") -ne 2 ]]; then
        echo "JSC O3 V1 SHA256 manifest must contain one source and one engine" >&2
        exit 96
    fi
    mapfile -t jsc_o3_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$jsc_o3_source_hash"
    )
    if [[ ${#jsc_o3_engine_hashes[@]} -ne 1 \
        || ! ${jsc_o3_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${jsc_o3_engine_hashes[0]} != "$active_artifact_engine_hash" ]]; then
        echo "JSC O3 V1 SHA256 does not identify the active engine" >&2
        exit 96
    fi
elif [[ -f "$jsc_o3_manifest" || -f "$jsc_o3_source_hash" ]]; then
    echo "JSC O3 V1 provenance is present without an explicit requirement" >&2
    exit 97
fi

arm_jit_gate_manifest="$runtime/lib/build-provenance/QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt"
arm_jit_gate_source_hash="$runtime/lib/build-provenance/qnx-arm-jit-gate-v1-sha256.txt"
if [[ "$require_qnx_arm_jit_gate_v1" == 1 ]]; then
    test -f "$arm_jit_gate_manifest" \
        || { echo "Required QNX ARM JIT gate V1 manifest is missing" >&2; exit 98; }
    test -f "$arm_jit_gate_source_hash" \
        || { echo "Required QNX ARM JIT gate V1 SHA256 manifest is missing" >&2; exit 98; }
    grep -Fxq 'profile=bb10browser-2444-qnx-arm-jit-v1' "$arm_jit_gate_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-flat-shm-cache-v1-r1' "$arm_jit_gate_manifest"
    grep -Fxq 'scope=WTF.PlatformEnable.32bit-jit-gate' "$arm_jit_gate_manifest"
    grep -Fxq 'jit_tiers=llint+baseline+dfg' "$arm_jit_gate_manifest"
    grep -Fxq 'ftl=off' "$arm_jit_gate_manifest"
    grep -Fxq 'cloop=off' "$arm_jit_gate_manifest"
    grep -Fxq 'float_abi=softfp' "$arm_jit_gate_manifest"
    grep -Fxq 'qnx_icache_flush=msync_invalid_icache' "$arm_jit_gate_manifest"
    grep -Fxq 'public_abi=must-match-parent' "$arm_jit_gate_manifest"
    grep -Eq '^measured_jsc_jit_symbols=[1-9][0-9]*$' "$arm_jit_gate_manifest" \
        || { echo "QNX ARM JIT gate V1 manifest lacks a measured JIT symbol count" >&2; exit 98; }
    grep -Eq '^measured_jsc_dfg_symbols=[1-9][0-9]*$' "$arm_jit_gate_manifest" \
        || { echo "QNX ARM JIT gate V1 manifest lacks a measured DFG symbol count" >&2; exit 98; }
    grep -Eq '^measured_llint_entry_symbols=[1-9][0-9]*$' "$arm_jit_gate_manifest" \
        || { echo "QNX ARM JIT gate V1 manifest lacks a measured LLInt symbol count" >&2; exit 98; }
    if [[ $(wc -l < "$arm_jit_gate_source_hash") -ne 2 ]]; then
        echo "QNX ARM JIT gate V1 SHA256 manifest must contain one source and one engine" >&2
        exit 98
    fi
    mapfile -t arm_jit_gate_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$arm_jit_gate_source_hash"
    )
    if [[ ${#arm_jit_gate_engine_hashes[@]} -ne 1 \
        || ! ${arm_jit_gate_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ( "$require_qnx_softfp_jit_abi_v1" != 1 \
            && ${arm_jit_gate_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX ARM JIT gate V1 SHA256 does not identify the active engine" >&2
        exit 98
    fi
    # The JIT worklist thread only exists when ENABLE(JIT) code was compiled;
    # its name string is the cheapest truthful binary witness here (symbol
    # counts were enforced at engine build time against this exact hash).
    grep -aFq 'JIT Worklist Helper Thread' \
        "$runtime/lib/libWPEWebKit-2.0.so.1" \
        || { echo "QNX ARM JIT gate V1 binary witness is missing" >&2; exit 98; }
elif [[ -f "$arm_jit_gate_manifest" || -f "$arm_jit_gate_source_hash" ]]; then
    echo "QNX ARM JIT gate V1 provenance is present without an explicit requirement" >&2
    exit 99
fi

launch_failure_manifest="$runtime/lib/build-provenance/QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt"
launch_failure_source_hash="$runtime/lib/build-provenance/qnx-launch-failure-v1-sha256.txt"
if [[ "$require_qnx_launch_failure_v1" == 1 ]]; then
    test -f "$launch_failure_manifest" \
        || { echo "Required QNX launch-failure V1 manifest is missing" >&2; exit 100; }
    test -f "$launch_failure_source_hash" \
        || { echo "Required QNX launch-failure V1 SHA256 manifest is missing" >&2; exit 100; }
    grep -Fxq 'profile=bb10browser-2444-qnx-arm-jit-v1' "$launch_failure_manifest"
    grep -Fxq 'scope=WebKit.UIProcess.Launcher.glib' "$launch_failure_manifest"
    grep -Fxq 'fatal_g_error_paths=3-converted-to-failed-launch' "$launch_failure_manifest"
    grep -Fxq 'recovery=WebProcessProxy.processDidTerminateOrFailedToLaunch+NetworkProcessProxy.networkProcessDidTerminate' "$launch_failure_manifest"
    if [[ $(wc -l < "$launch_failure_source_hash") -ne 2 ]]; then
        echo "QNX launch-failure V1 SHA256 manifest must contain one source and one engine" >&2
        exit 100
    fi
    mapfile -t launch_failure_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$launch_failure_source_hash"
    )
    if [[ ${#launch_failure_engine_hashes[@]} -ne 1 \
        || ! ${launch_failure_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ( "$require_qnx_softfp_jit_abi_v1" != 1 \
            && ${launch_failure_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX launch-failure V1 SHA256 does not identify the active engine" >&2
        exit 100
    fi
    grep -aFq 'Spawned child process died immediately after launch' \
        "$runtime/lib/libWPEWebKit-2.0.so.1" \
        || { echo "QNX launch-failure V1 binary witness is missing" >&2; exit 100; }
    if grep -aFq 'Spawned process died immediately. This should not happen.' \
        "$runtime/lib/libWPEWebKit-2.0.so.1"; then
        echo "QNX launch-failure V1 fatal path is still present in the engine" >&2
        exit 100
    fi
elif [[ -f "$launch_failure_manifest" || -f "$launch_failure_source_hash" ]]; then
    echo "QNX launch-failure V1 provenance is present without an explicit requirement" >&2
    exit 101
fi

softfp_jit_manifest="$runtime/lib/build-provenance/QNX_SOFTFP_JIT_ABI_V1_BUILD_MANIFEST.txt"
softfp_jit_source_hash="$runtime/lib/build-provenance/qnx-softfp-jit-abi-v1-sha256.txt"
if [[ "$require_qnx_softfp_jit_abi_v1" == 1 ]]; then
    test -f "$softfp_jit_manifest" \
        || { echo "Required QNX softfp JIT ABI V1 manifest is missing" >&2; exit 102; }
    test -f "$softfp_jit_source_hash" \
        || { echo "Required QNX softfp JIT ABI V1 SHA256 manifest is missing" >&2; exit 102; }
    grep -Fxq 'profile=bb10browser-2444-qnx-softfp-jit-v1' "$softfp_jit_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-arm-jit-v1-r1' "$softfp_jit_manifest"
    grep -Fxq 'double_arguments=even-aligned-gpr-pairs' "$softfp_jit_manifest"
    grep -Fxq 'double_returns=r0r1-republished-to-returnValueFPR' "$softfp_jit_manifest"
    grep -Fxq 'emitter=setupSoftfpCrossArgs-moveDoubleToInts' "$softfp_jit_manifest"
    grep -Fxq 'float_abi=softfp' "$softfp_jit_manifest"
    grep -Eq '^measured_jsc_dfg_symbols=[1-9][0-9]*$' "$softfp_jit_manifest" \
        || { echo "QNX softfp JIT ABI V1 manifest lacks a measured DFG symbol count" >&2; exit 102; }
    if [[ $(wc -l < "$softfp_jit_source_hash") -ne 3 ]]; then
        echo "QNX softfp JIT ABI V1 SHA256 manifest must contain two sources and one engine" >&2
        exit 102
    fi
    mapfile -t softfp_jit_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$softfp_jit_source_hash"
    )
    if [[ ${#softfp_jit_engine_hashes[@]} -ne 1 \
        || ! ${softfp_jit_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ( "$require_e1_integrated" != 1 \
            && ${softfp_jit_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX softfp JIT ABI V1 SHA256 does not identify the active engine" >&2
        exit 102
    fi
    grep -aFq 'JIT Worklist Helper Thread' \
        "$runtime/lib/libWPEWebKit-2.0.so.1" \
        || { echo "QNX softfp JIT ABI V1 binary witness is missing" >&2; exit 102; }
elif [[ -f "$softfp_jit_manifest" || -f "$softfp_jit_source_hash" ]]; then
    echo "QNX softfp JIT ABI V1 provenance is present without an explicit requirement" >&2
    exit 103
fi

e1_manifest="$runtime/lib/build-provenance/E1_INTEGRATED_BUILD_MANIFEST.txt"
e1_artifact_gate="$runtime/lib/build-provenance/E1_INTEGRATED_ARTIFACT_GATE.txt"
e1_library_hash="$runtime/lib/build-provenance/e1-integrated-library-sha256.txt"
if [[ "$require_e1_integrated" == 1 ]]; then
    test -f "$e1_manifest" \
        || { echo "Required E1 integrated build manifest is missing" >&2; exit 104; }
    test -f "$e1_artifact_gate" \
        || { echo "Required E1 integrated external artifact gate is missing" >&2; exit 104; }
    test -f "$e1_library_hash" \
        || { echo "Required E1 integrated library SHA256 is missing" >&2; exit 104; }
    for e1_required_file in \
        QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt \
        QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt \
        KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt \
        WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt \
        WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt \
        QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt \
        qnx-worker-scheduling-e1-sha256.txt \
        qnx-dom-loading-fastpath-e1-sha256.txt \
        keyboard-priority-e1-sha256.txt \
        webcore-phase-telemetry-v1-sha256.txt \
        webprocess-mimalloc-e1-sha256.txt \
        qnx-release-hotpath-pruning-e1-sha256.txt \
        e1-integrated-tools-sha256.txt; do
        test -s "$runtime/lib/build-provenance/$e1_required_file" \
            || { echo "Required E1 integrated evidence is missing: $e1_required_file" >&2; exit 104; }
    done

    grep -Fxq 'profile=bb10browser-2444-e1-integrated-r1' "$e1_manifest"
    grep -Fxq 'parent=bb10browser-2444-qnx-softfp-jit-v1-r1' "$e1_manifest"
    grep -Fxq 'patch_order=worker-dom-mimalloc-keyboard-telemetry-release-hotpath' "$e1_manifest"
    grep -Fxq 'engine_jit=compiled-softfp-baseline-dfg' "$e1_manifest"
    grep -Fxq 'application_jit_policy=default-off-separate-app-setting' "$e1_manifest"
    grep -Fxq 'pgo_mode=off' "$e1_manifest"
    grep -Fxq 'pgo=off-e1-baseline' "$e1_manifest"
    grep -Fxq 'runtime_knob_ab=process-restart-required' "$e1_manifest"
    grep -Fxq 'release_hotpath_ab=fixed-safe-cleanup-not-runtime-switch' "$e1_manifest"
    grep -Fxq 'performance_priority=js-dom-loading-then-typing-then-webapps' "$e1_manifest"
    grep -Fxq 'mimalloc_scope=webprocess-wtf-fastmalloc-opt-in' "$e1_manifest"
    grep -Fxq 'mimalloc_initialization=explicit-lazy' "$e1_manifest"
    grep -Fxq 'mimalloc_generic_constructor=absent' "$e1_manifest"
    grep -Fxq 'mimalloc_guarded_destructor=present' "$e1_manifest"
    grep -Fxq 'mimalloc_device_probe=rooted-unsigned-pass' "$e1_manifest"
    grep -Fxq 'source_prerequisites=qnx-worker-microtask-v1+qnx-messageport-v1' \
        "$runtime/lib/build-provenance/QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt"

    for e1_gate in \
        'profile=bb10browser-2444-e1-integrated-r1' \
        'public_abi=match' \
        'public_dynsym_version_visibility=match' \
        'needed_soname=match' \
        'selected_elf_header=match' \
        'version_requirements=match' \
        'new_allocator_definitions=none' \
        'new_tls_atomic_helpers=none' \
        'textrel=absent' \
        'executable_stack_request=not-detected' \
        'pgo=absent' \
        'status=pass'; do
        grep -Fxq "$e1_gate" "$e1_artifact_gate" \
            || { echo "Required E1 external artifact gate is missing: $e1_gate" >&2; exit 104; }
    done

    e1_gate_candidate_hash=$(awk -F= \
        '$1 == "candidate_sha256" { print tolower($2) }' \
        "$e1_artifact_gate")
    if [[ ! "$e1_gate_candidate_hash" =~ ^[0-9a-f]{64}$ \
        || "$e1_gate_candidate_hash" != "$active_artifact_engine_hash" ]]; then
        echo "E1 external artifact gate does not identify the active unstripped engine" >&2
        exit 104
    fi
    mapfile -t e1_library_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$e1_library_hash"
    )
    if [[ ${#e1_library_engine_hashes[@]} -ne 1 \
        || ! ${e1_library_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${e1_library_engine_hashes[0]} != "$active_artifact_engine_hash" ]]; then
        echo "E1 integrated library SHA256 does not identify the active engine" >&2
        exit 104
    fi
    for e1_hash_name in \
        qnx-worker-scheduling-e1-sha256.txt \
        qnx-dom-loading-fastpath-e1-sha256.txt \
        keyboard-priority-e1-sha256.txt \
        webcore-phase-telemetry-v1-sha256.txt \
        webprocess-mimalloc-e1-sha256.txt \
        qnx-release-hotpath-pruning-e1-sha256.txt; do
        mapfile -t e1_component_engine_hashes < <(
            awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
                "$runtime/lib/build-provenance/$e1_hash_name"
        )
        if [[ ${#e1_component_engine_hashes[@]} -ne 1 \
            || ! ${e1_component_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
            || ${e1_component_engine_hashes[0]} != "$active_artifact_engine_hash" ]]; then
            echo "E1 component SHA256 does not identify the active engine: $e1_hash_name" >&2
            exit 104
        fi
    done

    for e1_binary_witness in \
        BB10_WPE_WORKER_MICROTASK_BUDGET \
        BB10_WPE_MESSAGEPORT_HANDLER_COALESCING \
        BB10_WPE_DOM_CACHE_PRESERVE_HITS \
        BB10_WPE_STYLE_DEDUP_CACHE_ENTRIES \
        BB10_WPE_SELECTOR_QUERY_CACHE_ENTRIES \
        BB10_WPE_LARGE_IMAGE_ASYNC_VISIBLE \
        BB10_WPE_LOADING_VISIBLE_TILES_ONLY \
        BB10_WPE_LOADING_STYLE_FRAME_COALESCE \
        BB10_WPE_QNX_RENDER_TIMER_FALLBACK \
        'WPE_KEY_PRESENT_PROXY feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1' \
        BB10_WPE_WEBCORE_PHASE_TELEMETRY \
        BB10_WPE_PROCESS_ALLOCATOR \
        BB10_WPE_DIAGNOSTIC_TRACE; do
        grep -aFq "$e1_binary_witness" \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "E1 active engine binary witness is missing: $e1_binary_witness" >&2; exit 104; }
    done
elif [[ -f "$e1_manifest" || -f "$e1_artifact_gate" \
    || -f "$e1_library_hash" ]]; then
    echo "E1 integrated provenance is present without an explicit requirement" >&2
    exit 105
fi

if [[ "$require_worker_runtime_r2" == 1 \
    && ! -f "$runtime/lib/build-provenance/QNX_WORKER_RUNTIME_R2_BUILD_MANIFEST.txt" ]]; then
    echo "Required QNX Worker runtime R2 build manifest is missing" >&2
    exit 40
fi

if [[ "$require_wasm_llint" == 1 \
    && ! -f "$runtime/lib/build-provenance/WASM_LLINT_BUILD_MANIFEST.txt" ]]; then
    echo "Required WebAssembly LLInt build manifest is missing" >&2
    exit 37
fi

# Brotli is a dependency-stack capability rather than a WebKit artifact.  If
# the decoder is present, keep its build truth gate next to the engine gates;
# refusing an untraceable decoder avoids producing a capability BAR whose
# network stack cannot be reproduced later.
if compgen -G "$deps/lib/libbrotlidec.so*" > /dev/null; then
    brotli_manifest=/deps/BROTLI_BUILD_MANIFEST.txt
    test -f "$brotli_manifest" \
        || { echo "Brotli runtime is missing its build manifest" >&2; exit 38; }
    cp "$brotli_manifest" \
        "$runtime/lib/build-provenance/BROTLI_BUILD_MANIFEST.txt"
elif [[ "$require_brotli" == 1 ]]; then
    echo "Required Brotli decoder runtime is missing" >&2
    exit 39
fi

# Strip only the runtime staging copy. The unstripped engine artifact remains
# untouched in the read-only artifact volume for crash symbolization.
webkit_runtime="$runtime/lib/libWPEWebKit-2.0.so.1"
webkit_size_before=$(wc -c < "$webkit_runtime")
"$strip" --strip-unneeded "$webkit_runtime"
webkit_size_after=$(wc -c < "$webkit_runtime")
if (( webkit_size_after >= webkit_size_before )); then
    echo "WebKit runtime strip did not reduce the staging DSO: before=$webkit_size_before after=$webkit_size_after" >&2
    exit 35
fi
"$readelf" -d "$webkit_runtime" | grep -Fq 'Library soname: [libWPEWebKit-2.0.so.1]'
webkit_staged_hash=$(sha256sum "$webkit_runtime" | awk '{ print tolower($1) }')
if [[ -n "$active_scroll_priority_version" ]]; then
    active_scroll_priority_staged_hash_name="scroll-priority-v${active_scroll_priority_version}-staged-sha256.txt"
    printf '%s  %s\n' "$webkit_staged_hash" 'lib/libWPEWebKit-2.0.so.1' \
        > "$runtime/lib/build-provenance/$active_scroll_priority_staged_hash_name"
    cat > "$runtime/lib/build-provenance/ACTIVE_SCROLL_PRIORITY_PROFILE.txt" <<EOF
version=$active_scroll_priority_version
profile=$active_scroll_priority_profile
manifest=$active_scroll_priority_manifest_name
source_hash_manifest=$active_scroll_priority_source_hash_name
staged_hash_manifest=$active_scroll_priority_staged_hash_name
EOF
fi
echo "WPE2444_RUNTIME_STRIP_OK before=$webkit_size_before after=$webkit_size_after file=$webkit_runtime"

cp -L "$artifacts/libexec/wpe-webkit-2.0/WPEWebProcess" \
    "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
cp -L "$artifacts/libexec/wpe-webkit-2.0/WPENetworkProcess" \
    "$runtime/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
cp -L "$artifacts/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so" \
    "$runtime/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so"
if [[ -f "$artifacts/lib/wpe-webkit-2.0/libWPEWebInspectorResources.so" ]]; then
    cp -L "$artifacts/lib/wpe-webkit-2.0/libWPEWebInspectorResources.so" \
        "$runtime/lib/wpe-webkit-2.0/libWPEWebInspectorResources.so"
fi

common_flags=(
    --sysroot="$qnx_target"
    -march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp
    -fPIC
)
app_build_flags=(-O2 -Wall -Wextra -Werror)
if [[ "$build_flavor" == Release ]]; then
    app_build_flags+=(-DNDEBUG -DBB10_BUILD_DIAGNOSTICS=0)
else
    app_build_flags+=(-g -DBB10_BUILD_DIAGNOSTICS=1)
fi
link_paths=(
    -L"$deps/lib"
    -L"$qnx_target/usr/lib"
    -L"$qnx_target/lib"
    -Wl,-rpath-link,"$deps/lib"
    -Wl,-rpath-link,"$qnx_target/usr/lib"
)

"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror "${common_flags[@]}" \
    /project/tools/runtime/wpe-process-env-wrapper.c \
    -o "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess"
cp "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess" \
    "$runtime/libexec/wpe-webkit-2.0/WPENetworkProcess"

"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror -shared "${common_flags[@]}" \
    -I"$deps/include/wpe-1.0" \
    -I"$toolchain/include" \
    /project/tools/runtime/wpe-bb10-backend.c \
    -o "$runtime/lib/libWPEBackend-bb10.so" \
    "${link_paths[@]}" -lwpe-1.0 -lscreen -lEGL -lsocket
grep -aFq 'BB10_BACKEND_DIRECT_SCROLL_FENCE_V4' \
    "$runtime/lib/libWPEBackend-bb10.so"
grep -aFq 'BB10_BACKEND_SCROLL_STATE_V9' \
    "$runtime/lib/libWPEBackend-bb10.so"
grep -aFq 'BB10_BACKEND_SURFACE_ACK_V4' \
    "$runtime/lib/libWPEBackend-bb10.so"
grep -aFq 'BB10_BACKEND_MULTI_VIEW_CHROME_V2' \
    "$runtime/lib/libWPEBackend-bb10.so"
grep -aFq 'BB10_WPE_ASYNC_SCROLL_OVERLAY' \
    "$runtime/lib/libWPEWebKit-2.0.so.1"

"$cc" -std=gnu11 "${app_build_flags[@]}" "${common_flags[@]}" \
    -DUSING_GL20 \
    -I/project \
    -I"$deps/include" \
    -I"$deps/include/glib-2.0" \
    -I"$deps/lib/glib-2.0/include" \
    -I"$deps/include/freetype2" \
    -I"$toolchain/include" \
    /project/main.c /project/bbutil.c /project/hangul.c \
    -o "$runtime/BB10Browser44" \
    "${link_paths[@]}" \
    -Wl,-z,now \
    -lbps -lscreen -lEGL -lGLESv2 \
    "$deps/lib/libfreetype.so" \
    "$deps/lib/libpng16.so" \
    "$deps/lib/libgobject-2.0.so" \
    "$deps/lib/libglib-2.0.so" \
    "$deps/lib/libffi.so" \
    "$deps/lib/libpcre2-8.so" \
    "$deps/lib/libintl.so" \
    -lsocket -lm

if [[ "$build_flavor" == Release ]]; then
    "$strip" --strip-unneeded "$runtime/BB10Browser44"
fi
echo "BB10_APP_BUILD flavor=$build_flavor binary=$runtime/BB10Browser44 size=$(wc -c < "$runtime/BB10Browser44")"

chmod 755 \
    "$runtime/BB10Browser44" \
    "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess" \
    "$runtime/libexec/wpe-webkit-2.0/WPENetworkProcess" \
    "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess.bin" \
    "$runtime/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"

"$readelf" -h "$runtime/BB10Browser44"
"$readelf" -d "$runtime/BB10Browser44"
"$readelf" -sW "$runtime/lib/libWPEBackend-bb10.so" | grep _wpe_loader_interface

runtime_manifest="$runtime/lib/build-provenance/runtime-sha256.txt"
(
    cd "$runtime"
    find . -type f \
        ! -path './lib/build-provenance/runtime-sha256.txt' \
        -print0 \
        | sort -z \
        | xargs -0 sha256sum
) > "$runtime_manifest"
