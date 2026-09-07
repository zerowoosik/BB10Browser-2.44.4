param()
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$rows = @()
foreach ($directory in @(Get-ChildItem (Join-Path $root '.device\site-tests') -Directory |
        Where-Object Name -like '*-b276-e35-20260907-*' | Sort-Object Name)) {
    $resultFile = Join-Path $directory.FullName 'result.json'
    if (-not (Test-Path -LiteralPath $resultFile -PathType Leaf)) { continue }
    $r = Get-Content -Raw -LiteralPath $resultFile | ConvertFrom-Json
    $timing = [IO.File]::ReadAllText((Join-Path $directory.FullName 'timing.log'))
    $releaseTimingUnavailable = $r.name -like '*release-smoke'
    $generation = if ($releaseTimingUnavailable) { '-1' } else { [string]$r.navigation_generation }
    $commit = [regex]::Match($timing, 'event=NAV_COMMIT generation='+$generation+' nav_ms=(\d+)')
    $finish = [regex]::Match($timing, 'event=NAV_LOAD_FINISHED generation='+$generation+' nav_ms=(\d+)')
    $page = [regex]::Match($timing, 'event=PAGE_TIMING generation='+$generation+' current_generation='+$generation+' data=(\{[^\r\n]*\})')
    $navigation = if ($page.Success) { $page.Groups[1].Value | ConvertFrom-Json } else { $null }
    $rows += [pscustomobject]@{
        name = $r.name
        host = $r.expected_host
        success = [bool]($r.success -and -not $releaseTimingUnavailable)
        harness_reported_success = $r.success
        exclusion_reason = if ($releaseTimingUnavailable) { 'Release forces timing off; old harness consumed stale Debug timing' } else { '' }
        committed = [bool]($r.committed -and -not $releaseTimingUnavailable)
        load_finished = [bool]($r.load_finished -and -not $releaseTimingUnavailable)
        navigation_generation = [int]$generation
        timing_session_fresh = if ($r.PSObject.Properties.Name -contains 'timing_session_fresh') { $r.timing_session_fresh } elseif ($releaseTimingUnavailable) { $false } else { $null }
        process_attribution_ready = [bool]($r.process_attribution_ready -and -not $releaseTimingUnavailable)
        fatal_marker = $r.fatal_marker
        child_log_isolation = $r.child_log_isolation
        clean_timing_sample = [bool](-not $releaseTimingUnavailable -and $r.success -and $r.process_attribution_ready -and
            $r.dom_probe -eq 'off' -and $r.webcore_phase_telemetry -eq 'off' -and
            $r.slow_script_telemetry -eq 'off' -and $r.jsc_gc_telemetry -eq 'off' -and
            $r.setting_overrides.'app-diagnostics' -eq 'off' -and $page.Success -and
            $navigation.firstContentfulPaintMs -ge 0)
        commit_ms = if ($commit.Success) { [int]$commit.Groups[1].Value } else { $null }
        native_load_ms = if ($finish.Success) { [int]$finish.Groups[1].Value } else { $null }
        fcp_ms = if ($navigation) { $navigation.firstContentfulPaintMs } else { $null }
        dom_content_ms = if ($navigation) { $navigation.domContentMs } else { $null }
        js_load_event_ms = if ($navigation) { $navigation.loadEventMs } else { $null }
        resource_count = if ($navigation) { $navigation.resourceCount } else { $null }
        protocol = if ($navigation) { $navigation.navProto } else { $null }
        web_cpu_s_whole_observation = $r.site_web_cpu_s
        browser_cpu_s_whole_observation = $r.browser_cpu_s
        settings_before_sha256 = $r.settings_before_sha256
        settings_test_sha256 = $r.settings_test_sha256
        harness_sha256 = $r.harness_source_sha256
        result_directory = $directory.FullName
    }
}
$rows | ConvertTo-Json -Depth 6
