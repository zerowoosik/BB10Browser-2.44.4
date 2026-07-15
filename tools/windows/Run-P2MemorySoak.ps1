param(
    [ValidateRange(1, 120)]
    [int]$DurationMinutes = 10,
    [ValidateRange(5, 300)]
    [int]$PollSeconds = 10,
    [ValidatePattern('^[A-Za-z0-9_.-]+$')]
    [string]$ResultSet = 'p2-memory-r3',
    [string]$DName = 'com.example.BB10Browser44.testRel_10Browser44d41af1d8',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$settings = Join-Path $root 'tools\device\profiles\p2-memory-observe.conf'
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$remoteSettingsDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteLaunch = '/var/tmp/bb10browser44-p2-soak-launch.pps'
$sessionStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$resultDir = Join-Path $root "device-results\$ResultSet\$sessionStamp"
$samplePath = Join-Path $resultDir 'samples.log'
$childPath = Join-Path $resultDir 'child-stderr.log'

foreach ($required in @($settings, $plink, $pscp, $KeyPath)) {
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

trap {
    try {
        Invoke-Device "slay BB10Browser44 >/dev/null 2>&1" -AllowFailure | Out-Null
    }
    catch { }
    throw
}

Invoke-Device "mkdir -p $remoteSettingsDir" | Out-Null
& $pscp -batch -scp -i $KeyPath $settings "${target}:$remoteSettingsDir/settings.conf.new" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not upload P2 consolidated settings' }
Invoke-Device "chmod 644 $remoteSettingsDir/settings.conf.new; mv $remoteSettingsDir/settings.conf.new $remoteSettingsDir/settings.conf; rm -f $remoteSettingsDir/*.txt; sync" | Out-Null

$launchLocal = Join-Path $resultDir 'launch.pps'
$requestId = "bb10browser44-p2-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"
$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::$requestId`n"
[IO.File]::WriteAllText($launchLocal, $payload, [Text.Encoding]::ASCII)
& $pscp -batch -scp -i $KeyPath $launchLocal "${target}:$remoteLaunch" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not upload P2 launch request' }

Invoke-Device "slay BB10Browser44 >/dev/null 2>&1; sleep 2; rm -f /dev/shmem/wpe-child-*.stderr.log /dev/shmem/wpe-child-*.stdout.log" -AllowFailure | Out-Null
Invoke-Device "cat $remoteLaunch > /pps/system/navigator/control" | Out-Null

$deadline = (Get-Date).AddMinutes($DurationMinutes)
$sample = 0
$aliveSamples = 0
while ((Get-Date) -lt $deadline) {
    Start-Sleep -Seconds $PollSeconds
    $sample++
    $stamp = [DateTimeOffset]::Now.ToString('o')
    $snapshot = Invoke-Device "pidin ar; echo PROC_MEMINFO; cat /proc/meminfo 2>/dev/null" -AllowFailure
    if ($snapshot -match 'BB10Browser44') { $aliveSamples++ }
    Add-Content -Encoding ASCII $samplePath "===== sample=$sample time=$stamp ====="
    Add-Content -Encoding ASCII $samplePath $snapshot
}

$child = @(Invoke-Device "cat /dev/shmem/wpe-child-*.stderr.log 2>/dev/null" -AllowFailure)
if ($child.Count -gt 0) {
    [IO.File]::WriteAllLines($childPath, [string[]]$child, [Text.Encoding]::ASCII)
}
else {
    [IO.File]::WriteAllText($childPath, '', [Text.Encoding]::ASCII)
}
$memorySamples = @($child | Where-Object { $_ -like '*BB10_WPE2444_QNX_MEMORY_PRESSURE_P2 sample*' })
$positiveSamples = @($memorySamples | Where-Object { $_ -match 'footprint_mb=([1-9][0-9]*)' })
$killEnabledSamples = @($memorySamples | Where-Object { $_ -match 'kill_enabled=1' })
$finalAlive = (Invoke-Device "pidin ar" -AllowFailure) -match 'BB10Browser44'

$summary = [pscustomobject]@{
    duration_minutes = $DurationMinutes
    poll_seconds = $PollSeconds
    samples = $sample
    alive_samples = $aliveSamples
    final_alive = [bool]$finalAlive
    memory_trace_samples = $memorySamples.Count
    positive_footprint_samples = $positiveSamples.Count
    kill_enabled_samples = $killEnabledSamples.Count
    settings_sha256 = (Get-FileHash -Algorithm SHA256 $settings).Hash.ToLowerInvariant()
    result_set = $ResultSet
    result_dir = "$resultDir"
}
$summary | ConvertTo-Json | Set-Content -Encoding ASCII (Join-Path $resultDir 'summary.json')
$summary | ConvertTo-Json -Compress | Write-Output

Invoke-Device "slay BB10Browser44 >/dev/null 2>&1" -AllowFailure | Out-Null
if (-not $finalAlive -or $aliveSamples -ne $sample -or
        $memorySamples.Count -lt 1 -or $positiveSamples.Count -lt 1 -or
        $killEnabledSamples.Count -ne 0) {
    exit 2
}
"P2_MEMORY_SOAK_OK result=$resultDir samples=$sample trace_samples=$($memorySamples.Count)"
