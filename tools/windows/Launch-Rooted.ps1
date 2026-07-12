param(
    [string]$DName = 'com.example.BB10Browser44.testRel_10Browser44d41af1d8',
    [string]$ProcessName = 'BB10Browser44',
    [string]$LogPath = '/accounts/1000/shared/misc/BB10Browser44/debug.log',
    [int]$WaitSeconds = 8,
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

$statusCommand = "if pidin ar 2>/dev/null | grep $ProcessName | grep -v grep >/dev/null; " +
    "then echo PROCESS_RUNNING:$ProcessName; else echo PROCESS_NOT_RUNNING:$ProcessName; fi; " +
    "if [ -f $LogPath ]; then tail -500 $LogPath; else echo LOG_MISSING:$LogPath; fi"
$status = & $plink -batch -ssh $target -i $KeyPath $statusCommand
$statusRc = $LASTEXITCODE
$status | Write-Output
if ($statusRc -ne 0) { throw 'Device status collection failed' }

$statusText = $status -join "`n"
if ($statusText -match 'APP CRASH_SIGNAL') {
    exit 20
}
if ($statusText -match "PROCESS_RUNNING:$([regex]::Escape($ProcessName))") {
    exit 0
}
exit 21
