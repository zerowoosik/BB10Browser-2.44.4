param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedEngineSha256,
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$auditPath = Join-Path $AppRoot `
    'tools\media\audit-wpe2444-clean-release-o2-gc-e34-r2.sh'
$patchPath = Join-Path $AppRoot `
    'tools\media\patch-wpe2444-clean-release-o2-gc-e34-r1.sh'
$patchSha256 =
    'e5d114cf4922ba326a419095dd79850c0c17d5087b0b0f9d9ee6ad01e76c6bf6'
$auditSha256 =
    'd43bf4af68c7a961519ffa392c63cb224d5290d54db6adad6e6e714c0b80fe94'
$parentEngineSha256 =
    '459a904ae8ce8e519786f97925dc6986b9afaac0e0499c03a0cc860372d60069'
$sourceVolume = 'bb10browser-2444-source-e34-clean-release-o2-gc-r1'
$buildVolume = 'bb10browser-2444-build-e34-clean-release-o2-gc-r1'
$artifactVolume = 'bb10browser-2444-artifacts-e34-clean-release-o2-gc-r1'
$parentArtifactVolume =
    'bb10browser-2444-artifacts-e33-qnx-native-media-intermediate-hole-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$toolsVolume = 'bb10browser-2444-tools-e9-qnx-native-media-log2-r1'
$depsVolume = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
$inputVolume = 'bb10browser-2444-inputs-e34-clean-release-o2-gc-r2'
$inputPatchName = 'patch-wpe2444-clean-release-o2-gc-e34-r1.sh'
$inputAuditName = 'audit-wpe2444-clean-release-o2-gc-e34-r2.sh'
$inputMarkerName = '.bb10-e34-immutable-inputs-r2'
$inputScope = 'wpe2444-e34-immutable-inputs-r2'
$forbiddenMountToken = 'type=' + 'bind'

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

if (-not (Test-Path -LiteralPath $docker -PathType Leaf)) {
    throw "Docker CLI is missing: $docker"
}
foreach ($requiredPath in @($patchPath, $auditPath)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "E34 helper is missing: $requiredPath"
    }
}
if ((Get-NormalizedSha256 $patchPath) -cne $patchSha256) {
    throw 'Unexpected normalized E34 patch hash'
}
if ((Get-NormalizedSha256 $auditPath) -cne $auditSha256) {
    throw 'Unexpected normalized E34 audit hash'
}
$forbiddenToken = 'rm' + 'dir'
$e34HelperPaths = @($MyInvocation.MyCommand.Path, $patchPath, $auditPath)
$e34HelperPaths += @(Get-ChildItem -LiteralPath (Join-Path $AppRoot `
        'tools\windows') -File -Filter '*WPE2444E34*.ps1' |
    Select-Object -ExpandProperty FullName)
foreach ($scriptPath in @($e34HelperPaths | Select-Object -Unique)) {
    $scriptText = [IO.File]::ReadAllText($scriptPath)
    if ($scriptText.IndexOf(
            $forbiddenToken, [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        throw "Forbidden QNX-incompatible command token in E34 helper: $scriptPath"
    }
    if ($scriptText.IndexOf(
            $forbiddenMountToken,
            [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        throw "Forbidden host mount token in E34 helper: $scriptPath"
    }
}

$names = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) { throw 'Could not list Docker volumes' }
foreach ($volume in @(
        $sourceVolume,
        $buildVolume,
        $artifactVolume,
        $parentArtifactVolume,
        $toolchainVolume,
        $toolsVolume,
        $depsVolume,
        $inputVolume)) {
    if ($volume -notin $names) {
        throw "Missing E34 finalization volume: $volume"
    }
}

$inputInspectionText = (@(& $docker volume inspect $inputVolume) -join "`n")
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect E34 input volume' }
$inputInspection = @($inputInspectionText | ConvertFrom-Json)
if ($inputInspection.Count -ne 1 -or
        "$($inputInspection[0].Labels.'bb10browser.scope')" -cne
            $inputScope -or
        "$($inputInspection[0].Labels.'bb10browser.role')" -cne 'inputs' -or
        "$($inputInspection[0].Labels.'bb10browser.patch-sha256')" -cne
            $patchSha256 -or
        "$($inputInspection[0].Labels.'bb10browser.audit-sha256')" -cne
            $auditSha256 -or
        "$($inputInspection[0].Labels.'bb10browser.image-id')" -cne $image) {
    throw 'E34 immutable input volume provenance mismatch'
}

$preflight = @'
set -euo pipefail
engine=/artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5
parent=/parent-artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5
manifest=/artifacts/bootstrap/E34_CLEAN_RELEASE_O2_GC_ENGINE_MANIFEST.txt
complete=/artifacts/bootstrap/E34_CLEAN_RELEASE_O2_GC_COMPLETE.sha256
input_marker=/inputs/.bb10-e34-immutable-inputs-r2
input_patch=/inputs/patch-wpe2444-clean-release-o2-gc-e34-r1.sh
input_audit=/inputs/audit-wpe2444-clean-release-o2-gc-e34-r2.sh
test -s "$input_marker"
test -s "$input_patch"
test -s "$input_audit"
grep -Fxq schema=wpe2444-e34-immutable-inputs-r2 "$input_marker"
grep -Fxq patch_sha256=@@PATCH_SHA@@ "$input_marker"
grep -Fxq audit_sha256=@@AUDIT_SHA@@ "$input_marker"
grep -Fxq status=sealed "$input_marker"
test "$(sha256sum "$input_patch" | awk '{ print $1 }')" = '@@PATCH_SHA@@'
test "$(sha256sum "$input_audit" | awk '{ print $1 }')" = '@@AUDIT_SHA@@'
test -s /source/.bb10-e34-r1-volume-ready
test -s /source/.bb10-e34-clean-release-o2-gc-r1-complete
test -s /build/.bb10-e34-r1-volume-ready
test -s /build/bootstrap/build.ninja
test -s /artifacts/.bb10-e34-r1-volume-ready
test -s "$engine"
test -s "$parent"
test -s "$manifest"
test -s "$complete"
grep -Fxq status=pass /source/.bb10-e34-clean-release-o2-gc-r1-complete
grep -Fxq schema=wpe2444-e34-clean-release-o2-gc-engine-r1 "$manifest"
grep -Fxq "engine_sha256=@@ENGINE_SHA@@" "$manifest"
grep -Fxq parent_engine_sha256=@@PARENT_ENGINE_SHA@@ "$manifest"
grep -Fxq pgo=off "$manifest"
grep -Fxq ccache=off "$manifest"
grep -Fxq status=pass "$manifest"
test "$(sha256sum "$engine" | awk '{ print $1 }')" = '@@ENGINE_SHA@@'
test "$(sha256sum "$parent" | awk '{ print $1 }')" = '@@PARENT_ENGINE_SHA@@'
(cd /artifacts/bootstrap && \
  sha256sum -c E34_CLEAN_RELEASE_O2_GC_COMPLETE.sha256)
echo WPE2444_E34_CLEAN_RELEASE_O2_GC_FINALIZE_PREFLIGHT_OK=1 \
  engine_sha256=@@ENGINE_SHA@@
'@
$preflight = $preflight.Replace('@@ENGINE_SHA@@', $ExpectedEngineSha256).
    Replace('@@PARENT_ENGINE_SHA@@', $parentEngineSha256).
    Replace('@@PATCH_SHA@@', $patchSha256).
    Replace('@@AUDIT_SHA@@', $auditSha256).
    Replace("`r`n", "`n")
$encodedPreflight = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($preflight))
& $docker run --rm --network none --read-only `
    --mount "type=volume,src=$inputVolume,dst=/inputs,readonly" `
    --mount "type=volume,src=$sourceVolume,dst=/source,readonly" `
    --mount "type=volume,src=$buildVolume,dst=/build,readonly" `
    --mount "type=volume,src=$artifactVolume,dst=/artifacts,readonly" `
    --mount `
        "type=volume,src=$parentArtifactVolume,dst=/parent-artifacts,readonly" `
    $image bash -lc "printf %s $encodedPreflight|base64 -d|bash"
if ($LASTEXITCODE -ne 0) { throw 'E34 finalization preflight failed' }

if ($ValidateOnly) {
    Write-Output (
        'E34_CLEAN_RELEASE_O2_GC_FINALIZE_VALIDATE_ONLY_COMPLETE=1 ' +
        "engine_sha256=$ExpectedEngineSha256 mutation=none"
    )
    exit 0
}

$fullAudit = @'
set -Eeuo pipefail
step=setup
trap 'rc=$?; echo "E34_FINALIZE_FAIL step=$step rc=$rc line=$LINENO" >&2; exit $rc' ERR
export PATH=/toolchain/qnx800/bin:$PATH
export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64
audit=/tmp/e34.audit.sh
root=/artifacts/bootstrap
manifest=$root/E34_CLEAN_RELEASE_O2_GC_ENGINE_MANIFEST.txt
input_marker=/inputs/@@INPUT_MARKER@@

step=input
test -s "$input_marker"
grep -Fxq "audit_sha256=@@AUDIT_SHA@@" "$input_marker"
grep -Fxq status=sealed "$input_marker"
cp /inputs/@@AUDIT_NAME@@ "$audit"
test "$(sha256sum "$audit" | awk '{ print $1 }')" = '@@AUDIT_SHA@@'
chmod 0555 "$audit"

if test -s "$manifest"; then
  export BB10_WPE2444_E34_BUILD_PARALLELISM=$(sed -n 's/^build_parallelism=//p' "$manifest")
  export BB10_WPE2444_E34_BUILD_PLAN_STEPS=$(sed -n 's/^build_plan_steps=//p' "$manifest")
  export BB10_WPE2444_E34_BUILD_ELAPSED_SECONDS=$(sed -n 's/^build_elapsed_seconds=//p' "$manifest")
fi

step=full-audit
bash "$audit" full /source /build/bootstrap "$root" \
  /parent-artifacts/bootstrap @@ENGINE_SHA@@

step=manifest
grep -Fxq schema=wpe2444-e34-clean-release-o2-gc-engine-r1 "$manifest"
grep -Fxq engine_sha256=@@ENGINE_SHA@@ "$manifest"
grep -Fxq parent_engine_sha256=@@PARENT_ENGINE_SHA@@ "$manifest"
grep -Fxq release_flags=O2,DNDEBUG,no-slp-vectorize,function-sections,data-sections "$manifest"
grep -Fxq final_link_flags=gc-sections,noexecstack "$manifest"
grep -Fxq compile_total=1660 "$manifest"
grep -Fxq final_link_total=8 "$manifest"
grep -Fxq pgo=off "$manifest"
grep -Fxq ccache=off "$manifest"
grep -Fxq status=pass "$manifest"
(cd "$root" && sha256sum -c E34_CLEAN_RELEASE_O2_GC_COMPLETE.sha256)
sync
echo WPE2444_E34_CLEAN_RELEASE_O2_GC_ENGINE_FINALIZED=1 \
  engine_sha256=@@ENGINE_SHA@@ full_audit=pass
'@
$fullAudit = $fullAudit.Replace('@@ENGINE_SHA@@', $ExpectedEngineSha256).
    Replace('@@PARENT_ENGINE_SHA@@', $parentEngineSha256).
    Replace('@@INPUT_MARKER@@', $inputMarkerName).
    Replace('@@AUDIT_NAME@@', $inputAuditName).
    Replace('@@AUDIT_SHA@@', $auditSha256).
    Replace("`r`n", "`n")
$encodedFullAudit = [Convert]::ToBase64String(
    [Text.Encoding]::UTF8.GetBytes($fullAudit))
& $docker run --rm --network none --read-only `
    --tmpfs '/tmp:rw,nosuid,nodev,size=67108864' `
    --mount "type=volume,src=$inputVolume,dst=/inputs,readonly" `
    --mount "type=volume,src=$sourceVolume,dst=/source,readonly" `
    --mount "type=volume,src=$buildVolume,dst=/build,readonly" `
    --mount "type=volume,src=$artifactVolume,dst=/artifacts" `
    --mount `
        "type=volume,src=$parentArtifactVolume,dst=/parent-artifacts,readonly" `
    --mount "type=volume,src=$toolsVolume,dst=/project,readonly" `
    --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
    --mount "type=volume,src=$depsVolume,dst=/deps,readonly" `
    $image bash -lc "printf %s $encodedFullAudit|base64 -d|bash"
if ($LASTEXITCODE -ne 0) { throw 'E34 full engine finalization failed' }
