param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$SkipAppBaseBuild
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$builder = Join-Path $AppRoot (
    'tools\windows\Build-WPE2444B235QnxNativeUnderlayBars.ps1')
$arguments = @{
    BuildFlavor = $BuildFlavor
    AppRoot = $AppRoot
    B233Root = $B233Root
    PackageBuildId = 237
    PinnedAppCommit = '655825e503dece275417167317cb29c4fb07bee6'
}
if ($SkipAppBaseBuild) {
    $arguments['SkipAppBaseBuild'] = $true
}

& $builder @arguments
