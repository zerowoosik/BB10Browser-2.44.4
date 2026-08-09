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
    'ff0fa02c938096d090a5355318972222503f08698000b3423de7d6859baa9ecb'
$expectedAppCommit = 'bb31f975f52c3371c476abe8301c65e4595a603e'
$expectedEntrySha256 =
    'c2f6ff5290cb8369e55afc8c5c08e9d5b349234352a601fbba90670501d4a4e7'
$expectedParentPackagingToolCommit =
    'c21872c0be00a205cefa355fe18e8bd9ced6f517'
$expectedE23GeneratorCommit =
    '76789d4d8100600aeeaa9ac3088cc1966921bdc6'
$expectedGeneratedScriptSha256 =
    '47ce09d3e921352f74887c6220aff1fa24b60b1308013861f742a36f7936a9fb'
$expectedSettingsSha256 =
    'f031fc6a5590ad98fa619152b6e91123c9d60cf0de100f6dd5f11efeadf66ea5'
$expectedIntegrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$expectedPolicySha256 =
    '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297'
$expectedEngineSha256 =
    '6df03b161e046e068103b11e211f77d57b5548848a233fc981a2d221425304a5'
$expectedWebProcessSha256 =
    '67448f76a532f266edae3005e63fadac317a955725b00de380133751efc1a7e1'
$expectedNetworkProcessSha256 =
    'faa8284cf194d7906e5eab5d9136b3be0f125d7901cf08ba63bc015e82001db3'
$expectedParentEngineSha256 =
    'c6f5e1365a319778a6967a5bc5e3d7b2a74573a4fd57be5c775b3c43946987fb'
$expectedUnstrippedInstallEngineSha256 =
    'fa9888a6fad8da9c0dc06afd2e5a194e2fbef6ca0e03a44d86a0e1d8cbd50a13'
$expectedUnstrippedBuildEngineSha256 =
    '0ede342785235ce63eb15f1a29ab0cf8563ac8ccb16a74e3b5ad7e0704d5fb94'
$expectedPatchSha256 =
    '595787e5ab4db62f99f4cdeabadec2ebb91e914674acbb035752f1acc72a115f'
$expectedParentCppSha256 =
    '74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db'
$expectedCppSha256 =
    '831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d'
$expectedParentHeaderSha256 =
    '6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937'
$expectedHeaderSha256 =
    '19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303'
$expectedManifestSha256 =
    'ae025211e9cb8246ebf3c50f602cb39774da88556d686eec4d48f8b5d334b2d9'
$expectedCompleteSha256 =
    'f79e42d1fd0ca7f336f21571071229cebf85ba4006d411acf2d96fefba83c31e'
$expectedVp9Sha256 =
    '41fb1aae29fa6e0c32aa7522616df0f2e13787aecb04b59c213ac623d533e3b3'
$expectedAppBaseBarSha256 =
    'd148cb853141d134085dd5a8aea10cfd542a057448d973059f1ffca1888b6f9f'
$expectedAppBaseSettingsSha256 =
    'fc680c9c676fbccc9ccea70d11493f635d17e441a13f44594e0aa0db525b2cab'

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
    throw "Missing B228 generic audit: $genericAudit"
}

$barName =
    "BB10Browser44-WPE2444-B228-E23OpenMaxFrameSyncR5-$BuildFlavor-Rooted.bar"
$barPath = Join-Path $AppRoot $barName
$provenancePath = "$barPath.provenance.json"
foreach ($required in @($barPath, $provenancePath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B228 output: $required"
    }
}
$provenance = Get-Content -Raw -LiteralPath $provenancePath | ConvertFrom-Json
$actualBarSha256 = Get-LowerSha256 $barPath
if ($actualBarSha256 -cne $expectedBarSha256 -or
        "$($provenance.bar_sha256)" -cne $actualBarSha256 -or
        "$($provenance.schema)" -cne
            'wpe2444-e23-openmax-frame-sync-bar-v5' -or
        "$($provenance.media_backend)" -cne
            'standard-html-video-openmax-frame-sync-runtime-v5' -or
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
        "$($provenance.e23_default_frame_sync)" -cne 'finish' -or
        "$($provenance.e23_player_repaint_modes)" -cne 'on,off' -or
        "$($provenance.e23_default_player_repaint)" -cne 'on' -or
        "$($provenance.e23_standard_frame_metrics)" -cne
            'decoded,scheduled,uploaded,late_dropped,coalesced' -or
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
        [int]$provenance.build_id -ne 228 -or
        "$($provenance.build_flavor)" -cne $BuildFlavor -or
        "$($provenance.package_profile)" -cne
            'b228-e3-pgo-use-openmax-frame-sync-r5' -or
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
            'bb10browser-2444-artifacts-e23-openmax-frame-sync-r5' -or
        "$($provenance.enable_video)" -cne 'ON' -or
        "$($provenance.enable_web_audio)" -cne 'ON' -or
        "$($provenance.enable_media_source)" -cne 'ON' -or
        "$($provenance.use_external_holepunch)" -cne 'ON' -or
        [int]$provenance.media_video_frame_ms -ne 16 -or
        "$($provenance.pgo_stage)" -cne 'e3-use' -or
        "$($provenance.status)" -cne 'pass') {
    throw 'B228 provenance contract failed: Debug'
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
            throw "B228 BAR entry hash mismatch: $($entryContract.Name)"
        }
    }

    $settingsText = Get-ZipEntryText $archive 'native/data/settings.conf'
    foreach ($row in @(
        'media-video-frame-pacing=on',
        'media-video-frame-ms=16',
        'media-video-frame-coalescing=off',
        'media-video-max-lateness-ms=50',
        'media-video-codec-policy=h264-only',
        'media-openmax-frame-sync=finish',
        'media-openmax-player-repaint=on',
        'keep-awake=on',
        'jsc-llint-ics=off'
    )) {
        Assert-ExactTextRow $settingsText $row 'B228 Debug settings'
    }

    $packageInputs = Get-ZipEntryText $archive `
        'native/lib/build-provenance/PACKAGE_INPUTS.txt'
    foreach ($row in @(
        "app_commit=$expectedAppCommit",
        'package_profile=b228-e3-pgo-use-openmax-frame-sync-r5',
        'build_flavor=Debug',
        'build_id_override=228',
        "hot_baseline_settings_sha256=$expectedSettingsSha256",
        'hot_baseline_settings_bytes=4607',
        "e23_install_engine_sha256=$expectedUnstrippedInstallEngineSha256",
        "e23_build_engine_sha256=$expectedUnstrippedBuildEngineSha256",
        'e23_frame_sync_modes=finish,flush,none',
        'e23_default_frame_sync=finish',
        'e23_player_repaint_modes=on,off',
        'e23_default_player_repaint=on',
        "b228_parent_packaging_tool_commit=$expectedParentPackagingToolCommit",
        "b228_e23_generator_commit=$expectedE23GeneratorCommit",
        "b228_generated_script_sha256=$expectedGeneratedScriptSha256"
    )) {
        Assert-ExactTextRow $packageInputs $row 'B228 Debug package inputs'
    }

    $evidenceRoot = 'native/lib/build-provenance/e19-vp9-caps-lifetime-r1/'
    $manifestName = $evidenceRoot +
        'E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt'
    $completeName = $evidenceRoot + 'E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256'
    if ((Get-ZipEntrySha256 $archive $manifestName) -cne
            $expectedManifestSha256 -or
            (Get-ZipEntrySha256 $archive $completeName) -cne
            $expectedCompleteSha256) {
        throw 'B228 packaged R5 evidence hash mismatch: Debug'
    }
    $manifestText = Get-ZipEntryText $archive $manifestName
    foreach ($row in @(
        'schema=wpe2444-e23-openmax-frame-sync-engine-v5',
        'stage=e23-openmax-frame-sync-r5',
        'parent=e23-openmax-untyped-r4',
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
        'default_frame_sync=finish',
        'player_repaint_modes=on,off',
        'default_player_repaint=on',
        'metrics=decoded,scheduled,uploaded,late_dropped,coalesced',
        'typed_mp4=openmax',
        'type_less_mp4=openmax-url-aware',
        'non_mp4_fallback=gstreamer',
        'media_source=on',
        'web_audio=on',
        'pgo_stage=e3-use',
        'status=pass'
    )) {
        Assert-ExactTextRow $manifestText $row 'B228 Debug R5 manifest'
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
            throw "B228 staged engine dependency missing: $needed"
        }
    }
    if ($dynamicText.Contains('(TEXTREL)') -or
            $dynamicText -match 'libmmrndclient|libstrm') {
        throw 'B228 staged engine has forbidden dynamic state: Debug'
    }
}
finally { $archive.Dispose() }

$arguments = @{
    BarRel = $barName
    StagingDir = "$($provenance.staging_dir)"
    AppRoot = $AppRoot
    ExpectedBuildId = 228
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
if (-not $?) { throw 'Generic B228 BAR audit failed: Debug' }

Write-Output (
    "E23_B228_R5_FINAL_AUDIT_OK=1 flavor=Debug " +
    "bar_sha256=$actualBarSha256 engine_sha256=$expectedEngineSha256 " +
    'frame_sync=finish|flush|none player_repaint=on|off target=720x720@60')
