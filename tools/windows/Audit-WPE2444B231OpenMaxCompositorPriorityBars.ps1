param(
    [ValidateSet('Debug')]
    [string]$BuildFlavor = 'Debug',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$AuditRoot = 'C:\bb10dev\BB10Browser44-E23'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.IO.Compression.FileSystem

$genericAudit = Join-Path $AuditRoot 'tools\windows\Audit-WPE2444Bar.ps1'
$expectedBarSha256 =
    'ba2d48bcf54ad9b1c0b5f361dc958990775077d8c3ac80e70d4c5769fceb3754'
$expectedEntrySha256 =
    'b63858945edafb5348ac9cc099ebd9eedd16f45758befe026e597b197d42838d'
$expectedSettingsSha256 =
    '4a1f8d8b85ea52a0e247debcb295c29b428da23e59bb2a18323a39f47b4a6304'
$expectedEngineSha256 =
    '286ea6e7821ece01aa0e99a6c662c5d7eb94c05c18742316051533d3621189c1'
$expectedWebProcessSha256 =
    '67448f76a532f266edae3005e63fadac317a955725b00de380133751efc1a7e1'
$expectedNetworkProcessSha256 =
    'faa8284cf194d7906e5eab5d9136b3be0f125d7901cf08ba63bc015e82001db3'
$expectedIntegrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$expectedVp9Sha256 =
    '41fb1aae29fa6e0c32aa7522616df0f2e13787aecb04b59c213ac623d533e3b3'
$expectedParentEngineSha256 =
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0'
$expectedInstallEngineSha256 =
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd'
$expectedBuildEngineSha256 =
    'e5366767a78ab5d646155fa5d7d36cd79fcdc8b0ad81887309aa8cf78e07dce9'
$expectedPatchSha256 =
    'eab81556dcd46ae89aeb57589bff9ad343fc4087a63c187f919b3469c9db7c74'
$expectedParentCppSha256 =
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec'
$expectedCppSha256 =
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175'
$expectedParentHeaderSha256 =
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8'
$expectedHeaderSha256 =
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31'
$expectedParentProxySha256 =
    'a372062e0530c27616cb646bf0d6d325a388c9dd822f562a654e788f4c858b10'
$expectedProxySha256 =
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578'
$expectedManifestSha256 =
    '6e08dd53fdcbc31c02d67059ef47e9510123f2b672dd8a9efa373b1ccbc8572b'
$expectedCompleteSha256 =
    'aa3a009f74d1231c9947117738f36ff39ae60e4d4d533a8037a8de3fa8a2db23'
$expectedGeneratedScriptSha256 =
    'c75a93433e480fcc6c8fc07752a30fe993afa07cff759aa9163d28ca4100cbcb'
$expectedGeneratorCommit = '0f6a4b5e32ba0e28a6cb77529cd0af1e70a5021e'
$expectedPackagingCommit = 'c21872c0be00a205cefa355fe18e8bd9ced6f517'
$expectedAppCommit = '1f6259deb85e39143d75af56dca2f94ccfad5e46'
$expectedAppBaseBarSha256 =
    '4259424f34342ee36a01b2e1981cae22fc13bcee340f534c26d83d7206377f71'
$expectedAppBaseSettingsSha256 =
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'
$expectedMetrics =
    'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,' +
    'callback_us,queue_wait_us,queue_wait_max_us,queue_wait_samples,' +
    'queue_gets,queue_null,queue_us,position_calls,position_us,' +
    'duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Get-ZipEntry {
    param(
        [Parameter(Mandatory = $true)]$Archive,
        [Parameter(Mandatory = $true)][string]$EntryName
    )
    $entries = @($Archive.Entries | Where-Object {
        $_.FullName -ceq $EntryName
    })
    if ($entries.Count -ne 1) {
        throw "B231 BAR entry missing or duplicated: $EntryName"
    }
    return $entries[0]
}

function Get-ZipEntrySha256 {
    param(
        [Parameter(Mandatory = $true)]$Archive,
        [Parameter(Mandatory = $true)][string]$EntryName
    )
    $entry = Get-ZipEntry $Archive $EntryName
    $stream = $entry.Open()
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString(
            $hasher.ComputeHash($stream))).Replace('-', '').ToLowerInvariant()
    }
    finally { $hasher.Dispose(); $stream.Dispose() }
}

function Get-ZipEntryText {
    param(
        [Parameter(Mandatory = $true)]$Archive,
        [Parameter(Mandatory = $true)][string]$EntryName
    )
    $entry = Get-ZipEntry $Archive $EntryName
    $stream = $entry.Open()
    $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8, $true)
    try { return $reader.ReadToEnd() }
    finally { $reader.Dispose(); $stream.Dispose() }
}

function Assert-ExactTextRow {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Row,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $pattern = '(?m)^' + [Regex]::Escape($Row) + '\r?$'
    if ([Regex]::Matches($Text, $pattern).Count -ne 1) {
        throw "$Label row is missing or duplicated: $Row"
    }
}

function Assert-ProvenanceValue {
    param(
        [Parameter(Mandatory = $true)]$Provenance,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Expected
    )
    $property = $Provenance.PSObject.Properties[$Name]
    if ($null -eq $property -or "$($property.Value)" -cne $Expected) {
        $actual = if ($null -eq $property) { '<missing>' } else {
            "$($property.Value)"
        }
        throw "B231 provenance mismatch: $Name actual=$actual expected=$Expected"
    }
}

if (-not (Test-Path -LiteralPath $genericAudit -PathType Leaf)) {
    throw "Missing B231 generic audit: $genericAudit"
}
$barName =
    "BB10Browser44-WPE2444-B231-E23OpenMaxCompositorPriorityR8-$BuildFlavor-Rooted.bar"
$barPath = Join-Path $AppRoot $barName
$provenancePath = "$barPath.provenance.json"
foreach ($required in @($barPath, $provenancePath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B231 output: $required"
    }
}
$provenance = Get-Content -Raw -LiteralPath $provenancePath | ConvertFrom-Json
$actualBarSha256 = Get-LowerSha256 $barPath
if ($actualBarSha256 -cne $expectedBarSha256) {
    throw "B231 BAR hash mismatch: $actualBarSha256"
}

$provenanceContract = [ordered]@{
    bar_sha256 = $expectedBarSha256
    schema = 'wpe2444-e23-openmax-compositor-priority-bar-v8'
    media_backend = 'standard-html-video-openmax-compositor-priority-runtime-v8'
    e23_parent_engine_sha256 = $expectedParentEngineSha256
    e23_install_engine_sha256 = $expectedInstallEngineSha256
    e23_build_engine_sha256 = $expectedBuildEngineSha256
    e23_patch_sha256 = $expectedPatchSha256
    e23_parent_cpp_sha256 = $expectedParentCppSha256
    e23_cpp_sha256 = $expectedCppSha256
    e23_parent_header_sha256 = $expectedParentHeaderSha256
    e23_header_sha256 = $expectedHeaderSha256
    e23_parent_proxy_sha256 = $expectedParentProxySha256
    e23_proxy_sha256 = $expectedProxySha256
    e23_manifest_sha256 = $expectedManifestSha256
    e23_complete_sha256 = $expectedCompleteSha256
    e23_target_max_dimensions = '720x720'
    e23_target_fps = '60'
    e23_decoder = 'openmaxal-h264'
    e23_audio = 'openmaxal-aac-output-mix'
    e23_render = 'screen-nv12-eglimage-external-oes-texturemapper'
    e23_external_screen_overlay = 'off'
    e23_javascript_playback_bridge = 'off'
    e23_app_default_frame_sync = 'flush'
    e23_app_default_player_repaint = 'off'
    e23_engine_default_compositor_pump = 'guarded'
    e23_app_default_compositor_pump = 'guarded'
    e23_scheduler_contract = 'pending-single-post-latest-frame-again-no-timer-restart'
    e23_compositor_update_timer_priority = '-10'
    e23_priority_scope = 'platform-layer-update'
    e23_app_default_clock_mode = 'pts'
    e23_app_default_poll_ms = '4'
    e23_app_default_position_period_ms = '0'
    e23_app_default_window_mode = 'grouped'
    e23_eos_contract = 'null-buffer-item'
    e23_standard_frame_metrics = $expectedMetrics
    e23_typed_mp4 = 'openmax'
    e23_type_less_mp4 = 'openmax-url-aware'
    e23_non_mp4_fallback = 'gstreamer'
    e23_generator_commit = $expectedGeneratorCommit
    generated_script_sha256 = $expectedGeneratedScriptSha256
    packaging_tool_commit = $expectedPackagingCommit
    app_commit = $expectedAppCommit
    app_base_bar_sha256 = $expectedAppBaseBarSha256
    app_base_entry_sha256 = $expectedEntrySha256
    app_base_settings_sha256 = $expectedAppBaseSettingsSha256
    build_id = '231'
    build_flavor = $BuildFlavor
    package_profile = 'b231-e3-pgo-use-openmax-compositor-priority-r8'
    settings_sha256 = $expectedSettingsSha256
    entry_sha256 = $expectedEntrySha256
    engine_sha256 = $expectedEngineSha256
    web_process_sha256 = $expectedWebProcessSha256
    network_process_sha256 = $expectedNetworkProcessSha256
    unstripped_install_engine_sha256 = $expectedInstallEngineSha256
    unstripped_build_engine_sha256 = $expectedBuildEngineSha256
    artifact_volume = 'bb10browser-2444-artifacts-e23-openmax-compositor-priority-r8'
    enable_video = 'ON'
    enable_web_audio = 'ON'
    enable_media_source = 'ON'
    use_external_holepunch = 'ON'
    media_video_frame_ms = '16'
    media_video_max_lateness_ms = '250'
    pgo_stage = 'e3-use'
    status = 'pass'
}
foreach ($contract in $provenanceContract.GetEnumerator()) {
    Assert-ProvenanceValue $provenance $contract.Key "$($contract.Value)"
}

$archive = [IO.Compression.ZipFile]::OpenRead($barPath)
try {
    foreach ($entryContract in @(
        [pscustomobject]@{ Name = 'native/lib/libWPEWebKit-2.0.so.1'; Sha = $expectedEngineSha256 },
        [pscustomobject]@{ Name = 'native/libexec/wpe-webkit-2.0/WPEWebProcess.bin'; Sha = $expectedWebProcessSha256 },
        [pscustomobject]@{ Name = 'native/libexec/wpe-webkit-2.0/WPENetworkProcess.bin'; Sha = $expectedNetworkProcessSha256 },
        [pscustomobject]@{ Name = 'native/data/settings.conf'; Sha = $expectedSettingsSha256 },
        [pscustomobject]@{ Name = 'native/assets/browser-integration.js'; Sha = $expectedIntegrationSha256 },
        [pscustomobject]@{ Name = 'native/lib/gstreamer-1.0/libgstbb10vp9parse.so'; Sha = $expectedVp9Sha256 }
    )) {
        if ((Get-ZipEntrySha256 $archive $entryContract.Name) -cne
                $entryContract.Sha) {
            throw "B231 BAR entry hash mismatch: $($entryContract.Name)"
        }
    }

    $settingsText = Get-ZipEntryText $archive 'native/data/settings.conf'
    foreach ($row in @(
        'media-video-frame-pacing=on',
        'media-video-frame-ms=16',
        'media-video-frame-coalescing=off',
        'media-video-max-lateness-ms=250',
        'media-video-codec-policy=h264-only',
        'media-openmax-frame-sync=flush',
        'media-openmax-player-repaint=off',
        'media-openmax-compositor-pump=guarded',
        'media-openmax-clock-mode=pts',
        'media-openmax-poll-ms=4',
        'media-openmax-position-period-ms=0',
        'media-openmax-window-mode=grouped',
        'keep-awake=on',
        'jsc-llint-ics=off'
    )) {
        Assert-ExactTextRow $settingsText $row 'B231 Debug settings'
    }

    $packageInputs = Get-ZipEntryText $archive `
        'native/lib/build-provenance/PACKAGE_INPUTS.txt'
    foreach ($row in @(
        "app_commit=$expectedAppCommit",
        'package_profile=b231-e3-pgo-use-openmax-compositor-priority-r8',
        'build_flavor=Debug',
        'build_id_override=231',
        'pgo_stage=e3-use',
        "hot_baseline_settings_sha256=$expectedSettingsSha256",
        'hot_baseline_settings_bytes=4768',
        'e23_openmax_texturemapper=standard-html-video-compositor-priority-runtime-v8',
        "e23_parent_engine_sha256=$expectedParentEngineSha256",
        "e23_install_engine_sha256=$expectedInstallEngineSha256",
        "e23_build_engine_sha256=$expectedBuildEngineSha256",
        "e23_patch_sha256=$expectedPatchSha256",
        "e23_parent_proxy_sha256=$expectedParentProxySha256",
        "e23_proxy_sha256=$expectedProxySha256",
        'e23_app_default_frame_sync=flush',
        'e23_app_default_player_repaint=off',
        'e23_app_default_compositor_pump=guarded',
        'e23_compositor_update_timer_priority=-10',
        'e23_priority_scope=platform-layer-update',
        'e23_app_default_clock_mode=pts',
        'e23_app_default_poll_ms=4',
        'e23_app_default_position_period_ms=0',
        'e23_app_default_window_mode=grouped',
        "e23_frame_metrics=$expectedMetrics",
        'b231_media_frame_ms=16',
        'b231_player_repaint_default=off',
        'b231_compositor_pump_default=guarded',
        'b231_max_lateness_ms_default=250',
        "b231_parent_packaging_tool_commit=$expectedPackagingCommit",
        "b231_e23_generator_commit=$expectedGeneratorCommit",
        "b231_generated_script_sha256=$expectedGeneratedScriptSha256"
    )) {
        Assert-ExactTextRow $packageInputs $row 'B231 Debug package inputs'
    }

    $evidenceRoot = 'native/lib/build-provenance/e19-vp9-caps-lifetime-r1/'
    $manifestName = $evidenceRoot +
        'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt'
    $completeName = $evidenceRoot +
        'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_COMPLETE.sha256'
    if ((Get-ZipEntrySha256 $archive $manifestName) -cne
            $expectedManifestSha256 -or
            (Get-ZipEntrySha256 $archive $completeName) -cne
            $expectedCompleteSha256) {
        throw 'B231 packaged R8 evidence hash mismatch: Debug'
    }
    $manifestText = Get-ZipEntryText $archive $manifestName
    foreach ($row in @(
        'schema=wpe2444-e23-openmax-compositor-priority-engine-v8',
        'stage=e23-openmax-compositor-priority-r8',
        'parent=e23-openmax-pts-clock-r7',
        "parent_engine_sha256=$expectedParentEngineSha256",
        "engine_sha256=$expectedInstallEngineSha256",
        "build_engine_sha256=$expectedBuildEngineSha256",
        "patch_sha256=$expectedPatchSha256",
        "parent_cpp_sha256=$expectedParentCppSha256",
        "cpp_sha256=$expectedCppSha256",
        "parent_header_sha256=$expectedParentHeaderSha256",
        "header_sha256=$expectedHeaderSha256",
        "parent_proxy_sha256=$expectedParentProxySha256",
        "proxy_sha256=$expectedProxySha256",
        'decoder=openmaxal-h264',
        'audio=openmaxal-aac-output-mix',
        'render=screen-nv12-eglimage-external-oes-texturemapper',
        'target_max_dimensions=720x720',
        'target_fps=60',
        'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart',
        'compositor_update_timer_priority=-10',
        'priority_scope=platform-layer-update',
        "metrics=$expectedMetrics",
        'typed_mp4=openmax',
        'type_less_mp4=openmax-url-aware',
        'non_mp4_fallback=gstreamer',
        'media_source=on',
        'web_audio=on',
        'pgo_stage=e3-use',
        'status=pass'
    )) {
        Assert-ExactTextRow $manifestText $row 'B231 Debug R8 manifest'
    }

    $dynamicText = Get-ZipEntryText $archive `
        ($evidenceRoot + 'e10-staged-engine-dynamic.txt')
    foreach ($needed in @(
        'Shared library: [libOpenMAXAL.so.1]',
        'Shared library: [libscreen.so.1]',
        'Shared library: [libEGL.so.1]',
        'Shared library: [libGLESv2.so.1]'
    )) {
        if (-not $dynamicText.Contains($needed)) {
            throw "B231 staged engine dependency missing: $needed"
        }
    }
    if ($dynamicText.Contains('(TEXTREL)') -or
            $dynamicText -match 'libmmrndclient|libstrm') {
        throw 'B231 staged engine has forbidden dynamic state: Debug'
    }
}
finally { $archive.Dispose() }

$arguments = @{
    BarRel = $barName
    StagingDir = "$($provenance.staging_dir)"
    AppRoot = $AppRoot
    ExpectedBuildId = 231
    ExpectedFlavor = 'Debug'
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
    ExpectedHotBaselineSettingsSha256Override = $expectedSettingsSha256
    ExpectedHotBaselineSettingsBytesOverride = 4768
}
& $genericAudit @arguments
if (-not $?) { throw 'Generic B231 BAR audit failed: Debug' }

Write-Output (
    "E23_B231_R8_FINAL_AUDIT_OK=1 flavor=Debug " +
    "bar_sha256=$actualBarSha256 engine_sha256=$expectedEngineSha256 " +
    'priority=-10 clock=pts poll_ms=4 position_period_ms=0 ' +
    'window=grouped pump=guarded target=720x720@60')
