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
    'tools\windows\Build-WPE2444B228OpenMaxFrameSyncBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b228-openmax-frame-sync-r5.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b229-openmax-compositor-pump-r6.generated.ps1'
$expectedParentGeneratedSha256 =
    '47ce09d3e921352f74887c6220aff1fa24b60b1308013861f742a36f7936a9fb'
$expectedAppCommit = 'e105ec25589f77cb7bf54d6ff179a10b41b9a8e8'
$appBaseSettingsSha256 =
    'd00fef5313407a2f994bd170d7a5a002e7fe671559df929179922bc88df25b6e'
$settingsSha256 =
    'faf77475f72ff9cc8ffe7974adda4725c03fceccbce8118afaaed2c1c5340ae1'
$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-compositor-pump-r6'
$parentEngineSha256 =
    'fa9888a6fad8da9c0dc06afd2e5a194e2fbef6ca0e03a44d86a0e1d8cbd50a13'
$engineSha256 =
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04'
$buildEngineSha256 =
    '7c0a0cb435b6024bf2b5a0d22054e75e9278e7cb7036282f65ac0de3ee9f0444'
$patchSha256 =
    'ea5f17609d7ea51c877dc0a5577cd0aa9dad5a221e6429c9dd9f620c3f4b8599'
$parentCppSha256 =
    '831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d'
$cppSha256 =
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6'
$parentHeaderSha256 =
    '19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303'
$headerSha256 =
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6'
$manifestSha256 =
    '9b7119f1e35055e259e21f2d7980f0fda36d84c8cfdb64841f38d47d34c80a4f'
$completeSha256 =
    '461918e045630cd88fe8a487c334799fd02587173d4890677368224f75d0224c'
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
        throw "B229 generator anchor mismatch label=$Label count=$count"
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
        throw "B229 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B228 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B228 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B228 generated package template hash'
}
$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact '$buildId = 228' '$buildId = 229' 'build ID'
Replace-Exact "`$revision = 'R5'" "`$revision = 'R6'" 'revision'
Replace-Exact `
    "`$expectedAppCommit = 'bb31f975f52c3371c476abe8301c65e4595a603e'" `
    "`$expectedAppCommit = '$expectedAppCommit'" 'app commit'
Replace-Exact `
    "`$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-frame-sync-r5'" `
    "`$artifactVolume = '$artifactVolume'" 'artifact volume'
Replace-Exact `
    "`$e23SettingsSha256 = 'f031fc6a5590ad98fa619152b6e91123c9d60cf0de100f6dd5f11efeadf66ea5'" `
    "`$e23SettingsSha256 = '$settingsSha256'" 'settings hash'
Replace-Exact `
    '"BB10Browser44-WPE2444-B228-E23OpenMaxFrameSyncR5-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B229-E23OpenMaxCompositorPumpR6-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '"BB10Browser44-WPE2444-B228-E23R5AppBase-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B229-E23R6AppBase-$BuildFlavor-Rooted.bar"' `
    'app-base BAR'
Replace-Exact `
    '"bb10browser44-e23-b228-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b229-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-Exact `
    "[int](Get-RequiredProperty `$appBaseProvenance 'build_id') -ne 228" `
    "[int](Get-RequiredProperty `$appBaseProvenance 'build_id') -ne 229" `
    'app-base build ID'
Replace-Exact `
    "'b228-e3-pgo-use-r4'" "'b229-e3-pgo-use-r4'" `
    'app-base package profile'
Replace-Exact `
    "`$appBaseSettingsSha256 -cne 'fc680c9c676fbccc9ccea70d11493f635d17e441a13f44594e0aa0db525b2cab'" `
    "`$appBaseSettingsSha256 -cne '$appBaseSettingsSha256'" `
    'app-base settings hash'

$overlaySettingsAnchor = @'
foreach ($requiredSetting in @(
    'media-openmax-frame-sync=finish',
    'media-openmax-player-repaint=on'
)) {
'@
$overlaySettingsContract = @'
foreach ($requiredSetting in @(
    'media-openmax-frame-sync=flush',
    'media-openmax-player-repaint=on',
    'media-openmax-compositor-pump=guarded'
)) {
'@
Replace-Exact $overlaySettingsAnchor $overlaySettingsContract `
    'R6 app-base settings'

$engineContractPattern =
    '(?ms)^test -s "\$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST\.txt"\n' +
    '.*?^\(cd "\$parent_root" && sha256sum -c ' +
    'E10_GSTREAMER_DOM_COMPLETE\.sha256\)$'
$engineContractRegex = [Regex]::new($engineContractPattern)
if ($engineContractRegex.Matches($script:text).Count -ne 1) {
    throw 'B229 generator anchor mismatch label=R6 engine contract'
}
$newEngineContract = @"
test -s "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
test "`$(sha256sum "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt" | awk '{print `$1}')" = '$manifestSha256'
grep -Fxq schema=wpe2444-e23-openmax-compositor-pump-engine-v6 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq stage=e23-openmax-compositor-pump-r6 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq parent=e23-openmax-frame-sync-r5 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=$parentEngineSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=$engineSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq build_engine_sha256=$buildEngineSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=$patchSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq parent_cpp_sha256=$parentCppSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq cpp_sha256=$cppSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq parent_header_sha256=$parentHeaderSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq header_sha256=$headerSha256 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq target_max_dimensions=720x720 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq target_fps=60 "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq frame_sync_modes=finish,flush,none "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq app_default_frame_sync=flush "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq player_repaint_modes=on,off "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq app_default_player_repaint=on "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq compositor_pump_modes=guarded,legacy "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq default_compositor_pump=guarded "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq typed_mp4=openmax "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq type_less_mp4=openmax-url-aware "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq non_mp4_fallback=gstreamer "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq media_source=on "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq web_audio=on "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq pgo_stage=e3-use "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt"
test -s "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_COMPLETE.sha256"
test "`$(sha256sum "`$root/E23_OPENMAX_COMPOSITOR_PUMP_R6_COMPLETE.sha256" | awk '{print `$1}')" = '$completeSha256'
test -s "`$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "`$root" && sha256sum -c E23_OPENMAX_COMPOSITOR_PUMP_R6_COMPLETE.sha256)
(cd "`$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
"@
$script:text = $engineContractRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newEngineContract
    }, 1)
Replace-AllExact 'E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt' 1 `
    'engine manifest evidence copy'
Replace-AllExact 'E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256' `
    'E23_OPENMAX_COMPOSITOR_PUMP_R6_COMPLETE.sha256' 1 `
    'engine completion evidence copy'

$markerAnchor = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R3 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$markerContract = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R6 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $markerAnchor $markerContract 'R6 binary markers'

Replace-AllExact 'b228-e3-pgo-use-openmax-frame-sync-r5' `
    'b229-e3-pgo-use-openmax-compositor-pump-r6' 3 `
    'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '228'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '229'" `
    'PACKAGE_INPUTS build ID'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4607'" `
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4644'" `
    'PACKAGE_INPUTS settings bytes'

$packageRowsPattern =
    "(?ms)^    \[pscustomobject\]@\{ key = 'e23_openmax_texturemapper';.*?" +
    "^    \[pscustomobject\]@\{ key = 'b228_generated_script_sha256';.*?\},$"
$packageRowsRegex = [Regex]::new($packageRowsPattern)
if ($packageRowsRegex.Matches($script:text).Count -ne 1) {
    throw 'B229 generator anchor mismatch label=PACKAGE_INPUTS R6 rows'
}
$newPackageRows = @"
    [pscustomobject]@{ key = 'e23_openmax_texturemapper'; value = 'standard-html-video-compositor-pump-runtime-v6' },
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
    [pscustomobject]@{ key = 'e23_default_compositor_pump'; value = 'guarded' },
    [pscustomobject]@{ key = 'e23_scheduler_contract'; value = 'pending-single-post-latest-frame-again-no-timer-restart' },
    [pscustomobject]@{ key = 'e23_frame_metrics'; value = 'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us' },
    [pscustomobject]@{ key = 'e23_decoder'; value = 'openmaxal-h264' },
    [pscustomobject]@{ key = 'e23_audio'; value = 'openmaxal-aac-output-mix' },
    [pscustomobject]@{ key = 'e23_render'; value = 'screen-nv12-eglimage-external-oes-texturemapper' },
    [pscustomobject]@{ key = 'e23_external_screen_overlay'; value = 'off' },
    [pscustomobject]@{ key = 'e23_javascript_playback_bridge'; value = 'off' },
    [pscustomobject]@{ key = 'b229_media_frame_ms'; value = '16' },
    [pscustomobject]@{ key = 'b229_frame_sync_default'; value = 'flush' },
    [pscustomobject]@{ key = 'b229_player_repaint_default'; value = 'on' },
    [pscustomobject]@{ key = 'b229_compositor_pump_default'; value = 'guarded' },
    [pscustomobject]@{ key = 'b229_app_base_bar_sha256'; value = (Get-LowerSha256 `$appBaseBar) },
    [pscustomobject]@{ key = 'b229_app_base_entry_sha256'; value = `$appBaseEntrySha256 },
    [pscustomobject]@{ key = 'b229_app_base_settings_sha256'; value = `$appBaseSettingsSha256 },
    [pscustomobject]@{ key = 'b229_youtube_policy'; value = 'progressive-h264-aac-with-mse-query-control' },
    [pscustomobject]@{ key = 'b229_youtube_policy_sha256'; value = '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297' },
    [pscustomobject]@{ key = 'b229_browser_integration_sha256'; value = 'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94' },
    [pscustomobject]@{ key = 'b229_parent_packaging_tool_commit'; value = `$expectedToolCommit },
    [pscustomobject]@{ key = 'b229_e23_generator_commit'; value = `$e23GeneratorCommit },
    [pscustomobject]@{ key = 'b229_generated_script_sha256'; value = `$e23GeneratedScriptSha256 },
"@
$script:text = $packageRowsRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newPackageRows.TrimEnd()
    }, 1)

$provenancePattern =
    "(?ms)^    schema = 'wpe2444-e23-openmax-frame-sync-bar-v5'\n" +
    '.*?^    packaging_tool_commit = \$expectedToolCommit$'
$provenanceRegex = [Regex]::new($provenancePattern)
if ($provenanceRegex.Matches($script:text).Count -ne 1) {
    throw 'B229 generator anchor mismatch label=R6 provenance rows'
}
$newProvenance = @"
    schema = 'wpe2444-e23-openmax-compositor-pump-bar-v6'
    media_backend = 'standard-html-video-openmax-compositor-pump-runtime-v6'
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
    e23_default_compositor_pump = 'guarded'
    e23_scheduler_contract = 'pending-single-post-latest-frame-again-no-timer-restart'
    e23_standard_frame_metrics = 'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us'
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
    "    unstripped_install_engine_sha256 = 'fa9888a6fad8da9c0dc06afd2e5a194e2fbef6ca0e03a44d86a0e1d8cbd50a13'" `
    "    unstripped_install_engine_sha256 = '$engineSha256'" `
    'unstripped install engine hash'
Replace-Exact `
    "    unstripped_build_engine_sha256 = '0ede342785235ce63eb15f1a29ab0cf8563ac8ccb16a74e3b5ad7e0704d5fb94'" `
    "    unstripped_build_engine_sha256 = '$buildEngineSha256'" `
    'unstripped build engine hash'
Replace-Exact `
    "    'E23_B228_OPENMAX_FRAME_SYNC_R5_BAR_BUILD_OK ' +" `
    "    'E23_B229_OPENMAX_COMPOSITOR_PUMP_R6_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace('B228', 'B229').
    Replace('b228_', 'b229_')
$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$buildId = 229',
    'wpe2444-e23-openmax-compositor-pump-bar-v6',
    'E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5',
    'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6',
    'pump=%s posts=%llu callbacks=%llu callback_us=%llu',
    'media-openmax-frame-sync=flush',
    'media-openmax-player-repaint=on',
    'media-openmax-compositor-pump=guarded',
    'media-video-frame-ms=16',
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4644'",
    'b229_e23_generator_commit',
    'b229_generated_script_sha256',
    $artifactVolume,
    $engineSha256,
    $patchSha256,
    $cppSha256,
    $settingsSha256,
    $expectedAppCommit,
    'E23_B229_OPENMAX_COMPOSITOR_PUMP_R6_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B229 generated package marker missing: $required"
    }
}
foreach ($forbidden in @(
    '$buildId = 228',
    'wpe2444-e23-openmax-frame-sync-bar-v5',
    'E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt',
    'b228-e3-pgo-use-openmax-frame-sync-r5',
    'media-openmax-frame-sync=finish'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B229 generated package retained forbidden parent token: $forbidden"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E23_B229_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    $appBaseBarRel =
        "BB10Browser44-WPE2444-B229-E23R6AppBase-$flavor-Rooted.bar"
    $appBaseBar = Join-Path $E23Root $appBaseBarRel
    $appBaseProvenance = "$appBaseBar.provenance.json"
    if ((Test-Path -LiteralPath $appBaseBar) -xor
            (Test-Path -LiteralPath $appBaseProvenance)) {
        throw "Partial B229 app-base output exists: $flavor"
    }
    if (-not (Test-Path -LiteralPath $appBaseBar -PathType Leaf)) {
        $runtimeVolume =
            "bb10browser-2444-runtime-b229-e23-r6-app-base-$($flavor.ToLowerInvariant())"
        & (Join-Path $E23Root 'tools\windows\Build-WPE2444Bar.ps1') `
            -OutputBar $appBaseBarRel `
            -ArtifactVolume $appBaseArtifactVolume `
            -DepsVolume $appBaseDepsVolume `
            -RuntimeVolume $runtimeVolume `
            -BuildId 229 -BuildFlavor $flavor -RequireE3PgoUse `
            -PinnedAppCommit $expectedAppCommit -IntermediateE3AppBase
        if (-not $?) { throw "B229 $flavor current-app base build failed" }
    }
    $appBaseBuildProvenance =
        Get-Content -Raw -LiteralPath $appBaseProvenance | ConvertFrom-Json
    $appBaseStaging = "$($appBaseBuildProvenance.staging_dir)"
    if ([string]::IsNullOrWhiteSpace($appBaseStaging) -or
            -not (Test-Path -LiteralPath $appBaseStaging -PathType Container)) {
        throw "B229 $flavor current-app base staging is unavailable"
    }
    $appBaseAuditArgs = @{
        BarRel = $appBaseBarRel
        AppRoot = $E23Root
        StagingDir = $appBaseStaging
        ExpectedBuildId = 229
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
        ExpectedHotBaselineSettingsBytesOverride = 4644
        IntermediateE3AppBase = $true
    }
    & (Join-Path $E23Root 'tools\windows\Audit-WPE2444Bar.ps1') `
        @appBaseAuditArgs
    if (-not $?) { throw "B229 $flavor current-app base audit failed" }

    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot `
        -E23Root $E23Root -AppBaseRoot $E23Root `
        -AppBaseBarRel $appBaseBarRel
    if (-not $?) { throw "B229 $flavor final package failed" }
}
