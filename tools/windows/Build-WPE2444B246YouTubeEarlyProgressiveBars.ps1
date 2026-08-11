param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$SkipAppBaseBuild
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$builder = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B244QnxMediaRendererRecreateBars.ps1'
if (-not (Test-Path -LiteralPath $builder -PathType Leaf)) {
    throw "Missing B246 parent packager: $builder"
}

$arguments = @{
    BuildFlavor = $BuildFlavor
    AppRoot = $AppRoot
    B233Root = $B233Root
    PackageBuildId = 246
    PinnedAppCommit = '8f0dd65a1955d86f5f093a4f9e66910ac3c203ac'
    ExpectedSettingsSha256 =
        '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c'
    ExpectedSettingsBytes = 4803
}
if ($SkipAppBaseBuild) {
    $arguments.SkipAppBaseBuild = $true
}

& $builder @arguments
if (-not $?) {
    throw 'B246 YouTube early progressive BAR build failed'
}
