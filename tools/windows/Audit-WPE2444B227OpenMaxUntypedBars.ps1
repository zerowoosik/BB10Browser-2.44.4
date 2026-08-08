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
    '0254cf4e6d63cfc60c80a1bab9666d6167c455e37b3a0a82399a11eb9132591b'
$expectedWebProcessSha256 =
    '67448f76a532f266edae3005e63fadac317a955725b00de380133751efc1a7e1'
$expectedNetworkProcessSha256 =
    'faa8284cf194d7906e5eab5d9136b3be0f125d7901cf08ba63bc015e82001db3'
$expectedUnstrippedInstallEngineSha256 =
    'c6f5e1365a319778a6967a5bc5e3d7b2a74573a4fd57be5c775b3c43946987fb'
$expectedUnstrippedBuildEngineSha256 =
    'e5ada2843abfa03c00f31905f39478a5238d8da8c46d750835657d254ffde1a5'
$expectedParentEngineSha256 =
    '288be6d81a44ddae50678d01f84506c61de30bb4440c78e2e31e859141d44e96'
$expectedPatchSha256 =
    'af563814ae47264d1e640efdc03cab699a891960b37a243befdf7271299781b4'
$expectedParentMediaPlayerSha256 =
    'e6aab00153b4bb9a871247a2eb2e79f41b1529b6fdb49b01a45f7f6f115a4a83'
$expectedMediaPlayerSha256 =
    'e3eb1b619f1cbe39644f4e721eae87ac313a0c94973dff383a1b158f9206c462'
$expectedManifestSha256 =
    '8ecfb30f9117be3ef5f978293daedd8f9e19a438c95974bb58b5202e10ba2557'
$expectedCompleteSha256 =
    '1977f4b29fee22646bed3f9a93283489d8f66d65abc8fc2ff722ea6b3f2761b6'
$expectedVp9Sha256 =
    '41fb1aae29fa6e0c32aa7522616df0f2e13787aecb04b59c213ac623d533e3b3'
$expectedBarSha256 = @{
    Debug = 'eed98453c6703d683bc12c62e710552bd3d58859e9e5fdf24897a6354eb8ac37'
    Release = 'aad389ba1a1fd63bc026a70c3ff8fe7f7886a3d341c7b69b4f6b90d196317fce'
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

if (-not (Test-Path -LiteralPath $genericAudit -PathType Leaf)) {
    throw "Missing B227 generic audit: $genericAudit"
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
$functionalHashes = [Collections.Generic.List[string]]::new()

foreach ($flavor in $flavors) {
    $barName =
        "BB10Browser44-WPE2444-B227-E23OpenMaxUntypedR4-$flavor-Rooted.bar"
    $barPath = Join-Path $AppRoot $barName
    $provenancePath = "$barPath.provenance.json"
    foreach ($required in @($barPath, $provenancePath)) {
        if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
            throw "Missing B227 output: $required"
        }
    }
    $provenance = Get-Content -Raw -LiteralPath $provenancePath |
        ConvertFrom-Json
    $actualBarSha256 = Get-LowerSha256 $barPath
    if ($actualBarSha256 -cne $expectedBarSha256[$flavor] -or
            "$($provenance.bar_sha256)" -cne $actualBarSha256 -or
            "$($provenance.schema)" -cne
                'wpe2444-e23-openmax-untyped-bar-v4' -or
            "$($provenance.media_backend)" -cne
                'standard-html-video-url-aware-openmax-texturemapper-v4' -or
            "$($provenance.e23_parent_engine_sha256)" -cne
                $expectedParentEngineSha256 -or
            "$($provenance.e23_install_engine_sha256)" -cne
                $expectedUnstrippedInstallEngineSha256 -or
            "$($provenance.e23_build_engine_sha256)" -cne
                $expectedUnstrippedBuildEngineSha256 -or
            "$($provenance.e23_patch_sha256)" -cne $expectedPatchSha256 -or
            "$($provenance.e23_parent_media_player_sha256)" -cne
                $expectedParentMediaPlayerSha256 -or
            "$($provenance.e23_media_player_sha256)" -cne
                $expectedMediaPlayerSha256 -or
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
            "$($provenance.e23_external_holepunch)" -cne
                'on-backend-registration-only' -or
            "$($provenance.e23_external_screen_overlay)" -cne 'off' -or
            "$($provenance.e23_javascript_playback_bridge)" -cne 'off' -or
            "$($provenance.e23_standard_repaint_notification)" -cne 'on' -or
            "$($provenance.e23_standard_frame_metrics)" -cne
                'decoded-plus-dropped' -or
            "$($provenance.e23_standard_fullscreen)" -cne 'on' -or
            "$($provenance.e23_metadata_dimensions)" -cne
                'first-decoded-frame' -or
            "$($provenance.e23_typed_mp4)" -cne 'openmax' -or
            "$($provenance.e23_type_less_mp4)" -cne 'openmax-url-aware' -or
            "$($provenance.e23_empty_element_selection)" -cne 'deferred' -or
            "$($provenance.e23_non_mp4_fallback)" -cne 'gstreamer' -or
            "$($provenance.e23_r3_ready_contract)" -cne 'inherited' -or
            "$($provenance.youtube_policy)" -cne
                'progressive-h264-aac-with-mse-query-control' -or
            "$($provenance.youtube_policy_sha256)" -cne
                $expectedPolicySha256 -or
            "$($provenance.browser_integration_sha256)" -cne
                $expectedIntegrationSha256 -or
            "$($provenance.packaging_tool_commit)" -cne $expectedToolCommit -or
            "$($provenance.status)" -cne 'pass' -or
            "$($provenance.app_commit)" -cne $expectedAppCommit -or
            [int]$provenance.build_id -ne 227 -or
            "$($provenance.build_flavor)" -cne $flavor -or
            "$($provenance.package_profile)" -cne
                'b227-e3-pgo-use-openmax-untyped-r4' -or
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
                'bb10browser-2444-artifacts-e23-openmax-untyped-r4' -or
            "$($provenance.enable_video)" -cne 'ON' -or
            "$($provenance.enable_web_audio)" -cne 'ON' -or
            "$($provenance.enable_media_source)" -cne 'ON' -or
            "$($provenance.use_external_holepunch)" -cne 'ON' -or
            [int]$provenance.media_video_frame_ms -ne 16 -or
            "$($provenance.pgo_stage)" -cne 'e3-use') {
        throw "B227 provenance contract failed: $flavor"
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
            if ((Get-ZipEntrySha256 $archive $entryContract.Name) -cne
                    $entryContract.Sha) {
                throw "B227 BAR entry hash mismatch: $($entryContract.Name)"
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
            Assert-ExactTextRow $settingsText $row "B227 $flavor settings"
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
                throw "B227 integration token missing: $token"
            }
        }
        foreach ($forbidden in @(
            'HTMLMediaElement.prototype.play =',
            'HTMLVideoElement.prototype.requestFullscreen =',
            '__bb10E23VideoGeometryOverride'
        )) {
            if ($integrationText.Contains($forbidden)) {
                throw "B227 integration contains forbidden override: $forbidden"
            }
        }

        $evidenceRoot =
            'native/lib/build-provenance/e19-vp9-caps-lifetime-r1/'
        $manifestName = $evidenceRoot +
            'E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt'
        $completeName = $evidenceRoot +
            'E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256'
        if ((Get-ZipEntrySha256 $archive $manifestName) -cne
                $expectedManifestSha256 -or
                (Get-ZipEntrySha256 $archive $completeName) -cne
                $expectedCompleteSha256) {
            throw "B227 packaged R4 evidence hash mismatch: $flavor"
        }
        $manifestText = Get-ZipEntryText $archive $manifestName
        foreach ($row in @(
            'schema=wpe2444-e23-openmax-untyped-engine-v4',
            'stage=e23-openmax-untyped-r4',
            'parent=e23-openmax-ready-r3',
            "parent_engine_sha256=$expectedParentEngineSha256",
            "engine_sha256=$expectedUnstrippedInstallEngineSha256",
            "build_engine_sha256=$expectedUnstrippedBuildEngineSha256",
            "patch_sha256=$expectedPatchSha256",
            "parent_media_player_sha256=$expectedParentMediaPlayerSha256",
            "media_player_sha256=$expectedMediaPlayerSha256",
            'decoder=openmaxal-h264',
            'audio=openmaxal-aac-output-mix',
            'render=screen-nv12-eglimage-external-oes-texturemapper',
            'target_max_dimensions=720x720',
            'target_fps=60',
            'external_screen_overlay=off',
            'javascript_playback_bridge=off',
            'standard_html_video=on',
            'typed_mp4=openmax',
            'type_less_mp4=openmax-url-aware',
            'empty_element_selection=deferred',
            'non_mp4_fallback=gstreamer',
            'media_source=on',
            'web_audio=on',
            'pgo_stage=e3-use',
            'status=pass'
        )) {
            Assert-ExactTextRow $manifestText $row `
                "B227 $flavor R4 manifest"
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
                throw "B227 staged engine dependency missing: $needed"
            }
        }
        if ($dynamicText.Contains('(TEXTREL)') -or
                $dynamicText -match 'libmmrndclient|libstrm') {
            throw "B227 staged engine has forbidden dynamic state: $flavor"
        }

        $descriptorText = Get-ZipEntryText $archive `
            "$($provenance.package_descriptor_entry)"
        foreach ($environment in @(
            'BB10_WPE_GSTREAMER_DOM_MEDIA',
            'WEBKIT_GST_DISABLE_GL_SINK',
            'BB10_WPE_E23_OPENMAX_TEXTUREMAPPER'
        )) {
            if ([Regex]::Matches(
                    $descriptorText,
                    [Regex]::Escape($environment)).Count -ne 1) {
                throw "B227 descriptor environment mismatch: $environment"
            }
        }
    }
    finally { $archive.Dispose() }

    $arguments = $common.Clone()
    $arguments.BarRel = $barName
    $arguments.StagingDir = "$($provenance.staging_dir)"
    $arguments.AppRoot = $AppRoot
    $arguments.ExpectedBuildId = 227
    $arguments.ExpectedFlavor = $flavor
    & $genericAudit @arguments
    if (-not $?) { throw "Generic B227 BAR audit failed: $flavor" }

    $functionalHashes.Add(
        "$($provenance.engine_sha256):$($provenance.settings_sha256):" +
        "$($provenance.browser_integration_sha256)")
    Write-Output (
        "E23_B227_R4_FINAL_AUDIT_OK=1 flavor=$flavor " +
        "bar_sha256=$actualBarSha256 engine_sha256=$expectedEngineSha256 " +
        'frame_ms=16 target=720x720@60 type_less_mp4=openmax-url-aware')
}

if ($flavors.Count -eq 2 -and
        @($functionalHashes | Select-Object -Unique).Count -ne 1) {
    throw 'B227 Debug/Release functional contract differs'
}
