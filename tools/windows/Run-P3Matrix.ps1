param(
    [Parameter(Mandatory=$true)]
    [string]$BarRel,
    [ValidateRange(1, 3)]
    [int]$PairsPerVariant = 2,
    [int]$WaitSeconds = 45,
    [int]$RetryWaitSeconds = 40,
    [string]$ResultSet = 'p3-matrix'
)

$ErrorActionPreference = 'Stop'
$runner = Join-Path $PSScriptRoot 'Run-P0P1Benchmark.ps1'
if (-not (Test-Path $runner)) { throw "Runner not found: $runner" }

$sequence = switch ($PairsPerVariant) {
    1 { @('A', 'B') }
    2 { @('A', 'B', 'B', 'A') }
    3 { @('A', 'B', 'B', 'A', 'A', 'B') }
}
$experiments = @(
    [pscustomobject]@{
        Name = 'soup-host8'
        A = 'p1-optimized'
        B = 'p3-network-host8'
    },
    [pscustomobject]@{
        Name = 'ram-cache64'
        A = 'p1-optimized'
        B = 'p3-memory-cache-64'
    }
)

$failures = @()
foreach ($experiment in $experiments) {
    $ordinal = @{ A = 0; B = 0 }
    foreach ($side in $sequence) {
        $ordinal[$side]++
        $settingsProfile = $experiment.$side
        $profile = "p3-$($experiment.Name)-$($side.ToLowerInvariant())$($ordinal[$side])"
        $arguments = @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner,
            '-Profile', $profile, '-Runs', '1',
            '-SettingsProfile', $settingsProfile,
            '-JscRam', '768', '-RegexpJit', 'off',
            '-Preconnect', 'off', '-ContentFilter', 'on',
            '-NetworkTrace', 'off',
            '-AllowMissingFcp',
            '-BarRel', $BarRel,
            '-ResultSet', $ResultSet,
            '-WaitSeconds', "$WaitSeconds",
            '-RetryWaitSeconds', "$RetryWaitSeconds"
        )
        "P3_MATRIX_START experiment=$($experiment.Name) side=$side profile=$profile settings=$settingsProfile"
        & powershell.exe @arguments
        $rc = $LASTEXITCODE
        "P3_MATRIX_END experiment=$($experiment.Name) side=$side profile=$profile rc=$rc"
        if ($rc -ne 0) { $failures += $profile }
    }
}

if ($failures.Count -gt 0) {
    throw "P3 matrix has invalid runs: $($failures -join ',')"
}
"P3_MATRIX_OK pairs=$PairsPerVariant experiments=$($experiments.Count)"
