param(
    [Parameter(Mandatory=$true)]
    [string]$BarRel,
    [int]$WaitSeconds = 55,
    [int]$RetryWaitSeconds = 35,
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$runner = Join-Path $PSScriptRoot 'Run-P0P1Benchmark.ps1'
$apply = Join-Path $root 'tools\device\Apply-AppOptSettings.ps1'
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$target = "$DeviceUser@$DeviceHost"
$sessionStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$resultDir = Join-Path $root "device-results\p3-readback\$sessionStamp"

foreach ($required in @($runner, $apply, $plink, $KeyPath, (Join-Path $root $BarRel))) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}
New-Item -ItemType Directory -Force $resultDir | Out-Null

function Invoke-Device([string]$Command, [switch]$AllowFailure) {
    $output = & $plink -batch -ssh $target -i $KeyPath $Command 2>&1
    $rc = $LASTEXITCODE
    if (-not $AllowFailure -and $rc -ne 0) {
        throw "Device command failed rc=$rc command=$Command output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
}

$checks = @(
    [pscustomobject]@{
        Name = 'host8'
        Settings = 'p3-network-host8'
        Required = @(
            'BB10_WPE2444_QNX_SOUP_TUNING_P3 max_conns=256 max_conns_per_host=8'
        )
    },
    [pscustomobject]@{
        Name = 'cache64'
        Settings = 'p3-memory-cache-64'
        Required = @(
            'BB10_WPE2444_QNX_SOUP_TUNING_P3 max_conns=256 max_conns_per_host=6',
            'BB10_WPE2444_QNX_MEMORY_CACHE_CAPACITY_P3 model=0 total_mb=64'
        )
    }
)

try {
    foreach ($check in $checks) {
        Invoke-Device 'rm -f /dev/shmem/wpe-child-*.stderr.log' -AllowFailure | Out-Null
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $runner `
            -Profile "p3-readback-$($check.Name)" -Runs 1 `
            -SettingsProfile $check.Settings -SettingsFormat consolidated `
            -JscRam 768 -RegexpJit off -Preconnect off -ContentFilter on `
            -NetworkTrace on -AllowMissingFcp -BarRel $BarRel `
            -ResultSet p3-readback -WaitSeconds $WaitSeconds `
            -RetryWaitSeconds $RetryWaitSeconds
        if ($LASTEXITCODE -ne 0) { throw "P3 readback navigation failed: $($check.Name)" }

        $child = @(Invoke-Device 'cat /dev/shmem/wpe-child-*.stderr.log 2>/dev/null' -AllowFailure)
        $logPath = Join-Path $resultDir "$($check.Name)-child-stderr.log"
        if ($child.Count -gt 0) {
            [IO.File]::WriteAllLines($logPath, [string[]]$child, [Text.Encoding]::ASCII)
        }
        else {
            [IO.File]::WriteAllText($logPath, '', [Text.Encoding]::ASCII)
        }
        $joined = $child -join "`n"
        foreach ($requiredLine in $check.Required) {
            if (-not $joined.Contains($requiredLine)) {
                throw "P3 effective-value readback missing profile=$($check.Name) value=$requiredLine log=$logPath"
            }
        }
        "P3_READBACK_OK profile=$($check.Name) log=$logPath"
    }
}
finally {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $apply `
        -Device $DeviceHost -Profile p1-optimized
    if ($LASTEXITCODE -ne 0) { Write-Warning 'Could not restore P1 settings after P3 readback' }
}

"P3_READBACK_COMPLETE result=$resultDir"
