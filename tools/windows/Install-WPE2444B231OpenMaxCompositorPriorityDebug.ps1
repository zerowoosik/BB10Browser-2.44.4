param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$barRel =
    'BB10Browser44-WPE2444-B231-E23OpenMaxCompositorPriorityR8-Debug-Rooted.bar'
$bar = Join-Path $AppRoot $barRel
$provenancePath = "$bar.provenance.json"
$debugDName =
    'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b'
$releaseDName =
    'com.example.BB10Browser44.testRel_10Browser44d41af1d8'
$deviceRoot = '/accounts/1000/shared/misc/BB10Browser44'
$target = 'root@169.254.0.1'
$putty = 'C:\bb10dev\bb10ssh\putty'
$key = 'C:\bb10dev\bb10ssh\private.ppk'
$plink = Join-Path $putty 'PLINK.EXE'
$pscp = Join-Path $putty 'PSCP.EXE'
$install = Join-Path $AppRoot 'tools\windows\Install-Rooted.ps1'
$launch = Join-Path $AppRoot 'tools\windows\Launch-Rooted.ps1'
$expectedBarSha256 =
    'ba2d48bcf54ad9b1c0b5f361dc958990775077d8c3ac80e70d4c5769fceb3754'
$expectedSettingsSha256 =
    '4a1f8d8b85ea52a0e247debcb295c29b428da23e59bb2a18323a39f47b4a6304'
$expectedEngineSha256 =
    '286ea6e7821ece01aa0e99a6c662c5d7eb94c05c18742316051533d3621189c1'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Get-DNameProcesses {
    param([Parameter(Mandatory = $true)][string]$DName)
    $rows = @(& $plink -batch -ssh $target -i $key 'pidin ar 2>/dev/null')
    if ($LASTEXITCODE -ne 0) { throw 'Device process collection failed' }
    $prefix = "/apps/$DName/native/"
    $processRows = @()
    foreach ($line in $rows) {
        if ($line -notmatch '^\s*(\d+)\s+(\S+)') { continue }
        $pidText = $Matches[1]
        $image = $Matches[2]
        if ($image -eq $DName -or
                $image.StartsWith($prefix, [StringComparison]::Ordinal)) {
            $processRows += [pscustomobject]@{
                Pid = [int]$pidText
                Image = $image
                Line = "$line"
            }
        }
    }
    return $processRows
}

function Stop-DNameGracefully {
    param([Parameter(Mandatory = $true)][string]$DName)
    $processes = @(Get-DNameProcesses $DName)
    if ($processes.Count -eq 0) { return }
    $entries = @($processes | Where-Object { $_.Image -eq $DName })
    if ($entries.Count -ne 1) {
        throw "Expected one exact UI entry before install: $($processes.Line -join ' | ')"
    }
    & $plink -batch -ssh $target -i $key `
        "kill -TERM $($entries[0].Pid) >/dev/null 2>&1"
    if ($LASTEXITCODE -ne 0) {
        throw "Graceful UI TERM failed: $DName"
    }
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 250
        $remaining = @(Get-DNameProcesses $DName)
    } while ($remaining.Count -gt 0 -and $watch.Elapsed.TotalSeconds -lt 15)
    if ($remaining.Count -ne 0) {
        throw "UI shutdown timed out; refusing forced termination: $($remaining.Line -join ' | ')"
    }
}

foreach ($required in @(
    $bar, $provenancePath, $plink, $pscp, $key, $install, $launch
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B231 Debug install input: $required"
    }
}
$provenance = Get-Content -Raw -LiteralPath $provenancePath | ConvertFrom-Json
$barSha256 = Get-LowerSha256 $bar
$staging = "$($provenance.staging_dir)"
$settings = Join-Path $staging 'data\settings.conf'
if ($barSha256 -cne $expectedBarSha256 -or
        "$($provenance.bar_sha256)" -cne $expectedBarSha256 -or
        "$($provenance.schema)" -cne
            'wpe2444-e23-openmax-compositor-priority-bar-v8' -or
        "$($provenance.status)" -cne 'pass' -or
        [int]$provenance.build_id -ne 231 -or
        "$($provenance.build_flavor)" -cne 'Debug' -or
        "$($provenance.settings_sha256)" -cne $expectedSettingsSha256 -or
        "$($provenance.engine_sha256)" -cne $expectedEngineSha256 -or
        "$($provenance.e23_compositor_update_timer_priority)" -cne '-10' -or
        "$($provenance.e23_priority_scope)" -cne 'platform-layer-update' -or
        "$($provenance.e23_app_default_player_repaint)" -cne 'off' -or
        "$($provenance.e23_app_default_compositor_pump)" -cne 'guarded' -or
        [int]$provenance.media_video_max_lateness_ms -ne 250) {
    throw 'B231 Debug BAR provenance does not authorize installation'
}
if ([string]::IsNullOrWhiteSpace($staging) -or
        -not (Test-Path -LiteralPath $settings -PathType Leaf) -or
        (Get-LowerSha256 $settings) -cne $expectedSettingsSha256) {
    throw 'B231 final settings source is unavailable or does not match the BAR'
}
$settingsText = Get-Content -Raw -LiteralPath $settings
foreach ($requiredRow in @(
    'keep-awake=on',
    'app-diagnostics=off',
    'dom-probe=off',
    'live-benchmark-control=off',
    'start-url=https://m.naver.com/',
    'test-auto-start-url=off',
    'startup-timing=off',
    'touch-tap-mode=wpe-touch',
    'media-video-frame-pacing=on',
    'media-video-frame-ms=16',
    'media-video-frame-coalescing=off',
    'media-video-max-lateness-ms=250',
    'media-video-codec-policy=h264-only',
    'media-openmax-frame-sync=flush',
    'media-openmax-player-repaint=off',
    'media-openmax-compositor-pump=guarded',
    'media-openmax-clock-mode=pts',
    'media-openmax-poll-ms=4',
    'media-openmax-position-period-ms=0',
    'media-openmax-window-mode=grouped',
    'jsc-llint-ics=off'
)) {
    if ([Regex]::Matches(
            $settingsText,
            "(?m)^$([Regex]::Escape($requiredRow))\r?$").Count -ne 1) {
        throw "B231 production setting is missing or duplicated: $requiredRow"
    }
}

& $plink -batch -ssh $target -i $key `
    "echo B231_DEVICE_PREINSTALL; pidin ar 2>/dev/null | grep -E 'BB10Browser44|WPEWebProcess|WPENetworkProcess' || true; cat /pps/services/backlight/display0/state 2>/dev/null | grep CurrentBrightness || true; df -h /accounts 2>/dev/null || true"
if ($LASTEXITCODE -ne 0) { throw 'Device preinstall check failed' }

$backupRoot = Join-Path $AppRoot '.device\backups'
New-Item -ItemType Directory -Path $backupRoot -Force | Out-Null
$backupPath = Join-Path $backupRoot (
    'B231-preinstall-settings-' +
    [DateTime]::Now.ToString('yyyyMMdd-HHmmss') + '.conf')
$deviceSettingsExists = @(& $plink -batch -ssh $target -i $key `
    "if [ -f $deviceRoot/settings.conf ]; then echo PRESENT; else echo ABSENT; fi")
if ($LASTEXITCODE -ne 0) { throw 'Device settings presence check failed' }
if ($deviceSettingsExists -contains 'PRESENT') {
    & $pscp -batch -scp -i $key `
        "${target}:$deviceRoot/settings.conf" $backupPath
    if ($LASTEXITCODE -ne 0) { throw 'Preinstall settings backup failed' }
}

Stop-DNameGracefully $releaseDName
Stop-DNameGracefully $debugDName
& $install -BarRel $barRel
if ($LASTEXITCODE -ne 0) { throw 'B231 Debug installation failed' }
& $pscp -batch -scp -i $key $settings "${target}:$deviceRoot/settings.conf"
if ($LASTEXITCODE -ne 0) { throw 'Uploading B231 production settings failed' }
& $plink -batch -ssh $target -i $key `
    "grep -Fx 'keep-awake=on' $deviceRoot/settings.conf; grep -Fx 'app-diagnostics=off' $deviceRoot/settings.conf; grep -Fx 'dom-probe=off' $deviceRoot/settings.conf; grep -Fx 'start-url=https://m.naver.com/' $deviceRoot/settings.conf; grep -Fx 'test-auto-start-url=off' $deviceRoot/settings.conf; grep -Fx 'touch-tap-mode=wpe-touch' $deviceRoot/settings.conf; grep -Fx 'media-video-frame-pacing=on' $deviceRoot/settings.conf; grep -Fx 'media-video-frame-ms=16' $deviceRoot/settings.conf; grep -Fx 'media-video-frame-coalescing=off' $deviceRoot/settings.conf; grep -Fx 'media-video-max-lateness-ms=250' $deviceRoot/settings.conf; grep -Fx 'media-video-codec-policy=h264-only' $deviceRoot/settings.conf; grep -Fx 'media-openmax-frame-sync=flush' $deviceRoot/settings.conf; grep -Fx 'media-openmax-player-repaint=off' $deviceRoot/settings.conf; grep -Fx 'media-openmax-compositor-pump=guarded' $deviceRoot/settings.conf; grep -Fx 'media-openmax-clock-mode=pts' $deviceRoot/settings.conf; grep -Fx 'media-openmax-poll-ms=4' $deviceRoot/settings.conf; grep -Fx 'media-openmax-position-period-ms=0' $deviceRoot/settings.conf; grep -Fx 'media-openmax-window-mode=grouped' $deviceRoot/settings.conf; grep -Fx 'jsc-llint-ics=off' $deviceRoot/settings.conf"
if ($LASTEXITCODE -ne 0) {
    throw 'B231 production settings device verification failed'
}

& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $launch `
    -DName $debugDName -WaitSeconds 15
if ($LASTEXITCODE -ne 0) { throw 'B231 Debug launch failed' }
$processes = @(Get-DNameProcesses $debugDName)
$entryCount = @($processes | Where-Object {
    $_.Image -eq $debugDName
}).Count
$webCount = @($processes | Where-Object {
    $_.Image -like '*WPEWebProcess.bin'
}).Count
$networkCount = @($processes | Where-Object {
    $_.Image -like '*WPENetworkProcess.bin'
}).Count
if ($entryCount -ne 1 -or $webCount -lt 1 -or $networkCount -lt 1) {
    throw "B231 UI/Web/Network liveness failed: $($processes.Line -join ' | ')"
}
$brightnessRows = @(& $plink -batch -ssh $target -i $key `
    'cat /pps/services/backlight/display0/state 2>/dev/null | grep CurrentBrightness')
if ($LASTEXITCODE -ne 0) { throw 'Post-install brightness collection failed' }
$brightnessText = $brightnessRows -join "`n"
$brightnessMatch = [Regex]::Match(
    $brightnessText, 'CurrentBrightness[^0-9]*([0-9]+(?:\.[0-9]+)?)')
if (-not $brightnessMatch.Success -or
        [double]$brightnessMatch.Groups[1].Value -le 0) {
    throw "Post-install display is not on: $brightnessText"
}

Write-Output (
    "E23_B231_R8_DEBUG_INSTALL_OK=1 bar_sha256=$barSha256 " +
    "ui=$entryCount web=$webCount network=$networkCount " +
    "brightness=$($brightnessMatch.Groups[1].Value) " +
    "settings_backup=$backupPath")
