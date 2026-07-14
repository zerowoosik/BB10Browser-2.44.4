param(
    [ValidateRange(1, 3)]
    [int]$PairsPerVariant = 3,
    [int]$WaitSeconds = 45,
    [int]$RetryWaitSeconds = 40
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
        Name = 'ram'
        A = @{ JscRam = 512; RegexpJit = 'off'; Preconnect = 'off'; ContentFilter = 'on' }
        B = @{ JscRam = 768; RegexpJit = 'off'; Preconnect = 'off'; ContentFilter = 'on' }
    },
    [pscustomobject]@{
        Name = 'regexp'
        A = @{ JscRam = 512; RegexpJit = 'off'; Preconnect = 'off'; ContentFilter = 'on' }
        B = @{ JscRam = 512; RegexpJit = 'on'; Preconnect = 'off'; ContentFilter = 'on' }
    },
    [pscustomobject]@{
        Name = 'preconnect'
        A = @{ JscRam = 512; RegexpJit = 'off'; Preconnect = 'off'; ContentFilter = 'on' }
        B = @{ JscRam = 512; RegexpJit = 'off'; Preconnect = 'naver'; ContentFilter = 'on' }
    },
    [pscustomobject]@{
        Name = 'filter'
        A = @{ JscRam = 512; RegexpJit = 'off'; Preconnect = 'off'; ContentFilter = 'on' }
        B = @{ JscRam = 512; RegexpJit = 'off'; Preconnect = 'off'; ContentFilter = 'off' }
    }
)

$failures = @()
foreach ($experiment in $experiments) {
    $ordinal = @{ A = 0; B = 0 }
    foreach ($side in $sequence) {
        $ordinal[$side]++
        $values = $experiment.$side
        $profile = "p1-$($experiment.Name)-$($side.ToLowerInvariant())$($ordinal[$side])"
        $arguments = @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $runner,
            '-Profile', $profile, '-Runs', '1',
            '-JscRam', "$($values.JscRam)",
            '-RegexpJit', "$($values.RegexpJit)",
            '-Preconnect', "$($values.Preconnect)",
            '-ContentFilter', "$($values.ContentFilter)",
            '-WaitSeconds', "$WaitSeconds",
            '-RetryWaitSeconds', "$RetryWaitSeconds"
        )
        "P0P1_MATRIX_START experiment=$($experiment.Name) side=$side profile=$profile"
        & powershell.exe @arguments
        $rc = $LASTEXITCODE
        "P0P1_MATRIX_END experiment=$($experiment.Name) side=$side profile=$profile rc=$rc"
        if ($rc -ne 0) { $failures += $profile }
    }
}

if ($failures.Count -gt 0) {
    throw "Matrix has invalid runs: $($failures -join ',')"
}
"P0P1_MATRIX_OK pairs=$PairsPerVariant experiments=$($experiments.Count)"
