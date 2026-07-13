param(
    [ValidateSet(30, 60)]
    [int]$FramesPerSecond = 30,
    [string]$Device = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
$remoteDir = '/accounts/1000/shared/misc/BB10Browser44'
$activeFile = "$remoteDir/active-frame-ms.txt"
$loadingFile = "$remoteDir/loading-frame-ms.txt"
$allFile = "$remoteDir/all-frame-ms.txt"
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'
$frameMs = if ($FramesPerSecond -eq 60) { 16 } else { 33 }

foreach ($required in @($plink, $key)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}

$command = "mkdir -p $remoteDir; " +
    "echo '$frameMs' > $activeFile; echo '$frameMs' > $loadingFile; echo off > $allFile; " +
    "active=`$(cat $activeFile); loading=`$(cat $loadingFile); all=`$(cat $allFile); " +
    "echo FRAME_RATE_FPS:$FramesPerSecond ACTIVE_MS:`$active LOADING_MS:`$loading ALL_OVERRIDE:`$all; " +
    "test x`$active = x$frameMs -a x`$loading = x$frameMs -a x`$all = xoff; rc=`$?; sync; exit `$rc"
& $plink -batch -ssh "root@$Device" -i $key $command
if ($LASTEXITCODE -ne 0) { throw 'Could not update the frame-rate knobs' }

"BB10BROWSER44_FRAME_RATE_OK fps=$FramesPerSecond frame_ms=$frameMs restart_required=0"
