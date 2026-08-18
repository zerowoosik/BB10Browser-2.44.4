param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B264 remains an app-only package over the audited B253/E33 runtime. Keep a
# direct fingerprint of the complete B263 packager as the app-lineage witness
# while deriving from B253 so neither the engine nor B263 contracts can drift.
$b263Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B263YouTubeViewportRouteRegressionBars.ps1'
$expectedB263LineageSha256 =
    '03da97556241c93ca7a706b6150b679e86942e1ebbed690e8238fbf2d14433dd'
$parent = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B253NativeMediaIntermediateHoleBars.ps1'
$expectedParentSha256 =
    '9494c769f73ecf2ab9630b609fd8088062b81d09678eac7ca952818b2d2be63c'

# B264_PIN_ANCHOR: the functional app tree is frozen independently from this
# packager. Keep the sentinel comparisons below so an accidentally reverted
# pin still disables real BAR generation.
$pinnedAppCommit = '4f38855146cc6645b925e0c7ab24a66190e87c13'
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

$b263LineageSha256 = Get-NormalizedScriptSha256 -Path $b263Lineage
if ($b263LineageSha256 -cne $expectedB263LineageSha256) {
    throw "B263 lineage packager fingerprint mismatch: $b263LineageSha256"
}
$parentSha256 = Get-NormalizedScriptSha256 -Path $parent
if ($parentSha256 -cne $expectedParentSha256) {
    throw "B253 parent packager fingerprint mismatch: $parentSha256"
}

$parentText = [IO.File]::ReadAllText($parent)
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B264YouTubeRecoveryFixBars.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B264NativeMediaIntermediateHoleBars.generated.ps1'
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
        throw "B264 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B253' 'B264' 4
Replace-Required '[ValidateRange(253, 253)]' `
    '[ValidateRange(264, 264)]'
Replace-Required '[int]$PackageBuildId = 253,' `
    '[int]$PackageBuildId = 264,'
Replace-Required 'PackageBuildId = 253' 'PackageBuildId = 264'
Replace-Required `
    'e646c8b6db790ab2c4c87da97d30954bb6567396' `
    $pinnedAppCommit
Replace-Required `
    '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c' `
    $expectedSettingsSha256
Replace-Required 'ExpectedSettingsBytes = 4803' `
    'ExpectedSettingsBytes = 4802'

# B264_FUNCTIONAL_AUDIT_ANCHOR: the generated E33 wrapper must retain the
# complete B263 playback-route/surface marker set plus the minimal B264
# same-identity cold-hydration evidence. The common Audit owns the exact raw
# asset/main identities and the native recovery state-machine contracts.
$nestedAnchor =
    '$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }'
$nestedYouTubeRecoveryAuditTransform = @'
$legacyYouTubeGlobalStyleAudit =
    "                'visible-player-slot-native-underlay-e26-r3-safe-paint'," +
    [Environment]::NewLine +
    "                '#movie_player.playing-mode .ytp-cued-thumbnail-overlay'," +
    [Environment]::NewLine +
    "                'background-image:none!important;'"
$youtubeRecoveryAudit =
    "                'BB10_YOUTUBE_HOST_NORMALIZATION_B263_R1'," +
    [Environment]::NewLine +
    "                'function youtubeDocumentHostName(value)'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PLAYBACK_IDENTITY_B263_R1'," +
    [Environment]::NewLine +
    "                'function youtubePlaybackVideoId(value)'," +
    [Environment]::NewLine +
    "                'function youtubePlaybackQueryValue(name)'," +
    [Environment]::NewLine +
    "                'function youtubePlaybackIdentity()'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PLAYBACK_SURFACE_B263_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_ROUTE_EXIT_STALE_FAUX_B263_R1'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-playback-route'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-playback-kind'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-playback-id'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-player-viewport'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-player-fullscreen'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-player-surface-b263'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-native-video-b263'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-flow-surface-b263'," +
    [Environment]::NewLine +
    "                'navigationAwaitingFreshMedia'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B263_R1'," +
    [Environment]::NewLine +
    "                'function installYouTubeAdaptiveVideoControls()'," +
    [Environment]::NewLine +
    "                'function youtubeOwnControlsReady()'," +
    [Environment]::NewLine +
    "                'function inspectControlTree(root, result, visited)'," +
    [Environment]::NewLine +
    "                'function overlapsPlayer(node, playerRect)'," +
    [Environment]::NewLine +
    "                'fallbackGraceMs: 250'," +
    [Environment]::NewLine +
    "                'video.controls = false;'," +
    [Environment]::NewLine +
    "                `"video.removeAttribute('controls');`"," +
    [Environment]::NewLine +
    "                'video.controls = true;'," +
    [Environment]::NewLine +
    "                `"video.setAttribute('controls', '');`"," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_SELECTED_SURFACE_CSS_B263_R1'," +
    [Environment]::NewLine +
    "                'selected-playback-route-root-viewport-native-underlay-b263'," +
    [Environment]::NewLine +
    "                'active-route-youtube-ui-or-html-video-controls-b263'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1'," +
    [Environment]::NewLine +
    "                'function installYouTubeFullscreenStateSync()'," +
    [Environment]::NewLine +
    "                'function youtubeRealFullscreenElement()'," +
    [Environment]::NewLine +
    "                'function handleFullscreenChange()'," +
    [Environment]::NewLine +
    "                'installYouTubeAdaptiveVideoControls();'," +
    [Environment]::NewLine +
    "                'Same-ID cold hydration follows this evidence.'," +
    [Environment]::NewLine +
    "                'function freshMediaCandidateReady(routeKey, video)'," +
    [Environment]::NewLine +
    "                'playerVideoMediaEpoch(video) >'"
Replace-Required `
    $legacyYouTubeGlobalStyleAudit `
    $youtubeRecoveryAudit

$lineEnding = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
'@
Replace-Required $nestedAnchor $nestedYouTubeRecoveryAuditTransform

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
    throw "Generated B264 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    if (-not $ValidateOnly -and
            $pinnedAppCommit -ceq '__B264_APP_COMMIT_MUST_BE_PINNED__') {
        throw (
            'B264 build is intentionally disabled until B264_PIN_ANCHOR ' +
            'and the exact Audit identities are frozen'
        )
    }
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B264 YouTube recovery-fix BAR build failed'
    }
    if ($ValidateOnly) {
        $appCommitState = if ($pinnedAppCommit -ceq
                '__B264_APP_COMMIT_MUST_BE_PINNED__') {
            'UNPINNED'
        } else {
            $pinnedAppCommit
        }
        $buildEnabled = if ($appCommitState -ceq 'UNPINNED') { 0 } else { 1 }
        $identityContract = if ($buildEnabled) { 'PINNED' } else {
            'AWAITING_FREEZE'
        }
        Write-Output (
            "B264_STATIC_VALID=1 app_commit=$appCommitState " +
            "build_enabled=$buildEnabled " +
            "identity_contract=$identityContract " +
            'lineage=B253/E33+B259+B260+B261+B262+B263'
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
