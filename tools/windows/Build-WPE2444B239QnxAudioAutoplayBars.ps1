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
    PackageBuildId = 239
    PinnedAppCommit = '7750e11e2ac6319d4bd49eeea67ae31457b2b1cd'
    ExpectedSettingsSha256 =
        '826d4dbc66797fc453c614e0b64605654d568c7bb3f911c5e2e2ead5e43c63b9'
    ExpectedSettingsBytes = 4785
    QnxAudioPluginSourceSha256 =
        '12c76d93a4a4d4d74c7db46baf8556187abdc718e94e260e0412f48d6eb63e57'
    QnxAudioPluginSha256 =
        'bad4c5871d10e879fb76a154f88776c6ef4e248a9e4c29aea37488f6d2ba1a97'
}
if ($SkipAppBaseBuild) {
    $arguments['SkipAppBaseBuild'] = $true
}

& $builder @arguments
