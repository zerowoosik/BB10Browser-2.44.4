param(
    [string]$Name = 'telegram-baseline',
    [string]$StartUrl = 'https://web.telegram.org/k/',
    [string]$ExpectedHost = 'web.telegram.org',
    [string[]]$AllowedHttpsRedirectHosts = @(),
    [switch]$AllowLoopbackHttp,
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
    [string]$JscGcTelemetry = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$WebCorePhaseTelemetry = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$SlowScriptTelemetry = 'auto',
    [ValidateSet('auto', 'on', 'off')]
    [string]$ImageDecoderPriorityBoost = 'auto',
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 64 -and $_ -le 4096) })]
    [int]$ImageAsyncDecodeThresholdKB = 0,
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
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 16 -and $_ -le 512) })]
    [int]$MemoryResourceCacheMB = 0,
    [ValidateSet('auto', 'on', 'off')]
    [string]$PageCache = 'auto',
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 100 -and $_ -le 2048) })]
    [int]$MemGuardMB = 0,
    [ValidateScript({ $_ -eq 0 -or ($_ -ge 1000 -and $_ -le 60000) })]
    [int]$WebCorePhaseReportMs = 0,
    [hashtable]$SettingOverrides = @{},
    [switch]$CollectMemoryTimeline,
    [ValidateRange(2, 30)]
    [int]$MemoryPollSeconds = 5,
    [switch]$CleanPerformance,
    [switch]$DiagnosticTrace,
    [switch]$PreserveDeviceArtifacts,
    [switch]$NoDeviceDeletion,
    [switch]$SlackCaptchaProbe,
    [switch]$RequireCaptchaResponse,
    [switch]$WaitForCaptchaResponse,
    [switch]$LeaveAppRunning,
    [switch]$PrivacySelfTest,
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
$remoteRestoreFallback = "$remoteDir/settings.restore-fallback-site-test-$stamp.conf"
$remoteLaunch = "/var/tmp/bb10browser44-site-test-$stamp.pps"
$remotePreserveSharedDir = "$remoteDir/site-test-preserved-$stamp"
$remotePreserveRamDir = "/dev/shmem/bb10browser44-site-test-preserved-$stamp"
$remoteChildLogDir = if ($NoDeviceDeletion) {
    "/dev/shmem/bb10browser44-site-test-child-$stamp"
} else {
    '/dev/shmem'
}
$remoteChildLogPattern = "$remoteChildLogDir/wpe-child-*.stderr.log"
$remoteChildLogPathPattern = '^' +
    [Regex]::Escape($remoteChildLogDir) +
    '/wpe-child-[A-Za-z0-9_.-]+[.]stderr[.]log$'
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
$cpuUsageLog = Join-Path $work 'cpu-usage.log'
$memoryTimelineLog = Join-Path $work 'memory-timeline.log'
$systemLog = Join-Path $work 'system.log'
$domDump = Join-Path $work 'dom-dump.html'
$slackCaptchaLog = Join-Path $work 'slack-captcha.log'
$remoteDomDump = "/accounts/1000/appdata/$DName/data/logs/dom-dump.html"
$remoteProcessMap = "/var/tmp/bb10browser44-site-test-$stamp-webprocess-map.log"
$remoteMemoryProcessSample =
    "/var/tmp/bb10browser44-site-test-$stamp-process-sample.log"
$remoteCpuProcessSample =
    "/var/tmp/bb10browser44-site-test-$stamp-cpu-sample.log"
$remoteSlackCaptchaLog = '/dev/shmem/bb10browser44-slack-captcha.log'
$resultJson = Join-Path $work 'result.json'
$preserveDeviceArtifactsEffective =
    [bool]($PreserveDeviceArtifacts -or $NoDeviceDeletion)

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
         $JscGcTelemetry -eq 'on' -or
         $WebCorePhaseTelemetry -eq 'on' -or
         $SlowScriptTelemetry -eq 'on' -or
         $RequireWebAssembly -or
         -not [string]::IsNullOrWhiteSpace($RequiredDomText))) {
    throw 'CleanPerformance cannot be combined with DOM, capability, trace, telemetry, or CAPTCHA diagnostics'
}
if ($CleanPerformance -and
        $DName -notmatch '^com\.example\.BB10Browser44Debug\.') {
    throw 'CleanPerformance requires the Debug package because Release forces startup timing off'
}

function Invoke-Device {
    param([Parameter(Mandatory = $true)][string]$Command, [switch]$AllowFailure)
    if ($NoDeviceDeletion -and
            $Command -match '(?i)(^|[;&|]\s*)(?:/[^\s;]+/)?(?:rm|[a-z]*mdir|unlink)(?:\s|$)') {
        throw 'NoDeviceDeletion rejected a destructive device command'
    }
    # PowerShell 5.1 promotes PLINK stderr to a terminating ErrorRecord while
    # the script-wide preference is Stop. Capture the native exit status first
    # so AllowFailure works and the outer finally block can always restore the
    # pre-test settings after a transient USB-network disconnect.
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $plink -batch -ssh $target -i $KeyPath $Command 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if (-not $AllowFailure -and $rc -ne 0) {
        throw "Device command failed rc=$rc"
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
        throw 'Could not copy requested device file'
    }
    return $rc -eq 0
}

function Protect-SensitiveText {
    param([AllowNull()][AllowEmptyString()][string]$Text)
    if ([string]::IsNullOrEmpty($Text)) { return $Text }

    # Result artifacts are diagnostic evidence, not a URL archive. Preserve
    # only the scheme and HTTPS authority needed for host-level assertions.
    # All custom-scheme payloads and every URL path/query/fragment are removed
    # before text can reach a result file, JSON object, or console message.
    $uriPattern =
        '(?i)(?<![A-Za-z0-9+.-])(?<scheme>[A-Za-z][A-Za-z0-9+.-]{0,31})://(?<tail>[^\s"''<>]+)'
    $uriEvaluator = [Text.RegularExpressions.MatchEvaluator]{
        param([Text.RegularExpressions.Match]$match)
        $scheme = $match.Groups['scheme'].Value.ToLowerInvariant()
        if ($scheme -ne 'http' -and $scheme -ne 'https') {
            return "${scheme}://redacted.invalid"
        }

        $tail = $match.Groups['tail'].Value
        $authorityEnd = $tail.Length
        foreach ($delimiter in @('/', '?', '#')) {
            $index = $tail.IndexOf($delimiter)
            if ($index -ge 0 -and $index -lt $authorityEnd) {
                $authorityEnd = $index
            }
        }
        $authority = $tail.Substring(0, $authorityEnd)
        $at = $authority.LastIndexOf('@')
        if ($at -ge 0 -and $at + 1 -lt $authority.Length) {
            $authority = $authority.Substring($at + 1)
        }
        if ([string]::IsNullOrWhiteSpace($authority)) {
            return "${scheme}://redacted.invalid"
        }
        return "${scheme}://$authority"
    }
    $safe = [regex]::Replace($Text, $uriPattern, $uriEvaluator)
    $opaqueUriPattern =
        '(?i)(?<![A-Za-z0-9+.-])(?<scheme>[A-Za-z][A-Za-z0-9+.-]{1,31}):(?!//)[^\s"''<>]+'
    $opaqueUriEvaluator = [Text.RegularExpressions.MatchEvaluator]{
        param([Text.RegularExpressions.Match]$match)
        $scheme = $match.Groups['scheme'].Value.ToLowerInvariant()
        return "${scheme}:[redacted]"
    }
    $safe = [regex]::Replace(
        $safe,
        $opaqueUriPattern,
        $opaqueUriEvaluator)

    # Also remove credentials emitted as standalone structured fields rather
    # than as part of a URI. Keep field names so a diagnostic still explains
    # which class of data was intentionally omitted.
    $authorizationPattern =
        '(?i)(?<prefix>\bauthorization\s*[:=]\s*)(?:bearer\s+)?[^\s,"''<>]+'
    $safe = [regex]::Replace(
        $safe,
        $authorizationPattern,
        '${prefix}redacted')
    $secretFieldPattern =
        '(?i)(?<prefix>"?(?:access[_-]?token|refresh[_-]?token|id[_-]?token|token|oauth[_-]?code|password|passwd|secret|credential|cookie|set-cookie)"?\s*[:=]\s*)(?<quote>["'']?)[^"''\s,;}\]]+'
    return [regex]::Replace(
        $safe,
        $secretFieldPattern,
        '${prefix}${quote}redacted')
}

function Protect-SensitiveLines {
    param([AllowNull()][AllowEmptyCollection()][object[]]$Lines)
    if ($null -eq $Lines) { return @() }
    return @($Lines | ForEach-Object {
            Protect-SensitiveText -Text "$_"
        })
}

function Protect-SensitiveFile {
    param([Parameter(Mandatory = $true)][string]$Path)
    if (-not (Test-Path $Path -PathType Leaf)) { return }
    $text = [IO.File]::ReadAllText($Path)
    $safe = Protect-SensitiveText -Text $text
    [IO.File]::WriteAllText($Path, $safe, [Text.Encoding]::UTF8)
}

function Write-Lines {
    param([Parameter(Mandatory = $true)][string]$Path,
          [AllowNull()][AllowEmptyCollection()][object[]]$Lines)
    if ($null -eq $Lines) { $Lines = @() }
    $safeLines = Protect-SensitiveLines -Lines $Lines
    [IO.File]::WriteAllLines(
        $Path, [string[]]@($safeLines), [Text.Encoding]::UTF8)
}

function Get-TimingNavigationEvents {
    param([AllowNull()][AllowEmptyCollection()][object[]]$Lines,
          [Parameter(Mandatory = $true)][string]$Event)
    $records = @()
    $index = 0
    foreach ($lineObject in @($Lines)) {
        $line = "$lineObject"
        $eventPattern = '\bevent=' + [Regex]::Escape($Event) + '\b'
        if ($line -notmatch $eventPattern) {
            $index++
            continue
        }
        if ($line -notmatch '\bgeneration=([0-9]+)\b') {
            $index++
            continue
        }
        $generation = [int64]$Matches[1]
        if ($line -notmatch
                '\buri=(?<scheme>[A-Za-z][A-Za-z0-9+.-]*):(?://(?<authority>[^/?#\s]+))?') {
            $index++
            continue
        }
        $scheme = $Matches['scheme'].ToLowerInvariant()
        $authority = "$($Matches['authority'])"
        $eventHost = $authority
        if ($eventHost -match '^(?<name>[^:]+):[0-9]+$') {
            $eventHost = $Matches['name']
        }
        $records += [pscustomobject]@{
            Index = $index
            Generation = $generation
            Scheme = $scheme
            Host = $eventHost.ToLowerInvariant()
        }
        $index++
    }
    return @($records)
}

$ExpectedHost = $ExpectedHost.Trim().ToLowerInvariant()
$startUri = $null
if (-not [Uri]::TryCreate($StartUrl, [UriKind]::Absolute, [ref]$startUri)) {
    throw 'StartUrl must be an absolute URI'
}
if ($AllowLoopbackHttp -and
        ($startUri.Scheme -cne 'http' -or
        $startUri.Host -cne '127.0.0.1' -or
        $ExpectedHost -cne '127.0.0.1' -or
        $AllowedHttpsRedirectHosts.Count -ne 0)) {
    throw 'AllowLoopbackHttp is restricted to an exact http://127.0.0.1 fixture without redirects'
}
$acceptedNavigationScheme = if ($AllowLoopbackHttp) { 'http' } else { 'https' }
$requestedHttpsHosts = @($ExpectedHost) +
    @($AllowedHttpsRedirectHosts | ForEach-Object {
            if ($null -eq $_) { '' } else { "$_".Trim().ToLowerInvariant() }
        })
$slackPublicRedirectMode = $ExpectedHost -eq 'app.slack.com'
if ($slackPublicRedirectMode) {
    # app.slack.com currently performs an ordinary HTTPS redirect to Slack's
    # public locale page before it may offer a native slack:// deep link.
    $requestedHttpsHosts += 'slack.com'
}
foreach ($hostName in $requestedHttpsHosts) {
    if ([string]::IsNullOrWhiteSpace($hostName) -or
            $hostName -notmatch '^[a-z0-9.-]+$' -or
            $hostName.StartsWith('.') -or $hostName.EndsWith('.') -or
            $hostName.Contains('..')) {
        throw "Invalid exact navigation host: $hostName"
    }
}
$acceptedHttpsHosts = @($requestedHttpsHosts | Sort-Object -Unique)
$acceptedHostPattern = '(?:' +
    (@($acceptedHttpsHosts | ForEach-Object {
                [Regex]::Escape($_)
            }) -join '|') + ')'
# DOM diagnostics embed a host-only URL inside JSON, so a closing quote is a
# valid exact-host boundary alongside path, port, query and whitespace.
$acceptedHttpsUriPattern =
    "${acceptedNavigationScheme}://$acceptedHostPattern(?=[:/?#\s`"]|$)"
$safeStartUrl = Protect-SensitiveText -Text $StartUrl
$safeOutputName = $safeName

if ($PrivacySelfTest) {
    $privacyCases = @(
        [pscustomobject]@{
            Input = 'uri=https://example.test/path?q=dummy#fragment'
            Expected = 'uri=https://example.test'
        },
        [pscustomobject]@{
            Input = 'uri=slack://workspace/magic-login/dummy'
            Expected = 'uri=slack://redacted.invalid'
        },
        [pscustomobject]@{
            Input = 'uri=https://user:dummy@example.test/private'
            Expected = 'uri=https://example.test'
        },
        [pscustomobject]@{
            Input = '{"token":"dummy"}'
            Expected = '{"token":"redacted"}'
        },
        [pscustomobject]@{
            Input = 'GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack'
            Expected = 'GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack'
        },
        [pscustomobject]@{
            Input = 'uri=https://example.test/path(dummy)?token=dummy'
            Expected = 'uri=https://example.test'
        },
        [pscustomobject]@{
            Input = 'uri=slack:workspace/magic-login/dummy'
            Expected = 'uri=slack:[redacted]'
        },
        [pscustomobject]@{
            Input = 'uri=x://single-letter/dummy'
            Expected = 'uri=x://redacted.invalid'
        },
        [pscustomobject]@{
            Input = 'BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7 event=slow-classic-script duration_us=3200000 source_bytes=900000 source_kind=http source_host=m.naver.com source_path=/static/main.js'
            Expected = 'BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7 event=slow-classic-script duration_us=3200000 source_bytes=900000 source_kind=http source_host=m.naver.com source_path=/static/main.js'
        }
    )
    foreach ($privacyCase in $privacyCases) {
        $actual = Protect-SensitiveText -Text $privacyCase.Input
        if ($actual -cne $privacyCase.Expected) {
            throw 'Privacy self-test output mismatch'
        }
        if ((Protect-SensitiveText -Text $actual) -cne $actual) {
            throw 'Privacy self-test idempotency mismatch'
        }
    }
    "WPE2444_SITE_TEST_PRIVACY_SELF_TEST_OK cases=$($privacyCases.Count)"
    exit 0
}

foreach ($required in @($settingsHelper, $plink, $pscp, $KeyPath)) {
    if (-not (Test-Path $required)) { throw "Required path not found: $required" }
}
New-Item -ItemType Directory -Force $work | Out-Null
. $settingsHelper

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
$effectiveJscGcTelemetry = if ($CleanPerformance -and
        $JscGcTelemetry -eq 'auto') {
    'off'
} else {
    $JscGcTelemetry
}
$effectiveWebCorePhaseTelemetry = if ($CleanPerformance -and
        $WebCorePhaseTelemetry -eq 'auto') {
    'off'
} else {
    $WebCorePhaseTelemetry
}
$effectiveSlowScriptTelemetry = if ($CleanPerformance -and
        $SlowScriptTelemetry -eq 'auto') {
    'off'
} else {
    $SlowScriptTelemetry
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
$memoryTimeline = @()
$systemLines = @()
$launchAttempts = 0
$launchDetectionSeconds = 0.0
$waitOutcome = 'fixed-duration'
$waitedSecondsActual = 0.0
$sessionPreserved = $false
$settingsBeforeSha256 = ''
$settingsTestSha256 = ''
$childLogIsolation = 'not-reached'
$childLogBaseline = @{}
$cpuUsage = @()
$requiredTextFoundInRawEvidence =
    [string]::IsNullOrWhiteSpace($RequiredDomText)

try {
    Invoke-Device "mkdir -p $remoteDir; test -f $remoteSettings; cp -p $remoteSettings $remoteBackup; sync" | Out-Null
    $backupCreated = $true
    Copy-FromDevice $remoteBackup $settingsBefore | Out-Null
    $settingsBeforeSha256 =
        (Get-FileHash -Algorithm SHA256 $settingsBefore).Hash.ToLowerInvariant()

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
    if ($MemoryResourceCacheMB -gt 0) {
        $testSettings['memory-resource-cache-mb'] =
            "$MemoryResourceCacheMB"
    }
    if ($PageCache -ne 'auto') {
        $testSettings['page-cache'] = $PageCache
    }
    if ($MemGuardMB -gt 0) {
        $testSettings['mem-guard'] = "$MemGuardMB"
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
    if ($effectiveJscGcTelemetry -ne 'auto') {
        $testSettings['jsc-gc-telemetry'] =
            $effectiveJscGcTelemetry
    }
    if ($effectiveWebCorePhaseTelemetry -ne 'auto') {
        $testSettings['webcore-phase-telemetry'] =
            $effectiveWebCorePhaseTelemetry
    }
    if ($effectiveSlowScriptTelemetry -ne 'auto') {
        $testSettings['slow-script-telemetry'] =
            $effectiveSlowScriptTelemetry
    }
    if ($ImageDecoderPriorityBoost -ne 'auto') {
        $testSettings['image-decoder-priority-boost'] =
            $ImageDecoderPriorityBoost
    }
    if ($ImageAsyncDecodeThresholdKB -gt 0) {
        $testSettings['image-async-decode-threshold-kb'] =
            "$ImageAsyncDecodeThresholdKB"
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
    if ($WebCorePhaseReportMs -gt 0) {
        $testSettings['webcore-phase-report-ms'] = "$WebCorePhaseReportMs"
    }
    # b166 harness: generic single-key overrides for A/B candidates without a
    # dedicated parameter (e.g. fcp-image-admission). Applied last so an
    # explicit override wins over the typed parameters above.
    foreach ($overrideKey in @($SettingOverrides.Keys)) {
        if ("$overrideKey" -cnotmatch '^[a-z0-9-]{2,64}$') {
            throw "Unsafe settings override key: $overrideKey"
        }
        $overrideValue = "$($SettingOverrides[$overrideKey])"
        if ($overrideValue -cnotmatch '^[A-Za-z0-9._/-]{1,128}$') {
            throw "Unsafe settings override value for ${overrideKey}: $overrideValue"
        }
        $testSettings["$overrideKey"] = $overrideValue
    }
    if ($NoDeviceDeletion) {
        if ($SettingOverrides.ContainsKey('child-log-dir')) {
            throw 'NoDeviceDeletion reserves child-log-dir for an isolated per-run RAM directory'
        }
        $testSettings['child-log-dir'] = $remoteChildLogDir
    }
    Set-BB10Browser44ConsolidatedSettings -Device $DeviceHost `
        -Values $testSettings `
        -NoDeviceDeletion:$NoDeviceDeletion | Out-Null
    Copy-FromDevice $remoteSettings $settingsTest | Out-Null
    $settingsTestSha256 =
        (Get-FileHash -Algorithm SHA256 $settingsTest).Hash.ToLowerInvariant()
    if ($NoDeviceDeletion) {
        Invoke-Device (
            "test ! -e $remoteChildLogDir; " +
            "mkdir -p $remoteChildLogDir; chmod 777 $remoteChildLogDir; " +
            "test -d $remoteChildLogDir; test ! -L $remoteChildLogDir") |
            Out-Null
    }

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
    if ($preserveDeviceArtifactsEffective) {
        $preserveSharedCommand =
            "mkdir -p $remotePreserveSharedDir $remotePreserveRamDir; " +
            "for f in $remoteDir/debug.log $remoteDir/stderr.log $remoteDomDump; do " +
            "[ -f `"`$f`" ] || continue; test ! -L `"`$f`"; " +
            "mv `"`$f`" $remotePreserveSharedDir/; done; " +
            "for f in /dev/shmem/bb10browser44-timing.log /dev/shmem/wpe-child-*.stderr.log $remoteSlackCaptchaLog; do " +
            "[ -f `"`$f`" ] || continue; test ! -L `"`$f`"; " +
            "mv `"`$f`" $remotePreserveRamDir/; done; " +
            "test ! -e $remoteProcessMap"
        Invoke-Device $preserveSharedCommand | Out-Null
    } else {
        Invoke-Device "rm -f $remoteDir/debug.log $remoteDir/stderr.log /dev/shmem/bb10browser44-timing.log /dev/shmem/wpe-child-*.stderr.log $remoteSlackCaptchaLog $remoteDomDump $remoteProcessMap" | Out-Null
    }
    # b166 harness: prove per-run child-log isolation before launching. The
    # old fused purge+launch raced at least once (B160 collected logs were
    # exact byte-prefixes of each other), so verify emptiness explicitly and
    # record any leftover instead of silently accumulating.
    $childLogIsolation = 'clean'
    $childLogLeftover = @(Invoke-Device `
        "ls $remoteChildLogPattern 2>/dev/null" -AllowFailure |
        Where-Object { $_ -match 'wpe-child' })
    if ($NoDeviceDeletion) {
        $baselineLines = @(Invoke-Device (
            "for f in $remoteChildLogPattern; do " +
            '[ -f "$f" ] || continue; wc -c "$f"; done') -AllowFailure)
        foreach ($baselineLine in $baselineLines) {
            if ("$baselineLine" -match '^\s*([0-9]+)\s+(\S+)\s*$') {
                $baselineBytesText = $Matches[1]
                $baselinePath = $Matches[2]
                if ($baselinePath -match $remoteChildLogPathPattern) {
                    $childLogBaseline[$baselinePath] =
                        [int64]$baselineBytesText
                }
            }
        }
        $childLogIsolation = if ($childLogBaseline.Count -gt 0) {
            'delta-baseline-recorded'
        } else {
            'delta-baseline-empty'
        }
        "SITE_TEST_CHILD_LOG_BASELINE name=$safeOutputName files=$($childLogBaseline.Count) bytes=$((@($childLogBaseline.Values) | Measure-Object -Sum).Sum)"
    } elseif ($childLogLeftover.Count -gt 0) {
        $childLogIsolation = 'leftover-detected'
        "SITE_TEST_CHILD_LOG_LEFTOVER name=$safeOutputName files=$($childLogLeftover -join ',')"
    }
    Invoke-Device "($mapWatcher) > $remoteProcessMap 2>&1 & cat $remoteLaunch > /pps/system/navigator/control" | Out-Null
    $launchAttempts = 1
    $launchCheck = Wait-AppProcessLaunch -ProcessDName $DName
    $launchDetectionSeconds += $launchCheck.ElapsedSeconds
    if (-not $launchCheck.Detected) {
        "SITE_TEST_LAUNCH_RETRY name=$safeOutputName attempt=2 dname=$DName"
        Invoke-Device "cat $remoteLaunch > /pps/system/navigator/control" | Out-Null
        $launchAttempts = 2
        $launchCheck = Wait-AppProcessLaunch -ProcessDName $DName
        $launchDetectionSeconds += $launchCheck.ElapsedSeconds
    }
    if (-not $launchCheck.Detected) {
        throw "Site test app launch not detected after initial Navigator request and one resend dname=$DName elapsed_seconds=$launchDetectionSeconds"
    }
    $testStarted = $true
    "SITE_TEST_LAUNCH_OK name=$safeOutputName attempts=$launchAttempts detection_seconds=$launchDetectionSeconds dname=$DName"
    "SITE_TEST_WAIT name=$safeOutputName seconds=$WaitSeconds wait_for_captcha_response=$([bool]$WaitForCaptchaResponse) url=$safeStartUrl"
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
            "SITE_TEST_CAPTCHA_RESPONSE name=$safeOutputName elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
            # Preserve a short post-response window so Slack's own
            # navigation/API result is captured before settings restore.
            Start-Sleep -Seconds 10
        } elseif (@($probeState | Where-Object {
                    ("$($_)").Trim() -eq 'CAPTCHA_PROCESS_EXITED'
                }).Count -gt 0) {
            $waitOutcome = 'process-exited'
            "SITE_TEST_PROCESS_EXITED name=$safeOutputName elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
        } else {
            "SITE_TEST_CAPTCHA_WAIT_LIMIT name=$safeOutputName elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
        }
    } elseif ($CollectMemoryTimeline) {
        # One persistent SSH session avoids launch-time contention while still
        # preserving a 5-second UI/Web/Network data-size timeline. pidin's
        # process code column contains shared mappings, so the independent
        # data column is retained instead of being mislabeled as private RSS.
        $memorySampleCleanup = if ($NoDeviceDeletion) { ':' } else {
            "rm -f $remoteMemoryProcessSample"
        }
        $remoteMemoryWait = (
            'test ! -e {3}; start=$SECONDS; i=0; ' +
            'while [ $(expr $SECONDS - $start) -lt {0} ]; do ' +
            'echo MEMORY_SAMPLE_BEGIN index=$i; ' +
            'grep -E ''^(MemTotal|MemFree):'' /proc/meminfo 2>/dev/null; ' +
            'pidin ar 2>/dev/null > {3}; ' +
            'u=$(grep '' {2}$'' {3} | awk ''{{ print $1; exit }}''); ' +
            'w=$(grep ''/apps/{2}/native/libexec/wpe-webkit-2.0/WPEWebProcess[.]bin'' {3} | awk ''{{ print $1; exit }}''); ' +
            'n=$(grep ''/apps/{2}/native/libexec/wpe-webkit-2.0/WPENetworkProcess[.]bin'' {3} | awk ''{{ print $1; exit }}''); ' +
            'echo MEMORY_ROLE role=ui pid=${{u:-0}}; ' +
            'if [ -n "$u" ]; then pidin -p $u -F %a,%c,%d,%m,%n 2>/dev/null | sed -n ''2p''; fi; ' +
            'echo MEMORY_ROLE role=web pid=${{w:-0}}; ' +
            'if [ -n "$w" ]; then pidin -p $w -F %a,%c,%d,%m,%n 2>/dev/null | sed -n ''2p''; fi; ' +
            'echo MEMORY_ROLE role=network pid=${{n:-0}}; ' +
            'if [ -n "$n" ]; then pidin -p $n -F %a,%c,%d,%m,%n 2>/dev/null | sed -n ''2p''; fi; ' +
            'if [ -z "$u" ] || [ -z "$w" ] || [ -z "$n" ]; then ' +
            'echo MEMORY_CORE_EXITED index=$i; echo MEMORY_SAMPLE_END; ' +
            '{4}; exit 0; fi; ' +
            'echo MEMORY_SAMPLE_END; sleep {1}; ' +
            'i=$(expr "$i" + 1); done; {4}; ' +
            'echo MEMORY_WAIT_LIMIT elapsed=$(expr $SECONDS - $start); exit 0'
        ) -f $WaitSeconds, $MemoryPollSeconds, $DName,
            $remoteMemoryProcessSample, $memorySampleCleanup
        $memoryTimeline = Invoke-Device $remoteMemoryWait -AllowFailure
        if (@($memoryTimeline | Where-Object {
                    "$($_)" -match '^MEMORY_CORE_EXITED\b'
                }).Count -gt 0) {
            $waitOutcome = 'process-exited'
            "SITE_TEST_PROCESS_EXITED name=$safeOutputName elapsed_seconds=$([Math]::Round($waitWatch.Elapsed.TotalSeconds, 3))"
        } else {
            $waitOutcome = 'memory-wait-limit'
        }
        $waitWatch.Stop()
        # Capture the live slog2 tail before settings restore and relaunch can
        # overwrite the closest system-level evidence of an OS memory action.
        $systemLines = Invoke-Device `
            'slog2info -S -n 2>/dev/null | tail -2000' -AllowFailure
    } else {
        Start-Sleep -Seconds $WaitSeconds
    }
    $waitWatch.Stop()
    $waitedSecondsActual = [Math]::Round(
        $waitWatch.Elapsed.TotalSeconds, 3)

    $debug = Invoke-Device "cat $remoteDir/debug.log 2>/dev/null" -AllowFailure
    $stderr = Invoke-Device "cat $remoteDir/stderr.log 2>/dev/null" -AllowFailure
    $timing = Invoke-Device 'cat /dev/shmem/bb10browser44-timing.log 2>/dev/null' -AllowFailure
    if ($NoDeviceDeletion) {
        $childPaths = @(Invoke-Device (
            "for f in $remoteChildLogPattern; do " +
            '[ -f "$f" ] || continue; echo "$f"; done') -AllowFailure |
            ForEach-Object { "$($_)".Trim() } |
            Where-Object {
                $_ -match $remoteChildLogPathPattern
            } | Sort-Object -Unique)
        $childDeltaCommands = @()
        foreach ($childPath in $childPaths) {
            $baselineBytes = if ($childLogBaseline.ContainsKey($childPath)) {
                [int64]$childLogBaseline[$childPath]
            } else {
                0L
            }
            $childDeltaCommands += ((
                'echo CHILD_LOG_DELTA_BEGIN path={0} baseline_bytes={1}; ' +
                's=$(wc -c < {0}); ' +
                'if [ "$s" -ge {1} ]; then ' +
                'dd if={0} bs=1 skip={1} 2>/dev/null; ' +
                'else cat {0}; fi; echo; ' +
                'echo CHILD_LOG_DELTA_END path={0} current_bytes=$s') -f
                    $childPath, $baselineBytes)
        }
        $children = if ($childDeltaCommands.Count -gt 0) {
            Invoke-Device ($childDeltaCommands -join '; ') -AllowFailure
        } else {
            @()
        }
    } else {
        $children = Invoke-Device `
            'cat /dev/shmem/wpe-child-*.stderr.log 2>/dev/null' `
            -AllowFailure
    }
    $processes = Invoke-Device 'pidin ar 2>/dev/null | grep BB10Browser44' -AllowFailure
    # b166 harness: cumulative user/system CPU seconds per core process. All
    # three processes started fresh at launch, so collection-time totals are
    # this run's CPU cost without needing a start sample. Network-noise
    # resistant companion to wall-clock load times.
    $cpuSampleCleanup = if ($NoDeviceDeletion) { ':' } else {
        "rm -f $remoteCpuProcessSample"
    }
    $cpuUsage = @(Invoke-Device (
        'pidin ar 2>/dev/null > {1}; ' +
        'u=$(grep '' {0}$'' {1} | awk ''{{ print $1; exit }}''); ' +
        'w=$(grep ''WPEWebProcess[.]bin'' {1} | awk ''{{ print $1; exit }}''); ' +
        'n=$(grep ''WPENetworkProcess[.]bin'' {1} | awk ''{{ print $1; exit }}''); ' +
        'for p in "$u" "$w" "$n"; do ' +
        'if [ -n "$p" ]; then pidin -p "$p" -F %a,%n,%u,%v 2>/dev/null | sed -n ''2p''; fi; ' +
        'done; {2}' -f $DName, $remoteCpuProcessSample,
            $cpuSampleCleanup) -AllowFailure)
    if (-not $requiredTextFoundInRawEvidence -and
            -not [string]::IsNullOrWhiteSpace($RequiredDomText)) {
        $requiredTextFoundInRawEvidence =
            (($debug -join "`n").Contains($RequiredDomText))
    }
    $debug = Protect-SensitiveLines -Lines $debug
    $stderr = Protect-SensitiveLines -Lines $stderr
    $timing = Protect-SensitiveLines -Lines $timing
    $children = Protect-SensitiveLines -Lines $children
    $processes = Protect-SensitiveLines -Lines $processes
    $memoryTimeline = Protect-SensitiveLines -Lines $memoryTimeline
    $systemLines = Protect-SensitiveLines -Lines $systemLines
    Write-Lines $debugLog $debug
    Write-Lines $stderrLog $stderr
    Write-Lines $timingLog $timing
    Write-Lines $childLog $children
    Write-Lines $processLog $processes
    Write-Lines $cpuUsageLog $cpuUsage
    if ($CollectMemoryTimeline) {
        Write-Lines $memoryTimelineLog $memoryTimeline
        Write-Lines $systemLog $systemLines
    }
    Copy-FromDevice $remoteProcessMap $processMapLog -AllowFailure | Out-Null
    $domDumpCopied =
        Copy-FromDevice $remoteDomDump $domDump -AllowFailure
    if ($domDumpCopied) {
        if (-not $requiredTextFoundInRawEvidence -and
                -not [string]::IsNullOrWhiteSpace($RequiredDomText)) {
            $requiredTextFoundInRawEvidence =
                [IO.File]::ReadAllText($domDump).Contains($RequiredDomText)
        }
        Protect-SensitiveFile -Path $domDump
    }
    Protect-SensitiveFile -Path $processMapLog
    if ($SlackCaptchaProbe) {
        $slackCaptchaCopied = Copy-FromDevice $remoteSlackCaptchaLog `
            $slackCaptchaLog -AllowFailure
        if ($slackCaptchaCopied) {
            Protect-SensitiveFile -Path $slackCaptchaLog
        }
    }
}
catch {
    $testError = Protect-SensitiveText -Text $_.Exception.Message
}
finally {
    if ($backupCreated) {
        $restoreFailure = ''
        $relaunchFailure = ''
        try {
            if ($preserveDeviceArtifactsEffective) {
                $restore = Invoke-Device "test ! -e $remoteRestoreTemp; cp -p $remoteBackup $remoteRestoreTemp; chmod 644 $remoteRestoreTemp; mv $remoteRestoreTemp $remoteSettings; sync"
            } else {
                $restore = Invoke-Device "rm -f $remoteRestoreTemp; cp -p $remoteBackup $remoteRestoreTemp; chmod 644 $remoteRestoreTemp; mv $remoteRestoreTemp $remoteSettings; sync"
            }
            Write-Lines (Join-Path $work 'restore.log') $restore
            Copy-FromDevice $remoteSettings $settingsRestored | Out-Null
            $beforeHash = (Get-FileHash -Algorithm SHA256 $settingsBefore).Hash
            $restoredHash = (Get-FileHash -Algorithm SHA256 $settingsRestored).Hash
            if ($beforeHash -ne $restoredHash) {
                throw "Restored settings hash mismatch before=$beforeHash restored=$restoredHash"
            }
        }
        catch {
            $primaryRestoreFailure =
                Protect-SensitiveText -Text $_.Exception.Message
            try {
                $fallbackRestoreTemp = if ($preserveDeviceArtifactsEffective) {
                    $remoteRestoreFallback
                } else {
                    $remoteRestoreTemp
                }
                & $pscp -batch -scp -i $KeyPath $settingsBefore "${target}:$fallbackRestoreTemp" | Out-Null
                if ($LASTEXITCODE -ne 0) { throw 'Could not upload local settings backup for restore fallback' }
                Invoke-Device "chmod 644 $fallbackRestoreTemp; mv $fallbackRestoreTemp $remoteSettings; sync" | Out-Null
                Copy-FromDevice $remoteSettings $settingsRestored | Out-Null
                $beforeHash = (Get-FileHash -Algorithm SHA256 $settingsBefore).Hash
                $restoredHash = (Get-FileHash -Algorithm SHA256 $settingsRestored).Hash
                if ($beforeHash -ne $restoredHash) {
                    throw "Fallback settings hash mismatch before=$beforeHash restored=$restoredHash"
                }
            }
            catch {
                $fallbackRestoreFailure =
                    Protect-SensitiveText -Text $_.Exception.Message
                $restoreFailure =
                    "primary=$primaryRestoreFailure fallback=$fallbackRestoreFailure"
            }
        }
        $leaveRequestedSessionAlive = $false
        if ($LeaveAppRunning -and $testStarted) {
            try {
                $leaveRequestedSessionAlive =
                    Test-AppProcessPresent -ProcessDName $DName
            }
            catch {
                $leaveRequestedSessionAlive = $false
            }
        }
        if (($WaitForCaptchaResponse -and
                $waitOutcome -eq 'captcha-response') -or
                $leaveRequestedSessionAlive) {
            # The settings file is already restored byte-for-byte above. Keep
            # the successful in-memory session alive so the operator can
            # inspect or keep using it. The next natural app launch will read
            # the restored production settings. This explicit path prevents a
            # completed timed test from killing a page the operator has begun
            # using while evidence collection was still running.
            $sessionPreserved = $true
            $sessionPreserveReason = if ($leaveRequestedSessionAlive) {
                'operator-live-session'
            } else {
                'captcha-response'
            }
            "SITE_TEST_SESSION_PRESERVED name=$safeOutputName reason=$sessionPreserveReason"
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
                $relaunchFailure =
                    Protect-SensitiveText -Text $_.Exception.Message
            }
        }
        if (-not $preserveDeviceArtifactsEffective) {
            Invoke-Device "rm -f $remoteRestoreTemp $remoteLaunch $remoteProcessMap" -AllowFailure | Out-Null
        }
        if (-not $NoDeviceDeletion) {
            Invoke-Device "rm -f $remoteMemoryProcessSample $remoteCpuProcessSample" `
                -AllowFailure | Out-Null
        }
        # Preserve the on-device backup whenever either half of recovery
        # fails. It is the only independent rollback source if a later launch
        # or manual investigation is required.
        if (-not $preserveDeviceArtifactsEffective -and
                -not $restoreFailure -and -not $relaunchFailure) {
            Invoke-Device "rm -f $remoteBackup" -AllowFailure | Out-Null
        }
        if ($restoreFailure -or $relaunchFailure) {
            $restoreError = "restore=$restoreFailure relaunch=$relaunchFailure"
        }
    }
}

$artifactSanitizationFailures = @()
foreach ($artifactPath in @(
        $settingsBefore,
        $settingsTest,
        $settingsRestored,
        $debugLog,
        $stderrLog,
        $timingLog,
        $childLog,
        $processLog,
        $processMapLog,
        $memoryTimelineLog,
        $systemLog,
        $domDump,
        $slackCaptchaLog,
        (Join-Path $work 'restore.log'))) {
    if (-not (Test-Path $artifactPath -PathType Leaf)) { continue }
    try {
        Protect-SensitiveFile -Path $artifactPath
    }
    catch {
        # A generated evidence file must never survive in raw form if the
        # privacy boundary cannot rewrite it successfully.
        Remove-Item -Force $artifactPath -ErrorAction SilentlyContinue
        $artifactSanitizationFailures +=
            "$(Split-Path $artifactPath -Leaf):$($_.Exception.Message)"
    }
}
if ($artifactSanitizationFailures.Count -gt 0) {
    throw "Site-test artifact sanitization failed: $($artifactSanitizationFailures -join ' | ')"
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
$hostPattern = $acceptedHostPattern
$fatalPattern = 'APP CRASH_SIGNAL|GATE7_WEB_PROCESS_TERMINATED|event=WEB_PROCESS_TERMINATED|WEB_PROCESS_DEAD_FINAL|GATE6_LOAD_TIMEOUT_NONDESTRUCTIVE|webkit load-failed|ASSERTION FAILED|Segmentation fault|SIG(?:SEGV|BUS|ABRT)|signal=0?(?:6|7|11)\b|Abort trap'
$genericCommitted =
    $debugText -match "GATE5_URI_CHANGED uri=$acceptedHttpsUriPattern" -or
    $debugText -match "GATE8_COMMIT_BEGIN url=$acceptedHttpsUriPattern" -or
    $timingText -match
        "event=NAV_COMMIT\b[^\r\n]*\buri=$acceptedHttpsUriPattern"
$genericLoadFinished =
    $debugText -match
        "GATE5_LOAD_FINISHED [^\r\n]*url=$acceptedHttpsUriPattern" -or
    $timingText -match
        "event=NAV_LOAD_FINISHED\b[^\r\n]*\buri=$acceptedHttpsUriPattern"

$navCommitEvents =
    @(Get-TimingNavigationEvents -Lines $timing -Event 'NAV_COMMIT')
$navLoadEvents =
    @(Get-TimingNavigationEvents -Lines $timing -Event 'NAV_LOAD_FINISHED')
$navStartEvents =
    @(Get-TimingNavigationEvents -Lines $timing -Event 'NAV_START')
$lastStartEvent = $navStartEvents | Select-Object -Last 1
$lastCommitEvent = $navCommitEvents | Select-Object -Last 1
$lastLoadEvent = $navLoadEvents | Select-Object -Last 1
$finalHttpsHost = ''
$finalHttpsGeneration = -1
$finalHttpsNavigationReady = $false
if ($lastStartEvent -and $lastCommitEvent -and $lastLoadEvent -and
        $lastStartEvent.Generation -eq $lastCommitEvent.Generation -and
        $lastCommitEvent.Generation -eq $lastLoadEvent.Generation -and
        $lastStartEvent.Index -lt $lastCommitEvent.Index -and
        $lastCommitEvent.Index -lt $lastLoadEvent.Index -and
        $lastStartEvent.Scheme -eq 'https' -and
        $lastCommitEvent.Scheme -eq 'https' -and
        $lastLoadEvent.Scheme -eq 'https' -and
        $acceptedHttpsHosts -contains $lastStartEvent.Host -and
        $lastCommitEvent.Host -eq $lastLoadEvent.Host -and
        $acceptedHttpsHosts -contains $lastLoadEvent.Host) {
    $finalHttpsHost = $lastLoadEvent.Host
    $finalHttpsGeneration = $lastLoadEvent.Generation
    $finalHttpsNavigationReady = $true
}
$httpsRedirectObserved = $finalHttpsNavigationReady -and
    $finalHttpsHost -ne $ExpectedHost
$slackCustomSchemeBlocked =
    $debugText -match
        'GATE5_CUSTOM_SCHEME_BLOCKED\b[^\r\n]*\bscheme=slack\b'

if ($slackPublicRedirectMode) {
    # For the app.slack.com shell test, the terminal evidence must be one
    # matched HTTPS commit/load generation. An earlier good Slack page cannot
    # mask a later about:blank or custom-scheme navigation.
    $committed = $finalHttpsNavigationReady
    $loadFinished = $finalHttpsNavigationReady
} else {
    $committed = $genericCommitted -or
        ($AllowLoopbackHttp -and $genericLoadFinished)
    $loadFinished = $genericLoadFinished
}
$domLines = @($debug | Where-Object {
        $_ -match 'GATE6_DOM_DIAG_OK' -and
        $_ -match $acceptedHttpsUriPattern
    })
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
$requiredTextFound = $requiredTextFoundInRawEvidence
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
$domEvidenceSatisfied = $slackPublicRedirectMode -or
    $effectiveDomProbe -eq 'off' -or $domSubstantial
$cleanTimingReady = if ($slackPublicRedirectMode) {
    $finalHttpsNavigationReady
} else {
    -not $CleanPerformance -or
        ($timingText -match 'event=NAV_COMMIT\b' -and
         $timingText -match 'event=NAV_LOAD_FINISHED\b')
}
$recordedSettingOverrides = [ordered]@{}
foreach ($overrideKey in @($SettingOverrides.Keys | Sort-Object)) {
    $recordedSettingOverrides["$overrideKey"] =
        "$($SettingOverrides[$overrideKey])"
}
$success = $committed -and $loadFinished -and $domEvidenceSatisfied -and
    $telegramReady -and $requiredTextFound -and $wasmReady -and
    $captchaEvidenceSatisfied -and $cleanTimingReady -and
    $processAlive -and -not $fatal

$result = [ordered]@{
    name = $safeName
    url = $safeStartUrl
    expected_host = $ExpectedHost
    accepted_https_hosts = @($acceptedHttpsHosts)
    allow_loopback_http = [bool]$AllowLoopbackHttp
    slack_public_redirect_mode = [bool]$slackPublicRedirectMode
    https_redirect_observed = [bool]$httpsRedirectObserved
    final_https_host = $finalHttpsHost
    final_https_generation = $finalHttpsGeneration
    final_https_navigation_ready = [bool]$finalHttpsNavigationReady
    slack_custom_scheme_blocked = [bool]$slackCustomSchemeBlocked
    mode = $Mode
    ua = $effectiveUa
    ua_preset = $Ua
    html5_database = $Html5Database
    clean_performance = [bool]$CleanPerformance
    jsc_jit = $effectiveJscJit
    jsc_concurrent_jit = $effectiveJscConcurrentJit
    jsc_concurrent_gc = $effectiveJscConcurrentGc
    jsc_gc_markers = $JscGcMarkers
    jsc_gc_telemetry = $effectiveJscGcTelemetry
    webcore_phase_telemetry = $effectiveWebCorePhaseTelemetry
    slow_script_telemetry = $effectiveSlowScriptTelemetry
    image_decoder_priority_boost = $ImageDecoderPriorityBoost
    image_async_decode_threshold_kb = $ImageAsyncDecodeThresholdKB
    setting_overrides = $recordedSettingOverrides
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
    memory_resource_cache_mb = $MemoryResourceCacheMB
    page_cache = $PageCache
    mem_guard_mb = $MemGuardMB
    collect_memory_timeline = [bool]$CollectMemoryTimeline
    memory_poll_seconds = $MemoryPollSeconds
    memory_sample_count = @($memoryTimeline | Where-Object {
            "$($_)" -match '^MEMORY_SAMPLE_BEGIN\b'
        }).Count
    memory_core_exit_observed = @($memoryTimeline | Where-Object {
            "$($_)" -match '^MEMORY_CORE_EXITED\b'
        }).Count -gt 0
    diagnostic_trace = [bool]$DiagnosticTrace
    preserve_device_artifacts = $preserveDeviceArtifactsEffective
    no_device_deletion = [bool]$NoDeviceDeletion
    child_log_directory = $remoteChildLogDir
    preserved_shared_directory = if ($preserveDeviceArtifactsEffective) {
        $remotePreserveSharedDir
    } else {
        ''
    }
    preserved_ram_directory = if ($preserveDeviceArtifactsEffective) {
        $remotePreserveRamDir
    } else {
        ''
    }
    slack_captcha_probe = [bool]$SlackCaptchaProbe
    require_captcha_response = [bool]$RequireCaptchaResponse
    wait_for_captcha_response = [bool]$WaitForCaptchaResponse
    leave_app_running = [bool]$LeaveAppRunning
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
    required_dom_text =
        (Protect-SensitiveText -Text $RequiredDomText)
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
    settings_before_sha256 = $settingsBeforeSha256
    settings_test_sha256 = $settingsTestSha256
    child_log_isolation = $childLogIsolation
    cpu_usage = @($cpuUsage)
    result_dir = "$work"
}
$prettyResultJson = Protect-SensitiveText -Text (
    $result | ConvertTo-Json -Depth 8)
$compactResultJson = Protect-SensitiveText -Text (
    $result | ConvertTo-Json -Depth 8 -Compress)
$prettyResultJson | Set-Content -Encoding ASCII $resultJson
$compactResultJson | Write-Output
if (-not $success) { exit 2 }
"WPE2444_SITE_TEST_OK name=$safeOutputName result=$work"
