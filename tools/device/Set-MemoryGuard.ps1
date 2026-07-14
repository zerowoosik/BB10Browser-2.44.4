param(
    [ValidateSet(300, 350, 400, 500)]
    [int]$Megabytes = 400,
    [string]$Device = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SettingsFile.ps1')
Set-BB10Browser44ConsolidatedSettings -Device $Device -Values @{
    'mem-guard' = $Megabytes
}

"BB10BROWSER44_MEM_GUARD_OK mb=$Megabytes restart_required=1"
