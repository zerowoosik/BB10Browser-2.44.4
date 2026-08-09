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
    'tools\windows\Build-WPE2444B230OpenMaxPTSClockBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b230-openmax-pts-clock-r7.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b231-openmax-compositor-priority-r8.generated.ps1'
$expectedParentGeneratedSha256 =
    '8378c141c3dc22a2202cc828893f6d853f9d42f5d0f1c4d54cc21c2ff1724a75'
$settingsSha256 =
    '4a1f8d8b85ea52a0e247debcb295c29b428da23e59bb2a18323a39f47b4a6304'
$artifactVolume =
    'bb10browser-2444-artifacts-e23-openmax-compositor-priority-r8'
$parentEngineSha256 =
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0'
$engineSha256 =
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd'
$buildEngineSha256 =
    'e5366767a78ab5d646155fa5d7d36cd79fcdc8b0ad81887309aa8cf78e07dce9'
$patchSha256 =
    'eab81556dcd46ae89aeb57589bff9ad343fc4087a63c187f919b3469c9db7c74'
$parentCppSha256 =
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec'
$cppSha256 =
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175'
$parentHeaderSha256 =
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8'
$headerSha256 =
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31'
$parentProxySha256 =
    'a372062e0530c27616cb646bf0d6d325a388c9dd822f562a654e788f4c858b10'
$proxySha256 =
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578'
$manifestSha256 =
    '6e08dd53fdcbc31c02d67059ef47e9510123f2b672dd8a9efa373b1ccbc8572b'
$completeSha256 =
    'aa3a009f74d1231c9947117738f36ff39ae60e4d4d533a8037a8de3fa8a2db23'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'
$expectedAppCommit = '1f6259deb85e39143d75af56dca2f94ccfad5e46'
$appBaseSettingsSha256 =
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'
$oldMetrics =
    'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,' +
    'callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,' +
    'duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos'
$newMetrics =
    'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,' +
    'callback_us,queue_wait_us,queue_wait_max_us,queue_wait_samples,' +
    'queue_gets,queue_null,queue_us,position_calls,position_us,' +
    'duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos'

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
        throw "B231 generator anchor mismatch label=$Label count=$count expected=$ExpectedCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B230 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B230 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B230 generated package parent hash'
}
$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact '$buildId = 230' '$buildId = 231' 'build ID'
Replace-Exact "`$revision = 'R7'" "`$revision = 'R8'" 'revision'
Replace-Exact `
    'bb10browser-2444-artifacts-e23-openmax-pts-clock-r7' `
    $artifactVolume 'artifact volume' 2
Replace-Exact `
    "`$e23SettingsSha256 = '1afdf98849bfddf954571d1cca5275ba183476f2571e19f44f2e874455f87827'" `
    "`$e23SettingsSha256 = '$settingsSha256'" 'settings hash'
Replace-Exact `
    '"BB10Browser44-WPE2444-B230-E23OpenMaxPTSClockR7-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B231-E23OpenMaxCompositorPriorityR8-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '"bb10browser44-e23-b230-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b231-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'

# Promote current R7 hashes before assigning them as the immutable R8 parent.
Replace-Exact `
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0' `
    $engineSha256 'engine hash' 4
Replace-Exact `
    '17d553c043ea5671625b0d8c8feaba9403271a3e55ae085c626d45bd2b14a2ef' `
    $buildEngineSha256 'build engine hash' 4
Replace-Exact `
    'd22844dec5d53d5d9a2c274e0994f1e239c95a5b36b039aa918970cc68caaa42' `
    $patchSha256 'patch hash' 3
Replace-Exact `
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec' `
    $cppSha256 'C++ hash' 3
Replace-Exact `
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8' `
    $headerSha256 'header hash' 3
Replace-Exact `
    '8bb6e966979dc34bebc71fa4711c5272f306b71850ac17c04f9f6a8e2af24a1e' `
    $manifestSha256 'manifest hash' 3
Replace-Exact `
    '65a36a21a814e5b246fc33ab71d299ae4611e1df62c9ba7ef66ff47e1651039e' `
    $completeSha256 'complete hash' 3
Replace-Exact `
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04' `
    $parentEngineSha256 'parent engine hash' 3
Replace-Exact `
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6' `
    $parentCppSha256 'parent C++ hash' 3
Replace-Exact `
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6' `
    $parentHeaderSha256 'parent header hash' 3

Replace-Exact 'E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt' `
    'manifest filename' 41
Replace-Exact 'E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256' `
    'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_COMPLETE.sha256' `
    'complete filename' 4
Replace-Exact 'schema=wpe2444-e23-openmax-pts-clock-engine-v7' `
    'schema=wpe2444-e23-openmax-compositor-priority-engine-v8' `
    'engine schema'
Replace-Exact 'stage=e23-openmax-pts-clock-r7' `
    'stage=e23-openmax-compositor-priority-r8' 'engine stage'
Replace-Exact 'parent=e23-openmax-compositor-pump-r6' `
    'parent=e23-openmax-pts-clock-r7' 'engine parent'

$engineHeaderAnchor = @"
grep -Fxq header_sha256=$headerSha256 "`$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
"@
$engineHeaderReplacement = @"
grep -Fxq header_sha256=$headerSha256 "`$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
grep -Fxq parent_proxy_sha256=$parentProxySha256 "`$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
grep -Fxq proxy_sha256=$proxySha256 "`$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
"@
Replace-Exact $engineHeaderAnchor $engineHeaderReplacement.TrimEnd() `
    'engine proxy contract'

$enginePriorityAnchor =
    'grep -Fxq scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart "$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"'
$enginePriorityReplacement = @'
grep -Fxq scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart "$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
grep -Fxq compositor_update_timer_priority=-10 "$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
grep -Fxq priority_scope=platform-layer-update "$root/E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt"
'@
Replace-Exact $enginePriorityAnchor $enginePriorityReplacement.TrimEnd() `
    'engine priority contract'

Replace-Exact $oldMetrics $newMetrics 'R8 metrics' 3

$binaryMarkerAnchor = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R7 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$binaryMarkerReplacement = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R7 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $binaryMarkerAnchor $binaryMarkerReplacement `
    'R8 binary marker'
$binaryMetricsAnchor = @'
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$binaryMetricsReplacement = @'
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $binaryMetricsAnchor $binaryMetricsReplacement `
    'R8 binary queue metrics'

$settingsPromotionAnchor = @'
$settingsText = [Regex]::Replace(
    $settingsText,
    '(?m)^media-video-frame-ms=25(?=\r?$)',
    'media-video-frame-ms=16')
[IO.File]::WriteAllText(
'@
$settingsPromotionReplacement = @'
$settingsText = [Regex]::Replace(
    $settingsText,
    '(?m)^media-video-frame-ms=25(?=\r?$)',
    'media-video-frame-ms=16')
foreach ($promotion in @(
    [pscustomobject]@{ Old = 'media-video-max-lateness-ms=50'; New = 'media-video-max-lateness-ms=250' },
    [pscustomobject]@{ Old = 'media-openmax-player-repaint=on'; New = 'media-openmax-player-repaint=off' },
    [pscustomobject]@{ Old = 'media-openmax-compositor-pump=legacy'; New = 'media-openmax-compositor-pump=guarded' }
)) {
    $pattern = '(?m)^' + [Regex]::Escape($promotion.Old) + '(?=\r?$)'
    if ([Regex]::Matches($settingsText, $pattern).Count -ne 1) {
        throw "B231 settings promotion anchor mismatch: $($promotion.Old)"
    }
    $settingsText = [Regex]::Replace(
        $settingsText, $pattern, $promotion.New)
}
[IO.File]::WriteAllText(
'@
Replace-Exact $settingsPromotionAnchor $settingsPromotionReplacement `
    'winner settings promotion'

$finalSettingsAnchor = @'
        $settingsText -notmatch '(?m)^media-video-max-lateness-ms=50\r?$' -or
        $settingsText -notmatch '(?m)^media-video-codec-policy=h264-only\r?$') {
'@
$finalSettingsReplacement = @'
        $settingsText -notmatch '(?m)^media-video-max-lateness-ms=250\r?$' -or
        $settingsText -notmatch '(?m)^media-video-codec-policy=h264-only\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-frame-sync=flush\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-player-repaint=off\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-compositor-pump=guarded\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-clock-mode=pts\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-poll-ms=4\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-position-period-ms=0\r?$' -or
        $settingsText -notmatch '(?m)^media-openmax-window-mode=grouped\r?$') {
'@
Replace-Exact $finalSettingsAnchor $finalSettingsReplacement `
    'final winner settings contract'

Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '230'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '231'" `
    'PACKAGE_INPUTS build ID'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4765'" `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4768'" `
    'PACKAGE_INPUTS settings bytes'
Replace-Exact 'b230-e3-pgo-use-openmax-pts-clock-r7' `
    'b231-e3-pgo-use-openmax-compositor-priority-r8' `
    'package profile' 3
Replace-Exact 'standard-html-video-pts-clock-runtime-v7' `
    'standard-html-video-compositor-priority-runtime-v8' `
    'PACKAGE_INPUTS backend'
Replace-Exact 'wpe2444-e23-openmax-pts-clock-bar-v7' `
    'wpe2444-e23-openmax-compositor-priority-bar-v8' `
    'provenance schema'
Replace-Exact 'standard-html-video-openmax-pts-clock-runtime-v7' `
    'standard-html-video-openmax-compositor-priority-runtime-v8' `
    'provenance backend'

$packageProxyAnchor =
    "    [pscustomobject]@{ key = 'e23_header_sha256'; value = '$headerSha256' },"
$packageProxyReplacement = @"
    [pscustomobject]@{ key = 'e23_header_sha256'; value = '$headerSha256' },
    [pscustomobject]@{ key = 'e23_parent_proxy_sha256'; value = '$parentProxySha256' },
    [pscustomobject]@{ key = 'e23_proxy_sha256'; value = '$proxySha256' },
"@
Replace-Exact $packageProxyAnchor $packageProxyReplacement.TrimEnd() `
    'PACKAGE_INPUTS proxy hashes'
$packagePriorityAnchor =
    "    [pscustomobject]@{ key = 'e23_scheduler_contract'; value = 'pending-single-post-latest-frame-again-no-timer-restart' },"
$packagePriorityReplacement = @'
    [pscustomobject]@{ key = 'e23_scheduler_contract'; value = 'pending-single-post-latest-frame-again-no-timer-restart' },
    [pscustomobject]@{ key = 'e23_compositor_update_timer_priority'; value = '-10' },
    [pscustomobject]@{ key = 'e23_priority_scope'; value = 'platform-layer-update' },
'@
Replace-Exact $packagePriorityAnchor $packagePriorityReplacement.TrimEnd() `
    'PACKAGE_INPUTS priority'

$provenanceProxyAnchor =
    "    e23_header_sha256 = '$headerSha256'"
$provenanceProxyReplacement = @"
    e23_header_sha256 = '$headerSha256'
    e23_parent_proxy_sha256 = '$parentProxySha256'
    e23_proxy_sha256 = '$proxySha256'
"@
Replace-Exact $provenanceProxyAnchor $provenanceProxyReplacement.TrimEnd() `
    'provenance proxy hashes'
$provenancePriorityAnchor =
    "    e23_scheduler_contract = 'pending-single-post-latest-frame-again-no-timer-restart'"
$provenancePriorityReplacement = @'
    e23_scheduler_contract = 'pending-single-post-latest-frame-again-no-timer-restart'
    e23_compositor_update_timer_priority = -10
    e23_priority_scope = 'platform-layer-update'
'@
Replace-Exact $provenancePriorityAnchor `
    $provenancePriorityReplacement.TrimEnd() 'provenance priority'

Replace-Exact `
    "    [pscustomobject]@{ key = 'e23_app_default_player_repaint'; value = 'on' }," `
    "    [pscustomobject]@{ key = 'e23_app_default_player_repaint'; value = 'off' }," `
    'PACKAGE_INPUTS repaint default'
Replace-Exact `
    "    [pscustomobject]@{ key = 'e23_app_default_compositor_pump'; value = 'legacy' }," `
    "    [pscustomobject]@{ key = 'e23_app_default_compositor_pump'; value = 'guarded' }," `
    'PACKAGE_INPUTS pump default'
Replace-Exact `
    "    e23_app_default_player_repaint = 'on'" `
    "    e23_app_default_player_repaint = 'off'" `
    'provenance repaint default'
Replace-Exact `
    "    e23_app_default_compositor_pump = 'legacy'" `
    "    e23_app_default_compositor_pump = 'guarded'" `
    'provenance pump default'
Replace-Exact `
    "    [pscustomobject]@{ key = 'b230_player_repaint_default'; value = 'on' }," `
    "    [pscustomobject]@{ key = 'b230_player_repaint_default'; value = 'off' }," `
    'B231 repaint row'
Replace-Exact `
    "    [pscustomobject]@{ key = 'b230_compositor_pump_default'; value = 'legacy' }," `
    "    [pscustomobject]@{ key = 'b230_compositor_pump_default'; value = 'guarded' }," `
    'B231 pump row'
Replace-Exact `
    "    [pscustomobject]@{ key = 'b230_max_lateness_ms_default'; value = '50' }," `
    "    [pscustomobject]@{ key = 'b230_max_lateness_ms_default'; value = '250' }," `
    'B231 lateness row'
Replace-Exact '    media_video_max_lateness_ms = 50' `
    '    media_video_max_lateness_ms = 250' `
    'provenance lateness default'

Replace-Exact 'b230_' 'b231_' 'B231 package keys' 18
Replace-Exact `
    "    'E23_B230_OPENMAX_PTS_CLOCK_R7_BAR_BUILD_OK ' +" `
    "    'E23_B231_OPENMAX_COMPOSITOR_PRIORITY_R8_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$buildId = 231',
    'wpe2444-e23-openmax-compositor-priority-bar-v8',
    'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8',
    'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu',
    'media-openmax-player-repaint=off',
    'media-openmax-compositor-pump=guarded',
    'media-video-max-lateness-ms=250',
    'hot_baseline_settings_bytes'' ''4768',
    'b231_generated_script_sha256',
    $artifactVolume,
    $engineSha256,
    $proxySha256,
    $settingsSha256,
    'E23_B231_OPENMAX_COMPOSITOR_PRIORITY_R8_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B231 generated package marker missing: $required"
    }
}
foreach ($forbidden in @(
    '$buildId = 230',
    'wpe2444-e23-openmax-pts-clock-bar-v7',
    'b230-e3-pgo-use-openmax-pts-clock-r7'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B231 generated package retained forbidden parent token: $forbidden"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    "E23_B231_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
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
    if (-not $?) { throw "B231 $flavor final package failed" }
}
