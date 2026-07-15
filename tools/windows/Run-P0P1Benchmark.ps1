param(
    [Parameter(Mandatory = $true)]
    [string]$Profile,
    [ValidateRange(1, 20)]
    [int]$Runs = 1,
    [ValidateSet(512, 768, 1024)]
    [int]$JscRam = 768,
    [ValidateSet('off', 'on')]
    [string]$RegexpJit = 'off',
    [ValidateSet('off', 'naver')]
    [string]$Preconnect = 'off',
    [ValidateSet('off', 'on')]
    [string]$ContentFilter = 'on',
    [ValidateSet('off', 'on')]
    [string]$NetworkTrace = 'off',
    [switch]$AllowMissingFcp,
    [int]$WaitSeconds = 45,
    [int]$RetryWaitSeconds = 40,
    [ValidateSet('p0-benchmark', 'p1-optimized', 'p2-memory-observe',
        'p3-network-host8', 'p3-network-8x32', 'p3-memory-cache-64',
        'p3-combined-8x32-cache64')]
    [string]$SettingsProfile = 'p0-benchmark',
    [ValidateSet('consolidated', 'legacy-txt')]
    [string]$SettingsFormat = 'consolidated',
    [string]$ResultSet = 'p0-p3-b48',
    [string]$BarRel = 'BB10Browser44-WPE2444-B48-Release-Rooted.bar',
    [string]$DName = 'com.example.BB10Browser44.testRel_10Browser44d41af1d8',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$baseSettings = Join-Path $root "tools\device\profiles\$SettingsProfile.conf"
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$remoteSettings = '/accounts/1000/shared/misc/BB10Browser44'
$timingPath = '/dev/shmem/bb10browser44-timing.log'
$remoteLaunch = '/var/tmp/bb10browser44-p0p1-launch.pps'
$safeProfile = ($Profile -replace '[^A-Za-z0-9_.-]', '_')
$sessionStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$deviceRoot = Join-Path $root '.device'
$work = Join-Path $deviceRoot "p0p1-$safeProfile"
$safeResultSet = ($ResultSet -replace '[^A-Za-z0-9_.-]', '_')
$resultDir = Join-Path $root "device-results\$safeResultSet\$sessionStamp-$safeProfile"
$bar = Join-Path $root $BarRel
$barProvenance = "$bar.provenance.json"

foreach ($required in @($baseSettings, $plink, $pscp, $KeyPath, $bar, $barProvenance)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}
New-Item -ItemType Directory -Force $deviceRoot, $resultDir | Out-Null
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Force $work | Out-Null
$settingsFile = Join-Path $work 'settings.conf'
Copy-Item $baseSettings $settingsFile

function Set-ConfigValue([string]$Name, [string]$Value) {
    if ($Name -notmatch '^[A-Za-z0-9_.-]+$') { throw "Invalid setting key: $Name" }
    if ($Value -match '[\r\n]') { throw "Invalid multiline setting value: $Name" }
    $lines = @([IO.File]::ReadAllLines($settingsFile))
    $pattern = '^\s*' + [Regex]::Escape($Name) + '\s*='
    $replaced = $false
    for ($index = 0; $index -lt $lines.Count; $index++) {
        if ($lines[$index] -match $pattern) {
            $lines[$index] = "$Name=$Value"
            $replaced = $true
        }
    }
    if (-not $replaced) { $lines += "$Name=$Value" }
    [IO.File]::WriteAllLines($settingsFile, $lines, [Text.Encoding]::ASCII)
}

Set-ConfigValue 'jsc-ram' "$JscRam"
Set-ConfigValue 'jsc-regexp-jit' $RegexpJit
Set-ConfigValue 'preconnect' $Preconnect
Set-ConfigValue 'content-filter' $ContentFilter
Set-ConfigValue 'network-trace' $NetworkTrace
# This runner owns a lightweight, RAM-only timing profile regardless of which
# production/experiment settings file is used as its base. Heavy diagnostics
# stay off, so P3 profiles remain comparable without silently producing no
# PAGE_TIMING record.
Set-ConfigValue 'startup-timing' 'on'
Set-ConfigValue 'app-diagnostics' 'off'
Set-ConfigValue 'performance-probe' 'off'

$settingsSha = (Get-FileHash -Algorithm SHA256 $settingsFile).Hash.ToLowerInvariant()
$barSha = (Get-FileHash -Algorithm SHA256 $bar).Hash.ToLowerInvariant()
$provenance = Get-Content -Raw $barProvenance | ConvertFrom-Json
if ($provenance.bar_sha256 -ne $barSha) {
    throw "BAR provenance hash mismatch: actual=$barSha recorded=$($provenance.bar_sha256)"
}

function Invoke-Device([string]$Command, [switch]$AllowFailure) {
    $output = & $plink -batch -ssh $target -i $KeyPath $Command 2>&1
    $rc = $LASTEXITCODE
    if (-not $AllowFailure -and $rc -ne 0) {
        throw "Device command failed rc=$rc command=$Command output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
}

Invoke-Device "mkdir -p $remoteSettings" | Out-Null
if ($SettingsFormat -eq 'consolidated') {
    & $pscp -batch -scp -i $KeyPath $settingsFile "${target}:$remoteSettings/settings.conf.new" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not upload consolidated settings' }
    Invoke-Device "chmod 644 $remoteSettings/settings.conf.new; mv $remoteSettings/settings.conf.new $remoteSettings/settings.conf; rm -f $remoteSettings/*.txt; sync" | Out-Null
} else {
    # B47 predates settings.conf. Materialize the exact same profile as
    # temporary legacy key files solely for a current-network cross-check.
    # Production B48+ packaging remains consolidated-only.
    $legacyDir = Join-Path $work 'legacy-settings'
    New-Item -ItemType Directory -Force $legacyDir | Out-Null
    foreach ($line in [IO.File]::ReadAllLines($settingsFile)) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#')) { continue }
        if ($trimmed -notmatch '^([A-Za-z0-9_.-]+)=(.*)$') {
            throw "Invalid consolidated setting while generating legacy files: $line"
        }
        [IO.File]::WriteAllText(
            (Join-Path $legacyDir "$($Matches[1]).txt"),
            "$($Matches[2])`n",
            [Text.Encoding]::ASCII)
    }
    Invoke-Device "rm -f $remoteSettings/settings.conf $remoteSettings/*.txt" | Out-Null
    Get-ChildItem -LiteralPath $legacyDir -File -Filter '*.txt' | Sort-Object Name |
        ForEach-Object {
            & $pscp -batch -scp -i $KeyPath $_.FullName "${target}:$remoteSettings/$($_.Name)" | Out-Null
            if ($LASTEXITCODE -ne 0) { throw "Could not upload legacy setting: $($_.Name)" }
        }
    Invoke-Device "chmod 644 $remoteSettings/*.txt; sync" | Out-Null
}

$launchPath = Join-Path $work 'launch.pps'
$requestBase = "bb10browser44-p0p1-$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())"
$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::$requestBase`n"
[IO.File]::WriteAllText($launchPath, $payload, [Text.Encoding]::ASCII)
& $pscp -batch -scp -i $KeyPath $launchPath "${target}:$remoteLaunch" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not upload navigator launch payload' }

$rows = @()
for ($run = 1; $run -le $Runs; $run++) {
    $stopCommand = "slay BB10Browser44 >/dev/null 2>&1; sleep 2; rm -f $timingPath"
    Invoke-Device $stopCommand -AllowFailure | Out-Null
    Invoke-Device "cat $remoteLaunch > /pps/system/navigator/control" | Out-Null

    Start-Sleep -Seconds $WaitSeconds
    $lines = Invoke-Device "cat $timingPath" -AllowFailure
    if (-not ($lines -match 'event=PAGE_TIMING ')) {
        Start-Sleep -Seconds $RetryWaitSeconds
        $lines = Invoke-Device "cat $timingPath" -AllowFailure
    }

    $logPath = Join-Path $resultDir ("run-{0:D2}.timing.log" -f $run)
    [IO.File]::WriteAllLines($logPath, $lines, [Text.Encoding]::ASCII)
    $keepLine = $lines | Where-Object { $_ -like '*event=KEEP_AWAKE *' } | Select-Object -Last 1
    $prefaultLine = $lines | Where-Object { $_ -like '*event=PREFAULT_DONE *' } | Select-Object -Last 1
    $loadLine = $lines | Where-Object { $_ -like '*event=NAV_LOAD_FINISHED *' } | Select-Object -Last 1
    $pageLine = $lines | Where-Object { $_ -like '*event=PAGE_TIMING *' } | Select-Object -Last 1
    $failureLine = $lines | Where-Object {
        $_ -like '*event=NAV_FAILED *' -or $_ -like '*event=WEB_PROCESS_TERMINATED *'
    } | Select-Object -Last 1

    $prefaultMs = -1
    $nativeLoadMs = -1
    $fcpMs = -1
    $loadEventMs = -1
    $domContentMs = -1
    $resourceCount = -1
    $freeMb = -1
    $keepAwakeApplied = $keepLine -match 'enabled=1.*property_rc=0.*flush_rc=0'
    if ($prefaultLine -match 'event=PREFAULT_DONE .* ms=(\d+)$') {
        $prefaultMs = [int]$Matches[1]
    }
    if ($loadLine -match 'nav_ms=(\d+)') { $nativeLoadMs = [int]$Matches[1] }
    if ($loadLine -match 'free_mb=(\d+)') { $freeMb = [int]$Matches[1] }
    if ($pageLine -match 'data=(\{.*\})$') {
        $page = $Matches[1] | ConvertFrom-Json
        $fcpMs = [int]$page.firstContentfulPaintMs
        $loadEventMs = [int]$page.loadEventMs
        $domContentMs = [int]$page.domContentMs
        $resourceCount = [int]$page.resourceCount
    }
    $valid = (
        $null -ne $pageLine -and ($AllowMissingFcp -or $fcpMs -ge 0) -and
        $loadEventMs -ge 0 -and $null -eq $failureLine -and $keepAwakeApplied
    )
    $failureText = if ($failureLine) { "$failureLine" } else { '' }
    $row = [pscustomobject]@{
        profile = $Profile
        settings_profile = $SettingsProfile
        settings_format = $SettingsFormat
        run = $run
        valid = $valid
        jsc_ram_mb = $JscRam
        regexp_jit = $RegexpJit
        preconnect = $Preconnect
        content_filter = $ContentFilter
        network_trace = $NetworkTrace
        allow_missing_fcp = [bool]$AllowMissingFcp
        prefault_ms = $prefaultMs
        fcp_ms = $fcpMs
        dom_content_ms = $domContentMs
        load_event_ms = $loadEventMs
        native_load_finished_ms = $nativeLoadMs
        resources = $resourceCount
        free_mb = $freeMb
        keep_awake_applied = $keepAwakeApplied
        settings_sha256 = $settingsSha
        bar_sha256 = $barSha
        engine_sha256 = $provenance.engine_sha256
        app_commit = $provenance.app_commit
        artifact_volume = $provenance.artifact_volume
        failure = $failureText
    }
    $rows += $row
    $row | ConvertTo-Json -Compress | Write-Output
    Invoke-Device $stopCommand -AllowFailure | Out-Null
    Start-Sleep -Seconds 3
}

$summary = Join-Path $resultDir 'summary.csv'
$rows | Export-Csv -NoTypeInformation -Encoding ASCII $summary
"P0P1_BENCHMARK_OK profile=$Profile runs=$Runs result=$resultDir settings_sha256=$settingsSha bar_sha256=$barSha"
if (@($rows | Where-Object { -not $_.valid }).Count -gt 0) { exit 2 }
