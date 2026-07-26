param(
    [string]$Name = 'telegram-baseline',
    [string]$StartUrl = 'https://web.telegram.org/k/',
    [string]$ExpectedHost = 'web.telegram.org',
    [string]$RequiredDomText = '',
    [switch]$RequireWebAssembly,
    [ValidateSet('compat-js', 'full-js')]
    [string]$Mode = 'compat-js',
    [ValidateSet('safari', 'chromium', 'android', 'bb10', 'webkit-default')]
    [string]$Ua = 'safari',
    [string]$CustomUa = '',
    [ValidateSet('auto', 'on', 'off')]
    [string]$Html5Database = 'auto',
    [ValidateSet('auto', 'dfg', 'on', 'baseline', 'off')]
    [string]$JscJit = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$JscConcurrentJit = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$JscConcurrentGc = 'auto',
    [ValidateRange(0, 8)]
    [int]$JscGcMarkers = 0,
    [ValidateSet('auto', 'on', 'off')]
    [string]$JscRegexpJit = 'auto',
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 64 -and $_ -le 1024) })]
    [int]$JscRamMB = 0,
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 10 -and $_ -le 5000) })]
    [int]$JscBaselineThreshold = 0,
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 20 -and $_ -le 20000) })]
    [int]$JscDfgThreshold = 0,
    [ValidateSet('auto', 'on', 'off')]
    [string]$RecaptchaMathCompat = 'auto',
    [ValidateSet('auto', 'native', 'disabled')]
    [string]$RecaptchaWorkerMode = 'auto',
    [ValidateRange(0, 120000)]
    [int]$RecaptchaHandshakeTimeoutMs = 0,
    [ValidateSet('auto', 'main', 'dedicated', 'native')]
    [string]$TelegramWorkerMode = 'auto',
    [ValidateSet('on', 'off')]
    [string]$DomProbe = 'on',
    [ValidateSet('on', 'off')]
    [string]$CapabilityProbe = 'on',
    [ValidateSet('on', 'off')]
    [string]$TelegramWorkerStorageProbe = 'on',
    [ValidateSet('auto', 'on', 'off')]
    [string]$ContentFilter = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$WebfontBlock = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$RamHttpCache = 'auto',
    [switch]$CleanPerformance,
    [switch]$DiagnosticTrace,
    [switch]$SlackCaptchaProbe,
    [switch]$RequireCaptchaResponse,
    [switch]$WaitForCaptchaResponse,
    [ValidateRange(20, 1800)]
    [int]$WaitSeconds = 75,
    [string]$DName = 'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$settingsHelper = Join-Path $root 'tools\device\SettingsFile.ps1'
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$remoteDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteSettings = "$remoteDir/settings.conf"
$stamp = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$([Guid]::NewGuid().ToString('N').Substring(0,8))"
$safeName = ($Name -replace '[^A-Za-z0-9_.-]', '_')
$remoteBackup = "$remoteDir/settings.pre-site-test-$stamp.conf"
$remoteRestoreTemp = "$remoteDir/settings.restore-site-test-$stamp.conf"
$remoteLaunch = "/var/tmp/bb10browser44-site-test-$stamp.pps"
$work = Join-Path $root ".device\site-tests\$stamp-$safeName"
$launchFile = Join-Path $work 'launch.pps'
$settingsBefore = Join-Path $work 'settings.before.conf'
$settingsRestored = Join-Path $work 'settings.restored.conf'
$settingsTest = Join-Path $work 'settings.test.conf'
$debugLog = Join-Path $work 'debug.log'
$stderrLog = Join-Path $work 'stderr.log'
$timingLog = Join-Path $work 'timing.log'
$childLog = Join-Path $work 'child.stderr.log'
$processLog = Join-Path $work 'processes.log'
$processMapLog = Join-Path $work 'webprocess-map.log'
$domDump = Join-Path $work 'dom-dump.html'
$slackCaptchaLog = Join-Path $work 'slack-captcha.log'
$remoteDomDump = "/accounts/1000/appdata/$DName/data/logs/dom-dump.html"
$remoteProcessMap = "/var/tmp/bb10browser44-site-test-$stamp-webprocess-map.log"
$remoteSlackCaptchaLog = '/dev/shmem/bb10browser44-slack-captcha.log'
$resultJson = Join-Path $work 'result.json'

foreach ($required in @($settingsHelper, $plink, $pscp, $KeyPath)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}
New-Item -ItemType Directory -Force $work | Out-Null
. $settingsHelper
if ($RecaptchaHandshakeTimeoutMs -ne 0 -and
    $RecaptchaHandshakeTimeoutMs -lt 30000) {
    throw 'RecaptchaHandshakeTimeoutMs must be 0 (preserve current setting) or at least 30000'
}
if ($RequireCaptchaResponse -and -not $SlackCaptchaProbe) {
    throw 'RequireCaptchaResponse requires SlackCaptchaProbe'
}
if ($WaitForCaptchaResponse -and -not $SlackCaptchaProbe) {
    throw 'WaitForCaptchaResponse requires SlackCaptchaProbe'
}
if ($CleanPerformance -and
        ($DiagnosticTrace -or $SlackCaptchaProbe -or
         $RequireCaptchaResponse -or $WaitForCaptchaResponse -or
         $RequireWebAssembly -or
         -not [string]::IsNullOrWhiteSpace($RequiredDomText))) {
    throw 'CleanPerformance cannot be combined with DOM, capability, trace, or CAPTCHA diagnostics'
}
if ($CleanPerformance -and
        $DName -notmatch '^com\.example\.BB10Browser44Debug\.') {
    throw 'CleanPerformance requires the Debug package because Release forces startup timing off'
}

function Invoke-Device {
    param([Parameter(Mandatory = $true)][string]$Command, [switch]$AllowFailure)
    $output = & $plink -batch -ssh $target -i $KeyPath $Command 2>&1
    $rc = $LASTEXITCODE
    if (-not $AllowFailure -and $rc -ne 0) {
        throw "Device command failed rc=$rc command=$Command output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
}

function Copy-FromDevice {
    param([Parameter(Mandatory = $true)][string]$Remote,
          [Parameter(Mandatory = $true)][string]$Local,
          [switch]$AllowFailure)
    # PowerShell 5.1 turns a native program's stderr into ErrorRecord objects.
    # With the script-wide Stop preference, an optional missing file would
    # otherwise terminate here before AllowFailure can inspect the exit code.
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $copyOutput = @(& $pscp -batch -scp -i $KeyPath "${target}:$Remote" $Local 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if (-not $AllowFailure -and $rc -ne 0) {
        throw "Could not copy device file: $Remote output=$($copyOutput -join ' | ')"
    }
    return $rc -eq 0
}

function Write-Lines {
    param([Parameter(Mandatory = $true)][string]$Path,
          [AllowNull()][AllowEmptyCollection()][object[]]$Lines)
    if ($null -eq $Lines) { $Lines = @() }
    [IO.File]::WriteAllLines($Path, [string[]]@($Lines), [Text.Encoding]::UTF8)
}

function Test-AppProcessPresent {
    param([Parameter(Mandatory = $true)][string]$ProcessDName)
    $snapshot = Invoke-Device 'pidin ar 2>/dev/null | grep BB10Browser44' -AllowFailure
    $processPattern = [Regex]::Escape($ProcessDName)
    return (@($snapshot | Where-Object {
                $_ -match "^\s*\d+\s+$processPattern(?:\s|$)"
            }).Count -gt 0)
}

function Wait-AppProcessLaunch {
    param([Parameter(Mandatory = $true)][string]$ProcessDName,
          [ValidateRange(1, 60)][int]$TimeoutSeconds = 15)
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        if (Test-AppProcessPresent -ProcessDName $ProcessDName) {
            $watch.Stop()
            return [pscustomobject]@{
                Detected = $true
                ElapsedSeconds = [Math]::Round($watch.Elapsed.TotalSeconds, 3)
            }
        }
        Start-Sleep -Milliseconds 500
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    return [pscustomobject]@{
        Detected = $false
        ElapsedSeconds = [Math]::Round($watch.Elapsed.TotalSeconds, 3)
    }
}

function Get-DNameProcesses {
    $prefix = "/apps/$DName/native/"
    return @(Invoke-Device 'pidin ar 2>/dev/null' -AllowFailure |
        ForEach-Object {
            if ($_ -match '^\s*(\d+)\s+(\S+)') {
                $image = $Matches[2]
                if ($image -eq $DName -or
                        $image.StartsWith($prefix,
                            [StringComparison]::Ordinal)) {
                    [pscustomobject]@{
                        Pid = [int64]$Matches[1]
                        Image = $image
                        Line = "$_"
                    }
                }
            }
        })
}

function Stop-DNameProcesses {
    $processes = @(Get-DNameProcesses)
    if ($processes.Count -eq 0) { return }

    $entryProcesses = @($processes | Where-Object { $_.Image -eq $DName })
    if ($entryProcesses.Count -eq 0) {
        throw "Orphaned dname children found; refusing an abrupt stop that can leak a KGSL context: $($processes.Line -join ' | ')"
    }
    foreach ($process in $entryProcesses) {
        Invoke-Device "kill -TERM $($process.Pid) >/dev/null 2>&1" `
            -AllowFailure | Out-Null
    }

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 250
        $remaining = @(Get-DNameProcesses)
    } while ($remaining.Count -gt 0 -and
        $watch.Elapsed.TotalSeconds -lt 15)
    $watch.Stop()
    if ($remaining.Count -gt 0) {
        throw "Graceful dname cleanup timed out after 15s; refusing SIGKILL because BB10 KGSL retains orphaned EGL contexts: $($remaining.Line -join ' | ')"
    }
}

$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::bb10browser44-site-test-$stamp`n"
[IO.File]::WriteAllText($launchFile, $payload, [Text.Encoding]::ASCII)

$backupCreated = $false
$testStarted = $false
$testError = $null
$restoreError = ''
$webAssemblyValue = if ($RequireWebAssembly) { 'on' } else { 'off' }
$diagnosticTraceValue = if ($DiagnosticTrace) { 'on' } else { 'off' }
$slackCaptchaProbeValue = if ($SlackCaptchaProbe) { 'on' } else { 'off' }
$effectiveUa = if ([string]::IsNullOrWhiteSpace($CustomUa)) { $Ua } else { $CustomUa.Trim() }
$effectiveContentFilter = if ($CleanPerformance -and
        $ContentFilter -eq 'auto') {
    'on'
} else {
    $ContentFilter
}
$effectiveWebfontBlock = if ($CleanPerformance -and
        $WebfontBlock -eq 'auto') {
    'on'
} else {
    $WebfontBlock
}
$effectiveDomProbe = if ($CleanPerformance) { 'off' } else { $DomProbe }
$effectiveCapabilityProbe = if ($CleanPerformance) { 'off' } else { $CapabilityProbe }
$effectiveTelegramWorkerStorageProbe = if ($CleanPerformance) {
    'off'
} else {
    $TelegramWorkerStorageProbe
}
$effectiveJscJit = if ($CleanPerformance -and $JscJit -eq 'auto') {
    'off'
} else {
    $JscJit
}
$effectiveJscConcurrentJit = if ($CleanPerformance -and
        $JscConcurrentJit -eq 'auto') {
    'on'
} else {
    $JscConcurrentJit
}
$effectiveJscConcurrentGc = if ($CleanPerformance -and
        $JscConcurrentGc -eq 'auto') {
    'auto'
} else {
    $JscConcurrentGc
}
$effectiveJscRegexpJit = if ($CleanPerformance -and
        $JscRegexpJit -eq 'auto') {
    'off'
} else {
    $JscRegexpJit
}
$effectiveJscRamMB = if ($JscRamMB -gt 0) {
    $JscRamMB
} elseif ($CleanPerformance) {
    768
} else {
    0
}
$effectiveJscBaselineThreshold = if ($JscBaselineThreshold -gt 0) {
    "$JscBaselineThreshold"
} elseif ($CleanPerformance) {
    'default'
} else {
    ''
}
$effectiveJscDfgThreshold = if ($JscDfgThreshold -gt 0) {
    "$JscDfgThreshold"
} elseif ($CleanPerformance) {
    'default'
} else {
    ''
}
$debug = @()
$stderr = @()
$timing = @()
$children = @()
$processes = @()
$launchAttempts = 0
$launchDetectionSeconds = 0.0
$waitOutcome = 'fixed-duration'
$waitedSecondsActual = 0.0
$sessionPreserved = $false

try {
    Invoke-Device "mkdir -p $remoteDir; test -f $remoteSettings; cp -p $remoteSettings $remoteBackup; sync" | Out-Null
    $backupCreated = $true
    Copy-FromDevice $remoteBackup $settingsBefore | Out-Null

    $testSettings = @{
        'start-url' = $StartUrl
        'test-auto-start-url' = 'on'
        'mode' = $Mode
        'ua' = $effectiveUa
        'app-diagnostics' = if ($CleanPerformance) { 'off' } else { 'on' }
        'dom-probe' = $effectiveDomProbe
        'startup-timing' = 'on'
        'performance-probe' = 'off'
        'capability-probe' = $effectiveCapabilityProbe
        'telegram-worker-storage-probe' = $effectiveTelegramWorkerStorageProbe
        'diagnostic-trace' = $diagnosticTraceValue
        'slack-captcha-probe' = $slackCaptchaProbeValue
        'network-trace' = 'off'
        'webkit-ipc-trace' = 'off'
        'webassembly' = $webAssemblyValue
        'auto-recover' = 'off'
        'keep-awake' = 'on'
    }
    if ($effectiveContentFilter -ne 'auto') {
        $testSettings['content-filter'] = $effectiveContentFilter
    }
    if ($effectiveWebfontBlock -ne 'auto') {
        $testSettings['webfont-block'] = $effectiveWebfontBlock
    }
    if ($CleanPerformance) {
        foreach ($quietSetting in @(
                'network-trace',
                'webkit-ipc-trace',
                'interaction-metrics',
                'memory-pressure-trace',
                'jsc-compile-report',
                'sampling-profiler',
                'startup-smoke',
                'nettle-benchmark',
                'gl-repro')) {
            $testSettings[$quietSetting] = 'off'
        }
        $testSettings['child-log-dir'] = '/dev/shmem'
        $testSettings['jsc-jit-scale'] = '100'
        $testSettings['jsc-gc-markers'] = if ($JscGcMarkers -gt 0) {
            "$JscGcMarkers"
        } else {
            'auto'
        }
    }
    if ($RamHttpCache -ne 'auto') {
        $testSettings['ram-http-cache'] = $RamHttpCache
    }
    # Preserve the operator's exact pre-test storage policy when auto is
    # requested. Explicit on/off is useful for site compatibility A/B runs,
    # and the outer settings backup still guarantees byte-identical restore.
    if ($Html5Database -ne 'auto') {
        $testSettings['html5-database'] = $Html5Database
    }
    # JSC A/B controls are test-only overrides. Leaving a parameter at auto
    # preserves the operator's exact pre-test value, while the outer settings
    # backup makes every explicit variant reversible after the run.
    if ($effectiveJscJit -ne 'auto') {
        $testSettings['jsc-jit'] = $effectiveJscJit
    }
    if ($effectiveJscConcurrentJit -ne 'auto') {
        $testSettings['jsc-concurrent-jit'] = $effectiveJscConcurrentJit
    }
    if ($CleanPerformance -or $effectiveJscConcurrentGc -ne 'auto') {
        $testSettings['jsc-concurrent-gc'] = $effectiveJscConcurrentGc
    }
    if ($JscGcMarkers -gt 0) {
        $testSettings['jsc-gc-markers'] = "$JscGcMarkers"
    }
    if ($effectiveJscRegexpJit -ne 'auto') {
        $testSettings['jsc-regexp-jit'] = $effectiveJscRegexpJit
    }
    if ($effectiveJscRamMB -gt 0) {
        $testSettings['jsc-ram'] = "$effectiveJscRamMB"
    }
    if ($effectiveJscBaselineThreshold) {
        $testSettings['jsc-baseline-threshold'] =
            $effectiveJscBaselineThreshold
    }
    if ($effectiveJscDfgThreshold) {
        $testSettings['jsc-dfg-threshold'] = $effectiveJscDfgThreshold
    }
    if ($RecaptchaMathCompat -ne 'auto') {
        $testSettings['recaptcha-math-compat'] = $RecaptchaMathCompat
    }
    if ($RecaptchaWorkerMode -ne 'auto') {
        $testSettings['recaptcha-worker-mode'] = $RecaptchaWorkerMode
    }
    if ($RecaptchaHandshakeTimeoutMs -gt 0) {
        $testSettings['recaptcha-handshake-timeout-ms'] =
            $RecaptchaHandshakeTimeoutMs
    }
    if ($TelegramWorkerMode -ne 'auto') {
        $testSettings['telegram-worker-mode'] = $TelegramWorkerMode
    }
    Set-BB10Browser44ConsolidatedSettings -Device $DeviceHost -Values $testSettings |
        Write-Output
    Copy-FromDevice $remoteSettings $settingsTest | Out-Null

    & $pscp -batch -scp -i $KeyPath $launchFile "${target}:$remoteLaunch" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not upload navigator launch payload' }

    # Stop only the selected package and require its SIGTERM-driven EGL
    # teardown to finish. Plain slay used to route through _exit(), leaking
    # one or more KGSL contexts on every test run until the 128-context device
    # limit was exhausted.
    # Start the map watcher on-device immediately before Navigator launches the
    # new app. A WebProcess can crash faster than a second PLINK round trip, so
    # post-failure pidin cannot reliably recover its ASLR load base.
    $mapWatcher = 'i=0; while [ "$i" -lt 30 ]; do p=$(pidin ar 2>/dev/null | awk ''/\/WPEWebProcess.bin/ { print $1; exit }''); if [ -n "$p" ]; then m=$(pidin -p "$p" mem 2>/dev/null); if echo "$m" | grep WPEWebKit-2.0.so.1 >/dev/null 2>&1; then echo "pid=$p"; echo "$m"; exit 0; fi; fi; i=$(expr "$i" + 1); sleep 1; done; exit 1'
    Stop-DNameProcesses
    Invoke-Device "rm -f $remoteDir/debug.log $remoteDir/stderr.log /dev/shmem/bb10browser44-timing.log /dev/shmem/wpe-child-*.stderr.log $remoteSlackCaptchaLog $remoteDomDump $remoteProcessMap; ($mapWatcher) > $remoteProcessMap 2>&1 & cat $remoteLaunch > /pps/system/navigator/control" | Out-Null
    $launchAttempts = 1
    $launchCheck = Wait-AppProcessLaunch -ProcessDName $DName
    $launchDetectionSeconds += $launchCheck.ElapsedSeconds
    if (-not $launchCheck.Detected) {
        "SITE_TEST_LAUNCH_RETRY name=$Name attempt=2 dname=$DName"
        Invoke-Device "cat $remoteLaunch > /pps/system/navigator/control" | Out-Null
        $launchAttempts = 2
        $launchCheck = Wait-AppProcessLaunch -ProcessDName $DName
        $launchDetectionSeconds += $launchCheck.ElapsedSeconds
    }
    if (-not $launchCheck.Detected) {
        throw "Site test app launch not detected after initial Navigator request and one resend dname=$DName elapsed_seconds=$launchDetectionSeconds"
    }
    $testStarted = $true
    "SITE_TEST_LAUNCH_OK name=$Name attempts=$launchAttempts detection_seconds=$launchDetectionSeconds dname=$DName"
    "SITE_TEST_WAIT name=$Name seconds=$WaitSeconds wait_for_captcha_response=$([bool]$WaitForCaptchaResponse) url=$StartUrl"
    $waitWatch = [Diagnostics.Stopwatch]::StartNew()
    if ($WaitForCaptchaResponse) {
        $waitOutcome = 'wait-limit'
        $pollCount = [Math]::Ceiling($WaitSeconds / 5.0)
        # Keep a single device SSH session open instead of spawning two PLINK
        # processes every few seconds. The latter measurably contends with
        # reCAPTCHA on the Q20. The dot in responsePresent.:true matches the
        # JSON quote without embedding awkward nested quotes in PowerShell.
        $remoteCaptchaWait = (
            'i=0; while [ "$i" -lt {0} ]; do ' +
            'if grep -q ''responsePresent.:true'' {1} 2>/dev/null; then ' +
            'echo CAPTCHA_RESPONSE_PRESENT; exit 0; fi; ' +
            'if ! pidin ar 2>/dev/null | grep -q ''{2}''; then ' +
            'echo CAPTCHA_PROCESS_EXITED; exit 0; fi; ' +
            'sleep 5; i=$(expr "$i" + 1); done; ' +
            'echo CAPTCHA_RESPONSE_WAIT_LIMIT; exit 0'
        ) -f $pollCount, $remoteSlackCaptchaLog, $DName
        $probeState = Invoke-Device $remoteCaptchaWait -AllowFailure
        if (@($probeState | Where-Object {
                    ("$($_)").Trim() -eq 'CAPTCHA_RESPONSE_PRESENT'
                }).Count -gt 0) {
            $waitOutcome = 'captcha-response'
            "SITE_TEST_CAPTCHA_RESPONSE name=$Name elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
            # Preserve a short post-response window so Slack's own
            # navigation/API result is captured before settings restore.
            Start-Sleep -Seconds 10
        } elseif (@($probeState | Where-Object {
                    ("$($_)").Trim() -eq 'CAPTCHA_PROCESS_EXITED'
                }).Count -gt 0) {
            $waitOutcome = 'process-exited'
            "SITE_TEST_PROCESS_EXITED name=$Name elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
        } else {
            "SITE_TEST_CAPTCHA_WAIT_LIMIT name=$Name elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
        }
    } else {
        Start-Sleep -Seconds $WaitSeconds
    }
    $waitWatch.Stop()
    $waitedSecondsActual = [Math]::Round(
        $waitWatch.Elapsed.TotalSeconds, 3)

    $debug = Invoke-Device "cat $remoteDir/debug.log 2>/dev/null" -AllowFailure
    $stderr = Invoke-Device "cat $remoteDir/stderr.log 2>/dev/null" -AllowFailure
    $timing = Invoke-Device 'cat /dev/shmem/bb10browser44-timing.log 2>/dev/null' -AllowFailure
    $children = Invoke-Device 'cat /dev/shmem/wpe-child-*.stderr.log 2>/dev/null' -AllowFailure
    $processes = Invoke-Device 'pidin ar 2>/dev/null | grep BB10Browser44' -AllowFailure
    Write-Lines $debugLog $debug
    Write-Lines $stderrLog $stderr
    Write-Lines $timingLog $timing
    Write-Lines $childLog $children
    Write-Lines $processLog $processes
    Copy-FromDevice $remoteProcessMap $processMapLog -AllowFailure | Out-Null
    Copy-FromDevice $remoteDomDump $domDump -AllowFailure | Out-Null
    if ($SlackCaptchaProbe) {
        Copy-FromDevice $remoteSlackCaptchaLog $slackCaptchaLog -AllowFailure |
            Out-Null
    }
}
catch {
    $testError = $_
}
finally {
    if ($backupCreated) {
        $restoreFailure = ''
        $relaunchFailure = ''
        try {
            $restore = Invoke-Device "rm -f $remoteRestoreTemp; cp -p $remoteBackup $remoteRestoreTemp; chmod 644 $remoteRestoreTemp; mv $remoteRestoreTemp $remoteSettings; sync"
            Write-Lines (Join-Path $work 'restore.log') $restore
            Copy-FromDevice $remoteSettings $settingsRestored | Out-Null
            $beforeHash = (Get-FileHash -Algorithm SHA256 $settingsBefore).Hash
            $restoredHash = (Get-FileHash -Algorithm SHA256 $settingsRestored).Hash
            if ($beforeHash -ne $restoredHash) {
                throw "Restored settings hash mismatch before=$beforeHash restored=$restoredHash"
            }
        }
        catch {
            $primaryRestoreFailure = $_.Exception.Message
            try {
                & $pscp -batch -scp -i $KeyPath $settingsBefore "${target}:$remoteRestoreTemp" | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'Could not upload local settings backup for restore fallback' }
                Invoke-Device "chmod 644 $remoteRestoreTemp; mv $remoteRestoreTemp $remoteSettings; sync" | Out-Null
                Copy-FromDevice $remoteSettings $settingsRestored | Out-Null
                $beforeHash = (Get-FileHash -Algorithm SHA256 $settingsBefore).Hash
                $restoredHash = (Get-FileHash -Algorithm SHA256 $settingsRestored).Hash
                if ($beforeHash -ne $restoredHash) {
                    throw "Fallback settings hash mismatch before=$beforeHash restored=$restoredHash"
                }
            }
            catch {
                $restoreFailure = "primary=$primaryRestoreFailure fallback=$($_.Exception.Message)"
            }
        }
        if ($WaitForCaptchaResponse -and
                $waitOutcome -eq 'captcha-response') {
            # The settings file is already restored byte-for-byte above. Keep
            # the successful in-memory Slack session alive so the operator can
            # inspect the page reached after CAPTCHA. The next natural app
            # launch will read the restored production settings.
            $sessionPreserved = $true
            "SITE_TEST_SESSION_PRESERVED name=$Name reason=captcha-response"
        } else {
            try {
                # Re-upload the known launch payload so relaunch never depends
                # on a partially completed test setup.
                & $pscp -batch -scp -i $KeyPath $launchFile "${target}:$remoteLaunch" | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'Could not upload production relaunch payload' }
                Stop-DNameProcesses
                Invoke-Device "cat $remoteLaunch > /pps/system/navigator/control" | Out-Null
                Start-Sleep -Seconds 8
            }
            catch {
                $relaunchFailure = $_.Exception.Message
            }
        }
        Invoke-Device "rm -f $remoteRestoreTemp $remoteLaunch $remoteProcessMap" -AllowFailure | Out-Null
        # Preserve the on-device backup whenever either half of recovery
        # fails. It is the only independent rollback source if a later launch
        # or manual investigation is required.
        if (-not $restoreFailure -and -not $relaunchFailure) {
            Invoke-Device "rm -f $remoteBackup" -AllowFailure | Out-Null
        }
        if ($restoreFailure -or $relaunchFailure) {
            $restoreError = "restore=$restoreFailure relaunch=$relaunchFailure"
        }
    }
}

if ($restoreError) {
    throw "Site test restore failed: $restoreError"
}
if ($testError) {
    throw $testError
}
if (-not $testStarted) {
    throw 'Site test did not launch'
}

$debugText = $debug -join "`n"
$timingText = $timing -join "`n"
$hostPattern = [Regex]::Escape($ExpectedHost)
$fatalPattern = 'APP CRASH_SIGNAL|GATE7_WEB_PROCESS_TERMINATED|event=WEB_PROCESS_TERMINATED|WEB_PROCESS_DEAD_FINAL|GATE6_LOAD_TIMEOUT_NONDESTRUCTIVE|webkit load-failed|ASSERTION FAILED|Segmentation fault|SIG(?:SEGV|BUS|ABRT)|signal=0?(?:6|7|11)\b|Abort trap'
$committed = $debugText -match "GATE5_URI_CHANGED uri=https?://$hostPattern" -or
    $debugText -match "GATE8_COMMIT_BEGIN url=https?://$hostPattern" -or
    $timingText -match "event=NAV_COMMIT\b[^\r\n]*\buri=https?://$hostPattern"
$loadFinished = $debugText -match "GATE5_LOAD_FINISHED .*url=https?://$hostPattern" -or
    $timingText -match "event=NAV_LOAD_FINISHED\b[^\r\n]*\buri=https?://$hostPattern"
$domLines = @($debug | Where-Object { $_ -match 'GATE6_DOM_DIAG_OK' -and $_ -match $hostPattern })
$domSubstantial = $false
$latestDom = $null
foreach ($line in $domLines) {
    if ($line -match ' value=(\{.*\})$') {
        try { $latestDom = $Matches[1] | ConvertFrom-Json } catch { }
    }
}
foreach ($line in $domLines) {
    if ($line -match '\"visibleTextLength\":([0-9]+)' -and [int]$Matches[1] -ge 20) {
        $domSubstantial = $true
        break
    }
    if ($line -match '\"bodyTextLength\":([0-9]+)' -and [int]$Matches[1] -ge 40) {
        $domSubstantial = $true
        break
    }
    if ($line -match '\"htmlLength\":([0-9]+)' -and [int]$Matches[1] -ge 2000) {
        $domSubstantial = $true
        break
    }
}
$dnamePattern = [Regex]::Escape($DName)
$appProcessAlive = @($processes | Where-Object {
        $_ -match "^\s*\d+\s+$dnamePattern(?:\s|$)"
    }).Count -gt 0
$webProcessAlive = @($processes | Where-Object {
        $_ -match "^\s*\d+\s+/apps/$dnamePattern/native/libexec/wpe-webkit-2\.0/WPEWebProcess\.bin(?:\s|$)"
    }).Count -gt 0
$networkProcessAlive = @($processes | Where-Object {
        $_ -match "^\s*\d+\s+/apps/$dnamePattern/native/libexec/wpe-webkit-2\.0/WPENetworkProcess\.bin(?:\s|$)"
    }).Count -gt 0
$processAlive = $appProcessAlive -and $webProcessAlive -and
    $networkProcessAlive
$allLogText = @($debug + $stderr + $children + $timing) -join "`n"
$fatal = $allLogText -match $fatalPattern
$requiredTextFound = $true
if (-not [string]::IsNullOrWhiteSpace($RequiredDomText)) {
    $requiredTextFound = $debugText.Contains($RequiredDomText)
    if (-not $requiredTextFound -and (Test-Path $domDump)) {
        $requiredTextFound = [IO.File]::ReadAllText($domDump).Contains($RequiredDomText)
    }
}
$visibleAuthValue = if ($latestDom -and
        $null -ne $latestDom.visibleAuthCandidates) {
    [int]$latestDom.visibleAuthCandidates
} else { -1 }
$visibleInputsValue = if ($latestDom -and
        $null -ne $latestDom.visibleInputs) {
    [int]$latestDom.visibleInputs
} else { -1 }
$visibleEditablesValue = if ($latestDom -and
        $null -ne $latestDom.visibleEditables) {
    [int]$latestDom.visibleEditables
} else { -1 }
$authFlowPresentValue = $latestDom -and $latestDom.authFlowPresent -eq $true
$authPagesPresentValue = $latestDom -and $latestDom.authPagesPresent -eq $true
$authPagesVisibleValue = $latestDom -and $latestDom.authPagesVisible -eq $true
$pageChatsDisplayValue = if ($latestDom) {
    "$($latestDom.pageChatsDisplay)"
} else { '' }
$pageChatsVisibleValue = $latestDom -and
    $latestDom.pageChatsVisible -eq $true

# Some BB10 page text contains malformed replacement characters that
# PowerShell 5.1 refuses to pass through ConvertFrom-Json even though the
# diagnostic prefix and scalar fields are intact. Fall back to those exact
# scalar fields so a healthy Telegram chat list is not reported as a failure.
if (-not $latestDom -and $domLines.Count -gt 0) {
    $latestDomLine = "$($domLines[$domLines.Count - 1])"
    if ($latestDomLine -match '"visibleAuthCandidates":([0-9]+)') {
        $visibleAuthValue = [int]$Matches[1]
    }
    if ($latestDomLine -match '"visibleInputs":([0-9]+)') {
        $visibleInputsValue = [int]$Matches[1]
    }
    if ($latestDomLine -match '"visibleEditables":([0-9]+)') {
        $visibleEditablesValue = [int]$Matches[1]
    }
    $authFlowPresentValue =
        $latestDomLine -match '"authFlowPresent":true'
    $authPagesPresentValue =
        $latestDomLine -match '"authPagesPresent":true'
    $authPagesVisibleValue =
        $latestDomLine -match '"authPagesVisible":true'
    if ($latestDomLine -match '"pageChatsDisplay":"([^"]*)"') {
        $pageChatsDisplayValue = $Matches[1]
    }
    $pageChatsVisibleValue =
        $latestDomLine -match '"pageChatsVisible":true'
}

$telegramReady = $true
if ($ExpectedHost -ieq 'web.telegram.org' -and
        $effectiveDomProbe -ne 'off') {
    $telegramReady = $visibleAuthValue -gt 0 -or
        $authPagesVisibleValue -or
        $pageChatsVisibleValue
}
$wasmReady = $true
if ($RequireWebAssembly) {
    $wasmReady = $latestDom -and $latestDom.capabilities -and
        "$($latestDom.capabilities.webAssembly.status)" -eq 'ok'
}
$captchaProbeLogPresent = Test-Path $slackCaptchaLog
$captchaHandshakeExtended = $false
$captchaMessagePortReceived = $false
$captchaTimeoutRejected = $false
$captchaResponsePresent = $false
$captchaResponseLength = 0
if ($captchaProbeLogPresent) {
    $captchaProbeText = [IO.File]::ReadAllText($slackCaptchaLog)
    $captchaHandshakeExtended =
        $captchaProbeText.Contains('"kind":"handshake-timeout-extended"')
    $captchaMessagePortReceived =
        $captchaProbeText.Contains('ports=1|source=other')
    $captchaTimeoutRejected =
        $captchaProbeText.Contains('reCAPTCHA Timeout')
    $captchaResponsePresent =
        $captchaProbeText.Contains('"responsePresent":true')
    foreach ($responseMatch in [regex]::Matches(
            $captchaProbeText, '"responseLength":([0-9]+)')) {
        $candidateLength = [int]$responseMatch.Groups[1].Value
        if ($candidateLength -gt $captchaResponseLength) {
            $captchaResponseLength = $candidateLength
        }
    }
}
$captchaCleanHandshake =
    $captchaResponsePresent -and -not $captchaTimeoutRejected
$captchaEvidenceSatisfied = -not $RequireCaptchaResponse -or
    ($captchaProbeLogPresent -and $captchaResponsePresent)
$domEvidenceSatisfied = $effectiveDomProbe -eq 'off' -or $domSubstantial
$cleanTimingReady = -not $CleanPerformance -or
    ($timingText -match 'event=NAV_COMMIT\b' -and
     $timingText -match 'event=NAV_LOAD_FINISHED\b')
$success = $committed -and $loadFinished -and $domEvidenceSatisfied -and
    $telegramReady -and $requiredTextFound -and $wasmReady -and
    $captchaEvidenceSatisfied -and $cleanTimingReady -and
    $processAlive -and -not $fatal

$result = [ordered]@{
    name = $Name
    url = $StartUrl
    expected_host = $ExpectedHost
    mode = $Mode
    ua = $effectiveUa
    ua_preset = $Ua
    html5_database = $Html5Database
    clean_performance = [bool]$CleanPerformance
    jsc_jit = $effectiveJscJit
    jsc_concurrent_jit = $effectiveJscConcurrentJit
    jsc_concurrent_gc = $effectiveJscConcurrentGc
    jsc_gc_markers = $JscGcMarkers
    jsc_regexp_jit = $effectiveJscRegexpJit
    jsc_ram_mb = $effectiveJscRamMB
    jsc_baseline_threshold = $effectiveJscBaselineThreshold
    jsc_dfg_threshold = $effectiveJscDfgThreshold
    recaptcha_math_compat = $RecaptchaMathCompat
    recaptcha_worker_mode = $RecaptchaWorkerMode
    recaptcha_handshake_timeout_ms = $RecaptchaHandshakeTimeoutMs
    telegram_worker_mode = $TelegramWorkerMode
    dom_probe = $effectiveDomProbe
    capability_probe = $effectiveCapabilityProbe
    telegram_worker_storage_probe = $effectiveTelegramWorkerStorageProbe
    content_filter = $effectiveContentFilter
    webfont_block = $effectiveWebfontBlock
    ram_http_cache = $RamHttpCache
    diagnostic_trace = [bool]$DiagnosticTrace
    slack_captcha_probe = [bool]$SlackCaptchaProbe
    require_captcha_response = [bool]$RequireCaptchaResponse
    wait_for_captcha_response = [bool]$WaitForCaptchaResponse
    wait_outcome = $waitOutcome
    session_preserved = [bool]$sessionPreserved
    captcha_probe_log_present = [bool]$captchaProbeLogPresent
    captcha_handshake_extended = [bool]$captchaHandshakeExtended
    captcha_message_port_received = [bool]$captchaMessagePortReceived
    captcha_timeout_rejected = [bool]$captchaTimeoutRejected
    captcha_response_present = [bool]$captchaResponsePresent
    captcha_response_length = $captchaResponseLength
    captcha_clean_handshake = [bool]$captchaCleanHandshake
    captcha_evidence_satisfied = [bool]$captchaEvidenceSatisfied
    launch_attempts = $launchAttempts
    launch_detection_seconds = $launchDetectionSeconds
    waited_seconds = $WaitSeconds
    waited_seconds_actual = $waitedSecondsActual
    committed = $committed
    load_finished = $loadFinished
    clean_timing_ready = $cleanTimingReady
    dom_probe_count = $domLines.Count
    dom_substantial = $domSubstantial
    telegram_ui_ready = $telegramReady
    required_dom_text = $RequiredDomText
    required_dom_text_found = $requiredTextFound
    require_webassembly = [bool]$RequireWebAssembly
    webassembly_ready = $wasmReady
    visible_auth_candidates = $visibleAuthValue
    visible_inputs = $visibleInputsValue
    visible_editables = $visibleEditablesValue
    auth_flow_present = [bool]$authFlowPresentValue
    auth_pages_present = [bool]$authPagesPresentValue
    auth_pages_visible = [bool]$authPagesVisibleValue
    page_chats_display = $pageChatsDisplayValue
    page_chats_visible = [bool]$pageChatsVisibleValue
    capabilities = if ($latestDom) { $latestDom.capabilities } else { $null }
    app_process_alive = $appProcessAlive
    web_process_alive = $webProcessAlive
    network_process_alive = $networkProcessAlive
    process_alive = $processAlive
    fatal_marker = $fatal
    success = $success
    settings_before_sha256 = (Get-FileHash -Algorithm SHA256 $settingsBefore).Hash.ToLowerInvariant()
    settings_test_sha256 = (Get-FileHash -Algorithm SHA256 $settingsTest).Hash.ToLowerInvariant()
    result_dir = "$work"
}
$result | ConvertTo-Json -Depth 8 | Set-Content -Encoding ASCII $resultJson
$result | ConvertTo-Json -Depth 8 -Compress | Write-Output
if (-not $success) { exit 2 }
"WPE2444_SITE_TEST_OK name=$Name result=$work"
