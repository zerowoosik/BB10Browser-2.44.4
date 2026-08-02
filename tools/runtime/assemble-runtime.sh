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
require_e2_pgo_generate=${BB10_REQUIRE_E2_PGO_GENERATE:-0}
require_e3_pgo_use=${BB10_REQUIRE_E3_PGO_USE:-0}
pgo_parent_e1_artifact_root=${BB10_PGO_PARENT_E1_ARTIFACT_ROOT:-}
expected_pgo_parent_e1_artifact_volume=bb10browser-2444-artifacts-e1-integrated-r3
expected_pgo_parent_e1_git_head=e1496090f830ced6f7e86426ffeec6737eac3ba8
expected_pgo_parent_e1_webkit_sha256=db58cc7765160e5c68a8c70eafb024f0a478887aeef9186e9cefd3138d401846
expected_pgo_parent_e1_build_manifest_sha256=995c61903d6ff4bf09ea2548dd6f3f9a580c6ecdb274f4225cc467f939294e06
expected_pgo_parent_e1_artifact_gate_sha256=95865035e010fe3c925130985d1f8ade87fa96dfcb40581f7068762d91a1e83b
expected_e1_keyboard_manifest_sha256=42f16526fc2077bae4a9faaa53f7dbd5001ff5b98aac03c0413dc4e44bfa7c62
expected_pgo_historical_v11_engine_sha256=cb791bfc3551f38a3388dc4798b646d82b81d727d65b6ac7b4d19315ba350572
expected_pgo_historical_v12_v20_engine_sha256=61a59e6cdd8bcf9278af648c5ee52126b2cbf83adb06815c00a8a117468dd81e
expected_pgo_historical_worker_engine_sha256=465fdde69ae4357ecfd8e61f2ea18787a883fad915428dd4836acde667d16347
expected_pgo_historical_messageport_engine_sha256=7da7ba9fb56979c76b6b315b66199ededab3be54df06b0f36d86a1c8da61c592
expected_pgo_historical_short_digest_engine_sha256=7fc7e055c6bce619f04ea2bd12b1df8134f8c9452a1dd560577589cb3e7e614c
expected_pgo_historical_flat_shm_engine_sha256=47604158ccb717f9d497e349347d9c75a32c8f7c820ded9732979c344442185c
e2_r4_repair_manifest_name=E2_PGO_NETWORK_DUMP_V2_REPAIR_MANIFEST.txt
e2_r4_repair_artifact_gate_name=E2_PGO_NETWORK_DUMP_V2_REPAIR_GATE.txt
e2_r4_repair_complete_name=E2_PGO_NETWORK_DUMP_V2_REPAIR_COMPLETE.txt
e2_r4_repair_checkpoint_name=E2_PGO_NETWORK_DUMP_V2_REPAIR_BUILD_CHECKPOINT.txt
e2_r4_repair_install_hash_name=E2_PGO_NETWORK_DUMP_V2_REPAIR_INSTALL_SHA256.txt
e2_r4_parent_r3_directory_name=parent-r3
e2_r4_parent_r3_index_name=PARENT_R3_EVIDENCE_SHA256.txt
e3_complete_name=E3_PGO_USE_COMPLETE.txt
e3_rebuild_state_name=PGO_STAGE_REBUILD_STATE.txt
expected_e2_r4_engine_sha256=2210d5fd14d480c78f28c48a2b0ce4a8bf0b206a8c7ae97bcbd122f2a65ed161
expected_e2_r4_staged_engine_sha256=4d55fa5fd57a1d59ad7d0f3c39682e21d988b7c3ebea34920d4be99927c6e6d9
expected_e2_r4_source_tree_sha256=6c178407d476b0ca307832ff0b09c1fbf6c5a4921069a6c93ff1ddf38a523dcb
expected_e2_r4_repair_manifest_sha256=a9597b85fa5679e4361868a437559a12bbbf9712689ae4c419172cb401d61503
expected_e2_r4_repair_artifact_gate_sha256=ff5e3c33873bd2637137a03b7aad513105255454c06acc44696de6da8a2586c6
expected_e2_r4_repair_complete_sha256=6cbfd889b86fa8dcb79750a1cf84c9b0bd24a44f68a4147730c251b01cbb534d
expected_e2_r4_repair_checkpoint_sha256=d82fc9e558f771033feb2811da846fe97731e26fa7c095cefd55cc326ae1e36e
expected_e2_r4_repair_install_hash_sha256=d3daadadf301382edcfbfb41a18ad020207111a66ddd5a85a87dee9831feeb1e
expected_e2_r4_parent_r3_index_sha256=36b02f0a300bde8f7a727e275b963eb6728db665749b8dfdda35d8b001544c0f
expected_e2_r4_parent_r3_archive_entry_count=211
expected_e2_r4_parent_r3_archive_tree_sha256=32bd183d2e4e249be042084e94bca27f5b3fe2f7d1b3ed5c9cd471d8c9b90dff
expected_e2_r3_allocator_evidence_sha256=ecba68f6c800fd3e9c7297d31edc200aba82678a9cab85e6dc0e4b3d9f1cca4c
expected_e2_r4_web_process_sha256=81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c
expected_e2_r4_network_process_sha256=f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2
expected_e2_r4_injected_bundle_sha256=9a431330597fbbdc58f08e59b91a2fbdb01bccac2fe790fea7a97f48a701bfb3
expected_e2_r4_tool_git_head=2853111089fcd564e82d80f493f89f62212fc5f1
expected_e2_r4_tool_tree=bdbf58d39a3dc910411944d72d4225bfa70c7889
expected_e2_r4_tool_bundle_sha256=d99ad45886a88a45fc119bf08dd86d382d390ee98163dfe561cff34376c9eeb7
expected_e2_r4_tool_archive_sha256=f4a4a778f5a0512f9f548c523e3b1a33962171f88ada994fcb1d943b83156e10
expected_e2_r4_repair_shell_sha256=2e53095ad511c78959bbea6c5ea865b8ce608966c96c7970aa384959dd74cf94
expected_e3_unattended_contracts=(
    'collection_mode=unattended-load-only'
    'collection_policy=general-web-unattended-load-only-v1'
    'promotion_scope=candidate-unattended-only'
    'canonical_promotion_allowed=false'
    'release_candidate_merge_eligible=true'
    'debug_candidate_merge_eligible=false'
    'explicit_unattended_promotion_authorized=true'
    'promotion_authorization=explicit-cli-switch'
    'interaction_scope=load-residency-only'
    'operator_interaction_requested=false'
    'manual_attestation_required=false'
    'collector_input_injected=false'
    'physical_user_interaction_observed=not-monitored'
    'navigation_completion_verified=false'
    'local_fixture_in_page_synthetic_events=true'
)
pgo_parent_e1_lineage_overlay_name=PGO_PARENT_E1_LINEAGE_OVERLAY.txt
pgo_parent_e1_lineage_overlay_active=0

read_exact_manifest_value() {
    local input=$1
    local key=$2
    awk -F= -v key="$key" '
        $1 == key && NF == 2 {
            value=$2
            count++
        }
        END {
            if (count != 1)
                exit 1
            print value
        }
    ' "$input"
}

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
case "$require_e2_pgo_generate" in
    0|1) ;;
    *) echo "E2 PGO generate requirement must be 0 or 1" >&2; exit 106 ;;
esac
case "$require_e3_pgo_use" in
    0|1) ;;
    *) echo "E3 PGO use requirement must be 0 or 1" >&2; exit 108 ;;
esac
integrated_stage_count=$((require_e1_integrated
    + require_e2_pgo_generate
    + require_e3_pgo_use))
if (( integrated_stage_count > 1 )); then
    echo "E1, E2 PGO generate, and E3 PGO use requirements are mutually exclusive" >&2
    exit 110
fi
integrated_family=0
integrated_stage=legacy
if [[ "$require_e1_integrated" == 1 ]]; then
    integrated_family=1
    integrated_stage=e1-off
elif [[ "$require_e2_pgo_generate" == 1 ]]; then
    integrated_family=1
    integrated_stage=e2-generate
elif [[ "$require_e3_pgo_use" == 1 ]]; then
    integrated_family=1
    integrated_stage=e3-use
fi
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
if [[ "$integrated_family" == 1 \
    && "$require_qnx_softfp_jit_abi_v1" != 1 ]]; then
    echo "The integrated E1/E2/E3 family requires the QNX softfp JIT ABI V1 lineage" >&2
    exit 104
fi
if [[ "$integrated_family" == 1 \
    && "$require_qnx_launch_failure_v1" != 1 ]]; then
    echo "The integrated E1/E2/E3 family requires the QNX launch-failure V1 lineage" >&2
    exit 105
fi

export QNX_HOST="$qnx_host"
export QNX_TARGET="$qnx_target"
export QNX_PREBUILT="$qnx_host/arm-blackberry-qnx8eabi"
export QNX_PREBUILT_GCCLIB="$gcc_lib"
export QNX_INC="$toolchain/include"
export LD_LIBRARY_PATH="$qnx_host/arm-blackberry-qnx8eabi/lib64${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export PATH="$toolchain/bin:$PATH"

path_mount_is_readonly() {
    local resolved
    resolved=$(readlink -f "$1")
    awk -v target="$resolved" '
        function contains(path, mount_path) {
            if (mount_path == "/")
                return index(path, "/") == 1
            return path == mount_path || index(path, mount_path "/") == 1
        }
        {
            split($0, halves, " - ")
            count = split(halves[1], fields, " ")
            if (count < 6)
                next
            mount_path = fields[5]
            options = fields[6]
            gsub(/\\040/, " ", mount_path)
            gsub(/\\011/, "\t", mount_path)
            gsub(/\\134/, "\\", mount_path)
            if (contains(target, mount_path) && length(mount_path) > best) {
                best = length(mount_path)
                readonly = (("," options ",") ~ /,ro,/)
            }
        }
        END { exit !(best > 0 && readonly) }
    ' /proc/self/mountinfo
}

assert_file_sha256() {
    local path=$1
    local expected=$2
    local label=$3
    local actual
    test -s "$path" \
        || { echo "$label is missing: $path" >&2; exit 106; }
    actual=$(sha256sum "$path" | awk '{ print tolower($1) }')
    [[ "$actual" == "$expected" ]] \
        || { echo "$label SHA256 mismatch actual=$actual expected=$expected" >&2; exit 106; }
}

compute_evidence_tree_contract() {
    local root=$1
    shift
    python3 - "$root" "$@" <<'PY'
import hashlib
import os
import pathlib
import stat
import sys

root = pathlib.Path(sys.argv[1]).resolve(strict=True)
excluded_top_level = set(sys.argv[2:])
paths = []
for path in root.rglob("*"):
    relative_path = path.relative_to(root)
    if relative_path.parts and relative_path.parts[0] in excluded_top_level:
        continue
    paths.append(path)
paths.sort(key=lambda path: os.fsencode(path.relative_to(root).as_posix()))

outer = hashlib.sha256()
count = 0
for path in paths:
    relative = path.relative_to(root).as_posix()
    if "\n" in relative or "\t" in relative:
        raise SystemExit(
            f"unsupported control character in evidence path: {relative!r}"
        )
    info = path.lstat()
    mode = stat.S_IMODE(info.st_mode)
    if stat.S_ISDIR(info.st_mode):
        row = f"D\t{mode:04o}\t0\t-\t{relative}\n"
    elif stat.S_ISREG(info.st_mode):
        digest = hashlib.sha256()
        with path.open("rb") as handle:
            for chunk in iter(lambda: handle.read(1024 * 1024), b""):
                digest.update(chunk)
        row = (
            f"F\t{mode:04o}\t{info.st_size}\t{digest.hexdigest()}"
            f"\t{relative}\n"
        )
    elif stat.S_ISLNK(info.st_mode):
        target = os.readlink(path)
        if "\n" in target or "\t" in target:
            raise SystemExit(
                f"unsupported control character in evidence symlink: {relative}"
            )
        digest = hashlib.sha256(target.encode("utf-8")).hexdigest()
        row = f"L\t{mode:04o}\t{len(target)}\t{digest}\t{relative}\n"
    else:
        raise SystemExit(f"unsupported special evidence entry: {path}")
    outer.update(row.encode("utf-8"))
    count += 1
print(f"{count} {outer.hexdigest()}")
PY
}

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
e2_r3_flat_canonical_evidence=(
    E2_PGO_GENERATE_BUILD_MANIFEST.txt
    E2_PGO_GENERATE_ARTIFACT_GATE.txt
    E2_PGO_GENERATE_COMPLETE.txt
    E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt
    PGO_STAGE_REBUILD_STATE.txt
    e2-pgo-generate-library-sha256.txt
    install-sha256.txt
    e2-pgo-generate-build-graph-audit.txt
    PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt
    E2_PGO_COMDAT_OBJECT_CENSUS.txt
    e2-generate-stack-link-preflight.txt
    e2-pgo-generate-gnu-stack-evidence.txt
    QNX_PGO_EXPLICIT_DUMP_V1_SOURCE_MANIFEST.txt
    e2-pgo-generate-ninja-commands.txt
    e2-pgo-generate-eligible-compile-commands.txt
    e2-pgo-generate-tools-sha256.txt
)
if [[ "$integrated_stage" == e2-generate ]]; then
    for e2_r3_flat_evidence_name in \
        "${e2_r3_flat_canonical_evidence[@]}"; do
        test ! -e "/artifacts/bootstrap/$e2_r3_flat_evidence_name" \
            || { echo "E2 r3 canonical evidence remains active at the r4 artifact root: $e2_r3_flat_evidence_name" >&2; exit 106; }
    done
fi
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
    E2_PGO_GENERATE_BUILD_MANIFEST.txt \
    E2_PGO_GENERATE_ARTIFACT_GATE.txt \
    E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt \
    E3_PGO_USE_BUILD_MANIFEST.txt \
    E3_PGO_USE_ARTIFACT_GATE.txt \
    E3_PGO_USE_COMPLETE.txt \
    E3_PGO_PROFILE_INPUT_MANIFEST.txt \
    PGO_STAGE_REBUILD_STATE.txt \
    PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt \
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
    e2-pgo-generate-library-sha256.txt \
    e2-pgo-generate-tools-sha256.txt \
    e3-pgo-use-library-sha256.txt \
    e3-pgo-use-tools-sha256.txt \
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

e2_r4_parent_r3_runtime_root=
if [[ "$integrated_stage" == e2-generate ]]; then
    e2_r4_artifact_root=/artifacts/bootstrap
    e2_r4_parent_r3_artifact_root="$e2_r4_artifact_root/$e2_r4_parent_r3_directory_name"
    e2_r4_parent_r3_runtime_root="$runtime/lib/build-provenance/$e2_r4_parent_r3_directory_name"
    path_mount_is_readonly "$e2_r4_artifact_root" \
        || { echo "E2 r4 active artifact mount is not read-only" >&2; exit 106; }
    for e2_r4_active_evidence_name in \
        "$e2_r4_repair_manifest_name" \
        "$e2_r4_repair_artifact_gate_name" \
        "$e2_r4_repair_complete_name" \
        "$e2_r4_repair_checkpoint_name" \
        "$e2_r4_repair_install_hash_name"; do
        test -f "$e2_r4_artifact_root/$e2_r4_active_evidence_name" \
            && test ! -L "$e2_r4_artifact_root/$e2_r4_active_evidence_name" \
            && test -s "$e2_r4_artifact_root/$e2_r4_active_evidence_name" \
            || { echo "Required active E2 r4 repair evidence is missing: $e2_r4_active_evidence_name" >&2; exit 106; }
    done
    assert_file_sha256 \
        "$e2_r4_artifact_root/$e2_r4_repair_manifest_name" \
        "$expected_e2_r4_repair_manifest_sha256" \
        "E2 r4 repair manifest"
    assert_file_sha256 \
        "$e2_r4_artifact_root/$e2_r4_repair_artifact_gate_name" \
        "$expected_e2_r4_repair_artifact_gate_sha256" \
        "E2 r4 repair artifact gate"
    assert_file_sha256 \
        "$e2_r4_artifact_root/$e2_r4_repair_complete_name" \
        "$expected_e2_r4_repair_complete_sha256" \
        "E2 r4 repair completion evidence"
    assert_file_sha256 \
        "$e2_r4_artifact_root/$e2_r4_repair_checkpoint_name" \
        "$expected_e2_r4_repair_checkpoint_sha256" \
        "E2 r4 repair build checkpoint"
    assert_file_sha256 \
        "$e2_r4_artifact_root/$e2_r4_repair_install_hash_name" \
        "$expected_e2_r4_repair_install_hash_sha256" \
        "E2 r4 repair install hash manifest"
    test -d "$e2_r4_parent_r3_artifact_root" \
        && test ! -L "$e2_r4_parent_r3_artifact_root" \
        || { echo "E2 r4 parent-r3 lineage directory is missing or unsafe" >&2; exit 106; }
    test -f "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
        && test ! -L "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
        || { echo "E2 r4 parent-r3 evidence index is missing or unsafe" >&2; exit 106; }
    assert_file_sha256 \
        "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
        "$expected_e2_r4_parent_r3_index_sha256" \
        "E2 r4 parent-r3 evidence index"
    [[ "$(read_exact_manifest_value \
            "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
            archive_entry_count)" \
            == "$expected_e2_r4_parent_r3_archive_entry_count" \
        && "$(read_exact_manifest_value \
            "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
            archive_tree_sha256)" \
            == "$expected_e2_r4_parent_r3_archive_tree_sha256" \
        && "$(read_exact_manifest_value \
            "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
            profile)" \
            == bb10browser-2444-e2-pgo-generate-r3 \
        && "$(read_exact_manifest_value \
            "$e2_r4_parent_r3_artifact_root/$e2_r4_parent_r3_index_name" \
            status)" == pass ]] \
        || { echo "E2 r4 parent-r3 lineage index contract mismatch" >&2; exit 106; }
    e2_r4_parent_r3_tree_contract=$(
        compute_evidence_tree_contract \
            "$e2_r4_parent_r3_artifact_root" \
            "$e2_r4_parent_r3_index_name"
    )
    [[ "$e2_r4_parent_r3_tree_contract" == \
        "$expected_e2_r4_parent_r3_archive_entry_count $expected_e2_r4_parent_r3_archive_tree_sha256" ]] \
        || { echo "E2 r4 parent-r3 lineage tree contract mismatch" >&2; exit 106; }
    while IFS= read -r -d '' e2_r4_parent_r3_entry; do
        e2_r4_parent_r3_entry_name=${e2_r4_parent_r3_entry#"$e2_r4_parent_r3_artifact_root"/}
        [[ "$e2_r4_parent_r3_entry_name" \
            == "$e2_r4_parent_r3_index_name" ]] \
            && continue
        test ! -e "$e2_r4_artifact_root/$e2_r4_parent_r3_entry_name" \
            || { echo "Parent-r3 evidence escaped its lineage-only directory: $e2_r4_parent_r3_entry_name" >&2; exit 106; }
    done < <(
        find "$e2_r4_parent_r3_artifact_root" \
            -mindepth 1 -maxdepth 1 -print0
    )
    for e2_r4_active_evidence_name in \
        "$e2_r4_repair_manifest_name" \
        "$e2_r4_repair_artifact_gate_name" \
        "$e2_r4_repair_complete_name" \
        "$e2_r4_repair_checkpoint_name" \
        "$e2_r4_repair_install_hash_name"; do
        cp "$e2_r4_artifact_root/$e2_r4_active_evidence_name" \
            "$runtime/lib/build-provenance/$e2_r4_active_evidence_name"
    done
    cp -a "$e2_r4_parent_r3_artifact_root" \
        "$e2_r4_parent_r3_runtime_root"
    diff -qr --no-dereference \
        "$e2_r4_parent_r3_artifact_root" \
        "$e2_r4_parent_r3_runtime_root"
    assert_file_sha256 \
        "$e2_r4_parent_r3_runtime_root/$e2_r4_parent_r3_index_name" \
        "$expected_e2_r4_parent_r3_index_sha256" \
        "Staged E2 r4 parent-r3 evidence index"
    [[ "$(compute_evidence_tree_contract \
            "$e2_r4_parent_r3_runtime_root" \
            "$e2_r4_parent_r3_index_name")" \
        == "$e2_r4_parent_r3_tree_contract" ]] \
        || { echo "Staged E2 r4 parent-r3 lineage tree changed during copy" >&2; exit 106; }
fi

# E2/E3 stage manifests are the sole current-engine authority. E2 r4 keeps its
# active repair truth at the artifact root and archives the byte-exact r3
# evidence under parent-r3 as lineage only. PGO artifact volumes omit the old
# V10..V20 per-engine hash lineage, so import that deeper lineage only from the
# exact E1 parent after validating both sides of the four-hash parent chain.
# Historical evidence never becomes authority for the active PGO engine.
pgo_historical_lineage_files=(
    SCROLL_PRIORITY_V10_BUILD_MANIFEST.txt
    SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt
    scroll-priority-v11-sha256.txt
    SCROLL_PRIORITY_V12_BUILD_MANIFEST.txt
    scroll-priority-v12-sha256.txt
    SCROLL_PRIORITY_V13_BUILD_MANIFEST.txt
    scroll-priority-v13-sha256.txt
    SCROLL_PRIORITY_V14_BUILD_MANIFEST.txt
    scroll-priority-v14-sha256.txt
    SCROLL_PRIORITY_V15_BUILD_MANIFEST.txt
    scroll-priority-v15-sha256.txt
    SCROLL_PRIORITY_V16_BUILD_MANIFEST.txt
    scroll-priority-v16-sha256.txt
    SCROLL_PRIORITY_V17_BUILD_MANIFEST.txt
    scroll-priority-v17-sha256.txt
    SCROLL_PRIORITY_V18_BUILD_MANIFEST.txt
    scroll-priority-v18-sha256.txt
    SCROLL_QUEUE_V19_BUILD_MANIFEST.txt
    scroll-queue-v19-sha256.txt
    INPUT_GATE_V20_BUILD_MANIFEST.txt
    input-gate-v20-sha256.txt
    QNX_WORKER_MICROTASK_FAIRNESS_V1_BUILD_MANIFEST.txt
    qnx-worker-microtask-fairness-v1-sha256.txt
    QNX_MESSAGEPORT_DISPATCH_V1_BUILD_MANIFEST.txt
    qnx-messageport-dispatch-v1-sha256.txt
    QNX_SHORT_DIGEST_V1_BUILD_MANIFEST.txt
    qnx-short-digest-v1-sha256.txt
    QNX_FLAT_SHM_CACHE_V1_BUILD_MANIFEST.txt
    qnx-flat-shm-cache-v1-sha256.txt
)
if [[ "$integrated_stage" == e2-generate \
    || "$integrated_stage" == e3-use ]]; then
    [[ "$pgo_parent_e1_artifact_root" == /parent-e1-artifacts ]] \
        || { echo "PGO parent E1 artifact root is missing or unexpected" >&2; exit 106; }
    path_mount_is_readonly "$pgo_parent_e1_artifact_root" \
        || { echo "PGO parent E1 artifact mount is not read-only" >&2; exit 106; }
    pgo_parent_e1_bootstrap="$pgo_parent_e1_artifact_root/bootstrap"
    pgo_parent_e1_engine="$pgo_parent_e1_bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5"
    pgo_parent_e1_manifest="$pgo_parent_e1_bootstrap/E1_INTEGRATED_BUILD_MANIFEST.txt"
    pgo_parent_e1_artifact_gate="$pgo_parent_e1_bootstrap/E1_INTEGRATED_ARTIFACT_GATE.txt"
    assert_file_sha256 \
        "$pgo_parent_e1_engine" \
        "$expected_pgo_parent_e1_webkit_sha256" \
        "PGO parent E1 engine"
    assert_file_sha256 \
        "$pgo_parent_e1_manifest" \
        "$expected_pgo_parent_e1_build_manifest_sha256" \
        "PGO parent E1 build manifest"
    assert_file_sha256 \
        "$pgo_parent_e1_artifact_gate" \
        "$expected_pgo_parent_e1_artifact_gate_sha256" \
        "PGO parent E1 artifact gate"
    for pgo_parent_e1_manifest_gate in \
        'profile=bb10browser-2444-e1-integrated-r1' \
        "git_head=$expected_pgo_parent_e1_git_head" \
        'pgo_mode=off' \
        'pgo=off-e1-baseline'; do
        grep -Fxq "$pgo_parent_e1_manifest_gate" "$pgo_parent_e1_manifest" \
            || { echo "PGO parent E1 manifest gate is missing: $pgo_parent_e1_manifest_gate" >&2; exit 106; }
    done
    for pgo_parent_e1_artifact_gate_value in \
        'profile=bb10browser-2444-e1-integrated-r1' \
        "candidate_sha256=$expected_pgo_parent_e1_webkit_sha256" \
        'status=pass'; do
        grep -Fxq "$pgo_parent_e1_artifact_gate_value" \
            "$pgo_parent_e1_artifact_gate" \
            || { echo "PGO parent E1 artifact gate is missing: $pgo_parent_e1_artifact_gate_value" >&2; exit 106; }
    done

    case "$integrated_stage" in
        e2-generate)
            pgo_stage_manifest_name=$e2_r4_repair_manifest_name
            pgo_stage_artifact_gate_name=$e2_r4_repair_artifact_gate_name
            ;;
        e3-use)
            pgo_stage_manifest_name=E3_PGO_USE_BUILD_MANIFEST.txt
            pgo_stage_artifact_gate_name=E3_PGO_USE_ARTIFACT_GATE.txt
            ;;
    esac
    pgo_stage_manifest="$runtime/lib/build-provenance/$pgo_stage_manifest_name"
    pgo_stage_artifact_gate="$runtime/lib/build-provenance/$pgo_stage_artifact_gate_name"
    for pgo_stage_lineage_evidence in \
        "$pgo_stage_manifest" "$pgo_stage_artifact_gate"; do
        test -s "$pgo_stage_lineage_evidence" \
            || { echo "PGO stage parent-lineage evidence is missing: $pgo_stage_lineage_evidence" >&2; exit 106; }
        for pgo_parent_field_gate in \
            "parent_e1_git_head=$expected_pgo_parent_e1_git_head" \
            "parent_e1_webkit_sha256=$expected_pgo_parent_e1_webkit_sha256" \
            "parent_e1_build_manifest_sha256=$expected_pgo_parent_e1_build_manifest_sha256" \
            "parent_e1_artifact_gate_sha256=$expected_pgo_parent_e1_artifact_gate_sha256"; do
            pgo_parent_field=${pgo_parent_field_gate%%=*}
            [[ $(grep -Fxc "$pgo_parent_field_gate" \
                    "$pgo_stage_lineage_evidence" || true) -eq 1 \
                && $(grep -Ec "^${pgo_parent_field}=" \
                    "$pgo_stage_lineage_evidence" || true) -eq 1 ]] \
                || { echo "PGO stage parent E1 field is missing, duplicated, or mismatched: $pgo_parent_field" >&2; exit 106; }
        done
    done

    for pgo_historical_lineage_name in \
        "${pgo_historical_lineage_files[@]}"; do
        test ! -e "/artifacts/bootstrap/$pgo_historical_lineage_name" \
            || { echo "PGO artifact unexpectedly contains historical per-engine lineage: $pgo_historical_lineage_name" >&2; exit 106; }
        pgo_parent_lineage_path="$pgo_parent_e1_bootstrap/$pgo_historical_lineage_name"
        test -s "$pgo_parent_lineage_path" \
            || { echo "Exact parent E1 lineage file is missing: $pgo_historical_lineage_name" >&2; exit 106; }
        pgo_expected_historical_engine_hash=
        case "$pgo_historical_lineage_name" in
            scroll-priority-v11-sha256.txt)
                pgo_expected_historical_engine_hash=$expected_pgo_historical_v11_engine_sha256
                ;;
            scroll-priority-v1[2-8]-sha256.txt|\
            scroll-queue-v19-sha256.txt|\
            input-gate-v20-sha256.txt)
                pgo_expected_historical_engine_hash=$expected_pgo_historical_v12_v20_engine_sha256
                ;;
            qnx-worker-microtask-fairness-v1-sha256.txt)
                pgo_expected_historical_engine_hash=$expected_pgo_historical_worker_engine_sha256
                ;;
            qnx-messageport-dispatch-v1-sha256.txt)
                pgo_expected_historical_engine_hash=$expected_pgo_historical_messageport_engine_sha256
                ;;
            qnx-short-digest-v1-sha256.txt)
                pgo_expected_historical_engine_hash=$expected_pgo_historical_short_digest_engine_sha256
                ;;
            qnx-flat-shm-cache-v1-sha256.txt)
                pgo_expected_historical_engine_hash=$expected_pgo_historical_flat_shm_engine_sha256
                ;;
        esac
        case "$pgo_historical_lineage_name" in
            *-sha256.txt)
                [[ "$pgo_expected_historical_engine_hash" \
                    =~ ^[0-9a-f]{64}$ ]] \
                    || { echo "No exact historical engine pin exists for: $pgo_historical_lineage_name" >&2; exit 106; }
                mapfile -t pgo_historical_engine_hashes < <(
                    awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ {
                        print tolower($1)
                    }' "$pgo_parent_lineage_path"
                )
                if [[ ${#pgo_historical_engine_hashes[@]} -ne 1 \
                    || ${pgo_historical_engine_hashes[0]} \
                        != "$pgo_expected_historical_engine_hash" ]]; then
                    echo "Exact parent E1 historical lineage identifies an unexpected engine: $pgo_historical_lineage_name" >&2
                    exit 106
                fi
                ;;
        esac
        cp "$pgo_parent_lineage_path" \
            "$runtime/lib/build-provenance/$pgo_historical_lineage_name"
    done
    pgo_parent_e1_lineage_overlay_active=1
fi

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
    # The integrated E1/E2/E3 family preserves the inherited V1 provenance but
    # intentionally removes its hot-path log strings. Validate the replacement.
    if [[ "$integrated_family" == 1 ]]; then
        grep -aFq 'BB10_WPE_WORKER_MICROTASK_BUDGET' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Integrated Worker microtask budget binary marker is missing" >&2; exit 80; }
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
    # The integrated E1/E2/E3 family removes the V1 recovery log while retaining
    # the dispatch behavior.
    if [[ "$integrated_family" == 1 ]]; then
        grep -aFq 'BB10_WPE_MESSAGEPORT_HANDLER_COALESCING' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Integrated MessagePort coalescing binary marker is missing" >&2; exit 84; }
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

pgo_immediate_lineage_root="$runtime/lib/build-provenance"
pgo_immediate_lineage_engine_hash="$active_artifact_engine_hash"
if [[ "$integrated_stage" == e2-generate ]]; then
    pgo_immediate_lineage_root="$e2_r4_parent_r3_runtime_root"
    pgo_immediate_lineage_engine_hash=$(
        read_exact_manifest_value \
            "$runtime/lib/build-provenance/$e2_r4_repair_manifest_name" \
            parent_engine_sha256
    )
    [[ "$pgo_immediate_lineage_engine_hash" =~ ^[0-9a-f]{64}$ ]] \
        || { echo "E2 r4 parent engine lineage SHA256 is malformed" >&2; exit 106; }
fi
jsc_o3_manifest="$pgo_immediate_lineage_root/JSC_O3_V1_BUILD_MANIFEST.txt"
jsc_o3_source_hash="$pgo_immediate_lineage_root/jsc-o3-v1-sha256.txt"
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
        || ${jsc_o3_engine_hashes[0]} \
            != "$pgo_immediate_lineage_engine_hash" ]]; then
        echo "JSC O3 V1 SHA256 does not identify its active or parent engine authority" >&2
        exit 96
    fi
elif [[ -f "$jsc_o3_manifest" || -f "$jsc_o3_source_hash" ]]; then
    echo "JSC O3 V1 provenance is present without an explicit requirement" >&2
    exit 97
fi

arm_jit_gate_manifest="$pgo_immediate_lineage_root/QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt"
arm_jit_gate_source_hash="$pgo_immediate_lineage_root/qnx-arm-jit-gate-v1-sha256.txt"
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
        || ( "$integrated_stage" == e2-generate \
            && ${arm_jit_gate_engine_hashes[0]} \
                != "$pgo_immediate_lineage_engine_hash" ) \
        || ( "$integrated_stage" != e2-generate \
            && "$require_qnx_softfp_jit_abi_v1" != 1 \
            && ${arm_jit_gate_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX ARM JIT gate V1 SHA256 does not identify its engine authority" >&2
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

launch_failure_manifest="$pgo_immediate_lineage_root/QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt"
launch_failure_source_hash="$pgo_immediate_lineage_root/qnx-launch-failure-v1-sha256.txt"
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
        || ( "$integrated_stage" == e2-generate \
            && ${launch_failure_engine_hashes[0]} \
                != "$pgo_immediate_lineage_engine_hash" ) \
        || ( "$integrated_stage" != e2-generate \
            && "$require_qnx_softfp_jit_abi_v1" != 1 \
            && ${launch_failure_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX launch-failure V1 SHA256 does not identify its engine authority" >&2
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

softfp_jit_manifest="$pgo_immediate_lineage_root/QNX_SOFTFP_JIT_ABI_V1_BUILD_MANIFEST.txt"
softfp_jit_source_hash="$pgo_immediate_lineage_root/qnx-softfp-jit-abi-v1-sha256.txt"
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
        || ( "$integrated_stage" == e2-generate \
            && ${softfp_jit_engine_hashes[0]} \
                != "$pgo_immediate_lineage_engine_hash" ) \
        || ( "$integrated_stage" != e2-generate \
            && "$integrated_family" != 1 \
            && ${softfp_jit_engine_hashes[0]} != "$active_artifact_engine_hash" ) ]]; then
        echo "QNX softfp JIT ABI V1 SHA256 does not identify its engine authority" >&2
        exit 102
    fi
    grep -aFq 'JIT Worklist Helper Thread' \
        "$runtime/lib/libWPEWebKit-2.0.so.1" \
        || { echo "QNX softfp JIT ABI V1 binary witness is missing" >&2; exit 102; }
elif [[ -f "$softfp_jit_manifest" || -f "$softfp_jit_source_hash" ]]; then
    echo "QNX softfp JIT ABI V1 provenance is present without an explicit requirement" >&2
    exit 103
fi

integrated_component_manifests=(
    QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt
    QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt
    KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt
    WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt
    QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt
)
integrated_component_hashes=(
    qnx-worker-scheduling-e1-sha256.txt
    qnx-dom-loading-fastpath-e1-sha256.txt
    keyboard-priority-e1-sha256.txt
    webcore-phase-telemetry-v1-sha256.txt
    qnx-release-hotpath-pruning-e1-sha256.txt
)
e1_allocator_evidence=(
    WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt
    webprocess-mimalloc-e1-sha256.txt
)
pgo_allocator_evidence=PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt
integrated_top_evidence=(
    E1_INTEGRATED_BUILD_MANIFEST.txt
    E1_INTEGRATED_ARTIFACT_GATE.txt
    e1-integrated-library-sha256.txt
    E2_PGO_GENERATE_BUILD_MANIFEST.txt
    E2_PGO_GENERATE_ARTIFACT_GATE.txt
    E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt
    e2-pgo-generate-library-sha256.txt
    e2-pgo-generate-tools-sha256.txt
    E2_PGO_NETWORK_DUMP_V2_REPAIR_MANIFEST.txt
    E2_PGO_NETWORK_DUMP_V2_REPAIR_GATE.txt
    E2_PGO_NETWORK_DUMP_V2_REPAIR_COMPLETE.txt
    E2_PGO_NETWORK_DUMP_V2_REPAIR_BUILD_CHECKPOINT.txt
    E2_PGO_NETWORK_DUMP_V2_REPAIR_INSTALL_SHA256.txt
    E3_PGO_USE_BUILD_MANIFEST.txt
    E3_PGO_USE_ARTIFACT_GATE.txt
    E3_PGO_USE_COMPLETE.txt
    PGO_STAGE_REBUILD_STATE.txt
    e3-pgo-use-library-sha256.txt
    e3-pgo-use-tools-sha256.txt
)
e2_postbuild_finalization_name=E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt
e2_postbuild_finalization="$runtime/lib/build-provenance/$e2_postbuild_finalization_name"
if [[ -e "$e2_postbuild_finalization" ]]; then
    echo "Flat E2 r3 postbuild evidence must not be treated as active" >&2
    exit 105
fi

if [[ "$integrated_family" == 1 ]]; then
    integrated_complete_name=none
    integrated_checkpoint_name=none
    integrated_rebuild_state_name=none
    integrated_tools_hash_name=none
    integrated_component_evidence_root="$runtime/lib/build-provenance"
    case "$integrated_stage" in
        e1-off)
            integrated_manifest_name=E1_INTEGRATED_BUILD_MANIFEST.txt
            integrated_artifact_gate_name=E1_INTEGRATED_ARTIFACT_GATE.txt
            integrated_library_hash_name=e1-integrated-library-sha256.txt
            integrated_tools_hash_name=e1-integrated-tools-sha256.txt
            ;;
        e2-generate)
            integrated_manifest_name=$e2_r4_repair_manifest_name
            integrated_artifact_gate_name=$e2_r4_repair_artifact_gate_name
            integrated_complete_name=$e2_r4_repair_complete_name
            integrated_checkpoint_name=$e2_r4_repair_checkpoint_name
            integrated_library_hash_name=$e2_r4_repair_install_hash_name
            integrated_component_evidence_root=$e2_r4_parent_r3_runtime_root
            ;;
        e3-use)
            integrated_manifest_name=E3_PGO_USE_BUILD_MANIFEST.txt
            integrated_artifact_gate_name=E3_PGO_USE_ARTIFACT_GATE.txt
            integrated_complete_name=$e3_complete_name
            integrated_rebuild_state_name=$e3_rebuild_state_name
            integrated_library_hash_name=e3-pgo-use-library-sha256.txt
            integrated_tools_hash_name=e3-pgo-use-tools-sha256.txt
            ;;
        *)
            echo "Internal integrated stage selection failure: $integrated_stage" >&2
            exit 110
            ;;
    esac
    integrated_manifest="$runtime/lib/build-provenance/$integrated_manifest_name"
    integrated_artifact_gate="$runtime/lib/build-provenance/$integrated_artifact_gate_name"
    integrated_library_hash="$runtime/lib/build-provenance/$integrated_library_hash_name"

    for integrated_required_file in \
        "${integrated_component_manifests[@]}" \
        "${integrated_component_hashes[@]}"; do
        test -s "$integrated_component_evidence_root/$integrated_required_file" \
            || { echo "Required integrated component lineage is missing: $integrated_required_file" >&2; exit 104; }
    done
    for integrated_required_file in \
        "$integrated_manifest_name" \
        "$integrated_artifact_gate_name" \
        "$integrated_library_hash_name"; do
        test -s "$runtime/lib/build-provenance/$integrated_required_file" \
            || { echo "Required integrated evidence is missing: $integrated_required_file" >&2; exit 104; }
    done
    if [[ "$integrated_stage" == e1-off ]]; then
        for integrated_required_file in "${e1_allocator_evidence[@]}"; do
            test -s "$runtime/lib/build-provenance/$integrated_required_file" \
                || { echo "Required E1 allocator evidence is missing: $integrated_required_file" >&2; exit 104; }
        done
        test ! -e "$runtime/lib/build-provenance/$pgo_allocator_evidence"
    elif [[ "$integrated_stage" == e2-generate ]]; then
        test -s "$integrated_component_evidence_root/$pgo_allocator_evidence" \
            || { echo "Required parent-r3 allocator lineage is missing" >&2; exit 104; }
        test ! -e "$runtime/lib/build-provenance/$pgo_allocator_evidence" \
            || { echo "Parent-r3 allocator evidence escaped its lineage-only directory" >&2; exit 105; }
        for unexpected_allocator_evidence in "${e1_allocator_evidence[@]}"; do
            test ! -e "$runtime/lib/build-provenance/$unexpected_allocator_evidence" \
                || { echo "E1 mimalloc evidence is present in a PGO stage" >&2; exit 105; }
        done
    else
        test -s "$runtime/lib/build-provenance/$pgo_allocator_evidence" \
            || { echo "Required PGO system allocator evidence is missing" >&2; exit 104; }
        for unexpected_allocator_evidence in "${e1_allocator_evidence[@]}"; do
            test ! -e "$runtime/lib/build-provenance/$unexpected_allocator_evidence" \
                || { echo "E1 mimalloc evidence is present in a PGO stage" >&2; exit 105; }
        done
    fi
    if [[ "$integrated_stage" == e3-use ]]; then
        test -s "$runtime/lib/build-provenance/$integrated_tools_hash_name" \
            || { echo "Required PGO tools SHA256 is missing: $integrated_tools_hash_name" >&2; exit 104; }
        test -s "$runtime/lib/build-provenance/$integrated_complete_name" \
            || { echo "Required E3 completion evidence is missing" >&2; exit 108; }
        test -s "$runtime/lib/build-provenance/$integrated_rebuild_state_name" \
            || { echo "Required E3 rebuild-state evidence is missing" >&2; exit 108; }
        integrated_tools_hash="$runtime/lib/build-provenance/$integrated_tools_hash_name"
    fi
    if [[ "$integrated_stage" == e2-generate ]]; then
        test -s "$runtime/lib/build-provenance/$integrated_complete_name" \
            || { echo "Required active E2 r4 completion evidence is missing" >&2; exit 106; }
        test -s "$runtime/lib/build-provenance/$integrated_checkpoint_name" \
            || { echo "Required active E2 r4 checkpoint evidence is missing" >&2; exit 106; }
        test -s "$integrated_component_evidence_root/$e2_postbuild_finalization_name" \
            || { echo "Required parent-r3 postbuild lineage is missing" >&2; exit 106; }
    fi
    if [[ "$integrated_stage" == e1-off ]]; then
        test -s "$runtime/lib/build-provenance/e1-integrated-tools-sha256.txt" \
            || { echo "Required E1 integrated tools SHA256 is missing" >&2; exit 104; }
    elif [[ -f "$runtime/lib/build-provenance/e1-integrated-tools-sha256.txt" ]]; then
        echo "E1 top-level tools evidence is present in a PGO stage" >&2
        exit 105
    fi
    e3_profile_input_manifest="$runtime/lib/build-provenance/E3_PGO_PROFILE_INPUT_MANIFEST.txt"
    if [[ "$integrated_stage" == e3-use ]]; then
        test -s "$e3_profile_input_manifest" \
            || { echo "Required E3 PGO profile input manifest is missing" >&2; exit 108; }
    elif [[ -f "$e3_profile_input_manifest" ]]; then
        echo "E3 PGO profile input manifest is present outside E3" >&2
        exit 108
    fi
    for top_evidence_name in "${integrated_top_evidence[@]}"; do
        case "$top_evidence_name" in
            "$integrated_manifest_name"|"$integrated_artifact_gate_name"|"$integrated_library_hash_name"|"$integrated_tools_hash_name"|"$integrated_complete_name"|"$integrated_checkpoint_name"|"$integrated_rebuild_state_name")
                ;;
            *)
                if [[ -f "$runtime/lib/build-provenance/$top_evidence_name" ]]; then
                    echo "Non-selected integrated top evidence is present: $top_evidence_name" >&2
                    exit 105
                fi
                ;;
        esac
    done

    case "$integrated_stage" in
        e1-off)
            for integrated_manifest_gate in \
                'profile=bb10browser-2444-e1-integrated-r1' \
                'parent=bb10browser-2444-qnx-softfp-jit-v1-r1' \
                'patch_order=worker-dom-mimalloc-keyboard-telemetry-release-hotpath' \
                'engine_jit=compiled-softfp-baseline-dfg' \
                'application_jit_policy=default-off-separate-app-setting' \
                'pgo_mode=off' \
                'pgo=off-e1-baseline' \
                'runtime_knob_ab=process-restart-required' \
                'release_hotpath_ab=fixed-safe-cleanup-not-runtime-switch' \
                'performance_priority=js-dom-loading-then-typing-then-webapps' \
                'mimalloc_scope=webprocess-wtf-fastmalloc-opt-in' \
                'mimalloc_initialization=explicit-lazy' \
                'mimalloc_generic_constructor=absent' \
                'mimalloc_guarded_destructor=present' \
                'mimalloc_device_probe=rooted-unsigned-pass'; do
                grep -Fxq "$integrated_manifest_gate" "$integrated_manifest" \
                    || { echo "Required E1 manifest gate is missing: $integrated_manifest_gate" >&2; exit 104; }
                integrated_manifest_field=${integrated_manifest_gate%%=*}
                integrated_manifest_field_count=$(
                    grep -Ec "^${integrated_manifest_field}=" \
                        "$integrated_manifest" || true
                )
                [[ "$integrated_manifest_field_count" -eq 1 ]] \
                    || { echo "E1 manifest field is not unique: $integrated_manifest_field" >&2; exit 104; }
            done
            integrated_profile=bb10browser-2444-e1-integrated-r1
            integrated_baseline_artifact_gates=(
                'public_abi=match'
                'public_dynsym_version_visibility=match'
                'needed_soname=match'
                'selected_elf_header=match'
                'version_requirements=match'
                'new_allocator_definitions=none'
                'new_tls_atomic_helpers=none'
                'textrel=absent'
                'executable_stack_request=not-detected'
            )
            pgo_artifact_gates=(
                'pgo=absent'
            )
            ;;
        e2-generate)
            for integrated_manifest_gate in \
                'profile=bb10browser-2444-e2-pgo-generate-r4' \
                'stage=e2-generate' \
                'pgo_mode=generate' \
                'pgo=generate-instrumented' \
                'training_only=1' \
                'profile_filename_pattern=%p-%m.profraw' \
                'allocator_policy=system' \
                'mimalloc_compile_time=off' \
                'explicit_profile_dump=ui-web-finalize-network-usr2-main-context-v2' \
                'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1'; do
                grep -Fxq "$integrated_manifest_gate" "$integrated_manifest" \
                    || { echo "Required E2 manifest gate is missing: $integrated_manifest_gate" >&2; exit 106; }
                integrated_manifest_field=${integrated_manifest_gate%%=*}
                integrated_manifest_field_count=$(
                    grep -Ec "^${integrated_manifest_field}=" \
                        "$integrated_manifest" || true
                )
                [[ "$integrated_manifest_field_count" -eq 1 ]] \
                    || { echo "E2 manifest field is not unique: $integrated_manifest_field" >&2; exit 106; }
            done
            mapfile -t e2_profile_runtime_sha256_values < <(
                awk -F= '$1 == "profile_runtime_sha256" { print tolower($2) }' \
                    "$integrated_manifest"
            )
            if [[ ${#e2_profile_runtime_sha256_values[@]} -ne 1 \
                || ! ${e2_profile_runtime_sha256_values[0]} =~ ^[0-9a-f]{64}$ ]]; then
                echo "E2 profile runtime SHA256 is missing or malformed" >&2
                exit 106
            fi
            integrated_profile=bb10browser-2444-e2-pgo-generate-r4
            integrated_baseline_artifact_gates=(
                'public_abi=match-e1'
                'needed_soname=match-e1'
                'arm_attributes=match-e1'
                'selected_elf_header=match-e1'
                'tls_contract=match-e1'
                'binary_validation_scope=all-shipped-elf'
                'shipped_elf_set=match-e1-and-parent-r3'
                'install_path_set=match-parent-r3'
                'inspector_resources=byte-exact-parent-r3'
                'textrel=absent'
                'unresolved_profile_symbols=absent'
                'dynamic_profile_runtime_needed=absent'
                'canonical_parent_r3_evidence=byte-exact-preserved'
                'canonical_parent_r3_location=parent-r3'
                'canonical_parent_r3_component_hashes=lineage-only'
                'active_repair_is_old_e2_canonical=0'
                'authoritative_repair_output=artifact-install'
            )
            pgo_artifact_gates=(
                'profile_sections=present'
                'profile_runtime=static-present'
                'allocator_policy=system'
                'mimalloc_compile_time=off'
            )
            ;;
        e3-use)
            for integrated_manifest_gate in \
                'profile=bb10browser-2444-e3-pgo-use-r4' \
                'stage=e3-use' \
                'pgo_mode=use' \
                'pgo=use-optimized' \
                'allocator_policy=system' \
                'mimalloc_compile_time=off' \
                'explicit_profile_dump=ui-web-finalize-network-usr2-main-context-v2' \
                'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1'; do
                grep -Fxq "$integrated_manifest_gate" "$integrated_manifest" \
                    || { echo "Required E3 manifest gate is missing: $integrated_manifest_gate" >&2; exit 108; }
                integrated_manifest_field=${integrated_manifest_gate%%=*}
                integrated_manifest_field_count=$(
                    grep -Ec "^${integrated_manifest_field}=" \
                        "$integrated_manifest" || true
                )
                [[ "$integrated_manifest_field_count" -eq 1 ]] \
                    || { echo "E3 manifest field is not unique: $integrated_manifest_field" >&2; exit 108; }
            done
            for integrated_manifest_gate in \
                "${expected_e3_unattended_contracts[@]}"; do
                grep -Fxq "$integrated_manifest_gate" "$integrated_manifest" \
                    || { echo "Required E3 unattended manifest gate is missing: $integrated_manifest_gate" >&2; exit 108; }
                integrated_manifest_field=${integrated_manifest_gate%%=*}
                [[ $(grep -Ec "^${integrated_manifest_field}=" \
                        "$integrated_manifest" || true) -eq 1 ]] \
                    || { echo "E3 unattended manifest field is not unique: $integrated_manifest_field" >&2; exit 108; }
            done
            e3_input_status_count=$(
                grep -Fxc 'status=pass' "$e3_profile_input_manifest" || true
            )
            e3_input_status_field_count=$(
                grep -Ec '^status=' "$e3_profile_input_manifest" || true
            )
            if [[ "$e3_input_status_count" -ne 1 \
                || "$e3_input_status_field_count" -ne 1 ]]; then
                echo "E3 profile input manifest status is invalid" >&2
                exit 108
            fi
            mapfile -t e3_build_profdata_sha256_values < <(
                awk -F= '$1 == "profdata_sha256" { print tolower($2) }' \
                    "$integrated_manifest"
            )
            mapfile -t e3_input_profdata_sha256_values < <(
                awk -F= '$1 == "profdata_sha256" { print tolower($2) }' \
                    "$e3_profile_input_manifest"
            )
            if [[ ${#e3_build_profdata_sha256_values[@]} -ne 1 \
                || ${#e3_input_profdata_sha256_values[@]} -ne 1 \
                || ! ${e3_build_profdata_sha256_values[0]} =~ ^[0-9a-f]{64}$ \
                || ${e3_input_profdata_sha256_values[0]} \
                    != "${e3_build_profdata_sha256_values[0]}" ]]; then
                echo "E3 build/profile-input profdata SHA256 mismatch" >&2
                exit 108
            fi
            e3_profile_input_manifest_sha256=$(
                sha256sum "$e3_profile_input_manifest" \
                    | awk '{ print tolower($1) }'
            )
            mapfile -t e3_build_profile_input_sha256_values < <(
                awk -F= \
                    '$1 == "profile_input_manifest_sha256" {
                        print tolower($2)
                    }' \
                    "$integrated_manifest"
            )
            if [[ ${#e3_build_profile_input_sha256_values[@]} -ne 1 \
                || ! ${e3_build_profile_input_sha256_values[0]} \
                    =~ ^[0-9a-f]{64}$ \
                || ${e3_build_profile_input_sha256_values[0]} \
                    != "$e3_profile_input_manifest_sha256" ]]; then
                echo "E3 build/profile-input manifest SHA256 mismatch" >&2
                exit 108
            fi
            e3_build_profdata_sha256=${e3_build_profdata_sha256_values[0]}
            integrated_profile=bb10browser-2444-e3-pgo-use-r4
            integrated_baseline_artifact_gates=(
                'public_abi=match-e1'
                'needed_soname=match-e1'
                'arm_attributes=match-e1'
                'selected_elf_header=match-e1'
                'tls_program_header=match-e1'
                'tls_sections=match-e1'
                'tls_relocations=match-e1'
                'runtime_helpers=match-e1'
                'binary_validation_scope=all-shipped-elf'
                'shipped_elf_set=match-e1'
                'textrel=absent'
                'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1'
                'stack_metadata=explicit-rw-all-shipped-elf-monotonic-from-e1'
                'unresolved_profile_symbols=absent'
                'dynamic_profile_runtime_needed=absent'
            )
            pgo_artifact_gates=(
                'pgo=use-optimized'
                'profile_sections=absent'
                'profile_runtime=absent'
                "profdata_sha256=$e3_build_profdata_sha256"
                'source_and_normalized_config=match-e2'
                "${expected_e3_unattended_contracts[@]}"
            )
            ;;
    esac

    if [[ "$integrated_stage" != e1-off ]]; then
        grep -aFq 'bb10-e2-pgo-dump-ui-profile' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Integrated PGO runtime lacks the private UI profile-dump signal" >&2; exit 108; }
        if [[ "$integrated_stage" == e2-generate ]]; then
            grep -aFq \
                'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=web-process rc=%d' \
                "$runtime/lib/libWPEWebKit-2.0.so.1" \
                || { echo "E2 runtime lacks the WebProcess profile finalizer" >&2; exit 106; }
            grep -aFq \
                'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=network-process rc=%d' \
                "$runtime/lib/libWPEWebKit-2.0.so.1" \
                || { echo "E2 runtime lacks the NetworkProcess profile finalizer" >&2; exit 106; }
        elif grep -aFq 'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=' \
                "$runtime/lib/libWPEWebKit-2.0.so.1"; then
            echo "E3 runtime retained an E2 profile-generation finalizer" >&2
            exit 108
        fi
        if [[ "$integrated_stage" == e3-use ]]; then
            pgo_allocator_evidence_path="$runtime/lib/build-provenance/$pgo_allocator_evidence"
            for allocator_key in \
            schema stage allocator_policy webkit_use_system_malloc \
            mimalloc_compile_time mimalloc_source_patch mimalloc_env \
            mimalloc_mounts mimalloc_link_inputs mimalloc_symbols \
            mimalloc_dynamic_dependency mimalloc_archive_artifacts \
            validated_elf_count build_graph_audit_sha256 status; do
            [[ $(grep -Ec "^${allocator_key}=" \
                "$pgo_allocator_evidence_path" || true) -eq 1 ]] \
                || { echo "PGO system allocator evidence key is missing or duplicated: $allocator_key" >&2; exit 106; }
        done
        for allocator_contract in \
            'schema=wpe2444-pgo-system-allocator-v1' \
            "stage=$integrated_stage" \
            'allocator_policy=system' \
            'webkit_use_system_malloc=on' \
            'mimalloc_compile_time=off' \
            'mimalloc_source_patch=inherited-dormant' \
            'mimalloc_env=absent' \
            'mimalloc_mounts=absent' \
            'mimalloc_link_inputs=absent-all-commands-response-files' \
            'mimalloc_symbols=absent-all-shipped-elf' \
            'mimalloc_dynamic_dependency=absent' \
            'mimalloc_archive_artifacts=absent' \
            'status=pass'; do
            [[ $(grep -Fxc "$allocator_contract" \
                "$pgo_allocator_evidence_path" || true) -eq 1 ]] \
                || { echo "PGO system allocator contract is missing or duplicated: $allocator_contract" >&2; exit 106; }
        done
        mapfile -t allocator_validated_elf_count_values < <(
            awk -F= '$1 == "validated_elf_count" { print $2 }' \
                "$pgo_allocator_evidence_path"
        )
        mapfile -t allocator_build_graph_sha256_values < <(
            awk -F= '$1 == "build_graph_audit_sha256" {
                print tolower($2)
            }' "$pgo_allocator_evidence_path"
        )
        if [[ ${#allocator_validated_elf_count_values[@]} -ne 1 \
            || ! ${allocator_validated_elf_count_values[0]} \
                =~ ^[1-9][0-9]*$ \
            || ${#allocator_build_graph_sha256_values[@]} -ne 1 \
            || ! ${allocator_build_graph_sha256_values[0]} \
                =~ ^[0-9a-f]{64}$ ]]; then
            echo "PGO system allocator dynamic evidence is malformed" >&2
            exit 106
        fi
        allocator_validated_elf_count=${allocator_validated_elf_count_values[0]}
        allocator_build_graph_sha256=${allocator_build_graph_sha256_values[0]}
        for allocator_graph_evidence in \
            "$integrated_manifest" "$integrated_artifact_gate"; do
            mapfile -t allocator_graph_hash_values < <(
                awk -F= '$1 == "build_graph_audit_sha256" {
                    print tolower($2)
                }' "$allocator_graph_evidence"
            )
            if [[ ${#allocator_graph_hash_values[@]} -ne 1 \
                || ${allocator_graph_hash_values[0]} \
                    != "$allocator_build_graph_sha256" ]]; then
                echo "PGO allocator build-graph SHA256 is missing or inconsistent" >&2
                exit 106
            fi
        done
        pgo_allocator_evidence_sha256=$(
            sha256sum "$pgo_allocator_evidence_path" \
                | awk '{ print tolower($1) }'
        )
        for allocator_hash_evidence in \
            "$integrated_manifest" "$integrated_artifact_gate"; do
            mapfile -t allocator_hash_values < <(
                awk -F= '$1 == "system_allocator_evidence_sha256" {
                    print tolower($2)
                }' "$allocator_hash_evidence"
            )
            if [[ ${#allocator_hash_values[@]} -ne 1 \
                || ${allocator_hash_values[0]} != "$pgo_allocator_evidence_sha256" ]]; then
                echo "PGO system allocator evidence SHA256 is missing or inconsistent" >&2
                exit 106
            fi
        done
            pgo_artifact_gates+=(
                'allocator_policy=system'
                'mimalloc_compile_time=off'
                "system_allocator_evidence_sha256=$pgo_allocator_evidence_sha256"
            )
        fi
        mapfile -t parent_e1_git_head_values < <(
            awk -F= '$1 == "parent_e1_git_head" { print tolower($2) }' \
                "$integrated_manifest"
        )
        mapfile -t parent_e1_webkit_sha256_values < <(
            awk -F= '$1 == "parent_e1_webkit_sha256" { print tolower($2) }' \
                "$integrated_manifest"
        )
        mapfile -t parent_e1_build_manifest_sha256_values < <(
            awk -F= \
                '$1 == "parent_e1_build_manifest_sha256" {
                    print tolower($2)
                }' "$integrated_manifest"
        )
        mapfile -t parent_e1_artifact_gate_sha256_values < <(
            awk -F= \
                '$1 == "parent_e1_artifact_gate_sha256" {
                    print tolower($2)
                }' "$integrated_manifest"
        )
        if [[ ${#parent_e1_git_head_values[@]} -ne 1 \
            || ! ${parent_e1_git_head_values[0]} =~ ^[0-9a-f]{40}$ \
            || ${#parent_e1_webkit_sha256_values[@]} -ne 1 \
            || ! ${parent_e1_webkit_sha256_values[0]} =~ ^[0-9a-f]{64}$ \
            || ${#parent_e1_build_manifest_sha256_values[@]} -ne 1 \
            || ! ${parent_e1_build_manifest_sha256_values[0]} \
                =~ ^[0-9a-f]{64}$ \
            || ${#parent_e1_artifact_gate_sha256_values[@]} -ne 1 \
            || ! ${parent_e1_artifact_gate_sha256_values[0]} \
                =~ ^[0-9a-f]{64}$ \
            || ${parent_e1_git_head_values[0]} \
                != "$expected_pgo_parent_e1_git_head" \
            || ${parent_e1_webkit_sha256_values[0]} \
                != "$expected_pgo_parent_e1_webkit_sha256" \
            || ${parent_e1_build_manifest_sha256_values[0]} \
                != "$expected_pgo_parent_e1_build_manifest_sha256" \
            || ${parent_e1_artifact_gate_sha256_values[0]} \
                != "$expected_pgo_parent_e1_artifact_gate_sha256" ]]; then
            echo "PGO parent E1 lineage is missing, malformed, or not the exact E1 parent" >&2
            exit 106
        fi
        pgo_artifact_gates+=(
            "stage=$integrated_stage"
            "parent_e1_git_head=${parent_e1_git_head_values[0]}"
            "parent_e1_webkit_sha256=${parent_e1_webkit_sha256_values[0]}"
            "parent_e1_build_manifest_sha256=${parent_e1_build_manifest_sha256_values[0]}"
            "parent_e1_artifact_gate_sha256=${parent_e1_artifact_gate_sha256_values[0]}"
        )
        if [[ "$integrated_stage" == e3-use ]]; then
            integrated_tools_hash_sha256=$(
                sha256sum "$integrated_tools_hash" \
                    | awk '{ print tolower($1) }'
            )
            mapfile -t integrated_manifest_tool_bundle_values < <(
                awk -F= '$1 == "tool_bundle_sha256" { print tolower($2) }' \
                    "$integrated_manifest"
            )
            if [[ ${#integrated_manifest_tool_bundle_values[@]} -ne 1 \
                || ! ${integrated_manifest_tool_bundle_values[0]} \
                    =~ ^[0-9a-f]{64}$ \
                || ${integrated_manifest_tool_bundle_values[0]} \
                    != "$integrated_tools_hash_sha256" ]]; then
                echo "PGO tools hash manifest does not match manifest tool bundle" >&2
                exit 106
            fi
            pgo_artifact_gates+=(
                "tool_bundle_sha256=$integrated_tools_hash_sha256"
            )
        fi
        if [[ "$integrated_stage" == e2-generate ]]; then
            e2_r4_repair_complete="$runtime/lib/build-provenance/$integrated_complete_name"
            e2_r4_repair_checkpoint="$runtime/lib/build-provenance/$integrated_checkpoint_name"
            e2_r4_parent_r3_index="$integrated_component_evidence_root/$e2_r4_parent_r3_index_name"
            assert_file_sha256 \
                "$integrated_manifest" \
                "$expected_e2_r4_repair_manifest_sha256" \
                "Staged E2 r4 repair manifest"
            assert_file_sha256 \
                "$integrated_artifact_gate" \
                "$expected_e2_r4_repair_artifact_gate_sha256" \
                "Staged E2 r4 repair artifact gate"
            assert_file_sha256 \
                "$e2_r4_repair_complete" \
                "$expected_e2_r4_repair_complete_sha256" \
                "Staged E2 r4 completion evidence"
            assert_file_sha256 \
                "$e2_r4_repair_checkpoint" \
                "$expected_e2_r4_repair_checkpoint_sha256" \
                "Staged E2 r4 repair checkpoint"
            assert_file_sha256 \
                "$integrated_library_hash" \
                "$expected_e2_r4_repair_install_hash_sha256" \
                "Staged E2 r4 install hash manifest"
            assert_file_sha256 \
                "$e2_r4_parent_r3_index" \
                "$expected_e2_r4_parent_r3_index_sha256" \
                "Staged E2 r4 parent-r3 evidence index"
            [[ "$active_artifact_engine_hash" \
                    == "$expected_e2_r4_engine_sha256" \
                && "$(read_exact_manifest_value \
                    "$integrated_manifest" source_tree_sha256)" \
                    == "$expected_e2_r4_source_tree_sha256" \
                && "$(read_exact_manifest_value \
                    "$integrated_artifact_gate" source_tree_sha256)" \
                    == "$expected_e2_r4_source_tree_sha256" \
                && "$(read_exact_manifest_value \
                    "$e2_r4_repair_complete" source_tree_sha256)" \
                    == "$expected_e2_r4_source_tree_sha256" ]] \
                || { echo "E2 r4 active engine/source authority mismatch" >&2; exit 106; }
            for e2_r4_schema_contract in \
                "$integrated_manifest:schema:wpe2444-e2-network-dump-v2-repair-manifest-v2" \
                "$integrated_artifact_gate:schema:wpe2444-e2-network-dump-v2-repair-artifact-gate-v2" \
                "$e2_r4_repair_complete:schema:wpe2444-e2-network-dump-v2-repair-complete-v2" \
                "$e2_r4_repair_checkpoint:schema:wpe2444-e2-network-dump-v2-repair-build-checkpoint-v2"; do
                e2_r4_schema_file=${e2_r4_schema_contract%%:schema:*}
                e2_r4_schema_value=${e2_r4_schema_contract#*:schema:}
                [[ "$(read_exact_manifest_value \
                    "$e2_r4_schema_file" schema)" == "$e2_r4_schema_value" ]] \
                    || { echo "E2 r4 schema mismatch: $e2_r4_schema_file" >&2; exit 106; }
            done
            for e2_r4_active_evidence in \
                "$integrated_manifest" \
                "$integrated_artifact_gate" \
                "$e2_r4_repair_complete"; do
                for e2_r4_contract in \
                    'profile=bb10browser-2444-e2-pgo-generate-r4' \
                    'stage=e2-generate' \
                    'canonical_parent_r3_evidence=byte-exact-preserved' \
                    'canonical_parent_r3_location=parent-r3' \
                    'canonical_parent_r3_component_hashes=lineage-only' \
                    'active_repair_is_old_e2_canonical=0' \
                    'authoritative_repair_output=artifact-install' \
                    'status=pass'; do
                    e2_r4_contract_key=${e2_r4_contract%%=*}
                    e2_r4_contract_value=${e2_r4_contract#*=}
                    [[ "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" "$e2_r4_contract_key")" \
                        == "$e2_r4_contract_value" ]] \
                        || { echo "E2 r4 active repair contract mismatch: $e2_r4_contract_key" >&2; exit 106; }
                done
                [[ "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" build_checkpoint_sha256)" \
                        == "$expected_e2_r4_repair_checkpoint_sha256" \
                    && "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" install_hash_manifest_sha256)" \
                        == "$expected_e2_r4_repair_install_hash_sha256" \
                    && "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" parent_r3_evidence_sha256)" \
                        == "$expected_e2_r4_parent_r3_index_sha256" \
                    && "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" parent_r3_archive_entry_count)" \
                        == "$expected_e2_r4_parent_r3_archive_entry_count" \
                    && "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" parent_r3_archive_tree_sha256)" \
                        == "$expected_e2_r4_parent_r3_archive_tree_sha256" ]] \
                    || { echo "E2 r4 active repair lineage/hash contract mismatch" >&2; exit 106; }
            done
            [[ "$(read_exact_manifest_value \
                    "$integrated_artifact_gate" repair_manifest_sha256)" \
                    == "$expected_e2_r4_repair_manifest_sha256" \
                && "$(read_exact_manifest_value \
                    "$e2_r4_repair_complete" repair_manifest_sha256)" \
                    == "$expected_e2_r4_repair_manifest_sha256" \
                && "$(read_exact_manifest_value \
                    "$e2_r4_repair_complete" repair_gate_sha256)" \
                    == "$expected_e2_r4_repair_artifact_gate_sha256" ]] \
                || { echo "E2 r4 MANIFEST/GATE/COMPLETE chain mismatch" >&2; exit 106; }
            e2_r4_web_process_sha256=$(
                sha256sum "$artifacts/libexec/wpe-webkit-2.0/WPEWebProcess" \
                    | awk '{ print tolower($1) }'
            )
            e2_r4_network_process_sha256=$(
                sha256sum "$artifacts/libexec/wpe-webkit-2.0/WPENetworkProcess" \
                    | awk '{ print tolower($1) }'
            )
            e2_r4_injected_bundle_sha256=$(
                sha256sum \
                    "$artifacts/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so" \
                    | awk '{ print tolower($1) }'
            )
            for e2_r4_active_evidence in \
                "$integrated_manifest" \
                "$integrated_artifact_gate" \
                "$e2_r4_repair_complete"; do
                for e2_r4_output_contract in \
                    "engine_sha256=$active_artifact_engine_hash" \
                    "web_process_sha256=$e2_r4_web_process_sha256" \
                    "network_process_sha256=$e2_r4_network_process_sha256" \
                    "injected_bundle_sha256=$e2_r4_injected_bundle_sha256"; do
                    e2_r4_output_key=${e2_r4_output_contract%%=*}
                    e2_r4_output_value=${e2_r4_output_contract#*=}
                    [[ "$(read_exact_manifest_value \
                        "$e2_r4_active_evidence" "$e2_r4_output_key")" \
                        == "$e2_r4_output_value" ]] \
                        || { echo "E2 r4 active output mismatch: $e2_r4_output_key" >&2; exit 106; }
                done
            done
            mapfile -t e2_r4_install_engine_hashes < <(
                awk '$2 == "./lib/libWPEWebKit-2.0.so.1.3.5" {
                    print tolower($1)
                }' "$integrated_library_hash"
            )
            if [[ ${#e2_r4_install_engine_hashes[@]} -ne 1 \
                || ${e2_r4_install_engine_hashes[0]} \
                    != "$active_artifact_engine_hash" ]]; then
                echo "E2 r4 repair install hash does not identify the active engine" >&2
                exit 106
            fi
            for e2_r3_flat_evidence_name in \
                "${e2_r3_flat_canonical_evidence[@]}"; do
                test ! -e "$runtime/lib/build-provenance/$e2_r3_flat_evidence_name" \
                    || { echo "Flat E2 r3 evidence escaped parent-r3 lineage: $e2_r3_flat_evidence_name" >&2; exit 106; }
            done
        fi
        if [[ "$integrated_stage" == e3-use ]]; then
            for e3_promotion_contract in \
                'schema=wpe2444-pgo-profile-promotion-v5' \
                'profile=bb10browser-2444-e2-pgo-profile-r4' \
                'profile_volume=bb10browser-2444-pgo-profiles-e2-pgo-generate-r4' \
                'active_e2_authority=e2-network-dump-v2-repair-v2' \
                'active_e2_profile=bb10browser-2444-e2-pgo-generate-r4' \
                "active_e2_webkit_sha256=$expected_e2_r4_engine_sha256" \
                "active_e2_web_process_sha256=$expected_e2_r4_web_process_sha256" \
                "active_e2_network_process_sha256=$expected_e2_r4_network_process_sha256" \
                "active_e2_injected_bundle_sha256=$expected_e2_r4_injected_bundle_sha256" \
                "active_e2_source_tree_sha256=$expected_e2_r4_source_tree_sha256" \
                "active_e2_repair_manifest_sha256=$expected_e2_r4_repair_manifest_sha256" \
                "active_e2_repair_artifact_gate_sha256=$expected_e2_r4_repair_artifact_gate_sha256" \
                "active_e2_repair_complete_sha256=$expected_e2_r4_repair_complete_sha256" \
                "active_e2_repair_checkpoint_sha256=$expected_e2_r4_repair_checkpoint_sha256" \
                "active_e2_install_hash_manifest_sha256=$expected_e2_r4_repair_install_hash_sha256" \
                "active_e2_tool_git_head=$expected_e2_r4_tool_git_head" \
                "active_e2_tool_tree=$expected_e2_r4_tool_tree" \
                "active_e2_tool_bundle_sha256=$expected_e2_r4_tool_bundle_sha256" \
                "active_e2_tool_archive_sha256=$expected_e2_r4_tool_archive_sha256" \
                "active_e2_repair_shell_sha256=$expected_e2_r4_repair_shell_sha256" \
                "active_e2_parent_r3_evidence_index_sha256=$expected_e2_r4_parent_r3_index_sha256" \
                "active_e2_parent_r3_archive_entry_count=$expected_e2_r4_parent_r3_archive_entry_count" \
                "active_e2_parent_r3_archive_tree_sha256=$expected_e2_r4_parent_r3_archive_tree_sha256" \
                'active_e2_engine_recompiled=1' \
                'active_e2_engine_relinked=1' \
                'active_e2_explicit_profile_dump=ui-web-finalize-network-usr2-main-context-v2' \
                "parent_e2_webkit_sha256=$expected_e2_r4_engine_sha256" \
                "parent_e2_staged_webkit_sha256=$expected_e2_r4_staged_engine_sha256" \
                "parent_e2_source_tree_sha256=$expected_e2_r4_source_tree_sha256" \
                "parent_e2_build_manifest_sha256=$expected_e2_r4_repair_manifest_sha256" \
                "parent_e2_artifact_gate_sha256=$expected_e2_r4_repair_artifact_gate_sha256" \
                "parent_e2_complete_manifest_sha256=$expected_e2_r4_repair_complete_sha256" \
                'lineage_parent_r3_role=lineage-only' \
                'lineage_parent_r3_profile=bb10browser-2444-e2-pgo-generate-r3' \
                "lineage_parent_r3_allocator_evidence_sha256=$expected_e2_r3_allocator_evidence_sha256" \
                "${expected_e3_unattended_contracts[@]}"; do
                e3_promotion_key=${e3_promotion_contract%%=*}
                e3_promotion_value=${e3_promotion_contract#*=}
                [[ "$(read_exact_manifest_value \
                    "$e3_profile_input_manifest" "$e3_promotion_key")" == \
                        "$e3_promotion_value" ]] \
                    || { echo "E3 promotion-v5 contract mismatch: $e3_promotion_key" >&2; exit 108; }
            done
            e3_active_staged_hash_manifest_sha256=$(
                read_exact_manifest_value \
                    "$e3_profile_input_manifest" \
                    active_e2_staged_hash_manifest_sha256
            )
            e3_parent_staged_hash_manifest_sha256=$(
                read_exact_manifest_value \
                    "$e3_profile_input_manifest" \
                    parent_e2_staged_hash_manifest_sha256
            )
            [[ "$e3_active_staged_hash_manifest_sha256" \
                    =~ ^[0-9a-f]{64}$ \
                && "$e3_parent_staged_hash_manifest_sha256" \
                    == "$e3_active_staged_hash_manifest_sha256" ]] \
                || { echo "E3 promotion-v5 active/parent staged hash manifests differ" >&2; exit 108; }
            jit_training_policy=$(
                read_exact_manifest_value \
                    "$e3_profile_input_manifest" jit_training_policy
            )
            jit_baseline_threshold=$(
                read_exact_manifest_value \
                    "$e3_profile_input_manifest" jit_baseline_threshold
            )
            [[ "$jit_baseline_threshold" == 1000 \
                && "$jit_training_policy" == \
                    hot-baseline-threshold-1000-concurrent-off-v1 ]] \
                || { echo "E3 final JIT policy is not the selected hot-baseline threshold 1000 policy" >&2; exit 108; }
            for jit_input_contract in \
                'jit_tier=baseline' \
                'jit_dfg=off' \
                'jit_concurrent=off' \
                'jit_regexp=off' \
                'jsc_ram_mb=768' \
                'ram_http_cache_limit_mb=192' \
                'memory_resource_cache_mb=128' \
                'page_cache=on'; do
                jit_input_key=${jit_input_contract%%=*}
                jit_input_value=${jit_input_contract#*=}
                [[ "$(read_exact_manifest_value \
                    "$e3_profile_input_manifest" "$jit_input_key")" == \
                    "$jit_input_value" ]] \
                    || { echo "E3 JIT/RAM/cache input mismatch: $jit_input_key" >&2; exit 108; }
            done
            for training_app_key in \
                training_runtime_app_version training_package_profile; do
                [[ $(grep -Ec "^${training_app_key}=" \
                    "$e3_profile_input_manifest" || true) -eq 1 ]] \
                    || { echo "E3 training app lineage key is missing or duplicated: $training_app_key" >&2; exit 108; }
            done
            for training_app_contract in \
                'training_runtime_app_version=b141-e1-runtime-r1' \
                'training_package_profile=b142-e2-pgo-generate-r4'; do
                [[ $(grep -Fxc "$training_app_contract" \
                    "$e3_profile_input_manifest" || true) -eq 1 ]] \
                    || { echo "E3 training app lineage is missing or duplicated: $training_app_contract" >&2; exit 108; }
            done
            for allocator_input_key in \
                allocator_policy mimalloc_compile_time \
                allocator_evidence_role stack_link_policy \
                profile_data_dynsym; do
                [[ $(grep -Ec "^${allocator_input_key}=" \
                    "$e3_profile_input_manifest" || true) -eq 1 ]] \
                    || { echo "E3 profile input allocator key is missing or duplicated: $allocator_input_key" >&2; exit 108; }
            done
            for allocator_input_contract in \
                'allocator_policy=system' \
                'mimalloc_compile_time=off' \
                'allocator_evidence_role=parent-r3-lineage-only' \
                'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1' \
                'profile_data_dynsym=absent-all-shipped-elf'; do
                [[ $(grep -Fxc "$allocator_input_contract" \
                    "$e3_profile_input_manifest" || true) -eq 1 ]] \
                    || { echo "E3 profile input allocator contract is missing or inconsistent: $allocator_input_contract" >&2; exit 108; }
            done
            mapfile -t parent_e2_allocator_evidence_sha256_values < <(
                awk -F= '$1 == "lineage_parent_r3_allocator_evidence_sha256" {
                    print tolower($2)
                }' "$e3_profile_input_manifest"
            )
            if [[ ${#parent_e2_allocator_evidence_sha256_values[@]} -ne 1 \
                || ! ${parent_e2_allocator_evidence_sha256_values[0]} \
                    =~ ^[0-9a-f]{64}$ \
                || ${parent_e2_allocator_evidence_sha256_values[0]} \
                    != "$expected_e2_r3_allocator_evidence_sha256" ]]; then
                echo "E3 profile input parent-r3 allocator lineage SHA256 is missing or inconsistent" >&2
                exit 108
            fi

            e3_complete="$runtime/lib/build-provenance/$integrated_complete_name"
            e3_rebuild_state="$runtime/lib/build-provenance/$integrated_rebuild_state_name"
            e3_manifest_sha256=$(
                sha256sum "$integrated_manifest" | awk '{ print tolower($1) }'
            )
            e3_artifact_gate_sha256=$(
                sha256sum "$integrated_artifact_gate" \
                    | awk '{ print tolower($1) }'
            )
            e3_rebuild_state_sha256=$(
                sha256sum "$e3_rebuild_state" | awk '{ print tolower($1) }'
            )
            e3_complete_sha256=$(
                sha256sum "$e3_complete" | awk '{ print tolower($1) }'
            )
            for e3_complete_contract in \
                'schema=wpe2444-pgo-engine-complete-v1' \
                'profile=bb10browser-2444-e3-pgo-use-r4' \
                'stage=e3-use' \
                "engine_sha256=$active_artifact_engine_hash" \
                "build_manifest_sha256=$e3_manifest_sha256" \
                "artifact_gate_sha256=$e3_artifact_gate_sha256" \
                "rebuild_state_sha256=$e3_rebuild_state_sha256" \
                "system_allocator_evidence_sha256=$pgo_allocator_evidence_sha256" \
                'profile_policy=general-web-v1' \
                'jit_training_policy=hot-baseline-threshold-1000-concurrent-off-v1' \
                'jit_tier=baseline' \
                'jit_baseline_threshold=1000' \
                'jit_dfg=off' \
                'jit_concurrent=off' \
                'jit_regexp=off' \
                'jsc_ram_mb=768' \
                'ram_http_cache_limit_mb=192' \
                'memory_resource_cache_mb=128' \
                'page_cache=on' \
                "parent_e2_webkit_sha256=$expected_e2_r4_engine_sha256" \
                "parent_e2_staged_webkit_sha256=$expected_e2_r4_staged_engine_sha256" \
                "profdata_sha256=$e3_build_profdata_sha256" \
                "promotion_manifest_sha256=$e3_profile_input_manifest_sha256" \
                "e3_tool_bundle_sha256=$integrated_tools_hash_sha256" \
                'next_app_build_id=B143' \
                'next_app_purpose=final-debug-release-bars' \
                'status=pass' \
                "${expected_e3_unattended_contracts[@]}"; do
                e3_complete_key=${e3_complete_contract%%=*}
                e3_complete_value=${e3_complete_contract#*=}
                [[ "$(read_exact_manifest_value \
                    "$e3_complete" "$e3_complete_key")" == \
                        "$e3_complete_value" ]] \
                    || { echo "E3 COMPLETE contract mismatch: $e3_complete_key" >&2; exit 108; }
            done
            for e3_complete_manifest_field in \
                unified_profile_use_preflight_sha256 \
                unified_profile_use_profdata_sha256 \
                e3_tool_git_head \
                e3_tool_tree \
                unprofiled_warning_count \
                missing_warning_count \
                unprofiled_warning_log_sha256 \
                missing_warning_log_sha256; do
                e3_build_manifest_field=$e3_complete_manifest_field
                case "$e3_complete_manifest_field" in
                    unified_profile_use_preflight_sha256)
                        e3_build_manifest_field=parent_e2_unified_preflight_sha256
                        ;;
                    unified_profile_use_profdata_sha256)
                        e3_build_manifest_field=parent_e2_unified_profdata_sha256
                        ;;
                esac
                [[ "$(read_exact_manifest_value \
                        "$e3_complete" "$e3_complete_manifest_field")" == \
                    "$(read_exact_manifest_value \
                        "$integrated_manifest" \
                        "$e3_build_manifest_field")" ]] \
                    || { echo "E3 COMPLETE/build-manifest chain mismatch: $e3_complete_manifest_field" >&2; exit 108; }
            done
        fi
    fi

    for integrated_artifact_gate_value in \
        "profile=$integrated_profile" \
        "${integrated_baseline_artifact_gates[@]}" \
        "${pgo_artifact_gates[@]}" \
        'status=pass'; do
        grep -Fxq "$integrated_artifact_gate_value" "$integrated_artifact_gate" \
            || { echo "Required integrated artifact gate is missing: $integrated_artifact_gate_value" >&2; exit 104; }
        integrated_artifact_gate_field=${integrated_artifact_gate_value%%=*}
        integrated_artifact_gate_field_count=$(
            grep -Ec "^${integrated_artifact_gate_field}=" \
                "$integrated_artifact_gate" || true
        )
        [[ "$integrated_artifact_gate_field_count" -eq 1 ]] \
            || { echo "Integrated artifact gate field is not unique: $integrated_artifact_gate_field" >&2; exit 104; }
    done

    if [[ "$integrated_stage" == e3-use ]]; then
        for integrated_count_field in \
            shipped_elf_count \
            validated_elf_count; do
            mapfile -t integrated_manifest_count_values < <(
                awk -F= -v key="$integrated_count_field" \
                    '$1 == key { print $2 }' "$integrated_manifest"
            )
            mapfile -t integrated_gate_count_values < <(
                awk -F= -v key="$integrated_count_field" \
                    '$1 == key { print $2 }' "$integrated_artifact_gate"
            )
            if [[ ${#integrated_manifest_count_values[@]} -ne 1 \
                || ${#integrated_gate_count_values[@]} -ne 1 \
                || ! ${integrated_manifest_count_values[0]} \
                    =~ ^[1-9][0-9]*$ \
                || ${integrated_manifest_count_values[0]} \
                    != "${integrated_gate_count_values[0]}" ]]; then
                echo "PGO manifest/artifact-gate ELF count is invalid: $integrated_count_field" >&2
                exit 106
            fi
            case "$integrated_count_field" in
                shipped_elf_count)
                    integrated_shipped_elf_count=${integrated_gate_count_values[0]}
                    ;;
                validated_elf_count)
                    integrated_validated_elf_count=${integrated_gate_count_values[0]}
                    ;;
            esac
        done
        if [[ "$integrated_shipped_elf_count" \
            != "$integrated_validated_elf_count" ]]; then
            echo "PGO shipped and validated ELF counts differ" >&2
            exit 106
        fi
        if [[ "$allocator_validated_elf_count" \
            != "$integrated_validated_elf_count" ]]; then
            echo "PGO allocator and artifact-gate validated ELF counts differ" >&2
            exit 106
        fi
    fi

    if [[ "$integrated_stage" == e3-use ]]; then
        for parent_e2_field in \
            parent_e2_webkit_sha256 \
            parent_e2_staged_webkit_sha256 \
            parent_e2_build_manifest_sha256 \
            parent_e2_artifact_gate_sha256; do
            case "$parent_e2_field" in
                parent_e2_webkit_sha256)
                    expected_parent_e2_value=$expected_e2_r4_engine_sha256
                    ;;
                parent_e2_staged_webkit_sha256)
                    expected_parent_e2_value=$expected_e2_r4_staged_engine_sha256
                    ;;
                parent_e2_build_manifest_sha256)
                    expected_parent_e2_value=$expected_e2_r4_repair_manifest_sha256
                    ;;
                parent_e2_artifact_gate_sha256)
                    expected_parent_e2_value=$expected_e2_r4_repair_artifact_gate_sha256
                    ;;
            esac
            mapfile -t e3_manifest_parent_values < <(
                awk -F= -v key="$parent_e2_field" \
                    '$1 == key { print tolower($2) }' \
                    "$integrated_manifest"
            )
            mapfile -t e3_gate_parent_values < <(
                awk -F= -v key="$parent_e2_field" \
                    '$1 == key { print tolower($2) }' \
                    "$integrated_artifact_gate"
            )
            mapfile -t e3_input_parent_values < <(
                awk -F= -v key="$parent_e2_field" \
                    '$1 == key { print tolower($2) }' \
                    "$e3_profile_input_manifest"
            )
            if [[ ${#e3_manifest_parent_values[@]} -ne 1 \
                || ${#e3_gate_parent_values[@]} -ne 1 \
                || ${#e3_input_parent_values[@]} -ne 1 \
                || ! ${e3_manifest_parent_values[0]} =~ ^[0-9a-f]{64}$ \
                || ${e3_manifest_parent_values[0]} \
                    != "${e3_gate_parent_values[0]}" \
                || ${e3_manifest_parent_values[0]} \
                    != "${e3_input_parent_values[0]}" \
                || ${e3_manifest_parent_values[0]} \
                    != "$expected_parent_e2_value" ]]; then
                echo "E3 parent E2 lineage is missing, malformed, duplicated, or inconsistent: $parent_e2_field" >&2
                exit 108
            fi
        done
    fi

    mapfile -t integrated_gate_candidate_hashes < <(
        awk -F= '$1 == "candidate_sha256" { print tolower($2) }' \
            "$integrated_artifact_gate"
    )
    if [[ ${#integrated_gate_candidate_hashes[@]} -ne 1 \
        || ! ${integrated_gate_candidate_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${integrated_gate_candidate_hashes[0]} != "$active_artifact_engine_hash" ]]; then
        echo "Integrated artifact gate does not identify the active unstripped engine" >&2
        exit 104
    fi
    mapfile -t integrated_library_engine_hashes < <(
        awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
            "$integrated_library_hash"
    )
    if [[ ${#integrated_library_engine_hashes[@]} -ne 1 \
        || ! ${integrated_library_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
        || ${integrated_library_engine_hashes[0]} != "$active_artifact_engine_hash" ]]; then
        echo "Integrated library SHA256 does not identify the active engine" >&2
        exit 104
    fi
    integrated_component_engine_hash_authority=$active_artifact_engine_hash
    if [[ "$integrated_stage" == e2-generate ]]; then
        integrated_component_engine_hash_authority=$pgo_immediate_lineage_engine_hash
    fi
    for integrated_component_hash_name in "${integrated_component_hashes[@]}"; do
        mapfile -t integrated_component_engine_hashes < <(
            awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ { print tolower($1) }' \
                "$integrated_component_evidence_root/$integrated_component_hash_name"
        )
        if [[ ${#integrated_component_engine_hashes[@]} -ne 1 \
            || ! ${integrated_component_engine_hashes[0]} =~ ^[0-9a-f]{64}$ \
            || ${integrated_component_engine_hashes[0]} \
                != "$integrated_component_engine_hash_authority" ]]; then
            echo "Integrated component lineage does not identify its engine authority: $integrated_component_hash_name" >&2
            exit 104
        fi
    done

    grep -Fxq 'source_prerequisites=qnx-worker-microtask-v1+qnx-messageport-v1' \
        "$integrated_component_evidence_root/QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt"
    grep -Fxq 'runtime_default=all-performance-policies-off' \
        "$integrated_component_evidence_root/QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt"
    keyboard_manifest="$integrated_component_evidence_root/KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt"
    grep -Fxq 'runtime_default=off' "$keyboard_manifest"
    if [[ "$integrated_stage" == e1-off ]]; then
        # The immutable E1 artifact predates these two E2 provenance labels.
        # Pin its exact historical manifest instead of inventing later claims.
        assert_file_sha256 \
            "$keyboard_manifest" \
            "$expected_e1_keyboard_manifest_sha256" \
            "Historical E1 keyboard manifest"
    else
        grep -Fxq 'observation_gate=metrics-or-priority' \
            "$keyboard_manifest"
        grep -Fxq 'functional_policy_gate=priority-only' \
            "$keyboard_manifest"
    fi
    grep -Fxq 'payload=url-dom-text-script-source-none' \
        "$integrated_component_evidence_root/WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt"
    if [[ "$integrated_stage" == e1-off ]]; then
        grep -Fxq 'interposition=none' \
            "$runtime/lib/build-provenance/WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt"
        mapfile -t e1_allocator_engine_hashes < <(
            awk '$2 ~ /libWPEWebKit-2\.0\.so\.1\.3\.5$/ {
                print tolower($1)
            }' \
                "$runtime/lib/build-provenance/webprocess-mimalloc-e1-sha256.txt"
        )
        if [[ ${#e1_allocator_engine_hashes[@]} -ne 1 \
            || ${e1_allocator_engine_hashes[0]} \
                != "$active_artifact_engine_hash" ]]; then
            echo "E1 allocator SHA256 does not identify the active engine" >&2
            exit 104
        fi
    fi
    grep -Fxq 'error_and_crash_reporting=retained' \
        "$integrated_component_evidence_root/QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt"
    if [[ "$integrated_stage" == e1-off ]]; then
        grep -Fxq \
            'parent=e1-worker-dom-keyboard-telemetry-mimalloc-integrated' \
            "$integrated_component_evidence_root/QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt"
    else
        grep -Fxq \
            'parent=e1-worker-dom-keyboard-telemetry-integrated-source-lineage' \
            "$integrated_component_evidence_root/QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt"
        if grep -Fq 'parent=e1-worker-dom-keyboard-telemetry-mimalloc-integrated' \
                "$integrated_component_evidence_root/QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt"; then
            echo "PGO hotpath provenance retained the historical mimalloc parent label" >&2
            exit 106
        fi
    fi

    for integrated_binary_witness in \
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
        BB10_WPE_DIAGNOSTIC_TRACE; do
        grep -aFq "$integrated_binary_witness" \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Integrated engine binary witness is missing: $integrated_binary_witness" >&2; exit 104; }
    done
    if [[ "$integrated_stage" == e1-off ]]; then
        grep -aFq 'BB10_WPE_PROCESS_ALLOCATOR' \
            "$runtime/lib/libWPEWebKit-2.0.so.1" \
            || { echo "Historical E1 allocator selector witness is missing" >&2; exit 104; }
    elif grep -aEq 'BB10_WPE_(PROCESS_ALLOCATOR|MIMALLOC_COLLECT)' \
            "$runtime/lib/libWPEWebKit-2.0.so.1"; then
        echo "PGO engine retained a compiled mimalloc selector" >&2
        exit 106
    fi
    if [[ "$integrated_stage" == e2-generate \
        || "$integrated_stage" == e3-use ]]; then
        [[ "$pgo_parent_e1_lineage_overlay_active" == 1 ]] \
            || { echo "PGO parent E1 historical lineage overlay was not validated" >&2; exit 106; }
        for pgo_historical_feature_witness in \
            BB10_WPE_SCROLL_RASTER_FAST_THRESHOLD \
            BB10_WPE_IDLE_UPLOAD_TILES \
            staged-range=64..256 \
            BB10_WPE_ASYNC_SCROLL_OVERLAY \
            BB10_WPE2444_SCROLL_PRIORITY_V12 \
            BB10_WPE_KINETIC_CAPTURE_MS \
            BB10_WPE_KINETIC_VELOCITY_GAIN \
            BB10_WPE_KINETIC_FRICTION \
            BB10_WPE_KINETIC_MAX_VELOCITY \
            BB10_WPE_SCROLL_RASTER_FAST_INTERVAL_MS \
            BB10_WPE_SCROLL_RASTER_SLOW_INTERVAL_MS \
            BB10_WPE_SCROLL_RASTER_IDLE_TILES_MAX \
            BB10_WPE_SCROLL_RASTER_RECOVERY_INTERVAL_MS \
            BB10_WPE_IDLE_UPLOAD_TILES_MAX \
            BB10_WPE_IDLE_PREPAINT_VIEWPORTS_MID \
            BB10_WPE_IDLE_PREPAINT_VIEWPORTS_MAX \
            BB10_WPE_PAINTING_OUTSTANDING_CAP \
            BB10_WPE2444_SCROLL_PRIORITY_V13 \
            BB10_WPE_QNX_INTERACTIVE_QOS \
            BB10_WPE_QNX_INTERACTIVE_PRIORITY \
            BB10_WPE_QNX_INTERACTIVE_FIFO \
            BB10_WPE2444_SCROLL_PRIORITY_V14 \
            BB10_WPE_KINETIC_MAX_DURATION_MS \
            BB10_WPE_KINETIC_STALE_TIMEOUT_MS \
            BB10_WPE2444_SCROLL_PRIORITY_V15 \
            BB10_WPE_IDLE_ANIMATION_FRAME_MS \
            pending-upload=await-completion-direct-v3 \
            pending-upload=completion-watchdog-fired-v3 \
            idle-animation=throttled-v1 \
            BB10_WPE2444_SCROLL_PRIORITY_V16 \
            fallback-tick=scrolling-thread-v1 \
            native-kinetic-history=reset-nonmonotonic-v1 \
            BB10_WPE2444_SCROLL_PRIORITY_V17 \
            BB10_WPE_PAGE_ANIMATION_FRAME_MS \
            duplicate-kinetic-tick=suppressed-subframe-v1 \
            BB10_WPE2444_SCROLL_PRIORITY_V18 \
            BB10_WPE_INTERACTION_PAGE_ANIMATION_FRAME_MS \
            BB10_WPE_SETTLING_PAGE_ANIMATION_FRAME_MS \
            BB10_WPE2444_SCROLL_QUEUE_V19 \
            display-refresh=single-pending-v1 \
            BB10_WPE2444_INPUT_GATE_V20 \
            physical-wheel=preempts-refresh-v1 \
            BB10_WPE2444_QNX_SHORT_DIGEST_V1 \
            BB10_WPE2444_QNX_FLAT_SHM_CACHE_V1; do
            grep -aFq "$pgo_historical_feature_witness" \
                "$runtime/lib/libWPEWebKit-2.0.so.1" \
                || { echo "PGO current engine lacks a historical-lineage feature witness: $pgo_historical_feature_witness" >&2; exit 106; }
        done
        pgo_lineage_overlay_schema=bb10browser44-pgo-parent-e1-lineage-overlay-v1
        pgo_lineage_overlay_policy=pgo-stage-current-engine-authority+exact-e1-historical-lineage-only
        pgo_current_engine_authority="$integrated_manifest_name+$integrated_artifact_gate_name+$integrated_library_hash_name"
        if [[ "$integrated_stage" == e2-generate ]]; then
            pgo_lineage_overlay_schema=bb10browser44-pgo-parent-e1-r3-lineage-overlay-v2
            pgo_lineage_overlay_policy=pgo-stage-current-engine-authority+exact-e1-historical-lineage+parent-r3-lineage-only
            pgo_current_engine_authority="$integrated_manifest_name+$integrated_artifact_gate_name+$integrated_complete_name+$integrated_library_hash_name"
        elif [[ "$integrated_stage" == e3-use ]]; then
            pgo_current_engine_authority="$integrated_manifest_name+$integrated_artifact_gate_name+$integrated_complete_name+$integrated_rebuild_state_name+$integrated_library_hash_name"
        fi
        {
            echo "schema=$pgo_lineage_overlay_schema"
            echo "stage=$integrated_stage"
            echo "policy=$pgo_lineage_overlay_policy"
            echo "parent_e1_artifact_volume=$expected_pgo_parent_e1_artifact_volume"
            echo "parent_e1_git_head=$expected_pgo_parent_e1_git_head"
            echo "parent_e1_webkit_sha256=$expected_pgo_parent_e1_webkit_sha256"
            echo "parent_e1_build_manifest_sha256=$expected_pgo_parent_e1_build_manifest_sha256"
            echo "parent_e1_artifact_gate_sha256=$expected_pgo_parent_e1_artifact_gate_sha256"
            echo "historical_v11_engine_sha256=$expected_pgo_historical_v11_engine_sha256"
            echo "historical_v12_v20_engine_sha256=$expected_pgo_historical_v12_v20_engine_sha256"
            echo "historical_worker_engine_sha256=$expected_pgo_historical_worker_engine_sha256"
            echo "historical_messageport_engine_sha256=$expected_pgo_historical_messageport_engine_sha256"
            echo "historical_short_digest_engine_sha256=$expected_pgo_historical_short_digest_engine_sha256"
            echo "historical_flat_shm_engine_sha256=$expected_pgo_historical_flat_shm_engine_sha256"
            echo "historical_lineage_file_count=${#pgo_historical_lineage_files[@]}"
            echo "current_engine_sha256=$active_artifact_engine_hash"
            echo "current_engine_authority=$pgo_current_engine_authority"
            if [[ "$integrated_stage" == e2-generate ]]; then
                echo "parent_r3_directory=$e2_r4_parent_r3_directory_name"
                echo 'parent_r3_role=lineage-only'
                echo "parent_r3_evidence_sha256=$expected_e2_r4_parent_r3_index_sha256"
                echo "parent_r3_archive_entry_count=$expected_e2_r4_parent_r3_archive_entry_count"
                echo "parent_r3_archive_tree_sha256=$expected_e2_r4_parent_r3_archive_tree_sha256"
            elif [[ "$integrated_stage" == e3-use ]]; then
                echo "e3_complete=$integrated_complete_name"
                echo "e3_complete_sha256=$e3_complete_sha256"
                echo "e3_rebuild_state=$integrated_rebuild_state_name"
                echo "e3_rebuild_state_sha256=$e3_rebuild_state_sha256"
            fi
            echo 'current_engine_marker_scope=v12-v20+worker-messageport+short-digest+flat-shm'
            echo 'status=pass'
        } > "$runtime/lib/build-provenance/$pgo_parent_e1_lineage_overlay_name"
    fi
else
    for unexpected_integrated_evidence in \
        "${integrated_top_evidence[@]}" \
        "${integrated_component_manifests[@]}" \
        "${integrated_component_hashes[@]}" \
        "${e1_allocator_evidence[@]}" \
        "$pgo_allocator_evidence" \
        e1-integrated-tools-sha256.txt \
        E3_PGO_PROFILE_INPUT_MANIFEST.txt \
        "$e2_r4_parent_r3_directory_name"; do
        if [[ -e "$runtime/lib/build-provenance/$unexpected_integrated_evidence" ]]; then
            echo "Integrated evidence is present without an explicit stage: $unexpected_integrated_evidence" >&2
            exit 105
        fi
    done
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

verify_integrated_profile_elf()
{
    local elf_file=$1
    local phase=$2
    local require_static_profile_runtime=${3:-0}
    local inspection_dir
    local symbols_file
    local dynamic_file
    local sections_file
    local validation_error=
    local validation_rc=106
    inspection_dir=$(mktemp -d "$runtime/.readelf-profile.XXXXXX") \
        || { echo "Could not create readelf inspection directory" >&2; return 106; }
    symbols_file="$inspection_dir/symbols.txt"
    dynamic_file="$inspection_dir/dynamic.txt"
    sections_file="$inspection_dir/sections.txt"
    if ! "$readelf" -Ws "$elf_file" > "$symbols_file"; then
        rm -f "$symbols_file" "$dynamic_file" "$sections_file"
        rmdir "$inspection_dir"
        echo "readelf symbol inspection failed for $phase ELF: $elf_file" >&2
        return 106
    fi
    if ! "$readelf" -d "$elf_file" > "$dynamic_file"; then
        rm -f "$symbols_file" "$dynamic_file" "$sections_file"
        rmdir "$inspection_dir"
        echo "readelf dynamic inspection failed for $phase ELF: $elf_file" >&2
        return 106
    fi
    if ! "$readelf" -SW "$elf_file" > "$sections_file"; then
        rm -f "$symbols_file" "$dynamic_file" "$sections_file"
        rmdir "$inspection_dir"
        echo "readelf section inspection failed for $phase ELF: $elf_file" >&2
        return 106
    fi

    if awk '$7 == "UND" && $8 ~ /^__llvm_profile/ { found = 1 }
            END { exit found ? 0 : 1 }' "$symbols_file"; then
        validation_error="Unresolved LLVM profile symbol remains in $phase engine: $elf_file"
    elif awk 'tolower($0) ~ /shared library:.*(clang_rt|profile)/ {
                found = 1
            }
            END { exit found ? 0 : 1 }' "$dynamic_file"; then
        validation_error="Dynamic profile runtime dependency remains in $phase engine: $elf_file"
    fi

    case "$integrated_stage" in
        e2-generate)
            for profile_section in \
                __llvm_prf_cnts \
                __llvm_prf_data \
                __llvm_prf_names; do
                if [[ -z "$validation_error" ]] \
                    && ! awk -v section="$profile_section" \
                        'index($0, section) { found = 1 }
                            END { exit found ? 0 : 1 }' \
                        "$sections_file"; then
                    validation_error="Required LLVM profile section is missing from $phase engine: $profile_section"
                fi
            done
            if [[ -z "$validation_error" \
                && "$require_static_profile_runtime" == 1 ]] \
                && ! awk '$7 != "UND" && $8 ~ /^__llvm_profile_runtime(@|$)/ { found = 1 }
                    END { exit found ? 0 : 1 }' \
                    "$symbols_file"; then
                validation_error="Static LLVM profile runtime definition is missing from E2 $phase ELF: $elf_file"
            fi
            ;;
        e1-off|e3-use)
            if [[ -z "$validation_error" ]]; then
                validation_rc=108
            fi
            if [[ -z "$validation_error" ]] \
                && awk '$0 ~ /__llvm_(prf|cov)/ { found = 1 }
                    END { exit found ? 0 : 1 }' \
                    "$sections_file"; then
                validation_error="LLVM generation section is present in $integrated_stage $phase engine"
            elif [[ -z "$validation_error" ]] \
                && awk '$0 ~ /__llvm_profile/ { found = 1 }
                    END { exit found ? 0 : 1 }' \
                    "$symbols_file"; then
                validation_error="LLVM profile runtime symbol is present in $integrated_stage $phase engine"
            fi
            ;;
    esac

    rm -f "$symbols_file" "$dynamic_file" "$sections_file"
    rmdir "$inspection_dir"
    if [[ -n "$validation_error" ]]; then
        echo "$validation_error" >&2
        return "$validation_rc"
    fi
}

# Strip only the runtime staging copy. The unstripped engine artifact remains
# untouched in the read-only artifact volume for crash symbolization.
webkit_runtime="$runtime/lib/libWPEWebKit-2.0.so.1"
if [[ "$integrated_family" == 1 ]]; then
    verify_integrated_profile_elf \
        "$artifacts/lib/libWPEWebKit-2.0.so.1.3.5" unstripped 1
fi
webkit_size_before=$(wc -c < "$webkit_runtime")
"$strip" --strip-unneeded "$webkit_runtime"
webkit_size_after=$(wc -c < "$webkit_runtime")
if (( webkit_size_after >= webkit_size_before )); then
    echo "WebKit runtime strip did not reduce the staging DSO: before=$webkit_size_before after=$webkit_size_after" >&2
    exit 35
fi
"$readelf" -d "$webkit_runtime" | grep -Fq 'Library soname: [libWPEWebKit-2.0.so.1]'
if [[ "$integrated_family" == 1 ]]; then
    verify_integrated_profile_elf "$webkit_runtime" staged
fi
webkit_staged_hash=$(sha256sum "$webkit_runtime" | awk '{ print tolower($1) }')
if [[ "$integrated_family" == 1 ]]; then
    case "$integrated_stage" in
        e1-off)
            integrated_staged_hash_name=e1-integrated-staged-sha256.txt
            ;;
        e2-generate)
            integrated_staged_hash_name=e2-pgo-generate-staged-sha256.txt
            ;;
        e3-use)
            integrated_staged_hash_name=e3-pgo-use-staged-sha256.txt
            ;;
    esac
    printf '%s  %s\n' "$webkit_staged_hash" \
        'lib/libWPEWebKit-2.0.so.1' \
        > "$runtime/lib/build-provenance/$integrated_staged_hash_name"
fi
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
if [[ "$integrated_family" == 1 ]]; then
    verify_integrated_profile_elf \
        "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess.bin" \
        staged-WPEWebProcess.bin 1
    verify_integrated_profile_elf \
        "$runtime/libexec/wpe-webkit-2.0/WPENetworkProcess.bin" \
        staged-WPENetworkProcess.bin 1
fi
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

wrapper_build_flags=()
if [[ "$integrated_stage" == e2-generate \
    || "$integrated_stage" == e3-use ]]; then
    wrapper_build_flags+=(-DBB10_WPE_PGO_SYSTEM_ALLOCATOR_CLEAR_ONLY=1)
fi
"$cc" -std=gnu11 -O2 -Wall -Wextra -Werror \
    "${wrapper_build_flags[@]}" "${common_flags[@]}" \
    /project/tools/runtime/wpe-process-env-wrapper.c \
    -o "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess"
cp "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess" \
    "$runtime/libexec/wpe-webkit-2.0/WPENetworkProcess"
if [[ "$integrated_stage" == e2-generate \
    || "$integrated_stage" == e3-use ]]; then
    grep -aFq 'BB10_WPE_PGO_ALLOCATOR_CLEAR_ONLY_V1' \
        "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess"
    if grep -aFq 'mimalloc' \
            "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess"; then
        echo "PGO process wrapper retained a mimalloc value or routing witness" >&2
        exit 106
    fi
else
    grep -aFq 'allocator=%s mimalloc_collect=%s' \
        "$runtime/libexec/wpe-webkit-2.0/WPEWebProcess"
fi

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
    -I"$deps/include/libsoup-3.0" \
    -I"$deps/include/freetype2" \
    -I"$toolchain/include" \
    /project/main.c /project/bbutil.c /project/hangul.c \
    /project/media_qnx.c /project/media_download_qnx.c \
    -o "$runtime/BB10Browser44" \
    "${link_paths[@]}" \
    -Wl,-z,now \
    -lbps -lscreen -lEGL -lGLESv2 \
    -lmmrndclient -lstrm \
    "$deps/lib/libsoup-3.0.so" \
    "$deps/lib/libgio-2.0.so" \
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
