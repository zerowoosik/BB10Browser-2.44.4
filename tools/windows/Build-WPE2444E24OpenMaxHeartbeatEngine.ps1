param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume,
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentGenerator = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444E23OpenMaxCompositorPriorityEngine.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-build-openmax-compositor-priority-r8.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e24-build-openmax-heartbeat-r9.generated.ps1'
$expectedParentGeneratedSha256 =
    'e6ad94c00ad97e1311df11a737c1d1a40771cde8bfb7f35d7513799aeb70dbf5'
$patchSha256 =
    '103166d3800ed5949990913ddd17bae21a35e4f1be9210f64828f694108389e9'
$cppSha256 =
    '0894ea7dd26ffd08b17cc1f72bf3b880184c9aa753553c98dc0572f6d29455de'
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
        throw "R9 engine generator anchor missing label=$Label count=$count minimum=$MinimumCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing E23 R8 parent generator: $parentGenerator"
}
& $parentGenerator -AppRoot $AppRoot -GenerateOnly
if (-not $?) { throw 'E23 R8 parent generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected E23 R8 generated parent hash'
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Required `
    'patch-wpe2444-qnx-openmax-compositor-priority-e23-r8.sh' `
    'patch-wpe2444-qnx-openmax-heartbeat-e24-r9.sh' `
    'patch path' 2
Replace-Required `
    'eab81556dcd46ae89aeb57589bff9ad343fc4087a63c187f919b3469c9db7c74' `
    $patchSha256 'patch hash'

# Promote each R8 candidate hash before assigning that same digest as the
# immutable R9 parent. This order prevents a replacement from touching both.
Replace-Required `
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175' `
    $cppSha256 'candidate C++ hash'
Replace-Required `
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec' `
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175' `
    'parent C++ hash'
Replace-Required `
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31' `
    $headerSha256 'candidate header hash'
Replace-Required `
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8' `
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31' `
    'parent header hash'
Replace-Required `
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578' `
    $proxySha256 'candidate proxy C++ hash'
Replace-Required `
    'a372062e0530c27616cb646bf0d6d325a388c9dd822f562a654e788f4c858b10' `
    $parentProxySha256 'parent proxy C++ hash'

Replace-Required `
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0' `
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd' `
    'parent engine hash'
Replace-Required `
    '8bb6e966979dc34bebc71fa4711c5272f306b71850ac17c04f9f6a8e2af24a1e' `
    '6e08dd53fdcbc31c02d67059ef47e9510123f2b672dd8a9efa373b1ccbc8572b' `
    'parent manifest hash'
Replace-Required `
    '65a36a21a814e5b246fc33ab71d299ae4611e1df62c9ba7ef66ff47e1651039e' `
    'aa3a009f74d1231c9947117738f36ff39ae60e4d4d533a8037a8de3fa8a2db23' `
    'parent complete hash'

# Promote exact identity strings before broader stage-name substitutions.
Replace-Required `
    'schema=wpe2444-e23-openmax-compositor-priority-engine-v8' `
    'schema=wpe2444-e24-openmax-heartbeat-engine-v9' `
    'engine schema'
Replace-Required `
    'schema=wpe2444-e23-openmax-compositor-priority-source-v8' `
    'schema=wpe2444-e24-openmax-heartbeat-source-v9' `
    'source schema'
Replace-Required `
    'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8' `
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9' `
    'candidate marker'
Replace-Required 'E23_OPENMAX_COMPOSITOR_PRIORITY_R8' `
    'E24_OPENMAX_HEARTBEAT_R9' 'manifest and completion filenames'
Replace-Required 'E23_OPENMAX_PTS_CLOCK_R7_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_ENGINE_MANIFEST.txt' `
    'parent engine manifest filename'
Replace-Required 'E23_OPENMAX_PTS_CLOCK_R7_COMPLETE.sha256' `
    'E23_OPENMAX_COMPOSITOR_PRIORITY_R8_COMPLETE.sha256' `
    'parent completion filename'

# Promote the current R8 stage before promoting the old R7 parent to R8.
Replace-Required 'openmax-compositor-priority-r8' `
    'openmax-heartbeat-r9' 'current lowercase stage'
Replace-Required 'e23-openmax-heartbeat-r9' `
    'e24-openmax-heartbeat-r9' 'current E24 artifact stage'
Replace-Required 'openmax-pts-clock-r7' `
    'openmax-compositor-priority-r8' 'parent lowercase stage'
Replace-Required 'e23-r8-build-plan.txt' `
    'e24-r9-build-plan.txt' 'build plan path'
Replace-Required 'e23-r8' 'e24-r9' 'current short stage'
Replace-Required 'E23 R8' 'E24 R9' 'human stage'
Replace-Required 'E23_R8' 'E24_R9' 'uppercase stage'

$proxyVariableAnchor = @"
`$parentProxySha256 =
    '$parentProxySha256'
`$proxySha256 =
    '$proxySha256'
"@
$proxyVariableReplacement = @"
`$parentProxySha256 =
    '$parentProxySha256'
`$proxySha256 =
    '$proxySha256'
`$parentProxyHeaderSha256 =
    '$parentProxyHeaderSha256'
`$proxyHeaderSha256 =
    '$proxyHeaderSha256'
"@
Replace-Required $proxyVariableAnchor.TrimEnd() `
    $proxyVariableReplacement.TrimEnd() 'proxy header hash variables'

Replace-Required `
    'proxy=/source/Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.cpp' `
    "proxy=/source/Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.cpp`nproxy_header=/source/Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.h" `
    'proxy header path' 2

$idempotentBlockAnchor = @'
if test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256' \
    && test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256' \
    && test "`$(sha256sum "`$proxy" | awk '{print `$1}')" = '$proxySha256'; then
  echo E24_R9_SOURCE_PATCH_ALREADY_APPLIED=1
else
  test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$parentCppSha256'
  test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$parentHeaderSha256'
  test "`$(sha256sum "`$proxy" | awk '{print `$1}')" = '$parentProxySha256'
  bash "`$patch" /source "`$cpp_template" "`$header_template"
fi
'@
$idempotentBlockReplacement = @'
bash "`$patch" /source "`$cpp_template" "`$header_template"
'@
Replace-Required $idempotentBlockAnchor.TrimEnd() `
    $idempotentBlockReplacement.TrimEnd() 'patch-owned idempotence'

$proxyResultAnchor = @'
proxy_sha=`$(sha256sum "`$proxy" | awk '{print `$1}')
test "`$proxy_sha" = '$proxySha256'
'@
$proxyResultReplacement = @'
proxy_sha=`$(sha256sum "`$proxy" | awk '{print `$1}')
proxy_header_sha=`$(sha256sum "`$proxy_header" | awk '{print `$1}')
test "`$proxy_sha" = '$proxySha256'
test "`$proxy_header_sha" = '$proxyHeaderSha256'
'@
Replace-Required $proxyResultAnchor.TrimEnd() `
    $proxyResultReplacement.TrimEnd() 'proxy header result hash' 2

$sourceHashAnchor = @'
  'parent_proxy_sha256=$parentProxySha256' \
  "proxy_sha256=`$proxy_sha" \
'@
$sourceHashReplacement = @'
  'parent_proxy_sha256=$parentProxySha256' \
  "proxy_sha256=`$proxy_sha" \
  'parent_proxy_header_sha256=$parentProxyHeaderSha256' \
  "proxy_header_sha256=`$proxy_header_sha" \
'@
Replace-Required $sourceHashAnchor.TrimEnd() `
    $sourceHashReplacement.TrimEnd() 'source proxy header hashes'

$manifestHashAnchor = @'
  echo parent_proxy_sha256=$parentProxySha256
  echo proxy_sha256=`$proxy_sha
'@
$manifestHashReplacement = @'
  echo parent_proxy_sha256=$parentProxySha256
  echo proxy_sha256=`$proxy_sha
  echo parent_proxy_header_sha256=$parentProxyHeaderSha256
  echo proxy_header_sha256=`$proxy_header_sha
'@
Replace-Required $manifestHashAnchor.TrimEnd() `
    $manifestHashReplacement.TrimEnd() 'manifest proxy header hashes'

Replace-Required `
    'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' `
    'scheduler_contract=pending-single-post-latest-frame-delayed-heartbeat' `
    'scheduler contract'
$sourcePriorityAnchor = @'
  'priority_scope=platform-layer-update' \
'@
$sourcePriorityReplacement = @'
  'priority_scope=platform-layer-update' \
  'main_poll_timer_priority=-10' \
  'heartbeat_interval=poll-ms' \
'@
Replace-Required $sourcePriorityAnchor.TrimEnd() `
    $sourcePriorityReplacement.TrimEnd() 'source heartbeat contract'

$manifestPriorityAnchor = @'
  echo priority_scope=platform-layer-update
'@
$manifestPriorityReplacement = @'
  echo priority_scope=platform-layer-update
  echo main_poll_timer_priority=-10
  echo heartbeat_interval=poll-ms
'@
Replace-Required $manifestPriorityAnchor.TrimEnd() `
    $manifestPriorityReplacement.TrimEnd() 'manifest heartbeat contract'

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

$identityAnchor = @'
grep -aFq 'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu' "`$engine"
'@
$identityReplacement = @'
grep -aFq 'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu' "`$engine"
grep -aFq 'heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu' "`$engine"
'@
Replace-Required $identityAnchor.TrimEnd() `
    $identityReplacement.TrimEnd() 'R9 identity metrics'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    'patch-wpe2444-qnx-openmax-heartbeat-e24-r9.sh',
    'bb10browser-2444-artifacts-e24-openmax-heartbeat-r9',
    'bb10browser-2444-artifacts-e23-openmax-compositor-priority-r8',
    'schema=wpe2444-e24-openmax-heartbeat-engine-v9',
    'schema=wpe2444-e24-openmax-heartbeat-source-v9',
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9',
    'scheduler_contract=pending-single-post-latest-frame-delayed-heartbeat',
    'heartbeat_interval=poll-ms',
    'proxy_header_sha256',
    'heartbeat_ms,heartbeat_posts,empty_callbacks'
)) {
    if (-not $script:text.Contains($required)) {
        throw "R9 generated engine marker missing: $required"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText($generatedPath, $script:text,
    [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    'E24_R9_ENGINE_GENERATED=1 ' +
    "path=$generatedPath sha256=$generatedSha256")

if ($GenerateOnly) { return }

$arguments = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy',
    'Bypass', '-File', $generatedPath, '-AppRoot', $AppRoot)
if ($Resume) { $arguments += '-Resume' }
& powershell.exe @arguments
if ($LASTEXITCODE -ne 0) { throw 'Generated E24 R9 engine build failed' }

Write-Output (
    'E24_R9_ENGINE_BUILD_COMPLETE=1 ' +
    'artifact_volume=bb10browser-2444-artifacts-e24-openmax-heartbeat-r9 ' +
    "generated_sha256=$generatedSha256")
