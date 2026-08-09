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
    'tools\windows\Build-WPE2444B232OpenMaxNoFlushWinnerBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b232-openmax-no-flush-winner-r8.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e24-package-b233-openmax-heartbeat-r9.generated.ps1'
$expectedParentGeneratedSha256 =
    '1b076817166618428f2005066e0a43797f509e4616fed3599c166016ec2815a8'
$settingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$artifactVolume =
    'bb10browser-2444-artifacts-e24-openmax-heartbeat-r9'
$parentEngineSha256 =
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd'
$engineSha256 =
    '3fc1b2cfcbbdb410c3f68f8644ecf9b4b490e7791067bb7689460f0f095f1844'
$buildEngineSha256 =
    '6b5e9200671dbf04e7df75f62ec6d42fd47fb6f99dec4587caef6c1937b6cefc'
$patchSha256 =
    '103166d3800ed5949990913ddd17bae21a35e4f1be9210f64828f694108389e9'
$parentCppSha256 =
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175'
$cppSha256 =
    '0894ea7dd26ffd08b17cc1f72bf3b880184c9aa753553c98dc0572f6d29455de'
$parentHeaderSha256 =
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31'
$headerSha256 =
    '30dc3f6b90812b2d502398f363ee216903c49eca1d782ce270864a4093b5ec49'
$parentProxySha256 =
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578'
$proxySha256 =
    'a4fbd495d3919df72f6d3a40e7432fcb02219612fbf595771c616239a4aa383b'
$parentProxyHeaderSha256 =
    'b4a9632ef1991428f353481d0244be9a17a589fb56fadc0681ff844077adb377'
$proxyHeaderSha256 =
    '50f0b7a0871ecd8884067f5bae732ad4f17ffb25bfc99884bf84965620e45ecb'
$manifestSha256 =
    '20676fe320db736d7ade80aec7daf8762682ff581f049c7d15ae3974ebc8f08d'
$completeSha256 =
    '822ab32b8120e792f34714eed9776820eb1210a0357a021a6bca1e3a3e23f4c9'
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
        throw "B233 generator anchor missing label=$Label count=$count minimum=$MinimumCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B232 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B232 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B232 generated package parent hash'
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Required '$buildId = 232' '$buildId = 233' 'build ID'
Replace-Required "`$revision = 'R8'" "`$revision = 'R9'" 'revision'
Replace-Required `
    'BB10Browser44-WPE2444-B232-E23OpenMaxNoFlushWinnerR8-' `
    'BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-' `
    'output BAR'
Replace-Required 'bb10browser44-e23-b232-' `
    'bb10browser44-e24-b233-' 'container name'
Replace-Required `
    'bb10browser-2444-artifacts-e23-openmax-compositor-priority-r8' `
    $artifactVolume 'artifact volume'

# Promote candidate hashes first, then reuse their R8 values as the immutable
# parent fingerprints recorded by the R9 artifact.
Replace-Required `
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd' `
    $engineSha256 'candidate engine hash'
Replace-Required `
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0' `
    $parentEngineSha256 'parent engine hash'
Replace-Required `
    'e5366767a78ab5d646155fa5d7d36cd79fcdc8b0ad81887309aa8cf78e07dce9' `
    $buildEngineSha256 'build engine hash'
Replace-Required `
    'eab81556dcd46ae89aeb57589bff9ad343fc4087a63c187f919b3469c9db7c74' `
    $patchSha256 'patch hash'
Replace-Required `
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175' `
    $cppSha256 'candidate C++ hash'
Replace-Required `
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec' `
    $parentCppSha256 'parent C++ hash'
Replace-Required `
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31' `
    $headerSha256 'candidate header hash'
Replace-Required `
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8' `
    $parentHeaderSha256 'parent header hash'
Replace-Required `
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578' `
    $proxySha256 'candidate proxy C++ hash'
Replace-Required `
    'a372062e0530c27616cb646bf0d6d325a388c9dd822f562a654e788f4c858b10' `
    $parentProxySha256 'parent proxy C++ hash'
Replace-Required `
    '6e08dd53fdcbc31c02d67059ef47e9510123f2b672dd8a9efa373b1ccbc8572b' `
    $manifestSha256 'manifest hash'
Replace-Required `
    'aa3a009f74d1231c9947117738f36ff39ae60e4d4d533a8037a8de3fa8a2db23' `
    $completeSha256 'completion hash'

Replace-Required 'E23_OPENMAX_COMPOSITOR_PRIORITY_R8' `
    'E24_OPENMAX_HEARTBEAT_R9' 'artifact evidence filenames'
Replace-Required `
    'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8' `
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9' `
    'engine marker'
Replace-Required `
    'schema=wpe2444-e23-openmax-compositor-priority-engine-v8' `
    'schema=wpe2444-e24-openmax-heartbeat-engine-v9' `
    'engine manifest schema'
Replace-Required 'stage=e23-openmax-compositor-priority-r8' `
    'stage=e24-openmax-heartbeat-r9' 'engine stage'
Replace-Required 'parent=e23-openmax-pts-clock-r7' `
    'parent=e23-openmax-compositor-priority-r8' 'engine parent'
Replace-Required 'wpe2444-e23-openmax-compositor-priority-bar-v8' `
    'wpe2444-e24-openmax-heartbeat-bar-v9' 'provenance schema'
Replace-Required 'standard-html-video-compositor-priority-runtime-v8' `
    'standard-html-video-heartbeat-runtime-v9' 'PACKAGE_INPUTS backend'
Replace-Required 'standard-html-video-openmax-compositor-priority-runtime-v8' `
    'standard-html-video-openmax-heartbeat-runtime-v9' 'provenance backend'
Replace-Required 'b232-e3-pgo-use-openmax-compositor-priority-r8' `
    'b233-e3-pgo-use-openmax-heartbeat-r9' 'package profile'

Replace-Required `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '232'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '233'" `
    'PACKAGE_INPUTS build ID'

$packageProxyAnchor =
    "    [pscustomobject]@{ key = 'e23_proxy_sha256'; value = '$proxySha256' },"
$packageProxyReplacement = @"
    [pscustomobject]@{ key = 'e23_proxy_sha256'; value = '$proxySha256' },
    [pscustomobject]@{ key = 'e24_parent_proxy_header_sha256'; value = '$parentProxyHeaderSha256' },
    [pscustomobject]@{ key = 'e24_proxy_header_sha256'; value = '$proxyHeaderSha256' },
"@
Replace-Required $packageProxyAnchor $packageProxyReplacement.TrimEnd() `
    'PACKAGE_INPUTS proxy header hashes'

$provenanceProxyAnchor = "    e23_proxy_sha256 = '$proxySha256'"
$provenanceProxyReplacement = @"
    e23_proxy_sha256 = '$proxySha256'
    e24_parent_proxy_header_sha256 = '$parentProxyHeaderSha256'
    e24_proxy_header_sha256 = '$proxyHeaderSha256'
"@
Replace-Required $provenanceProxyAnchor `
    $provenanceProxyReplacement.TrimEnd() 'provenance proxy header hashes'

Replace-Required `
    'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' `
    'scheduler_contract=pending-single-post-latest-frame-delayed-heartbeat' `
    'scheduler contract'

$packagePriorityAnchor =
    "    [pscustomobject]@{ key = 'e23_priority_scope'; value = 'platform-layer-update' },"
$packagePriorityReplacement = @'
    [pscustomobject]@{ key = 'e23_priority_scope'; value = 'platform-layer-update' },
    [pscustomobject]@{ key = 'e24_main_poll_timer_priority'; value = '-10' },
    [pscustomobject]@{ key = 'e24_heartbeat_interval'; value = 'poll-ms' },
    [pscustomobject]@{ key = 'b233_preheartbeat_720x720_30_uploaded_baseline'; value = '92' },
    [pscustomobject]@{ key = 'b233_preheartbeat_720x720_60_uploaded_baseline'; value = '85' },
'@
Replace-Required $packagePriorityAnchor `
    $packagePriorityReplacement.TrimEnd() 'PACKAGE_INPUTS heartbeat contract'

$provenancePriorityAnchor =
    "    e23_priority_scope = 'platform-layer-update'"
$provenancePriorityReplacement = @'
    e23_priority_scope = 'platform-layer-update'
    e24_main_poll_timer_priority = -10
    e24_heartbeat_interval = 'poll-ms'
    b233_preheartbeat_720x720_30_uploaded_baseline = 92
    b233_preheartbeat_720x720_60_uploaded_baseline = 85
'@
Replace-Required $provenancePriorityAnchor `
    $provenancePriorityReplacement.TrimEnd() 'provenance heartbeat contract'

$manifestProxyAnchor = @"
grep -Fxq proxy_sha256=$proxySha256 "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
"@
$manifestProxyReplacement = @"
grep -Fxq proxy_sha256=$proxySha256 "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
grep -Fxq parent_proxy_header_sha256=$parentProxyHeaderSha256 "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
grep -Fxq proxy_header_sha256=$proxyHeaderSha256 "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
"@
Replace-Required $manifestProxyAnchor.TrimEnd() `
    $manifestProxyReplacement.TrimEnd() 'manifest proxy header contract'

$manifestPriorityAnchor = @"
grep -Fxq priority_scope=platform-layer-update "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
"@
$manifestPriorityReplacement = @"
grep -Fxq priority_scope=platform-layer-update "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
grep -Fxq main_poll_timer_priority=-10 "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
grep -Fxq heartbeat_interval=poll-ms "`$root/E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt"
"@
Replace-Required $manifestPriorityAnchor.TrimEnd() `
    $manifestPriorityReplacement.TrimEnd() 'manifest heartbeat rows'

$oldMetrics =
    'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,' +
    'callback_us,queue_wait_us,queue_wait_max_us,queue_wait_samples,' +
    'queue_gets,queue_null,queue_us,position_calls,position_us,' +
    'duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos'
$newMetrics =
    'decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,' +
    'callback_us,queue_wait_us,queue_wait_max_us,queue_wait_samples,' +
    'heartbeat_ms,heartbeat_posts,empty_callbacks,queue_gets,queue_null,' +
    'queue_us,position_calls,position_us,duration_calls,duration_us,' +
    'first_frame_us,polls,no_frame_reports,eos'
Replace-Required $oldMetrics $newMetrics 'R9 metrics'

$binaryMetricsAnchor = @'
grep -aFq 'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$binaryMetricsReplacement = @'
grep -aFq 'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Required $binaryMetricsAnchor.TrimEnd() `
    $binaryMetricsReplacement.TrimEnd() 'binary heartbeat metrics'

Replace-Required 'b232_' 'b233_' 'B233 package keys'
Replace-Required 'B232' 'B233' 'B233 labels'
Replace-Required 'E23_B233_OPENMAX_NOFLUSH_WINNER_R8_BAR_BUILD_OK' `
    'E24_B233_OPENMAX_HEARTBEAT_R9_BAR_BUILD_OK' 'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$buildId = 233',
    "`$revision = 'R9'",
    'BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-',
    'wpe2444-e24-openmax-heartbeat-bar-v9',
    'E24_OPENMAX_HEARTBEAT_R9_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9',
    'scheduler_contract=pending-single-post-latest-frame-delayed-heartbeat',
    'heartbeat_ms,heartbeat_posts,empty_callbacks',
    'e24_main_poll_timer_priority',
    'e24_heartbeat_interval',
    'b233_preheartbeat_720x720_30_uploaded_baseline',
    'media-openmax-frame-sync=none',
    $artifactVolume,
    $engineSha256,
    $proxyHeaderSha256,
    $settingsSha256,
    'E24_B233_OPENMAX_HEARTBEAT_R9_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B233 generated package marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    "E24_B233_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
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
    if (-not $?) { throw "B233 $flavor final package failed" }
}
