param(
    [Parameter(Mandatory = $true)]
    [string]$ResultRoot,
    [string]$OutputRoot = '',
    [ValidateSet(
        'clean-e3-no-touch-ab-v5',
        'clean-e3-no-touch-ab-v6',
        'clean-e3-no-touch-ab-v7'
    )]
    [string]$ExpectedControllerProfile = 'clean-e3-no-touch-ab-v7'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$resolvedResultRoot = [IO.Path]::GetFullPath(
    (Resolve-Path -LiteralPath $ResultRoot -ErrorAction Stop).Path)
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = $resolvedResultRoot
}
$resolvedOutputRoot = [IO.Path]::GetFullPath($OutputRoot)
New-Item -ItemType Directory -Force -Path $resolvedOutputRoot | Out-Null

$metricSpecs = [ordered]@{
    'controller_nav_ms' = 'lower'
    'controller_pre_navigation_ms' = 'lower'
    'controller_commit_ms' = 'lower'
    'controller_first_contentful_paint_ms' = 'lower'
    'controller_dom_content_ms' = 'lower'
    'controller_load_event_ms' = 'lower'
    'commit_ms' = 'lower'
    'native_load_finished_ms' = 'lower'
    'first_paint_ms' = 'lower'
    'first_contentful_paint_ms' = 'lower'
    'dom_content_ms' = 'lower'
    'load_event_ms' = 'lower'
    'scroll_frame_p50_ms' = 'lower'
    'scroll_frame_p95_ms' = 'lower'
    'scroll_frame_max_ms' = 'lower'
    'scroll_frames_over_34' = 'lower'
    'scroll_frames_over_50' = 'lower'
    'web_active_data_kib' = 'lower'
    'web_total_data_kib' = 'lower'
    'browser_total_data_kib' = 'lower'
}
$comparisonPairs = @(
    [pscustomobject]@{
        name = 'jit-off-vs-baseline1000'
        control = 'baseline1000'
        candidate = 'jit-off'
    },
    [pscustomobject]@{
        name = 'baseline5000-vs-baseline1000'
        control = 'baseline1000'
        candidate = 'baseline5000'
    },
    [pscustomobject]@{
        name = 'dfg3000-vs-baseline1000'
        control = 'baseline1000'
        candidate = 'dfg3000'
    },
    [pscustomobject]@{
        name = 'large-image-on-vs-baseline1000'
        control = 'baseline1000'
        candidate = 'large-image-on'
    },
    [pscustomobject]@{
        name = 'prepaint-3610-vs-prepaint-246'
        control = 'prepaint-246'
        candidate = 'prepaint-3610'
    },
    [pscustomobject]@{
        name = 'cache-384-vs-cache-192'
        control = 'cache-192'
        candidate = 'cache-384'
    },
    [pscustomobject]@{
        name = 'webprocess-prewarm-vs-baseline1000'
        control = 'baseline1000'
        candidate = 'webprocess-prewarm'
    }
    [pscustomobject]@{
        name = 'production-jit-off-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-jit-off'
    }
    [pscustomobject]@{
        name = 'production-prepaint-246-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-prepaint-246'
    }
    [pscustomobject]@{
        name = 'production-dom-cache-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-dom-cache'
    }
    [pscustomobject]@{
        name = 'production-large-image-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-large-image'
    }
    [pscustomobject]@{
        name = 'production-fcp-image-admission-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-fcp-image-admission'
    }
    [pscustomobject]@{
        name = 'production-image-priority-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-image-priority'
    }
    [pscustomobject]@{
        name = 'production-jpeg-subsampling-1-vs-image-subsampling-0'
        control = 'production-image-subsampling-0'
        candidate = 'production-jpeg-subsampling-1'
    }
    [pscustomobject]@{
        name = 'production-image-subsampling-1-vs-jpeg-subsampling-1'
        control = 'production-jpeg-subsampling-1'
        candidate = 'production-image-subsampling-1'
    }
    [pscustomobject]@{
        name = 'production-cache-384-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-cache-384'
    }
    [pscustomobject]@{
        name = 'production-style-cache-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-style-cache'
    }
    [pscustomobject]@{
        name = 'production-style-coalesce-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-style-coalesce'
    }
    [pscustomobject]@{
        # production-baseline already pins dns-prefetch=naver, so reusing its
        # symmetric observations avoids an otherwise identical control run.
        name = 'production-dns-link-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-dns-link'
    }
    [pscustomobject]@{
        name = 'production-preconnect-naver-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-preconnect-naver'
    }
    [pscustomobject]@{
        name = 'production-worker-32-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-32'
    }
    [pscustomobject]@{
        name = 'production-worker-64-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-64'
    }
    [pscustomobject]@{
        name = 'production-worker-96-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-96'
    }
    [pscustomobject]@{
        name = 'production-worker-128-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-128'
    }
    [pscustomobject]@{
        name = 'production-worker-256-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-256'
    }
    [pscustomobject]@{
        name = 'production-worker-512-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-512'
    }
    [pscustomobject]@{
        name = 'production-messageport-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-messageport'
    }
    [pscustomobject]@{
        name = 'production-worker-128-messageport-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-128-messageport'
    }
    [pscustomobject]@{
        name = 'production-worker-256-messageport-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-256-messageport'
    }
    [pscustomobject]@{
        name = 'production-worker-512-messageport-vs-production-baseline'
        control = 'production-baseline'
        candidate = 'production-worker-512-messageport'
    }
)

function Write-Utf8Text {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [AllowEmptyString()][string]$Text
    )

    [IO.File]::WriteAllText(
        $Path, $Text, [Text.UTF8Encoding]::new($false))
}

function Get-Median {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [double[]]$Values
    )

    if ($Values.Count -eq 0) {
        return $null
    }
    $sorted = [double[]]@($Values | Sort-Object)
    $middle = [int][Math]::Floor($sorted.Count / 2.0)
    if (($sorted.Count % 2) -eq 1) {
        return [double]$sorted[$middle]
    }
    ([double]$sorted[$middle - 1] + [double]$sorted[$middle]) / 2.0
}

function Get-NumericProperty {
    param(
        [Parameter(Mandatory = $true)][object]$Row,
        [Parameter(Mandatory = $true)][string]$Name
    )

    $property = $Row.PSObject.Properties[$Name]
    if ($null -eq $property -or $null -eq $property.Value) {
        return $null
    }
    $number = 0.0
    if (-not [double]::TryParse(
            "$($property.Value)",
            [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$number)) {
        return $null
    }
    if ([double]::IsNaN($number) -or
            [double]::IsInfinity($number) -or $number -lt 0.0) {
        return $null
    }
    [double]$number
}

function Get-ComparisonMetricValue {
    param(
        [Parameter(Mandatory = $true)][object]$Row,
        [Parameter(Mandatory = $true)][string]$Name
    )

    $direct = Get-NumericProperty -Row $Row -Name $Name
    if ($null -ne $direct) {
        return [double]$direct
    }
    $derivedComponents = @{
        'controller_commit_ms' = 'commit_ms'
        'controller_first_contentful_paint_ms' =
            'first_contentful_paint_ms'
        'controller_dom_content_ms' = 'dom_content_ms'
        'controller_load_event_ms' = 'load_event_ms'
    }
    if ($Name -cne 'controller_pre_navigation_ms' -and
            -not $derivedComponents.ContainsKey($Name)) {
        return $null
    }
    $controllerNavigation =
        Get-NumericProperty -Row $Row -Name 'controller_nav_ms'
    $nativeLoadFinished =
        Get-NumericProperty -Row $Row -Name 'native_load_finished_ms'
    if ($null -eq $controllerNavigation -or
            $null -eq $nativeLoadFinished -or
            [double]$controllerNavigation -lt
                [double]$nativeLoadFinished) {
        return $null
    }
    $preNavigation = [double]$controllerNavigation -
        [double]$nativeLoadFinished
    if ($Name -ceq 'controller_pre_navigation_ms') {
        return $preNavigation
    }
    $component = Get-NumericProperty -Row $Row `
        -Name $derivedComponents[$Name]
    if ($null -eq $component) {
        return $null
    }
    $preNavigation + [double]$component
}

function Get-StringProperty {
    param(
        [Parameter(Mandatory = $true)][object]$Row,
        [Parameter(Mandatory = $true)][string]$Name
    )

    $property = $Row.PSObject.Properties[$Name]
    if ($null -eq $property -or $null -eq $property.Value) {
        return ''
    }
    "$($property.Value)"
}

$acceptedRows = [Collections.Generic.List[object]]::new()
$rejectedRows = [Collections.Generic.List[object]]::new()
$resultFiles = @(
    Get-ChildItem -LiteralPath $resolvedResultRoot -Recurse -File `
        -Filter 'result.json' |
        Sort-Object FullName
)
foreach ($file in $resultFiles) {
    try {
        $row = Get-Content -LiteralPath $file.FullName -Raw |
            ConvertFrom-Json
        $profile = Get-StringProperty -Row $row -Name 'test_profile'
        $site = Get-StringProperty -Row $row -Name 'site'
        $controller =
            Get-StringProperty -Row $row -Name 'controller_profile'
        $successProperty = $row.PSObject.Properties['navigation_success']
        $scrollProperty = $row.PSObject.Properties['scroll_probe_complete']
        $accepted = $profile -ne '' -and $site -ne '' -and
            $controller -ceq $expectedControllerProfile -and
            $null -ne $successProperty -and
            [bool]$successProperty.Value -and
            $null -ne $scrollProperty -and
            [bool]$scrollProperty.Value
        if ($accepted) {
            $row | Add-Member -NotePropertyName '_source_file' `
                -NotePropertyValue $file.FullName
            $acceptedRows.Add($row)
        }
        else {
            $rejectedRows.Add([pscustomobject]@{
                file = $file.FullName
                profile = $profile
                site = $site
                controller_profile = $controller
                reason = 'not-successful-v4-scroll-evidence'
            })
        }
    }
    catch {
        $rejectedRows.Add([pscustomobject]@{
            file = $file.FullName
            profile = ''
            site = ''
            controller_profile = ''
            reason = "json-error:$($_.Exception.Message)"
        })
    }
}
if ($acceptedRows.Count -eq 0) {
    throw "No successful $expectedControllerProfile result.json evidence found under $resolvedResultRoot"
}

$profileRows = [Collections.Generic.List[object]]::new()
$profileGroups = $acceptedRows.ToArray() |
    Group-Object { Get-StringProperty -Row $_ -Name 'test_profile' }
foreach ($profileGroup in $profileGroups) {
    $sites = @($profileGroup.Group |
        ForEach-Object { Get-StringProperty -Row $_ -Name 'site' } |
        Sort-Object -Unique)
    $profileRows.Add([pscustomobject]@{
        profile = $profileGroup.Name
        successful_runs = $profileGroup.Count
        site_count = $sites.Count
        sites = ($sites -join ',')
        minimum_runs_per_site = [int]((
            $profileGroup.Group |
                Group-Object { Get-StringProperty -Row $_ -Name 'site' } |
                Measure-Object Count -Minimum
        ).Minimum)
    })
}

$siteComparisons = [Collections.Generic.List[object]]::new()
$overallComparisons = [Collections.Generic.List[object]]::new()
foreach ($pair in $comparisonPairs) {
    foreach ($metric in $metricSpecs.Keys) {
        $pairSiteRows = [Collections.Generic.List[object]]::new()
        $allSites = @($acceptedRows.ToArray() |
            Where-Object {
                (Get-StringProperty -Row $_ -Name 'test_profile') -in
                    @($pair.control, $pair.candidate)
            } |
            ForEach-Object { Get-StringProperty -Row $_ -Name 'site' } |
            Sort-Object -Unique)
        foreach ($site in $allSites) {
            $controlValues = [Collections.Generic.List[double]]::new()
            $candidateValues = [Collections.Generic.List[double]]::new()
            foreach ($row in $acceptedRows) {
                if ((Get-StringProperty -Row $row -Name 'site') -cne
                        $site) {
                    continue
                }
                $value = Get-ComparisonMetricValue -Row $row -Name $metric
                if ($null -eq $value) {
                    continue
                }
                $profile =
                    Get-StringProperty -Row $row -Name 'test_profile'
                if ($profile -ceq $pair.control) {
                    $controlValues.Add([double]$value)
                }
                elseif ($profile -ceq $pair.candidate) {
                    $candidateValues.Add([double]$value)
                }
            }
            if ($controlValues.Count -eq 0 -or
                    $candidateValues.Count -eq 0) {
                continue
            }
            $controlMedian =
                Get-Median -Values $controlValues.ToArray()
            $candidateMedian =
                Get-Median -Values $candidateValues.ToArray()
            $delta = [double]$candidateMedian - [double]$controlMedian
            $percent = if ([Math]::Abs([double]$controlMedian) -gt 0.000001) {
                100.0 * $delta / [double]$controlMedian
            }
            else { $null }
            $row = [pscustomobject]@{
                comparison = $pair.name
                control = $pair.control
                candidate = $pair.candidate
                site = $site
                metric = $metric
                direction = $metricSpecs[$metric]
                control_runs = $controlValues.Count
                candidate_runs = $candidateValues.Count
                control_median = [Math]::Round([double]$controlMedian, 3)
                candidate_median =
                    [Math]::Round([double]$candidateMedian, 3)
                delta = [Math]::Round($delta, 3)
                percent = $(if ($null -ne $percent) {
                    [Math]::Round([double]$percent, 3)
                } else { $null })
            }
            $pairSiteRows.Add($row)
            $siteComparisons.Add($row)
        }
        if ($pairSiteRows.Count -eq 0) {
            continue
        }
        $percentValues = [double[]]@($pairSiteRows.ToArray() |
            Where-Object { $null -ne $_.percent } |
            ForEach-Object { [double]$_.percent })
        $medianPercent = Get-Median -Values $percentValues
        $minimumRuns = [int](($pairSiteRows.ToArray() |
            ForEach-Object {
                [Math]::Min($_.control_runs, $_.candidate_runs)
            } | Measure-Object -Minimum).Minimum)
        $confidence = if ($pairSiteRows.Count -ge 4 -and
                $minimumRuns -ge 2) {
            'repeat-supported'
        }
        elseif ($pairSiteRows.Count -ge 3) {
            'preliminary'
        }
        else {
            'insufficient'
        }
        $verdict = if ($null -eq $medianPercent) {
            'no-percent'
        }
        elseif ([double]$medianPercent -le -5.0) {
            'candidate-faster'
        }
        elseif ([double]$medianPercent -ge 5.0) {
            'candidate-slower'
        }
        else {
            'within-5-percent'
        }
        $overallComparisons.Add([pscustomobject]@{
            comparison = $pair.name
            control = $pair.control
            candidate = $pair.candidate
            metric = $metric
            direction = $metricSpecs[$metric]
            site_coverage = $pairSiteRows.Count
            minimum_runs_per_side_per_site = $minimumRuns
            median_site_percent = $(if ($null -ne $medianPercent) {
                [Math]::Round([double]$medianPercent, 3)
            } else { $null })
            verdict = $verdict
            confidence = $confidence
        })
    }
}

$profilePath = Join-Path $resolvedOutputRoot 'profile-coverage.csv'
$sitePath = Join-Path $resolvedOutputRoot 'site-comparisons.csv'
$overallPath = Join-Path $resolvedOutputRoot 'overall-comparisons.csv'
$rejectedPath = Join-Path $resolvedOutputRoot 'rejected-evidence.csv'
$profileRows.ToArray() | Export-Csv -LiteralPath $profilePath `
    -NoTypeInformation -Encoding UTF8
$siteComparisons.ToArray() | Export-Csv -LiteralPath $sitePath `
    -NoTypeInformation -Encoding UTF8
$overallComparisons.ToArray() | Export-Csv -LiteralPath $overallPath `
    -NoTypeInformation -Encoding UTF8
$rejectedRows.ToArray() | Export-Csv -LiteralPath $rejectedPath `
    -NoTypeInformation -Encoding UTF8

$summary = [pscustomobject]@{
    schema = 'wpe2444-no-touch-comparison-summary-v3'
    created_utc = [DateTimeOffset]::UtcNow.ToString('o')
    result_root = $resolvedResultRoot
    expected_controller_profile = $expectedControllerProfile
    accepted_result_count = $acceptedRows.Count
    rejected_result_count = $rejectedRows.Count
    profile_coverage = $profileRows.ToArray()
    overall_comparisons = $overallComparisons.ToArray()
    outputs = [ordered]@{
        profile_coverage_csv = $profilePath
        site_comparisons_csv = $sitePath
        overall_comparisons_csv = $overallPath
        rejected_evidence_csv = $rejectedPath
    }
}
$summaryPath = Join-Path $resolvedOutputRoot 'comparison-summary.json'
Write-Utf8Text -Path $summaryPath `
    -Text ($summary | ConvertTo-Json -Depth 12)
$summary
