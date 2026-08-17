# Alternated single-setting A/B campaign over Run-WPE2444SiteTest.ps1.
#
# One campaign varies exactly one settings key between a baseline and a
# candidate value in counterbalanced ABBA blocks (A B B A per block), so slow
# drift in device/network state cancels out of the paired deltas. Every run
# reuses the standard SiteTest mechanics (settings backup/apply/restore, app
# stop, launch, log collection), and this wrapper only sequences runs and
# aggregates statistics the old summarizer never produced: raw vectors,
# medians, MAD, and per-block paired deltas.
#
# The metric set is deliberately small and comes from files SiteTest already
# collects: NAV_COMMIT/NAV_LOAD_FINISHED nav_ms from timing.log, the loading
# cover retire (visual-ready proxy) from debug.log, and the b166 WebProcess
# cumulative CPU seconds from cpu-usage.log.

param(
    [Parameter(Mandatory = $true)][string]$CampaignName,
    [Parameter(Mandatory = $true)][string]$Key,
    [string]$BaselineValue = 'off',
    [string]$CandidateValue = 'on',
    [string]$StartUrl = 'https://m.naver.com/',
    [string]$ExpectedHost = 'm.naver.com',
    [ValidateRange(1, 8)][int]$Blocks = 4,
    [ValidateRange(20, 300)][int]$WaitSeconds = 45,
    [string]$DName =
        'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$siteTest = Join-Path $PSScriptRoot 'Run-WPE2444SiteTest.ps1'
$resultsRoot = Join-Path $root '.device\site-tests'
$campaignStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$safeCampaign = ($CampaignName -replace '[^A-Za-z0-9_.-]', '_')
$campaignDir = Join-Path $root ".device\settings-ab\$campaignStamp-$safeCampaign"
New-Item -ItemType Directory -Force $campaignDir | Out-Null

function Get-RunMetrics {
    param([Parameter(Mandatory = $true)][string]$RunName)
    $dir = Get-ChildItem $resultsRoot -Directory |
        Where-Object { $_.Name -like "*-$RunName" } |
        Sort-Object Name -Descending | Select-Object -First 1
    if (-not $dir) { return $null }
    $metrics = [ordered]@{ run_dir = $dir.Name }
    $siteResult = $null
    $resultPath = Join-Path $dir.FullName 'result.json'
    if (Test-Path $resultPath) {
        try {
            $siteResult = Get-Content $resultPath -Raw | ConvertFrom-Json
        }
        catch {
            $metrics.process_attribution_ready = $false
            $metrics.process_attribution_error = 'result-json-invalid'
        }
    }
    if ($siteResult) {
        foreach ($identityName in @(
                'run_token',
                'navigation_generation',
                'harness_source_sha256')) {
            $identityProperty = $siteResult.PSObject.Properties[$identityName]
            if ($null -ne $identityProperty) {
                $metrics[$identityName] = $identityProperty.Value
            }
        }
        $attributionProperty =
            $siteResult.PSObject.Properties['process_attribution_ready']
        if ($null -ne $attributionProperty) {
            $metrics.process_attribution_ready =
                [bool]$attributionProperty.Value
        }
        foreach ($cpuName in @(
                'ui_cpu_s',
                'site_web_cpu_s',
                'web_auxiliary_cpu_s',
                'web_cpu_s',
                'network_cpu_s',
                'browser_cpu_s')) {
            $cpuProperty = $siteResult.PSObject.Properties[$cpuName]
            if ($null -ne $cpuProperty -and $null -ne $cpuProperty.Value) {
                $parsedCpu = 0.0
                if ([double]::TryParse(
                        "$($cpuProperty.Value)",
                        [Globalization.NumberStyles]::Float,
                        [Globalization.CultureInfo]::InvariantCulture,
                        [ref]$parsedCpu) -and $parsedCpu -ge 0.0) {
                    $metrics[$cpuName] = [Math]::Round($parsedCpu, 6)
                }
            }
        }
    }
    $timingPath = Join-Path $dir.FullName 'timing.log'
    if (Test-Path $timingPath) {
        $timing = Get-Content $timingPath
        $load = @($timing | Select-String 'event=NAV_LOAD_FINISHED.*nav_ms=(\d+)') |
            Select-Object -Last 1
        $commit = @($timing | Select-String 'event=NAV_COMMIT.*nav_ms=(\d+)') |
            Select-Object -Last 1
        if ($load) { $metrics.load_ms = [int]$load.Matches[0].Groups[1].Value }
        if ($commit) { $metrics.commit_ms = [int]$commit.Matches[0].Groups[1].Value }
    }
    $debugPath = Join-Path $dir.FullName 'debug.log'
    if (Test-Path $debugPath) {
        $debug = Get-Content $debugPath
        $begin = @($debug | Select-String '^\[(\d+)\].*GATE8_COMMIT_BEGIN') |
            Select-Object -First 1
        $retire = @($debug |
            Select-String '^\[(\d+)\].*LOADING_COVER_RETIRE_ARM reason=(\S+)') |
            Select-Object -First 1
        if ($begin -and $retire) {
            $metrics.cover_ms = [int]$retire.Matches[0].Groups[1].Value -
                [int]$begin.Matches[0].Groups[1].Value
            $metrics.cover_reason = $retire.Matches[0].Groups[2].Value
        }
    }
    $cpuPath = Join-Path $dir.FullName 'cpu-usage.log'
    # Backward-compatible fallback for pre-v2 SiteTest results. New evidence
    # always supplies the sum of all exact WebProcess PIDs in result.json.
    if (-not $metrics.Contains('web_cpu_s') -and (Test-Path $cpuPath)) {
        $web = @(Get-Content $cpuPath | Where-Object { $_ -match 'WPEWebProcess' }) |
            Select-Object -First 1
        if ($web) {
            $parts = $web -split ','
            if ($parts.Count -ge 4) {
                $seconds = 0.0
                foreach ($piece in @($parts[2], $parts[3])) {
                    if ($piece -match '(\d+)h') { $seconds += 3600 * [int]$Matches[1] }
                    if ($piece -match '(\d+)m(?!s)') { $seconds += 60 * [int]$Matches[1] }
                    if ($piece -match '([\d.]+)s') { $seconds += [double]$Matches[1] }
                    elseif ($piece -match '^\s*([\d.]+)\s*$') { $seconds += [double]$Matches[1] }
                }
                $metrics.web_cpu_s = [Math]::Round($seconds, 3)
            }
        }
    }
    return $metrics
}

function Get-Median { param([double[]]$Values)
    if (-not $Values -or $Values.Count -eq 0) { return $null }
    $sorted = $Values | Sort-Object
    $mid = [int][Math]::Floor($sorted.Count / 2)
    if ($sorted.Count % 2) { return $sorted[$mid] }
    return ($sorted[$mid - 1] + $sorted[$mid]) / 2
}

function Get-Mad { param([double[]]$Values)
    $median = Get-Median $Values
    if ($null -eq $median) { return $null }
    return Get-Median @($Values | ForEach-Object { [Math]::Abs($_ - $median) })
}

function Get-AbbaPairedDeltas {
    param(
        [Parameter(Mandatory = $true)][object[]]$Runs,
        [Parameter(Mandatory = $true)][string]$Metric,
        [Parameter(Mandatory = $true)][int]$BlockCount
    )

    $deltas = [Collections.Generic.List[double]]::new()
    foreach ($block in 1..$BlockCount) {
        # Keep the original four positions, including failed records. Filtering
        # first can incorrectly pair B2 with A1 when B1 or A2 failed.
        $blockRuns = @($Runs | Where-Object { $_.block -eq $block } |
            Sort-Object run)
        if ($blockRuns.Count -ne 4) {
            throw "ABBA block must retain exactly four original run records block=$block count=$($blockRuns.Count)"
        }
        foreach ($pair in @(
                [pscustomobject]@{ A = 0; B = 1 },
                [pscustomobject]@{ A = 3; B = 2 })) {
            $aRun = $blockRuns[$pair.A]
            $bRun = $blockRuns[$pair.B]
            if ($aRun.arm -cne 'A' -or $bRun.arm -cne 'B') {
                throw "ABBA arm order mismatch block=$block"
            }
            if ([bool]$aRun.failed -or [bool]$bRun.failed) { continue }
            $aMetric = $aRun.PSObject.Properties[$Metric]
            $bMetric = $bRun.PSObject.Properties[$Metric]
            if ($null -eq $aMetric -or $null -eq $bMetric -or
                    $null -eq $aMetric.Value -or
                    $null -eq $bMetric.Value) {
                continue
            }
            $deltas.Add(
                [double]$bMetric.Value - [double]$aMetric.Value)
        }
    }
    @($deltas.ToArray())
}

$runs = New-Object System.Collections.ArrayList
$runIndex = 0
foreach ($block in 1..$Blocks) {
    foreach ($arm in @('A', 'B', 'B', 'A')) {
        $runIndex++
        $value = if ($arm -eq 'A') { $BaselineValue } else { $CandidateValue }
        $runName = "$safeCampaign-b$block-r$runIndex-$arm"
        "CAMPAIGN_RUN campaign=$safeCampaign block=$block run=$runIndex arm=$arm $Key=$value"
        $siteArgs = @{
            'Name' = $runName
            'StartUrl' = $StartUrl
            'ExpectedHost' = $ExpectedHost
            'DName' = $DName
            'DomProbe' = 'off'
            'CapabilityProbe' = 'off'
            'TelegramWorkerStorageProbe' = 'off'
            'WaitSeconds' = $WaitSeconds
            'SettingOverrides' = @{ $Key = $value }
        }
        $runFailed = $false
        try {
            & $siteTest @siteArgs *>&1 |
                Tee-Object -FilePath (Join-Path $campaignDir "$runName.console.log") |
                Where-Object { $_ -match 'SITE_TEST_(LAUNCH_OK|CHILD_LOG_LEFTOVER)|SITE_TEST_RESULT' }
        } catch {
            $runFailed = $true
            "CAMPAIGN_RUN_FAILED campaign=$safeCampaign run=$runIndex error=$($_.Exception.Message)"
        }
        $metrics = Get-RunMetrics -RunName $runName
        $record = [ordered]@{
            block = $block
            run = $runIndex
            arm = $arm
            value = $value
            failed = $runFailed -or ($null -eq $metrics) -or
                (-not $metrics.Contains('load_ms')) -or
                ($metrics.Contains('process_attribution_ready') -and
                    -not [bool]$metrics.process_attribution_ready)
        }
        if ($metrics) { foreach ($k in $metrics.Keys) { $record[$k] = $metrics[$k] } }
        [void]$runs.Add([pscustomobject]$record)
        $record | ConvertTo-Json -Compress |
            Add-Content (Join-Path $campaignDir 'runs.jsonl')
        Start-Sleep -Seconds 5
    }
}

$valid = @($runs | Where-Object { -not $_.failed })
$summary = [ordered]@{
    campaign = $safeCampaign
    key = $Key
    baseline = $BaselineValue
    candidate = $CandidateValue
    url = $StartUrl
    blocks = $Blocks
    total_runs = $runs.Count
    valid_runs = $valid.Count
}
foreach ($metric in @(
        'load_ms',
        'commit_ms',
        'cover_ms',
        'ui_cpu_s',
        'site_web_cpu_s',
        'web_auxiliary_cpu_s',
        'web_cpu_s',
        'network_cpu_s',
        'browser_cpu_s')) {
    $a = @($valid | Where-Object { $_.arm -eq 'A' -and $null -ne $_.$metric } |
        ForEach-Object { [double]$_.$metric })
    $b = @($valid | Where-Object { $_.arm -eq 'B' -and $null -ne $_.$metric } |
        ForEach-Object { [double]$_.$metric })
    if ($a.Count -eq 0 -or $b.Count -eq 0) { continue }
    $deltas = @(Get-AbbaPairedDeltas -Runs $runs -Metric $metric `
        -BlockCount $Blocks)
    $summary["${metric}_A_raw"] = $a
    $summary["${metric}_B_raw"] = $b
    $summary["${metric}_A_median"] = Get-Median $a
    $summary["${metric}_B_median"] = Get-Median $b
    $summary["${metric}_A_mad"] = Get-Mad $a
    $summary["${metric}_B_mad"] = Get-Mad $b
    $summary["${metric}_paired_deltas"] = $deltas
    $summary["${metric}_paired_median_delta"] = Get-Median @($deltas)
    $summary["${metric}_delta_sign_agreement"] = if ($deltas.Count) {
        $neg = @($deltas | Where-Object { $_ -lt 0 }).Count
        [Math]::Round([Math]::Max($neg, $deltas.Count - $neg) / $deltas.Count, 3)
    } else { $null }
}
$summaryPath = Join-Path $campaignDir 'summary.json'
$summary | ConvertTo-Json -Depth 4 | Set-Content $summaryPath
"CAMPAIGN_DONE campaign=$safeCampaign valid=$($valid.Count)/$($runs.Count) summary=$summaryPath"
if ($summary.Contains('load_ms_A_median')) {
    "CAMPAIGN_LOAD medianA=$($summary['load_ms_A_median']) medianB=$($summary['load_ms_B_median']) pairedDelta=$($summary['load_ms_paired_median_delta'])"
}
