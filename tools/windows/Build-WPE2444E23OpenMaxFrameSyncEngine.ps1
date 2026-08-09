param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot `
    'tools\media\patch-wpe2444-qnx-openmax-frame-sync-e23-r5.sh'
$cppTemplatePath = Join-Path $AppRoot `
    'tools\media\e23\MediaPlayerPrivateHolePunch.cpp'
$headerTemplatePath = Join-Path $AppRoot `
    'tools\media\e23\MediaPlayerPrivateHolePunch.h'
$patchSha256 =
    '595787e5ab4db62f99f4cdeabadec2ebb91e914674acbb035752f1acc72a115f'
$cppTemplateSha256 =
    '831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d'
$headerTemplateSha256 =
    '19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303'
$parentCppSha256 =
    '74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db'
$parentHeaderSha256 =
    '6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937'
$parentMediaPlayerSha256 =
    'e3eb1b619f1cbe39644f4e721eae87ac313a0c94973dff383a1b158f9206c462'
$parentEngineSha256 =
    'c6f5e1365a319778a6967a5bc5e3d7b2a74573a4fd57be5c775b3c43946987fb'
$r4ManifestSha256 =
    '8ecfb30f9117be3ef5f978293daedd8f9e19a438c95974bb58b5202e10ba2557'
$r4CompleteSha256 =
    '1977f4b29fee22646bed3f9a93283489d8f66d65abc8fc2ff722ea6b3f2761b6'
$r4Marker = 'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4'
$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5'
$scope = 'wpe2444-e23-openmax-frame-sync-r5'
$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e23-openmax-untyped-r4'
    build = 'bb10browser-2444-build-e23-openmax-untyped-r4'
    artifacts = 'bb10browser-2444-artifacts-e23-openmax-untyped-r4'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e23-openmax-frame-sync-r5'
    build = 'bb10browser-2444-build-e23-openmax-frame-sync-r5'
    artifacts = 'bb10browser-2444-artifacts-e23-openmax-frame-sync-r5'
}
$ccache = 'bb10browser-2444-ccache-e17-qnx-llint-safe-r1'
$toolchain = 'bb10browser-2444-toolchain-r1'
$deps = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
$profile = 'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
$toolsVolume = 'bb10browser-2444-tools-e9-qnx-native-media-log2-r1'

foreach ($required in @($docker, $patchPath, $cppTemplatePath,
        $headerTemplatePath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing E23 R5 engine input: $required"
    }
}

function Get-NormalizedSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    $text = [IO.File]::ReadAllText($Path)
    $text = $text.Replace("`r`n", "`n").Replace("`r", "`n")
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($text)
        return ([BitConverter]::ToString(
            $hasher.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    }
    finally { $hasher.Dispose() }
}

foreach ($contract in @(
    [pscustomobject]@{ Path = $patchPath; Sha = $patchSha256 },
    [pscustomobject]@{ Path = $cppTemplatePath; Sha = $cppTemplateSha256 },
    [pscustomobject]@{ Path = $headerTemplatePath; Sha = $headerTemplateSha256 }
)) {
    $actual = Get-NormalizedSha256 $contract.Path
    if ($actual -cne $contract.Sha) {
        throw "Unexpected normalized E23 R5 input hash: $actual"
    }
}

function Invoke-Docker {
    param([string[]]$Arguments, [string]$Operation)
    Write-Output "E23_R5_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Operation failed" }
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) { throw 'Could not list Docker volumes' }
foreach ($required in @($ccache, $toolchain, $deps, $profile, $toolsVolume) +
        $parentVolumes.Values) {
    if ($required -notin $names) {
        throw "Missing E23 R5 parent volume: $required"
    }
}

if (-not $Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E23 R5 output volume: $candidate"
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
        ) "create-r5-$role-volume"
        $clone = @"
set -euo pipefail
test -n "`$(find /from -mindepth 1 -print -quit)"
test -z "`$(find /to -mindepth 1 -print -quit)"
cp -a /from/. /to/
sync
printf '%s\n' \
  'schema=wpe2444-e23-r5-volume-clone-v1' \
  'role=$role' \
  'parent=$parent' \
  'patch_sha256=$patchSha256' \
  'status=complete' > /to/.bb10-e23-r5-clone-complete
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
        ) "clone-r5-$role-volume"
    }
}
else {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -notin $names) {
            throw "Missing E23 R5 resume volume: $candidate"
        }
    }
}

$applyPatch = @"
set -euo pipefail
patch=/tmp/e23-r5.patch.sh
cpp_template=/tmp/MediaPlayerPrivateHolePunch.cpp
header_template=/tmp/MediaPlayerPrivateHolePunch.h
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
media_player=/source/Source/WebCore/platform/graphics/MediaPlayer.cpp
test -s /source/.bb10-e23-openmax-untyped-r4-complete
test -s /source/.bb10-e23-r5-clone-complete
grep -Fxq role=source /source/.bb10-e23-r5-clone-complete
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$parentCppSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$parentHeaderSha256'
test "`$(sha256sum "`$media_player" | awk '{print `$1}')" = '$parentMediaPlayerSha256'
test "`$(sha256sum /artifacts/bootstrap/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt | awk '{print `$1}')" = '$r4ManifestSha256'
test "`$(sha256sum /artifacts/bootstrap/E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256 | awk '{print `$1}')" = '$r4CompleteSha256'
sed 's/\r`$//' /inputs/tools/media/patch-wpe2444-qnx-openmax-frame-sync-e23-r5.sh > "`$patch"
sed 's/\r`$//' /inputs/tools/media/e23/MediaPlayerPrivateHolePunch.cpp > "`$cpp_template"
sed 's/\r`$//' /inputs/tools/media/e23/MediaPlayerPrivateHolePunch.h > "`$header_template"
test "`$(sha256sum "`$patch" | awk '{print `$1}')" = '$patchSha256'
test "`$(sha256sum "`$cpp_template" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header_template" | awk '{print `$1}')" = '$headerTemplateSha256'
bash "`$patch" /source "`$cpp_template" "`$header_template"
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
test "`$(grep -Fc '$r5Marker' "`$cpp")" = 1
printf '%s\n' \
  'schema=wpe2444-e23-openmax-frame-sync-source-v5' \
  'parent=e23-openmax-untyped-r4' \
  'parent_cpp_sha256=$parentCppSha256' \
  'cpp_sha256=$cppTemplateSha256' \
  'parent_header_sha256=$parentHeaderSha256' \
  'header_sha256=$headerTemplateSha256' \
  'patch_sha256=$patchSha256' \
  'frame_sync_modes=finish,flush,none' \
  'default_frame_sync=finish' \
  'player_repaint_modes=on,off' \
  'default_player_repaint=on' \
  'status=pass' > /source/.bb10-e23-openmax-frame-sync-r5-complete
sync
echo E23_R5_SOURCE_PATCH_OK=1 cpp_sha256=$cppTemplateSha256 header_sha256=$headerTemplateSha256
"@
$encodedApplyPatch = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($applyPatch.Replace("`r`n", "`n")))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=33554432',
    '--mount', "type=bind,src=$AppRoot,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    '--mount', "type=volume,src=$($parentVolumes.artifacts),dst=/artifacts,readonly",
    $image, 'bash', '-lc',
    "printf %s $encodedApplyPatch|base64 -d|bash"
) 'apply-openmax-frame-sync-r5-patch'

$compile = @"
set -Eeuo pipefail
step=setup
trap 'rc=`$?; echo "E23_R5_ENGINE_FAIL step=`$step rc=`$rc line=`$LINENO" >&2; exit `$rc' ERR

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
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
engine=`$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=`$parent_root/install/lib/libWPEWebKit-2.0.so.1.3.5

step=preflight
for role in source build artifacts; do
  test -s "/`$role/.bb10-e23-r5-clone-complete"
  grep -Fxq "role=`$role" "/`$role/.bb10-e23-r5-clone-complete"
done
test -s /source/.bb10-e23-openmax-frame-sync-r5-complete
grep -Fxq status=pass /source/.bb10-e23-openmax-frame-sync-r5-complete
test -s "`$build_root/build.ninja"
test -s "`$contract"
test -s "`$profile"
test "`$(sha256sum "`$parent_engine" | awk '{print `$1}')" = '$parentEngineSha256'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
grep -Fq '$r5Marker' "`$cpp"

export BB10_WPE2444_PGO_STAGE=e3-use
export BB10_WPE2444_PGO_MODE=use
export BB10_WPE2444_PGO_PROFILE=`$profile
export BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE=`$contract
export BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256=`$(sha256sum "`$contract" | awk '{print `$1}')

real_c=`$(command -v clang-17)
real_cxx=`$(command -v clang++-17)
shim=`$(mktemp -d "`$build_root/.bb10-e23-r5-driver.XXXXXX")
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
  2>&1 | tee "`$artifact_root/e23-r5-configure.log"
grep -Eq '^USE_EXTERNAL_HOLEPUNCH:BOOL=ON`$' "`$build_root/CMakeCache.txt"
grep -Eq '^USE_QNX_OPENMAX_VIDEO:BOOL=ON`$' "`$build_root/CMakeCache.txt"
grep -Eq '^USE_QNX_MEDIA:BOOL=OFF`$' "`$build_root/CMakeCache.txt"

step=plan
ninja -C "`$build_root" -n 2>&1 | tee "`$artifact_root/e23-r5-build-plan.txt"
grep -Fq 'MediaPlayerPrivateHolePunch.cpp' "`$artifact_root/e23-r5-build-plan.txt"
grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "`$artifact_root/e23-r5-build-plan.txt"
plan_steps=`$(grep -Ec '^\[[0-9]+/[0-9]+\]' "`$artifact_root/e23-r5-build-plan.txt" || true)

step=compile
build_started=`$(date +%s)
ninja -C "`$build_root" -j 8 2>&1 | tee "`$artifact_root/e23-r5-build.log"
build_elapsed=`$((`$(date +%s) - build_started))

step=install
cmake --install "`$build_root" 2>&1 | tee -a "`$artifact_root/e23-r5-build.log"

step=identity
test -s "`$engine"
file "`$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
engine_sha=`$(sha256sum "`$engine" | awk '{print `$1}')
build_engine_sha=`$(sha256sum "`$build_root/lib/libWPEWebKit-2.0.so.1.3.5" | awk '{print `$1}')
test "`$engine_sha" != '$parentEngineSha256'
grep -aFq '$r4Marker' "`$engine"
grep -aFq '$r5Marker' "`$engine"
grep -aFq 'BB10_WPE_E23_FRAME_SYNC' "`$engine"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "`$engine"

step=abi
`$abi-readelf -d "`$parent_engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "`$artifact_root/e23-r5-parent-needed.txt"
`$abi-readelf -d "`$engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "`$artifact_root/e23-r5-candidate-needed.txt"
diff -u "`$artifact_root/e23-r5-parent-needed.txt" "`$artifact_root/e23-r5-candidate-needed.txt" > "`$artifact_root/e23-r5-needed-delta.txt" || true
test ! -s "`$artifact_root/e23-r5-needed-delta.txt"
nm -D --defined-only "`$parent_engine" | awk '{print `$3}' | sort -u > "`$artifact_root/e23-r5-parent-defined.txt"
nm -D --defined-only "`$engine" | awk '{print `$3}' | sort -u > "`$artifact_root/e23-r5-candidate-defined.txt"
diff -u "`$artifact_root/e23-r5-parent-defined.txt" "`$artifact_root/e23-r5-candidate-defined.txt" > "`$artifact_root/e23-r5-defined-delta.txt" || true
test ! -s "`$artifact_root/e23-r5-defined-delta.txt"
! `$abi-readelf -d "`$engine" | grep -Fq '(TEXTREL)'

step=settled
ninja -C "`$build_root" -n > "`$artifact_root/e23-r5-post-build-plan.txt"
post_plan_steps=`$(grep -Ec '^\[[0-9]+/[0-9]+\]' "`$artifact_root/e23-r5-post-build-plan.txt" || true)

step=manifest
{
  echo schema=wpe2444-e23-openmax-frame-sync-engine-v5
  echo stage=e23-openmax-frame-sync-r5
  echo parent=e23-openmax-untyped-r4
  echo parent_engine_sha256=$parentEngineSha256
  echo engine_sha256=`$engine_sha
  echo build_engine_sha256=`$build_engine_sha
  echo patch_sha256=$patchSha256
  echo parent_cpp_sha256=$parentCppSha256
  echo cpp_sha256=$cppTemplateSha256
  echo parent_header_sha256=$parentHeaderSha256
  echo header_sha256=$headerTemplateSha256
  echo decoder=openmaxal-h264
  echo audio=openmaxal-aac-output-mix
  echo render=screen-nv12-eglimage-external-oes-texturemapper
  echo target_max_dimensions=720x720
  echo target_fps=60
  echo frame_sync_modes=finish,flush,none
  echo default_frame_sync=finish
  echo player_repaint_modes=on,off
  echo default_player_repaint=on
  echo metrics=decoded,scheduled,uploaded,late_dropped,coalesced
  echo typed_mp4=openmax
  echo type_less_mp4=openmax-url-aware
  echo non_mp4_fallback=gstreamer
  echo media_source=on
  echo web_audio=on
  echo pgo_stage=e3-use
  echo build_parallelism=8
  echo build_plan_steps=`$plan_steps
  echo post_build_plan_steps=`$post_plan_steps
  echo build_elapsed_seconds=`$build_elapsed
  echo status=pass
} > "`$artifact_root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
(cd "`$artifact_root" && find install gstreamer-runtime -type f -print0 | sort -z | xargs -0 sha256sum > E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256)
echo WPE2444_E23_OPENMAX_FRAME_SYNC_R5_ENGINE_OK=1 engine_sha256=`$engine_sha build_engine_sha256=`$build_engine_sha elapsed_seconds=`$build_elapsed plan_steps=`$plan_steps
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
) 'compile-openmax-frame-sync-r5-engine'

Write-Output (
    'E23_R5_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts)")
