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
    'tools\windows\Build-WPE2444B253NativeMediaIntermediateHoleBars.ps1'
$expectedParentSha256 =
    '9494c769f73ecf2ab9630b609fd8088062b81d09678eac7ca952818b2d2be63c'
$pinnedAppCommit = '695f34ef37fa77f969c7655b5c11535baec8ef5c'
$expectedSettingsSha256 =
    'e57144c470b8e6b134b826bc9842dc120ee5290a903a2d67cef8c367b54e0c95'

if (-not (Test-Path -LiteralPath $parent -PathType Leaf)) {
    throw "Missing B253 parent packager: $parent"
}
$parentText = [IO.File]::ReadAllText($parent)
$normalizedParentBytes = [Text.Encoding]::UTF8.GetBytes(
    $parentText.Replace("`r`n", "`n"))
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    $parentSha256 = [BitConverter]::ToString(
        $sha256.ComputeHash($normalizedParentBytes)).
        Replace('-', '').ToLowerInvariant()
}
finally { $sha256.Dispose() }
if ($parentSha256 -cne $expectedParentSha256) {
    throw "B253 parent packager fingerprint mismatch: $parentSha256"
}

$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B261YouTubeFullscreenExitPayloadBars.generated.ps1'
$text = $parentText

function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [int]$ExpectedCount = 1
    )
    $count = [Regex]::Matches(
        $script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B261 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B253' 'B261' 4
Replace-Required '[ValidateRange(253, 253)]' `
    '[ValidateRange(261, 261)]'
Replace-Required '[int]$PackageBuildId = 253,' `
    '[int]$PackageBuildId = 261,'
Replace-Required 'PackageBuildId = 253' 'PackageBuildId = 261'
Replace-Required `
    'e646c8b6db790ab2c4c87da97d30954bb6567396' `
    $pinnedAppCommit
Replace-Required `
    '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c' `
    $expectedSettingsSha256
Replace-Required 'ExpectedSettingsBytes = 4803' `
    'ExpectedSettingsBytes = 4802'

# Keep the B259 adaptive-control ownership audit unchanged. B261 adds
# the B260 fullscreen lineage, safe fullscreen exit cleanup, and production
# payload trimming without replacing any page or HTMLVideoElement control.
$nestedAnchor =
    '$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }'
$nestedYouTubeAdaptiveControlsTransform = @'
$youtubeAdaptiveControlsAudit =
    "                'BB10_YOUTUBE_PLAYER_CONTAINER_HEIGHT_B255_R1'," +
    [Environment]::NewLine +
    "                'visible-player-slot-native-underlay-e26-r5-container-height'," +
    [Environment]::NewLine +
    "                'body:not([faux-fullscreen=true]):not([shorts-player=true]) '," +
    [Environment]::NewLine +
    "                '#player-container-id{'," +
    [Environment]::NewLine +
    "                'height:56.25vw!important;'," +
    [Environment]::NewLine +
    "                'max-height:calc(100vh - 48px)!important;}'," +
    [Environment]::NewLine +
    "                '#player-container-id #player{'," +
    [Environment]::NewLine +
    "                'position:absolute!important;inset:0!important;'," +
    [Environment]::NewLine +
    "                'width:100%!important;height:100%!important;'," +
    [Environment]::NewLine +
    "                'padding-bottom:0!important;transform:none!important;'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B259_R5'," +
    [Environment]::NewLine +
    "                'youtube-ui-or-html-video-controls-b259'," +
    [Environment]::NewLine +
    "                'function installYouTubeAdaptiveVideoControls()'," +
    [Environment]::NewLine +
    "                'function youtubeOwnControlsReady()'," +
    [Environment]::NewLine +
    "                'function overlapsPlayer(node, playerRect, seekSurface)'," +
    [Environment]::NewLine +
    "                'function youtubeLargePlayButtonVisible(playerRect)'," +
    [Environment]::NewLine +
    "                `"'#movie_player .ytp-large-play-button');`"," +
    [Environment]::NewLine +
    "                'youtubeLargePlayVisible: false'," +
    [Environment]::NewLine +
    "                `"youtubeControlHostState: 'pending'`"," +
    [Environment]::NewLine +
    "                'return youtubeLargePlayVisible ||'," +
    [Environment]::NewLine +
    "                'var controlHostState ='," +
    [Environment]::NewLine +
    "                'youtubeInteractiveInPlayer'," +
    [Environment]::NewLine +
    "                'youtubeSeekInPlayer'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-controls-owner'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-control-host'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_CONTROL_HOST_SLOT_B259_R2'," +
    [Environment]::NewLine +
    "                '#player-container-id #player-control-container{'," +
    [Environment]::NewLine +
    "                'margin:0!important;overflow:hidden!important;'," +
    [Environment]::NewLine +
    "                'z-index:2!important;transform:none!important;}'," +
    [Environment]::NewLine +
    "                'ytm-custom-control,'," +
    [Environment]::NewLine +
    "                'ytm-watch-player-controls{'," +
    [Environment]::NewLine +
    "                'video.controls = false;'," +
    [Environment]::NewLine +
    "                `"video.removeAttribute('controls');`"," +
    [Environment]::NewLine +
    "                'video.controls = true;'," +
    [Environment]::NewLine +
    "                `"video.setAttribute('controls', '');`"," +
    [Environment]::NewLine +
    "                `"attributeFilter: ['controls', 'class', 'hidden',`"," +
    [Environment]::NewLine +
    "                `"'aria-hidden']`"," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_EMPTY_CONTROL_HOST_PASSTHROUGH_B259_R5'," +
    [Environment]::NewLine +
    "                'html[data-bb10-youtube-control-host='," +
    [Environment]::NewLine +
    "                `"'#player-container-id #player-control-container>' +`"," +
    [Environment]::NewLine +
    "                `"'ytm-custom-control,' +`"," +
    [Environment]::NewLine +
    "                `"'ytm-watch-player-controls{' +`"," +
    [Environment]::NewLine +
    "                `"'pointer-events:none!important;}' +`"," +
    [Environment]::NewLine +
    "                'installYouTubeAdaptiveVideoControls();',"
Replace-Required `
    "                'visible-player-slot-native-underlay-e26-r3-safe-paint'," `
    $youtubeAdaptiveControlsAudit

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
'@
Replace-Required $nestedAnchor $nestedYouTubeAdaptiveControlsTransform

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
    throw "Generated B261 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B261 YouTube fullscreen-exit/payload BAR build failed'
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
}
