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
    'tools\windows\Build-WPE2444B229OpenMaxCompositorPumpBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b229-openmax-compositor-pump-r6.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b230-openmax-pts-clock-r7.generated.ps1'
$expectedParentGeneratedSha256 =
    '3b6326a7c24d6727950573f7df55417ddd88fe180348ca6e6d435af91e04a549'
$expectedAppCommit = '1f6259deb85e39143d75af56dca2f94ccfad5e46'
$appBaseSettingsSha256 =
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'
$settingsSha256 =
    '1afdf98849bfddf954571d1cca5275ba183476f2571e19f44f2e874455f87827'
$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-pts-clock-r7'
$parentEngineSha256 =
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04'
$engineSha256 =
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0'
$buildEngineSha256 =
    '17d553c043ea5671625b0d8c8feaba9403271a3e55ae085c626d45bd2b14a2ef'
$patchSha256 =
    'd22844dec5d53d5d9a2c274e0994f1e239c95a5b36b039aa918970cc68caaa42'
$parentCppSha256 =
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6'
$cppSha256 =
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec'
$parentHeaderSha256 =
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6'
$headerSha256 =
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8'
$manifestSha256 =
    '8bb6e966979dc34bebc71fa4711c5272f306b71850ac17c04f9f6a8e2af24a1e'
$completeSha256 =
    '65a36a21a814e5b246fc33ab71d299ae4611e1df62c9ba7ef66ff47e1651039e'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne 1) {
        throw "B230 generator anchor mismatch label=$Label count=$count"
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
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B230 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B229 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B229 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B229 generated package template hash'
}
$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact '$buildId = 229' '$buildId = 230' 'build ID'
Replace-Exact "`$revision = 'R6'" "`$revision = 'R7'" 'revision'
Replace-Exact `
    "`$expectedAppCommit = 'e105ec25589f77cb7bf54d6ff179a10b41b9a8e8'" `
    "`$expectedAppCommit = '$expectedAppCommit'" 'app commit'
Replace-Exact `
    "`$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-compositor-pump-r6'" `
    "`$artifactVolume = '$artifactVolume'" 'artifact volume'
Replace-Exact `
    "`$e23SettingsSha256 = 'faf77475f72ff9cc8ffe7974adda4725c03fceccbce8118afaaed2c1c5340ae1'" `
    "`$e23SettingsSha256 = '$settingsSha256'" 'settings hash'
Replace-Exact `
    '"BB10Browser44-WPE2444-B229-E23OpenMaxCompositorPumpR6-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B230-E23OpenMaxPTSClockR7-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '"BB10Browser44-WPE2444-B229-E23R6AppBase-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B230-E23R7AppBase-$BuildFlavor-Rooted.bar"' `
    'app-base BAR'
Replace-Exact `
    '"bb10browser44-e23-b229-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b230-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-Exact `
    "[int](Get-RequiredProperty `$appBaseProvenance 'build_id') -ne 229" `
    "[int](Get-RequiredProperty `$appBaseProvenance 'build_id') -ne 230" `
    'app-base build ID'
Replace-Exact `
    "'b229-e3-pgo-use-r4'" "'b230-e3-pgo-use-r4'" `
    'app-base package profile'
Replace-Exact `
    "`$appBaseSettingsSha256 -cne 'd00fef5313407a2f994bd170d7a5a002e7fe671559df929179922bc88df25b6e'" `
    "`$appBaseSettingsSha256 -cne '$appBaseSettingsSha256'" `
    'app-base settings hash'

$overlaySettingsAnchor = @'
foreach ($requiredSetting in @(
    'media-openmax-frame-sync=flush',
    'media-openmax-player-repaint=on',
    'media-openmax-compositor-pump=guarded'
)) {
'@
$overlaySettingsContract = @'
foreach ($requiredSetting in @(
    'media-openmax-frame-sync=flush',
    'media-openmax-player-repaint=on',
    'media-openmax-compositor-pump=legacy',
    'media-openmax-clock-mode=pts',
    'media-openmax-poll-ms=4',
    'media-openmax-position-period-ms=0',
    'media-openmax-window-mode=grouped'
)) {
'@
Replace-Exact $overlaySettingsAnchor $overlaySettingsContract `
    'R7 app-base settings'

$engineContractPattern =
    '(?ms)^test -s "\$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST\.txt"\n' +
    '.*?^\(cd "\$parent_root" && sha256sum -c ' +
    'E10_GSTREAMER_DOM_COMPLETE\.sha256\)$'
$engineContractRegex = [Regex]::new($engineContractPattern)
if ($engineContractRegex.Matches($script:text).Count -ne 1) {
    throw 'B230 generator anchor mismatch label=R7 engine contract'
}
$newEngineContract = @"
test -s "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
test "`$(sha256sum "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt" | awk '{print `$1}')" = '$manifestSha256'
grep -Fxq schema=wpe2444-e23-openmax-pts-clock-engine-v7 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq stage=e23-openmax-pts-clock-r7 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq parent=e23-openmax-compositor-pump-r6 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=$parentEngineSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=$engineSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq build_engine_sha256=$buildEngineSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=$patchSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq parent_cpp_sha256=$parentCppSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq cpp_sha256=$cppSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq parent_header_sha256=$parentHeaderSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq header_sha256=$headerSha256 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq target_max_dimensions=720x720 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq target_fps=60 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq frame_sync_modes=finish,flush,none "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq app_default_frame_sync=flush "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq player_repaint_modes=on,off "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq app_default_player_repaint=on "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq compositor_pump_modes=guarded,legacy "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq default_compositor_pump=guarded "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq clock_modes=pts,openmax,queue "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq app_default_clock_mode=pts "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq poll_intervals_ms=1,2,4,8,16 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq app_default_poll_ms=4 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq position_period_ms=0..250 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq app_default_position_period_ms=0 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq window_modes=grouped,standalone "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq app_default_window_mode=grouped "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq eos_contract=null-buffer-item "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq typed_mp4=openmax "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq type_less_mp4=openmax-url-aware "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq non_mp4_fallback=gstreamer "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq media_source=on "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq web_audio=on "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq pgo_stage=e3-use "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq build_parallelism=8 "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "`$root/E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt"
test -s "`$root/E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256"
test "`$(sha256sum "`$root/E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256" | awk '{print `$1}')" = '$completeSha256'
test -s "`$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "`$root" && sha256sum -c E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256)
(cd "`$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
"@
$script:text = $engineContractRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newEngineContract
    }, 1)
Replace-AllExact 'E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt' 1 `
    'engine manifest evidence copy'
Replace-AllExact 'E23_OPENMAX_COMPOSITOR_PUMP_R6_COMPLETE.sha256' `
    'E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256' 1 `
    'engine completion evidence copy'

$markerAnchor = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R6 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$markerContract = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R7 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'clock=%s poll_ms=%u position_period_ms=%u max_lateness_ms=%u window=%s' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=first-frame status=pass elapsed_us=%llu pts_us=%lld size=%dx%d' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=queue-eos status=pass decoded=%llu polls=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'queue_gets=%llu queue_null=%llu queue_us=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $markerAnchor $markerContract 'R7 binary markers'

Replace-AllExact 'b229-e3-pgo-use-openmax-compositor-pump-r6' `
    'b230-e3-pgo-use-openmax-pts-clock-r7' 3 `
    'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '229'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '230'" `
    'PACKAGE_INPUTS build ID'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4644'" `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4765'" `
    'PACKAGE_INPUTS settings bytes'

$packageRowsPattern =
    "(?ms)^    \[pscustomobject\]@\{ key = 'e23_openmax_texturemapper';.*?" +
    "^    \[pscustomobject\]@\{ key = 'b229_generated_script_sha256';.*?\},$"
$packageRowsRegex = [Regex]::new($packageRowsPattern)
if ($packageRowsRegex.Matches($script:text).Count -ne 1) {
    throw 'B230 generator anchor mismatch label=PACKAGE_INPUTS R7 rows'
}
$newPackageRows = @"
    [pscustomobject]@{ key = 'e23_openmax_texturemapper'; value = 'standard-html-video-pts-clock-runtime-v7' },
    [pscustomobject]@{ key = 'e23_typed_mp4'; value = 'openmax' },
    [pscustomobject]@{ key = 'e23_type_less_mp4'; value = 'openmax-url-aware' },
    [pscustomobject]@{ key = 'e23_non_mp4_fallback'; value = 'gstreamer' },
    [pscustomobject]@{ key = 'e23_artifact_volume'; value = '$artifactVolume' },
    [pscustomobject]@{ key = 'e23_parent_engine_sha256'; value = '$parentEngineSha256' },
    [pscustomobject]@{ key = 'e23_install_engine_sha256'; value = '$engineSha256' },
    [pscustomobject]@{ key = 'e23_build_engine_sha256'; value = '$buildEngineSha256' },
    [pscustomobject]@{ key = 'e23_patch_sha256'; value = '$patchSha256' },
    [pscustomobject]@{ key = 'e23_parent_cpp_sha256'; value = '$parentCppSha256' },
    [pscustomobject]@{ key = 'e23_cpp_sha256'; value = '$cppSha256' },
    [pscustomobject]@{ key = 'e23_parent_header_sha256'; value = '$parentHeaderSha256' },
    [pscustomobject]@{ key = 'e23_header_sha256'; value = '$headerSha256' },
    [pscustomobject]@{ key = 'e23_manifest_sha256'; value = '$manifestSha256' },
    [pscustomobject]@{ key = 'e23_complete_sha256'; value = '$completeSha256' },
    [pscustomobject]@{ key = 'e23_target_max_dimensions'; value = '720x720' },
    [pscustomobject]@{ key = 'e23_target_fps'; value = '60' },
    [pscustomobject]@{ key = 'e23_frame_sync_modes'; value = 'finish,flush,none' },
    [pscustomobject]@{ key = 'e23_app_default_frame_sync'; value = 'flush' },
    [pscustomobject]@{ key = 'e23_player_repaint_modes'; value = 'on,off' },
    [pscustomobject]@{ key = 'e23_app_default_player_repaint'; value = 'on' },
    [pscustomobject]@{ key = 'e23_compositor_pump_modes'; value = 'guarded,legacy' },
    [pscustomobject]@{ key = 'e23_engine_default_compositor_pump'; value = 'guarded' },
    [pscustomobject]@{ key = 'e23_app_default_compositor_pump'; value = 'legacy' },
    [pscustomobject]@{ key = 'e23_scheduler_contract'; value = 'pending-single-post-latest-frame-again-no-timer-restart' },
    [pscustomobject]@{ key = 'e23_clock_modes'; value = 'pts,openmax,queue' },
    [pscustomobject]@{ key = 'e23_app_default_clock_mode'; value = 'pts' },
    [pscustomobject]@{ key = 'e23_poll_intervals_ms'; value = '1,2,4,8,16' },
    [pscustomobject]@{ key = 'e23_app_default_poll_ms'; value = '4' },
    [pscustomobject]@{ key = 'e23_position_period_ms'; value = '0..250' },
    [pscustomobject]@{ key = 'e23_app_default_position_period_ms'; value = '0' },
    [pscustomobject]@{ key = 'e23_window_modes'; value = 'grouped,standalone' },
    [pscustomobject]@{ key = 'e23_app_default_window_mode'; value = 'grouped' },
    [pscustomobject]@{ key = 'e23_eos_contract'; value = 'null-buffer-item' },
    [pscustomobject]@{ key = 'e23_frame_metrics'; value = 'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos' },
    [pscustomobject]@{ key = 'e23_decoder'; value = 'openmaxal-h264' },
    [pscustomobject]@{ key = 'e23_audio'; value = 'openmaxal-aac-output-mix' },
    [pscustomobject]@{ key = 'e23_render'; value = 'screen-nv12-eglimage-external-oes-texturemapper' },
    [pscustomobject]@{ key = 'e23_external_screen_overlay'; value = 'off' },
    [pscustomobject]@{ key = 'e23_javascript_playback_bridge'; value = 'off' },
    [pscustomobject]@{ key = 'b230_media_frame_ms'; value = '16' },
    [pscustomobject]@{ key = 'b230_frame_sync_default'; value = 'flush' },
    [pscustomobject]@{ key = 'b230_player_repaint_default'; value = 'on' },
    [pscustomobject]@{ key = 'b230_compositor_pump_default'; value = 'legacy' },
    [pscustomobject]@{ key = 'b230_clock_mode_default'; value = 'pts' },
    [pscustomobject]@{ key = 'b230_poll_ms_default'; value = '4' },
    [pscustomobject]@{ key = 'b230_position_period_ms_default'; value = '0' },
    [pscustomobject]@{ key = 'b230_window_mode_default'; value = 'grouped' },
    [pscustomobject]@{ key = 'b230_max_lateness_ms_default'; value = '50' },
    [pscustomobject]@{ key = 'b230_app_base_bar_sha256'; value = (Get-LowerSha256 `$appBaseBar) },
    [pscustomobject]@{ key = 'b230_app_base_entry_sha256'; value = `$appBaseEntrySha256 },
    [pscustomobject]@{ key = 'b230_app_base_settings_sha256'; value = `$appBaseSettingsSha256 },
    [pscustomobject]@{ key = 'b230_youtube_policy'; value = 'progressive-h264-aac-with-mse-query-control' },
    [pscustomobject]@{ key = 'b230_youtube_policy_sha256'; value = '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297' },
    [pscustomobject]@{ key = 'b230_browser_integration_sha256'; value = 'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94' },
    [pscustomobject]@{ key = 'b230_parent_packaging_tool_commit'; value = `$expectedToolCommit },
    [pscustomobject]@{ key = 'b230_e23_generator_commit'; value = `$e23GeneratorCommit },
    [pscustomobject]@{ key = 'b230_generated_script_sha256'; value = `$e23GeneratedScriptSha256 },
"@
$script:text = $packageRowsRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newPackageRows.TrimEnd()
    }, 1)

$provenancePattern =
    "(?ms)^    schema = 'wpe2444-e23-openmax-compositor-pump-bar-v6'\n" +
    '.*?^    packaging_tool_commit = \$expectedToolCommit$'
$provenanceRegex = [Regex]::new($provenancePattern)
if ($provenanceRegex.Matches($script:text).Count -ne 1) {
    throw 'B230 generator anchor mismatch label=R7 provenance rows'
}
$newProvenance = @"
    schema = 'wpe2444-e23-openmax-pts-clock-bar-v7'
    media_backend = 'standard-html-video-openmax-pts-clock-runtime-v7'
    e23_parent_engine_sha256 = '$parentEngineSha256'
    e23_install_engine_sha256 = '$engineSha256'
    e23_build_engine_sha256 = '$buildEngineSha256'
    e23_patch_sha256 = '$patchSha256'
    e23_parent_cpp_sha256 = '$parentCppSha256'
    e23_cpp_sha256 = '$cppSha256'
    e23_parent_header_sha256 = '$parentHeaderSha256'
    e23_header_sha256 = '$headerSha256'
    e23_manifest_sha256 = '$manifestSha256'
    e23_complete_sha256 = '$completeSha256'
    e23_target_max_dimensions = '720x720'
    e23_target_fps = 60
    e23_decoder = 'openmaxal-h264'
    e23_audio = 'openmaxal-aac-output-mix'
    e23_render = 'screen-nv12-eglimage-external-oes-texturemapper'
    e23_external_holepunch = 'on-backend-registration-only'
    e23_external_screen_overlay = 'off'
    e23_javascript_playback_bridge = 'off'
    e23_frame_sync_modes = 'finish,flush,none'
    e23_app_default_frame_sync = 'flush'
    e23_player_repaint_modes = 'on,off'
    e23_app_default_player_repaint = 'on'
    e23_compositor_pump_modes = 'guarded,legacy'
    e23_engine_default_compositor_pump = 'guarded'
    e23_app_default_compositor_pump = 'legacy'
    e23_scheduler_contract = 'pending-single-post-latest-frame-again-no-timer-restart'
    e23_clock_modes = 'pts,openmax,queue'
    e23_app_default_clock_mode = 'pts'
    e23_poll_intervals_ms = '1,2,4,8,16'
    e23_app_default_poll_ms = 4
    e23_position_period_ms = '0..250'
    e23_app_default_position_period_ms = 0
    e23_window_modes = 'grouped,standalone'
    e23_app_default_window_mode = 'grouped'
    e23_eos_contract = 'null-buffer-item'
    e23_standard_frame_metrics = 'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos'
    e23_typed_mp4 = 'openmax'
    e23_type_less_mp4 = 'openmax-url-aware'
    e23_non_mp4_fallback = 'gstreamer'
    youtube_policy = 'progressive-h264-aac-with-mse-query-control'
    youtube_policy_sha256 = '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297'
    browser_integration_sha256 = 'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
    app_base_bar_sha256 = Get-LowerSha256 `$appBaseBar
    app_base_entry_sha256 = `$appBaseEntrySha256
    app_base_settings_sha256 = `$appBaseSettingsSha256
    e23_generator_commit = `$e23GeneratorCommit
    generated_script_sha256 = `$e23GeneratedScriptSha256
    packaging_tool_commit = `$expectedToolCommit
"@
$script:text = $provenanceRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newProvenance.TrimEnd()
    }, 1)

Replace-Exact `
    "    unstripped_install_engine_sha256 = 'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04'" `
    "    unstripped_install_engine_sha256 = '$engineSha256'" `
    'unstripped install engine hash'
Replace-Exact `
    "    unstripped_build_engine_sha256 = '7c0a0cb435b6024bf2b5a0d22054e75e9278e7cb7036282f65ac0de3ee9f0444'" `
    "    unstripped_build_engine_sha256 = '$buildEngineSha256'" `
    'unstripped build engine hash'
Replace-Exact `
    "    'E23_B229_OPENMAX_COMPOSITOR_PUMP_R6_BAR_BUILD_OK ' +" `
    "    'E23_B230_OPENMAX_PTS_CLOCK_R7_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace('B229', 'B230').
    Replace('b229_', 'b230_')
$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$buildId = 230',
    'wpe2444-e23-openmax-pts-clock-bar-v7',
    'E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6',
    'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7',
    'BB10_QNX_OPENMAX_E23_R7 stage=play status=begin',
    'queue_gets=%llu queue_null=%llu queue_us=%llu',
    'media-openmax-frame-sync=flush',
    'media-openmax-player-repaint=on',
    'media-openmax-compositor-pump=legacy',
    'media-openmax-clock-mode=pts',
    'media-openmax-poll-ms=4',
    'media-openmax-position-period-ms=0',
    'media-openmax-window-mode=grouped',
    'media-video-frame-ms=16',
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4765'",
    'b230_e23_generator_commit',
    'b230_generated_script_sha256',
    $artifactVolume,
    $engineSha256,
    $patchSha256,
    $cppSha256,
    $settingsSha256,
    $expectedAppCommit,
    'E23_B230_OPENMAX_PTS_CLOCK_R7_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B230 generated package marker missing: $required"
    }
}
foreach ($forbidden in @(
    '$buildId = 229',
    'wpe2444-e23-openmax-compositor-pump-bar-v6',
    'E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt',
    'b229-e3-pgo-use-openmax-compositor-pump-r6',
    'media-openmax-compositor-pump=guarded'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B230 generated package retained forbidden parent token: $forbidden"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E23_B230_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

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
        if (-not $?) { throw "B230 $flavor current-app base build failed" }
    }
    $appBaseBuildProvenance =
        Get-Content -Raw -LiteralPath $appBaseProvenance | ConvertFrom-Json
    $appBaseStaging = "$($appBaseBuildProvenance.staging_dir)"
    if ([string]::IsNullOrWhiteSpace($appBaseStaging) -or
            -not (Test-Path -LiteralPath $appBaseStaging -PathType Container)) {
        throw "B230 $flavor current-app base staging is unavailable"
    }
    $appBaseAuditArgs = @{
        BarRel = $appBaseBarRel
        AppRoot = $E23Root
        StagingDir = $appBaseStaging
        ExpectedBuildId = 230
        ExpectedFlavor = $flavor
        RequireScrollPriorityV12 = $true
        RequireQnxInteractiveQoSV13 = $true
        RequireKineticRecoveryV14 = $true
        RequireIdleCompositorV15 = $true
        RequireKineticProgressV16 = $true
        RequireInputPriorityV17 = $true
        RequireMotionIsolationV18 = $true
        RequireScrollQueueV19 = $true
        RequireInputGateV20 = $true
        RequireWorkerMicrotaskFairnessV1 = $true
        RequireQnxMessagePortDispatchV1 = $true
        RequireQnxShortDigestV1 = $true
        RequireQnxFlatShmCacheV1 = $true
        RequireQnxArmJitGateV1 = $true
        RequireQnxLaunchFailureV1 = $true
        RequireQnxSoftfpJitAbiV1 = $true
        RequireE3PgoUse = $true
        ExpectedHotBaselineSettingsSha256Override = $appBaseSettingsSha256
        ExpectedHotBaselineSettingsBytesOverride = 4765
        IntermediateE3AppBase = $true
    }
    & (Join-Path $E23Root 'tools\windows\Audit-WPE2444Bar.ps1') `
        @appBaseAuditArgs
    if (-not $?) { throw "B230 $flavor current-app base audit failed" }

    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot `
        -E23Root $E23Root -AppBaseRoot $E23Root `
        -AppBaseBarRel $appBaseBarRel
    if (-not $?) { throw "B230 $flavor final package failed" }
}
