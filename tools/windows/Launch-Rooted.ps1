param(
    [ValidatePattern('^[A-Za-z0-9._-]+$')]
    [string]$DName = 'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b',
    [string]$LogPath = '/accounts/1000/shared/misc/BB10Browser44/debug.log',
    [int]$WaitSeconds = 8,
    [switch]$StopAfterWait,
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$deviceDir = Join-Path $root '.device'
$payloadPath = Join-Path $deviceDir 'launch.pps'
$remotePayload = '/var/tmp/bb10browser44-launch.pps'
$target = "$DeviceUser@$DeviceHost"
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$requestId = "bb10browser44-codex-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"

function Get-DNameProcesses {
    $rows = @(& $plink -batch -ssh $target -i $KeyPath 'pidin ar 2>/dev/null')
    if ($LASTEXITCODE -ne 0) { throw 'Device process collection failed' }

    $prefix = "/apps/$DName/native/"
    $processRows = @()
    foreach ($line in $rows) {
        if ($line -notmatch '^\s*(\d+)\s+(\S+)') { continue }
        $pidText = $Matches[1]
        $image = $Matches[2]
        if ($image -ne $DName -and
                -not $image.StartsWith($prefix,
                    [StringComparison]::Ordinal)) {
            continue
        }
        $processRows += [pscustomobject]@{
            Pid = [int]$pidText
            Image = $image
            Line = $line
        }
    }
    return $processRows
}

function Stop-DNameGracefully {
    $processes = @(Get-DNameProcesses)
    if ($processes.Count -eq 0) { return }

    $entries = @($processes | Where-Object { $_.Image -eq $DName })
    if ($entries.Count -eq 0) {
        throw "Orphaned dname children found; refusing forced cleanup: $($processes.Line -join ' | ')"
    }
    foreach ($entry in $entries) {
        & $plink -batch -ssh $target -i $KeyPath `
            "kill -TERM $($entry.Pid) >/dev/null 2>&1"
        if ($LASTEXITCODE -ne 0) {
            throw "Graceful TERM failed for exact dname pid=$($entry.Pid)"
        }
    }

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 250
        $remaining = @(Get-DNameProcesses)
    } while ($remaining.Count -gt 0 -and $watch.Elapsed.TotalSeconds -lt 15)
    $watch.Stop()
    if ($remaining.Count -gt 0) {
        throw "Graceful dname cleanup timed out; refusing forced termination: $($remaining.Line -join ' | ')"
    }
    "PROCESS_STOPPED:$DName" | Write-Output
}

foreach ($required in @($plink, $pscp, $KeyPath)) {
    if (-not (Test-Path $required)) { throw "Missing required path: $required" }
}

New-Item -ItemType Directory -Force $deviceDir | Out-Null
$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::$requestId`n"
[IO.File]::WriteAllText($payloadPath, $payload, [Text.Encoding]::ASCII)

& $plink -batch -ssh $target -i $KeyPath 'echo DEVICE_SSH_OK; date'
if ($LASTEXITCODE -ne 0) { throw 'Device SSH check failed' }

& $pscp -batch -scp -i $KeyPath $payloadPath "${target}:$remotePayload"
if ($LASTEXITCODE -ne 0) { throw 'Navigator launch payload copy failed' }

$previousLog = "$LogPath.previous"
$launch = "if [ -f $LogPath ]; then mv $LogPath $previousLog; fi; " +
    "cat $remotePayload > /pps/system/navigator/control"
& $plink -batch -ssh $target -i $KeyPath $launch
if ($LASTEXITCODE -ne 0) { throw 'Navigator launch request failed' }

Start-Sleep -Seconds $WaitSeconds

$statusCommand = "if pidin ar 2>/dev/null | " +
    "awk -v target='$DName' '`$2 == target { found=1 } END { exit !found }'; " +
    "then echo PROCESS_RUNNING:$DName; else echo PROCESS_NOT_RUNNING:$DName; fi; " +
    "if [ -f $LogPath ]; then tail -500 $LogPath; else echo LOG_MISSING:$LogPath; fi"
$status = & $plink -batch -ssh $target -i $KeyPath $statusCommand
$statusRc = $LASTEXITCODE
$status | Write-Output
if ($statusRc -ne 0) { throw 'Device status collection failed' }

$statusText = $status -join "`n"
if ($statusText -match 'APP CRASH_SIGNAL') {
    exit 20
}
if ($statusText -match "PROCESS_RUNNING:$([regex]::Escape($DName))") {
    if ($StopAfterWait) { Stop-DNameGracefully }
    exit 0
}
exit 21
