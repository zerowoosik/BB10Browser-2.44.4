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
$pinnedAppCommit = '30884ed57ee5490a53c8212d4a219524da3c318b'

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
    '.device\Build-WPE2444B257YouTubePlayerApiControlsBars.generated.ps1'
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
        throw "B257 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B253' 'B257' 4
Replace-Required '[ValidateRange(253, 253)]' `
    '[ValidateRange(257, 257)]'
Replace-Required '[int]$PackageBuildId = 253,' `
    '[int]$PackageBuildId = 257,'
Replace-Required 'PackageBuildId = 253' 'PackageBuildId = 257'
Replace-Required `
    'e646c8b6db790ab2c4c87da97d30954bb6567396' `
    $pinnedAppCommit
$nestedAnchor =
    '$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }'
$nestedYouTubeControlsTransform = @'
$youtubeControlsAudit =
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
    "                'BB10_YOUTUBE_PLAYER_API_CONTROLS_B257_R1'," +
    [Environment]::NewLine +
    "                'youtube-player-api-dom-controls-b257'," +
    [Environment]::NewLine +
    "                'function installYouTubeCompatibilityControls()'," +
    [Environment]::NewLine +
    "                'function playerApi()'," +
    [Environment]::NewLine +
    "                'player.playVideo();'," +
    [Environment]::NewLine +
    "                'player.pauseVideo();'," +
    [Environment]::NewLine +
    "                'player.seekTo(ratio * duration, true);'," +
    [Environment]::NewLine +
    "                '__bb10_youtube_compat_controls'," +
    [Environment]::NewLine +
    "                'bindControlTap(centerButton, togglePlayback, false);',"
Replace-Required `
    "                'visible-player-slot-native-underlay-e26-r3-safe-paint'," `
    $youtubeControlsAudit

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
'@
Replace-Required $nestedAnchor $nestedYouTubeControlsTransform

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
    throw "Generated B257 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B257 YouTube player-API controls BAR build failed'
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
}
