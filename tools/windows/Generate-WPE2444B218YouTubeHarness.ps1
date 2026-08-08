param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$startTemplate = Join-Path $AppRoot `
    'e20-start-b217-youtube-test.generated.ps1'
$observerTemplate = Join-Path $AppRoot `
    'e20-observe-b217-youtube-case.generated.ps1'
$startOutput = Join-Path $AppRoot `
    'e21-start-b218-youtube-test.generated.ps1'
$observerOutput = Join-Path $AppRoot `
    'e21-observe-b218-youtube-case.generated.ps1'
$expectedStartSha256 =
    '458037a835b6f4874fc8af638c773ae5181ad8a5730773eaadc1880716c0792b'
$expectedObserverSha256 =
    'e26adedd39adfadf5c7d28a49e0f8ad46bf6abc241fe49a30913967cf0154046'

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
        throw "Missing B217 YouTube template: $Path"
    }
    $actualSha256 = Get-LowerSha256 $Path
    if ($actualSha256 -cne $ExpectedSha256) {
        throw "Unexpected B217 YouTube template hash: $actualSha256"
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
        throw "B218 YouTube anchor mismatch label=$Label count=$count"
    }
    $Text.Value = $Text.Value.Replace($Old, $New)
}

function Convert-CommonMarkers {
    param([Parameter(Mandatory = $true)][string]$Text)
    $converted = $Text.Replace('B217', 'B218')
    $converted = $converted.Replace('b217', 'b218')
    $converted = $converted.Replace('e20-b218-youtube', 'e21-b218-youtube')
    $converted = $converted.Replace('wpe2444-e20-b218-youtube',
        'wpe2444-e21-b218-youtube')
    $converted = $converted.Replace('E20_B218_YOUTUBE',
        'E21_B218_YOUTUBE')
    return $converted
}

$startText = Convert-CommonMarkers (
    Read-VerifiedTemplate $startTemplate $expectedStartSha256)
Replace-Exact ([ref]$startText) 'build_id = 217' 'build_id = 218' `
    'start build ID'

$observerText = Convert-CommonMarkers (
    Read-VerifiedTemplate $observerTemplate $expectedObserverSha256)
Replace-Exact ([ref]$observerText) 'build_id -ne 217' `
    'build_id -ne 218' 'observer build ID check'
Replace-Exact ([ref]$observerText) 'build_id = 217' `
    'build_id = 218' 'observer build ID output'

$oldInvalidFreeAnchor = @'
$invalidFree = $currentChild -match
    'free malloc object that is not allocated|double free|invalid free'
$fatalChild = $currentChild -match
'@
$newInvalidFreeAnchor = @'
$invalidFree = $currentChild -match
    'free malloc object that is not allocated|double free|invalid free'
$e21DroppedShutdownCallbacks = [Regex]::Matches(
    $currentChild,
    'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21 callback=dropped-shutdown').Count
$fatalChild = $currentChild -match
'@
$oldInvalidFreeAnchor = $oldInvalidFreeAnchor.Replace("`r`n", "`n")
$newInvalidFreeAnchor = $newInvalidFreeAnchor.Replace("`r`n", "`n")
Replace-Exact ([ref]$observerText) $oldInvalidFreeAnchor `
    $newInvalidFreeAnchor 'E21 callback diagnostic'

$oldSummaryAnchor = @'
    invalid_free_observed = $invalidFree
    fatal_child_observed = $fatalChild
'@
$newSummaryAnchor = @'
    invalid_free_observed = $invalidFree
    e21_dropped_shutdown_callback_count = $e21DroppedShutdownCallbacks
    fatal_child_observed = $fatalChild
'@
$oldSummaryAnchor = $oldSummaryAnchor.Replace("`r`n", "`n")
$newSummaryAnchor = $newSummaryAnchor.Replace("`r`n", "`n")
Replace-Exact ([ref]$observerText) $oldSummaryAnchor $newSummaryAnchor `
    'E21 callback summary'

foreach ($required in @(
    '.device\e21-b218-youtube-',
    "schema = 'wpe2444-e21-b218-youtube-test-v1'",
    'build_id = 218',
    'media-video-codec-policy',
    'E21_B218_YOUTUBE_TEST_ARMED=1'
)) {
    if (-not $startText.Contains($required)) {
        throw "B218 start marker missing: $required"
    }
}
foreach ($required in @(
    "Where-Object { `$_.Name -like 'e21-b218-youtube-*' }",
    "schema = 'wpe2444-e21-b218-youtube-playback-observation-v2'",
    'build_id = 218',
    'e21_dropped_shutdown_callback_count'
)) {
    if (-not $observerText.Contains($required)) {
        throw "B218 observer marker missing: $required"
    }
}
if ($startText.Contains('B217') -or $observerText.Contains('B217') -or
        $startText.Contains('b217') -or $observerText.Contains('b217')) {
    throw 'B217 marker remains in generated B218 YouTube harness'
}

[void][ScriptBlock]::Create($startText)
[void][ScriptBlock]::Create($observerText)
[IO.File]::WriteAllText(
    $startOutput, $startText, [Text.UTF8Encoding]::new($false))
[IO.File]::WriteAllText(
    $observerOutput, $observerText, [Text.UTF8Encoding]::new($false))

Write-Output (
    'E21_B218_YOUTUBE_HARNESS_GENERATED=1 ' +
    "start_sha256=$(Get-LowerSha256 $startOutput) " +
    "observer_sha256=$(Get-LowerSha256 $observerOutput)")
