[CmdletBinding()]
param(
    [ValidateRange(1, 168)]
    [int]$DurationHours = 48,

    [ValidateRange(5, 300)]
    [int]$PollSeconds = 30,

    [ValidateRange(30, 900)]
    [int]$MaximumBackoffSeconds = 300,

    [ValidateRange(5, 120)]
    [int]$CommandTimeoutSeconds = 45,

    [switch]$SingleSample,

    [ValidatePattern('^com[.]example[.]BB10Browser44Debug[.][A-Za-z0-9](?:[A-Za-z0-9_.-]*[A-Za-z0-9])?$')]
    [string]$DName =
        'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b',

    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9_.-]*[A-Za-z0-9])?$')]
    [string]$ResultSet = 'unattended-monitor',

    [ValidateSet('169.254.0.1')]
    [string]$DeviceHost = '169.254.0.1',

    [ValidateSet('root')]
    [string]$DeviceUser = 'root',

    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-ProhibitedCommandPatterns {
    $wordTokens = @(
        [string]::Concat('rm', 'dir'),
        [string]::Concat('s', 'lay'),
        [string]::Concat('p', 'kill')
    )
    $escapedWords = @($wordTokens | ForEach-Object {
            [Regex]::Escape($_)
        })
    $signalVerb = [string]::Concat('ki', 'll')
    $fatalSignalName = [string]::Concat('SIG', 'K', 'ILL')
    $shortFatalSignalName = [string]::Concat('K', 'ILL')

    return @(
        ('(?i)(?<![A-Za-z0-9_])(?:' +
            ($escapedWords -join '|') +
            ')(?![A-Za-z0-9_])'),
        ('(?i)(?<![A-Za-z0-9_])' +
            [Regex]::Escape($signalVerb) +
            '\s+(?:(?:-s\s+)?' +
            [Regex]::Escape($fatalSignalName) +
            '|' +
            [Regex]::Escape("-$fatalSignalName") +
            '|' +
            [Regex]::Escape("-$shortFatalSignalName") +
            '|-9(?![0-9]))')
    )
}

function Assert-StaticCommandSafety {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Text,

        [Parameter(Mandatory = $true)]
        [string]$Context
    )

    foreach ($pattern in @(Get-ProhibitedCommandPatterns)) {
        $match = [Regex]::Match($Text, $pattern)
        if ($match.Success) {
            throw "Prohibited command pattern in $Context at index=$($match.Index)"
        }
    }
}

if ([string]::IsNullOrWhiteSpace($PSCommandPath) -or
        -not (Test-Path -LiteralPath $PSCommandPath -PathType Leaf)) {
    throw 'The monitor must run from its saved script file.'
}
$scriptSource = [IO.File]::ReadAllText($PSCommandPath)
Assert-StaticCommandSafety -Text $scriptSource -Context 'script source'

if ($MaximumBackoffSeconds -lt $PollSeconds) {
    throw 'MaximumBackoffSeconds must be at least PollSeconds.'
}

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$target = "$DeviceUser@$DeviceHost"
$remoteSharedDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteDebugLog = "$remoteSharedDir/debug.log"
$installedNative = "/apps/$DName/native"
$installedWebProcess =
    "$installedNative/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
$installedNetworkProcess =
    "$installedNative/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
$sessionStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$sessionId =
    "$sessionStamp-$([Guid]::NewGuid().ToString('N').Substring(0, 8))"
$markerPrefix = "__BB10_MONITOR_$($sessionId.Replace('-', '_').ToUpperInvariant())"
$markers = [ordered]@{
    SnapshotBegin = "${markerPrefix}_SNAPSHOT_BEGIN__"
    ProcessBegin = "${markerPrefix}_PROCESS_BEGIN__"
    ProcessRc = "${markerPrefix}_PROCESS_RC__"
    ProcessEnd = "${markerPrefix}_PROCESS_END__"
    DisplayBegin = "${markerPrefix}_DISPLAY_BEGIN__"
    DisplayRc = "${markerPrefix}_DISPLAY_RC__"
    DisplayEnd = "${markerPrefix}_DISPLAY_END__"
    SharedDfBegin = "${markerPrefix}_SHARED_DF_BEGIN__"
    SharedDfRc = "${markerPrefix}_SHARED_DF_RC__"
    SharedDfEnd = "${markerPrefix}_SHARED_DF_END__"
    AppsDfBegin = "${markerPrefix}_APPS_DF_BEGIN__"
    AppsDfRc = "${markerPrefix}_APPS_DF_RC__"
    AppsDfEnd = "${markerPrefix}_APPS_DF_END__"
    MemoryBegin = "${markerPrefix}_MEMORY_BEGIN__"
    MemoryRc = "${markerPrefix}_MEMORY_RC__"
    MemoryEnd = "${markerPrefix}_MEMORY_END__"
    CrashBegin = "${markerPrefix}_CRASH_BEGIN__"
    CrashRc = "${markerPrefix}_CRASH_RC__"
    CrashEnd = "${markerPrefix}_CRASH_END__"
    SnapshotEnd = "${markerPrefix}_SNAPSHOT_END__"
}

# This is the monitor's only device command. Every operation emits data to the
# existing SSH channel; it does not alter app lifecycle, settings, or files.
$snapshotCommand = @(
    "echo '$($markers.SnapshotBegin)'"
    "echo '$($markers.ProcessBegin)'"
    'pidin ar 2>/dev/null'
    "echo '$($markers.ProcessRc):'`$?"
    "echo '$($markers.ProcessEnd)'"
    "echo '$($markers.DisplayBegin)'"
    'cat /pps/services/backlight/display0/state 2>/dev/null'
    "echo '$($markers.DisplayRc):'`$?"
    "echo '$($markers.DisplayEnd)'"
    "echo '$($markers.SharedDfBegin)'"
    "df -k '$remoteSharedDir' 2>/dev/null"
    "echo '$($markers.SharedDfRc):'`$?"
    "echo '$($markers.SharedDfEnd)'"
    "echo '$($markers.AppsDfBegin)'"
    "df -k '$installedNative' 2>/dev/null"
    "echo '$($markers.AppsDfRc):'`$?"
    "echo '$($markers.AppsDfEnd)'"
    "echo '$($markers.MemoryBegin)'"
    'cat /proc/meminfo 2>/dev/null'
    "echo '$($markers.MemoryRc):'`$?"
    "echo '$($markers.MemoryEnd)'"
    "echo '$($markers.CrashBegin)'"
    "tail -400 '$remoteDebugLog' 2>/dev/null"
    "echo '$($markers.CrashRc):'`$?"
    "echo '$($markers.CrashEnd)'"
    "echo '$($markers.SnapshotEnd)'"
) -join '; '
Assert-StaticCommandSafety -Text $snapshotCommand -Context 'QNX snapshot command'

foreach ($required in @($plink, $KeyPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required path not found: $required"
    }
}

function Invoke-DeviceSnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Command
    )

    Assert-StaticCommandSafety -Text $Command -Context 'QNX command invocation'
    if ($Command.Contains('"')) {
        throw 'The read-only QNX snapshot command must not contain a double quote.'
    }
    $outputText = ''
    $errorText = ''
    $exitCode = -1
    $invocationError = ''
    $timedOut = $false
    $process = New-Object Diagnostics.Process
    try {
        $startInfo = New-Object Diagnostics.ProcessStartInfo
        $startInfo.FileName = $plink
        $startInfo.Arguments =
            "-batch -ssh $target -i `"$KeyPath`" `"$Command`""
        $startInfo.UseShellExecute = $false
        $startInfo.CreateNoWindow = $true
        $startInfo.RedirectStandardOutput = $true
        $startInfo.RedirectStandardError = $true
        $process.StartInfo = $startInfo
        if (-not $process.Start()) {
            throw 'PLINK process did not start.'
        }
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $exited = $process.WaitForExit($CommandTimeoutSeconds * 1000)
        if (-not $exited) {
            $timedOut = $true
            $invocationError =
                "PLINK timeout after $CommandTimeoutSeconds seconds"
            try {
                $process.Kill()
            }
            catch {
                $invocationError += "; local PLINK stop failed: $($_.Exception.Message)"
            }
            $exited = $process.WaitForExit(5000)
        }
        if ($exited) {
            # Complete redirected async readers only after the local PLINK
            # process has exited. The remote command itself is read-only.
            $process.WaitForExit()
            $outputText = $stdoutTask.Result
            $errorText = $stderrTask.Result
            if (-not $timedOut) {
                $exitCode = $process.ExitCode
            }
        }
        elseif ([string]::IsNullOrEmpty($invocationError)) {
            $invocationError = 'PLINK did not exit after its local timeout.'
        }
    }
    catch {
        if ([string]::IsNullOrEmpty($invocationError)) {
            $invocationError = $_.Exception.Message
        }
    }
    finally {
        $process.Dispose()
    }

    $output = @()
    if (-not [string]::IsNullOrEmpty($outputText)) {
        $output += @($outputText -split "`r?`n" | Where-Object { $_ -ne '' })
    }
    if (-not [string]::IsNullOrEmpty($errorText)) {
        $output += @($errorText -split "`r?`n" | Where-Object { $_ -ne '' })
    }
    return [pscustomobject][ordered]@{
        exit_code = [int]$exitCode
        invocation_error = $invocationError
        lines = @($output | ForEach-Object { "$_" })
        timed_out = $timedOut
    }
}

function Get-SnapshotSection {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Lines,

        [Parameter(Mandatory = $true)]
        [string]$BeginMarker,

        [Parameter(Mandatory = $true)]
        [string]$EndMarker
    )

    $beginIndexes = New-Object 'System.Collections.Generic.List[int]'
    $endIndexes = New-Object 'System.Collections.Generic.List[int]'
    for ($index = 0; $index -lt $Lines.Count; $index++) {
        $line = $Lines[$index].Trim()
        if ($line -ceq $BeginMarker) {
            $beginIndexes.Add($index)
        }
        if ($line -ceq $EndMarker) {
            $endIndexes.Add($index)
        }
    }
    if ($beginIndexes.Count -ne 1 -or $endIndexes.Count -ne 1 -or
            $endIndexes[0] -le $beginIndexes[0]) {
        throw "Incomplete snapshot section begin=$BeginMarker end=$EndMarker"
    }

    $section = New-Object 'System.Collections.Generic.List[string]'
    for ($index = $beginIndexes[0] + 1;
            $index -lt $endIndexes[0];
            $index++) {
        $section.Add($Lines[$index])
    }
    return $section.ToArray()
}

function Get-ProbeReturnCode {
    param(
        [Parameter(Mandatory = $true)][string[]]$Lines,
        [Parameter(Mandatory = $true)][string]$Marker
    )

    $pattern = '^' + [Regex]::Escape("${Marker}:") + '(?<rc>[0-9]+)$'
    $matches = @($Lines | Where-Object { $_.Trim() -match $pattern })
    if ($matches.Count -ne 1 -or
            $matches[0].Trim() -notmatch $pattern) {
        throw "Missing or duplicate probe return code marker: $Marker"
    }
    return [int]$Matches['rc']
}

function Get-ProcessSnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Lines
    )

    $records = New-Object 'System.Collections.Generic.List[object]'
    foreach ($line in $Lines) {
        if ($line -notmatch '^\s*(?<pid>[1-9][0-9]*)\s+(?<image>\S+)') {
            continue
        }
        $pidValue = [int]$Matches['pid']
        $image = $Matches['image']
        $role = ''
        if ([string]::Equals(
                $image, $DName, [StringComparison]::Ordinal)) {
            $role = 'ui'
        }
        elseif ([string]::Equals(
                $image,
                $installedWebProcess,
                [StringComparison]::Ordinal)) {
            $role = 'web'
        }
        elseif ([string]::Equals(
                $image,
                $installedNetworkProcess,
                [StringComparison]::Ordinal)) {
            $role = 'network'
        }
        elseif ($image.StartsWith(
                "$installedNative/",
                [StringComparison]::Ordinal)) {
            $role = 'other'
        }
        else {
            continue
        }
        $records.Add([pscustomobject][ordered]@{
                pid = $pidValue
                role = $role
                image = $image
            })
    }

    $uiPids = @($records | Where-Object { $_.role -ceq 'ui' } |
        ForEach-Object { [int]$_.pid } | Sort-Object -Unique)
    $webPids = @($records | Where-Object { $_.role -ceq 'web' } |
        ForEach-Object { [int]$_.pid } | Sort-Object -Unique)
    $networkPids = @($records |
        Where-Object { $_.role -ceq 'network' } |
        ForEach-Object { [int]$_.pid } | Sort-Object -Unique)
    $otherPids = @($records | Where-Object { $_.role -ceq 'other' } |
        ForEach-Object { [int]$_.pid } | Sort-Object -Unique)

    return [pscustomobject][ordered]@{
        ui = [pscustomobject][ordered]@{
            count = $uiPids.Count
            pids = $uiPids
        }
        web = [pscustomobject][ordered]@{
            count = $webPids.Count
            pids = $webPids
        }
        network = [pscustomobject][ordered]@{
            count = $networkPids.Count
            pids = $networkPids
        }
        other = [pscustomobject][ordered]@{
            count = $otherPids.Count
            pids = $otherPids
        }
        package_process_count = $records.Count
    }
}

function Get-CurrentBrightness {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Lines
    )

    $values = @()
    foreach ($line in $Lines) {
        if ($line.Trim() -match
                '^CurrentBrightness:n:(?<value>[0-9]+(?:[.][0-9]+)?)$') {
            $parsed = 0.0
            if (-not [double]::TryParse(
                    $Matches['value'],
                    [Globalization.NumberStyles]::Float,
                    [Globalization.CultureInfo]::InvariantCulture,
                    [ref]$parsed)) {
                throw 'Malformed CurrentBrightness value.'
            }
            $values += $parsed
        }
    }
    if ($values.Count -ne 1) {
        return $null
    }
    return [double]$values[0]
}

function Get-DfAvailableKiB {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Lines
    )

    for ($lineIndex = $Lines.Count - 1;
            $lineIndex -ge 0;
            $lineIndex--) {
        $line = $Lines[$lineIndex].Trim()
        if ([string]::IsNullOrWhiteSpace($line)) {
            continue
        }
        $parts = @($line -split '\s+')
        for ($partIndex = 0;
                $partIndex -lt $parts.Count;
                $partIndex++) {
            if ($parts[$partIndex] -notmatch '^[0-9]+%$' -or
                    $partIndex -lt 1) {
                continue
            }
            $available = [long]0
            if ([long]::TryParse(
                    $parts[$partIndex - 1],
                    [ref]$available) -and
                    $available -ge 0) {
                return $available
            }
        }
    }
    return $null
}

function Get-MemorySnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Lines
    )

    $values = @{}
    foreach ($line in $Lines) {
        if ($line -match
                '^\s*(?<name>[A-Za-z][A-Za-z0-9_]*):\s*(?<value>[0-9]+)\s*kB\b') {
            $values[$Matches['name']] = [long]$Matches['value']
        }
    }
    $totalKiB = if ($values.ContainsKey('MemTotal')) {
        [long]$values['MemTotal']
    }
    else {
        $null
    }
    $freeKiB = if ($values.ContainsKey('MemFree')) {
        [long]$values['MemFree']
    }
    else {
        $null
    }
    $availableKiB = if ($values.ContainsKey('MemAvailable')) {
        [long]$values['MemAvailable']
    }
    else {
        $null
    }
    $selectedFreeKiB = if ($null -ne $availableKiB) {
        $availableKiB
    }
    else {
        $freeKiB
    }

    return [pscustomobject][ordered]@{
        total_kib = $totalKiB
        free_kib = $freeKiB
        available_kib = $availableKiB
        selected_free_kib = $selectedFreeKiB
    }
}

function Get-BackoffSeconds {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateRange(1, 1000000)]
        [int]$FailureCount
    )

    $exponent = [Math]::Min($FailureCount - 1, 10)
    $candidate = [long]$PollSeconds *
        [long][Math]::Pow(2, $exponent)
    return [int][Math]::Min(
        [long]$MaximumBackoffSeconds,
        $candidate)
}

function Get-SafeErrorText {
    param(
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Text
    )

    if ([string]::IsNullOrEmpty($Text)) {
        return ''
    }
    $singleLine = ($Text -replace '[\r\n\t]+', ' ').Trim()
    if ($singleLine.Length -gt 500) {
        return $singleLine.Substring(0, 500)
    }
    return $singleLine
}

$resultDir = Join-Path $root "device-results\$ResultSet"
New-Item -ItemType Directory -Force -Path $resultDir | Out-Null
$ndjsonPath = Join-Path $resultDir "$sessionId-debug.ndjson"
$fileStream = [IO.File]::Open(
    $ndjsonPath,
    [IO.FileMode]::CreateNew,
    [IO.FileAccess]::Write,
    [IO.FileShare]::Read)
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$script:ndjsonWriter = New-Object -TypeName System.IO.StreamWriter `
    -ArgumentList @($fileStream, $utf8NoBom)
$script:ndjsonWriter.AutoFlush = $true

function Write-NdjsonRecord {
    param(
        [Parameter(Mandatory = $true)]
        $Record
    )

    $json = $Record | ConvertTo-Json -Depth 10 -Compress
    $script:ndjsonWriter.WriteLine($json)
}

$schema = 'bb10browser44-wpe2444-unattended-monitor-v1'
$scriptHash =
    Get-FileHash -Algorithm SHA256 -LiteralPath $PSCommandPath
$scriptSha256 = $scriptHash.Hash.ToLowerInvariant()
$durationSeconds = [long]$DurationHours * [long]3600
$watch = [Diagnostics.Stopwatch]::StartNew()
$sampleNumber = 0
$consecutiveUnknown = 0
$lastCrashMarkerCount = $null
$primaryError = $null
$completed = $false

try {
    Write-NdjsonRecord -Record ([pscustomobject][ordered]@{
            schema = $schema
            record_type = 'monitor_start'
            timestamp_utc = [DateTimeOffset]::UtcNow.ToString('o')
            session_id = $sessionId
            dname = $DName
            duration_hours = $DurationHours
            poll_seconds = $PollSeconds
            maximum_backoff_seconds = $MaximumBackoffSeconds
            command_timeout_seconds = $CommandTimeoutSeconds
            single_sample = [bool]$SingleSample
            device_host = $DeviceHost
            script_sha256 = $scriptSha256
            device_policy = 'read-only-no-lifecycle-action-v1'
        })

    while ([long]$watch.Elapsed.TotalSeconds -lt $durationSeconds) {
        $sampleNumber++
        $sampleTimestamp = [DateTimeOffset]::UtcNow
        $snapshot = Invoke-DeviceSnapshot -Command $snapshotCommand
        $nextPollSeconds = $PollSeconds
        $record = $null

        if ([int]$snapshot.exit_code -ne 0 -or
                -not [string]::IsNullOrEmpty(
                    "$($snapshot.invocation_error)")) {
            $consecutiveUnknown++
            $nextPollSeconds =
                Get-BackoffSeconds -FailureCount $consecutiveUnknown
            $transportText = if (-not [string]::IsNullOrEmpty(
                    "$($snapshot.invocation_error)")) {
                "$($snapshot.invocation_error)"
            }
            else {
                (@($snapshot.lines) -join ' ')
            }
            $record = [pscustomobject][ordered]@{
                schema = $schema
                record_type = 'sample'
                sequence = $sampleNumber
                timestamp_utc = $sampleTimestamp.ToString('o')
                elapsed_seconds =
                    [Math]::Round($watch.Elapsed.TotalSeconds, 3)
                status = 'UNKNOWN'
                dname = $DName
                transport = [pscustomobject][ordered]@{
                    state = 'UNKNOWN'
                    exit_code = [int]$snapshot.exit_code
                    timed_out = [bool]$snapshot.timed_out
                    consecutive_unknown = $consecutiveUnknown
                    error = Get-SafeErrorText -Text $transportText
                }
                next_poll_seconds = $nextPollSeconds
                lifecycle_action_taken = $false
            }
        }
        else {
            try {
                $lines = [string[]]@($snapshot.lines)
                $snapshotBeginCount = @($lines | Where-Object {
                        $_.Trim() -ceq $markers.SnapshotBegin
                    }).Count
                $snapshotEndCount = @($lines | Where-Object {
                        $_.Trim() -ceq $markers.SnapshotEnd
                    }).Count
                if ($snapshotBeginCount -ne 1 -or
                        $snapshotEndCount -ne 1) {
                    throw 'Device snapshot boundary is incomplete.'
                }

                $processLines = @(Get-SnapshotSection -Lines $lines `
                    -BeginMarker $markers.ProcessBegin `
                    -EndMarker $markers.ProcessEnd)
                $displayLines = @(Get-SnapshotSection -Lines $lines `
                    -BeginMarker $markers.DisplayBegin `
                    -EndMarker $markers.DisplayEnd)
                $sharedDfLines = @(Get-SnapshotSection -Lines $lines `
                    -BeginMarker $markers.SharedDfBegin `
                    -EndMarker $markers.SharedDfEnd)
                $appsDfLines = @(Get-SnapshotSection -Lines $lines `
                    -BeginMarker $markers.AppsDfBegin `
                    -EndMarker $markers.AppsDfEnd)
                $memoryLines = @(Get-SnapshotSection -Lines $lines `
                    -BeginMarker $markers.MemoryBegin `
                    -EndMarker $markers.MemoryEnd)
                $crashLines = @(Get-SnapshotSection -Lines $lines `
                    -BeginMarker $markers.CrashBegin `
                    -EndMarker $markers.CrashEnd)

                $probeReturnCodes = [ordered]@{
                    process = Get-ProbeReturnCode -Lines $processLines `
                        -Marker $markers.ProcessRc
                    display = Get-ProbeReturnCode -Lines $displayLines `
                        -Marker $markers.DisplayRc
                    shared_df = Get-ProbeReturnCode -Lines $sharedDfLines `
                        -Marker $markers.SharedDfRc
                    apps_df = Get-ProbeReturnCode -Lines $appsDfLines `
                        -Marker $markers.AppsDfRc
                    memory = Get-ProbeReturnCode -Lines $memoryLines `
                        -Marker $markers.MemoryRc
                    crash_tail = Get-ProbeReturnCode -Lines $crashLines `
                        -Marker $markers.CrashRc
                }
                foreach ($probeReturnCode in
                        $probeReturnCodes.GetEnumerator()) {
                    if ([int]$probeReturnCode.Value -ne 0) {
                        throw "Device probe failed: $($probeReturnCode.Key) rc=$($probeReturnCode.Value)"
                    }
                }
                $processInventoryCount = @($processLines | Where-Object {
                    $_ -match '^\s*[1-9][0-9]*\s+\S+'
                }).Count
                if ($processInventoryCount -lt 10) {
                    throw "Incomplete process inventory: count=$processInventoryCount"
                }

                $processes = Get-ProcessSnapshot -Lines $processLines
                $brightness =
                    Get-CurrentBrightness -Lines $displayLines
                $sharedFreeKiB =
                    Get-DfAvailableKiB -Lines $sharedDfLines
                $appsFreeKiB =
                    Get-DfAvailableKiB -Lines $appsDfLines
                $memory = Get-MemorySnapshot -Lines $memoryLines
                if ($null -eq $brightness -or
                        $null -eq $sharedFreeKiB -or
                        $null -eq $appsFreeKiB -or
                        $null -eq $memory.total_kib -or
                        $null -eq $memory.selected_free_kib) {
                    throw 'One or more required device metrics could not be parsed.'
                }
                $crashMarker = 'APP CRASH_SIGNAL'
                $crashMarkerCount = @($crashLines | Where-Object {
                        $_ -match [Regex]::Escape($crashMarker)
                    }).Count
                $newCrashMarkerCount = if ($null -eq $lastCrashMarkerCount) {
                    0
                }
                elseif ($crashMarkerCount -gt $lastCrashMarkerCount) {
                    $crashMarkerCount - $lastCrashMarkerCount
                }
                else { 0 }
                $crashTailReset = $null -ne $lastCrashMarkerCount -and
                    $crashMarkerCount -lt $lastCrashMarkerCount
                $lastCrashMarkerCount = $crashMarkerCount

                $status = if (
                    [int]$processes.ui.count -eq 0 -and
                    [int]$processes.web.count -eq 0 -and
                    [int]$processes.network.count -eq 0
                ) {
                    'APP_ABSENT'
                }
                elseif ($newCrashMarkerCount -gt 0) {
                    'CRASH_MARKER'
                }
                elseif (
                    [int]$processes.ui.count -eq 1 -and
                    [int]$processes.web.count -eq 1 -and
                    [int]$processes.network.count -eq 1 -and
                    $null -ne $brightness -and
                    [double]$brightness -gt 0.0
                ) {
                    'HEALTHY'
                }
                else {
                    'DEGRADED'
                }

                $consecutiveUnknown = 0
                $record = [pscustomobject][ordered]@{
                    schema = $schema
                    record_type = 'sample'
                    sequence = $sampleNumber
                    timestamp_utc = $sampleTimestamp.ToString('o')
                    elapsed_seconds =
                        [Math]::Round($watch.Elapsed.TotalSeconds, 3)
                    status = $status
                    dname = $DName
                    transport = [pscustomobject][ordered]@{
                        state = 'OK'
                        exit_code = [int]$snapshot.exit_code
                        timed_out = [bool]$snapshot.timed_out
                        consecutive_unknown = 0
                        error = ''
                    }
                    probes = [pscustomobject]$probeReturnCodes
                    processes = $processes
                    display = [pscustomobject][ordered]@{
                        current_brightness = $brightness
                        awake = [bool](
                            $null -ne $brightness -and
                            [double]$brightness -gt 0.0)
                    }
                    storage = [pscustomobject][ordered]@{
                        shared_free_kib = $sharedFreeKiB
                        apps_free_kib = $appsFreeKiB
                    }
                    memory = $memory
                    crash = [pscustomobject][ordered]@{
                        marker = $crashMarker
                        present = [bool]($crashMarkerCount -gt 0)
                        count_in_tail = $crashMarkerCount
                        new_since_previous = $newCrashMarkerCount
                        tail_baseline_reset = $crashTailReset
                    }
                    next_poll_seconds = $nextPollSeconds
                    lifecycle_action_taken = $false
                }
            }
            catch {
                $consecutiveUnknown++
                $nextPollSeconds =
                    Get-BackoffSeconds -FailureCount $consecutiveUnknown
                $record = [pscustomobject][ordered]@{
                    schema = $schema
                    record_type = 'sample'
                    sequence = $sampleNumber
                    timestamp_utc = $sampleTimestamp.ToString('o')
                    elapsed_seconds =
                        [Math]::Round($watch.Elapsed.TotalSeconds, 3)
                    status = 'UNKNOWN'
                    dname = $DName
                    transport = [pscustomobject][ordered]@{
                        state = 'OK_UNPARSEABLE'
                        exit_code = [int]$snapshot.exit_code
                        timed_out = [bool]$snapshot.timed_out
                        consecutive_unknown = $consecutiveUnknown
                        error = Get-SafeErrorText `
                            -Text $_.Exception.Message
                    }
                    next_poll_seconds = $nextPollSeconds
                    lifecycle_action_taken = $false
                }
            }
        }

        Write-NdjsonRecord -Record $record
        "{0} status={1} sample={2} next={3}s output={4}" -f `
            $sampleTimestamp.ToString('o'),
            $record.status,
            $sampleNumber,
            $nextPollSeconds,
            $ndjsonPath

        if ($SingleSample) {
            break
        }

        $remainingSeconds =
            $durationSeconds - [long]$watch.Elapsed.TotalSeconds
        if ($remainingSeconds -gt 0) {
            Start-Sleep -Seconds ([int][Math]::Min(
                    [long]$nextPollSeconds,
                    $remainingSeconds))
        }
    }
    $completed = $true
}
catch {
    $primaryError = $_
    Write-NdjsonRecord -Record ([pscustomobject][ordered]@{
            schema = $schema
            record_type = 'monitor_error'
            timestamp_utc = [DateTimeOffset]::UtcNow.ToString('o')
            elapsed_seconds =
                [Math]::Round($watch.Elapsed.TotalSeconds, 3)
            samples = $sampleNumber
            error = Get-SafeErrorText -Text $_.Exception.Message
            lifecycle_action_taken = $false
        })
}
finally {
    try {
        Write-NdjsonRecord -Record ([pscustomobject][ordered]@{
                schema = $schema
                record_type = 'monitor_end'
                timestamp_utc = [DateTimeOffset]::UtcNow.ToString('o')
                elapsed_seconds =
                    [Math]::Round($watch.Elapsed.TotalSeconds, 3)
                samples = $sampleNumber
                completed = $completed
                lifecycle_action_taken = $false
            })
    }
    finally {
        $watch.Stop()
        $script:ndjsonWriter.Dispose()
        $fileStream.Dispose()
    }
}

if ($null -ne $primaryError) {
    throw $primaryError
}

"WPE2444_UNATTENDED_MONITOR_OK samples=$sampleNumber output=$ndjsonPath"
