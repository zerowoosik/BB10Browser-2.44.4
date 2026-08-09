param(
    [string]$Name = 'b231-r8-openmax-320x240-30',
    [ValidatePattern('^[A-Za-z0-9_.-]+[.]mp4$')]
    [string]$FixtureName = 'webkit-test-av-320x240-30.mp4',
    [ValidateRange(20, 120)]
    [int]$WaitSeconds = 20,
    [ValidateSet('finish', 'flush', 'none')]
    [string]$FrameSync = 'flush',
    [ValidateRange(0, 16)]
    [int]$GpuFence = 2,
    [ValidateRange(0, 30)]
    [int]$GpuDirectScrollFence = 8,
    [string]$HarnessRoot = 'C:\bb10dev\BB10Browser44-E23'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$StartUrl =
    'http://127.0.0.1:18223/e23-standard-video-test.html?src=' +
    $FixtureName + '&typed=1&teardown=1'
$siteTest = Join-Path $HarnessRoot 'tools\windows\Run-WPE2444SiteTest.ps1'
if (-not (Test-Path -LiteralPath $siteTest -PathType Leaf)) {
    throw "Missing site-test harness: $siteTest"
}
$overrides = @{
    'gpu-fence' = [string]$GpuFence
    'gpu-direct-scroll-fence' = [string]$GpuDirectScrollFence
    'media-video-frame-ms' = '16'
    'media-video-max-lateness-ms' = '250'
    'media-openmax-frame-sync' = $FrameSync
    'media-openmax-player-repaint' = 'off'
    'media-openmax-compositor-pump' = 'guarded'
    'media-openmax-clock-mode' = 'pts'
    'media-openmax-poll-ms' = '4'
    'media-openmax-position-period-ms' = '0'
    'media-openmax-window-mode' = 'grouped'
}

& $siteTest -Name $Name -StartUrl $StartUrl -ExpectedHost '127.0.0.1' `
    -AllowLoopbackHttp `
    -Mode compat-js -Ua safari -DomProbe off -CapabilityProbe off `
    -TelegramWorkerStorageProbe off -WaitSeconds $WaitSeconds `
    -SettingOverrides $overrides -NoDeviceDeletion `
    -PreserveDeviceArtifacts -LeaveAppRunning
if (-not $?) { throw 'B231 R8 fixture run failed' }
