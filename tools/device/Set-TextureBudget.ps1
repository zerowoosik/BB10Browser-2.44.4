param(
    [ValidateSet(64, 80, 96, 112, 128)]
    [int]$Megabytes = 64,
    [string]$Device = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'SettingsFile.ps1')
Set-BB10Browser44ConsolidatedSettings -Device $Device -Values @{
    'texture-budget-mb' = $Megabytes
}

"BB10BROWSER44_TEXTURE_BUDGET_OK mb=$Megabytes restart_required=1"
