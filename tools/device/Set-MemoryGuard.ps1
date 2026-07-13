param(
    [ValidateSet(300, 350, 400, 500)]
    [int]$Megabytes = 400,
    [string]$Device = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
$remoteDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteFile = "$remoteDir/mem-guard.txt"
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'

foreach ($required in @($plink, $key)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}

$command = "mkdir -p $remoteDir; echo '$Megabytes' > $remoteFile; " +
    "actual=`$(cat $remoteFile); echo MEM_GUARD_MB:`$actual; " +
    "test x`$actual = x$Megabytes; rc=`$?; sync; exit `$rc"
& $plink -batch -ssh "root@$Device" -i $key $command
if ($LASTEXITCODE -ne 0) { throw 'Could not update the free-memory guard knob' }

"BB10BROWSER44_MEM_GUARD_OK mb=$Megabytes restart_required=1"
