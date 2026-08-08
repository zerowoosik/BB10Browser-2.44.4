param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot `
    'tools\media\patch-wpe2444-qnx-openmax-ready-e23-r3.sh'
$cppTemplatePath = Join-Path $AppRoot `
    'tools\media\e23\MediaPlayerPrivateHolePunch.cpp'
$headerTemplatePath = Join-Path $AppRoot `
    'tools\media\e23\MediaPlayerPrivateHolePunch.h'
$patchSha256 =
    'b251d07c475bfab62766a200589860c3c75634f1ab5e991f934c04b386fdbfe0'
$cppTemplateSha256 =
    '74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db'
$headerTemplateSha256 =
    '6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937'
$parentEngineSha256 =
    'e7f1baffe745cccdf9d8aecd3e1c96e259180e5b33741a27d0d5358ff645e173'
$marker = 'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23'
$downloadMarker = 'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23'
$routingMarker = 'BB10_WPE2444_QNX_OPENMAX_ROUTING_E23_R2'
$selectionMarker = 'BB10_WPE2444_QNX_OPENMAX_ENGINE_SELECTION_E23_R3'
$readyMarker = 'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3'
$scope = 'wpe2444-e23-openmax-ready-r3'
$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e23-openmax-routing-r2'
    build = 'bb10browser-2444-build-e23-openmax-routing-r2'
    artifacts = 'bb10browser-2444-artifacts-e23-openmax-routing-r2'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e23-openmax-ready-r3'
    build = 'bb10browser-2444-build-e23-openmax-ready-r3'
    artifacts = 'bb10browser-2444-artifacts-e23-openmax-ready-r3'
}
$ccache = 'bb10browser-2444-ccache-e17-qnx-llint-safe-r1'
$toolchain = 'bb10browser-2444-toolchain-r1'
$deps = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
$profile = 'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
$toolsVolume = 'bb10browser-2444-tools-e9-qnx-native-media-log2-r1'

foreach ($required in @(
    $docker,
    $patchPath,
    $cppTemplatePath,
    $headerTemplatePath
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing E23 engine input: $required"
    }
}
function Get-ByteSha256 {
    param([byte[]]$Bytes)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString(
            $hasher.ComputeHash($Bytes))).Replace('-', '').ToLowerInvariant()
    } finally {
        $hasher.Dispose()
    }
}

$actualPatchSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $patchPath).Hash.ToLowerInvariant()
if ($actualPatchSha256 -cne $patchSha256) {
    throw "Unexpected E23 patch hash: actual=$actualPatchSha256"
}
$cppTemplateText = [IO.File]::ReadAllText($cppTemplatePath)
$cppTemplateText = $cppTemplateText.Replace("`r`n", "`n")
$cppTemplateText = $cppTemplateText.Replace("`r", "`n")
$headerTemplateText = [IO.File]::ReadAllText($headerTemplatePath)
$headerTemplateText = $headerTemplateText.Replace("`r`n", "`n")
$headerTemplateText = $headerTemplateText.Replace("`r", "`n")
[byte[]]$cppTemplateBytes = [Text.Encoding]::UTF8.GetBytes($cppTemplateText)
[byte[]]$headerTemplateBytes =
    [Text.Encoding]::UTF8.GetBytes($headerTemplateText)
if ((Get-ByteSha256 $cppTemplateBytes) -cne $cppTemplateSha256) {
    throw 'Unexpected normalized E23 C++ template hash'
}
if ((Get-ByteSha256 $headerTemplateBytes) -cne $headerTemplateSha256) {
    throw 'Unexpected normalized E23 header template hash'
}

function Invoke-Docker {
    param([string[]]$Arguments, [string]$Operation)
    Write-Output "E23_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Operation failed" }
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) { throw 'Could not list Docker volumes' }
foreach ($required in @($ccache, $toolchain, $deps, $profile, $toolsVolume) +
        $parentVolumes.Values) {
    if ($required -notin $names) {
        throw "Missing E23 parent volume: $required"
    }
}

if (-not $Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E23 output volume: $candidate"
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
        $clone = @"
set -euo pipefail
test -n "`$(find /from -mindepth 1 -print -quit)"
test -z "`$(find /to -mindepth 1 -print -quit)"
cp -a /from/. /to/
sync
printf '%s\n' \
  'schema=wpe2444-e23-r3-volume-clone-v1' \
  'role=$role' \
  'parent=$parent' \
  'patch_sha256=$patchSha256' \
  'status=complete' > /to/.bb10-e23-r3-clone-complete
sync
"@
        $encodedClone = [Convert]::ToBase64String(
            [Text.Encoding]::UTF8.GetBytes($clone.Replace("`r`n", "`n")))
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
            throw "Missing E23 resume volume: $candidate"
        }
    }
}

$applyPatch = @"
set -euo pipefail
patch=/tmp/e23.patch.sh
cpp_template=/tmp/MediaPlayerPrivateHolePunch.cpp
header_template=/tmp/MediaPlayerPrivateHolePunch.h
input_root=/inputs
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
media_player=/source/Source/WebCore/platform/graphics/MediaPlayer.cpp
download=/source/Source/WebCore/platform/graphics/holepunch/MediaDownloadQNX.c
test -s /source/.bb10-e23-openmax-routing-r2-complete
test -s /source/.bb10-e23-r3-clone-complete
grep -Fxq role=source /source/.bb10-e23-r3-clone-complete
cp "`$input_root/tools/media/patch-wpe2444-qnx-openmax-ready-e23-r3.sh" "`$patch"
sed 's/\r`$//' "`$input_root/tools/media/e23/MediaPlayerPrivateHolePunch.cpp" > "`$cpp_template"
sed 's/\r`$//' "`$input_root/tools/media/e23/MediaPlayerPrivateHolePunch.h" > "`$header_template"
test "`$(sha256sum "`$patch" | awk '{print `$1}')" = '$patchSha256'
test "`$(sha256sum "`$cpp_template" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header_template" | awk '{print `$1}')" = '$headerTemplateSha256'
bash "`$patch" /source "`$cpp_template" "`$header_template"
test "`$(grep -Fc '$marker' "`$cpp")" = 1
test "`$(grep -Fc '$routingMarker' "`$cpp")" = 1
test "`$(grep -Fc '$readyMarker' "`$cpp")" = 1
test "`$(grep -Fc '$downloadMarker' "`$download")" = 1
test "`$(grep -Fc '$selectionMarker' "`$media_player")" = 2
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
printf '%s\n' \
  'schema=wpe2444-e23-openmax-ready-source-v3' \
  'parent=e23-openmax-routing-r2' \
  'patch_sha256=$patchSha256' \
  'cpp_sha256=$cppTemplateSha256' \
  'header_sha256=$headerTemplateSha256' \
  'decoder=openmaxal-h264' \
  'audio=openmaxal-aac-output-mix' \
  'render=screen-eglimage-texturemapper' \
  'clock=openmax-position-pts-us' \
  'target_max=720x720' \
  'target_fps=60' \
  'direct_mp4_selection=empty-deferred-attempts-cleared' \
  'preload=auto-start' \
  'prepare_to_play=download-start' \
  'status=pass' > /source/.bb10-e23-openmax-ready-r3-complete
sync
echo E23_R3_SOURCE_PATCH_OK=1 cpp_sha256=$cppTemplateSha256
"@
$encodedApplyPatch = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($applyPatch.Replace("`r`n", "`n")))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=33554432',
    '--mount', "type=bind,src=$AppRoot,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    $image, 'bash', '-lc',
    "printf %s $encodedApplyPatch|base64 -d|bash"
) 'apply-openmax-ready-r3-patch'

$compile = @"
set -Eeuo pipefail
step=setup
trap 'rc=`$?; echo "E23_ENGINE_FAIL step=`$step rc=`$rc line=`$LINENO" >&2; exit `$rc' ERR

toolchain_root=/toolchain/qnx800
abi=arm-blackberry-qnx8eabi
export BB10_QNX_ROOT=`$toolchain_root
export QNX_HOST=`$toolchain_root/x86_64-linux
export QNX_TARGET=`$toolchain_root/`$abi
export QNX_PREBUILT=`$QNX_HOST/`$abi
export QNX_PREBUILT_GCCLIB=`$QNX_PREBUILT/lib64/gcc/`$abi/9.3.0
export QNX_INC=`$toolchain_root/include
export PATH=`$toolchain_root/bin:`$PATH
export LD_LIBRARY_PATH=`$QNX_PREBUILT/lib64
export BB10_QNX_PREFIX_INCLUDE=/deps/prefix/include
export PKG_CONFIG_PATH=
export PKG_CONFIG_SYSROOT_DIR=
export PKG_CONFIG_LIBDIR=/deps/prefix/lib/pkgconfig:/deps/prefix/share/pkgconfig
export CCACHE_DIR=/ccache
export CCACHE_BASEDIR=/source
export CCACHE_COMPILERCHECK=content
export CCACHE_READONLY=1
export CCACHE_TEMPDIR=/tmp/ccache
mkdir -p "`$CCACHE_TEMPDIR"

build_root=/build/bootstrap
artifact_root=/artifacts/bootstrap
parent_root=/parent-artifacts/bootstrap
profile=/pgo-profile/wpe2444-e2-merged.profdata
contract=`$build_root/.bb10-pgo-ccache-contract
checks=/source/Source/cmake/GStreamerChecks.cmake
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
download=/source/Source/WebCore/platform/graphics/holepunch/MediaDownloadQNX.c
engine=`$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=`$parent_root/install/lib/libWPEWebKit-2.0.so.1.3.5

step=preflight
for role in source build artifacts; do
  test -s "/`$role/.bb10-e23-r3-clone-complete"
  grep -Fxq "role=`$role" "/`$role/.bb10-e23-r3-clone-complete"
done
test -s /source/.bb10-e23-openmax-ready-r3-complete
grep -Fxq status=pass /source/.bb10-e23-openmax-ready-r3-complete
test -s "`$build_root/build.ninja"
test -s "`$contract"
test -s "`$profile"
test "`$(sha256sum "`$parent_engine" | awk '{print `$1}')" = '$parentEngineSha256'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
grep -Fq '$marker' "`$cpp"
grep -Fq '$routingMarker' "`$cpp"
grep -Fq '$readyMarker' "`$cpp"
grep -Fq '$selectionMarker' /source/Source/WebCore/platform/graphics/MediaPlayer.cpp
grep -Fq '$downloadMarker' "`$download"

export BB10_WPE2444_PGO_STAGE=e3-use
export BB10_WPE2444_PGO_MODE=use
export BB10_WPE2444_PGO_PROFILE=`$profile
export BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE=`$contract
export BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256=`$(sha256sum "`$contract" | awk '{print `$1}')

real_c=`$(command -v clang-17)
real_cxx=`$(command -v clang++-17)
shim=`$(mktemp -d "`$build_root/.bb10-e23-driver.XXXXXX")
cleanup() { rm -rf -- "`$shim"; }
trap cleanup EXIT
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "`${BB10_WPE2444_E23_REAL_CLANG_C:?}" "`$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "`$shim/clang-17"
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "`${BB10_WPE2444_E23_REAL_CLANG_CXX:?}" "`$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "`$shim/clang++-17"
chmod 0555 "`$shim/clang-17" "`$shim/clang++-17"
export BB10_WPE2444_E23_REAL_CLANG_C=`$real_c
export BB10_WPE2444_E23_REAL_CLANG_CXX=`$real_cxx
export PATH=`$shim:`$PATH
export CCACHE_EXTRAFILES=/project/tools/clang17/qnx-clang17-driver.sh:`$contract:`$checks
hash -r

step=configure
cmake -S /source -B "`$build_root" \
  -DUSE_EXTERNAL_HOLEPUNCH=ON \
  -DUSE_QNX_OPENMAX_VIDEO=ON \
  -DUSE_QNX_MEDIA=OFF \
  -DENABLE_VIDEO=ON \
  -DENABLE_WEB_AUDIO=ON \
  -DENABLE_MEDIA_SOURCE=ON \
  2>&1 | tee "`$artifact_root/e23-configure.log"
grep -Eq '^USE_EXTERNAL_HOLEPUNCH:BOOL=ON`$' "`$build_root/CMakeCache.txt"
grep -Eq '^USE_QNX_OPENMAX_VIDEO:BOOL=ON`$' "`$build_root/CMakeCache.txt"
grep -Eq '^USE_QNX_MEDIA:BOOL=OFF`$' "`$build_root/CMakeCache.txt"

step=plan
ninja -C "`$build_root" -n 2>&1 | tee "`$artifact_root/e23-build-plan.txt"
grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "`$artifact_root/e23-build-plan.txt"
plan_steps=`$(grep -Ec '^\[[0-9]+/[0-9]+\]' "`$artifact_root/e23-build-plan.txt" || true)

step=compile
build_started=`$(date +%s)
ninja -C "`$build_root" -j 8 2>&1 | tee "`$artifact_root/e23-build.log"
build_elapsed=`$((`$(date +%s) - build_started))

step=install
cmake --install "`$build_root" 2>&1 | tee -a "`$artifact_root/e23-build.log"

step=identity
test -s "`$engine"
file "`$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
engine_sha=`$(sha256sum "`$engine" | awk '{print `$1}')
test "`$engine_sha" != '$parentEngineSha256'
grep -aFq '$marker' "`$engine"
grep -aFq '$routingMarker' "`$engine"
grep -aFq '$readyMarker' "`$engine"
grep -aFq '$downloadMarker' "`$engine"
grep -aFq 'BB10_QNX_OPENMAX_E23_R3 stage=play status=begin' "`$engine"
grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21' "`$engine"
grep -aFq 'stage=playback-summary decoded=%llu presented=%llu' "`$engine"
grep -aFq webkitglvideosink "`$engine"

step=abi
`$abi-readelf -d "`$parent_engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "`$artifact_root/e23-parent-needed.txt"
`$abi-readelf -d "`$engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "`$artifact_root/e23-candidate-needed.txt"
diff -u "`$artifact_root/e23-parent-needed.txt" "`$artifact_root/e23-candidate-needed.txt" > "`$artifact_root/e23-needed-delta.txt" || true
grep -Fxq libOpenMAXAL.so.1 "`$artifact_root/e23-candidate-needed.txt"
grep -Fxq libscreen.so.1 "`$artifact_root/e23-candidate-needed.txt"
grep -Fxq libEGL.so.1 "`$artifact_root/e23-candidate-needed.txt"
grep -Fxq libGLESv2.so.1 "`$artifact_root/e23-candidate-needed.txt"
nm -D --defined-only "`$parent_engine" | awk '{print `$3}' | sort -u > "`$artifact_root/e23-parent-defined.txt"
nm -D --defined-only "`$engine" | awk '{print `$3}' | sort -u > "`$artifact_root/e23-candidate-defined.txt"
diff -u "`$artifact_root/e23-parent-defined.txt" "`$artifact_root/e23-candidate-defined.txt" > "`$artifact_root/e23-defined-delta.txt" || true
! `$abi-readelf -d "`$engine" | grep -Fq '(TEXTREL)'

step=settled
ninja -C "`$build_root" -n > "`$artifact_root/e23-post-build-plan.txt"
post_plan_steps=`$(grep -Ec '^\[[0-9]+/[0-9]+\]' "`$artifact_root/e23-post-build-plan.txt" || true)

step=manifest
{
  echo schema=wpe2444-e23-openmax-ready-engine-v3
  echo stage=e23-openmax-ready-r3
  echo parent=e23-openmax-routing-r2
  echo parent_engine_sha256=$parentEngineSha256
  echo engine_sha256=`$engine_sha
  echo patch_sha256=$patchSha256
  echo cpp_sha256=$cppTemplateSha256
  echo header_sha256=$headerTemplateSha256
  echo decoder=openmaxal-h264
  echo audio=openmaxal-aac-output-mix
  echo render=screen-nv12-eglimage-external-oes-texturemapper
  echo clock=openmax-position-pts-microseconds
  echo target_max_dimensions=720x720
  echo target_fps=60
  echo external_holepunch=on-backend-registration-only
  echo external_screen_overlay=off
  echo javascript_playback_bridge=off
  echo standard_repaint_notification=on
  echo standard_frame_metrics=decoded-plus-dropped
  echo standard_fullscreen=on
  echo metadata_dimensions=first-decoded-frame
  echo direct_mp4_selection=empty-deferred-attempts-cleared
  echo type_less_video_src=on
  echo preload_auto=download-before-play
  echo prepare_to_play=download-start
  echo ready_state=session-created
  echo gstreamer_fallback=non-mp4-mse-stream
  echo gstreamer=on
  echo media_source=on
  echo web_audio=on
  echo pgo_stage=e3-use
  echo build_parallelism=8
  echo build_plan_steps=`$plan_steps
  echo post_build_plan_steps=`$post_plan_steps
  echo build_elapsed_seconds=`$build_elapsed
  echo status=pass
} > "`$artifact_root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
(cd "`$artifact_root" && find install gstreamer-runtime -type f -print0 | sort -z | xargs -0 sha256sum > E23_OPENMAX_READY_R3_COMPLETE.sha256)
echo WPE2444_E23_OPENMAX_READY_R3_ENGINE_OK=1 engine_sha256=`$engine_sha elapsed_seconds=`$build_elapsed plan_steps=`$plan_steps
"@
$encodedCompile = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($compile.Replace("`r`n", "`n")))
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
) 'compile-openmax-ready-r3-engine'

Write-Output (
    'E23_R3_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts)")
