param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [switch]$Resume
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot `
    'tools\media\patch-wpe2444-qnx-native-media-alpha-clear-e32-r1.sh'
$patchSha256 =
    'eb4745abce136473af5009f64c804831bd4494d14605c8cad1ea825866362061'
$parentEngineSha256 =
    '6418ec057a8099c378f0391089ef4dc4a68dd90cac5b74434727b54f4ba4b133'
$scope = 'wpe2444-e32-qnx-native-media-alpha-clear-r1'

$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e31-qnx-media-eos-lifetime-r1'
    build = 'bb10browser-2444-build-e31-qnx-media-eos-lifetime-r1'
    artifacts = 'bb10browser-2444-artifacts-e31-qnx-media-eos-lifetime-r1'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e32-qnx-native-media-alpha-clear-r1'
    build = 'bb10browser-2444-build-e32-qnx-native-media-alpha-clear-r1'
    artifacts = 'bb10browser-2444-artifacts-e32-qnx-native-media-alpha-clear-r1'
}
$ccache = 'bb10browser-2444-ccache-e17-qnx-llint-safe-r1'
$toolchain = 'bb10browser-2444-toolchain-r1'
$deps = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
$profile = 'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
$toolsVolume = 'bb10browser-2444-tools-e9-qnx-native-media-log2-r1'

function ConvertTo-NormalizedUtf8 {
    param([Parameter(Mandatory = $true)][string]$Text)
    $normalized = $Text.Replace("`r`n", "`n").Replace("`r", "`n")
    return [Text.Encoding]::UTF8.GetBytes($normalized)
}

function Get-NormalizedSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($hasher.ComputeHash(
            (ConvertTo-NormalizedUtf8 ([IO.File]::ReadAllText($Path)))))).
            Replace('-', '').ToLowerInvariant()
    }
    finally { $hasher.Dispose() }
}

function Expand-Template {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][hashtable]$Values
    )
    foreach ($key in $Values.Keys) {
        $Text = $Text.Replace("@@$key@@", [string]$Values[$key])
    }
    if ($Text -match '@@[A-Z0-9_]+@@') {
        throw "Unexpanded E32 token: $($Matches[0])"
    }
    return $Text
}

function Invoke-Docker {
    param(
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$Operation
    )
    Write-Output "E32_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Operation failed" }
}

foreach ($requiredFile in @($docker, $patchPath)) {
    if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Missing E32 engine input: $requiredFile"
    }
}
if ((Get-NormalizedSha256 $patchPath) -cne $patchSha256) {
    throw 'Unexpected normalized E32 patch hash'
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) { throw 'Could not list Docker volumes' }
$requiredVolumes = @($ccache, $toolchain, $deps, $profile, $toolsVolume) +
    @($parentVolumes.Values)
foreach ($requiredVolume in $requiredVolumes) {
    if ($requiredVolume -notin $names) {
        throw "Missing E32 prerequisite volume: $requiredVolume"
    }
}

if (-not $Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E32 output volume: $candidate"
        }
    }
    foreach ($role in @('source', 'build', 'artifacts')) {
        $parent = $parentVolumes[$role]
        $destination = $volumes[$role]
        Invoke-Docker @(
            'volume', 'create',
            '--label', "bb10browser.scope=$scope",
            '--label', "bb10browser.role=$role",
            '--label', "bb10browser.parent=$parent",
            '--label', "bb10browser.patch-sha256=$patchSha256",
            $destination
        ) "create-$role-volume"
        $clone = @'
set -euo pipefail
test -n "$(find /from -mindepth 1 -print -quit)"
test -z "$(find /to -mindepth 1 -print -quit)"
cp -a /from/. /to/
sync
printf '%s\n' \
  'schema=wpe2444-e32-volume-clone-v1' \
  'role=@@ROLE@@' \
  'parent=@@PARENT@@' \
  'patch_sha256=@@PATCH_SHA@@' \
  'status=complete' > /to/.bb10-e32-r1-clone-complete
sync
'@
        $clone = Expand-Template $clone @{
            ROLE = $role
            PARENT = $parent
            PATCH_SHA = $patchSha256
        }
        $encoded = [Convert]::ToBase64String(
            (ConvertTo-NormalizedUtf8 $clone))
        Invoke-Docker @(
            'run', '--rm', '--network', 'none', '--read-only',
            '--mount', "type=volume,src=$parent,dst=/from,readonly",
            '--mount', "type=volume,src=$destination,dst=/to",
            $image, 'bash', '-lc', "printf %s $encoded|base64 -d|bash"
        ) "clone-$role-volume"
    }
}
else {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -notin $names) {
            throw "Missing E32 resume volume: $candidate"
        }
    }
}

$applyPatch = @'
set -euo pipefail
patch=/tmp/e32.patch.sh
cpp=/source/Source/WebKit/Shared/CoordinatedGraphics/threadedcompositor/ThreadedCompositor.cpp
complete=/source/.bb10-e32-qnx-native-media-alpha-clear-r1-complete
test -s /source/.bb10-e31-r1-clone-complete
test -s /source/.bb10-e32-r1-clone-complete
grep -Fxq role=source /source/.bb10-e32-r1-clone-complete
sed 's/\r$//' /inputs/tools/media/patch-wpe2444-qnx-native-media-alpha-clear-e32-r1.sh > "$patch"
test "$(sha256sum "$patch" | awk '{print $1}')" = '@@PATCH_SHA@@'
bash "$patch" /source
test -s "$complete"
grep -Fxq status=pass "$complete"
output=$(sed -n 's/^cpp_output_sha256=//p' "$complete")
test -n "$output"
test "$(sha256sum "$cpp" | awk '{print $1}')" = "$output"
grep -Fq BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1 "$cpp"
grep -Fq BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR "$cpp"
sync
echo E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_SOURCE_OK=1
'@
$applyPatch = Expand-Template $applyPatch @{ PATCH_SHA = $patchSha256 }
$encodedApply = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $applyPatch))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=33554432',
    '--mount', "type=bind,src=$AppRoot,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    $image, 'bash', '-lc', "printf %s $encodedApply|base64 -d|bash"
) 'apply-qnx-native-media-alpha-clear-r1-patch'

$compile = @'
set -Eeuo pipefail
step=setup
trap 'rc=$?; echo "E32_ENGINE_FAIL step=$step rc=$rc line=$LINENO" >&2; exit $rc' ERR

toolchain_root=/toolchain/qnx800
abi=arm-blackberry-qnx8eabi
export BB10_QNX_ROOT=$toolchain_root
export QNX_HOST=$toolchain_root/x86_64-linux
export QNX_TARGET=$toolchain_root/$abi
export QNX_PREBUILT=$QNX_HOST/$abi
export QNX_PREBUILT_GCCLIB=$QNX_PREBUILT/lib64/gcc/$abi/9.3.0
export QNX_INC=$toolchain_root/include
export PATH=$toolchain_root/bin:$PATH
export LD_LIBRARY_PATH=$QNX_PREBUILT/lib64
export BB10_QNX_PREFIX_INCLUDE=/deps/prefix/include
export PKG_CONFIG_PATH=
export PKG_CONFIG_SYSROOT_DIR=
export PKG_CONFIG_LIBDIR=/deps/prefix/lib/pkgconfig:/deps/prefix/share/pkgconfig
export CCACHE_DIR=/ccache
export CCACHE_BASEDIR=/source
export CCACHE_COMPILERCHECK=content
export CCACHE_READONLY=1
export CCACHE_TEMPDIR=/tmp/ccache
mkdir -p "$CCACHE_TEMPDIR"

build_root=/build/bootstrap
artifact_root=/artifacts/bootstrap
parent_root=/parent-artifacts/bootstrap
profile=/pgo-profile/wpe2444-e2-merged.profdata
contract=$build_root/.bb10-pgo-ccache-contract
checks=/source/Source/cmake/GStreamerChecks.cmake
cpp=/source/Source/WebKit/Shared/CoordinatedGraphics/threadedcompositor/ThreadedCompositor.cpp
patch_complete=/source/.bb10-e32-qnx-native-media-alpha-clear-r1-complete
engine=$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=$parent_root/install/lib/libWPEWebKit-2.0.so.1.3.5

step=preflight
for role in source build artifacts; do
  test -s "/$role/.bb10-e32-r1-clone-complete"
  grep -Fxq "role=$role" "/$role/.bb10-e32-r1-clone-complete"
done
test -s "$patch_complete"
grep -Fxq status=pass "$patch_complete"
test "$(sha256sum "$parent_engine" | awk '{print $1}')" = '@@PARENT_ENGINE_SHA@@'
test -s "$build_root/build.ninja"
test -s "$contract"
test -s "$profile"

export BB10_WPE2444_PGO_STAGE=e3-use
export BB10_WPE2444_PGO_MODE=use
export BB10_WPE2444_PGO_PROFILE=$profile
export BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE=$contract
export BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256=$(sha256sum "$contract" | awk '{print $1}')

real_c=$(command -v clang-17)
real_cxx=$(command -v clang++-17)
shim=$(mktemp -d "$build_root/.bb10-e32-driver.XXXXXX")
cleanup() { rm -rf -- "$shim"; }
trap cleanup EXIT
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "$BB10_WPE2444_E32_REAL_CLANG_C" "$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "$shim/clang-17"
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "$BB10_WPE2444_E32_REAL_CLANG_CXX" "$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "$shim/clang++-17"
chmod 0555 "$shim/clang-17" "$shim/clang++-17"
export BB10_WPE2444_E32_REAL_CLANG_C=$real_c
export BB10_WPE2444_E32_REAL_CLANG_CXX=$real_cxx
export PATH=$shim:$PATH
export CCACHE_EXTRAFILES=/project/tools/clang17/qnx-clang17-driver.sh:$contract:$checks
hash -r

step=plan
object_rel=Source/WebKit/CMakeFiles/WebKit.dir/__/__/DerivedSources/WebKit/unified-sources/UnifiedSource-50d0d8dd-12.cpp.o
object=$build_root/$object_rel
parent_object=/parent-build/bootstrap/$object_rel
unified_source=$build_root/DerivedSources/WebKit/unified-sources/UnifiedSource-50d0d8dd-12.cpp
engine_rel=lib/libWPEWebKit-2.0.so.1.3.5
engine_build=$build_root/$engine_rel
for input in "$object" "$parent_object" "$unified_source" "$engine_build"; do
  test -s "$input"
done
grep -Fq '#include "Shared/CoordinatedGraphics/threadedcompositor/ThreadedCompositor.cpp"' "$unified_source"
! grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1 "$parent_object"
parent_object_sha=$(sha256sum "$parent_object" | awk '{print $1}')
current_object_sha=$(sha256sum "$object" | awk '{print $1}')
if grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1 "$object"; then
  test "$current_object_sha" != "$parent_object_sha"
  object_already_built=1
else
  test "$current_object_sha" = "$parent_object_sha"
  object_already_built=0
fi

# The inherited CMake graph has hundreds of generated timestamps that remain
# dirty even after a successful PGO build. Asking Ninja for the default target
# would therefore rebuild unrelated JavaScriptCore/WebCore objects. Extract
# the exact commands for the one changed unified object and the final WebKit
# link edge; all other E31 objects remain byte-for-byte untouched.
compile_command=$(ninja -C "$build_root" -t commands -s "$object_rel")
test "$(printf '%s\n' "$compile_command" | wc -l)" -eq 1
printf '%s\n' "$compile_command" | grep -Fq "$object_rel"
printf '%s\n' "$compile_command" | grep -Fq "$unified_source"
link_command=$(ninja -C "$build_root" -t commands -s "$engine_rel")
test "$(printf '%s\n' "$link_command" | wc -l)" -eq 1
printf '%s\n' "$link_command" | grep -Fq -- "-o $engine_rel @CMakeFiles/WebKit.rsp"
printf '%s\n' "$compile_command" > "$artifact_root/e32-direct-compile-command.txt"
printf '%s\n' "$link_command" > "$artifact_root/e32-direct-link-command.txt"
compile_command_sha=$(sha256sum "$artifact_root/e32-direct-compile-command.txt" | awk '{print $1}')
link_command_sha=$(sha256sum "$artifact_root/e32-direct-link-command.txt" | awk '{print $1}')
plan_steps=2

step=compile
build_started=$(date +%s)
if test "$object_already_built" -eq 0; then
  (cd "$build_root" && eval "$compile_command") 2>&1 | tee "$artifact_root/e32-build.log"
else
  echo E32_DIRECT_OBJECT_REUSED=1 | tee "$artifact_root/e32-build.log"
fi
object_sha=$(sha256sum "$object" | awk '{print $1}')
test "$object_sha" != "$parent_object_sha"
grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1 "$object"

step=response-file
edge=$(grep -F -m 1 "build $engine_rel:" "$build_root/build.ninja")
test -n "$edge"
edge_after_rule=${edge#*: }
inputs=${edge_after_rule#* }
# Only explicit build-edge inputs belong in the linker response file. Ninja's
# single- and double-pipe suffixes are implicit/order-only dependencies; adding
# those paths as ordinary inputs duplicates the WebCore/JavaScriptCore object
# libraries that LINK_LIBRARIES already supplies.
inputs=$(printf '%s\n' "$inputs" | sed -e 's/ || .*$//' -e 's/ | .*$//')
link_path=$(awk -v target="build $engine_rel:" '
  index($0, target) == 1 { found = 1; next }
  found && /^  LINK_PATH = / { sub(/^  LINK_PATH = /, ""); print; exit }
  found && /^build / { exit }
' "$build_root/build.ninja")
link_libraries=$(awk -v target="build $engine_rel:" '
  index($0, target) == 1 { found = 1; next }
  found && /^  LINK_LIBRARIES = / { sub(/^  LINK_LIBRARIES = /, ""); print; exit }
  found && /^build / { exit }
' "$build_root/build.ninja")
rsp_rel=$(awk -v target="build $engine_rel:" '
  index($0, target) == 1 { found = 1; next }
  found && /^  RSP_FILE = / { sub(/^  RSP_FILE = /, ""); print; exit }
  found && /^build / { exit }
' "$build_root/build.ninja")
test -n "$inputs"
test -n "$link_libraries"
test "$rsp_rel" = CMakeFiles/WebKit.rsp
case "$inputs$link_path$link_libraries" in
  *'|'*) echo 'E32 response-file expansion retained a Ninja dependency separator' >&2; exit 1 ;;
  *'$'*) echo 'E32 response-file expansion contains an unsupported Ninja escape' >&2; exit 1 ;;
esac
printf '%s  %s  %s\n' "$inputs" "$link_path" "$link_libraries" > "$build_root/$rsp_rel"
test -s "$build_root/$rsp_rel"
duplicate_objects=$(tr ' ' '\n' < "$build_root/$rsp_rel" | sed '/^$/d' | grep '\.o$' | sort | uniq -d | wc -l)
test "$duplicate_objects" -eq 0
test "$(grep -oF "$object_rel" "$build_root/$rsp_rel" | wc -l)" -eq 1
rsp_sha=$(sha256sum "$build_root/$rsp_rel" | awk '{print $1}')

step=link
(cd "$build_root" && eval "$link_command") 2>&1 | tee -a "$artifact_root/e32-build.log"
build_elapsed=$(($(date +%s) - build_started))

step=install
cmake --install "$build_root" 2>&1 | tee -a "$artifact_root/e32-build.log"

step=identity
test -s "$engine"
file "$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
engine_sha=$(sha256sum "$engine" | awk '{print $1}')
test "$engine_sha" != '@@PARENT_ENGINE_SHA@@'
grep -aFq BB10_WPE2444_QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1 "$engine"
grep -aFq BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR "$engine"
grep -aFq BB10_WPE2444_QNX_MEDIA_EOS_LIFETIME_E31_R1 "$engine"
grep -aFq BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1 "$engine"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1 "$engine"
grep -aFq BB10_WPE_MEDIA_CODEC_POLICY "$engine"

step=abi
$abi-readelf -d "$parent_engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "$artifact_root/e32-parent-needed.txt"
$abi-readelf -d "$engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "$artifact_root/e32-candidate-needed.txt"
diff -u "$artifact_root/e32-parent-needed.txt" "$artifact_root/e32-candidate-needed.txt" > "$artifact_root/e32-needed-delta.txt" || true
test ! -s "$artifact_root/e32-needed-delta.txt"
! $abi-readelf -d "$engine" | grep -Fq '(TEXTREL)'
nm -D --defined-only "$parent_engine" | awk '{print $3}' | sort -u > "$artifact_root/e32-parent-defined.txt"
nm -D --defined-only "$engine" | awk '{print $3}' | sort -u > "$artifact_root/e32-candidate-defined.txt"
diff -u "$artifact_root/e32-parent-defined.txt" "$artifact_root/e32-candidate-defined.txt" > "$artifact_root/e32-defined-delta.txt" || true
test ! -s "$artifact_root/e32-defined-delta.txt"

step=settled
test "$(sha256sum "$object" | awk '{print $1}')" = "$object_sha"
test "$(sha256sum "$engine" | awk '{print $1}')" = "$engine_sha"
printf '%s\n' \
  "object_rel=$object_rel" \
  "parent_object_sha256=$parent_object_sha" \
  "object_sha256=$object_sha" \
  "response_file_sha256=$rsp_sha" \
  "compile_command_sha256=$compile_command_sha" \
  "link_command_sha256=$link_command_sha" \
  'other_object_compiles=0' \
  'status=pass' > "$artifact_root/e32-direct-build-audit.txt"
post_plan_steps=0

step=manifest
{
  echo schema=wpe2444-e32-qnx-native-media-alpha-clear-engine-r1
  echo stage=e32-qnx-native-media-alpha-clear-r1
  echo parent=e31-qnx-media-eos-lifetime-r1
  echo parent_engine_sha256=@@PARENT_ENGINE_SHA@@
  echo engine_sha256=$engine_sha
  echo patch_sha256=@@PATCH_SHA@@
  sed -n \
    -e 's/^parent_cpp_/patch_parent_cpp_/p' \
    -e 's/^cpp_output_/patch_cpp_output_/p' \
    -e 's/^changed_translation_unit=/changed_translation_unit=/p' \
    -e 's/^site_composition=/site_composition=/p' \
    -e 's/^default_clear=/default_clear=/p' \
    -e 's/^enabled_clear=/enabled_clear=/p' \
    "$patch_complete"
  echo alpha_clear_knob=BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR
  echo alpha_clear_default=off
  echo alpha_clear_b250=on
  echo parent_codec_policy=e28-h264-only-retained
  echo parent_crash_fix=e27-deferred-gl-resource-delete-retained
  echo decoder=qnx-mmrenderer-h264-aac
  echo eos_policy=html-media-ended
  echo loop_policy=deferred-renderer-recreate
  echo source_transition=renderer-recreate
  echo capability_policy=canplaytype-mediasource-mediacapabilities-h264-consistent
  echo youtube_default_path=progressive-h264-aac
  echo composition=e26-texturemapper-retained
  echo javascript_playback_bridge=off
  echo app_overlay=off
  echo media_source=compiled-on-runtime-and-per-site-setting
  echo pgo_stage=e3-use-retained
  echo build_mode=verified-direct-ninja-command-extraction
  echo changed_object=$object_rel
  echo parent_object_sha256=$parent_object_sha
  echo object_sha256=$object_sha
  echo response_file_sha256=$rsp_sha
  echo compile_command_sha256=$compile_command_sha
  echo link_command_sha256=$link_command_sha
  echo other_object_compiles=0
  echo build_parallelism=1
  echo build_plan_steps=$plan_steps
  echo post_build_plan_steps=$post_plan_steps
  echo build_elapsed_seconds=$build_elapsed
  echo status=pass
} > "$artifact_root/E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_R1_ENGINE_MANIFEST.txt"
(cd "$artifact_root" && find install gstreamer-runtime -type f -print0 | sort -z | xargs -0 sha256sum > E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_R1_COMPLETE.sha256)
echo WPE2444_E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_R1_ENGINE_OK=1 engine_sha256=$engine_sha elapsed_seconds=$build_elapsed plan_steps=$plan_steps
'@
$compile = Expand-Template $compile @{
    PATCH_SHA = $patchSha256
    PARENT_ENGINE_SHA = $parentEngineSha256
}
$encodedCompile = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $compile))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=1073741824',
    '--mount', "type=volume,src=$($volumes.source),dst=/source,readonly",
    '--mount', "type=volume,src=$($volumes.build),dst=/build",
    '--mount', "type=volume,src=$($parentVolumes.build),dst=/parent-build,readonly",
    '--mount', "type=volume,src=$ccache,dst=/ccache,readonly",
    '--mount', "type=volume,src=$($volumes.artifacts),dst=/artifacts",
    '--mount', "type=volume,src=$($parentVolumes.artifacts),dst=/parent-artifacts,readonly",
    '--mount', "type=volume,src=$toolsVolume,dst=/project,readonly",
    '--mount', "type=volume,src=$toolchain,dst=/toolchain,readonly",
    '--mount', "type=volume,src=$deps,dst=/deps,readonly",
    '--mount', "type=volume,src=$profile,dst=/pgo-profile,readonly",
    $image, 'bash', '-lc', "printf %s $encodedCompile|base64 -d|bash"
) 'compile-qnx-native-media-alpha-clear-r1-engine'

Write-Output (
    'E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts)"
)
