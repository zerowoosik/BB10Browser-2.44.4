[CmdletBinding()]
param(
    [string]$LogPath = '',
    [ValidateRange(100, 60000)]
    [int]$MinimumDurationMs = 100,
    [string]$OutputJson = '',
    [switch]$SelfTest
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$marker = 'BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7'
$pattern = [regex]::new(
    [regex]::Escape($marker) +
    ' event=slow-classic-script duration_us=([0-9]+)' +
    ' source_bytes=([0-9]+) source_kind=([^ ]+)' +
    ' source_host=([^ ]+) source_path=(.*)$',
    [Text.RegularExpressions.RegexOptions]::CultureInvariant)

if ($SelfTest) {
    $lines = @(
        "[WEBKIT] $marker event=slow-classic-script duration_us=3200000 source_bytes=900000 source_kind=http source_host=m.naver.com source_path=/static/main.js",
        "[WEBKIT] $marker event=slow-classic-script duration_us=500000 source_bytes=900000 source_kind=http source_host=m.naver.com source_path=/static/main.js",
        "[WEBKIT] $marker event=slow-classic-script duration_us=200000 source_bytes=80000 source_kind=http source_host=tracker.example source_path=/t.js",
        "[WEBKIT] $marker event=slow-classic-script duration_us=150000 source_bytes=1200 source_kind=inline-or-non-http source_host=omitted source_path=omitted"
    )
    $resolvedInputs = @('self-test')
} else {
    if ([string]::IsNullOrWhiteSpace($LogPath)) {
        throw 'LogPath is required unless SelfTest is selected.'
    }
    $resolved = Resolve-Path -LiteralPath $LogPath
    if (Test-Path -LiteralPath $resolved.Path -PathType Container) {
        $resolvedInputs = @(
            Get-ChildItem -LiteralPath $resolved.Path -Recurse -File |
                Where-Object {
                    $_.Name -match '(?:child|wpe-child).*stderr.*\.log$'
                } |
                Sort-Object FullName |
                Select-Object -ExpandProperty FullName
        )
    } else {
        $resolvedInputs = @($resolved.Path)
    }
    if ($resolvedInputs.Count -eq 0) {
        throw "No WebProcess stderr logs found under: $LogPath"
    }
    $lines = foreach ($inputPath in $resolvedInputs) {
        Get-Content -LiteralPath $inputPath
    }
}

$minimumMicroseconds = [long]$MinimumDurationMs * 1000
$events = [Collections.Generic.List[object]]::new()
foreach ($line in $lines) {
    $match = $pattern.Match("$line")
    if (-not $match.Success) { continue }
    $durationMicroseconds = [long]$match.Groups[1].Value
    if ($durationMicroseconds -lt $minimumMicroseconds) { continue }
    $events.Add([pscustomobject]@{
        duration_us = $durationMicroseconds
        source_bytes = [long]$match.Groups[2].Value
        source_kind = $match.Groups[3].Value
        source_host = $match.Groups[4].Value
        source_path = $match.Groups[5].Value.Trim()
    })
}

$aggregates = @(
    $events |
        Group-Object source_kind, source_host, source_path |
        ForEach-Object {
            $groupEvents = @($_.Group)
            $totalMicroseconds = [long](
                ($groupEvents | Measure-Object duration_us -Sum).Sum)
            $maximumMicroseconds = [long](
                ($groupEvents | Measure-Object duration_us -Maximum).Maximum)
            [pscustomobject]@{
                source_kind = $groupEvents[0].source_kind
                source_host = $groupEvents[0].source_host
                source_path = $groupEvents[0].source_path
                calls = $groupEvents.Count
                total_ms = [Math]::Round($totalMicroseconds / 1000.0, 3)
                max_ms = [Math]::Round($maximumMicroseconds / 1000.0, 3)
                source_bytes_max = [long](
                    ($groupEvents |
                        Measure-Object source_bytes -Maximum).Maximum)
            }
        } |
        Sort-Object @{ Expression = 'total_ms'; Descending = $true },
            @{ Expression = 'max_ms'; Descending = $true }, source_host,
            source_path
)

$result = [ordered]@{
    schema = 'wpe2444-e7-slow-script-analysis-v1'
    marker = $marker
    minimum_duration_ms = $MinimumDurationMs
    input_count = $resolvedInputs.Count
    event_count = $events.Count
    source_count = $aggregates.Count
    sources = $aggregates
}

if ($SelfTest) {
    if ($aggregates.Count -ne 3 -or
            $aggregates[0].source_host -cne 'm.naver.com' -or
            $aggregates[0].source_path -cne '/static/main.js' -or
            $aggregates[0].calls -ne 2 -or
            $aggregates[0].total_ms -ne 3700 -or
            $aggregates[0].max_ms -ne 3200) {
        throw 'Slow-script analyzer self-test aggregate mismatch.'
    }
    Write-Output 'WPE2444_SLOW_SCRIPT_ANALYZER_SELF_TEST=pass'
}

$json = $result | ConvertTo-Json -Depth 6
if (-not [string]::IsNullOrWhiteSpace($OutputJson)) {
    $outputPath = [IO.Path]::GetFullPath($OutputJson)
    [IO.File]::WriteAllText($outputPath, $json, [Text.Encoding]::UTF8)
    Write-Output "OUTPUT_JSON=$outputPath"
} else {
    Write-Output $json
}
