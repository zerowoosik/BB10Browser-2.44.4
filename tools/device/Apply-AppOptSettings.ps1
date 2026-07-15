param(
    [string]$Device = '169.254.0.1',
    [ValidateSet('appopt', 'fbo-diagnostic', 'p0-benchmark', 'p1-optimized',
        'p2-memory-observe', 'p3-network-host8', 'p3-network-8x32',
        'p3-memory-cache-64',
        'p3-combined-8x32-cache64', 'touch-response-candidate',
        'scroll-diag-baseline', 'scroll-diag-drain16', 'scroll-diag-band128',
        'scroll-diag-loading33', 'scroll-diag-prepaint2', 'scroll-diag-gpuram', 'feel-classic-drain16', 'feel-p1-drain16', 'feel-p1-v2', 'feel-p1-layer-v5', 'feel-p1-layer-v6')]
    [string]$Profile = 'appopt'
)

$ErrorActionPreference = 'Stop'
$settings = Join-Path $PSScriptRoot "profiles\$Profile.conf"
$remote = '/accounts/1000/shared/misc/BB10Browser44'
$remoteSettings = "$remote/settings.conf"
$remoteTemporary = "$remote/settings.conf.new"
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$pscp = 'C:\bb10dev\bb10ssh\putty\PSCP.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'

foreach ($required in @($settings, $plink, $pscp, $key)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}

& $plink -batch -ssh "root@$Device" -i $key "mkdir -p $remote; rm -f $remoteTemporary"
if ($LASTEXITCODE -ne 0) { throw 'Could not create the BB10Browser44 settings directory' }

& $pscp -batch -scp -i $key $settings "root@${Device}:$remoteTemporary"
if ($LASTEXITCODE -ne 0) { throw "Could not upload consolidated settings: $settings" }

& $plink -batch -ssh "root@$Device" -i $key "chmod 644 $remoteTemporary; mv $remoteTemporary $remoteSettings; rm -f $remote/*.txt; sync; echo SETTINGS_FILE:$remoteSettings; wc -c $remoteSettings; sed -n '1,240p' $remoteSettings"
if ($LASTEXITCODE -ne 0) { throw 'Could not verify BB10Browser44 settings' }

$settingsSha = (Get-FileHash -Algorithm SHA256 $settings).Hash.ToLowerInvariant()
"BB10BROWSER44_SETTINGS_OK profile=$Profile source=$settings remote=$remoteSettings sha256=$settingsSha restart_required=1"
