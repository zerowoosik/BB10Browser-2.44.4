param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume,
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentGenerator = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444E24OpenMaxHeartbeatEngine.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e24-build-openmax-heartbeat-r9.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e25-build-openmax-frame-kick-r10.generated.ps1'
$expectedParentGeneratedSha256 =
    'c65f92f5234759b98bf6df247d6cee9f80d332f0a4a03088afba5f6f61098723'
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
$parentEngineSha256 =
    '3fc1b2cfcbbdb410c3f68f8644ecf9b4b490e7791067bb7689460f0f095f1844'
$parentManifestSha256 =
    '20676fe320db736d7ade80aec7daf8762682ff581f049c7d15ae3974ebc8f08d'
$parentCompleteSha256 =
    '822ab32b8120e792f34714eed9776820eb1210a0357a021a6bca1e3a3e23f4c9'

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
        throw "R10 engine generator anchor missing label=$Label count=$count minimum=$MinimumCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing E24 R9 parent generator: $parentGenerator"
}
& $parentGenerator -AppRoot $AppRoot -GenerateOnly
if (-not $?) { throw 'E24 R9 parent generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected E24 R9 generated parent hash'
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

$applyTraceAnchor = @'
$applyPatch = @"
set -euo pipefail
'@
$applyTraceReplacement = @'
$applyPatch = @"
set -euxo pipefail
'@
Replace-Required $applyTraceAnchor.TrimEnd() `
    $applyTraceReplacement.TrimEnd() 'apply patch trace'

Replace-Required `
    'patch-wpe2444-qnx-openmax-heartbeat-e24-r9.sh' `
    'patch-wpe2444-qnx-openmax-frame-kick-e25-r10.sh' `
    'patch path' 2
Replace-Required `
    '103166d3800ed5949990913ddd17bae21a35e4f1be9210f64828f694108389e9' `
    $patchSha256 'patch hash'

$cppVariableAnchor = @"
`$cppTemplateSha256 =
    '$parentCppSha256'
"@
$cppVariableReplacement = @"
`$cppTemplateSha256 =
    '$parentCppSha256'
`$cppResultSha256 =
    '$cppSha256'
"@
Replace-Required $cppVariableAnchor.TrimEnd() `
    $cppVariableReplacement.TrimEnd() 'result C++ hash variable'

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
    'ef6817dcd478e4740562000002e887e62697788930043e1bba35d5a39012f7bd' `
    $parentEngineSha256 'parent engine hash'
Replace-Required `
    '6e08dd53fdcbc31c02d67059ef47e9510123f2b672dd8a9efa373b1ccbc8572b' `
    $parentManifestSha256 'parent manifest hash'
Replace-Required `
    'aa3a009f74d1231c9947117738f36ff39ae60e4d4d533a8037a8de3fa8a2db23' `
    $parentCompleteSha256 'parent completion hash'

# The input template remains the immutable R9 source. The patch result is a
# separate digest so rebuilding E24 remains reproducible.
$cppResultCheckAnchor = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
'@
$cppResultCheckReplacement = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppResultSha256'
'@
Replace-Required $cppResultCheckAnchor.TrimEnd() `
    $cppResultCheckReplacement.TrimEnd() `
    'patched and compile C++ result checks' 2
$sourceCppHashAnchor = @'
  'cpp_sha256=$cppTemplateSha256' \
'@
$sourceCppHashReplacement = @'
  'cpp_sha256=$cppResultSha256' \
'@
Replace-Required $sourceCppHashAnchor.TrimEnd() `
    $sourceCppHashReplacement.TrimEnd() 'source result C++ hash'
Replace-Required `
    'echo E24_R9_SOURCE_PATCH_OK=1 cpp_sha256=$cppTemplateSha256' `
    'echo E25_R10_SOURCE_PATCH_OK=1 cpp_sha256=$cppResultSha256' `
    'source result marker'
Replace-Required `
    '  echo cpp_sha256=$cppTemplateSha256' `
    '  echo cpp_sha256=$cppResultSha256' 'manifest result C++ hash'

Replace-Required `
    'schema=wpe2444-e24-openmax-heartbeat-engine-v9' `
    'schema=wpe2444-e25-openmax-frame-kick-engine-v10' `
    'engine schema'
Replace-Required `
    'schema=wpe2444-e24-openmax-heartbeat-source-v9' `
    'schema=wpe2444-e25-openmax-frame-kick-source-v10' `
    'source schema'
Replace-Required `
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9' `
    'BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10' `
    'candidate marker'
$proxyMarkerCountAnchor = @'
test "`$(grep -Fc '$r6Marker' "`$proxy")" = 1
'@
$proxyMarkerCountReplacement = @'
test "`$(grep -Fc '__E25_PARENT_PROXY_MARKER__' "`$proxy")" = 1
'@
Replace-Required $proxyMarkerCountAnchor.TrimEnd() `
    $proxyMarkerCountReplacement.TrimEnd() 'unchanged proxy marker count'
$proxyMarkerAnchor = @'
grep -Fq '$r6Marker' "`$proxy"
'@
$proxyMarkerReplacement = @'
grep -Fq '__E25_PARENT_PROXY_MARKER__' "`$proxy"
'@
Replace-Required $proxyMarkerAnchor.TrimEnd() `
    $proxyMarkerReplacement.TrimEnd() 'unchanged proxy marker'
Replace-Required 'E24_OPENMAX_HEARTBEAT_R9' `
    'E25_OPENMAX_FRAME_KICK_R10' 'candidate evidence filenames'
Replace-Required 'E23_OPENMAX_COMPOSITOR_PRIORITY_R8' `
    'E24_OPENMAX_HEARTBEAT_R9' 'parent evidence filenames'

# Promote the current stage first, then the immutable parent stage.
Replace-Required 'openmax-heartbeat-r9' `
    'openmax-frame-kick-r10' 'current lowercase stage'
Replace-Required 'openmax-compositor-priority-r8' `
    'openmax-heartbeat-r9' 'parent lowercase stage'
Replace-Required 'e24-openmax-frame-kick-r10' `
    'e25-openmax-frame-kick-r10' 'current E25 artifact stage'
Replace-Required 'e23-openmax-heartbeat-r9' `
    'e24-openmax-heartbeat-r9' 'parent E24 artifact stage'
Replace-Required 'e24-r9' 'e25-r10' 'current short stage'
Replace-Required 'E24_R9' 'E25_R10' 'current uppercase stage'
Replace-Required 'E24 R9' 'E25 R10' 'current human stage'
Replace-Required '__E25_PARENT_PROXY_MARKER__' `
    'BB10_WPE2444_QNX_OPENMAX_HEARTBEAT_E24_R9' `
    'restore parent proxy marker' 2

$proxyPlanAnchor = @'
grep -Fq 'TextureMapperPlatformLayerProxyGL.cpp' "`$artifact_root/e25-r10-build-plan.txt"
'@
$proxyPlanReplacement = @'
echo E25_R10_PROXY_UNCHANGED=1
'@
Replace-Required $proxyPlanAnchor.TrimEnd() `
    $proxyPlanReplacement.TrimEnd() 'unchanged proxy build plan'

Replace-Required `
    'scheduler_contract=pending-single-post-latest-frame-delayed-heartbeat' `
    'scheduler_contract=single-timer-frame-arrival-zero-restart-idle-heartbeat' `
    'scheduler contract'
$sourceKickAnchor = @'
  'heartbeat_interval=poll-ms' \
'@
$sourceKickReplacement = @'
  'heartbeat_interval=poll-ms' \
  'frame_arrival_kick=zero-restart-single-timer' \
'@
Replace-Required $sourceKickAnchor.TrimEnd() `
    $sourceKickReplacement.TrimEnd() 'source frame kick contract'
$manifestKickAnchor = @'
  echo heartbeat_interval=poll-ms
'@
$manifestKickReplacement = @'
  echo heartbeat_interval=poll-ms
  echo frame_arrival_kick=zero-restart-single-timer
'@
Replace-Required $manifestKickAnchor.TrimEnd() `
    $manifestKickReplacement.TrimEnd() 'manifest frame kick contract'

$identityAnchor = @'
grep -aFq 'heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu' "`$engine"
'@
$identityReplacement = @'
grep -aFq 'heartbeat_ms=%u heartbeat_posts=%llu empty_callbacks=%llu' "`$engine"
grep -aFq 'BB10_QNX_OPENMAX_E25_R10 stage=playback-summary' "`$engine"
'@
Replace-Required $identityAnchor.TrimEnd() `
    $identityReplacement.TrimEnd() 'R10 summary identity'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$cppResultSha256',
    $cppSha256,
    'patch-wpe2444-qnx-openmax-frame-kick-e25-r10.sh',
    'bb10browser-2444-artifacts-e25-openmax-frame-kick-r10',
    'bb10browser-2444-artifacts-e24-openmax-heartbeat-r9',
    'schema=wpe2444-e25-openmax-frame-kick-engine-v10',
    'schema=wpe2444-e25-openmax-frame-kick-source-v10',
    'BB10_WPE2444_QNX_OPENMAX_FRAME_KICK_E25_R10',
    'single-timer-frame-arrival-zero-restart-idle-heartbeat',
    'frame_arrival_kick=zero-restart-single-timer',
    'BB10_QNX_OPENMAX_E25_R10 stage=playback-summary'
)) {
    if (-not $script:text.Contains($required)) {
        throw "R10 generated engine marker missing: $required"
    }
}

[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText($generatedPath, $script:text,
    [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    'E25_R10_ENGINE_GENERATED=1 ' +
    "path=$generatedPath sha256=$generatedSha256")

if ($GenerateOnly) { return }
$arguments = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy',
    'Bypass', '-File', $generatedPath, '-AppRoot', $AppRoot)
if ($Resume) { $arguments += '-Resume' }
& powershell.exe @arguments
if ($LASTEXITCODE -ne 0) { throw 'Generated E25 R10 engine build failed' }

Write-Output (
    'E25_R10_ENGINE_BUILD_COMPLETE=1 ' +
    'artifact_volume=bb10browser-2444-artifacts-e25-openmax-frame-kick-r10 ' +
    "generated_sha256=$generatedSha256")
