param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$startTemplate = Join-Path $AppRoot `
    'e19-start-b216-youtube-test.generated.ps1'
$observerTemplate = Join-Path $AppRoot `
    'e19-observe-b216-youtube-case.generated.ps1'
$startOutput = Join-Path $AppRoot `
    'e20-start-b217-youtube-test.generated.ps1'
$observerOutput = Join-Path $AppRoot `
    'e20-observe-b217-youtube-case.generated.ps1'
$expectedStartSha256 =
    '202833bf2a6ed697a0d0e99fb5626b2ad0d8495b0ab0faf46857a0d67748a6c1'
$expectedObserverSha256 =
    'f6d6378e7c623ae78212ced549f898f436fed14b5d955e8b4b58ee582a607090'
$expectedSettingsSha256 =
    'b3bb08b8f83a3a00227d4ccd4ebf9387f4dc2886434da9f1da8e35241bd6a78e'
$featureRank = 'avdec_vp8:NONE,avdec_vp9:NONE,avdec_av1:NONE'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Read-VerifiedTemplate {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$ExpectedSha256
    )
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B216 YouTube template: $Path"
    }
    $actualSha256 = Get-LowerSha256 $Path
    if ($actualSha256 -cne $ExpectedSha256) {
        throw "Unexpected B216 YouTube template hash: $actualSha256"
    }
    return [IO.File]::ReadAllText($Path).Replace("`r`n", "`n")
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][ref]$Text,
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $count = [Regex]::Matches($Text.Value, [Regex]::Escape($Old)).Count
    if ($count -ne 1) {
        throw "B217 YouTube anchor mismatch label=$Label count=$count"
    }
    $Text.Value = $Text.Value.Replace($Old, $New)
}

function Convert-CommonMarkers {
    param([Parameter(Mandatory = $true)][string]$Text)
    $converted = $Text.Replace('B216', 'B217')
    $converted = $converted.Replace('b216', 'b217')
    $converted = $converted.Replace('e19-b217-youtube', 'e20-b217-youtube')
    $converted = $converted.Replace('wpe2444-e19-b217-youtube',
        'wpe2444-e20-b217-youtube')
    $converted = $converted.Replace('E19_B217_YOUTUBE', 'E20_B217_YOUTUBE')
    return $converted
}

$startText = Convert-CommonMarkers (
    Read-VerifiedTemplate $startTemplate $expectedStartSha256)
Replace-Exact ([ref]$startText) `
    '81cee01f71263ea4d639913a87b6ae465964ea5255f07533686386855e8e395c' `
    $expectedSettingsSha256 'start settings hash'
Replace-Exact ([ref]$startText) 'build_id = 216' 'build_id = 217' `
    'start build ID'

$oldReplacementAnchor = @'
    [pscustomobject]@{ key = 'media-video-frame-coalescing'; value = $FrameCoalescing },
    [pscustomobject]@{ key = 'upload-band-kb'; value = '512' },
'@
$newReplacementAnchor = @'
    [pscustomobject]@{ key = 'media-video-frame-coalescing'; value = $FrameCoalescing },
    [pscustomobject]@{ key = 'media-video-codec-policy'; value = 'h264-only' },
    [pscustomobject]@{ key = 'upload-band-kb'; value = '512' },
'@
Replace-Exact ([ref]$startText) $oldReplacementAnchor $newReplacementAnchor `
    'start codec replacement'
Replace-Exact ([ref]$startText) `
    'media-video-frame-ms|media-video-frame-coalescing|upload-band-kb' `
    'media-video-frame-ms|media-video-frame-coalescing|media-video-codec-policy|upload-band-kb' `
    'baseline settings grep'
Replace-Exact ([ref]$startText) `
    "tail -n 1200 `$deviceAppRoot/data/logs/debug.log 2>/dev/null | grep -E 'GATE8_JSC_(JIT|LLINT_ICS)' | tail -n 12 || true" `
    "tail -n 1200 `$deviceRoot/debug.log 2>/dev/null | grep -E 'GATE8_JSC_(JIT|LLINT_ICS)|GATE10_MEDIA_CODEC_POLICY|GATE10_GSTREAMER_DOM' | tail -n 20 || true" `
    'codec startup log'

$oldLaunchContract = @'
        $baselineText -notmatch (
            'media-video-frame-coalescing=' +
            [Regex]::Escape($FrameCoalescing) + '(?:\s|$)') -or
        $baselineText -notmatch 'upload-band-kb=512' -or
'@
$newLaunchContract = @"
        `$baselineText -notmatch (
            'media-video-frame-coalescing=' +
            [Regex]::Escape(`$FrameCoalescing) + '(?:\s|`$)') -or
        `$baselineText -notmatch 'media-video-codec-policy=h264-only' -or
        `$baselineText -notmatch 'GATE10_MEDIA_CODEC_POLICY policy=h264-only' -or
        `$baselineText -notmatch [Regex]::Escape('$featureRank') -or
        `$baselineText -notmatch 'upload-band-kb=512' -or
"@
Replace-Exact ([ref]$startText) $oldLaunchContract $newLaunchContract `
    'start codec launch contract'

$oldArmedAnchor = @'
    media_video_frame_coalescing = $FrameCoalescing
    upload_band_kb = 512
'@
$newArmedAnchor = @"
    media_video_frame_coalescing = `$FrameCoalescing
    codec_policy = 'h264-only'
    gstreamer_feature_rank = '$featureRank'
    upload_band_kb = 512
"@
Replace-Exact ([ref]$startText) $oldArmedAnchor $newArmedAnchor `
    'armed codec contract'

$observerText = Convert-CommonMarkers (
    Read-VerifiedTemplate $observerTemplate $expectedObserverSha256)
Replace-Exact ([ref]$observerText) 'build_id -ne 216' `
    'build_id -ne 217' 'observer build ID check'
Replace-Exact ([ref]$observerText) 'build_id = 216' `
    'build_id = 217' 'observer build ID output'

$oldArmedCheck = @'
        [int]$armed.build_id -ne 217 -or
        "$($armed.result_dir)" -cne $resultDir) {
'@
$newArmedCheck = @"
        [int]`$armed.build_id -ne 217 -or
        "`$(`$armed.codec_policy)" -cne 'h264-only' -or
        "`$(`$armed.gstreamer_feature_rank)" -cne '$featureRank' -or
        "`$(`$armed.result_dir)" -cne `$resultDir) {
"@
Replace-Exact ([ref]$observerText) $oldArmedCheck $newArmedCheck `
    'observer armed codec contract'

$oldSummaryAnchor = @'
    media_video_frame_coalescing = "$($armed.media_video_frame_coalescing)"
    observed_ui_pids = @($uiPids | Sort-Object)
'@
$newSummaryAnchor = @'
    media_video_frame_coalescing = "$($armed.media_video_frame_coalescing)"
    codec_policy = "$($armed.codec_policy)"
    gstreamer_feature_rank = "$($armed.gstreamer_feature_rank)"
    observed_ui_pids = @($uiPids | Sort-Object)
'@
Replace-Exact ([ref]$observerText) $oldSummaryAnchor $newSummaryAnchor `
    'observer summary codec contract'

foreach ($required in @(
    '.device\e20-b217-youtube-',
    "schema = 'wpe2444-e20-b217-youtube-test-v1'",
    'build_id = 217',
    'media-video-codec-policy',
    $featureRank,
    'E20_B217_YOUTUBE_TEST_ARMED=1'
)) {
    if (-not $startText.Contains($required)) {
        throw "B217 start marker missing: $required"
    }
}
foreach ($required in @(
    "Where-Object { `$_.Name -like 'e20-b217-youtube-*' }",
    "schema = 'wpe2444-e20-b217-youtube-playback-observation-v2'",
    'build_id = 217',
    'codec_policy = "$($armed.codec_policy)"'
)) {
    if (-not $observerText.Contains($required)) {
        throw "B217 observer marker missing: $required"
    }
}

[void][ScriptBlock]::Create($startText)
[void][ScriptBlock]::Create($observerText)
[IO.File]::WriteAllText(
    $startOutput, $startText, [Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText(
    $observerOutput, $observerText, [Text.UTF8Encoding]::new($false))

Write-Output (
    'E20_B217_YOUTUBE_HARNESS_GENERATED=1 ' +
    "start_sha256=$(Get-LowerSha256 $startOutput) " +
    "observer_sha256=$(Get-LowerSha256 $observerOutput)")
