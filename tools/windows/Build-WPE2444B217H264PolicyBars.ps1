param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot `
    'e19-package-b216-vp9-caps-lifetime-r1.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e20-package-b217-h264-policy-r1.generated.ps1'
$expectedTemplateSha256 =
    'a2e4bb66ee53bda0efe82d78a3d6a18d7aba9fcccc966d003888748d2eba06bd'
$expectedCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'
$expectedSettingsSha256 =
    'b3bb08b8f83a3a00227d4ccd4ebf9387f4dc2886434da9f1da8e35241bd6a78e'
$featureRank = 'avdec_vp8:NONE,avdec_vp9:NONE,avdec_av1:NONE'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B216 package template: $templatePath"
}
if ((Get-LowerSha256 $templatePath) -cne $expectedTemplateSha256) {
    throw 'Unexpected B216 package template hash'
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
        throw "B217 generator anchor mismatch label=$Label count=$count"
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
        throw "B217 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Exact '$baseBuildId = 213' '$baseBuildId = 217' 'base build ID'
Replace-Exact '$buildId = 216' '$buildId = 217' 'final build ID'
Replace-Exact "`$revision = 'R1'" "`$revision = 'R2'" 'revision'
Replace-Exact `
    "`$expectedAppCommit = '64347f3f3ed15a8f67253cee2aea9d106fe1f2c6'" `
    "`$expectedAppCommit = '$expectedCommit'" 'app commit'
Replace-Exact `
    '"BB10Browser44-WPE2444-B213-E16AppBaseR1-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B217-E20H264AppBaseR1-$BuildFlavor-Rooted.bar"' `
    'base BAR'
Replace-Exact `
    '"BB10Browser44-WPE2444-B216-E19Vp9CapsLifetimeR1-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B217-E20H264PolicyR2-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '$exportRoot = Join-Path $root ".e19-export-$safeOutput-$stamp"' `
    '$exportRoot = Join-Path $root ".e20-export-$safeOutput-$stamp"' `
    'export directory'
Replace-Exact `
    '"bb10browser44-e19-b216-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e20-b217-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-Exact `
    "            '81cee01f71263ea4d639913a87b6ae465964ea5255f07533686386855e8e395c' -or" `
    "            '$expectedSettingsSha256' -or" 'settings hash'
Replace-AllExact 'b216-e3-pgo-use-r4' 'b217-e3-pgo-use-r4' 3 `
    'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '216'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '217'" `
    'PACKAGE_INPUTS build ID'

$oldPackageAnchor = @'
    [pscustomobject]@{ key = 'b210_gl_sink_disabled'; value = 'WEBKIT_GST_DISABLE_GL_SINK=1' },
'@
$newPackageAnchor = @"
    [pscustomobject]@{ key = 'b210_gl_sink_disabled'; value = 'WEBKIT_GST_DISABLE_GL_SINK=1' },
    [pscustomobject]@{ key = 'b217_native_codec_policy'; value = 'h264-only' },
    [pscustomobject]@{ key = 'b217_gstreamer_feature_rank'; value = '$featureRank' },
    [pscustomobject]@{ key = 'b217_media_playback'; value = 'html-media-element-native' },
    [pscustomobject]@{ key = 'b217_vp9_runtime_role'; value = 'retained-for-auto-fallback-only' },
"@
Replace-Exact $oldPackageAnchor $newPackageAnchor 'codec PACKAGE_INPUTS rows'

$oldBinaryPatterns = @'
        'data/media-video-max-lateness-ms.txt',
        'media-active'
'@
$newBinaryPatterns = @'
        'data/media-video-max-lateness-ms.txt',
        'BB10_GSTREAMER_CODEC_POLICY_APP_V1|default=h264-only|disabled=avdec-vp8,avdec-vp9,avdec-av1|fallback=auto-configurable|playback=html-media-element',
        'GATE10_MEDIA_CODEC_POLICY policy=%s source=%s contract=%s',
        'data/media-video-codec-policy.txt',
        'avdec_vp8:NONE,avdec_vp9:NONE,avdec_av1:NONE',
        'media-active'
'@
Replace-Exact $oldBinaryPatterns $newBinaryPatterns 'codec binary patterns'

$oldSettingsGuard = @'
        $settingsText -notmatch '(?m)^media-video-frame-coalescing=off\r?$' -or
        $settingsText -notmatch '(?m)^media-video-max-lateness-ms=50\r?$') {
    throw 'Packaged B211 settings do not enable stable noncoalesced 25ms/50ms video pacing'
'@
$newSettingsGuard = @'
        $settingsText -notmatch '(?m)^media-video-frame-coalescing=off\r?$' -or
        $settingsText -notmatch '(?m)^media-video-max-lateness-ms=50\r?$' -or
        $settingsText -notmatch '(?m)^media-video-codec-policy=h264-only\r?$') {
    throw 'Packaged B217 settings do not enable stable native H.264 media policy'
'@
Replace-Exact $oldSettingsGuard $newSettingsGuard 'codec settings guard'

Replace-Exact `
    "    schema = 'wpe2444-e19-vp9-caps-lifetime-bar-v1'" `
    @"
    schema = 'wpe2444-e20-h264-policy-bar-v2'
    codec_policy = 'h264-only'
    gstreamer_feature_rank = '$featureRank'
    media_playback = 'html-media-element-native'
    vp9_runtime_role = 'retained-for-auto-fallback-only'
"@ 'provenance codec rows'
Replace-Exact `
    "    'E19_B216_VP9_CAPS_LIFETIME_R1_BAR_BUILD_OK ' +" `
    "    'E20_B217_H264_POLICY_R2_BAR_BUILD_OK ' +" 'success marker'

foreach ($required in @(
    '$baseBuildId = 217',
    '$buildId = 217',
    'wpe2444-e20-h264-policy-bar-v2',
    'media-video-codec-policy=h264-only',
    $featureRank,
    'E20_B217_H264_POLICY_R2_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B217 generated package marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E20_B217_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot
    if ($LASTEXITCODE -ne 0) {
        throw "B217 $flavor final package failed"
    }
}
