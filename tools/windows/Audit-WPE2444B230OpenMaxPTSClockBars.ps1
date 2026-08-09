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
    '80709e9c2ab605b99cdc75d9360670c99ec7a90de70ef53ceaa364e06faa418e'
$expectedAppCommit = '1f6259deb85e39143d75af56dca2f94ccfad5e46'
$expectedEntrySha256 =
    'b63858945edafb5348ac9cc099ebd9eedd16f45758befe026e597b197d42838d'
$expectedParentPackagingToolCommit =
    'c21872c0be00a205cefa355fe18e8bd9ced6f517'
$expectedE23GeneratorCommit =
    '0d4cca1517457d92a1f9f163c6d64c7e3c3af26f'
$expectedGeneratedScriptSha256 =
    '8378c141c3dc22a2202cc828893f6d853f9d42f5d0f1c4d54cc21c2ff1724a75'
$expectedSettingsSha256 =
    '1afdf98849bfddf954571d1cca5275ba183476f2571e19f44f2e874455f87827'
$expectedIntegrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$expectedEngineSha256 =
    '15c862b47276a296f2cfebcb369e2157bbfeff549979be762ca5b33161e1c712'
$expectedWebProcessSha256 =
    '67448f76a532f266edae3005e63fadac317a955725b00de380133751efc1a7e1'
$expectedNetworkProcessSha256 =
    'faa8284cf194d7906e5aeb5d9136b3be0f125d7901cf08ba63bc015e82001db3'
$expectedParentEngineSha256 =
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04'
$expectedUnstrippedInstallEngineSha256 =
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0'
$expectedUnstrippedBuildEngineSha256 =
    '17d553c043ea5671625b0d8c8feaba9403271a3e55ae085c626d45bd2b14a2ef'
$expectedPatchSha256 =
    'd22844dec5d53d5d9a2c274e0994f1e239c95a5b36b039aa918970cc68caaa42'
$expectedParentCppSha256 =
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6'
$expectedCppSha256 =
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec'
$expectedParentHeaderSha256 =
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6'
$expectedHeaderSha256 =
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8'
$expectedManifestSha256 =
    '8bb6e966979dc34bebc71fa4711c5272f306b71850ac17c04f9f6a8e2af24a1e'
$expectedCompleteSha256 =
    '65a36a21a814e5b246fc33ab71d299ae4611e1df62c9ba7ef66ff47e1651039e'
$expectedVp9Sha256 =
    '41fb1aae29fa6e0c32aa7522616df0f2e13787aecb04b59c213ac623d533e3b3'
$expectedAppBaseBarSha256 =
    '4259424f34342ee36a01b2e1981cae22fc13bcee340f534c26d83d7206377f71'
$expectedAppBaseSettingsSha256 =
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'
$expectedMetrics =
    'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,' +
    'callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,' +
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
        throw "BAR entry missing or duplicated: $EntryName"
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

if (-not (Test-Path -LiteralPath $genericAudit -PathType Leaf)) {
    throw "Missing B230 generic audit: $genericAudit"
}

$barName =
    "BB10Browser44-WPE2444-B230-E23OpenMaxPTSClockR7-$BuildFlavor-Rooted.bar"
$barPath = Join-Path $AppRoot $barName
$provenancePath = "$barPath.provenance.json"
foreach ($required in @($barPath, $provenancePath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B230 output: $required"
    }
}
$provenance = Get-Content -Raw -LiteralPath $provenancePath | ConvertFrom-Json
$actualBarSha256 = Get-LowerSha256 $barPath
if ($actualBarSha256 -cne $expectedBarSha256 -or
        "$($provenance.bar_sha256)" -cne $actualBarSha256 -or
        "$($provenance.schema)" -cne
            'wpe2444-e23-openmax-pts-clock-bar-v7' -or
        "$($provenance.media_backend)" -cne
            'standard-html-video-openmax-pts-clock-runtime-v7' -or
        "$($provenance.e23_parent_engine_sha256)" -cne
            $expectedParentEngineSha256 -or
        "$($provenance.e23_install_engine_sha256)" -cne
            $expectedUnstrippedInstallEngineSha256 -or
        "$($provenance.e23_build_engine_sha256)" -cne
            $expectedUnstrippedBuildEngineSha256 -or
        "$($provenance.e23_patch_sha256)" -cne $expectedPatchSha256 -or
        "$($provenance.e23_parent_cpp_sha256)" -cne
            $expectedParentCppSha256 -or
        "$($provenance.e23_cpp_sha256)" -cne $expectedCppSha256 -or
        "$($provenance.e23_parent_header_sha256)" -cne
            $expectedParentHeaderSha256 -or
        "$($provenance.e23_header_sha256)" -cne $expectedHeaderSha256 -or
        "$($provenance.e23_manifest_sha256)" -cne $expectedManifestSha256 -or
        "$($provenance.e23_complete_sha256)" -cne $expectedCompleteSha256 -or
        "$($provenance.e23_target_max_dimensions)" -cne '720x720' -or
        [int]$provenance.e23_target_fps -ne 60 -or
        "$($provenance.e23_decoder)" -cne 'openmaxal-h264' -or
        "$($provenance.e23_audio)" -cne 'openmaxal-aac-output-mix' -or
        "$($provenance.e23_render)" -cne
            'screen-nv12-eglimage-external-oes-texturemapper' -or
        "$($provenance.e23_frame_sync_modes)" -cne 'finish,flush,none' -or
        "$($provenance.e23_app_default_frame_sync)" -cne 'flush' -or
        "$($provenance.e23_player_repaint_modes)" -cne 'on,off' -or
        "$($provenance.e23_app_default_player_repaint)" -cne 'on' -or
        "$($provenance.e23_compositor_pump_modes)" -cne 'guarded,legacy' -or
        "$($provenance.e23_engine_default_compositor_pump)" -cne 'guarded' -or
        "$($provenance.e23_app_default_compositor_pump)" -cne 'legacy' -or
        "$($provenance.e23_clock_modes)" -cne 'pts,openmax,queue' -or
        "$($provenance.e23_app_default_clock_mode)" -cne 'pts' -or
        "$($provenance.e23_poll_intervals_ms)" -cne '1,2,4,8,16' -or
        [int]$provenance.e23_app_default_poll_ms -ne 4 -or
        "$($provenance.e23_position_period_ms)" -cne '0..250' -or
        [int]$provenance.e23_app_default_position_period_ms -ne 0 -or
        "$($provenance.e23_window_modes)" -cne 'grouped,standalone' -or
        "$($provenance.e23_app_default_window_mode)" -cne 'grouped' -or
        "$($provenance.e23_eos_contract)" -cne 'null-buffer-item' -or
        "$($provenance.e23_standard_frame_metrics)" -cne $expectedMetrics -or
        "$($provenance.e23_typed_mp4)" -cne 'openmax' -or
        "$($provenance.e23_type_less_mp4)" -cne 'openmax-url-aware' -or
        "$($provenance.e23_non_mp4_fallback)" -cne 'gstreamer' -or
        "$($provenance.e23_external_screen_overlay)" -cne 'off' -or
        "$($provenance.e23_javascript_playback_bridge)" -cne 'off' -or
        "$($provenance.e23_generator_commit)" -cne
            $expectedE23GeneratorCommit -or
        "$($provenance.generated_script_sha256)" -cne
            $expectedGeneratedScriptSha256 -or
        "$($provenance.packaging_tool_commit)" -cne
            $expectedParentPackagingToolCommit -or
        "$($provenance.app_commit)" -cne $expectedAppCommit -or
        "$($provenance.app_base_bar_sha256)" -cne
            $expectedAppBaseBarSha256 -or
        "$($provenance.app_base_entry_sha256)" -cne $expectedEntrySha256 -or
        "$($provenance.app_base_settings_sha256)" -cne
            $expectedAppBaseSettingsSha256 -or
        [int]$provenance.build_id -ne 230 -or
        "$($provenance.build_flavor)" -cne $BuildFlavor -or
        "$($provenance.package_profile)" -cne
            'b230-e3-pgo-use-openmax-pts-clock-r7' -or
        "$($provenance.settings_sha256)" -cne $expectedSettingsSha256 -or
        "$($provenance.entry_sha256)" -cne $expectedEntrySha256 -or
        "$($provenance.engine_sha256)" -cne $expectedEngineSha256 -or
        "$($provenance.web_process_sha256)" -cne $expectedWebProcessSha256 -or
        "$($provenance.network_process_sha256)" -cne
            $expectedNetworkProcessSha256 -or
        "$($provenance.unstripped_install_engine_sha256)" -cne
            $expectedUnstrippedInstallEngineSha256 -or
        "$($provenance.unstripped_build_engine_sha256)" -cne
            $expectedUnstrippedBuildEngineSha256 -or
        "$($provenance.artifact_volume)" -cne
            'bb10browser-2444-artifacts-e23-openmax-pts-clock-r7' -or
        "$($provenance.enable_video)" -cne 'ON' -or
        "$($provenance.enable_web_audio)" -cne 'ON' -or
        "$($provenance.enable_media_source)" -cne 'ON' -or
        "$($provenance.use_external_holepunch)" -cne 'ON' -or
        [int]$provenance.media_video_frame_ms -ne 16 -or
        [int]$provenance.media_video_max_lateness_ms -ne 50 -or
        "$($provenance.pgo_stage)" -cne 'e3-use' -or
        "$($provenance.status)" -cne 'pass') {
    throw 'B230 provenance contract failed: Debug'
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
            throw "B230 BAR entry hash mismatch: $($entryContract.Name)"
        }
    }

    $settingsText = Get-ZipEntryText $archive 'native/data/settings.conf'
    foreach ($row in @(
        'media-video-frame-pacing=on',
        'media-video-frame-ms=16',
        'media-video-frame-coalescing=off',
        'media-video-max-lateness-ms=50',
        'media-video-codec-policy=h264-only',
        'media-openmax-frame-sync=flush',
        'media-openmax-player-repaint=on',
        'media-openmax-compositor-pump=legacy',
        'media-openmax-clock-mode=pts',
        'media-openmax-poll-ms=4',
        'media-openmax-position-period-ms=0',
        'media-openmax-window-mode=grouped',
        'keep-awake=on',
        'jsc-llint-ics=off'
    )) {
        Assert-ExactTextRow $settingsText $row 'B230 Debug settings'
    }

    $packageInputs = Get-ZipEntryText $archive `
        'native/lib/build-provenance/PACKAGE_INPUTS.txt'
    foreach ($row in @(
        "app_commit=$expectedAppCommit",
        'package_profile=b230-e3-pgo-use-openmax-pts-clock-r7',
        'build_flavor=Debug',
        'build_id_override=230',
        "hot_baseline_settings_sha256=$expectedSettingsSha256",
        'hot_baseline_settings_bytes=4765',
        "e23_install_engine_sha256=$expectedUnstrippedInstallEngineSha256",
        "e23_build_engine_sha256=$expectedUnstrippedBuildEngineSha256",
        'e23_compositor_pump_modes=guarded,legacy',
        'e23_engine_default_compositor_pump=guarded',
        'e23_app_default_compositor_pump=legacy',
        'e23_clock_modes=pts,openmax,queue',
        'e23_app_default_clock_mode=pts',
        'e23_poll_intervals_ms=1,2,4,8,16',
        'e23_app_default_poll_ms=4',
        'e23_position_period_ms=0..250',
        'e23_app_default_position_period_ms=0',
        'e23_window_modes=grouped,standalone',
        'e23_app_default_window_mode=grouped',
        'e23_eos_contract=null-buffer-item',
        "e23_frame_metrics=$expectedMetrics",
        "b230_parent_packaging_tool_commit=$expectedParentPackagingToolCommit",
        "b230_e23_generator_commit=$expectedE23GeneratorCommit",
        "b230_generated_script_sha256=$expectedGeneratedScriptSha256"
    )) {
        Assert-ExactTextRow $packageInputs $row 'B230 Debug package inputs'
    }

    $evidenceRoot = 'native/lib/build-provenance/e19-vp9-caps-lifetime-r1/'
    $manifestName = $evidenceRoot +
        'E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt'
    $completeName = $evidenceRoot +
        'E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256'
    if ((Get-ZipEntrySha256 $archive $manifestName) -cne
            $expectedManifestSha256 -or
            (Get-ZipEntrySha256 $archive $completeName) -cne
            $expectedCompleteSha256) {
        throw 'B230 packaged R7 evidence hash mismatch: Debug'
    }
    $manifestText = Get-ZipEntryText $archive $manifestName
    foreach ($row in @(
        'schema=wpe2444-e23-openmax-pts-clock-engine-v7',
        'stage=e23-openmax-pts-clock-r7',
        'parent=e23-openmax-compositor-pump-r6',
        "parent_engine_sha256=$expectedParentEngineSha256",
        "engine_sha256=$expectedUnstrippedInstallEngineSha256",
        "build_engine_sha256=$expectedUnstrippedBuildEngineSha256",
        "patch_sha256=$expectedPatchSha256",
        "parent_cpp_sha256=$expectedParentCppSha256",
        "cpp_sha256=$expectedCppSha256",
        "parent_header_sha256=$expectedParentHeaderSha256",
        "header_sha256=$expectedHeaderSha256",
        'decoder=openmaxal-h264',
        'audio=openmaxal-aac-output-mix',
        'render=screen-nv12-eglimage-external-oes-texturemapper',
        'target_max_dimensions=720x720',
        'target_fps=60',
        'clock_modes=pts,openmax,queue',
        'app_default_clock_mode=pts',
        'poll_intervals_ms=1,2,4,8,16',
        'app_default_poll_ms=4',
        'position_period_ms=0..250',
        'app_default_position_period_ms=0',
        'window_modes=grouped,standalone',
        'app_default_window_mode=grouped',
        'eos_contract=null-buffer-item',
        "metrics=$expectedMetrics",
        'typed_mp4=openmax',
        'type_less_mp4=openmax-url-aware',
        'non_mp4_fallback=gstreamer',
        'media_source=on',
        'web_audio=on',
        'pgo_stage=e3-use',
        'status=pass'
    )) {
        Assert-ExactTextRow $manifestText $row 'B230 Debug R7 manifest'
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
            throw "B230 staged engine dependency missing: $needed"
        }
    }
    if ($dynamicText.Contains('(TEXTREL)') -or
            $dynamicText -match 'libmmrndclient|libstrm') {
        throw 'B230 staged engine has forbidden dynamic state: Debug'
    }
}
finally { $archive.Dispose() }

$arguments = @{
    BarRel = $barName
    StagingDir = "$($provenance.staging_dir)"
    AppRoot = $AppRoot
    ExpectedBuildId = 230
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
}
& $genericAudit @arguments
if (-not $?) { throw 'Generic B230 BAR audit failed: Debug' }

Write-Output (
    "E23_B230_R7_FINAL_AUDIT_OK=1 flavor=Debug " +
    "bar_sha256=$actualBarSha256 engine_sha256=$expectedEngineSha256 " +
    'clock=pts poll_ms=4 position_period_ms=0 window=grouped pump=legacy target=720x720@60')
