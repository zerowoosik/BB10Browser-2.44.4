param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot `
    'e20-package-b217-h264-policy-r1.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e21-package-b218-media-lifetime-r1.generated.ps1'
$expectedTemplateSha256 =
    '09c2081fc411e035b5a4f8ef3845001f328b7fa4245360aafc5c874ec874e8ea'
$artifactVolume = 'bb10browser-2444-artifacts-e21-media-lifetime-r2'
$parentEngineSha256 =
    '0d94ce66b83e27dad31c6787559db2be6f87732da981c48f667b9ead7bbf4732'
$engineSha256 =
    '6b0e907465e5838e521ccd51a97e2640c6a5bcfd987b0c1c0b97567c026e5ccc'
$buildEngineSha256 =
    'e3a430c1a5377467ad6482adcc88646f70cd8287910c7a29590ef27b31200eac'
$sourceSha256 =
    'ed77e73d69fafaee060cafeab8f12531f1f61573db922b897dcc845e2c8908b0'
$patchSha256 =
    '4a8b030b33c2873d6c325c8740e05d6af0729ccff72be3a1cc08b7f53f2305b1'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B217 package template: $templatePath"
}
if ((Get-LowerSha256 $templatePath) -cne $expectedTemplateSha256) {
    throw 'Unexpected B217 package template hash'
}
$script:text = [IO.File]::ReadAllText($templatePath).Replace("`r`n", "`n")

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne 1) {
        throw "B218 generator anchor mismatch label=$Label count=$count"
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
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B218 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Exact '$buildId = 217' '$buildId = 218' 'build ID'
Replace-Exact "`$revision = 'R2'" "`$revision = 'R1'" 'revision'
Replace-Exact `
    "`$artifactVolume = 'bb10browser-2444-artifacts-e17-qnx-llint-safe-r1'" `
    "`$artifactVolume = '$artifactVolume'" 'artifact volume'
Replace-Exact `
    '"BB10Browser44-WPE2444-B217-E20H264PolicyR2-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B218-E21MediaLifetimeR1-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '$exportRoot = Join-Path $root ".e20-export-$safeOutput-$stamp"' `
    '$exportRoot = Join-Path $root ".e21-export-$safeOutput-$stamp"' `
    'export directory'
Replace-Exact `
    '"bb10browser44-e20-b217-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e21-b218-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-AllExact 'b217-e3-pgo-use-r4' 'b218-e3-pgo-use-r4' 3 `
    'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '217'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '218'" `
    'PACKAGE_INPUTS build ID'

$oldEngineContract = @'
test -s "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq schema=wpe2444-e17-qnx-llint-safe-engine-v1 "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=0d94ce66b83e27dad31c6787559db2be6f87732da981c48f667b9ead7bbf4732 "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq build_engine_sha256=d50ae4020f7ded7fd409c5cfae4ca6fbb71c2eb9251140df8f4aafb3380247c1 "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=bb7c06c6230d2fd6b08bedde134ef64db641849d45933aa1e684f7926b24dae0 "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=0508063103eb1d361a4ec6fb31234d9859a819ba997118640e6cc6552bb05fb7 "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq llint_slow_paths_sha256=44b14656336fd006dddb1c8634d16246870c9218d7d41383067bb9222fadc0fb "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq call_link_info_sha256=1d00a8599e65f353a0273f2b2d3453daa739f946326436dcc12752b996adc1a1 "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq qnx_arm_property_ics=compiled-out "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq qnx_arm_call_ics=virtual-only "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq baseline_jit=unchanged-on "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq pgo_stage=e3-use "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "$root/E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt"
test -s "$root/E17_QNX_LLINT_SAFE_COMPLETE.sha256"
test -s "$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "$root" && sha256sum -c E17_QNX_LLINT_SAFE_COMPLETE.sha256)
(cd "$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
'@
$newEngineContract = @"
test -s "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq schema=wpe2444-e21-gstreamer-compositor-lifetime-engine-v1 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq stage=e21-media-lifetime-r2 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq parent=e17-qnx-llint-safe-r1 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=$parentEngineSha256 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=$engineSha256 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq source_sha256=$sourceSha256 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=$patchSha256 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq weak_compositor_callbacks=2 "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq streaming_shutdown_guard=on "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq post_build_media_object_dirty=false "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq needed_delta=none "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq exported_symbol_delta=none "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "`$root/E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt"
test -s "`$root/E21_MEDIA_LIFETIME_COMPLETE.sha256"
test -s "`$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "`$root" && sha256sum -c E21_MEDIA_LIFETIME_COMPLETE.sha256)
(cd "`$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
"@
Replace-Exact $oldEngineContract $newEngineContract 'E21 engine manifest contract'

$oldEvidenceExport = @'
  E17_QNX_LLINT_SAFE_ENGINE_MANIFEST.txt \
  E17_QNX_LLINT_SAFE_COMPLETE.sha256 \
'@
$newEvidenceExport = @'
  E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt \
  E21_MEDIA_LIFETIME_COMPLETE.sha256 \
'@
Replace-Exact $oldEvidenceExport $newEvidenceExport 'engine evidence export'
Replace-Exact `
    "grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_FRAME_COALESCE_E11 latest-frame=coalesced-nonblocking-v1' \"`$out/binaries/libWPEWebKit-2.0.so.1\"" `
    @"
grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_FRAME_COALESCE_E11 latest-frame=coalesced-nonblocking-v1' "`$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21' "`$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'callback=dropped-shutdown' "`$out/binaries/libWPEWebKit-2.0.so.1"
"@ 'retained engine marker'

$oldPackageRow = @'
    [pscustomobject]@{ key = 'b217_vp9_runtime_role'; value = 'retained-for-auto-fallback-only' },
'@
$newPackageRow = @"
    [pscustomobject]@{ key = 'b217_vp9_runtime_role'; value = 'retained-for-auto-fallback-only' },
    [pscustomobject]@{ key = 'e21_media_lifetime'; value = 'weak-compositor-callbacks-plus-shutdown-guards-v1' },
    [pscustomobject]@{ key = 'e21_artifact_volume'; value = '$artifactVolume' },
    [pscustomobject]@{ key = 'e21_parent_engine_sha256'; value = '$parentEngineSha256' },
    [pscustomobject]@{ key = 'e21_install_engine_sha256'; value = '$engineSha256' },
    [pscustomobject]@{ key = 'e21_build_engine_sha256'; value = '$buildEngineSha256' },
    [pscustomobject]@{ key = 'e21_source_sha256'; value = '$sourceSha256' },
    [pscustomobject]@{ key = 'e21_patch_sha256'; value = '$patchSha256' },
    [pscustomobject]@{ key = 'e21_weak_compositor_callbacks'; value = '2' },
    [pscustomobject]@{ key = 'e21_streaming_shutdown_guard'; value = 'on' },
"@
Replace-Exact $oldPackageRow $newPackageRow 'E21 PACKAGE_INPUTS rows'

Replace-Exact `
    "    schema = 'wpe2444-e20-h264-policy-bar-v2'" `
    @"
    schema = 'wpe2444-e21-media-lifetime-bar-v1'
    media_lifetime = 'weak-compositor-callbacks-plus-shutdown-guards-v1'
    e21_parent_engine_sha256 = '$parentEngineSha256'
    e21_install_engine_sha256 = '$engineSha256'
    e21_build_engine_sha256 = '$buildEngineSha256'
    e21_source_sha256 = '$sourceSha256'
    e21_patch_sha256 = '$patchSha256'
    e21_weak_compositor_callbacks = 2
    e21_streaming_shutdown_guard = 'on'
"@ 'E21 provenance rows'
Replace-Exact `
    "    unstripped_install_engine_sha256 = '0d94ce66b83e27dad31c6787559db2be6f87732da981c48f667b9ead7bbf4732'" `
    "    unstripped_install_engine_sha256 = '$engineSha256'" `
    'unstripped install engine hash'
Replace-Exact `
    "    unstripped_build_engine_sha256 = 'd50ae4020f7ded7fd409c5cfae4ca6fbb71c2eb9251140df8f4aafb3380247c1'" `
    "    unstripped_build_engine_sha256 = '$buildEngineSha256'" `
    'unstripped build engine hash'
Replace-Exact `
    "    'E20_B217_H264_POLICY_R2_BAR_BUILD_OK ' +" `
    "    'E21_B218_MEDIA_LIFETIME_R1_BAR_BUILD_OK ' +" `
    'success marker'

foreach ($required in @(
    '$baseBuildId = 217',
    '$buildId = 218',
    'wpe2444-e21-media-lifetime-bar-v1',
    'E21_MEDIA_LIFETIME_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_GSTREAMER_COMPOSITOR_LIFETIME_E21',
    $artifactVolume,
    $engineSha256,
    $sourceSha256,
    $patchSha256,
    'E21_B218_MEDIA_LIFETIME_R1_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B218 generated package marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E21_B218_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot
    if ($LASTEXITCODE -ne 0) {
        throw "B218 $flavor final package failed"
    }
}
