param(
    [ValidateSet('Debug', 'Release')]
    [string]$Flavor = 'Debug',
    [switch]$Install,
    [ValidateRange(30, 180)]
    [int]$TimeoutSeconds = 75,
    [ValidateSet('169.254.0.1')]
    [string]$DeviceHost = '169.254.0.1',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk',
    [string]$RestoreDName =
        'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$isDebug = $Flavor -eq 'Debug'
$barName = if ($isDebug) {
    'BB10Browser44-E22-OpenMAX-EGL-Debug.bar'
} else {
    'BB10Browser44-E22-OpenMAX-EGL-Release.bar'
}
$applicationId = if ($isDebug) {
    'com.example.BB10Browser44E22Debug'
} else {
    'com.example.BB10Browser44E22Release'
}
$logPath = if ($isDebug) {
    '/accounts/1000/shared/misc/BB10Browser44/e22-openmax-egl-debug.log'
} else {
    '/accounts/1000/shared/misc/BB10Browser44/e22-openmax-egl-release.log'
}
$bar = Join-Path $root $barName
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "root@$DeviceHost"
$remotePayload = '/var/tmp/bb10browser44-e22-launch.pps'
$localPayload = Join-Path $root '.device\e22-launch.pps'

foreach ($required in @($bar, $plink, $pscp, $KeyPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing E22 run input: $required"
    }
}

. C:\bb10dev\_scripts\bb10-env.ps1
$manifest = @(& blackberry-nativepackager -listManifest $bar)
if ($LASTEXITCODE -ne 0) { throw 'Could not read E22 BAR identity' }
$manifestText = $manifest -join "`n"
$packageIdMatch = [regex]::Match($manifestText,
    '(?m)^Package-Id:\s*(\S+)\s*$')
if (-not $packageIdMatch.Success) { throw 'E22 Package-Id is missing' }
$dname = "$applicationId.$($packageIdMatch.Groups[1].Value)"

if ($Install) {
    & (Join-Path $PSScriptRoot 'Install-Rooted.ps1') -BarRel $barName `
        -DeviceHost $DeviceHost -PuttyDir $PuttyDir -KeyPath $KeyPath
    if ($LASTEXITCODE -ne 0) { throw 'E22 rooted install failed' }
}

New-Item -ItemType Directory -Force (Split-Path $localPayload -Parent) |
    Out-Null
$requestId = "bb10browser44-e22-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"
$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$dname`"}`nid::$requestId`n"
[IO.File]::WriteAllText($localPayload, $payload, [Text.Encoding]::ASCII)
& $pscp -batch -scp -i $KeyPath $localPayload "${target}:$remotePayload"
if ($LASTEXITCODE -ne 0) { throw 'Could not upload E22 launch request' }

$prepare = "if [ -f $logPath ]; then mv $logPath $logPath.previous; fi; " +
    "cat $remotePayload > /pps/system/navigator/control"
& $plink -batch -ssh $target -i $KeyPath $prepare
if ($LASTEXITCODE -ne 0) { throw 'Could not launch E22 probe' }

$watch = [Diagnostics.Stopwatch]::StartNew()
$result = ''
do {
    Start-Sleep -Seconds 2
    $lines = @(& $plink -batch -ssh $target -i $KeyPath `
        "if [ -f $logPath ]; then tail -120 $logPath; else echo E22_LOG_PENDING; fi")
    if ($LASTEXITCODE -ne 0) { throw 'Could not collect E22 device log' }
    $result = $lines -join "`n"
    if ($result -match '(?m)^E22_PROBE_RESULT\s+' -or
        $result -match '(?m)^E22_REALIZE_WATCHDOG\s+') { break }
} while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
$watch.Stop()
$result | Write-Output

if ($RestoreDName) {
    $restorePayload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$RestoreDName`"}`nid::bb10browser44-e22-restore-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())`n"
    [IO.File]::WriteAllText($localPayload, $restorePayload,
        [Text.Encoding]::ASCII)
    & $pscp -batch -scp -i $KeyPath $localPayload "${target}:$remotePayload" |
        Out-Null
    if ($LASTEXITCODE -eq 0) {
        & $plink -batch -ssh $target -i $KeyPath `
            "cat $remotePayload > /pps/system/navigator/control" | Out-Null
    }
}

if ($result -notmatch '(?m)^E22_PROBE_RESULT\s+') {
    if ($result -match '(?m)^E22_REALIZE_WATCHDOG\s+') {
        throw 'E22 buffer-queue synchronous Realize hit its 12-second watchdog'
    }
    throw "E22 probe timed out after $TimeoutSeconds seconds"
}
if ($result -notmatch '(?m)^E22_PROBE_RESULT status=pass\s+') {
    throw 'E22 probe completed with a failing result'
}
"E22_DEVICE_VALIDATION_OK flavor=$Flavor dname=$dname seconds=$([math]::Round($watch.Elapsed.TotalSeconds, 1))" |
    Write-Output
