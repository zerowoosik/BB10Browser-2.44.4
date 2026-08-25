param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B269 is an app-only successor to the complete audited B268 package. Keep
# B268 and its B266 functional parent byte-frozen, then transform B266's
# packager to the pinned Shorts viewport-contain/swipe source commit.
$b268Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B268YouTubeScrollFollowShortsBars.ps1'
$expectedB268LineageSha256 =
    '6ea8cc1973a55a94606271e01e3a6412c752d9782171d60fb9dfe200d60f389a'
$b266Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B266YouTubePageControlsScrollFullscreenBars.ps1'
$expectedB266LineageSha256 =
    '97e09df607a5466d071f3b4a79ea1d416192896f803d533085a8e575ac118511'
$pinnedAppCommit = 'bdb68be84ea90aa5f521514a4cc99b7c556bcd27'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B269YouTubeShortsViewportSwipe.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B269NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B269 lineage wrapper: $Path"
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
    [pscustomobject]@{ Name = 'B268'; Path = $b268Lineage;
        Sha256 = $expectedB268LineageSha256 },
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
        throw "B269 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B266' 'B269' 16
Replace-Required '[ValidateRange(266, 266)]' '[ValidateRange(269, 269)]'
Replace-Required '[int]$PackageBuildId = 266,' `
    '[int]$PackageBuildId = 269,'
Replace-Required 'PackageBuildId = 266' 'PackageBuildId = 269'
Replace-Required `
    "`$pinnedAppCommit = '188b97f9753a81699b58928fc6b6f772f82d61e5'" `
    "`$pinnedAppCommit = '$pinnedAppCommit'"

# The B269 asset retains B267 page-owned controls/fullscreen and B268 fresh
# native-plane scroll following. It clears only the decorative Shorts item
# poster; the decoder aspect-contains the native plane in the visible viewport.
# A clearly vertical raw TouchEvent slide is claimed before the incompatible
# carousel recognizer, then mapped to YouTube's existing hidden accessibility
# previous/next button; taps and non-vertical gestures remain page-owned.
Replace-Required 'BB10_YOUTUBE_PLAYBACK_SURFACE_B269_R1' `
    'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1'
Replace-Required 'BB10_YOUTUBE_PARTIAL_VIEWPORT_B269_R1' `
    'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1'
Replace-Required 'BB10_YOUTUBE_INLINE_PLAYBACK_B269_R1' `
    'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1'
Replace-Required 'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B269_R1' `
    'BB10_YOUTUBE_PAGE_LAYOUT_OWNERSHIP_B267_R1'
Replace-Required 'stable-route-intersection-native-underlay-b266-r1' `
    'selected-flow-inline-page-fullscreen-shorts-intrinsic-visible-contain-swipe-b269-r2'
Replace-Required 'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5' `
    'BB10_YOUTUBE_PAGE_CONTROLS_B267_R1'
Replace-Required 'youtube-page-controls-only-b265-r5' `
    'youtube-page-controls-only-b267-r1'
Replace-Required 'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B269_R1' `
    'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B267_R1'
Replace-Required 'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B269_R1' `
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
    "                'BB10_YOUTUBE_SHORTS_CAROUSEL_BACKGROUND_CLEAR_B269_R1'," +
    $lineEnding +
    "                'BB10_YOUTUBE_SHORTS_FULL_HOLE_B269_R2'," +
    $lineEnding +
    "                'BB10_YOUTUBE_SHORTS_PAGE_NAV_GESTURE_B269_R4'," +
    $lineEnding +
    "                'function installYouTubeShortsPageNavigationFallback()'," +
    $lineEnding +
    "                'installYouTubeShortsPageNavigationFallback()'," +
    $lineEnding +
    "                '.ytShortsCarouselShortsA11yNavButton'," +
    $lineEnding +
    "                'clear-vertical-swipe-youtube-a11y-nav-command'," +
    $lineEnding +
    "                'function stopIncompatiblePageGesture(event)'," +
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
    "                'var shortsCarouselScope ='," +
    $lineEnding +
    "                'var fullscreenRootScope ='," +
    $lineEnding +
    "                'var fauxFullscreenBodyScope ='," +
    $lineEnding +
    "                'BB10_YOUTUBE_FLOW_PRESERVING_LAYER_GEOMETRY_B267_R5'," +
    $lineEnding +
    "                '.ytShortsCarouselCarouselItem.carousel-item'," +
    $lineEnding +
    "                'object-fit:fill!important;'," +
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
    throw "Generated B269 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B269 YouTube Shorts viewport/swipe BAR build failed'
    }
    if ($ValidateOnly) {
        Write-Output (
            "B269_STATIC_VALID=1 app_commit=$pinnedAppCommit " +
            'build_enabled=1 identity_contract=PINNED ' +
            'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268'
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
