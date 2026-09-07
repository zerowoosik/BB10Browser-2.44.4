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
    [switch]$AttributionSelfTest,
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
$timingHelper = Join-Path $root 'tools\device\TimingSession.ps1'
. $timingHelper
$timingHelperSha256 = (Get-FileHash -LiteralPath $timingHelper -Algorithm SHA256).Hash.ToLowerInvariant()
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$harnessSourceSha256 = (Get-FileHash -LiteralPath $PSCommandPath `
    -Algorithm SHA256).Hash.ToLowerInvariant()
$remoteDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteSettings = "$remoteDir/settings.conf"
$stamp = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$([Guid]::NewGuid().ToString('N').Substring(0,8))"
$runToken = "wpe2444-site-$stamp"
$processWatcherMaxSeconds = [int]$WaitSeconds + 180
$processWatcherMaxSamples = [int]$WaitSeconds + 180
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
$processMapScript = Join-Path $work 'webprocess-map-watcher.sh'
$processLifecycleScript = Join-Path $work 'process-lifecycle-watcher.sh'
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
$remoteProcessMapScript =
    "/var/tmp/bb10browser44-site-test-$stamp-webprocess-map-watcher.sh"
$remoteProcessLifecycle =
    "/var/tmp/bb10browser44-site-test-$stamp-process-lifecycle.log"
$remoteProcessLifecycleStop =
    "/var/tmp/bb10browser44-site-test-$stamp-process-lifecycle.stop"
$remoteProcessLifecycleSample =
    "/var/tmp/bb10browser44-site-test-$stamp-process-lifecycle-sample.log"
$remoteProcessLifecycleState =
    "/var/tmp/bb10browser44-site-test-$stamp-process-lifecycle-state.log"
$remoteProcessLifecycleScript =
    "/var/tmp/bb10browser44-site-test-$stamp-process-lifecycle-watcher.sh"
$remoteMemoryProcessSample =
    "/var/tmp/bb10browser44-site-test-$stamp-process-sample.log"
$remoteCpuProcessSample =
    "/var/tmp/bb10browser44-site-test-$stamp-cpu-sample.log"
$remoteSlackCaptchaLog = '/dev/shmem/bb10browser44-slack-captcha.log'
$resultJson = Join-Path $work 'result.json'
$processLifecycleLog = Join-Path $work 'process-lifecycle.log'
$preserveDeviceArtifactsEffective =
    [bool]($PreserveDeviceArtifacts -or $NoDeviceDeletion)

if ($RecaptchaHandshakeTimeoutMs -ne 0 -and
        $RecaptchaHandshakeTimeoutMs -lt 30000) {
    throw 'RecaptchaHandshakeTimeoutMs must be 0 (preserve current setting) or at least 30000'
}
if ($DName -cnotmatch '^[A-Za-z0-9._-]{1,200}$') {
    throw 'DName contains characters that are unsafe for exact process attribution'
}
$deviceUiImage = $DName
$deviceWebImage =
    "/apps/$DName/native/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
$deviceNetworkImage =
    "/apps/$DName/native/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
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
if ($DName -notmatch '^com\.example\.BB10Browser44Debug\.') {
    throw 'SiteTest requires the Debug package because Release forces startup timing off; use a separate Release launch smoke check'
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

function Get-ExactCoreProcesses {
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Lines,
        [Parameter(Mandatory = $true)][string]$ProcessDName
    )

    $uiImage = $ProcessDName
    $webImage =
        "/apps/$ProcessDName/native/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
    $networkImage =
        "/apps/$ProcessDName/native/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
    $records = [Collections.Generic.List[object]]::new()
    foreach ($lineObject in @($Lines)) {
        $line = "$lineObject"
        if ($line -notmatch '^\s*(?<pid>[0-9]+)\s+(?<image>\S+)') {
            continue
        }
        $processPid = [int64]$Matches['pid']
        $image = $Matches['image']
        $role = if ($image -ceq $uiImage) {
            'ui'
        }
        elseif ($image -ceq $webImage) {
            'web'
        }
        elseif ($image -ceq $networkImage) {
            'network'
        }
        else {
            ''
        }
        if ($role) {
            $records.Add([pscustomobject]@{
                    Role = $role
                    Pid = $processPid
                    Image = $image
                    Line = $line
                })
        }
    }
    @($records.ToArray() | Sort-Object Role, Pid)
}

function Get-SiblingBrowserProcesses {
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Lines,
        [Parameter(Mandatory = $true)][string]$TargetDName
    )

    $records = [Collections.Generic.List[object]]::new()
    foreach ($lineObject in @($Lines)) {
        $line = "$lineObject"
        if ($line -notmatch '^\s*(?<pid>[0-9]+)\s+(?<image>\S+)') {
            continue
        }
        $processPid = [int64]$Matches['pid']
        $image = $Matches['image']
        $candidateDName = ''
        if ($image -match
                '^(?<dname>com[.]example[.]BB10Browser44[A-Za-z0-9._-]*)$') {
            $candidateDName = $Matches['dname']
        }
        elseif ($image -match
                '^/apps/(?<dname>com[.]example[.]BB10Browser44[A-Za-z0-9._-]*)/native(?:/|$)') {
            $candidateDName = $Matches['dname']
        }
        if ($candidateDName -and $candidateDName -cne $TargetDName) {
            $records.Add([pscustomobject]@{
                    DName = $candidateDName
                    Pid = $processPid
                    Image = $image
                    Line = $line
                })
        }
    }
    @($records.ToArray() | Sort-Object DName, Pid)
}

function Convert-PidinCpuDurationSeconds {
    param([AllowNull()][AllowEmptyString()][string]$Text)

    if ([string]::IsNullOrWhiteSpace($Text)) { return $null }
    $value = 0.0
    $trimmed = $Text.Trim()
    if ([double]::TryParse(
            $trimmed,
            [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$value)) {
        if ($value -ge 0.0 -and -not [double]::IsNaN($value) -and
                -not [double]::IsInfinity($value)) {
            return [double]$value
        }
        return $null
    }
    if ($trimmed -match '^(?<milliseconds>[0-9]+(?:\.[0-9]+)?)ms$') {
        return [double]::Parse(
            $Matches['milliseconds'],
            [Globalization.CultureInfo]::InvariantCulture) / 1000.0
    }
    if ($trimmed -notmatch
            '^(?:(?<hours>[0-9]+)h)?(?:(?<minutes>[0-9]+)m)?(?:(?<seconds>[0-9]+(?:\.[0-9]+)?)s)?$') {
        return $null
    }
    if (-not $Matches['hours'] -and -not $Matches['minutes'] -and
            -not $Matches['seconds']) {
        return $null
    }
    $seconds = 0.0
    if ($Matches['hours']) {
        $seconds += 3600.0 * [double]$Matches['hours']
    }
    if ($Matches['minutes']) {
        $seconds += 60.0 * [double]$Matches['minutes']
    }
    if ($Matches['seconds']) {
        $seconds += [double]::Parse(
            $Matches['seconds'],
            [Globalization.CultureInfo]::InvariantCulture)
    }
    [double]$seconds
}

function Convert-CpuUsageEvidence {
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Lines,
        [Parameter(Mandatory = $true)][object[]]$Inventory
    )

    $errors = [Collections.Generic.List[string]]::new()
    $records = [Collections.Generic.List[object]]::new()
    $inventoryByPid = @{}
    foreach ($process in $Inventory) {
        $inventoryByPid["$($process.Pid)"] = $process
    }
    $seen = @{}
    foreach ($lineObject in @($Lines)) {
        $line = "$lineObject"
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        $parts = @($line -split ',', 4)
        if ($parts.Count -ne 4) {
            $errors.Add('cpu-row-field-count-invalid')
            continue
        }
        $processPid = 0L
        if (-not [int64]::TryParse(
                $parts[0].Trim(), [ref]$processPid)) {
            $errors.Add('cpu-row-pid-invalid')
            continue
        }
        $pidKey = "$processPid"
        if (-not $inventoryByPid.ContainsKey($pidKey)) {
            $errors.Add("cpu-row-unattributed-pid:$processPid")
            continue
        }
        if ($seen.ContainsKey($pidKey)) {
            $errors.Add("cpu-row-duplicate-pid:$processPid")
            continue
        }
        $seen[$pidKey] = $true
        $process = $inventoryByPid[$pidKey]
        $reportedImage = $parts[1].Trim()
        $reportedCanonicalImage = $reportedImage.TrimStart('/')
        $inventoryCanonicalImage = $process.Image.TrimStart('/')
        # QNX reports the UI differently in the two pidin views used here:
        # `pidin ar` names it by DName, while `%n` returns its exact sandboxed
        # executable. Both forms below retain the full package identity. Web
        # and Network must continue to match their exact /apps executable.
        $imageMatches = if ($process.Role -ceq 'ui') {
            $expectedUiCpuImage =
                "accounts/1000/appdata/$($process.Image)/app/native/BB10Browser44"
            $reportedCanonicalImage -ceq $inventoryCanonicalImage -or
                $reportedCanonicalImage -ceq $expectedUiCpuImage
        }
        else {
            $reportedCanonicalImage -ceq $inventoryCanonicalImage
        }
        if (-not $imageMatches) {
            $errors.Add("cpu-row-image-mismatch:$processPid")
            continue
        }
        $userSeconds = Convert-PidinCpuDurationSeconds -Text $parts[2]
        $systemSeconds = Convert-PidinCpuDurationSeconds -Text $parts[3]
        if ($null -eq $userSeconds -or $null -eq $systemSeconds) {
            $errors.Add("cpu-row-duration-invalid:$processPid")
            continue
        }
        $records.Add([pscustomobject]@{
                role = $process.Role
                pid = [int64]$process.Pid
                image = $process.Image
                reported_image = $reportedImage
                user_seconds = [Math]::Round([double]$userSeconds, 6)
                system_seconds = [Math]::Round([double]$systemSeconds, 6)
                total_seconds = [Math]::Round(
                    [double]$userSeconds + [double]$systemSeconds, 6)
            })
    }
    [pscustomobject]@{
        Records = @($records.ToArray() | Sort-Object role, pid)
        Errors = @($errors.ToArray())
    }
}

function Convert-ProcessLifecycleEvidence {
    param(
        [AllowNull()][AllowEmptyCollection()][object[]]$Lines,
        [Parameter(Mandatory = $true)][string]$ExpectedRunToken,
        [Parameter(Mandatory = $true)][string]$ProcessDName
    )

    $errors = [Collections.Generic.List[string]]::new()
    $snapshots = [Collections.Generic.List[object]]::new()
    $watcherBeginCount = 0
    $watcherEndCount = 0
    $watcherEndReason = ''
    $current = $null
    foreach ($lineObject in @($Lines)) {
        $line = "$lineObject"
        if ($line -match '^PROCESS_WATCHER_BEGIN\s+run_token=(\S+)\s+poll_ms=([0-9]+)$') {
            $watcherBeginCount++
            if ($Matches[1] -cne $ExpectedRunToken) {
                $errors.Add('watcher-begin-run-token-mismatch')
            }
            continue
        }
        if ($line -match
                '^PROCESS_WATCHER_END\s+run_token=(\S+)\s+samples=([0-9]+)\s+reason=(stop-file|deadline)$') {
            $watcherEndCount++
            if ($Matches[1] -cne $ExpectedRunToken) {
                $errors.Add('watcher-end-run-token-mismatch')
            }
            $watcherEndReason = $Matches[3]
            continue
        }
        if ($line -match
                '^PROCESS_SNAPSHOT_BEGIN\s+run_token=(\S+)\s+sample=([0-9]+)\s+phase=([a-z-]+)\s+generation=(-?[0-9]+)$') {
            if ($null -ne $current) {
                $errors.Add('nested-process-snapshot')
            }
            if ($Matches[1] -cne $ExpectedRunToken) {
                $errors.Add('snapshot-begin-run-token-mismatch')
            }
            $current = [pscustomobject]@{
                RunToken = $Matches[1]
                Sample = [int64]$Matches[2]
                Phase = $Matches[3]
                Generation = [int64]$Matches[4]
                Processes = [Collections.Generic.List[object]]::new()
            }
            continue
        }
        if ($line -match
                '^PROCESS_PID\s+role=(ui|web|network)\s+pid=([0-9]+)\s+state=(active|stopped|unknown)\s+image=(\S+)$') {
            if ($null -eq $current) {
                $errors.Add('process-pid-outside-snapshot')
                continue
            }
            $role = $Matches[1]
            $processPid = [int64]$Matches[2]
            $state = $Matches[3]
            $image = $Matches[4]
            $validated = @(Get-ExactCoreProcesses `
                -Lines @("$processPid $image") -ProcessDName $ProcessDName)
            if ($validated.Count -ne 1 -or
                    $validated[0].Role -cne $role) {
                $errors.Add(
                    "process-pid-image-role-mismatch:$processPid")
                continue
            }
            $current.Processes.Add([pscustomobject]@{
                    role = $role
                    pid = $processPid
                    state = $state
                    image = $image
                })
            continue
        }
        if ($line -match
                '^PROCESS_SNAPSHOT_END\s+run_token=(\S+)\s+sample=([0-9]+)$') {
            if ($null -eq $current) {
                $errors.Add('snapshot-end-without-begin')
                continue
            }
            if ($Matches[1] -cne $ExpectedRunToken -or
                    [int64]$Matches[2] -ne $current.Sample) {
                $errors.Add('snapshot-end-identity-mismatch')
            }
            $snapshots.Add([pscustomobject]@{
                    run_token = $current.RunToken
                    sample = $current.Sample
                    phase = $current.Phase
                    generation = $current.Generation
                    processes = @($current.Processes.ToArray() |
                        Sort-Object role, pid)
                })
            $current = $null
            continue
        }
        if ($line -match '^PROCESS_(?:WATCHER|SNAPSHOT|PID|SAMPLE)_') {
            $errors.Add('unrecognized-process-lifecycle-record')
        }
    }
    if ($null -ne $current) {
        $errors.Add('unterminated-process-snapshot')
    }
    if ($watcherBeginCount -ne 1) {
        $errors.Add("watcher-begin-count:$watcherBeginCount")
    }
    if ($watcherEndCount -ne 1) {
        $errors.Add("watcher-end-count:$watcherEndCount")
    }
    [pscustomobject]@{
        Snapshots = @($snapshots.ToArray())
        Errors = @($errors.ToArray())
        WatcherBeginCount = $watcherBeginCount
        WatcherEndCount = $watcherEndCount
        WatcherEndReason = $watcherEndReason
    }
}

function Test-CoreProcessSnapshotReady {
    param(
        [AllowNull()][object]$Snapshot,
        [switch]$LaunchOnly
    )

    if ($null -eq $Snapshot) { return $false }
    $ui = @($Snapshot.processes | Where-Object {
            $_.role -ceq 'ui'
        })
    $activeUi = @($ui | Where-Object { $_.state -ceq 'active' })
    if ($ui.Count -ne 1 -or $activeUi.Count -ne 1) {
        return $false
    }
    if ($LaunchOnly) { return $true }

    $network = @($Snapshot.processes | Where-Object {
            $_.role -ceq 'network'
        })
    $activeNetwork = @($network | Where-Object {
            $_.state -ceq 'active'
        })
    $activeWeb = @($Snapshot.processes | Where-Object {
            $_.role -ceq 'web' -and $_.state -ceq 'active'
        })
    $unknownWeb = @($Snapshot.processes | Where-Object {
            $_.role -ceq 'web' -and $_.state -ceq 'unknown'
        })
    return $network.Count -eq 1 -and $activeNetwork.Count -eq 1 -and
        $activeWeb.Count -ge 1 -and $unknownWeb.Count -eq 0
}

function Get-ProcessAttributionSummary {
    param(
        [Parameter(Mandatory = $true)][object]$LifecycleEvidence,
        [Parameter(Mandatory = $true)][object]$CpuEvidence,
        [Parameter(Mandatory = $true)][object[]]$FinalInventory,
        [Parameter(Mandatory = $true)][int64]$NavigationGeneration,
        [Parameter(Mandatory = $true)][string]$ExpectedRunToken
    )

    $errors = [Collections.Generic.List[string]]::new()
    foreach ($message in @($LifecycleEvidence.Errors + $CpuEvidence.Errors)) {
        $errors.Add("$message")
    }
    if ($LifecycleEvidence.WatcherEndReason -cne 'stop-file') {
        $errors.Add(
            "watcher-end-reason:$($LifecycleEvidence.WatcherEndReason)")
    }
    if ($NavigationGeneration -lt 0) {
        $errors.Add('navigation-generation-missing')
    }

    $snapshots = @($LifecycleEvidence.Snapshots)
    $phaseSpecs = @(
        [pscustomobject]@{ Name = 'launch'; GenerationScoped = $false },
        [pscustomobject]@{ Name = 'nav-start'; GenerationScoped = $true },
        [pscustomobject]@{ Name = 'nav-commit'; GenerationScoped = $true },
        [pscustomobject]@{ Name = 'nav-load-finished'; GenerationScoped = $true },
        [pscustomobject]@{ Name = 'final'; GenerationScoped = $true }
    )
    $phaseMaps = [Collections.Generic.List[object]]::new()
    $phaseSnapshotByName = @{}
    foreach ($spec in $phaseSpecs) {
        $matches = @($snapshots | Where-Object {
                $_.phase -ceq $spec.Name -and
                (-not $spec.GenerationScoped -or
                    $_.generation -eq $NavigationGeneration)
            })
        $eventSnapshot = $matches | Select-Object -Last 1
        if ($null -eq $eventSnapshot) {
            $errors.Add("phase-snapshot-missing:$($spec.Name)")
            $phaseMaps.Add([pscustomobject][ordered]@{
                    phase = $spec.Name
                    run_token = $ExpectedRunToken
                    generation = $(if ($spec.GenerationScoped) {
                        $NavigationGeneration
                    } else { -1 })
                    sample = -1
                    event_sample = -1
                    evidence_generation = -1
                    settled_after_samples = -1
                    ui_pids = @()
                    active_ui_pids = @()
                    stopped_ui_pids = @()
                    unknown_ui_pids = @()
                    site_web_pids = @()
                    active_web_pids = @()
                    cached_web_pids = @()
                    unknown_web_pids = @()
                    network_pids = @()
                    active_network_pids = @()
                    stopped_network_pids = @()
                    unknown_network_pids = @()
                    complete = $false
            })
            continue
        }
        $snapshot = $eventSnapshot
        $settledAfterSamples = 0L
        if ($spec.Name -cne 'launch' -and
                -not (Test-CoreProcessSnapshotReady -Snapshot $snapshot)) {
            # NAV_* is emitted by the UI process before QNX necessarily shows
            # the newly spawned Network/Web process in `pidin ar`. Accept only
            # a bounded, same-run lifecycle snapshot after the event. Exact
            # DName image matching and the final inventory/CPU checks below
            # still prevent a sibling package from satisfying this gate.
            $settledSnapshot = $snapshots | Where-Object {
                    $_.phase -ceq 'lifecycle' -and
                    $_.sample -ge $eventSnapshot.sample -and
                    $_.sample -le $eventSnapshot.sample + 5 -and
                    (Test-CoreProcessSnapshotReady -Snapshot $_)
                } | Sort-Object sample | Select-Object -First 1
            if ($null -ne $settledSnapshot) {
                $snapshot = $settledSnapshot
                $settledAfterSamples =
                    [int64]$snapshot.sample - [int64]$eventSnapshot.sample
            }
        }
        $phaseSnapshotByName[$spec.Name] = $snapshot
        $uiPids = [int64[]]@($snapshot.processes |
            Where-Object { $_.role -ceq 'ui' } |
            ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $activeUiPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'ui' -and $_.state -ceq 'active'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $stoppedUiPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'ui' -and $_.state -ceq 'stopped'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $unknownUiPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'ui' -and $_.state -ceq 'unknown'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $networkPids = [int64[]]@($snapshot.processes |
            Where-Object { $_.role -ceq 'network' } |
            ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $activeNetworkPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'network' -and $_.state -ceq 'active'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $stoppedNetworkPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'network' -and $_.state -ceq 'stopped'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $unknownNetworkPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'network' -and $_.state -ceq 'unknown'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $activeWebPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'web' -and $_.state -ceq 'active'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $cachedWebPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'web' -and $_.state -ceq 'stopped'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $unknownWebPids = [int64[]]@($snapshot.processes |
            Where-Object {
                $_.role -ceq 'web' -and $_.state -ceq 'unknown'
            } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
        $siteWebPids = if ($spec.Name -ceq 'launch') {
            [int64[]]@()
        }
        elseif ($activeWebPids.Count -ge 1) {
            # A single page can legitimately own more than one exact
            # WPEWebProcess (for example YouTube's chrome/page split). Keep
            # the complete same-package cluster instead of turning a healthy
            # run into an attribution failure.
            [int64[]]@($activeWebPids)
        }
        else {
            [int64[]]@()
        }
        $phaseComplete = if ($spec.Name -ceq 'launch') {
            $uiPids.Count -eq 1 -and $activeUiPids.Count -eq 1
        }
        else {
            $uiPids.Count -eq 1 -and $activeUiPids.Count -eq 1 -and
                $networkPids.Count -eq 1 -and
                $activeNetworkPids.Count -eq 1 -and
                $activeWebPids.Count -ge 1 -and
                $unknownWebPids.Count -eq 0
        }
        foreach ($process in @($snapshot.processes | Where-Object {
                    $_.role -in @('ui', 'network') -and
                    $_.state -cne 'active'
                })) {
            $errors.Add(
                "phase-nonactive-$($process.role):$($spec.Name):$($process.pid):$($process.state)")
        }
        if (-not $phaseComplete) {
            $errors.Add("phase-process-map-incomplete:$($spec.Name)")
        }
        $phaseMaps.Add([pscustomobject][ordered]@{
                phase = $spec.Name
                run_token = $snapshot.run_token
                generation = [int64]$eventSnapshot.generation
                sample = [int64]$snapshot.sample
                event_sample = [int64]$eventSnapshot.sample
                evidence_generation = [int64]$snapshot.generation
                settled_after_samples = [int64]$settledAfterSamples
                ui_pids = $uiPids
                active_ui_pids = $activeUiPids
                stopped_ui_pids = $stoppedUiPids
                unknown_ui_pids = $unknownUiPids
                site_web_pids = $siteWebPids
                active_web_pids = $activeWebPids
                cached_web_pids = $cachedWebPids
                unknown_web_pids = $unknownWebPids
                network_pids = $networkPids
                active_network_pids = $activeNetworkPids
                stopped_network_pids = $stoppedNetworkPids
                unknown_network_pids = $unknownNetworkPids
                complete = [bool]$phaseComplete
            })
    }

    $finalUi = @($FinalInventory | Where-Object { $_.Role -ceq 'ui' })
    $finalWeb = @($FinalInventory | Where-Object { $_.Role -ceq 'web' })
    $finalNetwork = @($FinalInventory |
        Where-Object { $_.Role -ceq 'network' })
    if ($finalUi.Count -ne 1) {
        $errors.Add("final-ui-process-count:$($finalUi.Count)")
    }
    if ($finalWeb.Count -lt 1) {
        $errors.Add('final-web-process-count:0')
    }
    if ($finalNetwork.Count -ne 1) {
        $errors.Add("final-network-process-count:$($finalNetwork.Count)")
    }

    $history = @{}
    foreach ($snapshot in $snapshots) {
        foreach ($process in @($snapshot.processes)) {
            $key = "$($process.role):$($process.pid)"
            if (-not $history.ContainsKey($key)) {
                $history[$key] = [pscustomobject]@{
                    role = $process.role
                    pid = [int64]$process.pid
                    image = $process.image
                    first_sample = [int64]$snapshot.sample
                    last_sample = [int64]$snapshot.sample
                    phases = [Collections.Generic.List[string]]::new()
                    generations = [Collections.Generic.List[int64]]::new()
                    states = [Collections.Generic.List[string]]::new()
                }
            }
            $entry = $history[$key]
            if ($entry.image -cne $process.image) {
                $errors.Add("lifecycle-pid-image-changed:$($process.pid)")
            }
            $entry.last_sample = [int64]$snapshot.sample
            if (-not $entry.phases.Contains("$($snapshot.phase)")) {
                $entry.phases.Add("$($snapshot.phase)")
            }
            if (-not $entry.generations.Contains([int64]$snapshot.generation)) {
                $entry.generations.Add([int64]$snapshot.generation)
            }
            if (-not $entry.states.Contains("$($process.state)")) {
                $entry.states.Add("$($process.state)")
            }
        }
    }

    $finalKeys = @{}
    foreach ($process in $FinalInventory) {
        $finalKeys["$($process.Role):$($process.Pid)"] = $true
    }
    foreach ($key in $history.Keys) {
        if (-not $finalKeys.ContainsKey($key)) {
            $errors.Add("lifecycle-pid-missing-final-cpu:$key")
        }
    }
    $cpuByPid = @{}
    foreach ($record in @($CpuEvidence.Records)) {
        $cpuByPid["$($record.pid)"] = $record
    }
    foreach ($process in $FinalInventory) {
        if (-not $cpuByPid.ContainsKey("$($process.Pid)")) {
            $errors.Add("final-cpu-row-missing:$($process.Role):$($process.Pid)")
        }
    }

    $finalSnapshot = $phaseSnapshotByName['final']
    if ($null -ne $finalSnapshot) {
        $finalSnapshotKeys = @($finalSnapshot.processes | ForEach-Object {
                "$($_.role):$($_.pid)"
            } | Sort-Object -Unique)
        $inventoryKeys = @($FinalInventory | ForEach-Object {
                "$($_.Role):$($_.Pid)"
            } | Sort-Object -Unique)
        if (($finalSnapshotKeys -join ',') -cne
                ($inventoryKeys -join ',')) {
            $errors.Add('final-snapshot-inventory-mismatch')
        }
    }

    $navStartSnapshot = $phaseSnapshotByName['nav-start']
    $preNavigationWebPids = [int64[]]@()
    if ($null -ne $navStartSnapshot) {
        $preNavigationWebPids = [int64[]]@($snapshots |
            Where-Object {
                # Do not call a launch snapshot from the same one-second poll
                # "prewarm": NAV_START may already have happened before the
                # watcher observed it. Only an earlier sample proves that the
                # PID existed before the target navigation observation.
                $_.sample -lt $navStartSnapshot.sample
            } |
            ForEach-Object { $_.processes } |
            Where-Object { $_.role -ceq 'web' } |
            ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
    }
    $siteWebPids = [int64[]]@($phaseMaps.ToArray() |
        Where-Object {
            $_.phase -in @(
                'nav-start', 'nav-commit', 'nav-load-finished', 'final')
        } |
        ForEach-Object { $_.site_web_pids } | Sort-Object -Unique)
    $cachedWebPids = [int64[]]@($snapshots |
        ForEach-Object { $_.processes } |
        Where-Object {
            $_.role -ceq 'web' -and $_.state -ceq 'stopped'
        } | ForEach-Object { [int64]$_.pid } | Sort-Object -Unique)
    $prewarmReusedSitePids = [int64[]]@($preNavigationWebPids |
        Where-Object { $_ -in $siteWebPids })
    $prewarmOnlyPids = [int64[]]@($preNavigationWebPids |
        Where-Object { $_ -notin $siteWebPids })
    $siteCachedPids = [int64[]]@($siteWebPids |
        Where-Object { $_ -in $cachedWebPids })

    $finalPhaseMap = $phaseMaps.ToArray() |
        Where-Object { $_.phase -ceq 'final' } | Select-Object -Last 1
    [int64[]]$finalPhaseSiteWebPids = @()
    if ($null -ne $finalPhaseMap) {
        $finalPhaseSiteWebPids = [int64[]]@(
            $finalPhaseMap.site_web_pids)
    }
    if ($null -ne $finalPhaseMap -and
            $finalPhaseSiteWebPids.Count -eq 1 -and
            $finalPhaseSiteWebPids[0] -notin $siteWebPids) {
        $errors.Add('final-site-web-not-mapped-to-navigation')
    }

    $attributedCpu = [Collections.Generic.List[object]]::new()
    foreach ($record in @($CpuEvidence.Records)) {
        $classification = $record.role
        if ($record.role -ceq 'web') {
            if ($record.pid -in $siteCachedPids) {
                $classification = 'site-cached'
            }
            elseif ($record.pid -in $prewarmReusedSitePids) {
                $classification = 'site-pre-navigation-reused'
            }
            elseif ($record.pid -in $siteWebPids) {
                $classification = 'site'
            }
            elseif ($record.pid -in $prewarmOnlyPids) {
                $classification = 'pre-navigation-only'
            }
            elseif ($record.pid -in $cachedWebPids) {
                $classification = 'cache-only'
            }
            else {
                $classification = 'auxiliary-web'
            }
        }
        $attributedCpu.Add([pscustomobject][ordered]@{
                role = $record.role
                classification = $classification
                pid = [int64]$record.pid
                image = $record.image
                reported_image = $record.reported_image
                user_seconds = [double]$record.user_seconds
                system_seconds = [double]$record.system_seconds
                total_seconds = [double]$record.total_seconds
            })
    }
    $uiCpu = 0.0
    $networkCpu = 0.0
    $webCpu = 0.0
    $siteWebCpu = 0.0
    foreach ($record in @($attributedCpu.ToArray())) {
        $totalSeconds = [double]$record.total_seconds
        if ($record.role -ceq 'ui') {
            $uiCpu += $totalSeconds
        }
        elseif ($record.role -ceq 'network') {
            $networkCpu += $totalSeconds
        }
        elseif ($record.role -ceq 'web') {
            $webCpu += $totalSeconds
        }
        if ($record.pid -in $siteWebPids) {
            $siteWebCpu += $totalSeconds
        }
    }
    $auxiliaryWebCpu = [Math]::Max(0.0, $webCpu - $siteWebCpu)
    $browserCpu = $uiCpu + $webCpu + $networkCpu

    $lifecyclePids = @($history.Values | Sort-Object role, pid |
        ForEach-Object {
            [pscustomobject][ordered]@{
                role = $_.role
                pid = [int64]$_.pid
                image = $_.image
                first_sample = [int64]$_.first_sample
                last_sample = [int64]$_.last_sample
                phases = @($_.phases.ToArray())
                generations = @($_.generations.ToArray())
                states = @($_.states.ToArray())
                final_cpu_present = $cpuByPid.ContainsKey("$($_.pid)")
            }
        })
    $uniqueErrors = @($errors.ToArray() | Sort-Object -Unique)
    [pscustomobject][ordered]@{
        schema = 'wpe2444-site-process-attribution-v1'
        complete = $uniqueErrors.Count -eq 0
        failure_reasons = $uniqueErrors
        run_token = $ExpectedRunToken
        navigation_generation = $NavigationGeneration
        phase_pid_map = @($phaseMaps.ToArray())
        lifecycle_pids = $lifecyclePids
        site_web_pids = $siteWebPids
        pre_navigation_web_pids = $preNavigationWebPids
        pre_navigation_reused_site_web_pids = $prewarmReusedSitePids
        pre_navigation_only_web_pids = $prewarmOnlyPids
        # Explicit aliases make the operational meaning clear to consumers:
        # a process seen before target NAV_START is only a prewarm candidate,
        # and reuse is proven only if the same PID serves the target generation.
        prewarm_candidate_web_pids = $preNavigationWebPids
        prewarm_reused_site_web_pids = $prewarmReusedSitePids
        prewarm_only_web_pids = $prewarmOnlyPids
        cached_web_pids = $cachedWebPids
        site_cached_web_pids = $siteCachedPids
        cpu_records = @($attributedCpu.ToArray())
        cpu_seconds = [pscustomobject][ordered]@{
            ui = [Math]::Round($uiCpu, 6)
            web_site = [Math]::Round($siteWebCpu, 6)
            web_auxiliary = [Math]::Round($auxiliaryWebCpu, 6)
            web_total = [Math]::Round($webCpu, 6)
            network = [Math]::Round($networkCpu, 6)
            browser_total = [Math]::Round($browserCpu, 6)
        }
    }
}

if ($AttributionSelfTest) {
    $fixtureInventoryLines = @(
        "100 $deviceUiImage",
        "101 $deviceWebImage 10 56",
        "102 $deviceWebImage 0 12",
        "103 $deviceNetworkImage 6 26",
        '998 com.example.BB10Browser44.testRel_10Browser44d41af1d8',
        '999 /apps/com.example.Unrelated/native/WPEWebProcess.bin'
    )
    $fixtureSiblings = @(Get-SiblingBrowserProcesses `
        -Lines $fixtureInventoryLines -TargetDName $DName)
    if ($fixtureSiblings.Count -ne 1 -or
            $fixtureSiblings[0].Pid -ne 998) {
        throw 'Attribution self-test sibling process detection mismatch'
    }
    $fixtureInventory = @(Get-ExactCoreProcesses `
        -Lines $fixtureInventoryLines -ProcessDName $DName)
    if ($fixtureInventory.Count -ne 4 -or
            @($fixtureInventory | Where-Object Role -ceq 'web').Count -ne 2) {
        throw 'Attribution self-test exact inventory mismatch'
    }
    $fixtureCpuLines = @(
        "100,accounts/1000/appdata/$DName/app/native/BB10Browser44,1.250,0.250",
        "101,$($deviceWebImage.TrimStart('/')),2m3.5s,500ms",
        "102,$deviceWebImage,0.750,0.250",
        "103,$deviceNetworkImage,2.000,1.000"
    )
    $fixtureCpu = Convert-CpuUsageEvidence `
        -Lines $fixtureCpuLines -Inventory $fixtureInventory
    if ($fixtureCpu.Errors.Count -ne 0 -or
            $fixtureCpu.Records.Count -ne 4) {
        throw 'Attribution self-test CPU parser mismatch'
    }
    $fixtureRunToken = 'wpe2444-site-fixture'
    $fixtureLifecycleLines = @(
        "PROCESS_WATCHER_BEGIN run_token=$fixtureRunToken poll_ms=1000",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=0 phase=lifecycle generation=-1",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=0",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=1 phase=launch generation=-1",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=1",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=2 phase=nav-start generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=2",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=3 phase=nav-commit generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=web pid=102 state=stopped image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=3",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=4 phase=nav-load-finished generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=web pid=102 state=stopped image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=4",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=5 phase=final generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=web pid=102 state=stopped image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=5",
        "PROCESS_WATCHER_END run_token=$fixtureRunToken samples=6 reason=stop-file"
    )
    $fixtureLifecycle = Convert-ProcessLifecycleEvidence `
        -Lines $fixtureLifecycleLines `
        -ExpectedRunToken $fixtureRunToken -ProcessDName $DName
    $fixtureSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $fixtureLifecycle -CpuEvidence $fixtureCpu `
        -FinalInventory $fixtureInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    if (-not $fixtureSummary.complete -or
            $fixtureSummary.site_web_pids.Count -ne 1 -or
            $fixtureSummary.site_web_pids[0] -ne 101 -or
            $fixtureSummary.cached_web_pids.Count -ne 1 -or
            $fixtureSummary.cached_web_pids[0] -ne 102 -or
            $fixtureSummary.pre_navigation_reused_site_web_pids.Count -ne 1 -or
            [Math]::Abs(
                [double]$fixtureSummary.cpu_seconds.browser_total - 129.5) -gt
                0.000001) {
        throw 'Attribution self-test complete summary mismatch'
    }
    $multiWebLifecycleLines = @(
        "PROCESS_WATCHER_BEGIN run_token=$fixtureRunToken poll_ms=1000",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=0 phase=launch generation=-1",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=0",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=1 phase=nav-start generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=1",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=1 phase=nav-commit generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=1",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=2 phase=lifecycle generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=web pid=102 state=active image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=2",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=3 phase=nav-load-finished generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=web pid=102 state=active image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=3",
        "PROCESS_SNAPSHOT_BEGIN run_token=$fixtureRunToken sample=4 phase=final generation=7",
        "PROCESS_PID role=ui pid=100 state=active image=$deviceUiImage",
        "PROCESS_PID role=web pid=101 state=active image=$deviceWebImage",
        "PROCESS_PID role=web pid=102 state=active image=$deviceWebImage",
        "PROCESS_PID role=network pid=103 state=active image=$deviceNetworkImage",
        "PROCESS_SNAPSHOT_END run_token=$fixtureRunToken sample=4",
        "PROCESS_WATCHER_END run_token=$fixtureRunToken samples=5 reason=stop-file"
    )
    $multiWebLifecycle = Convert-ProcessLifecycleEvidence `
        -Lines $multiWebLifecycleLines `
        -ExpectedRunToken $fixtureRunToken -ProcessDName $DName
    $multiWebSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $multiWebLifecycle -CpuEvidence $fixtureCpu `
        -FinalInventory $fixtureInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    $multiWebNavStart = @($multiWebSummary.phase_pid_map |
        Where-Object { $_.phase -ceq 'nav-start' })[0]
    if (-not $multiWebSummary.complete -or
            $multiWebSummary.site_web_pids.Count -ne 2 -or
            $multiWebNavStart.settled_after_samples -ne 1 -or
            $multiWebNavStart.active_web_pids.Count -ne 2) {
        throw 'Attribution self-test multi-WebProcess settlement mismatch'
    }
    $incompleteCpu = Convert-CpuUsageEvidence `
        -Lines @($fixtureCpuLines | Select-Object -Skip 1) `
        -Inventory $fixtureInventory
    $incompleteSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $fixtureLifecycle -CpuEvidence $incompleteCpu `
        -FinalInventory $fixtureInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    if ($incompleteSummary.complete -or
            @($incompleteSummary.failure_reasons | Where-Object {
                    $_ -ceq 'final-cpu-row-missing:ui:100'
                }).Count -ne 1) {
        throw 'Attribution self-test incomplete CPU acceptance mismatch'
    }
    $emptyCpu = [pscustomobject]@{ Records = @(); Errors = @() }
    $emptyCpuSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $fixtureLifecycle -CpuEvidence $emptyCpu `
        -FinalInventory $fixtureInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    if ($emptyCpuSummary.complete -or
            @($emptyCpuSummary.failure_reasons | Where-Object {
                    $_ -ceq 'final-cpu-row-missing:ui:100'
                }).Count -ne 1 -or
            [double]$emptyCpuSummary.cpu_seconds.browser_total -ne 0.0) {
        throw 'Attribution self-test empty CPU acceptance mismatch'
    }
    $missingCachedCpu = Convert-CpuUsageEvidence `
        -Lines @($fixtureCpuLines | Where-Object {
                $_ -cnotmatch '^102,'
            }) -Inventory $fixtureInventory
    $missingCachedSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $fixtureLifecycle `
        -CpuEvidence $missingCachedCpu `
        -FinalInventory $fixtureInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    if ($missingCachedSummary.complete -or
            @($missingCachedSummary.failure_reasons | Where-Object {
                    $_ -ceq 'final-cpu-row-missing:web:102'
                }).Count -ne 1) {
        throw 'Attribution self-test missing cached Web CPU acceptance mismatch'
    }
    $omittedCachedInventory = @($fixtureInventory | Where-Object {
            $_.Pid -ne 102
        })
    $omittedCachedSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $fixtureLifecycle `
        -CpuEvidence $missingCachedCpu `
        -FinalInventory $omittedCachedInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    if ($omittedCachedSummary.complete -or
            @($omittedCachedSummary.failure_reasons | Where-Object {
                    $_ -ceq 'lifecycle-pid-missing-final-cpu:web:102'
                }).Count -ne 1) {
        throw 'Attribution self-test omitted Web lifecycle acceptance mismatch'
    }
    $wrongPackageCpuLines = @($fixtureCpuLines)
    $wrongPackageCpuLines[0] =
        '100,accounts/1000/appdata/com.example.Sibling/app/native/BB10Browser44,1.250,0.250'
    $wrongPackageCpu = Convert-CpuUsageEvidence `
        -Lines $wrongPackageCpuLines -Inventory $fixtureInventory
    if (@($wrongPackageCpu.Errors | Where-Object {
                $_ -ceq 'cpu-row-image-mismatch:100'
            }).Count -ne 1) {
        throw 'Attribution self-test sibling UI CPU identity mismatch'
    }
    $stoppedUiLifecycleLines = @($fixtureLifecycleLines |
        ForEach-Object {
            "$_".Replace(
                'role=ui pid=100 state=active',
                'role=ui pid=100 state=stopped')
        })
    $stoppedUiLifecycle = Convert-ProcessLifecycleEvidence `
        -Lines $stoppedUiLifecycleLines `
        -ExpectedRunToken $fixtureRunToken -ProcessDName $DName
    $stoppedUiSummary = Get-ProcessAttributionSummary `
        -LifecycleEvidence $stoppedUiLifecycle -CpuEvidence $fixtureCpu `
        -FinalInventory $fixtureInventory -NavigationGeneration 7 `
        -ExpectedRunToken $fixtureRunToken
    if ($stoppedUiSummary.complete -or
            @($stoppedUiSummary.failure_reasons | Where-Object {
                    $_ -ceq 'phase-nonactive-ui:nav-start:100:stopped'
                }).Count -ne 1) {
        throw 'Attribution self-test stopped UI acceptance mismatch'
    }
    "WPE2444_SITE_TEST_ATTRIBUTION_SELF_TEST_OK inventory=$($fixtureInventory.Count) cpu=$($fixtureCpu.Records.Count) phases=$($fixtureSummary.phase_pid_map.Count) positive_cases=2 negative_cases=6"
    return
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

function New-ProcessLifecycleWatcherCommand {
    $template = @'
run_token='__RUN_TOKEN__'
out_path='__OUT_PATH__'
stop_path='__STOP_PATH__'
sample_path='__SAMPLE_PATH__'
state_path='__STATE_PATH__'
timing_path='/dev/shmem/bb10browser44-timing.log'
ui_image='__UI_IMAGE__'
web_image='__WEB_IMAGE__'
network_image='__NETWORK_IMAGE__'
max_seconds='__MAX_SECONDS__'
max_samples='__MAX_SAMPLES__'
sample_process_states()
{
    : > "$state_path"
    awk -v ui="$ui_image" -v web="$web_image" -v network="$network_image" '
        $2 == ui { print "ui " $1 " " $2 }
        $2 == web { print "web " $1 " " $2 }
        $2 == network { print "network " $1 " " $2 }
    ' "$sample_path" | while read process_role process_pid process_image
    do
        # Resolve each exact process once per poll. All phase snapshots from
        # this poll reuse the same state map, avoiding repeated pidin walks.
        main_state=$(pidin -p "$process_pid" threads 2>/dev/null |
            awk -v expected="$process_pid" '$1 == expected && $2 == 1 { print $5; exit }')
        case "$main_state" in
            STOPPED) process_state=stopped ;;
            '') process_state=unknown ;;
            *) process_state=active ;;
        esac
        echo "$process_role $process_pid $process_state $process_image" >> "$state_path"
    done
}
snapshot_processes()
{
    snapshot_phase="$1"
    snapshot_generation="$2"
    snapshot_sample="$3"
    echo "PROCESS_SNAPSHOT_BEGIN run_token=$run_token sample=$snapshot_sample phase=$snapshot_phase generation=$snapshot_generation"
    while read process_role process_pid process_state process_image
    do
        echo "PROCESS_PID role=$process_role pid=$process_pid state=$process_state image=$process_image"
    done < "$state_path"
    echo "PROCESS_SNAPSHOT_END run_token=$run_token sample=$snapshot_sample"
}
echo "PROCESS_WATCHER_BEGIN run_token=$run_token poll_ms=1000" > "$out_path"
sample_index=0
launch_seen=0
start_seen=''
commit_seen=''
load_seen=''
watcher_started_at=$SECONDS
watcher_elapsed=0
while [ ! -e "$stop_path" ] &&
        [ "$sample_index" -lt "$max_samples" ] &&
        [ "$watcher_elapsed" -lt "$max_seconds" ]
do
    # Read phase markers before sampling PIDs. A phase label therefore always
    # describes process state observed after that event, never a pre-event
    # state retroactively labeled because the timing line landed mid-sample.
    start_generation=$(grep ' event=NAV_START ' "$timing_path" 2>/dev/null |
        tail -1 | sed -n 's/.* generation=\([0-9][0-9]*\).*/\1/p')
    commit_generation=$(grep ' event=NAV_COMMIT ' "$timing_path" 2>/dev/null |
        tail -1 | sed -n 's/.* generation=\([0-9][0-9]*\).*/\1/p')
    load_generation=$(grep ' event=NAV_LOAD_FINISHED ' "$timing_path" 2>/dev/null |
        tail -1 | sed -n 's/.* generation=\([0-9][0-9]*\).*/\1/p')
    if pidin ar 2>/dev/null > "$sample_path"
    then
        sample_process_states
        current_generation=$start_generation
        if [ -z "$current_generation" ]; then current_generation=-1; fi
        snapshot_processes lifecycle "$current_generation" "$sample_index" >> "$out_path"
        if [ "$launch_seen" -eq 0 ] &&
                awk -v ui="$ui_image" '$2 == ui { found=1 } END { exit found ? 0 : 1 }' "$sample_path"
        then
            snapshot_processes launch -1 "$sample_index" >> "$out_path"
            launch_seen=1
        fi
        if [ -n "$start_generation" ] && [ "$start_generation" != "$start_seen" ]
        then
            snapshot_processes nav-start "$start_generation" "$sample_index" >> "$out_path"
            start_seen=$start_generation
        fi
        if [ -n "$commit_generation" ] && [ "$commit_generation" != "$commit_seen" ]
        then
            snapshot_processes nav-commit "$commit_generation" "$sample_index" >> "$out_path"
            commit_seen=$commit_generation
        fi
        if [ -n "$load_generation" ] && [ "$load_generation" != "$load_seen" ]
        then
            snapshot_processes nav-load-finished "$load_generation" "$sample_index" >> "$out_path"
            load_seen=$load_generation
        fi
    else
        echo "PROCESS_SAMPLE_ERROR run_token=$run_token sample=$sample_index" >> "$out_path"
    fi
    sample_index=$(expr "$sample_index" + 1)
    sleep 1
    watcher_elapsed=$(expr "$SECONDS" - "$watcher_started_at")
done
if [ -e "$stop_path" ]
then
    watcher_end_reason=stop-file
else
    watcher_end_reason=deadline
fi
start_generation=$(grep ' event=NAV_START ' "$timing_path" 2>/dev/null |
    tail -1 | sed -n 's/.* generation=\([0-9][0-9]*\).*/\1/p')
commit_generation=$(grep ' event=NAV_COMMIT ' "$timing_path" 2>/dev/null |
    tail -1 | sed -n 's/.* generation=\([0-9][0-9]*\).*/\1/p')
load_generation=$(grep ' event=NAV_LOAD_FINISHED ' "$timing_path" 2>/dev/null |
    tail -1 | sed -n 's/.* generation=\([0-9][0-9]*\).*/\1/p')
if pidin ar 2>/dev/null > "$sample_path"
then
    sample_process_states
    if [ -n "$start_generation" ] && [ "$start_generation" != "$start_seen" ]
    then
        snapshot_processes nav-start "$start_generation" "$sample_index" >> "$out_path"
        start_seen=$start_generation
    fi
    if [ -n "$commit_generation" ] && [ "$commit_generation" != "$commit_seen" ]
    then
        snapshot_processes nav-commit "$commit_generation" "$sample_index" >> "$out_path"
        commit_seen=$commit_generation
    fi
    if [ -n "$load_generation" ] && [ "$load_generation" != "$load_seen" ]
    then
        snapshot_processes nav-load-finished "$load_generation" "$sample_index" >> "$out_path"
        load_seen=$load_generation
    fi
    final_generation=$load_generation
    if [ -z "$final_generation" ]; then final_generation=$load_seen; fi
    if [ -z "$final_generation" ]; then final_generation=-1; fi
    snapshot_processes final "$final_generation" "$sample_index" >> "$out_path"
else
    echo "PROCESS_SAMPLE_ERROR run_token=$run_token sample=$sample_index" >> "$out_path"
fi
echo "PROCESS_WATCHER_END run_token=$run_token samples=$(expr "$sample_index" + 1) reason=$watcher_end_reason" >> "$out_path"
'@
    $command = $template.Replace('__RUN_TOKEN__', $runToken)
    $command = $command.Replace('__OUT_PATH__', $remoteProcessLifecycle)
    $command = $command.Replace('__STOP_PATH__', $remoteProcessLifecycleStop)
    $command = $command.Replace(
        '__SAMPLE_PATH__', $remoteProcessLifecycleSample)
    $command = $command.Replace(
        '__STATE_PATH__', $remoteProcessLifecycleState)
    $command = $command.Replace('__UI_IMAGE__', $deviceUiImage)
    $command = $command.Replace('__WEB_IMAGE__', $deviceWebImage)
    $command = $command.Replace('__NETWORK_IMAGE__', $deviceNetworkImage)
    $command = $command.Replace(
        '__MAX_SECONDS__', "$processWatcherMaxSeconds")
    $command = $command.Replace(
        '__MAX_SAMPLES__', "$processWatcherMaxSamples")
    # PowerShell here-strings use CRLF on the Windows runner. PLINK forwards
    # those bytes verbatim, while the QNX /bin/sh command parser expects LF;
    # an embedded CR can make the whole background group fail before its
    # first evidence record is written. Normalize the generated device script
    # at the boundary instead of depending on the host checkout's EOL mode.
    $command.Replace("`r`n", "`n")
}

function Stop-ProcessLifecycleWatcher {
    param([switch]$ReadLog)

    if (-not $script:processLifecycleWatcherStarted) { return @() }
    $lines = @()
    if (-not $script:processLifecycleWatcherStopped) {
        # The stop marker is idempotent. Wait only a bounded interval for the
        # watcher's terminal record so an exception path cannot leave a pidin
        # poller running behind the next measurement.
        $lines = @(Invoke-Device (
            "test -e $remoteProcessLifecycleStop || " +
            ": > $remoteProcessLifecycleStop; i=0; " +
            'while [ "$i" -lt 15 ]; do ' +
            "if grep -q '^PROCESS_WATCHER_END run_token=$runToken ' " +
            "$remoteProcessLifecycle 2>/dev/null; then break; fi; " +
            'sleep 1; i=$(expr "$i" + 1); done; ' +
            "cat $remoteProcessLifecycle 2>/dev/null") -AllowFailure)
        if (@($lines | Where-Object {
                    "$_" -match
                        "^PROCESS_WATCHER_END run_token=$([Regex]::Escape($runToken)) "
                }).Count -eq 1) {
            $script:processLifecycleWatcherStopped = $true
        }
    }
    elseif ($ReadLog) {
        $lines = @(Invoke-Device `
            "cat $remoteProcessLifecycle 2>/dev/null" -AllowFailure)
    }
    if ($ReadLog) { return @($lines) }
    return @()
}

$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::bb10browser44-site-test-$stamp`n"
[IO.File]::WriteAllText($launchFile, $payload, [Text.Encoding]::ASCII)

$backupCreated = $false
$testStarted = $false
$siblingContaminationDetected = $false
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
$finalProcessInventory = @()
$processLifecycle = @()
$processLifecycleRaw = @()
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
$cpuEvidence = [pscustomobject]@{ Records = @(); Errors = @('not-collected') }
$timingSessionBeforeLaunch = @()
$timingSessionFresh = $false
$processLifecycleWatcherStarted = $false
$processLifecycleWatcherStopped = $false
$requiredTextFoundInRawEvidence =
    [string]::IsNullOrWhiteSpace($RequiredDomText)

try {
    # Fail before creating a settings backup or mutating the active settings.
    # A concurrently running Debug/Release sibling invalidates CPU and memory
    # attribution and must never cause this target package to be relaunched.
    $initialProcessLines = @(
        Invoke-Device 'pidin ar 2>/dev/null')
    $initialSiblingProcesses = @(Get-SiblingBrowserProcesses `
        -Lines $initialProcessLines -TargetDName $DName)
    if ($initialSiblingProcesses.Count -gt 0) {
        $siblingContaminationDetected = $true
        throw "Sibling BB10Browser44 package is active; refusing a contaminated run before settings mutation target=$DName siblings=$($initialSiblingProcesses.Line -join ' | ')"
    }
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
    # Start both watchers immediately before Navigator launches. The map
    # watcher retains legacy crash symbolization evidence, but now accepts only
    # this package's exact WebProcess executable. The lifecycle watcher records
    # every exact UI/Web/Network PID and phase transition under this run token.
    $mapWatcher =
        'i=0; while [ "$i" -lt 30 ]; do ' +
        'p=$(pidin ar 2>/dev/null | awk -v image=''' +
        $deviceWebImage + ''' ''$2 == image { print $1; exit }''); ' +
        'if [ -n "$p" ]; then m=$(pidin -p "$p" mem 2>/dev/null); ' +
        'if echo "$m" | grep WPEWebKit-2.0.so.1 >/dev/null 2>&1; ' +
        'then echo "pid=$p"; echo "$m"; exit 0; fi; fi; ' +
        'i=$(expr "$i" + 1); sleep 1; done; exit 1'
    $processWatcher = New-ProcessLifecycleWatcherCommand
    [IO.File]::WriteAllText(
        $processMapScript, $mapWatcher + "`n",
        [Text.UTF8Encoding]::new($false))
    [IO.File]::WriteAllText(
        $processLifecycleScript, $processWatcher,
        [Text.UTF8Encoding]::new($false))
    foreach ($watcherUpload in @(
            [pscustomobject]@{
                Local = $processMapScript
                Remote = $remoteProcessMapScript
            },
            [pscustomobject]@{
                Local = $processLifecycleScript
                Remote = $remoteProcessLifecycleScript
            }
        )) {
        & $pscp -batch -q -scp -i $KeyPath $watcherUpload.Local `
            "${target}:$($watcherUpload.Remote)"
        if ($LASTEXITCODE -ne 0) {
            throw "Could not upload watcher input: $($watcherUpload.Remote)"
        }
    }
    Invoke-Device (
        "test -f $remoteProcessMapScript; " +
        "test ! -L $remoteProcessMapScript; " +
        "test -f $remoteProcessLifecycleScript; " +
        "test ! -L $remoteProcessLifecycleScript") | Out-Null
    $prelaunchProcessLines = @(
        Invoke-Device 'pidin ar 2>/dev/null')
    $prelaunchSiblingProcesses = @(Get-SiblingBrowserProcesses `
        -Lines $prelaunchProcessLines -TargetDName $DName)
    if ($prelaunchSiblingProcesses.Count -gt 0) {
        $siblingContaminationDetected = $true
        throw "Sibling BB10Browser44 package is active; refusing a contaminated run target=$DName siblings=$($prelaunchSiblingProcesses.Line -join ' | ')"
    }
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
            "test ! -e $remoteProcessMap; " +
            "test ! -e $remoteProcessLifecycle; " +
            "test ! -e $remoteProcessLifecycleStop; " +
            "test ! -e $remoteProcessLifecycleSample; " +
            "test ! -e $remoteProcessLifecycleState; " +
            "test -f $remoteProcessMapScript; " +
            "test ! -L $remoteProcessMapScript; " +
            "test -f $remoteProcessLifecycleScript; " +
            "test ! -L $remoteProcessLifecycleScript"
        Invoke-Device $preserveSharedCommand | Out-Null
    } else {
        Invoke-Device (
            "rm -f $remoteDir/debug.log $remoteDir/stderr.log " +
            '/dev/shmem/bb10browser44-timing.log ' +
            "/dev/shmem/wpe-child-*.stderr.log $remoteSlackCaptchaLog " +
            "$remoteDomDump $remoteProcessMap $remoteProcessLifecycle " +
            "$remoteProcessLifecycleStop $remoteProcessLifecycleSample " +
            "$remoteProcessLifecycleState") |
            Out-Null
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
    # Snapshot after preservation/cleanup and before any new process is launched.
    $timingSessionBeforeLaunch = @(Invoke-Device (
        'sed -n ''/event=SESSION_START /p'' /dev/shmem/bb10browser44-timing.log 2>/dev/null') -AllowFailure)
    $processLifecycleWatcherStarted = $true
    Invoke-Device (
        # `on -d` is the QNX-native detach path. A plain shell `&` keeps the
        # PLINK channel open for compound jobs even after fd 0/1/2 redirects.
        # Feed uploaded data scripts through trusted /bin/sh so pathtrust does
        # not attempt to execute a writable /var/tmp file.
        "on -d /bin/sh < $remoteProcessMapScript " +
        "> $remoteProcessMap 2>&1 && " +
        "on -d /bin/sh < $remoteProcessLifecycleScript " +
        ">/dev/null 2>&1 && " +
        "cat $remoteLaunch > /pps/system/navigator/control") | Out-Null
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
        $memorySelector =
            'awk -v ui=''' + $deviceUiImage + ''' -v web=''' +
            $deviceWebImage + ''' -v network=''' + $deviceNetworkImage +
            ''' ''$2 == ui { print "ui " $1 } ' +
            '$2 == web { print "web " $1 } ' +
            '$2 == network { print "network " $1 }'' '
        $remoteMemoryWait =
            'test ! -e ' + $remoteMemoryProcessSample +
            '; start=$SECONDS; i=0; ' +
            'while [ $(expr $SECONDS - $start) -lt ' + $WaitSeconds +
            ' ]; do ' +
            'echo MEMORY_SAMPLE_BEGIN index=$i; ' +
            'grep -E ''^(MemTotal|MemFree):'' /proc/meminfo 2>/dev/null; ' +
            'pidin ar 2>/dev/null > ' + $remoteMemoryProcessSample + '; ' +
            $memorySelector + $remoteMemoryProcessSample +
            ' | while read role pid; do ' +
            'echo MEMORY_ROLE role=$role pid=$pid; ' +
            'pidin -p "$pid" -F %a,%c,%d,%m,%n 2>/dev/null | ' +
            'sed -n ''2p''; done; ' +
            'ui_count=$(' + $memorySelector + $remoteMemoryProcessSample +
            ' | awk ''$1 == "ui" { count++ } END { print count + 0 }''); ' +
            'web_count=$(' + $memorySelector + $remoteMemoryProcessSample +
            ' | awk ''$1 == "web" { count++ } END { print count + 0 }''); ' +
            'network_count=$(' + $memorySelector +
            $remoteMemoryProcessSample +
            ' | awk ''$1 == "network" { count++ } END { print count + 0 }''); ' +
            'if [ "$ui_count" -ne 1 ] || [ "$web_count" -lt 1 ] || ' +
            '[ "$network_count" -ne 1 ]; then ' +
            'echo MEMORY_CORE_EXITED index=$i; echo MEMORY_SAMPLE_END; ' +
            $memorySampleCleanup + '; exit 0; fi; ' +
            'echo MEMORY_SAMPLE_END; sleep ' + $MemoryPollSeconds + '; ' +
            'i=$(expr "$i" + 1); done; ' + $memorySampleCleanup + '; ' +
            'echo MEMORY_WAIT_LIMIT elapsed=$(expr $SECONDS - $start); exit 0'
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
    $timingSessionFresh = Test-WpeTimingSessionFreshness -Before $timingSessionBeforeLaunch -After $timing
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
    # Enumerate only exact executables belonging to this DName, then query
    # every final PID. A missing UI row, an unattributed PID, or any missing
    # cached/site WebProcess row is rejected by the attribution gate below.
    $allProcessLines = @(Invoke-Device 'pidin ar 2>/dev/null')
    $finalSiblingProcesses = @(Get-SiblingBrowserProcesses `
        -Lines $allProcessLines -TargetDName $DName)
    if ($finalSiblingProcesses.Count -gt 0) {
        $siblingContaminationDetected = $true
        throw "Sibling BB10Browser44 package appeared during run target=$DName siblings=$($finalSiblingProcesses.Line -join ' | ')"
    }
    $finalProcessInventory = @(Get-ExactCoreProcesses `
        -Lines $allProcessLines -ProcessDName $DName)
    $processes = @($finalProcessInventory | ForEach-Object { $_.Line })
    $cpuCommands = @($finalProcessInventory | ForEach-Object {
            "pidin -p $($_.Pid) -F %a,%n,%u,%v 2>/dev/null | " +
            "sed -n '2p'"
        })
    $cpuUsage = if ($cpuCommands.Count -gt 0) {
        @(Invoke-Device ($cpuCommands -join '; ') -AllowFailure)
    }
    else {
        @()
    }
    $cpuEvidence = Convert-CpuUsageEvidence `
        -Lines $cpuUsage -Inventory $finalProcessInventory

    # Stop the watcher only after the exact final inventory and CPU queries.
    # It emits one last state-aware snapshot before the terminal marker.
    $processLifecycleRaw = @(
        Stop-ProcessLifecycleWatcher -ReadLog)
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
    $processLifecycle = Protect-SensitiveLines -Lines $processLifecycleRaw
    $memoryTimeline = Protect-SensitiveLines -Lines $memoryTimeline
    $systemLines = Protect-SensitiveLines -Lines $systemLines
    Write-Lines $debugLog $debug
    Write-Lines $stderrLog $stderr
    Write-Lines $timingLog $timing
    Write-Lines $childLog $children
    Write-Lines $processLog $processes
    Write-Lines $cpuUsageLog $cpuUsage
    Write-Lines $processLifecycleLog $processLifecycle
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
    if ($processLifecycleWatcherStarted -and
            -not $processLifecycleWatcherStopped) {
        try {
            $emergencyLifecycle = @(
                Stop-ProcessLifecycleWatcher -ReadLog)
            if ($emergencyLifecycle.Count -gt 0) {
                $processLifecycleRaw = @($emergencyLifecycle)
                $processLifecycle = Protect-SensitiveLines `
                    -Lines $emergencyLifecycle
                Write-Lines $processLifecycleLog $processLifecycle
            }
            if (-not $processLifecycleWatcherStopped) {
                throw 'Lifecycle watcher did not emit its terminal record after bounded stop wait'
            }
        }
        catch {
            $watcherStopFailure = Protect-SensitiveText `
                -Text $_.Exception.Message
            $testError = if ($testError) {
                "$testError | watcher-stop=$watcherStopFailure"
            }
            else {
                "watcher-stop=$watcherStopFailure"
            }
        }
    }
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
        if ($siblingContaminationDetected) {
            # Never launch the target beside a sibling after a contamination
            # abort. If this run started the target, stop only that exact DName.
            if ($testStarted) {
                try {
                    Stop-DNameProcesses
                }
                catch {
                    $relaunchFailure =
                        "contamination-cleanup=$((Protect-SensitiveText -Text $_.Exception.Message))"
                }
            }
            "SITE_TEST_RELAUNCH_SKIPPED name=$safeOutputName reason=sibling-contamination"
        }
        elseif (($WaitForCaptchaResponse -and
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
            $watcherArtifactCleanup = if (
                    -not $processLifecycleWatcherStarted -or
                    $processLifecycleWatcherStopped) {
                "$remoteProcessLifecycle $remoteProcessLifecycleStop " +
                "$remoteProcessLifecycleSample " +
                "$remoteProcessLifecycleState " +
                "$remoteProcessMapScript " +
                "$remoteProcessLifecycleScript"
            }
            else {
                # Keep the stop marker present if terminal state could not be
                # confirmed. The finite watcher deadline remains the fallback.
                ''
            }
            Invoke-Device (
                "rm -f $remoteRestoreTemp $remoteLaunch $remoteProcessMap " +
                $watcherArtifactCleanup) -AllowFailure | Out-Null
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
        $processLifecycleLog,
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
if (-not $timingSessionFresh) {
    $navStartEvents = @()
    $navCommitEvents = @()
    $navLoadEvents = @()
    $genericCommitted = $false
    $genericLoadFinished = $false
}
$lastStartEvent = $navStartEvents | Select-Object -Last 1
$lastCommitEvent = $navCommitEvents | Select-Object -Last 1
$lastLoadEvent = $navLoadEvents | Select-Object -Last 1
$navigationGeneration = -1
if ($lastStartEvent -and $lastCommitEvent -and $lastLoadEvent -and
        $lastStartEvent.Generation -eq $lastCommitEvent.Generation -and
        $lastCommitEvent.Generation -eq $lastLoadEvent.Generation -and
        $lastStartEvent.Index -lt $lastCommitEvent.Index -and
        $lastCommitEvent.Index -lt $lastLoadEvent.Index) {
    $navigationGeneration = [int64]$lastLoadEvent.Generation
}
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
$cleanTimingReady = if (-not $timingSessionFresh) {
    $false
} elseif ($slackPublicRedirectMode) {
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
$lifecycleEvidence = Convert-ProcessLifecycleEvidence `
    -Lines $processLifecycleRaw -ExpectedRunToken $runToken `
    -ProcessDName $DName
$processAttribution = Get-ProcessAttributionSummary `
    -LifecycleEvidence $lifecycleEvidence -CpuEvidence $cpuEvidence `
    -FinalInventory $finalProcessInventory `
    -NavigationGeneration $navigationGeneration `
    -ExpectedRunToken $runToken
$processAttributionReady = [bool]$processAttribution.complete
$success = $timingSessionFresh -and $committed -and $loadFinished -and $domEvidenceSatisfied -and
    $telegramReady -and $requiredTextFound -and $wasmReady -and
    $captchaEvidenceSatisfied -and $cleanTimingReady -and
    $processAlive -and $processAttributionReady -and -not $fatal

$result = [ordered]@{
    schema = 'wpe2444-site-test-result-v2'
    run_token = $runToken
    navigation_generation = $navigationGeneration
    harness_source_sha256 = $harnessSourceSha256
    harness_source = [ordered]@{
        path = 'tools/windows/Run-WPE2444SiteTest.ps1'
        sha256 = $harnessSourceSha256
    }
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
    timing_session_fresh = $timingSessionFresh
    timing_freshness_helper_sha256 = $timingHelperSha256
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
    process_attribution_ready = $processAttributionReady
    process_attribution = $processAttribution
    phase_pid_map = @($processAttribution.phase_pid_map)
    ui_cpu_s = [double]$processAttribution.cpu_seconds.ui
    site_web_cpu_s = [double]$processAttribution.cpu_seconds.web_site
    web_auxiliary_cpu_s =
        [double]$processAttribution.cpu_seconds.web_auxiliary
    web_cpu_s = [double]$processAttribution.cpu_seconds.web_total
    network_cpu_s = [double]$processAttribution.cpu_seconds.network
    browser_cpu_s = [double]$processAttribution.cpu_seconds.browser_total
    fatal_marker = $fatal
    success = $success
    settings_before_sha256 = $settingsBeforeSha256
    settings_test_sha256 = $settingsTestSha256
    child_log_isolation = $childLogIsolation
    cpu_usage = @($cpuUsage)
    result_dir = "$work"
}
$prettyResultJson = Protect-SensitiveText -Text (
    $result | ConvertTo-Json -Depth 12)
$compactResultJson = Protect-SensitiveText -Text (
    $result | ConvertTo-Json -Depth 12 -Compress)
$prettyResultJson | Set-Content -Encoding ASCII $resultJson
$compactResultJson | Write-Output
if (-not $success) { exit 2 }
"WPE2444_SITE_TEST_OK name=$safeOutputName result=$work"
