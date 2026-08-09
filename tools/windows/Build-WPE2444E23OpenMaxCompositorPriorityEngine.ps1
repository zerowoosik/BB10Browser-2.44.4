param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume,
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentGenerator = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444E23OpenMaxPTSClockEngine.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-build-openmax-pts-clock-r7.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-build-openmax-compositor-priority-r8.generated.ps1'
$expectedParentGeneratedSha256 =
    'dd368ffca581ef006bd6087c21116bfe2e83d8f59e83c50e5f64185cfc536569'
$patchSha256 =
    'eab81556dcd46ae89aeb57589bff9ad343fc4087a63c187f919b3469c9db7c74'
$cppSha256 =
    'e120e3a43c2773358c95b26277f102fb46d57cda3013f45d94d467c9c5e50175'
$headerSha256 =
    'b3701cfe2eed6cd2f050dbf3bc02499eb6275fe10021732242504920213afe31'
$parentProxySha256 =
    'a372062e0530c27616cb646bf0d6d325a388c9dd822f562a654e788f4c858b10'
$proxySha256 =
    'f464ad35d7f7f72992217fcb2b429f3b702722f55637bcd560cf9afef9c75578'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label,
        [int]$ExpectedCount = 1
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text,
        [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "R8 engine generator anchor mismatch label=$Label count=$count expected=$ExpectedCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing E23 R7 parent generator: $parentGenerator"
}
& $parentGenerator -AppRoot $AppRoot -GenerateOnly
if (-not $?) { throw 'E23 R7 parent generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected E23 R7 generated parent hash'
}

$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact `
    'patch-wpe2444-qnx-openmax-pts-clock-e23-r7.sh' `
    'patch-wpe2444-qnx-openmax-compositor-priority-e23-r8.sh' `
    'patch path' 2
Replace-Exact `
    'd22844dec5d53d5d9a2c274e0994f1e239c95a5b36b039aa918970cc68caaa42' `
    $patchSha256 'patch hash'
Replace-Exact `
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec' `
    $cppSha256 'template C++ hash'
Replace-Exact `
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8' `
    $headerSha256 'template header hash'
Replace-Exact `
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6' `
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec' `
    'parent C++ hash'
Replace-Exact `
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6' `
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8' `
    'parent header hash'
Replace-Exact `
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04' `
    '3f4324d3cf262cbdcdaf0d3f1e7d55ee31a9ea25be7ae5c588d20a47bf20c9b0' `
    'parent engine hash'
Replace-Exact `
    '9b7119f1e35055e259e21f2d7980f0fda36d84c8cfdb64841f38d47d34c80a4f' `
    '8bb6e966979dc34bebc71fa4711c5272f306b71850ac17c04f9f6a8e2af24a1e' `
    'parent manifest hash'
Replace-Exact `
    '461918e045630cd88fe8a487c334799fd02587173d4890677368224f75d0224c' `
    '65a36a21a814e5b246fc33ab71d299ae4611e1df62c9ba7ef66ff47e1651039e' `
    'parent complete hash'

# Promote the current stage first so its names cannot be mistaken for the
# immutable R7 parent during the second set of replacements.
Replace-Exact 'openmax-pts-clock-r7' 'openmax-compositor-priority-r8' `
    'current lowercase stage' 10
Replace-Exact 'OPENMAX_PTS_CLOCK_R7' 'OPENMAX_COMPOSITOR_PRIORITY_R8' `
    'current uppercase stage' 3
Replace-Exact 'openmax-compositor-pump-r6' 'openmax-pts-clock-r7' `
    'parent lowercase stage' 6
Replace-Exact 'OPENMAX_COMPOSITOR_PUMP_R6' 'OPENMAX_PTS_CLOCK_R7' `
    'parent uppercase stage' 2
Replace-Exact 'e23-r7' 'e23-r8' 'short lowercase stage' 29
Replace-Exact 'E23_R7' 'E23_R8' 'short uppercase stage' 5
Replace-Exact 'E23 R7' 'E23 R8' 'human stage' 5
Replace-Exact 'E23_R6' 'E23_R7' 'parent marker suffix'
Replace-Exact `
    "`$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R7'" `
    "`$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7'" `
    'restore R7 parent marker'
Replace-Exact `
    "`$r6Marker = 'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R8'" `
    "`$r6Marker = 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8'" `
    'promote R8 candidate marker'
Replace-Exact 'create-r7-' 'create-r8-' 'create operation label'
Replace-Exact 'clone-r7-' 'clone-r8-' 'clone operation label'
Replace-Exact `
    'schema=wpe2444-e23-openmax-pts-clock-engine-v7' `
    'schema=wpe2444-e23-openmax-compositor-priority-engine-v8' `
    'engine schema version'
Replace-Exact `
    'schema=wpe2444-e23-openmax-pts-clock-source-v7' `
    'schema=wpe2444-e23-openmax-compositor-priority-source-v8' `
    'source schema version'

$proxyVariableAnchor = @'
$parentMediaPlayerSha256 =
    'e3eb1b619f1cbe39644f4e721eae87ac313a0c94973dff383a1b158f9206c462'
'@
$proxyVariableReplacement = @"
`$parentMediaPlayerSha256 =
    'e3eb1b619f1cbe39644f4e721eae87ac313a0c94973dff383a1b158f9206c462'
`$parentProxySha256 =
    '$parentProxySha256'
`$proxySha256 =
    '$proxySha256'
"@
Replace-Exact $proxyVariableAnchor $proxyVariableReplacement `
    'parent proxy hash variable'

Replace-Exact `
    'media_player=/source/Source/WebCore/platform/graphics/MediaPlayer.cpp' `
    "media_player=/source/Source/WebCore/platform/graphics/MediaPlayer.cpp`nproxy=/source/Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.cpp" `
    'apply proxy path'

$applyParentHashAnchor = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$parentCppSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$parentHeaderSha256'
test "`$(sha256sum "`$media_player" | awk '{print `$1}')" = '$parentMediaPlayerSha256'
'@
$applyParentHashReplacement = @'
test "`$(sha256sum "`$media_player" | awk '{print `$1}')" = '$parentMediaPlayerSha256'
'@
Replace-Exact $applyParentHashAnchor $applyParentHashReplacement `
    'apply parent proxy hash'

$applyPatchAnchor = @'
bash "`$patch" /source "`$cpp_template" "`$header_template"
'@
$applyPatchReplacement = @'
if test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256' \
    && test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256' \
    && test "`$(sha256sum "`$proxy" | awk '{print `$1}')" = '$proxySha256'; then
  echo E23_R8_SOURCE_PATCH_ALREADY_APPLIED=1
else
  test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$parentCppSha256'
  test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$parentHeaderSha256'
  test "`$(sha256sum "`$proxy" | awk '{print `$1}')" = '$parentProxySha256'
  bash "`$patch" /source "`$cpp_template" "`$header_template"
fi
'@
Replace-Exact $applyPatchAnchor $applyPatchReplacement `
    'idempotent R8 source patch'

$applyResultAnchor = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
test "`$(grep -Fc '$r6Marker' "`$cpp")" = 1
'@
$applyResultReplacement = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
proxy_sha=`$(sha256sum "`$proxy" | awk '{print `$1}')
test "`$proxy_sha" = '$proxySha256'
test "`$(grep -Fc '$r6Marker' "`$cpp")" = 1
test "`$(grep -Fc '$r6Marker' "`$proxy")" = 1
'@
Replace-Exact $applyResultAnchor $applyResultReplacement `
    'apply proxy result'

$sourceHashAnchor = @'
  'parent_header_sha256=$parentHeaderSha256' \
  'header_sha256=$headerTemplateSha256' \
  'patch_sha256=$patchSha256' \
'@
$sourceHashReplacement = @'
  'parent_header_sha256=$parentHeaderSha256' \
  'header_sha256=$headerTemplateSha256' \
  'parent_proxy_sha256=$parentProxySha256' \
  "proxy_sha256=`$proxy_sha" \
  'patch_sha256=$patchSha256' \
'@
Replace-Exact $sourceHashAnchor $sourceHashReplacement `
    'source proxy hashes'

$sourcePriorityAnchor = @'
  'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' \
  'clock_modes=pts,openmax,queue' \
'@
$sourcePriorityReplacement = @'
  'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' \
  'compositor_update_timer_priority=-10' \
  'priority_scope=platform-layer-update' \
  'clock_modes=pts,openmax,queue' \
'@
Replace-Exact $sourcePriorityAnchor $sourcePriorityReplacement `
    'source priority contract'

Replace-Exact `
    'echo E23_R8_SOURCE_PATCH_OK=1 cpp_sha256=$cppTemplateSha256 header_sha256=$headerTemplateSha256' `
    'echo E23_R8_SOURCE_PATCH_OK=1 cpp_sha256=$cppTemplateSha256 header_sha256=$headerTemplateSha256 proxy_sha256=`$proxy_sha' `
    'source result proxy hash'

$compileProxyPathAnchor = @'
checks=/source/Source/cmake/GStreamerChecks.cmake
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
engine=`$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
'@
$compileProxyPathReplacement = @'
checks=/source/Source/cmake/GStreamerChecks.cmake
cpp=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.cpp
header=/source/Source/WebCore/platform/graphics/holepunch/MediaPlayerPrivateHolePunch.h
proxy=/source/Source/WebCore/platform/graphics/texmap/TextureMapperPlatformLayerProxyGL.cpp
engine=`$artifact_root/install/lib/libWPEWebKit-2.0.so.1.3.5
'@
Replace-Exact $compileProxyPathAnchor $compileProxyPathReplacement `
    'compile proxy path'

$compileHashAnchor = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
grep -Fq '$r6Marker' "`$cpp"
'@
$compileHashReplacement = @'
test "`$(sha256sum "`$cpp" | awk '{print `$1}')" = '$cppTemplateSha256'
test "`$(sha256sum "`$header" | awk '{print `$1}')" = '$headerTemplateSha256'
proxy_sha=`$(sha256sum "`$proxy" | awk '{print `$1}')
test "`$proxy_sha" = '$proxySha256'
grep -Fq '$r6Marker' "`$cpp"
grep -Fq '$r6Marker' "`$proxy"
'@
Replace-Exact $compileHashAnchor $compileHashReplacement `
    'compile proxy preflight'

$planAnchor = @'
grep -Fq 'MediaPlayerPrivateHolePunch.cpp' "`$artifact_root/e23-r8-build-plan.txt"
'@
$planReplacement = @'
grep -Fq 'MediaPlayerPrivateHolePunch.cpp' "`$artifact_root/e23-r8-build-plan.txt"
grep -Fq 'TextureMapperPlatformLayerProxyGL.cpp' "`$artifact_root/e23-r8-build-plan.txt"
'@
Replace-Exact $planAnchor $planReplacement 'proxy build plan'

$identityAnchor = @'
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "`$engine"
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "`$engine"
'@
$identityReplacement = @'
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "`$engine"
grep -aFq 'pump=%s posts=%llu callbacks=%llu callback_us=%llu' "`$engine"
grep -aFq 'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu' "`$engine"
'@
Replace-Exact $identityAnchor $identityReplacement 'R8 identity metrics'

$manifestHashAnchor = @'
  echo parent_header_sha256=$parentHeaderSha256
  echo header_sha256=$headerTemplateSha256
  echo decoder=openmaxal-h264
'@
$manifestHashReplacement = @'
  echo parent_header_sha256=$parentHeaderSha256
  echo header_sha256=$headerTemplateSha256
  echo parent_proxy_sha256=$parentProxySha256
  echo proxy_sha256=`$proxy_sha
  echo decoder=openmaxal-h264
'@
Replace-Exact $manifestHashAnchor $manifestHashReplacement `
    'manifest proxy hashes'

$manifestPriorityAnchor = @'
  echo scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart
  echo clock_modes=pts,openmax,queue
'@
$manifestPriorityReplacement = @'
  echo scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart
  echo compositor_update_timer_priority=-10
  echo priority_scope=platform-layer-update
  echo clock_modes=pts,openmax,queue
'@
Replace-Exact $manifestPriorityAnchor $manifestPriorityReplacement `
    'manifest priority contract'

Replace-Exact `
    'echo metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos' `
    'echo metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us,queue_wait_us,queue_wait_max_us,queue_wait_samples,queue_gets,queue_null,queue_us,position_calls,position_us,duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos' `
    'R8 metrics'

[IO.File]::WriteAllText($generatedPath, $script:text,
    [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    'E23_R8_ENGINE_GENERATED=1 ' +
    "path=$generatedPath sha256=$generatedSha256")

if ($GenerateOnly) { return }

$arguments = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy',
    'Bypass', '-File', $generatedPath, '-AppRoot', $AppRoot)
if ($Resume) { $arguments += '-Resume' }
& powershell.exe @arguments
if ($LASTEXITCODE -ne 0) { throw 'Generated E23 R8 engine build failed' }

Write-Output (
    'E23_R8_ENGINE_BUILD_COMPLETE=1 ' +
    'artifact_volume=bb10browser-2444-artifacts-e23-openmax-compositor-priority-r8 ' +
    "generated_sha256=$generatedSha256")
