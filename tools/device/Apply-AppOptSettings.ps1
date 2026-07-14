param(
    [string]$Device = '169.254.0.1',
    [ValidateSet('appopt', 'fbo-diagnostic', 'p0-benchmark', 'p1-optimized')]
    [string]$Profile = 'appopt'
)

$ErrorActionPreference = 'Stop'
$settings = Join-Path $PSScriptRoot "$Profile-settings"
$remote = '/accounts/1000/shared/misc/BB10Browser44'
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$pscp = 'C:\bb10dev\bb10ssh\putty\PSCP.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'

foreach ($required in @($settings, $plink, $pscp, $key)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}

& $plink -batch -ssh "root@$Device" -i $key "mkdir -p $remote"
if ($LASTEXITCODE -ne 0) { throw 'Could not create the BB10Browser44 settings directory' }

Get-ChildItem -LiteralPath $settings -File | Sort-Object Name | ForEach-Object {
    & $pscp -batch -scp -i $key $_.FullName "root@${Device}:$remote/$($_.Name)"
    if ($LASTEXITCODE -ne 0) { throw "Could not upload setting: $($_.Name)" }
}

& $plink -batch -ssh "root@$Device" -i $key "ls -la $remote"
if ($LASTEXITCODE -ne 0) { throw 'Could not verify BB10Browser44 settings' }

"BB10BROWSER44_SETTINGS_OK profile=$Profile source=$settings remote=$remote"
