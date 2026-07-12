param(
    [string]$BarRel = 'BB10Browser44-WPE2444-Device-Debug.bar',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$bar = Join-Path $root $BarRel
$barName = Split-Path $bar -Leaf
$remoteBar = "/var/android/$barName"
$jobPath = "/pps/system/installer/upd/current/job.$barName"
$target = "$DeviceUser@$DeviceHost"
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'

foreach ($required in @($bar, $plink, $pscp, $KeyPath)) {
    if (-not (Test-Path $required)) { throw "Missing required path: $required" }
}

& $plink -batch -ssh $target -i $KeyPath 'echo DEVICE_SSH_OK; date; uname -a'
if ($LASTEXITCODE -ne 0) { throw 'Device SSH check failed' }

& $pscp -batch -scp -i $KeyPath $bar "${target}:$remoteBar"
if ($LASTEXITCODE -ne 0) { throw 'BAR copy failed' }

$install = ". /base/scripts/sudtools.sh; " +
    "sud_install_package_2 -T 180 $remoteBar; " +
    "rc=`$?; echo SUD_RC:`$rc; cat $jobPath 2>/dev/null; exit `$rc"
& $plink -batch -ssh $target -i $KeyPath $install
if ($LASTEXITCODE -ne 0) { throw 'Rooted BAR install failed' }

"Installed $BarRel on $target"
