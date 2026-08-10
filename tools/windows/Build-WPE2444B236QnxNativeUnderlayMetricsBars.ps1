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
    PackageBuildId = 236
    PinnedAppCommit = 'a95ba749212a19a89a9e5e4e6f3786aba8cf6568'
}
if ($SkipAppBaseBuild) {
    $arguments['SkipAppBaseBuild'] = $true
}

& $builder @arguments
