param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$Resume,
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentBuilder = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444E23OpenMaxCompositorPumpEngine.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-build-openmax-pts-clock-r7.generated.ps1'
$expectedParentBuilderSha256 =
    '635b12e50c6d6d233de6f165a70b6d520cb2dad0f6e935add94228217652fb87'
$patchSha256 =
    'd22844dec5d53d5d9a2c274e0994f1e239c95a5b36b039aa918970cc68caaa42'
$cppSha256 =
    'b5b4977cf03de2fc996b4549c5d4a26820d2c10e804ce4f5c0d5894d196b04ec'
$headerSha256 =
    '6f4de52257373431ce22cfccdb08d3f50ed4eeaea7b0bfe4a9c1a0e8271ed1b8'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Get-NormalizedSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    $textValue = [IO.File]::ReadAllText($Path).
        Replace("`r`n", "`n").Replace("`r", "`n")
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($textValue)
        return ([BitConverter]::ToString(
            $hasher.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    }
    finally { $hasher.Dispose() }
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
        throw "R7 engine generator anchor mismatch label=$Label count=$count expected=$ExpectedCount"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentBuilder -PathType Leaf)) {
    throw "Missing E23 R6 parent builder: $parentBuilder"
}
if ((Get-NormalizedSha256 $parentBuilder) -cne
        $expectedParentBuilderSha256) {
    throw 'Unexpected E23 R6 parent builder hash'
}

$script:text = [IO.File]::ReadAllText($parentBuilder).
    Replace("`r`n", "`n").Replace("`r", "`n")

Replace-Exact `
    'patch-wpe2444-qnx-openmax-compositor-pump-e23-r6.sh' `
    'patch-wpe2444-qnx-openmax-pts-clock-e23-r7.sh' 'patch path' 2
Replace-Exact `
    'ea5f17609d7ea51c877dc0a5577cd0aa9dad5a221e6429c9dd9f620c3f4b8599' `
    $patchSha256 'patch hash' 1
Replace-Exact `
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6' `
    $cppSha256 'template C++ hash' 1
Replace-Exact `
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6' `
    $headerSha256 'template header hash' 1
Replace-Exact `
    '831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d' `
    'f1941b15342fe1b87e492b66dfcc823b145669c39d8812c2724f95e76068cae6' `
    'parent C++ hash' 1
Replace-Exact `
    '19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303' `
    'b71f9deaafe94e86799bebbb03609ad7e375b1f3ae2dbad503648831674d14c6' `
    'parent header hash' 1
Replace-Exact `
    'fa9888a6fad8da9c0dc06afd2e5a194e2fbef6ca0e03a44d86a0e1d8cbd50a13' `
    'ce5be1f64142fa8ea1b267597a9a29f3f9e0c087bb0a7293be062aa4b18cce04' `
    'parent engine hash' 1
Replace-Exact `
    'ae025211e9cb8246ebf3c50f602cb39774da88556d686eec4d48f8b5d334b2d9' `
    '9b7119f1e35055e259e21f2d7980f0fda36d84c8cfdb64841f38d47d34c80a4f' `
    'parent manifest hash' 1
Replace-Exact `
    'f79e42d1fd0ca7f336f21571071229cebf85ba4006d411acf2d96fefba83c31e' `
    '461918e045630cd88fe8a487c334799fd02587173d4890677368224f75d0224c' `
    'parent complete hash' 1
Replace-Exact `
    "`$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5'" `
    "`$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6'" `
    'parent marker' 1
Replace-Exact `
    "`$r6Marker = 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6'" `
    "`$r6Marker = 'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7'" `
    'candidate marker' 1

# Convert current-stage identifiers before promoting R5 identifiers to the
# R6 parent. This keeps both immutable parent and new output names distinct.
Replace-Exact 'openmax-compositor-pump-r6' 'openmax-pts-clock-r7' `
    'current lowercase stage' 10
Replace-Exact 'OPENMAX_COMPOSITOR_PUMP_R6' 'OPENMAX_PTS_CLOCK_R7' `
    'current uppercase stage' 3
Replace-Exact 'openmax-frame-sync-r5' 'openmax-compositor-pump-r6' `
    'parent lowercase stage' 6
Replace-Exact 'OPENMAX_FRAME_SYNC_R5' 'OPENMAX_COMPOSITOR_PUMP_R6' `
    'parent uppercase stage' 2
Replace-Exact 'e23-r6' 'e23-r7' 'short lowercase stage' 29
Replace-Exact 'E23_R6' 'E23_R7' 'short uppercase stage' 5
Replace-Exact 'E23 R6' 'E23 R7' 'human stage' 5
Replace-Exact `
    "`$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R7'" `
    "`$r5Marker = 'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6'" `
    'restore parent marker after current-stage promotion' 1
Replace-Exact 'create-r6-' 'create-r7-' 'create operation label' 1
Replace-Exact 'clone-r6-' 'clone-r7-' 'clone operation label' 1

Replace-Exact `
    'schema=wpe2444-e23-openmax-compositor-pump-engine-v6' `
    'schema=wpe2444-e23-openmax-pts-clock-engine-v7' `
    'engine schema' 1
Replace-Exact `
    'schema=wpe2444-e23-openmax-compositor-pump-source-v6' `
    'schema=wpe2444-e23-openmax-pts-clock-source-v7' `
    'source schema' 1
$sourceContractAnchor = @'
  'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' \
  'status=pass'
'@
$sourceContractReplacement = @'
  'scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' \
  'clock_modes=pts,openmax,queue' \
  'default_clock_mode=pts' \
  'poll_intervals_ms=1,2,4,8,16' \
  'default_poll_ms=4' \
  'position_period_ms=0..250' \
  'default_position_period_ms=0' \
  'window_modes=grouped,standalone' \
  'default_window_mode=grouped' \
  'eos_contract=null-buffer-item' \
  'status=pass'
'@
Replace-Exact $sourceContractAnchor $sourceContractReplacement `
    'R7 source contract' 1
Replace-Exact `
    '  echo scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart' `
    "  echo scheduler_contract=pending-single-post-latest-frame-again-no-timer-restart`n  echo clock_modes=pts,openmax,queue`n  echo app_default_clock_mode=pts`n  echo poll_intervals_ms=1,2,4,8,16`n  echo app_default_poll_ms=4`n  echo position_period_ms=0..250`n  echo app_default_position_period_ms=0`n  echo window_modes=grouped,standalone`n  echo app_default_window_mode=grouped`n  echo eos_contract=null-buffer-item" `
    'R7 manifest contract' 1
Replace-Exact `
    '  echo metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us' `
    '  echo metrics=decoded,scheduled,uploaded,late_dropped,coalesced,posts,callbacks,callback_us,queue_gets,queue_null,queue_us,position_calls,position_us,duration_calls,duration_us,first_frame_us,polls,no_frame_reports,eos' `
    'R7 metrics' 1

$identityAnchor = @'
grep -aFq 'BB10_WPE_E23_COMPOSITOR_PUMP' "`$engine"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "`$engine"
'@
$identityReplacement = @'
grep -aFq 'BB10_WPE_E23_COMPOSITOR_PUMP' "`$engine"
grep -aFq 'BB10_WPE_E23_CLOCK_MODE' "`$engine"
grep -aFq 'BB10_WPE_E23_POLL_MS' "`$engine"
grep -aFq 'BB10_WPE_E23_POSITION_PERIOD_MS' "`$engine"
grep -aFq 'BB10_WPE_E23_MAX_LATENESS_MS' "`$engine"
grep -aFq 'BB10_WPE_E23_WINDOW_MODE' "`$engine"
grep -aFq 'stage=first-frame status=pass' "`$engine"
grep -aFq 'stage=no-frame status=pending' "`$engine"
grep -aFq 'stage=queue-eos status=pass' "`$engine"
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "`$engine"
'@
Replace-Exact $identityAnchor $identityReplacement 'R7 identity checks' 1

[IO.File]::WriteAllText($generatedPath, $script:text,
    [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
Write-Output (
    'E23_R7_ENGINE_GENERATED=1 ' +
    "path=$generatedPath sha256=$generatedSha256")

if ($GenerateOnly) { return }

$arguments = @('-NoProfile', '-NonInteractive', '-ExecutionPolicy',
    'Bypass', '-File', $generatedPath, '-AppRoot', $AppRoot)
if ($Resume) { $arguments += '-Resume' }
& powershell.exe @arguments
if ($LASTEXITCODE -ne 0) { throw 'Generated E23 R7 engine build failed' }

Write-Output (
    'E23_R7_ENGINE_BUILD_COMPLETE=1 ' +
    'artifact_volume=bb10browser-2444-artifacts-e23-openmax-pts-clock-r7 ' +
    "generated_sha256=$generatedSha256")
