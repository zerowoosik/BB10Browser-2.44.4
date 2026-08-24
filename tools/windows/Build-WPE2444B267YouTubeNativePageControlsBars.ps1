param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B267 is an app-only successor to the complete audited B266 package. Keep the
# B266 wrapper byte-frozen, then transform only its build identity, frozen app
# commit and YouTube policy marker list.
$b266Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B266YouTubePageControlsScrollFullscreenBars.ps1'
$expectedB266LineageSha256 =
    '97e09df607a5466d071f3b4a79ea1d416192896f803d533085a8e575ac118511'
$pinnedAppCommit = '0e8d63607d1a3b2ce5b1fbf992482b5561e95600'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B267YouTubeNativePageControls.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B267NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B266 lineage wrapper: $Path"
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

$b266LineageSha256 = Get-NormalizedScriptSha256 -Path $b266Lineage
if ($b266LineageSha256 -cne $expectedB266LineageSha256) {
    throw "B266 lineage packager fingerprint mismatch: $b266LineageSha256"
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
        throw "B267 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B266' 'B267' 16
Replace-Required '[ValidateRange(266, 266)]' '[ValidateRange(267, 267)]'
Replace-Required '[int]$PackageBuildId = 266,' `
    '[int]$PackageBuildId = 267,'
Replace-Required 'PackageBuildId = 266' 'PackageBuildId = 267'
Replace-Required `
    "`$pinnedAppCommit = '188b97f9753a81699b58928fc6b6f772f82d61e5'" `
    "`$pinnedAppCommit = '$pinnedAppCommit'"

# The B267 asset deliberately retains B266's route/intersection/inline
# primitives while replacing only layout, controls and fullscreen-exit policy.
Replace-Required 'BB10_YOUTUBE_PLAYBACK_SURFACE_B267_R1' `
    'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1'
Replace-Required 'BB10_YOUTUBE_PARTIAL_VIEWPORT_B267_R1' `
    'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1'
Replace-Required 'BB10_YOUTUBE_INLINE_PLAYBACK_B267_R1' `
    'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1'
Replace-Required 'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B267_R1' `
    'BB10_YOUTUBE_PAGE_LAYOUT_OWNERSHIP_B267_R1'
Replace-Required 'stable-route-intersection-native-underlay-b266-r1' `
    'selected-flow-inline-page-fullscreen-owned-b267-r6'
Replace-Required 'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5' `
    'BB10_YOUTUBE_PAGE_CONTROLS_B267_R1'
Replace-Required 'youtube-page-controls-only-b265-r5' `
    'youtube-page-controls-only-b267-r1'
Replace-Required 'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B267_R1' `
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
    "                'function suppressAllPlayerVideoControls()',"
Replace-Required $oldControlsFunctionMarker $newControlsFunctionMarkers

$oldControlsCountMarker = "                'controlsCreated: 0',"
$newControlsCountMarkers =
    "                'controlsCreated: 0'," + $lineEnding +
    "                'var selectedSurfaceScope = playbackScope +'," +
    $lineEnding +
    "                'var selectedVideoScope = playbackScope +'," +
    $lineEnding +
    "                'var fullscreenRootScope ='," +
    $lineEnding +
    "                'var fauxFullscreenBodyScope ='," +
    $lineEnding +
    "                'BB10_YOUTUBE_FLOW_PRESERVING_LAYER_GEOMETRY_B267_R5'," +
    $lineEnding +
    '                `"selectedSurfaceScope + '' #player{'' +`",' +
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
    throw "Generated B267 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B267 YouTube native/page-controls BAR build failed'
    }
    if ($ValidateOnly) {
        Write-Output (
            "B267_STATIC_VALID=1 app_commit=$pinnedAppCommit " +
            'build_enabled=1 identity_contract=PINNED ' +
            'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266'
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
