param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$AuditRoot = 'C:\bb10dev\BB10Browser44-E23'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.IO.Compression.FileSystem

$genericAudit = Join-Path $AuditRoot 'tools\windows\Audit-WPE2444Bar.ps1'
$expectedAppCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'
$expectedToolCommit = 'c21872c0be00a205cefa355fe18e8bd9ced6f517'
$expectedSettingsSha256 =
    '6b20928fb52c81002273b27a1c4af2aa08d84c53f18d897075c40a833d84c515'
$expectedIntegrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$expectedPolicySha256 =
    '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297'
$expectedEngineSha256 =
    '9f06d0874cc1d8e792a5132c44d1c2a6faad415c916b30945b8f95ab11e2d327'
$expectedWebProcessSha256 =
    '67448f76a532f266edae3005e63fadac317a955725b00de380133751efc1a7e1'
$expectedNetworkProcessSha256 =
    'faa8284cf194d7906e5eab5d9136b3be0f125d7901cf08ba63bc015e82001db3'
$expectedUnstrippedInstallEngineSha256 =
    '288be6d81a44ddae50678d01f84506c61de30bb4440c78e2e31e859141d44e96'
$expectedUnstrippedBuildEngineSha256 =
    '2a2d74a039de42e65823d7809ec5ee2e7db9d30bdda6b43e86afceaa0cdde0fb'
$expectedParentEngineSha256 =
    'e7f1baffe745cccdf9d8aecd3e1c96e259180e5b33741a27d0d5358ff645e173'
$expectedPatchSha256 =
    'b251d07c475bfab62766a200589860c3c75634f1ab5e991f934c04b386fdbfe0'
$expectedCppSha256 =
    '74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db'
$expectedHeaderSha256 =
    '6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937'
$expectedManifestSha256 =
    '5ffcaa490b5e64a185c66d36cdb12943d1659fbeff0680aebb593186c8d6daf3'
$expectedCompleteSha256 =
    'aa6d7219ecdf94e30c79723feb2428b68d0c9dc5cb0018f24b6d3a5091af5ad6'
$expectedVp9Sha256 =
    '41fb1aae29fa6e0c32aa7522616df0f2e13787aecb04b59c213ac623d533e3b3'
$expectedBarSha256 = @{
    Debug = '64abae0e459569d82c1ba14d2ba17e11f8c7d7c4057a318aaeb138124ebcfe7e'
    Release = '1b7513a52f94bcd36ec4c5efbf6f8a3280de203eb43063f35d7be9a90c3b52b7'
}

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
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
    $reader = [IO.StreamReader]::new(
        $stream, [Text.Encoding]::UTF8, $true)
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

foreach ($required in @($genericAudit)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B226 audit input: $required"
    }
}

$common = @{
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

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
$observedEngineHashes = [Collections.Generic.List[string]]::new()
$observedSettingsHashes = [Collections.Generic.List[string]]::new()
$observedIntegrationHashes = [Collections.Generic.List[string]]::new()

foreach ($flavor in $flavors) {
    $barName =
        "BB10Browser44-WPE2444-B226-E23OpenMaxReadyR3-$flavor-Rooted.bar"
    $barPath = Join-Path $AppRoot $barName
    $provenancePath = "$barPath.provenance.json"
    foreach ($required in @($barPath, $provenancePath)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
            throw "Missing B226 output: $required"
        }
    }
    $provenance = Get-Content -Raw -LiteralPath $provenancePath |
        ConvertFrom-Json
    $actualBarSha256 = Get-LowerSha256 $barPath
    if ($actualBarSha256 -cne $expectedBarSha256[$flavor] -or
            "$($provenance.bar_sha256)" -cne $actualBarSha256 -or
            "$($provenance.schema)" -cne
                'wpe2444-e23-openmax-ready-bar-v3' -or
            "$($provenance.media_backend)" -cne
                'standard-html-video-direct-mp4-openmax-texturemapper-v3' -or
            "$($provenance.e23_parent_engine_sha256)" -cne
                $expectedParentEngineSha256 -or
            "$($provenance.e23_install_engine_sha256)" -cne
                $expectedUnstrippedInstallEngineSha256 -or
            "$($provenance.e23_build_engine_sha256)" -cne
                $expectedUnstrippedBuildEngineSha256 -or
            "$($provenance.e23_patch_sha256)" -cne $expectedPatchSha256 -or
            "$($provenance.e23_cpp_sha256)" -cne $expectedCppSha256 -or
            "$($provenance.e23_header_sha256)" -cne $expectedHeaderSha256 -or
            "$($provenance.e23_manifest_sha256)" -cne
                $expectedManifestSha256 -or
            "$($provenance.e23_complete_sha256)" -cne
                $expectedCompleteSha256 -or
            "$($provenance.e23_target_max_dimensions)" -cne '720x720' -or
            [int]$provenance.e23_target_fps -ne 60 -or
            "$($provenance.e23_decoder)" -cne 'openmaxal-h264' -or
            "$($provenance.e23_audio)" -cne 'openmaxal-aac-output-mix' -or
            "$($provenance.e23_render)" -cne
                'screen-nv12-eglimage-external-oes-texturemapper' -or
            "$($provenance.e23_external_screen_overlay)" -cne 'off' -or
            "$($provenance.e23_javascript_playback_bridge)" -cne 'off' -or
            "$($provenance.e23_standard_repaint_notification)" -cne 'on' -or
            "$($provenance.e23_standard_frame_metrics)" -cne
                'decoded-plus-dropped' -or
            "$($provenance.e23_standard_fullscreen)" -cne 'on' -or
            "$($provenance.e23_metadata_dimensions)" -cne
                'first-decoded-frame' -or
            "$($provenance.e23_direct_mp4_selection)" -cne
                'empty-deferred-attempts-cleared' -or
            "$($provenance.e23_type_less_video_src)" -cne 'on' -or
            "$($provenance.e23_preload_auto)" -cne 'download-before-play' -or
            "$($provenance.e23_prepare_to_play)" -cne 'download-start' -or
            "$($provenance.e23_ready_state)" -cne 'session-created' -or
            "$($provenance.e23_gstreamer_fallback)" -cne
                'non-mp4-mse-stream' -or
            "$($provenance.youtube_policy)" -cne
                'progressive-h264-aac-with-mse-query-control' -or
            "$($provenance.youtube_policy_sha256)" -cne
                $expectedPolicySha256 -or
            "$($provenance.browser_integration_sha256)" -cne
                $expectedIntegrationSha256 -or
            "$($provenance.packaging_tool_commit)" -cne $expectedToolCommit -or
            "$($provenance.status)" -cne 'pass' -or
            "$($provenance.app_commit)" -cne $expectedAppCommit -or
            [int]$provenance.build_id -ne 226 -or
            "$($provenance.build_flavor)" -cne $flavor -or
            "$($provenance.package_profile)" -cne
                'b226-e3-pgo-use-openmax-ready-r3' -or
            "$($provenance.settings_sha256)" -cne
                $expectedSettingsSha256 -or
            "$($provenance.engine_sha256)" -cne $expectedEngineSha256 -or
            "$($provenance.web_process_sha256)" -cne
                $expectedWebProcessSha256 -or
            "$($provenance.network_process_sha256)" -cne
                $expectedNetworkProcessSha256 -or
            "$($provenance.unstripped_install_engine_sha256)" -cne
                $expectedUnstrippedInstallEngineSha256 -or
            "$($provenance.unstripped_build_engine_sha256)" -cne
                $expectedUnstrippedBuildEngineSha256 -or
            "$($provenance.artifact_volume)" -cne
                'bb10browser-2444-artifacts-e23-openmax-ready-r3' -or
            "$($provenance.enable_video)" -cne 'ON' -or
            "$($provenance.enable_web_audio)" -cne 'ON' -or
            "$($provenance.enable_media_source)" -cne 'ON' -or
            "$($provenance.use_gstreamer)" -cne 'ON' -or
            "$($provenance.use_gstreamer_gl)" -cne 'ON' -or
            "$($provenance.use_external_holepunch)" -cne 'ON' -or
            "$($provenance.video_sink)" -cne
                'openmax-screen-eglimage-texturemapper-direct-mp4' -or
            "$($provenance.decoder)" -cne
                'openmaxal-h264-direct-plus-gstreamer-fallback' -or
            "$($provenance.site_media_controls)" -cne 'unchanged' -or
            "$($provenance.javascript_playback_bridge)" -cne 'off' -or
            [int]$provenance.media_video_frame_ms -ne 16 -or
            "$($provenance.media_video_frame_coalescing)" -cne 'off' -or
            [int]$provenance.media_video_max_lateness_ms -ne 50 -or
            "$($provenance.jsc_llint_ics)" -cne 'off' -or
            "$($provenance.baseline_jit)" -cne 'unchanged-on' -or
            "$($provenance.dfg_jit)" -cne 'unchanged-off' -or
            "$($provenance.pgo_stage)" -cne 'e3-use') {
        throw "B226 provenance contract failed: $flavor"
    }

    $archive = [IO.Compression.ZipFile]::OpenRead($barPath)
    try {
        foreach ($entryContract in @(
            [pscustomobject]@{
                Name = 'native/lib/libWPEWebKit-2.0.so.1'
                Sha = $expectedEngineSha256
            },
            [pscustomobject]@{
                Name = 'native/libexec/wpe-webkit-2.0/WPEWebProcess.bin'
                Sha = $expectedWebProcessSha256
            },
            [pscustomobject]@{
                Name = 'native/libexec/wpe-webkit-2.0/WPENetworkProcess.bin'
                Sha = $expectedNetworkProcessSha256
            },
            [pscustomobject]@{
                Name = 'native/data/settings.conf'
                Sha = $expectedSettingsSha256
            },
            [pscustomobject]@{
                Name = 'native/assets/browser-integration.js'
                Sha = $expectedIntegrationSha256
            },
            [pscustomobject]@{
                Name = 'native/lib/gstreamer-1.0/libgstbb10vp9parse.so'
                Sha = $expectedVp9Sha256
            }
        )) {
            $actualEntrySha = Get-ZipEntrySha256 $archive $entryContract.Name
            if ($actualEntrySha -cne $entryContract.Sha) {
                throw "B226 BAR entry hash mismatch: $($entryContract.Name)"
            }
        }

        $settingsText = Get-ZipEntryText $archive 'native/data/settings.conf'
        foreach ($row in @(
            'media-video-frame-pacing=on',
            'media-video-frame-ms=16',
            'media-video-frame-coalescing=off',
            'media-video-max-lateness-ms=50',
            'media-video-codec-policy=h264-only',
            'keep-awake=on',
            'jsc-llint-ics=off'
        )) {
            Assert-ExactTextRow $settingsText $row "B226 $flavor settings"
        }

        $integrationText = Get-ZipEntryText $archive `
            'native/assets/browser-integration.js'
        foreach ($token in @(
            '__bb10E23YouTubeMediaPolicy',
            'BB10_E23_YOUTUBE_POLICY mode=',
            'bb10_e23_mse=1',
            "htmlMediaElementMethods: 'unchanged'",
            "controls: 'site-owned'",
            "geometry: 'site-owned'"
        )) {
            if (-not $integrationText.Contains($token)) {
                throw "B226 integration token missing: $token"
            }
        }
        foreach ($forbidden in @(
            'HTMLMediaElement.prototype.play =',
            'HTMLVideoElement.prototype.requestFullscreen =',
            '__bb10E23VideoGeometryOverride'
        )) {
            if ($integrationText.Contains($forbidden)) {
                throw "B226 integration contains forbidden override: $forbidden"
            }
        }

        $evidenceRoot =
            'native/lib/build-provenance/e19-vp9-caps-lifetime-r1/'
        $manifestName =
            $evidenceRoot + 'E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt'
        $completeName =
            $evidenceRoot + 'E23_OPENMAX_READY_R3_COMPLETE.sha256'
        if ((Get-ZipEntrySha256 $archive $manifestName) -cne
                $expectedManifestSha256 -or
                (Get-ZipEntrySha256 $archive $completeName) -cne
                $expectedCompleteSha256) {
            throw "B226 packaged E23 evidence hash mismatch: $flavor"
        }
        $manifestText = Get-ZipEntryText $archive $manifestName
        foreach ($row in @(
            'schema=wpe2444-e23-openmax-ready-engine-v3',
            'stage=e23-openmax-ready-r3',
            "parent_engine_sha256=$expectedParentEngineSha256",
            "engine_sha256=$expectedUnstrippedInstallEngineSha256",
            'decoder=openmaxal-h264',
            'audio=openmaxal-aac-output-mix',
            'render=screen-nv12-eglimage-external-oes-texturemapper',
            'target_max_dimensions=720x720',
            'target_fps=60',
            'external_screen_overlay=off',
            'javascript_playback_bridge=off',
            'standard_fullscreen=on',
            'metadata_dimensions=first-decoded-frame',
            'direct_mp4_selection=empty-deferred-attempts-cleared',
            'type_less_video_src=on',
            'preload_auto=download-before-play',
            'prepare_to_play=download-start',
            'ready_state=session-created',
            'gstreamer_fallback=non-mp4-mse-stream',
            'status=pass'
        )) {
            Assert-ExactTextRow $manifestText $row "B226 $flavor E23 manifest"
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
                throw "B226 staged engine dependency missing: $needed"
            }
        }
        if ($dynamicText.Contains('(TEXTREL)') -or
                $dynamicText -match 'libmmrndclient|libstrm') {
            throw "B226 staged engine has forbidden dynamic state: $flavor"
        }

        $descriptorEntry = "$($provenance.package_descriptor_entry)"
        $descriptorText = Get-ZipEntryText $archive $descriptorEntry
        foreach ($environment in @(
            'BB10_WPE_GSTREAMER_DOM_MEDIA',
            'WEBKIT_GST_DISABLE_GL_SINK',
            'BB10_WPE_E23_OPENMAX_TEXTUREMAPPER'
        )) {
            if ([Regex]::Matches(
                    $descriptorText,
                    [Regex]::Escape($environment)).Count -ne 1) {
                throw "B226 descriptor environment mismatch: $environment"
            }
        }
    }
    finally { $archive.Dispose() }

    $arguments = $common.Clone()
    $arguments.BarRel = $barName
    $arguments.StagingDir = "$($provenance.staging_dir)"
    $arguments.AppRoot = $AppRoot
    $arguments.ExpectedBuildId = 226
    $arguments.ExpectedFlavor = $flavor
    & $genericAudit @arguments
    if (-not $?) { throw "Generic B226 BAR audit failed: $flavor" }

    $observedEngineHashes.Add("$($provenance.engine_sha256)")
    $observedSettingsHashes.Add("$($provenance.settings_sha256)")
    $observedIntegrationHashes.Add("$($provenance.browser_integration_sha256)")
    Write-Output (
        "E23_B226_R3_FINAL_AUDIT_OK=1 flavor=$flavor " +
        "bar_sha256=$actualBarSha256 engine_sha256=$expectedEngineSha256 " +
        'frame_ms=16 target=720x720@60')
}

if ($flavors.Count -eq 2) {
    foreach ($contract in @(
        [pscustomobject]@{ Name = 'engine'; Values = $observedEngineHashes },
        [pscustomobject]@{ Name = 'settings'; Values = $observedSettingsHashes },
        [pscustomobject]@{ Name = 'integration'; Values = $observedIntegrationHashes }
    )) {
        if (@($contract.Values | Select-Object -Unique).Count -ne 1) {
            throw "B226 Debug/Release functional contract differs: $($contract.Name)"
        }
    }
}
