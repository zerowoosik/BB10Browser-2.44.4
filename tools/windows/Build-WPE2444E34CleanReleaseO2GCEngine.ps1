param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [ValidateRange(1, 16)]
    [int]$Jobs = 8,
    [switch]$Resume,
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$patchPath = Join-Path $AppRoot `
    'tools\media\patch-wpe2444-clean-release-o2-gc-e34-r1.sh'
$auditPath = Join-Path $AppRoot `
    'tools\media\audit-wpe2444-clean-release-o2-gc-e34-r2.sh'
$patchSha256 =
    'e5d114cf4922ba326a419095dd79850c0c17d5087b0b0f9d9ee6ad01e76c6bf6'
$auditSha256 =
    'd43bf4af68c7a961519ffa392c63cb224d5290d54db6adad6e6e714c0b80fe94'
$policySha256 =
    '176367c96d61800a236d9925ef4623b092cbd7ac34b0fd7da94609bc7731bbdb'
$parentEngineSha256 =
    '459a904ae8ce8e519786f97925dc6986b9afaac0e0499c03a0cc860372d60069'
$runtimeTreeSha256 =
    'daa82f60e0a88f9dfec8e78f87d3eb8b67c015ed2dbcf2a073dd9e621355cacd'
$scope = 'wpe2444-e34-clean-release-o2-gc-r1'
$inputScope = 'wpe2444-e34-immutable-inputs-r2'
$inputVolume = 'bb10browser-2444-inputs-e34-clean-release-o2-gc-r2'
$inputPatchName = 'patch-wpe2444-clean-release-o2-gc-e34-r1.sh'
$inputAuditName = 'audit-wpe2444-clean-release-o2-gc-e34-r2.sh'
$inputMarkerName = '.bb10-e34-immutable-inputs-r2'
$forbiddenMountToken = 'type=' + 'bind'
$inputSeedName = 'bb10browser-2444-e34-input-seed-' + $PID + '-' +
    ([Guid]::NewGuid().ToString('N').Substring(0, 8))

$parentVolumes = [ordered]@{
    source = 'bb10browser-2444-source-e33-qnx-native-media-intermediate-hole-r1'
    artifacts =
        'bb10browser-2444-artifacts-e33-qnx-native-media-intermediate-hole-r1'
}
$volumes = [ordered]@{
    source = 'bb10browser-2444-source-e34-clean-release-o2-gc-r1'
    build = 'bb10browser-2444-build-e34-clean-release-o2-gc-r1'
    artifacts = 'bb10browser-2444-artifacts-e34-clean-release-o2-gc-r1'
}
$toolchain = 'bb10browser-2444-toolchain-r1'
$deps = 'bb10browser-2444-deps-e12-gstreamer-gl-feasibility-r1'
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
        throw "Unexpanded E34 token: $($Matches[0])"
    }
    return $Text
}

function Invoke-Docker {
    param(
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$Operation
    )
    foreach ($argument in $Arguments) {
        if (("$argument").IndexOf(
                $script:forbiddenMountToken,
                [StringComparison]::OrdinalIgnoreCase) -ge 0) {
            throw "E34 refuses a host mount argument: $argument"
        }
    }
    Write-Output "E34_ENGINE_OPERATION=$Operation"
    & $script:docker @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Operation failed" }
}

function Get-VolumeNames {
    $result = @(& $script:docker volume ls --format '{{.Name}}')
    if ($LASTEXITCODE -ne 0) { throw 'Could not list Docker volumes' }
    return @($result | ForEach-Object { "$_" })
}

function Test-E34InputVolume {
    $inspectionText = (@(& $script:docker volume inspect $script:inputVolume) `
        -join "`n")
    if ($LASTEXITCODE -ne 0) {
        throw "Could not inspect E34 input volume: $script:inputVolume"
    }
    $inspection = @($inspectionText | ConvertFrom-Json)
    if ($inspection.Count -ne 1 -or
            "$($inspection[0].Labels.'bb10browser.scope')" -cne
                $inputScope -or
            "$($inspection[0].Labels.'bb10browser.role')" -cne 'inputs' -or
            "$($inspection[0].Labels.'bb10browser.patch-sha256')" -cne
                $patchSha256 -or
            "$($inspection[0].Labels.'bb10browser.audit-sha256')" -cne
                $auditSha256 -or
            "$($inspection[0].Labels.'bb10browser.image-id')" -cne $image) {
        throw "E34 immutable input volume provenance mismatch: $inputVolume"
    }

    $verifyInputs = @'
set -euo pipefail
marker=/inputs/@@MARKER@@
patch=/inputs/@@PATCH_NAME@@
audit=/inputs/@@AUDIT_NAME@@
test -s "$marker"
test -s "$patch"
test -s "$audit"
test "$(find /inputs -mindepth 1 -maxdepth 1 -type f | wc -l)" -eq 3
test -z "$(find /inputs -mindepth 1 -maxdepth 1 ! -type f -print -quit)"
grep -Fxq schema=wpe2444-e34-immutable-inputs-r2 "$marker"
grep -Fxq role=inputs "$marker"
grep -Fxq source=windows-docker-cp-normalized "$marker"
grep -Fxq "patch_name=@@PATCH_NAME@@" "$marker"
grep -Fxq "patch_sha256=@@PATCH_SHA@@" "$marker"
grep -Fxq "audit_name=@@AUDIT_NAME@@" "$marker"
grep -Fxq "audit_sha256=@@AUDIT_SHA@@" "$marker"
grep -Fxq status=sealed "$marker"
test "$(sha256sum "$patch" | awk '{ print $1 }')" = '@@PATCH_SHA@@'
test "$(sha256sum "$audit" | awk '{ print $1 }')" = '@@AUDIT_SHA@@'
test "$(stat -c %a "$marker")" = 444
test "$(stat -c %a "$patch")" = 444
test "$(stat -c %a "$audit")" = 444
echo WPE2444_E34_IMMUTABLE_INPUTS_OK=1 \
  patch_sha256=@@PATCH_SHA@@ audit_sha256=@@AUDIT_SHA@@
'@
    $verifyInputs = Expand-Template $verifyInputs @{
        MARKER = $inputMarkerName
        PATCH_NAME = $inputPatchName
        AUDIT_NAME = $inputAuditName
        PATCH_SHA = $patchSha256
        AUDIT_SHA = $auditSha256
    }
    $encodedVerifyInputs = [Convert]::ToBase64String(
        (ConvertTo-NormalizedUtf8 $verifyInputs))
    Invoke-Docker @(
        'run', '--rm', '--network', 'none', '--read-only',
        '--mount', "type=volume,src=$inputVolume,dst=/inputs,readonly",
        $image, 'bash', '-lc',
        "printf %s $encodedVerifyInputs|base64 -d|bash"
    ) 'verify-sealed-e34-input-volume'
}

function New-E34InputVolume {
    Invoke-Docker @(
        'volume', 'create',
        '--label', "bb10browser.scope=$inputScope",
        '--label', 'bb10browser.role=inputs',
        '--label', "bb10browser.patch-sha256=$patchSha256",
        '--label', "bb10browser.audit-sha256=$auditSha256",
        '--label', "bb10browser.image-id=$image",
        '--label', 'bb10browser.input-mode=docker-cp-normalized-sealed',
        $inputVolume
    ) 'create-e34-immutable-input-volume'

    $seedInputs = @'
set -euo pipefail
raw_patch=/inputs/@@PATCH_NAME@@.raw
raw_audit=/inputs/@@AUDIT_NAME@@.raw
patch=/inputs/@@PATCH_NAME@@
audit=/inputs/@@AUDIT_NAME@@
marker=/inputs/@@MARKER@@
test -s "$raw_patch"
test -s "$raw_audit"
test "$(find /inputs -mindepth 1 -maxdepth 1 -type f | wc -l)" -eq 2
test -z "$(find /inputs -mindepth 1 -maxdepth 1 ! -type f -print -quit)"
sed 's/\r$//' "$raw_patch" > "$patch"
sed 's/\r$//' "$raw_audit" > "$audit"
test "$(sha256sum "$patch" | awk '{ print $1 }')" = '@@PATCH_SHA@@'
test "$(sha256sum "$audit" | awk '{ print $1 }')" = '@@AUDIT_SHA@@'
rm -f -- "$raw_patch" "$raw_audit"
cat > "$marker" <<EOF
schema=wpe2444-e34-immutable-inputs-r2
role=inputs
source=windows-docker-cp-normalized
patch_name=@@PATCH_NAME@@
patch_sha256=@@PATCH_SHA@@
audit_name=@@AUDIT_NAME@@
audit_sha256=@@AUDIT_SHA@@
status=sealed
EOF
chmod 0444 "$marker" "$patch" "$audit"
test "$(find /inputs -mindepth 1 -maxdepth 1 -type f | wc -l)" -eq 3
test -z "$(find /inputs -mindepth 1 -maxdepth 1 ! -type f -print -quit)"
sync
echo WPE2444_E34_IMMUTABLE_INPUTS_SEALED=1 \
  patch_sha256=@@PATCH_SHA@@ audit_sha256=@@AUDIT_SHA@@
'@
    $seedInputs = Expand-Template $seedInputs @{
        MARKER = $inputMarkerName
        PATCH_NAME = $inputPatchName
        AUDIT_NAME = $inputAuditName
        PATCH_SHA = $patchSha256
        AUDIT_SHA = $auditSha256
    }
    $encodedSeedInputs = [Convert]::ToBase64String(
        (ConvertTo-NormalizedUtf8 $seedInputs))
    $seedCreated = $false
    try {
        Invoke-Docker @(
            'create', '--name', $inputSeedName, '--network', 'none',
            '--read-only',
            '--mount', "type=volume,src=$inputVolume,dst=/inputs",
            $image, 'bash', '-lc',
            "printf %s $encodedSeedInputs|base64 -d|bash"
        ) 'create-e34-input-seed-container'
        $seedCreated = $true
        Invoke-Docker @(
            'cp', $patchPath,
            "${inputSeedName}:/inputs/$($inputPatchName).raw"
        ) 'copy-normalized-e34-patch-input'
        Invoke-Docker @(
            'cp', $auditPath,
            "${inputSeedName}:/inputs/$($inputAuditName).raw"
        ) 'copy-normalized-e34-audit-input'
        Invoke-Docker @(
            'start', '--attach', $inputSeedName
        ) 'seal-e34-immutable-input-volume'
    }
    finally {
        if ($seedCreated) {
            & $script:docker container rm -f $inputSeedName | Out-Null
        }
    }
}

foreach ($requiredFile in @($docker, $patchPath, $auditPath)) {
    if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) {
        throw "Missing E34 engine input: $requiredFile"
    }
}
if ((Get-NormalizedSha256 $patchPath) -cne $patchSha256) {
    throw 'Unexpected normalized E34 patch hash'
}
if ((Get-NormalizedSha256 $auditPath) -cne $auditSha256) {
    throw 'Unexpected normalized E34 audit hash'
}
$e34HelperPaths = @($MyInvocation.MyCommand.Path, $patchPath, $auditPath)
$e34HelperPaths += @(Get-ChildItem -LiteralPath (Join-Path $AppRoot `
        'tools\windows') -File -Filter '*WPE2444E34*.ps1' |
    Select-Object -ExpandProperty FullName)
$forbiddenCommandToken = 'rm' + 'dir'
foreach ($scriptPath in @($e34HelperPaths | Select-Object -Unique)) {
    $scriptText = [IO.File]::ReadAllText($scriptPath)
    if ($scriptText.IndexOf(
            $forbiddenCommandToken,
            [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        throw "Forbidden QNX-incompatible command token in E34 helper: $scriptPath"
    }
    if ($scriptText.IndexOf(
            $forbiddenMountToken,
            [StringComparison]::OrdinalIgnoreCase) -ge 0) {
        throw "Forbidden host mount token in E34 helper: $scriptPath"
    }
}

$names = Get-VolumeNames
$requiredVolumes = @($toolchain, $deps, $toolsVolume) +
    @($parentVolumes.Values)
foreach ($requiredVolume in $requiredVolumes) {
    if ($requiredVolume -notin $names) {
        throw "Missing E34 prerequisite volume: $requiredVolume"
    }
}

$inputCreated = $false
if ($inputVolume -notin $names) {
    New-E34InputVolume
    $inputCreated = $true
    $names = Get-VolumeNames
}
Test-E34InputVolume
$inputMutation = 'none'
if ($inputCreated) { $inputMutation = 'input-volume-created-and-sealed' }

if ($Resume) {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -notin $names) {
            throw "Missing E34 resume volume: $candidate"
        }
    }
}
else {
    foreach ($candidate in $volumes.Values) {
        if ($candidate -in $names) {
            throw "Refusing to reuse E34 output volume: $candidate"
        }
    }
}

$validate = @'
set -euo pipefail
patch=/tmp/e34.patch.sh
audit=/tmp/e34.audit.sh
engine=/parent-artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5
marker=/inputs/@@INPUT_MARKER@@
test -s "$marker"
grep -Fxq schema=wpe2444-e34-immutable-inputs-r2 "$marker"
grep -Fxq "patch_sha256=@@PATCH_SHA@@" "$marker"
grep -Fxq "audit_sha256=@@AUDIT_SHA@@" "$marker"
grep -Fxq status=sealed "$marker"
cp /inputs/@@PATCH_NAME@@ "$patch"
cp /inputs/@@AUDIT_NAME@@ "$audit"
test "$(sha256sum "$patch" | awk '{ print $1 }')" = '@@PATCH_SHA@@'
test "$(sha256sum "$audit" | awk '{ print $1 }')" = '@@AUDIT_SHA@@'
test "$(sha256sum /project/tools/wpe/qnx-clang17-toolchain.cmake | awk '{ print $1 }')" = \
  e009456948e36fe2a1bc6a16dc71a5d355392eeb11c75a5e87e1c2106ccb8ecf
test "$(sha256sum /project/tools/clang17/qnx-clang17-cc | awk '{ print $1 }')" = \
  69da5b1f351cf0781d244cfcac59d9fcdfbb418b11ec32634c6361fba7621d35
test "$(sha256sum /project/tools/clang17/qnx-clang17-cxx | awk '{ print $1 }')" = \
  a999639fd3e3be65d4c1def6b52b7f0e839b5c43831739961348fe37a1823700
test "$(sha256sum /project/tools/clang17/qnx-clang17-driver.sh | awk '{ print $1 }')" = \
  1733d0331b955491a8e687460ea315ad1a05785072b800dd8c066a1fbc0b3952
test "$(sha256sum "$engine" | awk '{ print $1 }')" = '@@PARENT_ENGINE_SHA@@'
(cd /parent-artifacts/bootstrap && \
  sha256sum -c E33_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_R1_COMPLETE.sha256)
runtime_sha=$(cd /parent-artifacts/bootstrap && \
  find gstreamer-runtime -type f -print0 | sort -z \
  | xargs -0 sha256sum | sha256sum | awk '{ print $1 }')
test "$runtime_sha" = '@@RUNTIME_TREE_SHA@@'
BB10_WPE2444_E34_PATCH_SHA256='@@PATCH_SHA@@' \
  bash "$patch" --check-only /parent-source
echo WPE2444_E34_CLEAN_RELEASE_O2_GC_VALIDATE_ONLY_OK=1 \
  parent_engine_sha256=@@PARENT_ENGINE_SHA@@ policy_sha256=@@POLICY_SHA@@
'@
$validate = Expand-Template $validate @{
    INPUT_MARKER = $inputMarkerName
    PATCH_NAME = $inputPatchName
    AUDIT_NAME = $inputAuditName
    PATCH_SHA = $patchSha256
    AUDIT_SHA = $auditSha256
    POLICY_SHA = $policySha256
    PARENT_ENGINE_SHA = $parentEngineSha256
    RUNTIME_TREE_SHA = $runtimeTreeSha256
}
$encodedValidate = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $validate))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=67108864',
    '--mount', "type=volume,src=$inputVolume,dst=/inputs,readonly",
    '--mount',
        "type=volume,src=$($parentVolumes.source),dst=/parent-source,readonly",
    '--mount',
        "type=volume,src=$($parentVolumes.artifacts),dst=/parent-artifacts,readonly",
    '--mount', "type=volume,src=$toolsVolume,dst=/project,readonly",
    $image, 'bash', '-lc', "printf %s $encodedValidate|base64 -d|bash"
) 'validate-only-parent-lineage-and-inputs'

if ($ValidateOnly) {
    Write-Output (
        'E34_CLEAN_RELEASE_O2_GC_VALIDATE_ONLY_COMPLETE=1 ' +
        "mutation=$inputMutation build_launched=0 " +
        "input_volume=$inputVolume"
    )
    exit 0
}

if (-not $Resume) {
    foreach ($role in @('source', 'build', 'artifacts')) {
        switch ($role) {
            source { $parentLabel = $parentVolumes.source }
            build { $parentLabel = 'clean-empty' }
            artifacts { $parentLabel = $parentVolumes.artifacts }
        }
        $destination = $volumes[$role]
        Invoke-Docker @(
            'volume', 'create',
            '--label', "bb10browser.scope=$scope",
            '--label', "bb10browser.role=$role",
            '--label', "bb10browser.parent=$parentLabel",
            '--label', "bb10browser.patch-sha256=$patchSha256",
            '--label', 'bb10browser.pgo=off',
            '--label', 'bb10browser.ccache=off',
            $destination
        ) "create-$role-volume"
    }

    $cloneSource = @'
set -euo pipefail
test -n "$(find /from -mindepth 1 -print -quit)"
test -z "$(find /to -mindepth 1 -print -quit)"
cp -a /from/. /to/
cat > /to/.bb10-e34-r1-volume-ready <<EOF
schema=wpe2444-e34-volume-r1
role=source
mode=source-clone
parent=@@PARENT_SOURCE@@
patch_sha256=@@PATCH_SHA@@
status=complete
EOF
sync
'@
    $cloneSource = Expand-Template $cloneSource @{
        PARENT_SOURCE = $parentVolumes.source
        PATCH_SHA = $patchSha256
    }
    $encodedCloneSource = [Convert]::ToBase64String(
        (ConvertTo-NormalizedUtf8 $cloneSource))
    Invoke-Docker @(
        'run', '--rm', '--network', 'none', '--read-only',
        '--mount',
            "type=volume,src=$($parentVolumes.source),dst=/from,readonly",
        '--mount', "type=volume,src=$($volumes.source),dst=/to",
        $image, 'bash', '-lc',
        "printf %s $encodedCloneSource|base64 -d|bash"
    ) 'clone-e33-source-into-e34'

    $initializeBuild = @'
set -euo pipefail
test -z "$(find /to -mindepth 1 -print -quit)"
cat > /to/.bb10-e34-r1-volume-ready <<EOF
schema=wpe2444-e34-volume-r1
role=build
mode=clean-empty
parent=none
patch_sha256=@@PATCH_SHA@@
status=complete
EOF
sync
'@
    $initializeBuild = Expand-Template $initializeBuild @{
        PATCH_SHA = $patchSha256
    }
    $encodedInitializeBuild = [Convert]::ToBase64String(
        (ConvertTo-NormalizedUtf8 $initializeBuild))
    Invoke-Docker @(
        'run', '--rm', '--network', 'none', '--read-only',
        '--mount', "type=volume,src=$($volumes.build),dst=/to",
        $image, 'bash', '-lc',
        "printf %s $encodedInitializeBuild|base64 -d|bash"
    ) 'initialize-clean-build-volume'

    $initializeArtifacts = @'
set -euo pipefail
test -z "$(find /to -mindepth 1 -print -quit)"
test -d /from/bootstrap/gstreamer-runtime
mkdir -p /to/bootstrap
cp -a /from/bootstrap/gstreamer-runtime /to/bootstrap/gstreamer-runtime
runtime_sha=$(cd /to/bootstrap && find gstreamer-runtime -type f -print0 \
  | sort -z | xargs -0 sha256sum | sha256sum | awk '{ print $1 }')
test "$runtime_sha" = '@@RUNTIME_TREE_SHA@@'
cat > /to/.bb10-e34-r1-volume-ready <<EOF
schema=wpe2444-e34-volume-r1
role=artifacts
mode=runtime-only
parent=@@PARENT_ARTIFACTS@@
runtime_tree_sha256=$runtime_sha
patch_sha256=@@PATCH_SHA@@
status=complete
EOF
sync
'@
    $initializeArtifacts = Expand-Template $initializeArtifacts @{
        RUNTIME_TREE_SHA = $runtimeTreeSha256
        PARENT_ARTIFACTS = $parentVolumes.artifacts
        PATCH_SHA = $patchSha256
    }
    $encodedInitializeArtifacts = [Convert]::ToBase64String(
        (ConvertTo-NormalizedUtf8 $initializeArtifacts))
    Invoke-Docker @(
        'run', '--rm', '--network', 'none', '--read-only',
        '--mount',
            "type=volume,src=$($parentVolumes.artifacts),dst=/from,readonly",
        '--mount', "type=volume,src=$($volumes.artifacts),dst=/to",
        $image, 'bash', '-lc',
        "printf %s $encodedInitializeArtifacts|base64 -d|bash"
    ) 'seed-new-artifact-volume-with-e33-runtime-only'
}

$applyPatch = @'
set -euo pipefail
patch=/tmp/e34.patch.sh
complete=/source/.bb10-e34-clean-release-o2-gc-r1-complete
policy=/source/.bb10-e34-clean-release-o2-gc-r1-toolchain.cmake
input_marker=/inputs/@@INPUT_MARKER@@
test -s /source/.bb10-e34-r1-volume-ready
grep -Fxq role=source /source/.bb10-e34-r1-volume-ready
grep -Fxq mode=source-clone /source/.bb10-e34-r1-volume-ready
test -s "$input_marker"
grep -Fxq "patch_sha256=@@PATCH_SHA@@" "$input_marker"
grep -Fxq status=sealed "$input_marker"
cp /inputs/@@PATCH_NAME@@ "$patch"
test "$(sha256sum "$patch" | awk '{ print $1 }')" = '@@PATCH_SHA@@'
bash "$patch" /source
test -s "$complete"
test -s "$policy"
grep -Fxq "patch_sha256=@@PATCH_SHA@@" "$complete"
grep -Fxq "policy_sha256=@@POLICY_SHA@@" "$complete"
grep -Fxq source_code_changes=none "$complete"
grep -Fxq status=pass "$complete"
test "$(sha256sum "$policy" | awk '{ print $1 }')" = '@@POLICY_SHA@@'
sync
echo E34_CLEAN_RELEASE_O2_GC_SOURCE_OK=1 policy_sha256=@@POLICY_SHA@@
'@
$applyPatch = Expand-Template $applyPatch @{
    INPUT_MARKER = $inputMarkerName
    PATCH_NAME = $inputPatchName
    PATCH_SHA = $patchSha256
    POLICY_SHA = $policySha256
}
$encodedApplyPatch = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $applyPatch))
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,nosuid,nodev,size=67108864',
    '--mount', "type=volume,src=$inputVolume,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source",
    $image, 'bash', '-lc', "printf %s $encodedApplyPatch|base64 -d|bash"
) 'apply-clean-release-o2-gc-r1-policy'

$compile = @'
set -Eeuo pipefail
step=setup
trap 'rc=$?; echo "E34_ENGINE_FAIL step=$step rc=$rc line=$LINENO" >&2; exit $rc' ERR

toolchain_root=/toolchain/qnx800
abi=arm-blackberry-qnx8eabi
export BB10_QNX_ROOT=$toolchain_root
export QNX_HOST=$toolchain_root/x86_64-linux
export QNX_TARGET=$toolchain_root/$abi
export QNX_PREBUILT=$QNX_HOST/$abi
export QNX_PREBUILT_GCCLIB=$QNX_PREBUILT/lib64/gcc/$abi/9.3.0
export QNX_INC=$toolchain_root/include
export LD_LIBRARY_PATH=$QNX_PREBUILT/lib64
export BB10_QNX_PREFIX_INCLUDE=/deps/prefix/include
export PKG_CONFIG_PATH=
export PKG_CONFIG_SYSROOT_DIR=
export PKG_CONFIG_LIBDIR=/deps/prefix/lib/pkgconfig:/deps/prefix/share/pkgconfig

# Correctness baseline: use the canonical safe Release path, but deliberately
# do not mount or consume the old E2/E3 profile or any ccache volume.
export BB10_WPE2444_RELEASE60_JIT=1
export BB10_WPE2444_GC_SECTIONS=1
export BB10_WPE2444_PGO_STAGE=e1-off
export BB10_WPE2444_PGO_MODE=off
export WK_USE_CCACHE=NO
unset BB10_WPE2444_PGO_PROFILE BB10_WPE2444_PGO_PROFILE_SHA256 \
  BB10_WPE2444_PGO_ENGINE_CONTRACT_FILE \
  BB10_WPE2444_PGO_ENGINE_CONTRACT_SHA256 \
  CCACHE_DIR CCACHE_BASEDIR CCACHE_EXTRAFILES CCACHE_READONLY \
  CCACHE_TEMPDIR

# The pinned QNX driver invokes a command named ccache when one is available,
# even when WebKit's outer cache launcher is disabled. Shadow only that command
# with a transparent exec shim so every translation unit really reaches Clang.
no_cache_dir=/tmp/e34-no-cache
mkdir -p "$no_cache_dir"
printf '%s\n' '#!/usr/bin/env bash' 'set -euo pipefail' 'exec "$@"' \
  > "$no_cache_dir/ccache"
chmod 0555 "$no_cache_dir/ccache"
test "$(sha256sum "$no_cache_dir/ccache" | awk '{ print $1 }')" = \
  c2712482f68b16554b6bfabb9ced583739b6334399e0b251eea43d1b8bacdf23
export PATH=$no_cache_dir:$toolchain_root/bin:$PATH
hash -r
test "$(command -v ccache)" = "$no_cache_dir/ccache"

build_root=/build/bootstrap
artifact_root=/artifacts/bootstrap
parent_artifact_root=/parent-artifacts/bootstrap
policy=/source/.bb10-e34-clean-release-o2-gc-r1-toolchain.cmake
complete=/source/.bb10-e34-clean-release-o2-gc-r1-complete
audit=/tmp/e34.audit.sh
engine=$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
parent_engine=$parent_artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
input_marker=/inputs/@@INPUT_MARKER@@

step=preflight
test -s /source/.bb10-e34-r1-volume-ready
test -s /build/.bb10-e34-r1-volume-ready
test -s /artifacts/.bb10-e34-r1-volume-ready
grep -Fxq mode=source-clone /source/.bb10-e34-r1-volume-ready
grep -Fxq mode=clean-empty /build/.bb10-e34-r1-volume-ready
grep -Fxq mode=runtime-only /artifacts/.bb10-e34-r1-volume-ready
test -s "$complete"
test -s "$policy"
test -s "$input_marker"
grep -Fxq status=pass "$complete"
grep -Fxq "audit_sha256=@@AUDIT_SHA@@" "$input_marker"
grep -Fxq status=sealed "$input_marker"
test "$(sha256sum "$policy" | awk '{ print $1 }')" = '@@POLICY_SHA@@'
test "$(sha256sum "$parent_engine" | awk '{ print $1 }')" = \
  '@@PARENT_ENGINE_SHA@@'
test "$(sha256sum /project/tools/wpe/qnx-clang17-toolchain.cmake | awk '{ print $1 }')" = \
  e009456948e36fe2a1bc6a16dc71a5d355392eeb11c75a5e87e1c2106ccb8ecf
test "$(sha256sum /project/tools/clang17/qnx-clang17-cc | awk '{ print $1 }')" = \
  69da5b1f351cf0781d244cfcac59d9fcdfbb418b11ec32634c6361fba7621d35
test "$(sha256sum /project/tools/clang17/qnx-clang17-cxx | awk '{ print $1 }')" = \
  a999639fd3e3be65d4c1def6b52b7f0e839b5c43831739961348fe37a1823700
test "$(sha256sum /project/tools/clang17/qnx-clang17-driver.sh | awk '{ print $1 }')" = \
  1733d0331b955491a8e687460ea315ad1a05785072b800dd8c066a1fbc0b3952
cp /inputs/@@AUDIT_NAME@@ "$audit"
test "$(sha256sum "$audit" | awk '{ print $1 }')" = '@@AUDIT_SHA@@'
chmod 0555 "$audit"
mkdir -p "$build_root" "$artifact_root"
cat > "$artifact_root/e34-no-cache-driver-shim.txt" <<EOF
schema=wpe2444-e34-no-cache-driver-shim-r1
path=/tmp/e34-no-cache/ccache
sha256=c2712482f68b16554b6bfabb9ced583739b6334399e0b251eea43d1b8bacdf23
behavior=exec-compiler-directly
outer_webkit_ccache=off
cache_volume=not-mounted
status=pass
EOF

step=configure
cmake -S /source -B "$build_root" \
  -G Ninja \
  -DPORT=WPE \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_TOOLCHAIN_FILE="$policy" \
  -DCMAKE_INSTALL_PREFIX="$artifact_root/install" \
  -DCMAKE_PREFIX_PATH=/deps/prefix \
  -DCMAKE_DISABLE_FIND_PACKAGE_LibBacktrace=TRUE \
  -DENABLE_JIT=ON \
  -DENABLE_DFG_JIT=ON \
  -DENABLE_FTL_JIT=OFF \
  -DENABLE_C_LOOP=OFF \
  -DENABLE_SAMPLING_PROFILER=OFF \
  -DENABLE_WEBASSEMBLY=ON \
  -DENABLE_WEBASSEMBLY_BBQJIT=OFF \
  -DENABLE_WEBASSEMBLY_OMGJIT=OFF \
  -DUSE_SYSTEM_MALLOC:BOOL=ON \
  -DBB10_WPE_WEBPROCESS_MIMALLOC_E1:BOOL=OFF \
  -DENABLE_API_TESTS=OFF \
  -DENABLE_LAYOUT_TESTS=OFF \
  -DENABLE_MINIBROWSER=OFF \
  -DENABLE_DOCUMENTATION=OFF \
  -DENABLE_INTROSPECTION=OFF \
  -DENABLE_ACCESSIBILITY=OFF \
  -DUSE_ATK=OFF \
  -DENABLE_WEBDRIVER=OFF \
  -DENABLE_PDFJS=OFF \
  -DENABLE_JOURNALD_LOG=OFF \
  -DENABLE_NOTIFICATIONS=OFF \
  -DENABLE_NOTIFICATION_EVENT=OFF \
  -DENABLE_SERVICE_WORKER=OFF \
  -DENABLE_SPEECH_SYNTHESIS=OFF \
  -DENABLE_XSLT=OFF \
  -DENABLE_WEB_RTC=OFF \
  -DENABLE_MEDIA_STREAM=OFF \
  -DENABLE_MEDIA_RECORDER=OFF \
  -DENABLE_VIDEO=ON \
  -DENABLE_WEB_AUDIO=ON \
  -DENABLE_MEDIA_SOURCE=ON \
  -DENABLE_ENCRYPTED_MEDIA=OFF \
  -DENABLE_WEBGL=OFF \
  -DENABLE_WEBGPU=OFF \
  -DENABLE_WEB_CODECS=OFF \
  -DENABLE_WEBXR=OFF \
  -DENABLE_GAMEPAD=OFF \
  -DENABLE_GPU_PROCESS=OFF \
  -DENABLE_OFFSCREEN_CANVAS=OFF \
  -DENABLE_PERIODIC_MEMORY_MONITOR=ON \
  -DENABLE_REMOTE_INSPECTOR=ON \
  -DENABLE_FULLSCREEN_API=ON \
  -DENABLE_VIDEO_USES_ELEMENT_FULLSCREEN=ON \
  -DENABLE_MODERN_MEDIA_CONTROLS=ON \
  -DUSE_AVIF=OFF \
  -DUSE_GBM=OFF \
  -DUSE_LIBDRM=OFF \
  -DUSE_LIBBACKTRACE=OFF \
  -DUSE_JPEGXL=OFF \
  -DUSE_LCMS=OFF \
  -DUSE_OPENJPEG=OFF \
  -DUSE_WOFF2=OFF \
  -DUSE_SOUP2=OFF \
  -DENABLE_WPE_1_1_API=OFF \
  -DUSE_LIBHYPHEN=OFF \
  -DUSE_LIBSECRET=OFF \
  -DUSE_EXTERNAL_HOLEPUNCH=ON \
  -DUSE_QNX_OPENMAX_VIDEO=ON \
  -DUSE_QNX_MEDIA=OFF \
  -DUSE_GSTREAMER_GL=ON \
  -DUSE_GSTREAMER_HOLEPUNCH=OFF \
  -DUSE_GSTREAMER_NATIVE_AUDIO=OFF \
  -DUSE_GSTREAMER_NATIVE_VIDEO=OFF \
  -DUSE_GSTREAMER_TEXT_SINK=ON \
  -DICU_INCLUDE_DIR=/deps/prefix/include \
  -DICU_UC_LIBRARY_RELEASE=/deps/prefix/lib/libicuuc.so \
  -DICU_I18N_LIBRARY_RELEASE=/deps/prefix/lib/libicui18n.so \
  -DICU_DATA_LIBRARY_RELEASE=/deps/prefix/lib/libicudata.so \
  -DFontconfig_INCLUDE_DIR=/deps/prefix/include \
  -DFontconfig_LIBRARY=/deps/prefix/lib/libfontconfig.so \
  -DFREETYPE_INCLUDE_DIR_ft2build=/deps/prefix/include/freetype2 \
  -DFREETYPE_INCLUDE_DIR_freetype2=/deps/prefix/include/freetype2 \
  -DFREETYPE_LIBRARY_RELEASE=/deps/prefix/lib/libfreetype.so \
  -DHarfBuzz_INCLUDE_DIR=/deps/prefix/include/harfbuzz \
  -DHarfBuzz_LIBRARY=/deps/prefix/lib/libharfbuzz.so \
  -DHarfBuzz_ICU_INCLUDE_DIR=/deps/prefix/include/harfbuzz \
  -DHarfBuzz_ICU_LIBRARY=/deps/prefix/lib/libharfbuzz-icu.so \
  -DJPEG_INCLUDE_DIR=/deps/prefix/include \
  -DJPEG_LIBRARY_RELEASE=/deps/prefix/lib/libjpeg.so \
  -DLibGcrypt_INCLUDE_DIR=/deps/prefix/include \
  -DLibGcrypt_LIBRARY=/deps/prefix/lib/libgcrypt.so \
  -DLibGcrypt_GpgError_INCLUDE_DIR=/deps/prefix/include \
  -DLibGcrypt_GpgError_LIBRARY=/deps/prefix/lib/libgpg-error.so \
  -DLIBXML2_INCLUDE_DIR=/deps/prefix/include/libxml2 \
  -DLIBXML2_LIBRARY=/deps/prefix/lib/libxml2.so \
  -DLIBXSLT_INCLUDE_DIR=/deps/prefix/include \
  -DLIBXSLT_LIBRARIES=/deps/prefix/lib/libxslt.so \
  -DPNG_PNG_INCLUDE_DIR=/deps/prefix/include \
  -DPNG_LIBRARY_RELEASE=/deps/prefix/lib/libpng16.so \
  -DSQLite3_INCLUDE_DIR=/deps/prefix/include \
  -DSQLite3_LIBRARY=/deps/prefix/lib/libsqlite3.so \
  -DWebP_INCLUDE_DIR=/deps/prefix/include \
  -DWebP_LIBRARY=/deps/prefix/lib/libwebp.so \
  -DWebP_DEMUX_LIBRARY=/deps/prefix/lib/libwebpdemux.so \
  -DWPE_INCLUDE_DIR=/deps/prefix/include/wpe-1.0 \
  -DWPE_LIBRARY=/deps/prefix/lib/libwpe-1.0.so \
  -DZLIB_INCLUDE_DIR="$toolchain_root/include" \
  -DZLIB_LIBRARY_RELEASE="$QNX_TARGET/usr/lib/libz.so" \
  2>&1 | tee "$artifact_root/e34-configure.log"

step=graph-audit
bash "$audit" graph /source "$build_root" "$artifact_root" \
  "$parent_artifact_root"

step=plan
ninja -C "$build_root" -n 2>&1 | tee "$artifact_root/e34-build-plan.txt"
! grep -Fq 'ninja: no work to do.' "$artifact_root/e34-build-plan.txt"
grep -Fq 'libWPEWebKit-2.0.so.1.3.5' "$artifact_root/e34-build-plan.txt"
plan_steps=$(grep -Ec '^\[[0-9]+/[0-9]+\]' \
  "$artifact_root/e34-build-plan.txt" || true)

step=compile
build_started=$(date +%s)
ninja -C "$build_root" -j @@JOBS@@ 2>&1 | tee "$artifact_root/e34-build.log"
build_elapsed=$(($(date +%s) - build_started))

step=install
cmake --install "$build_root" 2>&1 | tee "$artifact_root/e34-install.log"

step=full-audit
export BB10_WPE2444_E34_BUILD_PARALLELISM=@@JOBS@@
export BB10_WPE2444_E34_BUILD_ELAPSED_SECONDS=$build_elapsed
export BB10_WPE2444_E34_BUILD_PLAN_STEPS=$plan_steps
bash "$audit" full /source "$build_root" "$artifact_root" \
  "$parent_artifact_root"

step=finish
engine_sha=$(sha256sum "$engine" | awk '{ print $1 }')
engine_size=$(stat -c %s "$engine")
sync
echo WPE2444_E34_CLEAN_RELEASE_O2_GC_ENGINE_OK=1 \
  engine_sha256=$engine_sha engine_size_bytes=$engine_size \
  elapsed_seconds=$build_elapsed compile_total=1660 final_link_total=8
'@
$compile = Expand-Template $compile @{
    INPUT_MARKER = $inputMarkerName
    AUDIT_NAME = $inputAuditName
    POLICY_SHA = $policySha256
    PARENT_ENGINE_SHA = $parentEngineSha256
    AUDIT_SHA = $auditSha256
    JOBS = $Jobs
}
$encodedCompile = [Convert]::ToBase64String(
    (ConvertTo-NormalizedUtf8 $compile))
# Docker tmpfs mounts default to noexec; this isolated mount must execute the
# pinned pass-through ccache shim created by the compile payload above.
Invoke-Docker @(
    'run', '--rm', '--network', 'none', '--read-only',
    '--tmpfs', '/tmp:rw,exec,nosuid,nodev,size=2147483648',
    '--mount', "type=volume,src=$inputVolume,dst=/inputs,readonly",
    '--mount', "type=volume,src=$($volumes.source),dst=/source,readonly",
    '--mount', "type=volume,src=$($volumes.build),dst=/build",
    '--mount', "type=volume,src=$($volumes.artifacts),dst=/artifacts",
    '--mount',
        "type=volume,src=$($parentVolumes.artifacts),dst=/parent-artifacts,readonly",
    '--mount', "type=volume,src=$toolsVolume,dst=/project,readonly",
    '--mount', "type=volume,src=$toolchain,dst=/toolchain,readonly",
    '--mount', "type=volume,src=$deps,dst=/deps,readonly",
    $image, 'bash', '-lc', "printf %s $encodedCompile|base64 -d|bash"
) 'clean-configure-full-compile-install-audit'

Write-Output (
    'E34_CLEAN_RELEASE_O2_GC_ENGINE_BUILD_COMPLETE=1 ' +
    "artifact_volume=$($volumes.artifacts) input_volume=$inputVolume " +
    'pgo=off ccache=off'
)
