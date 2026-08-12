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
    '.device\Build-WPE2444B249QnxRgbxSourceColorBars.generated.ps1'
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

Replace-Required '[ValidateRange(244, 247)]' '[ValidateRange(249, 249)]'
Replace-Required '[int]$PackageBuildId = 244,' '[int]$PackageBuildId = 249,'
Replace-Required 'E30' 'E31' 10
Replace-Required 'e30' 'e31' 10

# Keep the reviewed application worktree while selecting the E31 engine
# artifacts that contain the EOS lifetime fix.
Replace-Required 'C:\bb10dev\BB10Browser44-E31' `
    'C:\bb10dev\BB10Browser44-E30'
Replace-Required 'E31_QNX_MEDIA_RENDERER_RECREATE_R1' `
    'E31_QNX_MEDIA_EOS_LIFETIME_R1' 2
Replace-Required 'e31-qnx-media-renderer-recreate-r1' `
    'e31-qnx-media-eos-lifetime-r1' 2
Replace-Required 'e31-qnx-media-renderer-recreate' `
    'e31-qnx-media-eos-lifetime' 2
Replace-Required 'E31QnxMediaRendererRecreateR1' `
    'E31QnxMediaEOSLifetimeR1'
Replace-Required 'QNX_MEDIA_RECREATE_E31_R1' `
    'QNX_MEDIA_EOS_LIFETIME_E31_R1' 2
Replace-Required 'e29-qnx-media-eos-lifecycle-r1' `
    'e30-qnx-media-renderer-recreate-r1' 2
Replace-Required `
    'e71317b4f3b6d997e7fbbebe3ee52ac4eb96d19cc3f8b9cb9f0f348588670971' `
    '759ffdd4d07d38a4cd88b6fc5a180b691441f33db4728ce44c80b27e60b20ea9'

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$exportPreamble = 'set -euo pipefail' + $lineEnding +
    'export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64'
$diagnosticPreamble = 'set -euo pipefail' + $lineEnding +
    "trap 'rc=`$?; echo E31_EXPORT_FAIL_line=`${LINENO}_rc=`$rc >&2; exit `$rc' ERR" +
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
    throw "Generated B249 packager has $($parseErrors.Count) syntax errors"
}

try {
    $arguments = @{
        BuildFlavor = $BuildFlavor
        AppRoot = $AppRoot
        B233Root = $B233Root
        PackageBuildId = 249
        PinnedAppCommit = 'ef24947ccee18f9a0f8e717af6f43cff750270a2'
        ExpectedSettingsSha256 =
            '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c'
        ExpectedSettingsBytes = 4803
        QnxHoleComposition = 'source-color'
    }
    & $generated @arguments
    if (-not $?) {
        throw 'B249 E31 RGBX source-color BAR build failed'
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
}
