param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot `
    'e20-install-b217-h264-policy-r2-debug.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e21-install-b218-media-lifetime-r1-debug.generated.ps1'
$expectedTemplateSha256 =
    '28463cbe98b1ee2ddcf22c5ef9c6fe51f6f171b7ba30854c5e23de5da41c11fb'
$parentEngineSha256 =
    '0d94ce66b83e27dad31c6787559db2be6f87732da981c48f667b9ead7bbf4732'
$installEngineSha256 =
    '6b0e907465e5838e521ccd51a97e2640c6a5bcfd987b0c1c0b97567c026e5ccc'
$buildEngineSha256 =
    'e3a430c1a5377467ad6482adcc88646f70cd8287910c7a29590ef27b31200eac'
$sourceSha256 =
    'ed77e73d69fafaee060cafeab8f12531f1f61573db922b897dcc845e2c8908b0'
$patchSha256 =
    '4a8b030b33c2873d6c325c8740e05d6af0729ccff72be3a1cc08b7f53f2305b1'
$packagedEngineSha256 =
    'e697f649a64eaba0f4ab848481c61cc06e1b39d8b06a4c21367075fecb798580'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B217 Debug install template: $templatePath"
}
if ((Get-LowerSha256 $templatePath) -cne $expectedTemplateSha256) {
    throw 'Unexpected B217 Debug install template hash'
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
        throw "B218 install anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

$b217Count = [Regex]::Matches($script:text, 'B217').Count
if ($b217Count -lt 8) {
    throw "Unexpected B217 install marker count: $b217Count"
}
$script:text = $script:text.Replace('B217', 'B218')
Replace-Exact 'B218-E20H264PolicyR2' 'B218-E21MediaLifetimeR1' 'BAR name'
Replace-Exact 'wpe2444-e20-h264-policy-bar-v2' `
    'wpe2444-e21-media-lifetime-bar-v1' 'provenance schema'
Replace-Exact '[int]$provenance.build_id -ne 217' `
    '[int]$provenance.build_id -ne 218' 'build ID'
Replace-Exact `
    'f64933b450c682102dfde83ff3b1cfc0ad6a1bf6c8efcc744ad9c8923a7bfa34' `
    $packagedEngineSha256 'packaged engine hash'
Replace-Exact 'E20_B218_R2_DEBUG_INSTALL_OK=1' `
    'E21_B218_R1_DEBUG_INSTALL_OK=1' 'success marker'

$oldSchemaAnchor = @'
if ("$($provenance.schema)" -cne 'wpe2444-e21-media-lifetime-bar-v1' -or
        "$($provenance.status)" -cne 'pass' -or
'@
$newSchemaAnchor = @"
if ("`$(`$provenance.schema)" -cne 'wpe2444-e21-media-lifetime-bar-v1' -or
        "`$(`$provenance.media_lifetime)" -cne
            'weak-compositor-callbacks-plus-shutdown-guards-v1' -or
        "`$(`$provenance.e21_parent_engine_sha256)" -cne
            '$parentEngineSha256' -or
        "`$(`$provenance.e21_install_engine_sha256)" -cne
            '$installEngineSha256' -or
        "`$(`$provenance.e21_build_engine_sha256)" -cne
            '$buildEngineSha256' -or
        "`$(`$provenance.e21_source_sha256)" -cne '$sourceSha256' -or
        "`$(`$provenance.e21_patch_sha256)" -cne '$patchSha256' -or
        [int]`$provenance.e21_weak_compositor_callbacks -ne 2 -or
        "`$(`$provenance.e21_streaming_shutdown_guard)" -cne 'on' -or
        "`$(`$provenance.status)" -cne 'pass' -or
"@
$oldSchemaAnchor = $oldSchemaAnchor.Replace("`r`n", "`n")
$newSchemaAnchor = $newSchemaAnchor.Replace("`r`n", "`n")
Replace-Exact $oldSchemaAnchor $newSchemaAnchor 'E21 provenance contract'

foreach ($required in @(
    'B218-E21MediaLifetimeR1',
    'wpe2444-e21-media-lifetime-bar-v1',
    'weak-compositor-callbacks-plus-shutdown-guards-v1',
    $installEngineSha256,
    $sourceSha256,
    $patchSha256,
    'E21_B218_R1_DEBUG_INSTALL_OK=1'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B218 generated install marker missing: $required"
    }
}
if ($script:text.Contains('B217')) {
    throw 'B217 marker remains in generated B218 install script'
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E21_B218_INSTALL_GENERATOR_OK=1 flavor=Debug " +
        "generated_sha256=$generatedSha256")
    return
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $generatedPath
if ($LASTEXITCODE -ne 0) {
    throw 'B218 Debug installation failed'
}
