param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B270 keeps the audited B269 YouTube/Telegram/Slack compatibility lineage
# byte-frozen and changes only the pinned app source: remove the failed JSC
# sampling-profiler path and align fallback prepaint tiers with production.
# A narrow Naver nudge-SDK candidate was device-tested and intentionally
# rejected, so the previously validated site filter remains byte-identical.
$b269Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B269YouTubeShortsViewportSwipeBars.ps1'
$expectedB269LineageSha256 =
    '2bccff792ee6f129d465ddc18694df33b2a7e4d22e3b144f739e56d57f44cdc0'
$pinnedAppCommit = '419dbee6a206b00be367cbc2c78c8ee36575d04e'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B270NaverStartupCleanup.generated.ps1'
$innerGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B270YouTubeShortsViewportSwipe.inner.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B270NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B270 lineage wrapper: $Path"
    }
    $sourceText = [IO.File]::ReadAllText($Path)
    $sourceBytes = [Text.Encoding]::UTF8.GetBytes(
        $sourceText.Replace("`r`n", "`n"))
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString(
            $algorithm.ComputeHash($sourceBytes))).Replace(
                '-', '').ToLowerInvariant()
    }
    finally { $algorithm.Dispose() }
}

$actualB269LineageSha256 =
    Get-NormalizedScriptSha256 -Path $b269Lineage
if ($actualB269LineageSha256 -cne $expectedB269LineageSha256) {
    throw "B269 lineage packager fingerprint mismatch: $actualB269LineageSha256"
}

$text = [IO.File]::ReadAllText($b269Lineage)
function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [int]$ExpectedCount = 1
    )
    $count = [Regex]::Matches(
        $script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B270 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required `
    "`$pinnedAppCommit = '0654a0b531a773008b1005e5e3ac3c239adac344'" `
    "`$pinnedAppCommit = '$pinnedAppCommit'"
Replace-Required `
    '.device\Build-WPE2444B269YouTubeShortsViewportSwipe.generated.ps1' `
    '.device\Build-WPE2444B270YouTubeShortsViewportSwipe.inner.generated.ps1'
Replace-Required `
    '.device\Build-WPE2444B269NativeMediaIntermediateHoleBars.generated.ps1' `
    '.device\Build-WPE2444B270NativeMediaIntermediateHoleBars.generated.ps1'
Replace-Required 'Replace-Required ''B266'' ''B269'' 16' `
    'Replace-Required ''B266'' ''B270'' 16'
Replace-Required '[ValidateRange(269, 269)]' '[ValidateRange(270, 270)]'
Replace-Required '[int]$PackageBuildId = 269,' `
    '[int]$PackageBuildId = 270,'
Replace-Required 'PackageBuildId = 269' 'PackageBuildId = 270'
$settingsIdentityTransform = @'
Replace-Required `
    'e57144c470b8e6b134b826bc9842dc120ee5290a903a2d67cef8c367b54e0c95' `
    'c5a4ba730f7db71184eb5a072555153139fa1ffe56982d6ecf5b3584cd086886'
Replace-Required 'ExpectedSettingsBytes = 4802' `
    'ExpectedSettingsBytes = 4780'

# The B269 asset retains B267 page-owned controls/fullscreen and B268 fresh
'@
Replace-Required `
    '# The B269 asset retains B267 page-owned controls/fullscreen and B268 fresh' `
    $settingsIdentityTransform

# These are transformation anchors created when the frozen B266 packager
# renames its own contract labels. The packaged source continues to require
# the already device-proven B267/B269 functional markers.
foreach ($anchor in @(
    'BB10_YOUTUBE_PLAYBACK_SURFACE',
    'BB10_YOUTUBE_PARTIAL_VIEWPORT',
    'BB10_YOUTUBE_INLINE_PLAYBACK',
    'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY',
    'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC',
    'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN'
)) {
    Replace-Required ($anchor + '_B269_R1') ($anchor + '_B270_R1')
}
Replace-Required 'Generated B269 wrapper' 'Generated B270 wrapper'
Replace-Required 'B269 YouTube Shorts viewport/swipe BAR build failed' `
    'B270 Naver startup cleanup BAR build failed'
Replace-Required 'B269_STATIC_VALID=1' 'B270_STATIC_VALID=1'

$generatedDirectory = Split-Path -Parent $generated
if (-not (Test-Path -LiteralPath $generatedDirectory -PathType Container)) {
    New-Item -ItemType Directory -Path $generatedDirectory -Force |
        Out-Null
}
[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B270 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B270 Naver startup cleanup BAR build failed'
    }
    if ($ValidateOnly) {
        Write-Output (
            "B270_STATIC_VALID=1 app_commit=$pinnedAppCommit " +
            'build_enabled=1 identity_contract=PINNED ' +
            'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268+B269'
        )
    }
}
finally {
    foreach ($temporaryPath in @(
        $generated,
        $innerGenerated,
        $nestedGenerated
    )) {
        if (Test-Path -LiteralPath $temporaryPath -PathType Leaf) {
            Remove-Item -Force -LiteralPath $temporaryPath
        }
    }
}
