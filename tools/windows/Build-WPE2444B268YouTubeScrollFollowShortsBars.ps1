param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B268 is an app-only successor to the complete audited B267 package. Keep
# both recent lineage wrappers byte-frozen, then transform B266's packager to
# the B268 identity and the pinned scroll-follow/Shorts source commit.
$b267Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B267YouTubeNativePageControlsBars.ps1'
$expectedB267LineageSha256 =
    'd51ec43e06984553efa23a8660e7ea48a6e912218216e278cd6fd0adf5d099af'
$b266Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B266YouTubePageControlsScrollFullscreenBars.ps1'
$expectedB266LineageSha256 =
    '97e09df607a5466d071f3b4a79ea1d416192896f803d533085a8e575ac118511'
$pinnedAppCommit = '853592aa0b769d7332663afa55d634f83be7d527'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B268YouTubeScrollFollowShorts.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B268NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B268 lineage wrapper: $Path"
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

foreach ($lineage in @(
    [pscustomobject]@{ Name = 'B267'; Path = $b267Lineage;
        Sha256 = $expectedB267LineageSha256 },
    [pscustomobject]@{ Name = 'B266'; Path = $b266Lineage;
        Sha256 = $expectedB266LineageSha256 }
)) {
    $actualSha256 = Get-NormalizedScriptSha256 -Path $lineage.Path
    if ($actualSha256 -cne $lineage.Sha256) {
        throw "$($lineage.Name) lineage packager fingerprint mismatch: $actualSha256"
    }
}

$text = [IO.File]::ReadAllText($b266Lineage)
function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [int]$ExpectedCount = 1
    )
    $count = [Regex]::Matches(
        $script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B268 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B266' 'B268' 16
Replace-Required '[ValidateRange(266, 266)]' '[ValidateRange(268, 268)]'
Replace-Required '[int]$PackageBuildId = 266,' `
    '[int]$PackageBuildId = 268,'
Replace-Required 'PackageBuildId = 266' 'PackageBuildId = 268'
Replace-Required `
    "`$pinnedAppCommit = '188b97f9753a81699b58928fc6b6f772f82d61e5'" `
    "`$pinnedAppCommit = '$pinnedAppCommit'"

# The B268 asset retains the B267 controls/fullscreen repairs, follows fresh
# compositor geometry during physical scrolling, and leaves Shorts height to
# YouTube's own vertical player layout.
Replace-Required 'BB10_YOUTUBE_PLAYBACK_SURFACE_B268_R1' `
    'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1'
Replace-Required 'BB10_YOUTUBE_PARTIAL_VIEWPORT_B268_R1' `
    'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1'
Replace-Required 'BB10_YOUTUBE_INLINE_PLAYBACK_B268_R1' `
    'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1'
Replace-Required 'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B268_R1' `
    'BB10_YOUTUBE_PAGE_LAYOUT_OWNERSHIP_B267_R1'
Replace-Required 'stable-route-intersection-native-underlay-b266-r1' `
    'selected-flow-inline-page-fullscreen-shorts-owned-b268-r1'
Replace-Required 'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5' `
    'BB10_YOUTUBE_PAGE_CONTROLS_B267_R1'
Replace-Required 'youtube-page-controls-only-b265-r5' `
    'youtube-page-controls-only-b267-r1'
Replace-Required 'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B268_R1' `
    'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B267_R1'
Replace-Required 'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B268_R1' `
    'BB10_YOUTUBE_STALE_FAUX_EXIT_B267_R1'
Replace-Required 'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1' `
    'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_VIEWPORT_B267_R6'

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
$oldControlsFunctionMarker =
    "                'function installYouTubePageOwnedControls()',"
$newControlsFunctionMarkers =
    "                'function installYouTubePageOwnedControls()'," +
    $lineEnding +
    "                'BB10_YOUTUBE_WEBKIT_CONTROLS_EARLY_SUPPRESSION_B267_R1'," +
    $lineEnding +
    "                'BB10_YOUTUBE_WEBKIT_SHADOW_CONTROL_CSS_REMOVED_B267_R2'," +
    $lineEnding +
    "                'BB10_YOUTUBE_PAGE_FULLSCREEN_CONTROL_HOST_B267_R6'," +
    $lineEnding +
    "                'BB10_YOUTUBE_SHORTS_PAGE_HEIGHT_OWNERSHIP_B268_R1'," +
    $lineEnding +
    "                'function suppressAllPlayerVideoControls()',"
Replace-Required $oldControlsFunctionMarker $newControlsFunctionMarkers

$oldControlsCountMarker = "                'controlsCreated: 0',"
$newControlsCountMarkers =
    "                'controlsCreated: 0'," + $lineEnding +
    "                'var selectedSurfaceScope = playbackScope +'," +
    $lineEnding +
    "                'var selectedFlowSurfaceScope ='," +
    $lineEnding +
    "                'var selectedVideoScope = playbackScope +'," +
    $lineEnding +
    "                'var fullscreenRootScope ='," +
    $lineEnding +
    "                'var fauxFullscreenBodyScope ='," +
    $lineEnding +
    "                'BB10_YOUTUBE_FLOW_PRESERVING_LAYER_GEOMETRY_B267_R5'," +
    $lineEnding +
    '                `"selectedFlowSurfaceScope + '' #player{'' +`",' +
    $lineEnding +
    '                `"''position:relative!important;'' +`",' +
    $lineEnding +
    '                `"''width:100%!important;height:auto!important;'' +`",' +
    $lineEnding +
    '                `"selectedSurfaceScope + '' #movie_player,'' +`",' +
    $lineEnding +
    '                `"selectedSurfaceScope + '' .html5-video-container{'' +`",' +
    $lineEnding +
    '                `"''right:0!important;bottom:0!important;'' +`",' +
    $lineEnding +
    '                `"''width:auto!important;height:auto!important;'' +`",'
Replace-Required $oldControlsCountMarker $newControlsCountMarkers

$directory = Split-Path -Parent $generated
if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
    New-Item -ItemType Directory -Path $directory | Out-Null
}
[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B268 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B268 YouTube scroll-follow/Shorts BAR build failed'
    }
    if ($ValidateOnly) {
        Write-Output (
            "B268_STATIC_VALID=1 app_commit=$pinnedAppCommit " +
            'build_enabled=1 identity_contract=PINNED ' +
            'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267'
        )
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
    if (Test-Path -LiteralPath $nestedGenerated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $nestedGenerated
    }
}
