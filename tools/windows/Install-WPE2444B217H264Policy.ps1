param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot `
    'e19-install-b216-vp9-caps-lifetime-r1-debug.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e20-install-b217-h264-policy-r2-debug.generated.ps1'
$expectedTemplateSha256 =
    'b857cdc6da1617c2b6a934c604ce6e14a287769b679ca0edfc7e9f72f3416e9a'
$expectedCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'
$expectedSettingsSha256 =
    'b3bb08b8f83a3a00227d4ccd4ebf9387f4dc2886434da9f1da8e35241bd6a78e'
$featureRank = 'avdec_vp8:NONE,avdec_vp9:NONE,avdec_av1:NONE'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B216 Debug install template: $templatePath"
}
if ((Get-LowerSha256 $templatePath) -cne $expectedTemplateSha256) {
    throw 'Unexpected B216 Debug install template hash'
}
$script:text = [IO.File]::ReadAllText($templatePath).Replace("`r`n", "`n")

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne 1) {
        throw "B217 install anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

function Replace-AllExact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][int]$ExpectedCount,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B217 install anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

$b216Count = [Regex]::Matches($script:text, 'B216').Count
if ($b216Count -lt 8) {
    throw "Unexpected B216 install marker count: $b216Count"
}
$script:text = $script:text.Replace('B216', 'B217')
Replace-Exact 'B217-E19Vp9CapsLifetimeR1' 'B217-E20H264PolicyR2' `
    'BAR name'
Replace-Exact 'wpe2444-e19-vp9-caps-lifetime-bar-v1' `
    'wpe2444-e20-h264-policy-bar-v2' 'provenance schema'
Replace-Exact '[int]$provenance.build_id -ne 216' `
    '[int]$provenance.build_id -ne 217' 'build ID'
Replace-Exact '64347f3f3ed15a8f67253cee2aea9d106fe1f2c6' `
    $expectedCommit 'app commit'
Replace-AllExact `
    '81cee01f71263ea4d639913a87b6ae465964ea5255f07533686386855e8e395c' `
    $expectedSettingsSha256 2 'settings hash'

$oldSettingsRow = "    'media-video-max-lateness-ms=50',"
$newSettingsRow = @'
    'media-video-max-lateness-ms=50',
    'media-video-codec-policy=h264-only',
'@
Replace-Exact $oldSettingsRow $newSettingsRow 'production codec row'

$oldDeviceSettings =
    "grep -Fx 'media-video-max-lateness-ms=50' `$deviceRoot/settings.conf; grep -Fx 'jsc-llint-ics=off'"
$newDeviceSettings =
    "grep -Fx 'media-video-max-lateness-ms=50' `$deviceRoot/settings.conf; grep -Fx 'media-video-codec-policy=h264-only' `$deviceRoot/settings.conf; grep -Fx 'jsc-llint-ics=off'"
Replace-Exact $oldDeviceSettings $newDeviceSettings 'device codec row'

$oldCodecAnchor = @'
        "$($provenance.gl_sink_disabled)" -cne
            'WEBKIT_GST_DISABLE_GL_SINK=1' -or
        "$($provenance.vp9parse)" -cne
'@
$newCodecAnchor = @"
        "`$(`$provenance.gl_sink_disabled)" -cne
            'WEBKIT_GST_DISABLE_GL_SINK=1' -or
        "`$(`$provenance.codec_policy)" -cne 'h264-only' -or
        "`$(`$provenance.gstreamer_feature_rank)" -cne '$featureRank' -or
        "`$(`$provenance.media_playback)" -cne 'html-media-element-native' -or
        "`$(`$provenance.vp9_runtime_role)" -cne
            'retained-for-auto-fallback-only' -or
        "`$(`$provenance.vp9parse)" -cne
"@
Replace-Exact $oldCodecAnchor $newCodecAnchor 'codec provenance conditions'
Replace-Exact 'E19_B217_DEBUG_INSTALL_OK=1' `
    'E20_B217_R2_DEBUG_INSTALL_OK=1' 'success marker'

foreach ($required in @(
    'B217-E20H264PolicyR2',
    'wpe2444-e20-h264-policy-bar-v2',
    'media-video-codec-policy=h264-only',
    $featureRank,
    'E20_B217_R2_DEBUG_INSTALL_OK=1'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B217 generated install marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E20_B217_INSTALL_GENERATOR_OK=1 flavor=Debug " +
        "generated_sha256=$generatedSha256")
    return
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $generatedPath
if ($LASTEXITCODE -ne 0) {
    throw 'B217 Debug installation failed'
}
