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
    'tools\windows\Build-WPE2444B233OpenMaxHeartbeatBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e24-package-b233-openmax-heartbeat-r9.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e25-package-b234-openmax-frame-kick-r10.generated.ps1'
$expectedParentGeneratedSha256 =
    'edea350740aa9f880fda7275788709bd094bde8c88e567e568973dd3888e49ff'
$settingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$artifactVolume =
    'bb10browser-2444-artifacts-e25-openmax-frame-kick-r10'
$parentEngineSha256 =
    '3fc1b2cfcbbdb410c3f68f8644ecf9b4b490e7791067bb7689460f0f095f1844'
$engineSha256 =
    '619bc0ed5f39154860cc0083522e7a39a681665196d6c99e2842eb9f08fd9a83'
$buildEngineSha256 =
    '9d7850a11721d547bbd10048500a48c9e0736512afc50b09b6fa963353cff7dc'
$patchSha256 =
    '76f2582cd04462e3d756476bb470153435d8f29cd691f32c29110e0e18a48251'
$parentCppSha256 =
    '0894ea7dd26ffd08b17cc1f72bf3b880184c9aa753553c98dc0572f6d29455de'
$cppSha256 =
    'dff507f2b2a40d203c4142c20c9b60df3004365e07648388a63a2ce8f6e7626c'
$headerSha256 =
    '30dc3f6b90812b2d502398f363ee216903c49eca1d782ce270864a4093b5ec49'
$proxySha256 =
    'a4fbd495d3919df72f6d3a40e7432fcb02219612fbf595771c616239a4aa383b'
$proxyHeaderSha256 =
    '50f0b7a0871ecd8884067f5bae732ad4f17ffb25bfc99884bf84965620e45ecb'
$manifestSha256 =
    'd0f1722d742266da80d9aea7dabbedaa4a4db76f91c0db421a674d608c37041a'
$completeSha256 =
    '800eb17c2d18aa6419bf3ff5c3cac4c20ec6f44daad570279a671ff3596c8909'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'
$expectedAppCommit = '1f6259deb85e39143d75af56dca2f94ccfad5e46'
$appBaseSettingsSha256 =
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label,
        [int]$MinimumCount = 1
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text,
        [Regex]::Escape($Old)).Count
    if ($count -lt $MinimumCount) {
        throw "B234 generator anchor missing label=$Label count=$count minimum=$MinimumCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B233 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B233 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B233 generated package parent hash'
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Required '$buildId = 233' '$buildId = 234' 'build ID'
Replace-Required "`$revision = 'R9'" "`$revision = 'R10'" 'revision'
Replace-Required `
    'BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-' `
    'BB10Browser44-WPE2444-B234-E25OpenMaxFrameKickR10-' `
    'output BAR'
Replace-Required 'bb10browser44-e24-b233-' `
    'bb10browser44-e25-b234-' 'container name'
Replace-Required `
    'bb10browser-2444-artifacts-e24-openmax-heartbeat-r9' `
    $artifactVolume 'artifact volume'

# Promote the R10 candidate first, then record the immutable R9 parent.
Replace-Required `
    '3fc1b2cfcbbdb410c3f68f8644ecf9b4b490e7791067bb7689460f0f095f1844' `
    $engineSha256 'candidate engine hash'
Replace-Required `
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd' `
    $parentEngineSha256 'parent engine hash'
Replace-Required `
    '6b5e9200671dbf04e7df75f62ec6d42fd47fb6f99dec4587caef6c1937b6cefc' `
    $buildEngineSha256 'build engine hash'
Replace-Required `
    '103166d3800ed5949990913ddd17bae21a35e4f1be9210f64828f694108389e9' `
    $patchSha256 'patch hash'
Replace-Required `
    '0894ea7dd26ffd08b17cc1f72bf3b880184c9aa753553c98dc0572f6d29455de' `
    $cppSha256 'candidate C++ hash'
Replace-Required `
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175' `
    $parentCppSha256 'parent C++ hash'
Replace-Required `
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31' `
    $headerSha256 'parent header hash'
Replace-Required `
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578' `
    $proxySha256 'parent proxy C++ hash'
Replace-Required `
    'b4a9632ef1991428f353481d0244be9a17a589fb56fadc0681ff844077adb377' `
    $proxyHeaderSha256 'parent proxy header hash'
Replace-Required `
    '20676fe320db736d7ade80aec7daf8762682ff581f049c7d15ae3974ebc8f08d' `
    $manifestSha256 'manifest hash'
Replace-Required `
    '822ab32b8120e792f34714eed9776820eb1210a0357a021a6bca1e3a3e23f4c9' `
    $completeSha256 'completion hash'

Replace-Required 'E24_OPENMAX_HEARTBEAT_R9' `
    'E25_OPENMAX_FRAME_KICK_R10' 'artifact evidence filenames'
Replace-Required 'E23_OPENMAX_COMPOSITOR_PRIORITY_R8' `
    'E24_OPENMAX_HEARTBEAT_R9' 'parent evidence filenames'
Replace-Required `
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9' `
    'BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10' `
    'engine marker'
Replace-Required `
    'schema=wpe2444-e24-openmax-heartbeat-engine-v9' `
    'schema=wpe2444-e25-openmax-frame-kick-engine-v10' `
    'engine manifest schema'
Replace-Required 'stage=e24-openmax-heartbeat-r9' `
    'stage=e25-openmax-frame-kick-r10' 'engine stage'
Replace-Required 'parent=e23-openmax-compositor-priority-r8' `
    'parent=e24-openmax-heartbeat-r9' 'engine parent'
Replace-Required 'wpe2444-e24-openmax-heartbeat-bar-v9' `
    'wpe2444-e25-openmax-frame-kick-bar-v10' 'provenance schema'
Replace-Required 'standard-html-video-heartbeat-runtime-v9' `
    'standard-html-video-frame-kick-runtime-v10' 'PACKAGE_INPUTS backend'
Replace-Required 'standard-html-video-openmax-heartbeat-runtime-v9' `
    'standard-html-video-openmax-frame-kick-runtime-v10' `
    'provenance backend'
Replace-Required 'b233-e3-pgo-use-openmax-heartbeat-r9' `
    'b234-e3-pgo-use-openmax-frame-kick-r10' 'package profile'
Replace-Required `
    'scheduler_contract=pending-single-post-latest-frame-delayed-heartbeat' `
    'scheduler_contract=single-timer-frame-arrival-zero-restart-idle-heartbeat' `
    'scheduler contract'

Replace-Required `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '233'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '234'" `
    'PACKAGE_INPUTS build ID'

$packageHashAnchor =
    "    [pscustomobject]@{ key = 'e24_proxy_header_sha256'; value = '$proxyHeaderSha256' },"
$packageHashReplacement = @"
    [pscustomobject]@{ key = 'e24_proxy_header_sha256'; value = '$proxyHeaderSha256' },
    [pscustomobject]@{ key = 'e25_parent_cpp_sha256'; value = '$parentCppSha256' },
    [pscustomobject]@{ key = 'e25_cpp_sha256'; value = '$cppSha256' },
"@
Replace-Required $packageHashAnchor $packageHashReplacement.TrimEnd() `
    'PACKAGE_INPUTS E25 C++ hashes'

$provenanceHashAnchor =
    "    e24_proxy_header_sha256 = '$proxyHeaderSha256'"
$provenanceHashReplacement = @"
    e24_proxy_header_sha256 = '$proxyHeaderSha256'
    e25_parent_cpp_sha256 = '$parentCppSha256'
    e25_cpp_sha256 = '$cppSha256'
"@
Replace-Required $provenanceHashAnchor $provenanceHashReplacement.TrimEnd() `
    'provenance E25 C++ hashes'

$packageHeartbeatAnchor =
    "    [pscustomobject]@{ key = 'e24_heartbeat_interval'; value = 'poll-ms' },"
$packageHeartbeatReplacement = @'
    [pscustomobject]@{ key = 'e24_heartbeat_interval'; value = 'poll-ms' },
    [pscustomobject]@{ key = 'e25_frame_arrival_kick'; value = 'zero-restart-single-timer' },
    [pscustomobject]@{ key = 'b234_preframekick_720x720_30_uploaded_baseline'; value = '124' },
    [pscustomobject]@{ key = 'b234_preframekick_720x720_60_uploaded_baseline'; value = '136' },
'@
Replace-Required $packageHeartbeatAnchor `
    $packageHeartbeatReplacement.TrimEnd() 'PACKAGE_INPUTS frame kick contract'

$provenanceHeartbeatAnchor =
    "    e24_heartbeat_interval = 'poll-ms'"
$provenanceHeartbeatReplacement = @'
    e24_heartbeat_interval = 'poll-ms'
    e25_frame_arrival_kick = 'zero-restart-single-timer'
    b234_preframekick_720x720_30_uploaded_baseline = 124
    b234_preframekick_720x720_60_uploaded_baseline = 136
'@
Replace-Required $provenanceHeartbeatAnchor `
    $provenanceHeartbeatReplacement.TrimEnd() 'provenance frame kick contract'

$manifestHeartbeatAnchor = @"
grep -Fxq heartbeat_interval=poll-ms "`$root/E25_OPENMAX_FRAME_KICK_R10_ENGINE_MANIFEST.txt"
"@
$manifestHeartbeatReplacement = @"
grep -Fxq heartbeat_interval=poll-ms "`$root/E25_OPENMAX_FRAME_KICK_R10_ENGINE_MANIFEST.txt"
grep -Fxq frame_arrival_kick=zero-restart-single-timer "`$root/E25_OPENMAX_FRAME_KICK_R10_ENGINE_MANIFEST.txt"
"@
Replace-Required $manifestHeartbeatAnchor.TrimEnd() `
    $manifestHeartbeatReplacement.TrimEnd() 'manifest frame kick row'

$binaryHeartbeatAnchor = @'
grep -aFq 'heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$binaryHeartbeatReplacement = @'
grep -aFq 'heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_QNX_OPENMAX_E25_R10 stage=playback-summary' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Required $binaryHeartbeatAnchor.TrimEnd() `
    $binaryHeartbeatReplacement.TrimEnd() 'binary frame kick identity'

Replace-Required 'b233_' 'b234_' 'B234 package keys'
Replace-Required 'B233' 'B234' 'B234 labels'
Replace-Required 'E24_B234_OPENMAX_HEARTBEAT_R9_BAR_BUILD_OK' `
    'E25_B234_OPENMAX_FRAME_KICK_R10_BAR_BUILD_OK' 'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$buildId = 234',
    "`$revision = 'R10'",
    'BB10Browser44-WPE2444-B234-E25OpenMaxFrameKickR10-',
    'wpe2444-e25-openmax-frame-kick-bar-v10',
    'E25_OPENMAX_FRAME_KICK_R10_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10',
    'scheduler_contract=single-timer-frame-arrival-zero-restart-idle-heartbeat',
    'frame_arrival_kick=zero-restart-single-timer',
    'e25_frame_arrival_kick',
    'b234_preframekick_720x720_30_uploaded_baseline',
    'b234_preframekick_720x720_60_uploaded_baseline',
    'BB10_QNX_OPENMAX_E25_R10 stage=playback-summary',
    'media-openmax-frame-sync=none',
    $artifactVolume,
    $engineSha256,
    $cppSha256,
    $settingsSha256,
    'E25_B234_OPENMAX_FRAME_KICK_R10_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B234 generated package marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    "E25_B234_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
if ($GenerateOnly) { return }

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    $appBaseBarRel =
        "BB10Browser44-WPE2444-B230-E23R7AppBase-$flavor-Rooted.bar"
    $appBaseBar = Join-Path $E23Root $appBaseBarRel
    $appBaseProvenance = "$appBaseBar.provenance.json"
    if ((Test-Path -LiteralPath $appBaseBar) -xor
            (Test-Path -LiteralPath $appBaseProvenance)) {
        throw "Partial B230 app-base output exists: $flavor"
    }
    if (-not (Test-Path -LiteralPath $appBaseBar -PathType Leaf)) {
        $runtimeVolume =
            "bb10browser-2444-runtime-b230-e23-r7-app-base-$($flavor.ToLowerInvariant())"
        & (Join-Path $E23Root 'tools\windows\Build-WPE2444Bar.ps1') `
            -OutputBar $appBaseBarRel `
            -ArtifactVolume $appBaseArtifactVolume `
            -DepsVolume $appBaseDepsVolume `
            -RuntimeVolume $runtimeVolume `
            -BuildId 230 -BuildFlavor $flavor -RequireE3PgoUse `
            -PinnedAppCommit $expectedAppCommit -IntermediateE3AppBase
        if (-not $?) { throw "B230 $flavor app-base build failed" }
    }
    $appBaseBuildProvenance =
        Get-Content -Raw -LiteralPath $appBaseProvenance | ConvertFrom-Json
    if ("$($appBaseBuildProvenance.settings_sha256)" -cne
            $appBaseSettingsSha256) {
        throw "B230 $flavor app-base settings hash mismatch"
    }
    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot `
        -E23Root $E23Root -AppBaseRoot $E23Root `
        -AppBaseBarRel $appBaseBarRel
    if (-not $?) { throw "B234 $flavor final package failed" }
}
