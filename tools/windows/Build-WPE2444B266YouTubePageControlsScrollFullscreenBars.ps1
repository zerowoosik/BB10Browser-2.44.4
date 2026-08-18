param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B266 is an app-only package over the audited B253/E33 runtime. Fingerprint
# every recent YouTube recovery wrapper so the direct B253 derivation cannot
# silently lose the B263-B265 packaging lineage.
$b263Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B263YouTubeViewportRouteRegressionBars.ps1'
$expectedB263LineageSha256 =
    '03da97556241c93ca7a706b6150b679e86942e1ebbed690e8238fbf2d14433dd'
$b264Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B264YouTubeRecoveryFixBars.ps1'
$expectedB264LineageSha256 =
    '800ef51f1963433aee442eb1fbccaa40e1fa6c0806bfcd94bf60c0deabe2fb3f'
$b265Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B265YouTubePlayingRecoveryBars.ps1'
$expectedB265LineageSha256 =
    '06d3fa4b05599a9080fff22bc17f3bcd9e51f211fdde87a2b36cab26472902ca'
$parent = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B253NativeMediaIntermediateHoleBars.ps1'
$expectedParentSha256 =
    '9494c769f73ecf2ab9630b609fd8088062b81d09678eac7ca952818b2d2be63c'

# B266_PIN_ANCHOR: frozen functional commit containing stable inline geometry,
# partial-scroll clipping, page-owned controls/fullscreen and Debug-only
# screenshot acceptance automation.
$pinnedAppCommit = '188b97f9753a81699b58928fc6b6f772f82d61e5'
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

foreach ($lineage in @(
    [pscustomobject]@{ Name = 'B263'; Path = $b263Lineage;
        Sha256 = $expectedB263LineageSha256 },
    [pscustomobject]@{ Name = 'B264'; Path = $b264Lineage;
        Sha256 = $expectedB264LineageSha256 },
    [pscustomobject]@{ Name = 'B265'; Path = $b265Lineage;
        Sha256 = $expectedB265LineageSha256 }
)) {
    $actualSha256 = Get-NormalizedScriptSha256 -Path $lineage.Path
    if ($actualSha256 -cne $lineage.Sha256) {
        throw "$($lineage.Name) lineage packager fingerprint mismatch: $actualSha256"
    }
}
$parentSha256 = Get-NormalizedScriptSha256 -Path $parent
if ($parentSha256 -cne $expectedParentSha256) {
    throw "B253 parent packager fingerprint mismatch: $parentSha256"
}

$parentText = [IO.File]::ReadAllText($parent)
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B266YouTubePageControlsBars.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B266NativeMediaIntermediateHoleBars.generated.ps1'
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
        throw "B266 transform count mismatch expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B253' 'B266' 4
Replace-Required '[ValidateRange(253, 253)]' `
    '[ValidateRange(266, 266)]'
Replace-Required '[int]$PackageBuildId = 253,' `
    '[int]$PackageBuildId = 266,'
Replace-Required 'PackageBuildId = 253' 'PackageBuildId = 266'
Replace-Required `
    'e646c8b6db790ab2c4c87da97d30954bb6567396' `
    $pinnedAppCommit
Replace-Required `
    '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c' `
    $expectedSettingsSha256
Replace-Required 'ExpectedSettingsBytes = 4803' `
    'ExpectedSettingsBytes = 4802'

# B266_FUNCTIONAL_AUDIT_ANCHOR: the generated E33 wrapper must retain the
# playback identity, stable route geometry, partial viewport intersection,
# YouTube-owned controls/fullscreen and inline-presentation pin. The common
# Audit owns exact raw identities and native/Debug-driver semantics.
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
    "                'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1'," +
    [Environment]::NewLine +
    "                'function playerSlotIntersectsViewport(slot)'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B266_R1'," +
    [Environment]::NewLine +
    "                'stable-route-intersection-native-underlay-b266-r1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5'," +
    [Environment]::NewLine +
    "                'youtube-page-controls-only-b265-r5'," +
    [Environment]::NewLine +
    "                'function installYouTubePageOwnedControls()'," +
    [Environment]::NewLine +
    "                'controlsCreated: 0'," +
    [Environment]::NewLine +
    "                'mediaMethodCalls: 0'," +
    [Environment]::NewLine +
    "                'fullscreenMethodCalls: 0'," +
    [Environment]::NewLine +
    "                'video.controls = false;'," +
    [Environment]::NewLine +
    "                `"video.removeAttribute('controls');`"," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1'," +
    [Environment]::NewLine +
    "                'video.playsInline = true;'," +
    [Environment]::NewLine +
    "                `"video.setAttribute('playsinline', '');`"," +
    [Environment]::NewLine +
    "                `"video.setAttribute('webkit-playsinline', '');`"," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B266_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B266_R1'," +
    [Environment]::NewLine +
    "                'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1'," +
    [Environment]::NewLine +
    "                'function installYouTubeFullscreenStateSync()'," +
    [Environment]::NewLine +
    "                'function youtubeRealFullscreenElement()'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-playback-route'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-playback-kind'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-playback-id'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-player-fullscreen'," +
    [Environment]::NewLine +
    "                'data-bb10-youtube-native-video-b263'," +
    [Environment]::NewLine +
    "                'navigationAwaitingFreshMedia'," +
    [Environment]::NewLine +
    "                'installYouTubePageOwnedControls();'"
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
    throw "Generated B266 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B266 YouTube page-controls/scroll/fullscreen BAR build failed'
    }
    if ($ValidateOnly) {
        Write-Output (
            "B266_STATIC_VALID=1 app_commit=$pinnedAppCommit " +
            'build_enabled=1 identity_contract=PINNED ' +
            'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265'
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
