param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10'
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
finally {
    $sha256.Dispose()
}
if ($parentSha256 -cne $expectedParentSha256) {
    throw "E30 parent packager fingerprint mismatch: $parentSha256"
}

$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B251QnxCompositedMediaWindowBars.generated.ps1'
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

Replace-Required '[ValidateRange(244, 247)]' '[ValidateRange(251, 251)]'
Replace-Required '[int]$PackageBuildId = 244,' '[int]$PackageBuildId = 251,'
Replace-Required 'E30' 'E32' 10
Replace-Required 'e30' 'e32' 10

# Retain the reviewed E32 WebKit alpha-clear engine while advancing only the
# application shell to the B251 composited mm-renderer window contract.
Replace-Required 'C:\bb10dev\BB10Browser44-E32' `
    'C:\bb10dev\BB10Browser44-E30'
Replace-Required 'E32_QNX_MEDIA_RENDERER_RECREATE_R1' `
    'E32_QNX_NATIVE_MEDIA_ALPHA_CLEAR_R1' 2
Replace-Required 'e32-qnx-media-renderer-recreate-r1' `
    'e32-qnx-native-media-alpha-clear-r1' 2
Replace-Required 'e32-qnx-media-renderer-recreate' `
    'e32-qnx-native-media-alpha-clear' 2
Replace-Required 'E32QnxMediaRendererRecreateR1' `
    'E32QnxNativeMediaAlphaClearR1'
Replace-Required 'QNX_MEDIA_RECREATE_E32_R1' `
    'QNX_NATIVE_MEDIA_ALPHA_CLEAR_E32_R1' 2
Replace-Required 'e29-qnx-media-eos-lifecycle-r1' `
    'e31-qnx-media-eos-lifetime-r1' 2
Replace-Required `
    'e71317b4f3b6d997e7fbbebe3ee52ac4eb96d19cc3f8b9cb9f0f348588670971' `
    '6418ec057a8099c378f0391089ef4dc4a68dd90cac5b74434727b54f4ba4b133'

Replace-Required `
    "grep -Eq '^patch_header_output_sha256=[0-9a-f]{64}`$' `"`$manifest`"" `
    "grep -Fxq changed_translation_unit=Source/WebKit/Shared/CoordinatedGraphics/threadedcompositor/ThreadedCompositor.cpp `"`$manifest`""

Replace-Required 'screen-native-underlay-rgba-site' `
    'screen-composited-video-below-rgba-source-over-site' 2

$holeEnvironment =
    '    <env var="BB10_WPE_QNX_HOLE_COMPOSITION" value="$QnxHoleComposition"/>'
$alphaEnvironment = $holeEnvironment + [Environment]::NewLine +
    '    <env var="BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR" value="1"/>'
Replace-Required $holeEnvironment $alphaEnvironment

$descriptorGuard =
    "            `$descriptorText.Contains('BB10_WPE_QNX_HOLE_COMPOSITION') -or"
$alphaDescriptorGuard = $descriptorGuard + [Environment]::NewLine +
    "            `$descriptorText.Contains('BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR') -or"
Replace-Required $descriptorGuard $alphaDescriptorGuard

$appMarkerAnchor = "        'BB10_WEBCORE_NATIVE_MEDIA_HOST_E26_R1',"
$appMarkerRows = $appMarkerAnchor + [Environment]::NewLine +
    "        'BB10_QNX_MEDIA_COMPOSITED_WINDOW_B251_R1',"
Replace-Required $appMarkerAnchor $appMarkerRows

$provenanceAnchor = '        hole_composition = $QnxHoleComposition'
$provenanceRows = $provenanceAnchor + [Environment]::NewLine +
    "        native_media_alpha_clear = 'on-explicit-e32'" +
    [Environment]::NewLine +
    "        qnx_media_window_composition = 'clear-overlay-preserve-video-b251'"
Replace-Required $provenanceAnchor $provenanceRows

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$exportPreamble = 'set -euo pipefail' + $lineEnding +
    'export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64'
$diagnosticPreamble = 'set -euo pipefail' + $lineEnding +
    "trap 'rc=`$?; echo E32_EXPORT_FAIL_line=`${LINENO}_rc=`$rc >&2; exit `$rc' ERR" +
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
    throw "Generated B251 packager has $($parseErrors.Count) syntax errors"
}

try {
    $arguments = @{
        BuildFlavor = $BuildFlavor
        AppRoot = $AppRoot
        B233Root = $B233Root
        PackageBuildId = 251
        PinnedAppCommit = 'b19cebac2ff1906973c712f0736de4872d64b08f'
        ExpectedSettingsSha256 =
            '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c'
        ExpectedSettingsBytes = 4803
        QnxHoleComposition = 'source-over'
    }
    & $generated @arguments
    if (-not $?) {
        throw 'B251 E32 composited media-window BAR build failed'
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
}
