param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot `
    'e19-audit-b216-vp9-caps-lifetime-r1.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e20-audit-b217-h264-policy-r1.generated.ps1'
$expectedTemplateSha256 =
    '0b87c28ca454be7408519dfaeea573310f7cead8e58670537246c2c56e00af5a'
$expectedCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'
$expectedSettingsSha256 =
    'b3bb08b8f83a3a00227d4ccd4ebf9387f4dc2886434da9f1da8e35241bd6a78e'
$featureRank = 'avdec_vp8:NONE,avdec_vp9:NONE,avdec_av1:NONE'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B216 audit template: $templatePath"
}
if ((Get-LowerSha256 $templatePath) -cne $expectedTemplateSha256) {
    throw 'Unexpected B216 audit template hash'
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
        throw "B217 audit anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

$b216Count = [Regex]::Matches($script:text, 'B216').Count
if ($b216Count -lt 6) {
    throw "Unexpected B216 audit marker count: $b216Count"
}
$script:text = $script:text.Replace('B216', 'B217')
Replace-Exact 'B217-E19Vp9CapsLifetimeR1' 'B217-E20H264PolicyR2' `
    'BAR name'
Replace-Exact 'b216-e3-pgo-use-r4' 'b217-e3-pgo-use-r4' `
    'package profile'
Replace-Exact `
    "`$expectedCommit = '64347f3f3ed15a8f67253cee2aea9d106fe1f2c6'" `
    "`$expectedCommit = '$expectedCommit'" 'app commit'
Replace-Exact `
    "    '81cee01f71263ea4d639913a87b6ae465964ea5255f07533686386855e8e395c'" `
    "    '$expectedSettingsSha256'" 'settings hash'
Replace-Exact 'wpe2444-e19-vp9-caps-lifetime-bar-v1' `
    'wpe2444-e20-h264-policy-bar-v2' 'provenance schema'
Replace-Exact '[int]$provenance.build_id -ne 216' `
    '[int]$provenance.build_id -ne 217' 'build ID contract'
Replace-Exact '$arguments.ExpectedBuildId = 216' `
    '$arguments.ExpectedBuildId = 217' 'generic audit build ID'
Replace-Exact 'E19_B217_FINAL_AUDIT_OK=1' `
    'E20_B217_R2_FINAL_AUDIT_OK=1' 'success marker'

$oldCodecConditionAnchor = @'
            "$($provenance.artifact_volume)" -cne
                'bb10browser-2444-artifacts-e17-qnx-llint-safe-r1' -or
            "$($provenance.vp9parse)" -cne
'@
$newCodecConditionAnchor = @"
            "`$(`$provenance.artifact_volume)" -cne
                'bb10browser-2444-artifacts-e17-qnx-llint-safe-r1' -or
            "`$(`$provenance.codec_policy)" -cne 'h264-only' -or
            "`$(`$provenance.gstreamer_feature_rank)" -cne '$featureRank' -or
            "`$(`$provenance.media_playback)" -cne 'html-media-element-native' -or
            "`$(`$provenance.vp9_runtime_role)" -cne
                'retained-for-auto-fallback-only' -or
            "`$(`$provenance.vp9parse)" -cne
"@
Replace-Exact $oldCodecConditionAnchor $newCodecConditionAnchor `
    'codec provenance conditions'

$oldArchiveAnchor = @'
        $pluginSha256 = Get-ZipEntrySha256 $archive `
            'native/lib/gstreamer-1.0/libgstbb10vp9parse.so'
'@
$newArchiveAnchor = @'
        $settingsText = Get-ZipEntryText $archive 'native/data/settings.conf'
        if ($settingsText -notmatch
                '(?m)^media-video-codec-policy=h264-only\r?$') {
            throw "Packaged B217 H.264 codec policy is missing: $flavor"
        }
        $pluginSha256 = Get-ZipEntrySha256 $archive `
            'native/lib/gstreamer-1.0/libgstbb10vp9parse.so'
'@
Replace-Exact $oldArchiveAnchor $newArchiveAnchor 'packaged settings check'

foreach ($required in @(
    'B217-E20H264PolicyR2',
    'wpe2444-e20-h264-policy-bar-v2',
    'codec_policy',
    $featureRank,
    '$arguments.ExpectedBuildId = 217',
    'E20_B217_R2_FINAL_AUDIT_OK=1'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B217 generated audit marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E20_B217_AUDIT_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $generatedPath `
    -BuildFlavor $BuildFlavor -AppRoot $AppRoot
if ($LASTEXITCODE -ne 0) {
    throw "B217 BAR audit failed: $LASTEXITCODE"
}
