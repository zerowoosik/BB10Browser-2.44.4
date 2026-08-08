param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$Resume
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot `
    'tools\media\patch-wpe2444-qnx-gstreamer-compositor-lifetime-e21.sh'
$patchSha256 = '4a8b030b33c2873d6c325c8740e05d6af0729ccff72be3a1cc08b7f53f2305b1'
$parentSourceSha256 =
    'beea98725c6db950fe1130ed472f2b87c0fed92f5bef114667601740c06fa171'
$parentEngineSha256 =
    '0d94ce66b83e27dad31c6787559db2be6f87732da981c48f667b9ead7bbf4732'
$marker = 'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21'
$scope = 'wpe2444-e21-gstreamer-compositor-lifetime-r2'
$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e17-qnx-llint-safe-r1'
    build = 'bb10browser-2444-build-e17-qnx-llint-safe-r1'
    artifacts = 'bb10browser-2444-artifacts-e17-qnx-llint-safe-r1'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e21-media-lifetime-r2'
    build = 'bb10browser-2444-build-e21-media-lifetime-r2'
    artifacts = 'bb10browser-2444-artifacts-e21-media-lifetime-r2'
}
$ccache = 'bb10browser-2444-ccache-e17-qnx-llint-safe-r1'
$toolchain = 'bb10browser-2444-toolchain-r1'
$deps = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
$profile = 'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
$toolsVolume = 'bb10browser-2444-tools-e9-qnx-native-media-log2-r1'

foreach ($required in @($docker, $patchPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing E21 engine input: $required"
    }
}
$actualPatchSha256 =
    (Get-FileHash -Algorithm SHA256 -LiteralPath $patchPath).Hash.ToLowerInvariant()
if ($actualPatchSha256 -cne $patchSha256) {
    throw "Unexpected E21 patch hash: $actualPatchSha256"
}

function Invoke-Docker {
    param([string[]]$Arguments, [string]$Operation)
    Write-Output "E21_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Operation failed" }
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) { throw 'Could not list Docker volumes' }
foreach ($required in @($ccache, $toolchain, $deps, $profile, $toolsVolume) +
        $parentVolumes.Values) {
    if ($required -notin $names) {
        throw "Missing E21 parent volume: $required"
    }
}

if (-not $Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E21 output volume: $candidate"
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
  'schema=wpe2444-e21-volume-clone-v1' \
  'role=$role' \
  'parent=$parent' \
  'patch_sha256=$patchSha256' \
  'status=complete' > /to/.bb10-e21-clone-complete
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
            throw "Missing E21 resume volume: $candidate"
        }
    }
}

$patchBytes = [IO.File]::ReadAllBytes($patchPath)
$encodedPatch = [Convert]::ToBase64String($patchBytes)
$applyPatch = @"
set -euo pipefail
patch=/tmp/e21-media-lifetime.patch.sh
cpp=/source/Source/WebCore/platform/graphics/gstreamer/MediaPlayerPrivateGStreamer.cpp
test -s /source/.bb10-e17-qnx-llint-safe-complete
test -s /source/.bb10-e21-clone-complete
grep -Fxq role=source /source/.bb10-e21-clone-complete
before=`$(sha256sum "`$cpp" | awk '{print `$1}')
if ! grep -Fq '$marker' "`$cpp"; then
  test "`$before" = '$parentSourceSha256'
fi
printf %s '$encodedPatch' | base64 -d > "`$patch"
test "`$(sha256sum "`$patch" | awk '{print `$1}')" = '$patchSha256'
bash "`$patch" /source
after=`$(sha256sum "`$cpp" | awk '{print `$1}')
test "`$after" != '$parentSourceSha256'
test "`$(grep -Fc '$marker' "`$cpp")" = 5
test "`$(grep -Fc 'scheduleUpdateOnCompositorThread([this]' "`$cpp")" = 1
printf '%s\n' \
  'schema=wpe2444-e21-media-lifetime-source-v1' \
  'parent=e17-qnx-llint-safe-r1' \
  'parent_source_sha256=$parentSourceSha256' \
  "source_sha256=`$after" \
  'patch_sha256=$patchSha256' \
  'weak_compositor_callbacks=2' \
  'streaming_shutdown_guard=on' \
  'status=pass' > /source/.bb10-e21-media-lifetime-complete
sync
echo E21_SOURCE_PATCH_OK=1 source_sha256=`$after
"@
$encodedApplyPatch = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($applyPatch.Replace("`r`n", "`n")))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=16777216',
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    $image, 'bash', '-lc',
    "printf %s $encodedApplyPatch|base64 -d|bash"
) 'apply-media-lifetime-patch'

$compile = @"
set -Eeuo pipefail
step=setup
trap 'rc=`$?; echo "E21_ENGINE_FAIL step=`$step rc=`$rc line=`$LINENO" >&2; exit `$rc' ERR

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
cpp=/source/Source/WebCore/platform/graphics/gstreamer/MediaPlayerPrivateGStreamer.cpp
engine=`$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=`$parent_root/install/lib/libWPEWebKit-2.0.so.1.3.5

step=preflight
for role in source build artifacts; do
  test -s "/`$role/.bb10-e21-clone-complete"
  grep -Fxq "role=`$role" "/`$role/.bb10-e21-clone-complete"
done
test -s /source/.bb10-e21-media-lifetime-complete
grep -Fxq status=pass /source/.bb10-e21-media-lifetime-complete
test -s "`$build_root/build.ninja"
test -s "`$contract"
test -s "`$profile"
test "`$(sha256sum "`$parent_engine" | awk '{print `$1}')" = '$parentEngineSha256'
grep -Fq '$marker' "`$cpp"

export BB10_WPE2444_PGO_STAGE=e3-use
export BB10_WPE2444_PGO_MODE=use
export BB10_WPE2444_PGO_PROFILE=`$profile
export BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE=`$contract
export BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256=`$(sha256sum "`$contract" | awk '{print `$1}')

real_c=`$(command -v clang-17)
real_cxx=`$(command -v clang++-17)
shim=`$(mktemp -d "`$build_root/.bb10-e21-driver.XXXXXX")
cleanup() { rm -rf -- "`$shim"; }
trap cleanup EXIT
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "`${BB10_WPE2444_E21_REAL_CLANG_C:?}" "`$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "`$shim/clang-17"
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' \
  'exec "`${BB10_WPE2444_E21_REAL_CLANG_CXX:?}" "`$@" -Wno-error=profile-instr-out-of-date -Wno-error=backend-plugin' > "`$shim/clang++-17"
chmod 0555 "`$shim/clang-17" "`$shim/clang++-17"
export BB10_WPE2444_E21_REAL_CLANG_C=`$real_c
export BB10_WPE2444_E21_REAL_CLANG_CXX=`$real_cxx
export PATH=`$shim:`$PATH
export CCACHE_EXTRAFILES=/project/tools/clang17/qnx-clang17-driver.sh:`$contract:`$checks
hash -r

step=plan
ninja -C "`$build_root" -n 2>&1 | tee "`$artifact_root/e21-build-plan.txt"
grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "`$artifact_root/e21-build-plan.txt"
plan_steps=`$(grep -Ec '^\[[0-9]+/[0-9]+\]' "`$artifact_root/e21-build-plan.txt" || true)

step=compile
build_started=`$(date +%s)
ninja -C "`$build_root" -j 8 2>&1 | tee "`$artifact_root/e21-build.log"
build_elapsed=`$((`$(date +%s) - build_started))

step=install
cmake --install "`$build_root" 2>&1 | tee -a "`$artifact_root/e21-build.log"

step=identity
test -s "`$engine"
file "`$engine" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
engine_sha=`$(sha256sum "`$engine" | awk '{print `$1}')
test "`$engine_sha" != '$parentEngineSha256'
grep -aFq '$marker' "`$engine"
grep -aFq 'callback=dropped-shutdown' "`$engine"
grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_FRAME_COALESCE_E11 latest-frame=coalesced-nonblocking-v1' "`$engine"
grep -aFq webkitglvideosink "`$engine"

step=abi
`$abi-readelf -d "`$parent_engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "`$artifact_root/e21-parent-needed.txt"
`$abi-readelf -d "`$engine" | sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' | sort -u > "`$artifact_root/e21-candidate-needed.txt"
diff -u "`$artifact_root/e21-parent-needed.txt" "`$artifact_root/e21-candidate-needed.txt"
nm -D --defined-only "`$parent_engine" | awk '{print `$3}' | sort -u > "`$artifact_root/e21-parent-defined.txt"
nm -D --defined-only "`$engine" | awk '{print `$3}' | sort -u > "`$artifact_root/e21-candidate-defined.txt"
diff -u "`$artifact_root/e21-parent-defined.txt" "`$artifact_root/e21-candidate-defined.txt"
! `$abi-readelf -d "`$engine" | grep -Fq '(TEXTREL)'

step=settled
ninja -C "`$build_root" -n > "`$artifact_root/e21-post-build-plan.txt"
post_plan_steps=`$(grep -Ec '^\[[0-9]+/[0-9]+\]' "`$artifact_root/e21-post-build-plan.txt" || true)
test "`$post_plan_steps" = 524
grep -Fq 'Generate bindings (WebCoreBindings)' "`$artifact_root/e21-post-build-plan.txt"
grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "`$artifact_root/e21-post-build-plan.txt"
! grep -Fq 'UnifiedSource-3c72abbe-53.cpp.o' "`$artifact_root/e21-post-build-plan.txt"

step=manifest
source_sha=`$(sha256sum "`$cpp" | awk '{print `$1}')
{
  echo schema=wpe2444-e21-gstreamer-compositor-lifetime-engine-v1
  echo stage=e21-media-lifetime-r2
  echo parent=e17-qnx-llint-safe-r1
  echo parent_engine_sha256=$parentEngineSha256
  echo engine_sha256=`$engine_sha
  echo source_sha256=`$source_sha
  echo patch_sha256=$patchSha256
  echo weak_compositor_callbacks=2
  echo streaming_shutdown_guard=on
  echo pgo_stage=e3-use
  echo build_parallelism=8
  echo build_plan_steps=`$plan_steps
  echo post_build_plan_steps=`$post_plan_steps
  echo post_build_media_object_dirty=false
  echo post_build_dirty_policy=generated-bindings-known-always-run
  echo build_elapsed_seconds=`$build_elapsed
  echo needed_delta=none
  echo exported_symbol_delta=none
  echo status=pass
} > "`$artifact_root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
(cd "`$artifact_root" && find install gstreamer-runtime -type f -print0 | sort -z | xargs -0 sha256sum > E21_MEDIA_LIFETIME_COMPLETE.sha256)
echo WPE2444_E21_MEDIA_LIFETIME_ENGINE_OK=1 engine_sha256=`$engine_sha elapsed_seconds=`$build_elapsed plan_steps=`$plan_steps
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
) 'compile-media-lifetime-engine'

Write-Output (
    'E21_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts)")
