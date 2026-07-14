param(
    [ValidateSet(30, 60)]
    [int]$FramesPerSecond = 30,
    [string]$Device = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
$frameMs = if ($FramesPerSecond -eq 60) { 16 } else { 33 }

. (Join-Path $PSScriptRoot 'SettingsFile.ps1')
Set-BB10Browser44ConsolidatedSettings -Device $Device -Values @{
    'active-frame-ms' = $frameMs
    'loading-frame-ms' = $frameMs
    'all-frame-ms' = 'off'
}

"BB10BROWSER44_FRAME_RATE_OK fps=$FramesPerSecond frame_ms=$frameMs restart_required=0"
