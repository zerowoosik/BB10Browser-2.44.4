param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [switch]$Resume,
    [switch]$FinalizeBuiltArtifacts
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
if ($FinalizeBuiltArtifacts -and -not $Resume) {
    throw 'FinalizeBuiltArtifacts requires Resume'
}

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot 'tools\media\patch-wpe2444-qnx-media-renderer-recreate-e30-r1.sh'
$patchSha256 = '3f472c839b4ed144374a036f0771f9fd5274b972390e19d7569bdd057247f83f'
$parentEngineSha256 = 'e71317b4f3b6d997e7fbbebe3ee52ac4eb96d19cc3f8b9cb9f0f348588670971'
$scope = 'wpe2444-e30-qnx-media-renderer-recreate-r1'

$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e29-qnx-media-eos-lifecycle-r1'
    build = 'bb10browser-2444-build-e29-qnx-media-eos-lifecycle-r1'
    artifacts = 'bb10browser-2444-artifacts-e29-qnx-media-eos-lifecycle-r1'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e30-qnx-media-renderer-recreate-r1'
    build = 'bb10browser-2444-build-e30-qnx-media-renderer-recreate-r1'
    artifacts = 'bb10browser-2444-artifacts-e30-qnx-media-renderer-recreate-r1'
}
$ccache = 'bb10browser-2444-ccache-e17-qnx-llint-safe-r1'
$toolchain = 'bb10browser-2444-toolchain-r1'
$deps = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
$profile = 'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
$toolsVolume = 'bb10browser-2444-tools-e9-qnx-native-media-log2-r1'

function ConvertTo-NormalizedUtf8 {
    param([Parameter(Mandatory = $true)][string]$Text)
    $crlf = [string][char]13 + [char]10
    $lf = [string][char]10
    $cr = [string][char]13
    $normalized = $Text.Replace($crlf, $lf).Replace($cr, $lf)
    return [Text.Encoding]::UTF8.GetBytes($normalized)
}

function Get-NormalizedSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    $bytes = ConvertTo-NormalizedUtf8 ([IO.File]::ReadAllText($Path))
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString($hasher.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    } finally {
        $hasher.Dispose()
    }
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
        throw "Unexpanded E30 template token: $($Matches[0])"
    }
    return $Text
}

function Invoke-Docker {
    param(
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$Operation
    )
    Write-Output "E30_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Operation failed"
    }
}

foreach ($requiredFile in @($docker, $patchPath)) {
    if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Missing E30 engine input: $requiredFile"
    }
}
if ((Get-NormalizedSha256 $patchPath) -cne $patchSha256) {
    throw 'Unexpected normalized E30 patch hash'
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) {
    throw 'Could not list Docker volumes'
}
$requiredVolumes = @($ccache, $toolchain, $deps, $profile, $toolsVolume) +
    @($parentVolumes.Values)
foreach ($requiredVolume in $requiredVolumes) {
    if ($requiredVolume -notin $names) {
        throw "Missing E30 parent volume: $requiredVolume"
    }
}

if (-not $Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E30 output volume: $candidate"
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
  'schema=wpe2444-e30-volume-clone-v1' \
  'role=@@ROLE@@' \
  'parent=@@PARENT@@' \
  'patch_sha256=@@PATCH_SHA@@' \
  'status=complete' > /to/.bb10-e30-r1-clone-complete
sync
'@
        $clone = Expand-Template $clone @{
            ROLE = $role
            PARENT = $parent
            PATCH_SHA = $patchSha256
        }
        $encodedClone = [Convert]::ToBase64String(
            (ConvertTo-NormalizedUtf8 $clone))
        Invoke-Docker @(
            'run', '--rm', '--network', 'none', '--read-only',
            '--mount', "type=volume,src=$parent,dst=/from,readonly",
            '--mount', "type=volume,src=$destination,dst=/to",
            $image, 'bash', '-lc',
            "printf %s $encodedClone|base64 -d|bash"
        ) "clone-$role-volume"
    }
} else {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -notin $names) {
            throw "Missing E30 resume volume: $candidate"
        }
    }
}

$allowNoWork = if ($Resume) { '1' } else { '0' }
$finalizeOnly = if ($FinalizeBuiltArtifacts) { '1' } else { '0' }
$tokens = @{
    PATCH_SHA = $patchSha256
    PARENT_ENGINE_SHA = $parentEngineSha256
    ALLOW_NO_WORK = $allowNoWork
    FINALIZE_ONLY = $finalizeOnly
}

$applyPatch = @'
set -euo pipefail
patch=/tmp/e30.patch.sh
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
complete=/source/.bb10-e30-qnx-media-renderer-recreate-r1-complete
test -s /source/.bb10-e29-r1-clone-complete
test -s /source/.bb10-e30-r1-clone-complete
grep -Fxq role=source /source/.bb10-e30-r1-clone-complete
sed 's/\r$//' /inputs/tools/media/patch-wpe2444-qnx-media-renderer-recreate-e30-r1.sh > "$patch"
test "$(sha256sum "$patch" | awk '{print $1}')" = '@@PATCH_SHA@@'
bash "$patch" /source
test -s "$complete"
grep -Fxq status=pass "$complete"
for row in cpp header; do
  output=$(sed -n "s/^${row}_output_sha256=//p" "$complete")
  test -n "$output"
  case "$row" in
    cpp) file=$cpp ;;
    header) file=$header ;;
  esac
  test "$(sha256sum "$file" | awk '{print $1}')" = "$output"
done
grep -Fq BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1 "$cpp"
grep -Fq 'bool ended() const final { return m_endReached; }' "$header"
sync
echo E30_QNX_MEDIA_RENDERER_RECREATE_SOURCE_OK=1
'@
$applyPatch = Expand-Template $applyPatch $tokens
$encodedApplyPatch = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $applyPatch))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=33554432',
    '--mount', "type=bind,src=$AppRoot,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    $image, 'bash', '-lc',
    "printf %s $encodedApplyPatch|base64 -d|bash"
) 'apply-qnx-media-renderer-recreate-r1-patch'

$compile = @'
set -Eeuo pipefail
step=setup
trap 'rc=$?; echo "E30_ENGINE_FAIL step=$step rc=$rc line=$LINENO" >&2; exit $rc' ERR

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
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
patch_complete=/source/.bb10-e30-qnx-media-renderer-recreate-r1-complete
engine=$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=$parent_root/install/lib/libWPEWebKit-2.0.so.1.3.5

step=preflight
for role in source build artifacts; do
  test -s "/$role/.bb10-e30-r1-clone-complete"
  grep -Fxq "role=$role" "/$role/.bb10-e30-r1-clone-complete"
done
test -s /source/.bb10-e30-qnx-media-renderer-recreate-r1-complete
grep -Fxq status=pass /source/.bb10-e30-qnx-media-renderer-recreate-r1-complete
for row in cpp header; do
  output=$(sed -n "s/^${row}_output_sha256=//p" "$patch_complete")
  test -n "$output"
  case "$row" in
    cpp) file=$cpp ;;
    header) file=$header ;;
  esac
  test "$(sha256sum "$file" | awk '{print $1}')" = "$output"
done
test -s "$build_root/build.ninja"
test -s "$contract"
test -s "$profile"
test "$(sha256sum "$parent_engine" | awk '{print $1}')" = '@@PARENT_ENGINE_SHA@@'

export BB10_WPE2444_PGO_STAGE=e3-use
export BB10_WPE2444_PGO_MODE=use
export BB10_WPE2444_PGO_PROFILE=$profile
export BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE=$contract
export BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256=$(sha256sum "$contract" | awk '{print $1}')

real_c=$(command -v clang-17)
real_cxx=$(command -v clang++-17)
shim=$(mktemp -d "$build_root/.bb10-e30-driver.XXXXXX")
cleanup() { rm -rf -- "$shim"; }
trap cleanup EXIT
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "$BB10_WPE2444_E30_REAL_CLANG_C" "$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "$shim/clang-17"
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "$BB10_WPE2444_E30_REAL_CLANG_CXX" "$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "$shim/clang++-17"
chmod 0555 "$shim/clang-17" "$shim/clang++-17"
export BB10_WPE2444_E30_REAL_CLANG_C=$real_c
export BB10_WPE2444_E30_REAL_CLANG_CXX=$real_cxx
export PATH=$shim:$PATH
export CCACHE_EXTRAFILES=/project/tools/clang17/qnx-clang17-driver.sh:$contract:$checks
hash -r

plan_steps=-1
plan_no_work=0
build_elapsed=0
if test '@@FINALIZE_ONLY@@' = 1; then
  step=finalize-preflight
  test -s "$engine"
  test -s "$artifact_root/e30-build.log"
else
  step=configure
  cmake -S /source -B "$build_root" \
    -DUSE_EXTERNAL_HOLEPUNCH=ON \
    -DUSE_QNX_OPENMAX_VIDEO=ON \
    -DUSE_QNX_MEDIA=OFF \
    -DENABLE_VIDEO=ON \
    -DENABLE_WEB_AUDIO=ON \
    -DENABLE_MEDIA_SOURCE=ON \
    2>&1 | tee "$artifact_root/e30-configure.log"
  grep -Eq '^USE_EXTERNAL_HOLEPUNCH:BOOL=ON$' "$build_root/CMakeCache.txt"
  grep -Eq '^USE_QNX_OPENMAX_VIDEO:BOOL=ON$' "$build_root/CMakeCache.txt"
  grep -Eq '^USE_QNX_MEDIA:BOOL=OFF$' "$build_root/CMakeCache.txt"
  grep -Eq '^ENABLE_MEDIA_SOURCE:BOOL=ON$' "$build_root/CMakeCache.txt"

  step=plan
  ninja -C "$build_root" -n 2>&1 | tee "$artifact_root/e30-build-plan.txt"
  if grep -Fq 'ninja: no work to do.' "$artifact_root/e30-build-plan.txt"; then
    test '@@ALLOW_NO_WORK@@' = 1
    plan_no_work=1
  else
    grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "$artifact_root/e30-build-plan.txt"
  fi
  plan_steps=$(grep -Ec '^\[[0-9]+/[0-9]+\]' "$artifact_root/e30-build-plan.txt" || true)

  step=compile
  build_started=$(date +%s)
  ninja -C "$build_root" -j 8 2>&1 | tee "$artifact_root/e30-build.log"
  build_elapsed=$(($(date +%s) - build_started))

  step=install
  cmake --install "$build_root" 2>&1 | tee -a "$artifact_root/e30-build.log"
fi

step=identity
test -s "$engine"
file "$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
engine_sha=$(sha256sum "$engine" | awk '{print $1}')
test "$engine_sha" != '@@PARENT_ENGINE_SHA@@'
grep -aFq BB10_WPE_MEDIA_CODEC_POLICY "$engine"
grep -aFq BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1 "$engine"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1 "$engine"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1 "$engine"
grep -aFq 'BB10_WPE2444_QNX_IMAGE_SUBSAMPLING_E8_R3|contract=v3' "$engine"

step=abi
$abi-readelf -d "$parent_engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "$artifact_root/e30-parent-needed.txt"
$abi-readelf -d "$engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "$artifact_root/e30-candidate-needed.txt"
diff -u "$artifact_root/e30-parent-needed.txt" "$artifact_root/e30-candidate-needed.txt" > "$artifact_root/e30-needed-delta.txt" || true
test ! -s "$artifact_root/e30-needed-delta.txt"
! $abi-readelf -d "$engine" | grep -Fq '(TEXTREL)'
nm -D --defined-only "$parent_engine" | awk '{print $3}' | sort -u > "$artifact_root/e30-parent-defined.txt"
nm -D --defined-only "$engine" | awk '{print $3}' | sort -u > "$artifact_root/e30-candidate-defined.txt"
diff -u "$artifact_root/e30-parent-defined.txt" "$artifact_root/e30-candidate-defined.txt" > "$artifact_root/e30-defined-delta.txt" || true
test ! -s "$artifact_root/e30-defined-delta.txt"

step=settled
ninja -C "$build_root" -n > "$artifact_root/e30-post-build-plan.txt"
post_plan_steps=$(grep -Ec '^\[[0-9]+/[0-9]+\]' "$artifact_root/e30-post-build-plan.txt" || true)

step=manifest
{
  echo schema=wpe2444-e30-qnx-media-renderer-recreate-engine-r1
  echo stage=e30-qnx-media-renderer-recreate-r1
  echo parent=e29-qnx-media-eos-lifecycle-r1
  echo parent_engine_sha256=@@PARENT_ENGINE_SHA@@
  echo engine_sha256=$engine_sha
  echo patch_sha256=@@PATCH_SHA@@
  sed -n \
    -e 's/^parent_cpp_/patch_parent_cpp_/p' \
    -e 's/^parent_header_/patch_parent_header_/p' \
    -e 's/^cpp_output_/patch_cpp_output_/p' \
    -e 's/^header_output_/patch_header_output_/p' \
    "$patch_complete"
  echo parent_codec_policy=e28-h264-only-retained
  echo parent_crash_fix=e27-deferred-gl-resource-delete-retained
  echo decoder=qnx-mmrenderer-h264-aac
  echo capability_policy=canplaytype-mediasource-mediacapabilities-h264-consistent
  echo youtube_default_path=progressive-h264-aac
  echo eos_policy=html-media-ended
  echo loop_policy=deferred-renderer-recreate
  echo source_transition=renderer-recreate
  echo last_frame=retained
  echo composition=e26-texturemapper-retained
  echo media_source=compiled-on-runtime-and-per-site-setting
  echo javascript_playback_bridge=off
  echo app_overlay=off
  echo pgo_stage=e3-use-retained
  echo build_parallelism=8
  echo resumed_settled_plan=$plan_no_work
  echo finalized_existing_artifacts=@@FINALIZE_ONLY@@
  echo build_plan_steps=$plan_steps
  echo post_build_plan_steps=$post_plan_steps
  echo build_elapsed_seconds=$build_elapsed
  echo status=pass
} > "$artifact_root/E30_QNX_MEDIA_RENDERER_RECREATE_R1_ENGINE_MANIFEST.txt"
(cd "$artifact_root" && find install gstreamer-runtime -type f -print0 | sort -z | xargs -0 sha256sum > E30_QNX_MEDIA_RENDERER_RECREATE_R1_COMPLETE.sha256)
echo WPE2444_E30_QNX_MEDIA_RENDERER_RECREATE_R1_ENGINE_OK=1 engine_sha256=$engine_sha elapsed_seconds=$build_elapsed plan_steps=$plan_steps
'@
$compile = Expand-Template $compile $tokens
$encodedCompile = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $compile))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=1073741824',
    '--mount', "type=volume,src=$($volumes.source),dst=/source,readonly",
    '--mount', "type=volume,src=$($volumes.build),dst=/build",
    '--mount', "type=volume,src=$ccache,dst=/ccache,readonly",
    '--mount', "type=volume,src=$($volumes.artifacts),dst=/artifacts",
    '--mount', "type=volume,src=$($parentVolumes.artifacts),dst=/parent-artifacts,readonly",
    '--mount', "type=volume,src=$toolsVolume,dst=/project,readonly",
    '--mount', "type=volume,src=$toolchain,dst=/toolchain,readonly",
    '--mount', "type=volume,src=$deps,dst=/deps,readonly",
    '--mount', "type=volume,src=$profile,dst=/pgo-profile,readonly",
    $image, 'bash', '-lc',
    "printf %s $encodedCompile|base64 -d|bash"
) 'compile-qnx-media-renderer-recreate-r1-engine'

Write-Output (
    'E30_QNX_MEDIA_RENDERER_RECREATE_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts)"
)
