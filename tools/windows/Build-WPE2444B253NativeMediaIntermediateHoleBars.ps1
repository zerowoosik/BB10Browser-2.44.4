param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parent = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B244QnxMediaRendererRecreateBars.ps1'
$expectedParentSha256 =
    'e7ea9dbd3c46aca5cf678ebfdc44c319bf415f42d0a76feea0b6c49309dadd7b'
if (-not (Test-Path -LiteralPath $parent -PathType Leaf)) {
    throw "Missing E30 parent packager: $parent"
}
$parentText = [IO.File]::ReadAllText($parent)
$normalizedParentBytes = [Text.Encoding]::UTF8.GetBytes(
    $parentText.Replace("`r`n", "`n"))
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    $parentSha256 = [BitConverter]::ToString(
        $sha256.ComputeHash($normalizedParentBytes)).Replace('-', '').ToLowerInvariant()
}
finally { $sha256.Dispose() }
if ($parentSha256 -cne $expectedParentSha256) {
    throw "E30 parent packager fingerprint mismatch: $parentSha256"
}

$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B253NativeMediaIntermediateHoleBars.generated.ps1'
$text = $parentText

function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [int]$MinimumCount = 1
    )
    $count = [regex]::Matches($script:text, [regex]::Escape($Old)).Count
    if ($count -lt $MinimumCount) {
        throw "Required packager transform anchor is missing: $Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required '[ValidateRange(244, 247)]' '[ValidateRange(253, 253)]'
Replace-Required '[int]$PackageBuildId = 244,' '[int]$PackageBuildId = 253,'
Replace-Required 'E30' 'E33' 10
Replace-Required 'e30' 'e33' 10

# Build in the active E30 worktree while selecting the audited E33 artifact
# volume cloned from E32.
Replace-Required 'C:\bb10dev\BB10Browser44-E33' `
    'C:\bb10dev\BB10Browser44-E30'
Replace-Required 'E33_QNX_MEDIA_RENDERER_RECREATE_R1' `
    'E33_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_R1' 2
Replace-Required 'e33-qnx-media-renderer-recreate-r1' `
    'e33-qnx-native-media-intermediate-hole-r1' 2
Replace-Required 'e33-qnx-media-renderer-recreate' `
    'e33-qnx-native-media-intermediate-hole' 2
Replace-Required 'E33QnxMediaRendererRecreateR1' `
    'E33QnxNativeMediaIntermediateHoleR1'
Replace-Required 'QNX_MEDIA_RECREATE_E33_R1' `
    'QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1' 2
Replace-Required 'e29-qnx-media-eos-lifecycle-r1' `
    'e32-qnx-native-media-alpha-clear-r1' 2
Replace-Required `
    'e71317b4f3b6d997e7fbbebe3ee52ac4eb96d19cc3f8b9cb9f0f348588670971' `
    'b1cd7b09c04c2d15bd9915c4ec1bcf96dd15c537cfcb167b93b563e4a05232c1'

Replace-Required `
    "grep -Eq '^patch_cpp_output_sha256=[0-9a-f]{64}`$' `"`$manifest`"" `
    "grep -Fxq geometry_space=root `"`$manifest`""
Replace-Required `
    "grep -Eq '^patch_header_output_sha256=[0-9a-f]{64}`$' `"`$manifest`"" `
    "grep -Fxq intermediate_commit=transparent-clear-then-source-over `"`$manifest`""

Replace-Required 'screen-native-underlay-rgba-site' `
    'screen-composited-video-below-rgba-source-over-site' 2

$holeEnvironment =
    '    <env var="BB10_WPE_QNX_HOLE_COMPOSITION" value="$QnxHoleComposition"/>'
$mediaEnvironment = $holeEnvironment + [Environment]::NewLine +
    '    <env var="BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR" value="1"/>' +
    [Environment]::NewLine +
    '    <env var="BB10_WPE_QNX_NATIVE_MEDIA_DIAGNOSTICS" value="$diagnosticsValue"/>'
Replace-Required $holeEnvironment $mediaEnvironment

$descriptorGuard =
    "            `$descriptorText.Contains('BB10_WPE_QNX_HOLE_COMPOSITION') -or"
$mediaDescriptorGuard = $descriptorGuard + [Environment]::NewLine +
    "            `$descriptorText.Contains('BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR') -or" +
    [Environment]::NewLine +
    "            `$descriptorText.Contains('BB10_WPE_QNX_NATIVE_MEDIA_DIAGNOSTICS') -or"
Replace-Required $descriptorGuard $mediaDescriptorGuard

$finalBarAnchor = "    `$base = `$b233Inputs[`$Flavor]"
$finalBarRows =
    "    `$diagnosticsValue = if (`$Flavor -ceq 'Debug') { '1' } else { '0' }" +
    [Environment]::NewLine + $finalBarAnchor
Replace-Required $finalBarAnchor $finalBarRows

$engineMarkerAnchor =
    "        'BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1'"
$engineMarkerRows = $engineMarkerAnchor + ',' + [Environment]::NewLine +
    "        'BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1'"
Replace-Required $engineMarkerAnchor $engineMarkerRows

$appMarkerAnchor = "        'BB10_WEBCORE_NATIVE_MEDIA_HOST_E26_R1',"
$appMarkerRows = $appMarkerAnchor + [Environment]::NewLine +
    "        'BB10_QNX_MEDIA_COMPOSITED_WINDOW_B251_R1'," +
    [Environment]::NewLine +
    "        'BB10_NATIVE_PARENT_TRANSPARENT_B252_R1',"
Replace-Required $appMarkerAnchor $appMarkerRows

$provenanceAnchor = '        hole_composition = $QnxHoleComposition'
$provenanceRows = $provenanceAnchor + [Environment]::NewLine +
    "        native_media_alpha_clear = 'on-explicit-e32-retained'" +
    [Environment]::NewLine +
    "        native_media_intermediate_hole = 'root-space-clear-then-source-over-e33'" +
    [Environment]::NewLine +
    "        native_media_diagnostics = `$diagnosticsValue" +
    [Environment]::NewLine +
    "        qnx_media_window_composition = 'clear-overlay-preserve-video-b251'" +
    [Environment]::NewLine +
    "        native_parent_front_buffer = 'transparent-on-ready-b252'"
Replace-Required $provenanceAnchor $provenanceRows

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$exportPreamble = 'set -euo pipefail' + $lineEnding +
    'export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64'
$diagnosticPreamble = 'set -euo pipefail' + $lineEnding +
    "trap 'rc=`$?; echo E33_EXPORT_FAIL_line=`${LINENO}_rc=`$rc >&2; exit `$rc' ERR" +
    $lineEnding +
    'export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64'
Replace-Required $exportPreamble $diagnosticPreamble

$directory = Split-Path -Parent $generated
if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
    New-Item -ItemType Directory -Path $directory | Out-Null
}
[IO.File]::WriteAllText($generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B253 packager has $($parseErrors.Count) syntax errors"
}
if ($ValidateOnly) {
    Write-Output "B253_PACKAGER_VALID=1 generated=$generated"
    return
}

try {
    $arguments = @{
        BuildFlavor = $BuildFlavor
        AppRoot = $AppRoot
        B233Root = $B233Root
        PackageBuildId = 253
        PinnedAppCommit = 'e646c8b6db790ab2c4c87da97d30954bb6567396'
        ExpectedSettingsSha256 =
            '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c'
        ExpectedSettingsBytes = 4803
        QnxHoleComposition = 'source-over'
    }
    & $generated @arguments
    if (-not $?) {
        throw 'B253 native-media intermediate-hole BAR build failed'
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
}
