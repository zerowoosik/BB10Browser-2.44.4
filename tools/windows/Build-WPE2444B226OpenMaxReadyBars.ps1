param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot `
    'e21-package-b218-media-lifetime-r1.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b226-openmax-ready-r3.generated.ps1'
$expectedTemplateSha256 =
    '9c2638e82872eb6d7ab9b4f7b2770086410948c2566a0bd6aaebdbecd73e16fd'
$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-ready-r3'
$parentEngineSha256 =
    'e7f1baffe745cccdf9d8aecd3e1c96e259180e5b33741a27d0d5358ff645e173'
$engineSha256 =
    '288be6d81a44ddae50678d01f84506c61de30bb4440c78e2e31e859141d44e96'
$buildEngineSha256 =
    '2a2d74a039de42e65823d7809ec5ee2e7db9d30bdda6b43e86afceaa0cdde0fb'
$patchSha256 =
    'b251d07c475bfab62766a200589860c3c75634f1ab5e991f934c04b386fdbfe0'
$cppSha256 =
    '74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db'
$headerSha256 =
    '6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937'
$manifestSha256 =
    '5ffcaa490b5e64a185c66d36cdb12943d1659fbeff0680aebb593186c8d6daf3'
$completeSha256 =
    'aa6d7219ecdf94e30c79723feb2428b68d0c9dc5cb0018f24b6d3a5091af5ad6'
$policySha256 =
    '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297'
$integrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$settingsSha256 =
    '6b20928fb52c81002273b27a1c4af2aa08d84c53f18d897075c40a833d84c515'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B218 package template: $templatePath"
}
if ((Get-LowerSha256 $templatePath) -cne $expectedTemplateSha256) {
    throw 'Unexpected B218 package template hash'
}
$script:text = [IO.File]::ReadAllText($templatePath).Replace("`r`n", "`n")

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
        throw "B226 generator anchor mismatch label=$Label count=$count"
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
        throw "B226 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

$parameterAnchor = @'
    [string]$OutputBar = ''
)
'@
$parameterContract = @'
    [string]$OutputBar = '',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23'
)
'@
Replace-Exact $parameterAnchor $parameterContract 'E23 root parameter'
Replace-Exact '$buildId = 218' '$buildId = 226' 'build ID'
Replace-Exact "`$revision = 'R1'" "`$revision = 'R3'" 'revision'
Replace-Exact "`$artifactVolume = 'bb10browser-2444-artifacts-e21-media-lifetime-r2'" `
    "`$artifactVolume = '$artifactVolume'" 'artifact volume'
Replace-Exact `
    '"BB10Browser44-WPE2444-B218-E21MediaLifetimeR1-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B226-E23OpenMaxReadyR3-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '$exportRoot = Join-Path $root ".e21-export-$safeOutput-$stamp"' `
    '$exportRoot = Join-Path $root ".e23-export-$safeOutput-$stamp"' `
    'export directory'
Replace-Exact `
    '"bb10browser44-e21-b218-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b226-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-AllExact 'b218-e3-pgo-use-r4' `
    'b226-e3-pgo-use-openmax-ready-r3' 3 'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '218'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '226'" `
    'PACKAGE_INPUTS build ID'
Replace-Exact `
    "`$expectedAppCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'" `
    "`$expectedAppCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'`n`$expectedToolCommit = 'c21872c0be00a205cefa355fe18e8bd9ced6f517'" `
    'separate app and packaging tool commits'
Replace-Exact '$toolCommit -cne $expectedAppCommit' `
    '$toolCommit -cne $expectedToolCommit' 'packaging tool commit check'

$policyVariableAnchor = @'
$vp9PluginSourceSha256 =
    '12b3f8295ad3c83d9c2a9876277fff710de94f14d516a8a2b2642e0333559e8e'
'@
$policyVariables = @"
`$vp9PluginSourceSha256 =
    '12b3f8295ad3c83d9c2a9876277fff710de94f14d516a8a2b2642e0333559e8e'
`$e23PolicyPath = Join-Path `$E23Root 'tools\media\e23\e23-youtube-progressive-policy.js'
`$e23PolicySha256 = '$policySha256'
`$e23IntegrationSha256 = '$integrationSha256'
`$e23SettingsSha256 = '$settingsSha256'
"@
Replace-Exact $policyVariableAnchor $policyVariables 'E23 policy variables'
Replace-Exact `
    'foreach ($requiredPath in @($baseBar, $baseProvenancePath, $docker)) {' `
    'foreach ($requiredPath in @($baseBar, $baseProvenancePath, $docker, $e23PolicyPath)) {' `
    'E23 policy preflight'

$hashFunctionAnchor = @'
function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}
'@
$hashFunctions = @'
function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Get-Utf8TextSha256 {
    param([Parameter(Mandatory = $true)][string]$Text)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.UTF8Encoding]::new($false).GetBytes($Text)
        return ([BitConverter]::ToString(
            $hasher.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    }
    finally { $hasher.Dispose() }
}
'@
Replace-Exact $hashFunctionAnchor $hashFunctions 'UTF-8 hash helper'

$oldMediaEnvironment = @'
$mediaEnvironment = @"
    <env var="BB10_WPE_GSTREAMER_DOM_MEDIA" value="1"/>
    <env var="WEBKIT_GST_DISABLE_GL_SINK" value="1"/>
"@.TrimEnd()
'@
$newMediaEnvironment = @'
$mediaEnvironment = @"
    <env var="BB10_WPE_GSTREAMER_DOM_MEDIA" value="1"/>
    <env var="WEBKIT_GST_DISABLE_GL_SINK" value="1"/>
    <env var="BB10_WPE_E23_OPENMAX_TEXTUREMAPPER" value="1"/>
"@.TrimEnd()
'@
Replace-Exact $oldMediaEnvironment $newMediaEnvironment `
    'E23 descriptor identity environment'

$newEngineContract = @"
test -s "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
test "`$(sha256sum "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt" | awk '{print `$1}')" = '$manifestSha256'
grep -Fxq schema=wpe2444-e23-openmax-ready-engine-v3 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq stage=e23-openmax-ready-r3 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq parent=e23-openmax-routing-r2 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=$parentEngineSha256 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=$engineSha256 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=$patchSha256 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq cpp_sha256=$cppSha256 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq header_sha256=$headerSha256 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq decoder=openmaxal-h264 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq audio=openmaxal-aac-output-mix "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq render=screen-nv12-eglimage-external-oes-texturemapper "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq clock=openmax-position-pts-microseconds "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq target_max_dimensions=720x720 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq target_fps=60 "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq external_holepunch=on-backend-registration-only "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq external_screen_overlay=off "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq javascript_playback_bridge=off "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq standard_repaint_notification=on "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq standard_frame_metrics=decoded-plus-dropped "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq standard_fullscreen=on "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq metadata_dimensions=first-decoded-frame "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq direct_mp4_selection=empty-deferred-attempts-cleared "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq type_less_video_src=on "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq preload_auto=download-before-play "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq prepare_to_play=download-start "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq ready_state=session-created "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq gstreamer_fallback=non-mp4-mse-stream "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq gstreamer=on "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq media_source=on "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq web_audio=on "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq pgo_stage=e3-use "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "`$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt"
test -s "`$root/E23_OPENMAX_READY_R3_COMPLETE.sha256"
test "`$(sha256sum "`$root/E23_OPENMAX_READY_R3_COMPLETE.sha256" | awk '{print `$1}')" = '$completeSha256'
test -s "`$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "`$root" && sha256sum -c E23_OPENMAX_READY_R3_COMPLETE.sha256)
(cd "`$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
"@
$engineContractPattern =
    '(?ms)^test -s "\$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST\.txt"\n' +
    '.*?^\(cd "\$parent_root" && sha256sum -c ' +
    'E10_GSTREAMER_DOM_COMPLETE\.sha256\)$'
$engineContractRegex = [Regex]::new($engineContractPattern)
$engineContractMatches = $engineContractRegex.Matches($script:text)
if ($engineContractMatches.Count -ne 1) {
    throw "B226 generator anchor mismatch label=E23 engine contract count=$($engineContractMatches.Count)"
}
$script:text = $engineContractRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newEngineContract
    }, 1)
Replace-Exact 'E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt' `
    'engine manifest evidence'
Replace-Exact 'E21_MEDIA_LIFETIME_COMPLETE.sha256' `
    'E23_OPENMAX_READY_R3_COMPLETE.sha256' `
    'engine completion evidence'

$oldRetainedMarkers = @'
grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'callback=dropped-shutdown' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$newRetainedMarkers = @'
grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'callback=dropped-shutdown' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_ROUTING_E23_R2' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E23_R3 stage=play status=begin' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'stage=playback-summary decoded=%llu presented=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $oldRetainedMarkers $newRetainedMarkers 'E23 engine markers'

$dynamicAnchor = @'
grep -Fq 'libgstgl-1.0.so.0' "$out/e10-staged-engine-dynamic.txt"
'@
$dynamicContract = @'
grep -Fq 'libgstgl-1.0.so.0' "$out/e10-staged-engine-dynamic.txt"
grep -Fq 'Shared library: [libOpenMAXAL.so.1]' "$out/e10-staged-engine-dynamic.txt"
grep -Fq 'Shared library: [libscreen.so.1]' "$out/e10-staged-engine-dynamic.txt"
grep -Fq 'Shared library: [libEGL.so.1]' "$out/e10-staged-engine-dynamic.txt"
grep -Fq 'Shared library: [libGLESv2.so.1]' "$out/e10-staged-engine-dynamic.txt"
if grep -Fq '(TEXTREL)' "$out/e10-staged-engine-dynamic.txt"; then
  echo 'E23 staged engine contains TEXTREL' >&2
  exit 92
fi
'@
Replace-Exact $dynamicAnchor $dynamicContract 'E23 dynamic contract'

$mutationAnchor = @'
$stagedEngineSha256 = Get-LowerSha256 (
    Join-Path $staging 'lib\libWPEWebKit-2.0.so.1')
'@
$mutationBlock = @"
`$settingsPath = Join-Path `$staging 'data\settings.conf'
`$settingsText = [IO.File]::ReadAllText(`$settingsPath)
`$settingsMatches = [Regex]::Matches(
    `$settingsText, '(?m)^media-video-frame-ms=25\r?`$')
if (`$settingsMatches.Count -ne 1) {
    throw 'B226 media frame setting anchor is missing or duplicated'
}
`$settingsText = [Regex]::Replace(
    `$settingsText,
    '(?m)^media-video-frame-ms=25(?=\r?`$)',
    'media-video-frame-ms=16')
[IO.File]::WriteAllText(
    `$settingsPath, `$settingsText, [Text.UTF8Encoding]::new(`$false))
if ((Get-LowerSha256 `$settingsPath) -cne `$e23SettingsSha256) {
    throw 'B226 settings hash mismatch after 16ms promotion'
}

`$crlf = ([string][char]13) + ([string][char]10)
`$lf = [string][char]10
`$cr = [string][char]13
`$policyText = [IO.File]::ReadAllText(`$e23PolicyPath)
`$policyText = `$policyText.Replace(`$crlf, `$lf).Replace(`$cr, `$lf).TrimEnd() + `$lf
if ((Get-Utf8TextSha256 `$policyText) -cne `$e23PolicySha256) {
    throw 'B226 normalized YouTube policy hash mismatch'
}
`$integrationPath = Join-Path `$staging 'assets\browser-integration.js'
`$integrationText = [IO.File]::ReadAllText(`$integrationPath)
`$integrationText = `$integrationText.Replace(`$crlf, `$lf).Replace(`$cr, `$lf)
`$integrationText = `$policyText + `$integrationText
[IO.File]::WriteAllText(
    `$integrationPath, `$integrationText, [Text.UTF8Encoding]::new(`$false))
if ((Get-LowerSha256 `$integrationPath) -cne `$e23IntegrationSha256) {
    throw 'B226 browser integration hash mismatch after policy prepend'
}

`$stagedEngineSha256 = Get-LowerSha256 (
    Join-Path `$staging 'lib\libWPEWebKit-2.0.so.1')
"@
Replace-Exact $mutationAnchor $mutationBlock 'B226 settings and policy mutation'

$packageFrameAnchor = @'
Set-ExactPackageRow $packageLines `
    'pgo_stage_staged_engine_sha256' $stagedEngineSha256
'@
$packageFrameContract = @'
Set-ExactPackageRow $packageLines `
    'pgo_stage_staged_engine_sha256' $stagedEngineSha256
Set-ExactPackageRow $packageLines 'media_video_frame_ms_default' '16'
Set-ExactPackageRow $packageLines 'hot_baseline_settings_sha256' `
    $e23SettingsSha256
'@
Replace-Exact $packageFrameAnchor $packageFrameContract `
    'PACKAGE_INPUTS 16ms frame contract'

$oldPackageRow = @'
    [pscustomobject]@{ key = 'e21_streaming_shutdown_guard'; value = 'on' },
'@
$newPackageRows = @"
    [pscustomobject]@{ key = 'e21_streaming_shutdown_guard'; value = 'on' },
    [pscustomobject]@{ key = 'e23_openmax_texturemapper'; value = 'standard-html-video-direct-mp4-v3' },
    [pscustomobject]@{ key = 'e23_direct_mp4_selection'; value = 'empty-deferred-attempts-cleared' },
    [pscustomobject]@{ key = 'e23_type_less_video_src'; value = 'on' },
    [pscustomobject]@{ key = 'e23_preload_auto'; value = 'download-before-play' },
    [pscustomobject]@{ key = 'e23_prepare_to_play'; value = 'download-start' },
    [pscustomobject]@{ key = 'e23_ready_state'; value = 'session-created' },
    [pscustomobject]@{ key = 'e23_gstreamer_fallback'; value = 'non-mp4-mse-stream' },
    [pscustomobject]@{ key = 'e23_artifact_volume'; value = '$artifactVolume' },
    [pscustomobject]@{ key = 'e23_parent_engine_sha256'; value = '$parentEngineSha256' },
    [pscustomobject]@{ key = 'e23_install_engine_sha256'; value = '$engineSha256' },
    [pscustomobject]@{ key = 'e23_build_engine_sha256'; value = '$buildEngineSha256' },
    [pscustomobject]@{ key = 'e23_patch_sha256'; value = '$patchSha256' },
    [pscustomobject]@{ key = 'e23_cpp_sha256'; value = '$cppSha256' },
    [pscustomobject]@{ key = 'e23_header_sha256'; value = '$headerSha256' },
    [pscustomobject]@{ key = 'e23_manifest_sha256'; value = '$manifestSha256' },
    [pscustomobject]@{ key = 'e23_complete_sha256'; value = '$completeSha256' },
    [pscustomobject]@{ key = 'e23_target_max_dimensions'; value = '720x720' },
    [pscustomobject]@{ key = 'e23_target_fps'; value = '60' },
    [pscustomobject]@{ key = 'e23_decoder'; value = 'openmaxal-h264' },
    [pscustomobject]@{ key = 'e23_audio'; value = 'openmaxal-aac-output-mix' },
    [pscustomobject]@{ key = 'e23_render'; value = 'screen-nv12-eglimage-external-oes-texturemapper' },
    [pscustomobject]@{ key = 'e23_external_screen_overlay'; value = 'off' },
    [pscustomobject]@{ key = 'e23_javascript_playback_bridge'; value = 'off' },
    [pscustomobject]@{ key = 'e23_site_media_controls'; value = 'unchanged' },
    [pscustomobject]@{ key = 'b226_media_frame_ms'; value = '16' },
    [pscustomobject]@{ key = 'b226_youtube_policy'; value = 'progressive-h264-aac-with-mse-query-control' },
    [pscustomobject]@{ key = 'b226_youtube_policy_sha256'; value = '$policySha256' },
    [pscustomobject]@{ key = 'b226_browser_integration_sha256'; value = '$integrationSha256' },
    [pscustomobject]@{ key = 'b226_packaging_tool_commit'; value = `$expectedToolCommit },
"@
Replace-Exact $oldPackageRow $newPackageRows 'E23 PACKAGE_INPUTS rows'

$allowedChangedAnchor = @'
    'lib/libWPEWebKit-2.0.so.1',
'@
$allowedChangedRows = @'
    'lib/libWPEWebKit-2.0.so.1',
    'data/settings.conf',
    'assets/browser-integration.js',
'@
Replace-Exact $allowedChangedAnchor $allowedChangedRows `
    'B226 approved app-only mutations'

Replace-Exact `
    "`$settingsText -notmatch '(?m)^media-video-frame-ms=25\r?`$'" `
    "`$settingsText -notmatch '(?m)^media-video-frame-ms=16\r?`$'" `
    'staged media frame setting'
$integrationGuardAnchor = @'
if (-not $integrationText.Contains(
        'if (window.__bb10GStreamerDOMMedia === true)')) {
    throw 'Packaged E10 integration lacks its no-bridge guard'
}
'@
$integrationGuardContract = @"
if (-not `$integrationText.Contains(
        'if (window.__bb10GStreamerDOMMedia === true)')) {
    throw 'Packaged E10 integration lacks its no-bridge guard'
}
foreach (`$e23Token in @(
    '__bb10E23YouTubeMediaPolicy',
    'BB10_E23_YOUTUBE_POLICY mode=',
    'bb10_e23_mse=1',
    "htmlMediaElementMethods: 'unchanged'",
    "controls: 'site-owned'",
    "geometry: 'site-owned'"
)) {
    if (-not `$integrationText.Contains(`$e23Token)) {
        throw "Packaged B226 integration lacks E23 policy token: `$e23Token"
    }
}
if ((Get-LowerSha256 `$integrationPath) -cne `$e23IntegrationSha256) {
    throw 'Packaged B226 browser integration hash mismatch'
}
"@
Replace-Exact $integrationGuardAnchor $integrationGuardContract `
    'staged E23 policy contract'
$descriptorIdentityAnchor = @'
        [Regex]::Matches(
        $descriptorText, 'WEBKIT_GST_DISABLE_GL_SINK').Count -ne 1 -or
'@
$descriptorIdentityContract = @'
        [Regex]::Matches(
        $descriptorText, 'WEBKIT_GST_DISABLE_GL_SINK').Count -ne 1 -or
        [Regex]::Matches(
        $descriptorText, 'BB10_WPE_E23_OPENMAX_TEXTUREMAPPER').Count -ne 1 -or
'@
Replace-Exact $descriptorIdentityAnchor $descriptorIdentityContract `
    'descriptor E23 identity contract'

$oldProvenanceRows = @'
    schema = 'wpe2444-e21-media-lifetime-bar-v1'
    media_lifetime = 'weak-compositor-callbacks-plus-shutdown-guards-v1'
    e21_parent_engine_sha256 = '0d94ce66b83e27dad31c6787559db2be6f87732da981c48f667b9ead7bbf4732'
    e21_install_engine_sha256 = '6b0e907465e5838e521ccd51a97e2640c6a5bcfd987b0c1c0b97567c026e5ccc'
    e21_build_engine_sha256 = 'e3a430c1a5377467ad6482adcc88646f70cd8287910c7a29590ef27b31200eac'
    e21_source_sha256 = 'ed77e73d69fafaee060cafeab8f12531f1f61573db922b897dcc845e2c8908b0'
    e21_patch_sha256 = '4a8b030b33c2873d6c325c8740e05d6af0729ccff72be3a1cc08b7f53f2305b1'
    e21_weak_compositor_callbacks = 2
    e21_streaming_shutdown_guard = 'on'
'@
$newProvenanceRows = @"
    schema = 'wpe2444-e23-openmax-ready-bar-v3'
    media_backend = 'standard-html-video-direct-mp4-openmax-texturemapper-v3'
    e23_parent_engine_sha256 = '$parentEngineSha256'
    e23_install_engine_sha256 = '$engineSha256'
    e23_build_engine_sha256 = '$buildEngineSha256'
    e23_patch_sha256 = '$patchSha256'
    e23_cpp_sha256 = '$cppSha256'
    e23_header_sha256 = '$headerSha256'
    e23_manifest_sha256 = '$manifestSha256'
    e23_complete_sha256 = '$completeSha256'
    e23_target_max_dimensions = '720x720'
    e23_target_fps = 60
    e23_decoder = 'openmaxal-h264'
    e23_audio = 'openmaxal-aac-output-mix'
    e23_render = 'screen-nv12-eglimage-external-oes-texturemapper'
    e23_external_screen_overlay = 'off'
    e23_javascript_playback_bridge = 'off'
    e23_standard_repaint_notification = 'on'
    e23_standard_frame_metrics = 'decoded-plus-dropped'
    e23_standard_fullscreen = 'on'
    e23_metadata_dimensions = 'first-decoded-frame'
    e23_direct_mp4_selection = 'empty-deferred-attempts-cleared'
    e23_type_less_video_src = 'on'
    e23_preload_auto = 'download-before-play'
    e23_prepare_to_play = 'download-start'
    e23_ready_state = 'session-created'
    e23_gstreamer_fallback = 'non-mp4-mse-stream'
    youtube_policy = 'progressive-h264-aac-with-mse-query-control'
    youtube_policy_sha256 = '$policySha256'
    browser_integration_sha256 = '$integrationSha256'
    packaging_tool_commit = `$expectedToolCommit
"@
Replace-Exact $oldProvenanceRows $newProvenanceRows 'E23 provenance rows'
Replace-Exact `
    "    unstripped_install_engine_sha256 = '6b0e907465e5838e521ccd51a97e2640c6a5bcfd987b0c1c0b97567c026e5ccc'" `
    "    unstripped_install_engine_sha256 = '$engineSha256'" `
    'unstripped install engine hash'
Replace-Exact `
    "    unstripped_build_engine_sha256 = 'e3a430c1a5377467ad6482adcc88646f70cd8287910c7a29590ef27b31200eac'" `
    "    unstripped_build_engine_sha256 = '$buildEngineSha256'" `
    'unstripped build engine hash'
Replace-Exact "    use_external_holepunch = 'OFF'" `
    "    use_external_holepunch = 'ON'" 'external holepunch registration'
Replace-Exact "    video_sink = 'webkitvideosink-cpu-texturemapper'" `
    "    video_sink = 'openmax-screen-eglimage-texturemapper-direct-mp4'" `
    'active video sink'
Replace-Exact "    decoder = 'gstreamer-libav-ffmpeg-4.3.9'" `
    "    decoder = 'openmaxal-h264-direct-plus-gstreamer-fallback'" `
    'active decoder'
Replace-Exact '    media_video_frame_ms = 25' `
    '    media_video_frame_ms = 16' 'provenance frame interval'
Replace-Exact `
    "    'E21_B218_MEDIA_LIFETIME_R1_BAR_BUILD_OK ' +" `
    "    'E23_B226_OPENMAX_READY_R3_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$baseBuildId = 217',
    '$buildId = 226',
    'wpe2444-e23-openmax-ready-bar-v3',
    'E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23',
    'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23',
    'BB10_WPE2444_QNX_OPENMAX_ROUTING_E23_R2',
    'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3',
    'BB10_QNX_OPENMAX_E23_R3 stage=play status=begin',
    'media-video-frame-ms=16',
    'BB10_E23_YOUTUBE_POLICY mode=',
    $artifactVolume,
    $engineSha256,
    $patchSha256,
    $policySha256,
    $integrationSha256,
    'E23_B226_OPENMAX_READY_R3_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B226 generated package marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E23_B226_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot -E23Root $E23Root
    if ($LASTEXITCODE -ne 0) {
        throw "B226 $flavor final package failed"
    }
}
