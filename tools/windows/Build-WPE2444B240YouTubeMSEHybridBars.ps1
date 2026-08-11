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
    PackageBuildId = 240
    PinnedAppCommit = '3a42efe00575b1e4dd0b389e3df86c200fe7ecf8'
    ExpectedSettingsSha256 =
        '78a495ab44798b74bcec0c2d8967cbb2db726ab9ac2261f85aa03f5b9051f650'
    ExpectedSettingsBytes = 4801
    QnxAudioPluginSourceSha256 =
        '12c76d93a4a4d4d74c7db46baf8556187abdc718e94e260e0412f48d6eb63e57'
    QnxAudioPluginSha256 =
        'bad4c5871d10e879fb76a154f88776c6ef4e248a9e4c29aea37488f6d2ba1a97'
}
if ($SkipAppBaseBuild) {
    $arguments['SkipAppBaseBuild'] = $true
}

& $builder @arguments
