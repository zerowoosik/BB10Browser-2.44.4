param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentGenerator = Join-Path $E23Root `
    'tools\windows\Build-WPE2444B231OpenMaxCompositorPriorityBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b231-openmax-compositor-priority-r8.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b232-openmax-no-flush-winner-r8.generated.ps1'
$expectedParentGeneratedSha256 =
    'c75a93433e480fcc6c8fc07752a30fe993afa07cff759aa9163d28ca4100cbcb'
$settingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'
$expectedAppCommit = '1f6259deb85e39143d75af56dca2f94ccfad5e46'
$appBaseSettingsSha256 =
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'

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
        throw "B232 generator anchor mismatch label=$Label count=$count expected=$ExpectedCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B231 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B231 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B231 generated package parent hash'
}
$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact '$buildId = 231' '$buildId = 232' 'build ID'
Replace-Exact `
    "`$e23SettingsSha256 = '4a1f8d8b85ea52a0e247debcb295c29b428da23e59bb2a18323a39f47b4a6304'" `
    "`$e23SettingsSha256 = '$settingsSha256'" 'settings hash'
Replace-Exact `
    '"BB10Browser44-WPE2444-B231-E23OpenMaxCompositorPriorityR8-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B232-E23OpenMaxNoFlushWinnerR8-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '"bb10browser44-e23-b231-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b232-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'

$promotionAnchor = @'
    [pscustomobject]@{ Old = 'media-openmax-compositor-pump=legacy'; New = 'media-openmax-compositor-pump=guarded' }
)) {
'@
$promotionReplacement = @'
    [pscustomobject]@{ Old = 'media-openmax-compositor-pump=legacy'; New = 'media-openmax-compositor-pump=guarded' },
    [pscustomobject]@{ Old = 'media-openmax-frame-sync=flush'; New = 'media-openmax-frame-sync=none' }
)) {
'@
Replace-Exact $promotionAnchor.TrimEnd() $promotionReplacement.TrimEnd() `
    'no-flush settings promotion'
Replace-Exact `
    "        `$settingsText -notmatch '(?m)^media-openmax-frame-sync=flush\r?`$' -or" `
    "        `$settingsText -notmatch '(?m)^media-openmax-frame-sync=none\r?`$' -or" `
    'final frame-sync contract'

Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '231'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '232'" `
    'PACKAGE_INPUTS build ID'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4768'" `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4767'" `
    'PACKAGE_INPUTS settings bytes'
Replace-Exact 'b231-e3-pgo-use-openmax-compositor-priority-r8' `
    'b232-e3-pgo-use-openmax-compositor-priority-r8' `
    'package profile' 3

$packageWinnerAnchor =
    "    [pscustomobject]@{ key = 'e23_app_default_frame_sync'; value = 'flush' },"
$packageWinnerReplacement = @'
    [pscustomobject]@{ key = 'e23_app_default_frame_sync'; value = 'none' },
    [pscustomobject]@{ key = 'b232_frame_sync_winner'; value = 'none' },
    [pscustomobject]@{ key = 'b232_gpu_fence_winner'; value = '2' },
    [pscustomobject]@{ key = 'b232_720x720_60_uploaded_baseline'; value = '73' },
    [pscustomobject]@{ key = 'b232_720x720_60_uploaded_winner_median'; value = '106.5' },
    [pscustomobject]@{ key = 'b232_720x720_60_uploaded_gain_percent'; value = '45.9' },
    [pscustomobject]@{ key = 'b232_gpu_fence_4_result'; value = 'playback-stall-rejected' },
'@
Replace-Exact $packageWinnerAnchor $packageWinnerReplacement.TrimEnd() `
    'PACKAGE_INPUTS winner evidence'

$provenanceWinnerAnchor =
    "    e23_app_default_frame_sync = 'flush'"
$provenanceWinnerReplacement = @'
    e23_app_default_frame_sync = 'none'
    b232_frame_sync_winner = 'none'
    b232_gpu_fence_winner = 2
    b232_720x720_60_uploaded_baseline = 73
    b232_720x720_60_uploaded_winner_median = 106.5
    b232_720x720_60_uploaded_gain_percent = 45.9
    b232_gpu_fence_4_result = 'playback-stall-rejected'
'@
Replace-Exact $provenanceWinnerAnchor $provenanceWinnerReplacement.TrimEnd() `
    'provenance winner evidence'

Replace-Exact `
    "    'E23_B231_OPENMAX_COMPOSITOR_PRIORITY_R8_BAR_BUILD_OK ' +" `
    "    'E23_B232_OPENMAX_NOFLUSH_WINNER_R8_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$buildId = 232',
    'media-openmax-frame-sync=none',
    "e23_app_default_frame_sync'; value = 'none'",
    'b232_frame_sync_winner',
    'b232_gpu_fence_4_result',
    'hot_baseline_settings_bytes'' ''4767',
    'b232-e3-pgo-use-openmax-compositor-priority-r8',
    $settingsSha256,
    'E23_B232_OPENMAX_NOFLUSH_WINNER_R8_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B232 generated package marker missing: $required"
    }
}
foreach ($forbidden in @(
    '$buildId = 231',
    'BB10Browser44-WPE2444-B231-E23OpenMaxCompositorPriorityR8-',
    'bb10browser44-e23-b231-',
    'E23_B231_OPENMAX_COMPOSITOR_PRIORITY_R8_BAR_BUILD_OK'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B232 generated package retained forbidden parent token: $forbidden"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    "E23_B232_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
if ($GenerateOnly) { return }

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    $appBaseBarRel =
        "BB10Browser44-WPE2444-B230-E23R7AppBase-$flavor-Rooted.bar"
    $appBaseBar = Join-Path $E23Root $appBaseBarRel
    $appBaseProvenance = "$appBaseBar.provenance.json"
    if ((Test-Path -LiteralPath $appBaseBar) -xor
            (Test-Path -LiteralPath $appBaseProvenance)) {
        throw "Partial B230 app-base output exists: $flavor"
    }
    if (-not (Test-Path -LiteralPath $appBaseBar -PathType Leaf)) {
        $runtimeVolume =
            "bb10browser-2444-runtime-b230-e23-r7-app-base-$($flavor.ToLowerInvariant())"
        & (Join-Path $E23Root 'tools\windows\Build-WPE2444Bar.ps1') `
            -OutputBar $appBaseBarRel `
            -ArtifactVolume $appBaseArtifactVolume `
            -DepsVolume $appBaseDepsVolume `
            -RuntimeVolume $runtimeVolume `
            -BuildId 230 -BuildFlavor $flavor -RequireE3PgoUse `
            -PinnedAppCommit $expectedAppCommit -IntermediateE3AppBase
        if (-not $?) { throw "B230 $flavor app-base build failed" }
    }
    $appBaseBuildProvenance =
        Get-Content -Raw -LiteralPath $appBaseProvenance | ConvertFrom-Json
    if ("$($appBaseBuildProvenance.settings_sha256)" -cne
            $appBaseSettingsSha256) {
        throw "B230 $flavor app-base settings hash mismatch"
    }
    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot `
        -E23Root $E23Root -AppBaseRoot $E23Root `
        -AppBaseBarRel $appBaseBarRel
    if (-not $?) { throw "B232 $flavor final package failed" }
}
