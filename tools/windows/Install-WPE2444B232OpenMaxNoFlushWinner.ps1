param(
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor = 'Debug',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentPath = Join-Path $E23Root `
    'tools\windows\Install-WPE2444B231OpenMaxCompositorPriorityDebug.ps1'
$expectedParentSha256 =
    'd81f79208cf6a082dc9eb72cd2a61bd4b7be66a3a84bdef223200b0914136144'
$expectedSettingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$expectedEngineSha256 =
    '286ea6e7821ece01aa0e99a6c662c5d7eb94c05c18742316051533d3621189c1'
$expectedBarSha256 = if ($BuildFlavor -ceq 'Debug') {
    'debecfc544f86317747a76b8744c88221719f6620a6c1b215aebc15e541419c1'
} else {
    '75b8e11d6f0c32f894a967ad658b1a2e6031611edcf764e869d7c1b013aae1d1'
}
$barRel =
    "BB10Browser44-WPE2444-B232-E23OpenMaxNoFlushWinnerR8-$BuildFlavor-Rooted.bar"
$generatedPath = Join-Path $AppRoot `
    "b232-install-openmax-no-flush-$($BuildFlavor.ToLowerInvariant()).generated.ps1"

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label,
        [int]$ExpectedCount = 1
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B232 installer anchor mismatch label=$Label count=$count expected=$ExpectedCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentPath -PathType Leaf) -or
        (Get-LowerSha256 $parentPath) -cne $expectedParentSha256) {
    throw 'B231 installer parent is missing or changed'
}
$script:text = [IO.File]::ReadAllText($parentPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact 'B231' 'B232' 'B232 labels' 13
Replace-Exact `
    'BB10Browser44-WPE2444-B232-E23OpenMaxCompositorPriorityR8-Debug-Rooted.bar' `
    $barRel 'BAR name'
Replace-Exact `
    'ba2d48bcf54ad9b1c0b5f361dc958990775077d8c3ac80e70d4c5769fceb3754' `
    $expectedBarSha256 'BAR hash'
Replace-Exact `
    '4a1f8d8b85ea52a0e247debcb295c29b428da23e59bb2a18323a39f47b4a6304' `
    $expectedSettingsSha256 'settings hash'
Replace-Exact `
    '286ea6e7821ece01aa0e99a6c662c5d7eb94c05c18742316051533d3621189c1' `
    $expectedEngineSha256 'engine hash'
Replace-Exact '[int]$provenance.build_id -ne 231' `
    '[int]$provenance.build_id -ne 232' 'build ID'
Replace-Exact `
    '"$($provenance.build_flavor)" -cne ''Debug''' `
    "`"`$(`$provenance.build_flavor)`" -cne '$BuildFlavor'" `
    'build flavor'
Replace-Exact 'media-openmax-frame-sync=flush' `
    'media-openmax-frame-sync=none' 'frame-sync winner' 2

$dnameAnchor = @'
$releaseDName =
    'com.example.BB10Browser44.testRel_10Browser44d41af1d8'
$deviceRoot = '/accounts/1000/shared/misc/BB10Browser44'
'@
$selectedDName = if ($BuildFlavor -ceq 'Debug') {
    '$debugDName'
} else {
    '$releaseDName'
}
$dnameReplacement = @"
`$releaseDName =
    'com.example.BB10Browser44.testRel_10Browser44d41af1d8'
`$selectedDName = $selectedDName
`$deviceRoot = '/accounts/1000/shared/misc/BB10Browser44'
"@
Replace-Exact $dnameAnchor.TrimEnd() $dnameReplacement.TrimEnd() `
    'selected package DName'
Replace-Exact '-DName $debugDName -WaitSeconds 15' `
    '-DName $selectedDName -WaitSeconds 15' 'launch DName'
Replace-Exact '$processes = @(Get-DNameProcesses $debugDName)' `
    '$processes = @(Get-DNameProcesses $selectedDName)' 'liveness DName'
Replace-Exact '$_.Image -eq $debugDName' `
    '$_.Image -eq $selectedDName' 'entry liveness DName'

$winnerAnchor =
    '        "$($provenance.e23_app_default_player_repaint)" -cne ''off'' -or'
$winnerReplacement = @'
        "$($provenance.e23_app_default_frame_sync)" -cne 'none' -or
        "$($provenance.b232_frame_sync_winner)" -cne 'none' -or
        [int]$provenance.b232_gpu_fence_winner -ne 2 -or
        [double]$provenance.b232_720x720_60_uploaded_gain_percent -ne 45.9 -or
        "$($provenance.b232_gpu_fence_4_result)" -cne 'playback-stall-rejected' -or
        "$($provenance.e23_app_default_player_repaint)" -cne 'off' -or
'@
Replace-Exact $winnerAnchor $winnerReplacement.TrimEnd() `
    'winner provenance contract'

$script:text = $script:text.Replace('B232 Debug', "B232 $BuildFlavor")
if ($BuildFlavor -ceq 'Release') {
    $script:text = $script:text.Replace(
        'E23_B232_R8_DEBUG_INSTALL_OK',
        'E23_B232_R8_RELEASE_INSTALL_OK')
}
$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    $barRel,
    $expectedBarSha256,
    $expectedSettingsSha256,
    '[int]$provenance.build_id -ne 232',
    "build_flavor)`" -cne '$BuildFlavor'",
    'media-openmax-frame-sync=none',
    'b232_frame_sync_winner',
    '$selectedDName'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B232 generated installer marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
Write-Output (
    "E23_B232_INSTALLER_GENERATOR_OK=1 flavor=$BuildFlavor " +
    "sha256=$(Get-LowerSha256 $generatedPath)")
if ($GenerateOnly) { return }
& $generatedPath -AppRoot $AppRoot
if (-not $?) { throw "B232 $BuildFlavor installation failed" }
