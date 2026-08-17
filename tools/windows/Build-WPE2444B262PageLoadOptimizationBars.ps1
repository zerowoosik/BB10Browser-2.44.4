param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B262 remains an app-only package over the audited B253/E33 runtime. Keep a
# direct fingerprint of the B261 wrapper as a lineage witness while deriving
# from B253 so no wrapper-on-wrapper transform can silently alter the engine.
$b261Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B261YouTubeFullscreenExitPayloadBars.ps1'
$expectedB261LineageSha256 =
    '239dc581be9963a413fe4e95bcd036edc312e54d154550c7d896dde63c81c7fe'
$parent = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B253NativeMediaIntermediateHoleBars.ps1'
$expectedParentSha256 =
    '9494c769f73ecf2ab9630b609fd8088062b81d09678eac7ca952818b2d2be63c'

# B262_PIN_ANCHOR: replace this sentinel with the final 40-hex functional
# commit only after the B262 source/assets and fail-closed audit agree.
$pinnedAppCommit = 'c79950e2efb52889759614b954c137150a2bd6be'
$expectedSettingsSha256 =
    'e57144c470b8e6b134b826bc9842dc120ee5290a903a2d67cef8c367b54e0c95'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing packager lineage input: $Path"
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

$b261LineageSha256 = Get-NormalizedScriptSha256 -Path $b261Lineage
if ($b261LineageSha256 -cne $expectedB261LineageSha256) {
    throw "B261 lineage packager fingerprint mismatch: $b261LineageSha256"
}
$parentSha256 = Get-NormalizedScriptSha256 -Path $parent
if ($parentSha256 -cne $expectedParentSha256) {
    throw "B253 parent packager fingerprint mismatch: $parentSha256"
}

$parentText = [IO.File]::ReadAllText($parent)
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B262PageLoadOptimizationBars.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B262NativeMediaIntermediateHoleBars.generated.ps1'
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
        throw "B262 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B253' 'B262' 4
Replace-Required '[ValidateRange(253, 253)]' `
    '[ValidateRange(262, 262)]'
Replace-Required '[int]$PackageBuildId = 253,' `
    '[int]$PackageBuildId = 262,'
Replace-Required 'PackageBuildId = 253' 'PackageBuildId = 262'
Replace-Required `
    'e646c8b6db790ab2c4c87da97d30954bb6567396' `
    $pinnedAppCommit
Replace-Required `
    '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c' `
    $expectedSettingsSha256
Replace-Required 'ExpectedSettingsBytes = 4803' `
    'ExpectedSettingsBytes = 4802'

# Preserve the B259 page-owned/HTMLVideoElement fallback control contract.
# B260 fullscreen and B261 guarded fullscreen-exit/payload contracts are
# enforced by the common audit for BuildId 262 and later.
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
    "                'function overlapsPlayer(node, playerRect)'," +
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
    "                'var controlsDiscoveryObserver = null;'," +
    [Environment]::NewLine +
    "                'var controlsObservationRoot = null;'," +
    [Environment]::NewLine +
    "                'var controlsMutationObserverConstructor = null;'," +
    [Environment]::NewLine +
    "                'function findControlObservationRoot()'," +
    [Environment]::NewLine +
    "                'function bindControlObservationRoot()'," +
    [Environment]::NewLine +
    "                'evaluationTimer = setTimeout(evaluateControlOwner, 50);'," +
    [Environment]::NewLine +
    "                'player-root-local-plus-child-discovery'," +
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
    throw "Generated B262 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    if (-not $ValidateOnly -and
            $pinnedAppCommit -ceq '__B262_APP_COMMIT_MUST_BE_PINNED__') {
        throw (
            'B262 build is intentionally disabled until B262_PIN_ANCHOR ' +
            'is replaced with the audited functional commit'
        )
    }
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B262 page-load-optimization BAR build failed'
    }
    if ($ValidateOnly) {
        $appCommitState = if ($pinnedAppCommit -ceq
                '__B262_APP_COMMIT_MUST_BE_PINNED__') {
            'UNPINNED'
        } else {
            $pinnedAppCommit
        }
        $buildEnabled = if ($appCommitState -ceq 'UNPINNED') { 0 } else { 1 }
        Write-Output (
            "B262_STATIC_VALID=1 app_commit=$appCommitState " +
            "build_enabled=$buildEnabled " +
            'lineage=B253/E33+B259+B260+B261'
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
