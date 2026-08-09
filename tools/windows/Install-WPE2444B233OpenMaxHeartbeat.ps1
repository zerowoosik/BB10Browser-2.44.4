param(
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor = 'Debug',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentGenerator = Join-Path $E23Root `
    'tools\windows\Install-WPE2444B232OpenMaxNoFlushWinner.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    "b232-install-openmax-no-flush-$($BuildFlavor.ToLowerInvariant()).generated.ps1"
$expectedParentGeneratedSha256 = if ($BuildFlavor -ceq 'Debug') {
    'd9a6af0a092eac9868a419c281ba79009b31351acd4c8154d4ac92fe9b3946f1'
} else {
    '2d5e76141384ab1452cab79ac520d3351c38954becb8922a67368e68c7e12856'
}
$expectedBarSha256 = if ($BuildFlavor -ceq 'Debug') {
    '443656f8ee9ae1fb222513f3274264ab98c14a92e84b4095af0b2fb555fcd265'
} else {
    '95ab94c8b5a76ab2aee765b36a793134f714526e171a7e0af037482bd5ce4f3c'
}
$parentBarSha256 = if ($BuildFlavor -ceq 'Debug') {
    'debecfc544f86317747a76b8744c88221719f6620a6c1b215aebc15e541419c1'
} else {
    '75b8e11d6f0c32f894a967ad658b1a2e6031611edcf764e869d7c1b013aae1d1'
}
$expectedSettingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$parentEngineSha256 =
    '286ea6e7821ece01aa0e99a6c662c5d7eb94c05c18742316051533d3621189c1'
$expectedEngineSha256 =
    '84e38e7812ba8858a255b55a2a6d050b6e72e7ea9f87ff813332ca92053069c4'
$parentBarRel =
    "BB10Browser44-WPE2444-B232-E23OpenMaxNoFlushWinnerR8-$BuildFlavor-Rooted.bar"
$barRel =
    "BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-$BuildFlavor-Rooted.bar"
$generatedPath = Join-Path $AppRoot `
    "b233-install-openmax-heartbeat-$($BuildFlavor.ToLowerInvariant()).generated.ps1"

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label,
        [int]$MinimumCount = 1
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text,
        [Regex]::Escape($Old)).Count
    if ($count -lt $MinimumCount) {
        throw "B233 installer anchor missing label=$Label count=$count minimum=$MinimumCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B232 installer generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw "B232 $BuildFlavor installer generation failed" }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw "Unexpected B232 $BuildFlavor generated installer hash"
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Required $parentBarRel $barRel 'BAR name'
Replace-Required $parentBarSha256 $expectedBarSha256 'BAR hash'
Replace-Required $parentEngineSha256 $expectedEngineSha256 `
    'packaged engine hash'
Replace-Required '[int]$provenance.build_id -ne 232' `
    '[int]$provenance.build_id -ne 233' 'build ID'
Replace-Required 'wpe2444-e23-openmax-compositor-priority-bar-v8' `
    'wpe2444-e24-openmax-heartbeat-bar-v9' 'provenance schema'

$heartbeatAnchor =
    '        "$($provenance.e23_priority_scope)" -cne ''platform-layer-update'' -or'
$heartbeatReplacement = @'
        "$($provenance.e23_priority_scope)" -cne 'platform-layer-update' -or
        [int]$provenance.e24_main_poll_timer_priority -ne -10 -or
        "$($provenance.e24_heartbeat_interval)" -cne 'poll-ms' -or
        [int]$provenance.b233_preheartbeat_720x720_30_uploaded_baseline -ne 92 -or
        [int]$provenance.b233_preheartbeat_720x720_60_uploaded_baseline -ne 85 -or
'@
Replace-Required $heartbeatAnchor $heartbeatReplacement.TrimEnd() `
    'heartbeat provenance contract'

Replace-Required 'b232_' 'b233_' 'B233 provenance keys'
Replace-Required 'B232' 'B233' 'B233 labels'
$parentSuccessMarker = if ($BuildFlavor -ceq 'Debug') {
    'E23_B233_R8_DEBUG_INSTALL_OK'
} else {
    'E23_B233_R8_RELEASE_INSTALL_OK'
}
$successMarker = if ($BuildFlavor -ceq 'Debug') {
    'E24_B233_R9_DEBUG_INSTALL_OK'
} else {
    'E24_B233_R9_RELEASE_INSTALL_OK'
}
Replace-Required $parentSuccessMarker $successMarker 'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    $barRel,
    $expectedBarSha256,
    $expectedSettingsSha256,
    $expectedEngineSha256,
    '[int]$provenance.build_id -ne 233',
    'wpe2444-e24-openmax-heartbeat-bar-v9',
    'e24_main_poll_timer_priority',
    'e24_heartbeat_interval',
    'b233_preheartbeat_720x720_30_uploaded_baseline',
    'media-openmax-frame-sync=none',
    'b233_frame_sync_winner',
    '$selectedDName'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B233 generated installer marker missing: $required"
    }
}
foreach ($forbidden in @(
    $parentBarRel,
    $parentBarSha256,
    $parentEngineSha256,
    '[int]$provenance.build_id -ne 232',
    'wpe2444-e23-openmax-compositor-priority-bar-v8',
    'b232_'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B233 generated installer retained parent token: $forbidden"
    }
}

[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
Write-Output (
    "E24_B233_INSTALLER_GENERATOR_OK=1 flavor=$BuildFlavor " +
    "sha256=$(Get-LowerSha256 $generatedPath)")
if ($GenerateOnly) { return }
& $generatedPath -AppRoot $AppRoot
if (-not $?) { throw "B233 $BuildFlavor installation failed" }
