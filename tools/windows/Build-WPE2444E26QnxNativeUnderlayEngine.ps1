param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot 'tools\media\patch-wpe2444-qnx-native-underlay-e26-r1.sh'
$patchSha256 = '6cb4182e4e221a43d2a7a0b6be7178b90cc956a227a0cdbae9fb5720623761f5'
$compatPatchPath = Join-Path $AppRoot 'tools\media\patch-wpe2444-qnx-native-underlay-e26-supports-type-r1.sh'
$compatPatchSha256 = '331af78d6993adf864c06f5522f61ea050721e9a368c0ab187c5d30fc0d658f3'
$parentEngineSha256 = '3fc1b2cfcbbdb410c3f68f8644ecf9b4b490e7791067bb7689460f0f095f1844'
$scope = 'wpe2444-e26-qnx-native-underlay-r1'

$sourceHashes = [ordered]@{
    platform = '5eace7f08aa715396e701f6e4c5e579d12c09fc852767077902d1c837d1eb376'
    media_player = '4ff810ee0288afecf8301341781a052c330fc3b1879c3cb8d30c1e10e12e706c'
    download = '33885778ced3ea09a1f74f58b2a8fce21622ffc41fa875f4d1e2b1be00052cc8'
    cpp = 'cf7b864282aca5171eca1287a86c426250e83fc2398e08a7d5fef2849c4c562b'
    header = 'b463650e6d79c91848d531514f1335465cec607e157abc6bc20c20d3efea1086'
    texture_mapper = 'c36bd08de5974f3b5c440f88dd328b0ad3a24190bfeff70c829399f8cc7015c6'
}

$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e24-openmax-heartbeat-r9'
    build = 'bb10browser-2444-build-e24-openmax-heartbeat-r9'
    artifacts = 'bb10browser-2444-artifacts-e24-openmax-heartbeat-r9'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e26-qnx-native-underlay-r1'
    build = 'bb10browser-2444-build-e26-qnx-native-underlay-r1'
    artifacts = 'bb10browser-2444-artifacts-e26-qnx-native-underlay-r1'
}
$e9Source = 'bb10browser-2444-source-e9-qnx-native-media-log2-r1'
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
        throw "Unexpanded E26 template token: $($Matches[0])"
    }
    return $Text
}

function Invoke-Docker {
    param(
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$Operation
    )
    Write-Output "E26_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Operation failed"
    }
}

foreach ($requiredFile in @($docker, $patchPath, $compatPatchPath)) {
    if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Missing E26 engine input: $requiredFile"
    }
}
if ((Get-NormalizedSha256 $patchPath) -cne $patchSha256) {
    throw 'Unexpected normalized E26 patch hash'
}
if ((Get-NormalizedSha256 $compatPatchPath) -cne $compatPatchSha256) {
    throw 'Unexpected normalized E26 supportsType compatibility patch hash'
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) {
    throw 'Could not list Docker volumes'
}
$requiredVolumes = @(
    $e9Source,
    $ccache,
    $toolchain,
    $deps,
    $profile,
    $toolsVolume
) + @($parentVolumes.Values)
foreach ($requiredVolume in $requiredVolumes) {
    if ($requiredVolume -notin $names) {
        throw "Missing E26 parent volume: $requiredVolume"
    }
}

if (-not $Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E26 output volume: $candidate"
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
  'schema=wpe2444-e26-volume-clone-v1' \
  'role=@@ROLE@@' \
  'parent=@@PARENT@@' \
  'patch_sha256=@@PATCH_SHA@@' \
  'status=complete' > /to/.bb10-e26-r1-clone-complete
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
            throw "Missing E26 resume volume: $candidate"
        }
    }
}

$commonTokens = @{
    PATCH_SHA = $patchSha256
    COMPAT_PATCH_SHA = $compatPatchSha256
    PARENT_ENGINE_SHA = $parentEngineSha256
    PLATFORM_SHA = $sourceHashes.platform
    MEDIA_PLAYER_SHA = $sourceHashes.media_player
    DOWNLOAD_SHA = $sourceHashes.download
    CPP_SHA = $sourceHashes.cpp
    HEADER_SHA = $sourceHashes.header
    TEXTURE_MAPPER_SHA = $sourceHashes.texture_mapper
}

$applyPatch = @'
set -euo pipefail
patch=/tmp/e26.patch.sh
compat_patch=/tmp/e26.supports-type.patch.sh
platform=/source/Source/WebCore/PlatformWPE.cmake
media_player=/source/Source/WebCore/platform/graphics/MediaPlayer.cpp
download=/source/Source/WebCore/platform/graphics/holepunch/MediaDownloadQNX.c
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
texture_mapper=/source/Source/WebCore/platform/graphics/texmap/TextureMapper.cpp
test -s /source/.bb10-e24-openmax-heartbeat-r9-complete
test -s /source/.bb10-e26-r1-clone-complete
grep -Fxq role=source /source/.bb10-e26-r1-clone-complete
sed 's/\r$//' /inputs/tools/media/patch-wpe2444-qnx-native-underlay-e26-r1.sh > "$patch"
test "$(sha256sum "$patch" | awk '{print $1}')" = '@@PATCH_SHA@@'
if ! test -s /source/.bb10-e26-native-underlay-r1-complete; then
  bash "$patch" /source /e9-source
fi
sed 's/\r$//' /inputs/tools/media/patch-wpe2444-qnx-native-underlay-e26-supports-type-r1.sh > "$compat_patch"
test "$(sha256sum "$compat_patch" | awk '{print $1}')" = '@@COMPAT_PATCH_SHA@@'
bash "$compat_patch" /source
test "$(sha256sum "$platform" | awk '{print $1}')" = '@@PLATFORM_SHA@@'
test "$(sha256sum "$media_player" | awk '{print $1}')" = '@@MEDIA_PLAYER_SHA@@'
test "$(sha256sum "$download" | awk '{print $1}')" = '@@DOWNLOAD_SHA@@'
test "$(sha256sum "$cpp" | awk '{print $1}')" = '@@CPP_SHA@@'
test "$(sha256sum "$header" | awk '{print $1}')" = '@@HEADER_SHA@@'
test "$(sha256sum "$texture_mapper" | awk '{print $1}')" = '@@TEXTURE_MAPPER_SHA@@'
grep -Fxq status=pass /source/.bb10-e26-native-underlay-r1-complete
test -s /source/.bb10-e26-supports-type-compat-r1-complete
grep -Fxq status=pass /source/.bb10-e26-supports-type-compat-r1-complete
grep -Fq BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1 "$cpp"
grep -Fq BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1 "$download"
grep -Fq BB10_WPE2444_QNX_NATIVE_ENGINE_SELECTION_E26_R1 "$media_player"
grep -Fq BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1 "$texture_mapper"
sync
echo E26_NATIVE_UNDERLAY_SOURCE_OK=1
'@
$applyPatch = Expand-Template $applyPatch $commonTokens
$encodedApplyPatch = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $applyPatch))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=33554432',
    '--mount', "type=bind,src=$AppRoot,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    '--mount', "type=volume,src=$e9Source,dst=/e9-source,readonly",
    $image, 'bash', '-lc',
    "printf %s $encodedApplyPatch|base64 -d|bash"
) 'apply-native-underlay-r1-patch'

$compile = @'
set -Eeuo pipefail
step=setup
trap 'rc=$?; echo "E26_ENGINE_FAIL step=$step rc=$rc line=$LINENO" >&2; exit $rc' ERR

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
platform=/source/Source/WebCore/PlatformWPE.cmake
media_player=/source/Source/WebCore/platform/graphics/MediaPlayer.cpp
download=/source/Source/WebCore/platform/graphics/holepunch/MediaDownloadQNX.c
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
texture_mapper=/source/Source/WebCore/platform/graphics/texmap/TextureMapper.cpp
engine=$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=$parent_root/install/lib/libWPEWebKit-2.0.so.1.3.5

step=preflight
for role in source build artifacts; do
  test -s "/$role/.bb10-e26-r1-clone-complete"
  grep -Fxq "role=$role" "/$role/.bb10-e26-r1-clone-complete"
done
test -s /source/.bb10-e26-native-underlay-r1-complete
grep -Fxq status=pass /source/.bb10-e26-native-underlay-r1-complete
test -s "$build_root/build.ninja"
test -s "$contract"
test -s "$profile"
test "$(sha256sum "$parent_engine" | awk '{print $1}')" = '@@PARENT_ENGINE_SHA@@'
test "$(sha256sum "$platform" | awk '{print $1}')" = '@@PLATFORM_SHA@@'
test "$(sha256sum "$media_player" | awk '{print $1}')" = '@@MEDIA_PLAYER_SHA@@'
test "$(sha256sum "$download" | awk '{print $1}')" = '@@DOWNLOAD_SHA@@'
test "$(sha256sum "$cpp" | awk '{print $1}')" = '@@CPP_SHA@@'
test "$(sha256sum "$header" | awk '{print $1}')" = '@@HEADER_SHA@@'
test "$(sha256sum "$texture_mapper" | awk '{print $1}')" = '@@TEXTURE_MAPPER_SHA@@'

export BB10_WPE2444_PGO_STAGE=e3-use
export BB10_WPE2444_PGO_MODE=use
export BB10_WPE2444_PGO_PROFILE=$profile
export BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE=$contract
export BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256=$(sha256sum "$contract" | awk '{print $1}')

real_c=$(command -v clang-17)
real_cxx=$(command -v clang++-17)
shim=$(mktemp -d "$build_root/.bb10-e26-driver.XXXXXX")
cleanup() { rm -rf -- "$shim"; }
trap cleanup EXIT
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "$BB10_WPE2444_E26_REAL_CLANG_C" "$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "$shim/clang-17"
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "$BB10_WPE2444_E26_REAL_CLANG_CXX" "$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "$shim/clang++-17"
chmod 0555 "$shim/clang-17" "$shim/clang++-17"
export BB10_WPE2444_E26_REAL_CLANG_C=$real_c
export BB10_WPE2444_E26_REAL_CLANG_CXX=$real_cxx
export PATH=$shim:$PATH
export CCACHE_EXTRAFILES=/project/tools/clang17/qnx-clang17-driver.sh:$contract:$checks
hash -r

step=configure
cmake -S /source -B "$build_root" \
  -DUSE_EXTERNAL_HOLEPUNCH=ON \
  -DUSE_QNX_OPENMAX_VIDEO=ON \
  -DUSE_QNX_MEDIA=OFF \
  -DENABLE_VIDEO=ON \
  -DENABLE_WEB_AUDIO=ON \
  -DENABLE_MEDIA_SOURCE=ON \
  2>&1 | tee "$artifact_root/e26-configure.log"
grep -Eq '^USE_EXTERNAL_HOLEPUNCH:BOOL=ON$' "$build_root/CMakeCache.txt"
grep -Eq '^USE_QNX_OPENMAX_VIDEO:BOOL=ON$' "$build_root/CMakeCache.txt"
grep -Eq '^USE_QNX_MEDIA:BOOL=OFF$' "$build_root/CMakeCache.txt"

step=plan
ninja -C "$build_root" -n 2>&1 | tee "$artifact_root/e26-build-plan.txt"
plan_no_work=0
if grep -Fq 'ninja: no work to do.' "$artifact_root/e26-build-plan.txt"; then
  plan_no_work=1
else
  grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "$artifact_root/e26-build-plan.txt"
fi
plan_steps=$(grep -Ec '^\[[0-9]+/[0-9]+\]' "$artifact_root/e26-build-plan.txt" || true)

step=compile
build_started=$(date +%s)
ninja -C "$build_root" -j 8 2>&1 | tee "$artifact_root/e26-build.log"
build_elapsed=$(($(date +%s) - build_started))

step=install
cmake --install "$build_root" 2>&1 | tee -a "$artifact_root/e26-build.log"

step=identity
test -s "$engine"
file "$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
engine_sha=$(sha256sum "$engine" | awk '{print $1}')
test "$engine_sha" != '@@PARENT_ENGINE_SHA@@'
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1 "$engine"
grep -aFq BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1 "$engine"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1 "$engine"
# The engine-selection contract is a source comment next to the actual routing
# code, so optimization cannot preserve it as a binary string. Its exact source
# hash and marker are already verified before compilation.
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1 "$engine"
grep -aFq 'BB10_WPE2444_QNX_IMAGE_SUBSAMPLING_E8_R3|contract=v3' "$engine"
grep -aFq BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL "$engine"

step=abi
$abi-readelf -d "$parent_engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "$artifact_root/e26-parent-needed.txt"
$abi-readelf -d "$engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "$artifact_root/e26-candidate-needed.txt"
diff -u "$artifact_root/e26-parent-needed.txt" "$artifact_root/e26-candidate-needed.txt" > "$artifact_root/e26-needed-delta.txt" || true
grep -Fxq libmmrndclient.so.1 "$artifact_root/e26-candidate-needed.txt"
grep -Fxq libstrm.so.1 "$artifact_root/e26-candidate-needed.txt"
grep -Fxq libasound.so.2 "$artifact_root/e26-candidate-needed.txt"
grep -Fxq libsoup-3.0.so.0 "$artifact_root/e26-candidate-needed.txt"
! grep -Fxq libOpenMAXAL.so.1 "$artifact_root/e26-candidate-needed.txt"
! $abi-readelf -d "$engine" | grep -Fq '(TEXTREL)'
nm -D --defined-only "$parent_engine" | awk '{print $3}' | sort -u > "$artifact_root/e26-parent-defined.txt"
nm -D --defined-only "$engine" | awk '{print $3}' | sort -u > "$artifact_root/e26-candidate-defined.txt"
diff -u "$artifact_root/e26-parent-defined.txt" "$artifact_root/e26-candidate-defined.txt" > "$artifact_root/e26-defined-delta.txt" || true

step=settled
ninja -C "$build_root" -n > "$artifact_root/e26-post-build-plan.txt"
post_plan_steps=$(grep -Ec '^\[[0-9]+/[0-9]+\]' "$artifact_root/e26-post-build-plan.txt" || true)

step=manifest
{
  echo schema=wpe2444-e26-qnx-native-underlay-engine-r1
  echo stage=e26-qnx-native-underlay-r1
  echo parent=e24-openmax-heartbeat-r9
  echo parent_engine_sha256=@@PARENT_ENGINE_SHA@@
  echo engine_sha256=$engine_sha
  echo patch_sha256=@@PATCH_SHA@@
  echo supports_type_compat_patch_sha256=@@COMPAT_PATCH_SHA@@
  echo platform_sha256=@@PLATFORM_SHA@@
  echo media_player_sha256=@@MEDIA_PLAYER_SHA@@
  echo download_sha256=@@DOWNLOAD_SHA@@
  echo cpp_sha256=@@CPP_SHA@@
  echo header_sha256=@@HEADER_SHA@@
  echo texture_mapper_sha256=@@TEXTURE_MAPPER_SHA@@
  echo legacy_activation_option=USE_QNX_OPENMAX_VIDEO
  echo decoder=mm-renderer-hardware
  echo audio=mm-renderer-aac-plus-qnx-webaudio
  echo composition=screen-native-underlay-rgba-site
  echo engine_selection_contract=source-hash-and-marker-verified
  echo html_media_element=webcore-standard
  echo javascript_playback_bridge=off
  echo app_overlay=off
  echo media_source=compiled-on-runtime-setting-off
  echo codecs=h264-aac-mp3
  echo target_max_dimensions=720x720
  echo target_fps=30-60
  echo image_subsampling=e8-r3-retained
  echo pgo_stage=e3-use-retained
  echo build_parallelism=8
  echo resumed_settled_plan=$plan_no_work
  echo build_plan_steps=$plan_steps
  echo post_build_plan_steps=$post_plan_steps
  echo build_elapsed_seconds=$build_elapsed
  echo status=pass
} > "$artifact_root/E26_QNX_NATIVE_UNDERLAY_R1_ENGINE_MANIFEST.txt"
(cd "$artifact_root" && find install gstreamer-runtime -type f -print0 | sort -z | xargs -0 sha256sum > E26_QNX_NATIVE_UNDERLAY_R1_COMPLETE.sha256)
echo WPE2444_E26_QNX_NATIVE_UNDERLAY_R1_ENGINE_OK=1 engine_sha256=$engine_sha elapsed_seconds=$build_elapsed plan_steps=$plan_steps
'@
$compile = Expand-Template $compile $commonTokens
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
) 'compile-native-underlay-r1-engine'

Write-Output (
    'E26_NATIVE_UNDERLAY_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts)"
)
