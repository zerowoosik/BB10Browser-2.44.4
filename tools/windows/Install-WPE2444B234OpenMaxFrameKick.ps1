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
    'tools\windows\Install-WPE2444B233OpenMaxHeartbeat.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    "b233-install-openmax-heartbeat-$($BuildFlavor.ToLowerInvariant()).generated.ps1"
$expectedParentGeneratedSha256 = if ($BuildFlavor -ceq 'Debug') {
    '01623addeb93ee9db6aefc663077e7e023342510f95c239cb59e9f5975dc1978'
} else {
    '19372d62f957097d3be3db1eb29c16a8126a97a112c8e8ff63c28eeda13eac40'
}
$expectedBarSha256 = if ($BuildFlavor -ceq 'Debug') {
    'd0e689698b263c349eca53c7d5282d666362a2490fee3cf81ffdff8b9566faa9'
} else {
    'a5d8b60bb3270a3e7fb917cba295c473328c4f7229640ba9fdd4e0a6fc5203b4'
}
$parentBarSha256 = if ($BuildFlavor -ceq 'Debug') {
    '443656f8ee9ae1fb222513f3274264ab98c14a92e84b4095af0b2fb555fcd265'
} else {
    '95ab94c8b5a76ab2aee765b36a793134f714526e171a7e0af037482bd5ce4f3c'
}
$expectedSettingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$parentEngineSha256 =
    '84e38e7812ba8858a255b55a2a6d050b6e72e7ea9f87ff813332ca92053069c4'
$expectedEngineSha256 =
    '6cc4ea8f7841f5a94d900fdcf5b4479b87076135b0398d1c76ef58b951da6605'
$parentCppSha256 =
    '0894ea7dd26ffd08b17cc1f72bf3b880184c9aa753553c98dc0572f6d29455de'
$cppSha256 =
    'dff507f2b2a40d203c4142c20c9b60df3004365e07648388a63a2ce8f6e7626c'
$parentBarRel =
    "BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-$BuildFlavor-Rooted.bar"
$barRel =
    "BB10Browser44-WPE2444-B234-E25OpenMaxFrameKickR10-$BuildFlavor-Rooted.bar"
$generatedPath = Join-Path $AppRoot `
    "b234-install-openmax-frame-kick-$($BuildFlavor.ToLowerInvariant()).generated.ps1"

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
        throw "B234 installer anchor missing label=$Label count=$count minimum=$MinimumCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B233 installer generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw "B233 $BuildFlavor installer generation failed" }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw "Unexpected B233 $BuildFlavor generated installer hash"
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Required $parentBarRel $barRel 'BAR name'
Replace-Required $parentBarSha256 $expectedBarSha256 'BAR hash'
Replace-Required $parentEngineSha256 $expectedEngineSha256 `
    'packaged engine hash'
Replace-Required '[int]$provenance.build_id -ne 233' `
    '[int]$provenance.build_id -ne 234' 'build ID'
Replace-Required 'wpe2444-e24-openmax-heartbeat-bar-v9' `
    'wpe2444-e25-openmax-frame-kick-bar-v10' 'provenance schema'

$frameKickAnchor =
    '        "$($provenance.e24_heartbeat_interval)" -cne ''poll-ms'' -or'
$frameKickReplacement = @"
        "`$(`$provenance.e24_heartbeat_interval)" -cne 'poll-ms' -or
        "`$(`$provenance.e25_parent_cpp_sha256)" -cne '$parentCppSha256' -or
        "`$(`$provenance.e25_cpp_sha256)" -cne '$cppSha256' -or
        "`$(`$provenance.e25_frame_arrival_kick)" -cne 'zero-restart-single-timer' -or
        [int]`$provenance.b234_preframekick_720x720_30_uploaded_baseline -ne 124 -or
        [int]`$provenance.b234_preframekick_720x720_60_uploaded_baseline -ne 136 -or
"@
Replace-Required $frameKickAnchor $frameKickReplacement.TrimEnd() `
    'frame kick provenance contract'

Replace-Required 'b233_' 'b234_' 'B234 provenance keys'
Replace-Required 'B233' 'B234' 'B234 labels'
$parentSuccessMarker = if ($BuildFlavor -ceq 'Debug') {
    'E24_B234_R9_DEBUG_INSTALL_OK'
} else {
    'E24_B234_R9_RELEASE_INSTALL_OK'
}
$successMarker = if ($BuildFlavor -ceq 'Debug') {
    'E25_B234_R10_DEBUG_INSTALL_OK'
} else {
    'E25_B234_R10_RELEASE_INSTALL_OK'
}
Replace-Required $parentSuccessMarker $successMarker 'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    $barRel,
    $expectedBarSha256,
    $expectedSettingsSha256,
    $expectedEngineSha256,
    '[int]$provenance.build_id -ne 234',
    'wpe2444-e25-openmax-frame-kick-bar-v10',
    'e25_parent_cpp_sha256',
    'e25_cpp_sha256',
    'e25_frame_arrival_kick',
    'b234_preframekick_720x720_30_uploaded_baseline',
    'b234_preframekick_720x720_60_uploaded_baseline',
    'media-openmax-frame-sync=none',
    'b234_frame_sync_winner',
    '$selectedDName',
    $successMarker
)) {
    if (-not $script:text.Contains($required)) {
        throw "B234 generated installer marker missing: $required"
    }
}
foreach ($forbidden in @(
    $parentBarRel,
    $parentBarSha256,
    $parentEngineSha256,
    '[int]$provenance.build_id -ne 233',
    'wpe2444-e24-openmax-heartbeat-bar-v9',
    'b233_'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B234 generated installer retained parent token: $forbidden"
    }
}

[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
Write-Output (
    "E25_B234_INSTALLER_GENERATOR_OK=1 flavor=$BuildFlavor " +
    "sha256=$(Get-LowerSha256 $generatedPath)")
if ($GenerateOnly) { return }
& $generatedPath -AppRoot $AppRoot
if (-not $?) { throw "B234 $BuildFlavor installation failed" }
