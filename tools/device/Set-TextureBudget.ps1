param(
    [ValidateSet(64, 80, 96, 112, 128)]
    [int]$Megabytes = 64,
    [string]$Device = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
$remoteDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteFile = "$remoteDir/texture-budget-mb.txt"
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'

foreach ($required in @($plink, $key)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}

$command = "mkdir -p $remoteDir; echo '$Megabytes' > $remoteFile; " +
    "actual=`$(cat $remoteFile); echo TEXTURE_BUDGET_MB:`$actual; " +
    "test x`$actual = x$Megabytes; rc=`$?; sync; exit `$rc"
& $plink -batch -ssh "root@$Device" -i $key $command
if ($LASTEXITCODE -ne 0) { throw 'Could not update the texture budget knob' }

"BB10BROWSER44_TEXTURE_BUDGET_OK mb=$Megabytes restart_required=1"
