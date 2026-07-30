param(
    [string]$BarRel = 'BB10Browser44-WPE2444-Rooted.bar',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$bar = Join-Path $root $BarRel
$barName = Split-Path $bar -Leaf
if ($barName -notmatch '^[A-Za-z0-9._-]+[.]bar$') {
    throw "Unsafe BAR filename: $barName"
}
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
    "rc=`$?; i=0; " +
    "while [ `$i -lt 60 ] && " +
    "! grep -q '^result::' $jobPath 2>/dev/null; do " +
    "sleep 2; i=`$(expr `$i + 1); done; " +
    "echo SUD_RC:`$rc; cat $jobPath 2>/dev/null; " +
    "if [ `$rc -ne 0 ]; then exit `$rc; fi; " +
    "grep -q '^result::success$' $jobPath 2>/dev/null || exit 79; " +
    "grep -q '^progress::100$' $jobPath 2>/dev/null || exit 80; " +
    "exit 0"
$oldPreference = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    $installOutput = @(& $plink -batch -ssh $target -i $KeyPath `
        $install 2>&1)
    $installRc = $LASTEXITCODE
}
finally {
    $ErrorActionPreference = $oldPreference
}
$installLines = @($installOutput | ForEach-Object { "$_" })
$installLines | Write-Output
if ($installRc -ne 0) {
    throw "Rooted BAR install failed rc=$installRc"
}
if ($installLines -notcontains 'result::success' -or
        $installLines -notcontains 'progress::100') {
    throw 'Rooted BAR install did not provide complete success evidence'
}

"Installed $BarRel on $target"
