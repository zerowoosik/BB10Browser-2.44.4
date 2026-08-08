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
    'tools\windows\Build-WPE2444B226OpenMaxReadyBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b226-openmax-ready-r3.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b227-openmax-untyped-r4.generated.ps1'
$expectedParentGeneratedSha256 =
    'bcc4c70627ea352e26fa9294a7efc21fee3e56e5004b35ed3b21159092904645'
$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-untyped-r4'
$parentEngineSha256 =
    '288be6d81a44ddae50678d01f84506c61de30bb4440c78e2e31e859141d44e96'
$engineSha256 =
    'c6f5e1365a319778a6967a5bc5e3d7b2a74573a4fd57be5c775b3c43946987fb'
$buildEngineSha256 =
    'e5ada2843abfa03c00f31905f39478a5238d8da8c46d750835657d254ffde1a5'
$patchSha256 =
    'af563814ae47264d1e640efdc03cab699a891960b37a243befdf7271299781b4'
$parentMediaPlayerSha256 =
    'e6aab00153b4bb9a871247a2eb2e79f41b1529b6fdb49b01a45f7f6f115a4a83'
$mediaPlayerSha256 =
    'e3eb1b619f1cbe39644f4e721eae87ac313a0c94973dff383a1b158f9206c462'
$manifestSha256 =
    '8ecfb30f9117be3ef5f978293daedd8f9e19a438c95974bb58b5202e10ba2557'
$completeSha256 =
    '1977f4b29fee22646bed3f9a93283489d8f66d65abc8fc2ff722ea6b3f2761b6'
$policySha256 =
    '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297'
$integrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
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
        throw "B227 generator anchor mismatch label=$Label count=$count"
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
        throw "B227 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B226 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B226 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B226 generated package template hash'
}
$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact '$buildId = 226' '$buildId = 227' 'build ID'
Replace-Exact "`$revision = 'R3'" "`$revision = 'R4'" 'revision'
Replace-Exact "`$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-ready-r3'" `
    "`$artifactVolume = '$artifactVolume'" 'artifact volume'
Replace-Exact `
    '"BB10Browser44-WPE2444-B226-E23OpenMaxReadyR3-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B227-E23OpenMaxUntypedR4-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '"bb10browser44-e23-b226-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b227-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-AllExact 'b226-e3-pgo-use-openmax-ready-r3' `
    'b227-e3-pgo-use-openmax-untyped-r4' 3 'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '226'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '227'" `
    'PACKAGE_INPUTS build ID'

$engineContractPattern =
    '(?ms)^test -s "\$root/E23_OPENMAX_READY_R3_ENGINE_MANIFEST\.txt"\n' +
    '.*?^\(cd "\$parent_root" && sha256sum -c ' +
    'E10_GSTREAMER_DOM_COMPLETE\.sha256\)$'
$engineContractRegex = [Regex]::new($engineContractPattern)
if ($engineContractRegex.Matches($script:text).Count -ne 1) {
    throw 'B227 generator anchor mismatch label=R4 engine contract'
}
$newEngineContract = @"
test -s "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
test "`$(sha256sum "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt" | awk '{print `$1}')" = '$manifestSha256'
grep -Fxq schema=wpe2444-e23-openmax-untyped-engine-v4 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq stage=e23-openmax-untyped-r4 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq parent=e23-openmax-ready-r3 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=$parentEngineSha256 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=$engineSha256 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq build_engine_sha256=$buildEngineSha256 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=$patchSha256 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq parent_media_player_sha256=$parentMediaPlayerSha256 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq media_player_sha256=$mediaPlayerSha256 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq decoder=openmaxal-h264 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq audio=openmaxal-aac-output-mix "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq render=screen-nv12-eglimage-external-oes-texturemapper "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq clock=openmax-position-pts-microseconds "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq target_max_dimensions=720x720 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq target_fps=60 "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq external_screen_overlay=off "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq javascript_playback_bridge=off "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq standard_html_video=on "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq typed_mp4=openmax "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq type_less_mp4=openmax-url-aware "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq empty_element_selection=deferred "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq non_mp4_fallback=gstreamer "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq media_source=on "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq web_audio=on "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq pgo_stage=e3-use "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "`$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt"
test -s "`$root/E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256"
test "`$(sha256sum "`$root/E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256" | awk '{print `$1}')" = '$completeSha256'
test -s "`$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "`$root" && sha256sum -c E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256)
(cd "`$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
"@
$script:text = $engineContractRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newEngineContract
    }, 1)
Replace-AllExact 'E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt' 1 `
    'engine manifest evidence copy'
Replace-AllExact 'E23_OPENMAX_READY_R3_COMPLETE.sha256' `
    'E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256' 1 `
    'engine completion evidence copy'

$markerAnchor = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$markerContract = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $markerAnchor $markerContract 'R4 binary marker'

$packageRowsPattern =
    "(?ms)^    \[pscustomobject\]@\{ key = 'e23_openmax_texturemapper';.*?" +
    "^    \[pscustomobject\]@\{ key = 'b226_packaging_tool_commit';.*?\},$"
$packageRowsRegex = [Regex]::new($packageRowsPattern)
if ($packageRowsRegex.Matches($script:text).Count -ne 1) {
    throw 'B227 generator anchor mismatch label=PACKAGE_INPUTS E23 rows'
}
$newPackageRows = @"
    [pscustomobject]@{ key = 'e23_openmax_texturemapper'; value = 'standard-html-video-url-aware-mp4-v4' },
    [pscustomobject]@{ key = 'e23_typed_mp4'; value = 'openmax' },
    [pscustomobject]@{ key = 'e23_type_less_mp4'; value = 'openmax-url-aware' },
    [pscustomobject]@{ key = 'e23_empty_element_selection'; value = 'deferred' },
    [pscustomobject]@{ key = 'e23_non_mp4_fallback'; value = 'gstreamer' },
    [pscustomobject]@{ key = 'e23_r3_ready_contract'; value = 'inherited' },
    [pscustomobject]@{ key = 'e23_artifact_volume'; value = '$artifactVolume' },
    [pscustomobject]@{ key = 'e23_parent_engine_sha256'; value = '$parentEngineSha256' },
    [pscustomobject]@{ key = 'e23_install_engine_sha256'; value = '$engineSha256' },
    [pscustomobject]@{ key = 'e23_build_engine_sha256'; value = '$buildEngineSha256' },
    [pscustomobject]@{ key = 'e23_patch_sha256'; value = '$patchSha256' },
    [pscustomobject]@{ key = 'e23_parent_media_player_sha256'; value = '$parentMediaPlayerSha256' },
    [pscustomobject]@{ key = 'e23_media_player_sha256'; value = '$mediaPlayerSha256' },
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
    [pscustomobject]@{ key = 'b227_media_frame_ms'; value = '16' },
    [pscustomobject]@{ key = 'b227_youtube_policy'; value = 'progressive-h264-aac-with-mse-query-control' },
    [pscustomobject]@{ key = 'b227_youtube_policy_sha256'; value = '$policySha256' },
    [pscustomobject]@{ key = 'b227_browser_integration_sha256'; value = '$integrationSha256' },
    [pscustomobject]@{ key = 'b227_packaging_tool_commit'; value = `$expectedToolCommit },
"@
$script:text = $packageRowsRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newPackageRows.TrimEnd()
    }, 1)

$provenancePattern =
    "(?ms)^    schema = 'wpe2444-e23-openmax-ready-bar-v3'\n" +
    ".*?^    packaging_tool_commit = \$expectedToolCommit$"
$provenanceRegex = [Regex]::new($provenancePattern)
if ($provenanceRegex.Matches($script:text).Count -ne 1) {
    throw 'B227 generator anchor mismatch label=R4 provenance rows'
}
$newProvenance = @"
    schema = 'wpe2444-e23-openmax-untyped-bar-v4'
    media_backend = 'standard-html-video-url-aware-openmax-texturemapper-v4'
    e23_parent_engine_sha256 = '$parentEngineSha256'
    e23_install_engine_sha256 = '$engineSha256'
    e23_build_engine_sha256 = '$buildEngineSha256'
    e23_patch_sha256 = '$patchSha256'
    e23_parent_media_player_sha256 = '$parentMediaPlayerSha256'
    e23_media_player_sha256 = '$mediaPlayerSha256'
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
    e23_standard_repaint_notification = 'on'
    e23_standard_frame_metrics = 'decoded-plus-dropped'
    e23_standard_fullscreen = 'on'
    e23_metadata_dimensions = 'first-decoded-frame'
    e23_typed_mp4 = 'openmax'
    e23_type_less_mp4 = 'openmax-url-aware'
    e23_empty_element_selection = 'deferred'
    e23_non_mp4_fallback = 'gstreamer'
    e23_r3_ready_contract = 'inherited'
    youtube_policy = 'progressive-h264-aac-with-mse-query-control'
    youtube_policy_sha256 = '$policySha256'
    browser_integration_sha256 = '$integrationSha256'
    packaging_tool_commit = `$expectedToolCommit
"@
$script:text = $provenanceRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newProvenance.TrimEnd()
    }, 1)

Replace-Exact `
    "    unstripped_install_engine_sha256 = '288be6d81a44ddae50678d01f84506c61de30bb4440c78e2e31e859141d44e96'" `
    "    unstripped_install_engine_sha256 = '$engineSha256'" `
    'unstripped install engine hash'
Replace-Exact `
    "    unstripped_build_engine_sha256 = '2a2d74a039de42e65823d7809ec5ee2e7db9d30bdda6b43e86afceaa0cdde0fb'" `
    "    unstripped_build_engine_sha256 = '$buildEngineSha256'" `
    'unstripped build engine hash'
Replace-Exact `
    "    'E23_B226_OPENMAX_READY_R3_BAR_BUILD_OK ' +" `
    "    'E23_B227_OPENMAX_UNTYPED_R4_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$baseBuildId = 217',
    '$buildId = 227',
    'wpe2444-e23-openmax-untyped-bar-v4',
    'E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3',
    'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4',
    'type_less_mp4=openmax-url-aware',
    'empty_element_selection=deferred',
    'non_mp4_fallback=gstreamer',
    'media-video-frame-ms=16',
    $artifactVolume,
    $engineSha256,
    $patchSha256,
    $mediaPlayerSha256,
    'E23_B227_OPENMAX_UNTYPED_R4_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B227 generated package marker missing: $required"
    }
}
foreach ($forbidden in @(
    '$buildId = 226',
    'wpe2444-e23-openmax-ready-bar-v3',
    'E23_OPENMAX_READY_R3_ENGINE_MANIFEST.txt',
    'b226-e3-pgo-use-openmax-ready-r3'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B227 generated package retained forbidden parent token: $forbidden"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E23_B227_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot -E23Root $E23Root
    if (-not $?) { throw "B227 $flavor final package failed" }
}
