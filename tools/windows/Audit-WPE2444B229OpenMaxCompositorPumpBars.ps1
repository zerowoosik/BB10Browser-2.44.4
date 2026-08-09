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
    'feef5da69f1509dfa068c959e06c228fe357b78e6901da045fa8fac236aac739'
$expectedAppCommit = 'e105ec25589f77cb7bf54d6ff179a10b41b9a8e8'
$expectedEntrySha256 =
    '3dc5b78520052d9eee1e489dc4b2f0a8dea2a384e3e3bdbf9e41d0ddc1d9fdc2'
$expectedParentPackagingToolCommit =
    'c21872c0be00a205cefa355fe18e8bd9ced6f517'
$expectedE23GeneratorCommit =
    '2409a9c74425e3ad5864e56f95e2cc8323f1952f'
$expectedGeneratedScriptSha256 =
    '3b6326a7c24d6727950573f7df55417ddd88fe180348ca6e6d435af91e04a549'
$expectedSettingsSha256 =
    'faf77475f72ff9cc8ffe7974adda4725c03fceccbce8118afaaed2c1c5340ae1'
$expectedIntegrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$expectedEngineSha256 =
    '46570ca2a152b2553e3e7c96f6cf997f7165a08746fd9c70847e2831dfca272c'
$expectedWebProcessSha256 =
    '67448f76a532f266edae3005e63fadac317a955725b00de380133751efc1a7e1'
$expectedNetworkProcessSha256 =
    'faa8284cf194d7906e5eab5d9136b3be0f125d7901cf08ba63bc015e82001db3'
$expectedParentEngineSha256 =
    'fa9888a6fad8da9c0dc06afd2e5a194e2fbef6ca0e03a44d86a0e1d8cbd50a13'
$expectedUnstrippedInstallEngineSha256 =
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04'
$expectedUnstrippedBuildEngineSha256 =
    '7c0a0cb435b6024bf2b5a0d22054e75e9278e7cb7036282f65ac0de3ee9f0444'
$expectedPatchSha256 =
    'ea5f17609d7ea51c877dc0a5577cd0aa9dad5a221e6429c9dd9f620c3f4b8599'
$expectedParentCppSha256 =
    '831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d'
$expectedCppSha256 =
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6'
$expectedParentHeaderSha256 =
    '19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303'
$expectedHeaderSha256 =
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6'
$expectedManifestSha256 =
    '9b7119f1e35055e259e21f2d7980f0fda36d84c8cfdb64841f38d47d34c80a4f'
$expectedCompleteSha256 =
    '461918e045630cd88fe8a487c334799fd02587173d4890677368224f75d0224c'
$expectedVp9Sha256 =
    '41fb1aae29fa6e0c32aa7522616df0f2e13787aecb04b59c213ac623d533e3b3'
$expectedAppBaseBarSha256 =
    '71c86f6501373f12c5fe742a89bd8fc192b376a583846bd46456ba5aa217eecc'
$expectedAppBaseSettingsSha256 =
    'd00fef5313407a2f994bd170d7a5a002e7fe671559df929179922bc88df25b6e'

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
    throw "Missing B229 generic audit: $genericAudit"
}

$barName =
    "BB10Browser44-WPE2444-B229-E23OpenMaxCompositorPumpR6-$BuildFlavor-Rooted.bar"
$barPath = Join-Path $AppRoot $barName
$provenancePath = "$barPath.provenance.json"
foreach ($required in @($barPath, $provenancePath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B229 output: $required"
    }
}
$provenance = Get-Content -Raw -LiteralPath $provenancePath | ConvertFrom-Json
$actualBarSha256 = Get-LowerSha256 $barPath
if ($actualBarSha256 -cne $expectedBarSha256 -or
        "$($provenance.bar_sha256)" -cne $actualBarSha256 -or
        "$($provenance.schema)" -cne
            'wpe2444-e23-openmax-compositor-pump-bar-v6' -or
        "$($provenance.media_backend)" -cne
            'standard-html-video-openmax-compositor-pump-runtime-v6' -or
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
        "$($provenance.e23_default_compositor_pump)" -cne 'guarded' -or
        "$($provenance.e23_scheduler_contract)" -cne
            'pending-single-post-latest-frame-again-no-timer-restart' -or
        "$($provenance.e23_standard_frame_metrics)" -cne
            'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us' -or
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
        [int]$provenance.build_id -ne 229 -or
        "$($provenance.build_flavor)" -cne $BuildFlavor -or
        "$($provenance.package_profile)" -cne
            'b229-e3-pgo-use-openmax-compositor-pump-r6' -or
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
            'bb10browser-2444-artifacts-e23-openmax-compositor-pump-r6' -or
        "$($provenance.enable_video)" -cne 'ON' -or
        "$($provenance.enable_web_audio)" -cne 'ON' -or
        "$($provenance.enable_media_source)" -cne 'ON' -or
        "$($provenance.use_external_holepunch)" -cne 'ON' -or
        [int]$provenance.media_video_frame_ms -ne 16 -or
        "$($provenance.pgo_stage)" -cne 'e3-use' -or
        "$($provenance.status)" -cne 'pass') {
    throw 'B229 provenance contract failed: Debug'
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
            throw "B229 BAR entry hash mismatch: $($entryContract.Name)"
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
        'media-openmax-compositor-pump=guarded',
        'keep-awake=on',
        'jsc-llint-ics=off'
    )) {
        Assert-ExactTextRow $settingsText $row 'B229 Debug settings'
    }

    $packageInputs = Get-ZipEntryText $archive `
        'native/lib/build-provenance/PACKAGE_INPUTS.txt'
    foreach ($row in @(
        "app_commit=$expectedAppCommit",
        'package_profile=b229-e3-pgo-use-openmax-compositor-pump-r6',
        'build_flavor=Debug',
        'build_id_override=229',
        "hot_baseline_settings_sha256=$expectedSettingsSha256",
        'hot_baseline_settings_bytes=4644',
        "e23_install_engine_sha256=$expectedUnstrippedInstallEngineSha256",
        "e23_build_engine_sha256=$expectedUnstrippedBuildEngineSha256",
        'e23_frame_sync_modes=finish,flush,none',
        'e23_app_default_frame_sync=flush',
        'e23_player_repaint_modes=on,off',
        'e23_app_default_player_repaint=on',
        'e23_compositor_pump_modes=guarded,legacy',
        'e23_default_compositor_pump=guarded',
        'e23_scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart',
        'e23_frame_metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us',
        "b229_parent_packaging_tool_commit=$expectedParentPackagingToolCommit",
        "b229_e23_generator_commit=$expectedE23GeneratorCommit",
        "b229_generated_script_sha256=$expectedGeneratedScriptSha256"
    )) {
        Assert-ExactTextRow $packageInputs $row 'B229 Debug package inputs'
    }

    $evidenceRoot = 'native/lib/build-provenance/e19-vp9-caps-lifetime-r1/'
    $manifestName = $evidenceRoot +
        'E23_OPENMAX_COMPOSITOR_PUMP_R6_ENGINE_MANIFEST.txt'
    $completeName = $evidenceRoot +
        'E23_OPENMAX_COMPOSITOR_PUMP_R6_COMPLETE.sha256'
    if ((Get-ZipEntrySha256 $archive $manifestName) -cne
            $expectedManifestSha256 -or
            (Get-ZipEntrySha256 $archive $completeName) -cne
            $expectedCompleteSha256) {
        throw 'B229 packaged R6 evidence hash mismatch: Debug'
    }
    $manifestText = Get-ZipEntryText $archive $manifestName
    foreach ($row in @(
        'schema=wpe2444-e23-openmax-compositor-pump-engine-v6',
        'stage=e23-openmax-compositor-pump-r6',
        'parent=e23-openmax-frame-sync-r5',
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
        'frame_sync_modes=finish,flush,none',
        'app_default_frame_sync=flush',
        'player_repaint_modes=on,off',
        'app_default_player_repaint=on',
        'compositor_pump_modes=guarded,legacy',
        'default_compositor_pump=guarded',
        'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart',
        'metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us',
        'typed_mp4=openmax',
        'type_less_mp4=openmax-url-aware',
        'non_mp4_fallback=gstreamer',
        'media_source=on',
        'web_audio=on',
        'pgo_stage=e3-use',
        'status=pass'
    )) {
        Assert-ExactTextRow $manifestText $row 'B229 Debug R6 manifest'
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
            throw "B229 staged engine dependency missing: $needed"
        }
    }
    if ($dynamicText.Contains('(TEXTREL)') -or
            $dynamicText -match 'libmmrndclient|libstrm') {
        throw 'B229 staged engine has forbidden dynamic state: Debug'
    }
}
finally { $archive.Dispose() }

$arguments = @{
    BarRel = $barName
    StagingDir = "$($provenance.staging_dir)"
    AppRoot = $AppRoot
    ExpectedBuildId = 229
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
if (-not $?) { throw 'Generic B229 BAR audit failed: Debug' }

Write-Output (
    "E23_B229_R6_FINAL_AUDIT_OK=1 flavor=Debug " +
    "bar_sha256=$actualBarSha256 engine_sha256=$expectedEngineSha256 " +
    'frame_sync=flush player_repaint=on pump=guarded|legacy target=720x720@60')
