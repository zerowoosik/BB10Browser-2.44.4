param(
    [ValidatePattern('^[A-Za-z0-9._-]+$')]
    [string]$DName = 'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b',
    [ValidateSet(
        'jit-off',
        'baseline1000',
        'baseline5000',
        'dfg3000',
        'large-image-on',
        'image-priority-on',
        'prepaint-246',
        'prepaint-3610',
        'cache-192',
        'cache-384',
        'webprocess-prewarm',
        'production-baseline',
        'production-font-preload-full',
        'production-font-preload-head-scan',
        'production-frame-60',
        'production-prepaint-246',
        'production-prepaint-3610',
        'production-jit-off',
        'production-dom-cache',
        'production-large-image',
        'production-fcp-image-admission',
        'production-image-priority',
        'production-image-subsampling-0',
        'production-jpeg-subsampling-1',
        'production-image-subsampling-1',
        'production-cache-384',
        'production-style-cache',
        'production-style-coalesce',
        'production-dns-naver',
        'production-naver-telemetry-filter-off',
        'production-naver-telemetry-filter-on',
        'production-naver-prepaint-246',
        'production-naver-prepaint-3610',
        'production-naver-ua-safari',
        'production-naver-ua-chromium',
        'production-naver-fcp-image-on',
        'production-dns-link',
        'production-preconnect-naver',
        'production-worker-32',
        'production-worker-64',
        'production-worker-96',
        'production-worker-128',
        'production-worker-256',
        'production-worker-512',
        'production-messageport',
        'production-worker-128-messageport',
        'production-worker-256-messageport',
        'production-worker-512-messageport'
    )]
    [string]$TestProfile = 'baseline1000',
    [ValidateRange(0, 10)]
    [int]$NaverRuns = 3,
    [ValidateRange(0, 10)]
    [int]$DaumRuns = 3,
    [ValidateRange(0, 10)]
    [int]$YouTubeRuns = 2,
    [ValidateRange(0, 10)]
    [int]$TelegramRuns = 2,
    [ValidateRange(0, 3)]
    [int]$SlackRuns = 1,
    [ValidateRange(0, 10)]
    [int]$GoogleRuns = 1,
    [ValidateRange(0, 10)]
    [int]$DcInsideRuns = 1,
    [ValidateRange(0, 10)]
    [int]$NamuwikiRuns = 1,
    [ValidateRange(0, 10)]
    [int]$RuliwebRuns = 1,
    [ValidateRange(0, 10)]
    [int]$RedditRuns = 0,
    [ValidateRange(0, 10)]
    [int]$DogdripRuns = 0,
    [string[]]$DogdripUrls = @(),
    [ValidateRange(15, 300)]
    [int]$DogdripPostDwellSeconds = 30,
    [ValidateRange(0, 60)]
    [int]$GpuFence = 2,
    [ValidateRange(0, 30)]
    [int]$GpuDirectScrollFence = 8,
    [ValidateRange(250, 5000)]
    [int]$PollMilliseconds = 1000,
    [ValidateSet(16, 33)]
    [int]$IdleFrameMilliseconds = 33,
    [ValidateSet(16, 33, 100)]
    [int]$IdleAnimationFrameMilliseconds = 100,
    [ValidateSet(16, 33)]
    [int]$InteractionPageAnimationFrameMilliseconds = 33,
    [ValidateRange(90, 300)]
    [int]$ControllerReadyTimeoutSeconds = 90,
    [ValidateRange(305, 360)]
    [int]$NavigationTimeoutSeconds = 330,
    [switch]$PreserveDeviceArtifacts,
    [string]$OutputRoot = '',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$script:DeviceUnknownCount = 0
$script:ProtocolMissCount = 0
$script:LastAckText = ''
$script:ControlSequence = 0
$script:CurrentWorkload = $null
$script:CurrentSequence = [uint64]0
$script:CurrentGeneration = [uint64]0
$script:CurrentStage = 'startup'
$script:CurrentRunDir = ''

$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$sessionSuffix = [Guid]::NewGuid().ToString('N').Substring(0, 8)
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $root `
        "device-results\b151-app-only-$TestProfile-$stamp"
}
$resultRoot = [IO.Path]::GetFullPath($OutputRoot)
$remoteControlPrefix = '/dev/shmem/bb10browser44-live-control'
$remoteAckPrefix = '/dev/shmem/bb10browser44-live-ack'
$remoteControl = ''
$remoteAck = ''
$remoteTiming = '/dev/shmem/bb10browser44-timing.log'
$remotePreserveDir =
    "/dev/shmem/bb10browser44-live-preserved-$stamp-$sessionSuffix"
$sharedSettings = '/accounts/1000/shared/misc/BB10Browser44/settings.conf'
$benchmarkProfile = 'clean-e3-no-touch-ab-v7'
$escapedDName = [Regex]::Escape($DName)
$deviceAppPrefix = "/apps/$DName/native/"

foreach ($required in @($plink, $pscp, $KeyPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing required path: $required"
    }
}
if ($DName -notmatch '^com\.example\.BB10Browser44Debug\.') {
    throw 'The live benchmark controller is available only in Debug builds.'
}
New-Item -ItemType Directory -Force -Path $resultRoot | Out-Null

foreach ($dogdripUrl in $DogdripUrls) {
    if ($dogdripUrl -notmatch
            '^https://www[.]dogdrip[.]net/[0-9]+(?:[?][^\s]*)?$' -or
            $dogdripUrl.Length -ge 384) {
        throw "Unsafe Dogdrip article URL: $dogdripUrl"
    }
}

function Write-Utf8Text {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [AllowEmptyString()][string]$Text
    )

    [IO.File]::WriteAllText($Path, $Text,
        [Text.UTF8Encoding]::new($false))
}

function Write-JsonArray {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [AllowEmptyCollection()][object[]]$Items
    )

    $array = [object[]]$Items
    $json = if ($array.Count -eq 0) {
        '[]'
    }
    else {
        ConvertTo-Json -InputObject $array -Depth 12
    }
    Write-Utf8Text -Path $Path -Text $json
}

function ConvertFrom-ConsolidatedSettings {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Lines
    )

    $counts = [Collections.Generic.Dictionary[string,int]]::new(
        [StringComparer]::Ordinal)
    $values = [Collections.Generic.Dictionary[string,string]]::new(
        [StringComparer]::Ordinal)
    foreach ($rawLine in $Lines) {
        $line = $rawLine -replace '^[ \t\r]+', ''
        if ([string]::IsNullOrEmpty($line) -or
                $line[0] -eq '#' -or $line[0] -eq ';') {
            continue
        }
        $separator = $line.IndexOf('=')
        if ($separator -lt 0) { continue }
        $key = $line.Substring(0, $separator) -replace '[ \t\r]+$', ''
        $value = $line.Substring($separator + 1) -replace '^[ \t\r]+', ''
        $value = $value -replace '[ \t\r]+$', ''
        if ([string]::IsNullOrEmpty($key) -or
                [string]::IsNullOrEmpty($value)) {
            continue
        }
        if ($counts.ContainsKey($key)) {
            $counts[$key]++
        }
        else {
            $counts.Add($key, 1)
        }
        # Match the app's last-value-wins parser while retaining the count so
        # the harness can reject every ambiguous duplicate.
        $values[$key] = $value
    }
    [pscustomobject]@{
        Counts = $counts
        Values = $values
    }
}

function Assert-SafeDeviceCommand {
    param([Parameter(Mandatory = $true)][string]$Command)

    $blocked = @(
        ('\b' + 'rm' + 'dir' + '\b'),
        ('\b' + 'sl' + 'ay' + '\b'),
        ('\b' + 'pk' + 'ill' + '\b'),
        ('\bkill\s+-' + '9\b'),
        ('\bSIG' + 'KILL\b')
    )
    foreach ($pattern in $blocked) {
        if ($Command -match $pattern) {
            throw "Unsafe device command rejected by static policy: $pattern"
        }
    }
}

function Invoke-Device {
    param(
        [Parameter(Mandatory = $true)][string]$Command,
        [switch]$AllowFailure
    )

    Assert-SafeDeviceCommand -Command $Command
    $previousPreference = $ErrorActionPreference
    $output = @()
    $exitCode = -1
    $invocationError = ''
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $plink -batch -ssh $target -i $KeyPath $Command 2>&1)
        $exitCode = $LASTEXITCODE
    }
    catch {
        $invocationError = $_.Exception.Message
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($exitCode -ne 0 -and -not $AllowFailure) {
        throw "Device command failed rc=$exitCode output=$($output -join ' ')"
    }
    if (-not [string]::IsNullOrEmpty($invocationError) -and -not $AllowFailure) {
        throw "Device command invocation failed: $invocationError"
    }
    [pscustomobject]@{
        ExitCode = $exitCode
        Lines = @($output | ForEach-Object { "$_" })
        Text = ($output -join "`n")
        InvocationError = $invocationError
    }
}

function Copy-ToDevice {
    param(
        [Parameter(Mandatory = $true)][string]$LocalPath,
        [Parameter(Mandatory = $true)][string]$RemotePath
    )

    $previousPreference = $ErrorActionPreference
    $output = @()
    $exitCode = -1
    $invocationError = ''
    try {
        $ErrorActionPreference = 'Continue'
        $output = @(& $pscp -batch -scp -i $KeyPath $LocalPath `
            "${target}:$RemotePath" 2>&1)
        $exitCode = $LASTEXITCODE
    }
    catch {
        $invocationError = $_.Exception.Message
    }
    finally {
        $ErrorActionPreference = $previousPreference
    }
    if ($exitCode -ne 0 -or -not [string]::IsNullOrEmpty($invocationError)) {
        throw "Device copy failed rc=$exitCode error=$invocationError output=$($output -join ' ')"
    }
    [pscustomobject]@{
        ExitCode = $exitCode
        Lines = [string[]]@($output | ForEach-Object { "$_" })
        Text = ($output -join "`n")
    }
}

function Get-DeviceSnapshot {
    $processBegin = '__BB10_LIVE_PROCESS_BEGIN__'
    $processEnd = '__BB10_LIVE_PROCESS_END__'
    $backlightBegin = '__BB10_LIVE_BACKLIGHT_BEGIN__'
    $backlightEnd = '__BB10_LIVE_BACKLIGHT_END__'
    $snapshotEnd = '__BB10_LIVE_SNAPSHOT_END__'
    $command = "echo $processBegin; pidin ar 2>/dev/null; " +
        'echo PROCESS_RC:$?; ' + "echo $processEnd; " +
        "echo $backlightBegin; " +
        'cat /pps/services/backlight/display0/state 2>/dev/null; ' +
        'echo BACKLIGHT_RC:$?; ' + "echo $backlightEnd; echo $snapshotEnd"
    $raw = Invoke-Device -Command $command -AllowFailure
    if ($raw.ExitCode -ne 0 -or
            -not [string]::IsNullOrEmpty($raw.InvocationError)) {
        $script:DeviceUnknownCount++
        return [pscustomobject]@{
            State = 'UNKNOWN'
            StartupReady = $false
            NavigationReady = $false
            UiPid = $null
            UiPids = @()
            WebPids = @()
            ActiveWebProcessCount = 0
            CachedStoppedWebPids = @()
            NetworkPids = @()
            SiblingDebugPids = @()
            TargetActivePids = @()
            TargetStoppedPids = @()
            CompetingBrowserPids = @()
            CompetingActivePids = @()
            CompetingStoppedPids = @()
            Brightness = $null
            Raw = $raw.Text
        }
    }

    $uiPids = [Collections.Generic.List[int64]]::new()
    $webPids = [Collections.Generic.List[int64]]::new()
    $networkPids = [Collections.Generic.List[int64]]::new()
    $siblingDebugPids = [Collections.Generic.List[int64]]::new()
    $competingBrowserPids = [Collections.Generic.List[int64]]::new()
    $lines = [string[]]@($raw.Lines)
    $processBeginIndex = [Array]::IndexOf($lines, $processBegin)
    $processEndIndex = [Array]::IndexOf($lines, $processEnd)
    $backlightBeginIndex = [Array]::IndexOf($lines, $backlightBegin)
    $backlightEndIndex = [Array]::IndexOf($lines, $backlightEnd)
    $snapshotEndCount = @($lines | Where-Object { $_ -ceq $snapshotEnd }).Count
    $processRc = @($lines | Where-Object { $_ -match '^PROCESS_RC:(\d+)$' })
    $backlightRc = @($lines | Where-Object { $_ -match '^BACKLIGHT_RC:(\d+)$' })
    $structureOk = $processBeginIndex -ge 0 -and
        $processEndIndex -gt $processBeginIndex -and
        $backlightBeginIndex -gt $processEndIndex -and
        $backlightEndIndex -gt $backlightBeginIndex -and
        $snapshotEndCount -eq 1 -and $processRc.Count -eq 1 -and
        $backlightRc.Count -eq 1 -and
        $processRc[0] -ceq 'PROCESS_RC:0' -and
        $backlightRc[0] -ceq 'BACKLIGHT_RC:0'
    if (-not $structureOk) {
        $script:DeviceUnknownCount++
        return [pscustomobject]@{
            State = 'UNKNOWN'; StartupReady = $false
            NavigationReady = $false
            UiPid = $null; UiPids = @(); WebPids = @()
            ActiveWebProcessCount = 0; CachedStoppedWebPids = @()
            NetworkPids = @(); SiblingDebugPids = @()
            TargetActivePids = @(); TargetStoppedPids = @()
            CompetingBrowserPids = @(); CompetingActivePids = @()
            CompetingStoppedPids = @(); Brightness = $null
            Raw = $raw.Text
        }
    }
    for ($lineIndex = $processBeginIndex + 1;
            $lineIndex -lt $processEndIndex; $lineIndex++) {
        $line = $lines[$lineIndex]
        if ($line -notmatch '^\s*(\d+)\s+(\S+)') { continue }
        $processId = [int64]$Matches[1]
        $image = $Matches[2]
        if ($image -ceq $DName) {
            $uiPids.Add($processId)
        }
        elseif ($image -ceq "$deviceAppPrefix`libexec/wpe-webkit-2.0/WPEWebProcess.bin") {
            $webPids.Add($processId)
        }
        elseif ($image -ceq "$deviceAppPrefix`libexec/wpe-webkit-2.0/WPENetworkProcess.bin") {
            $networkPids.Add($processId)
        }
        elseif ($image -match '^com\.example\.BB10Browser44Debug\.' -and
                $image -cne $DName) {
            $siblingDebugPids.Add($processId)
            $competingBrowserPids.Add($processId)
        }
        elseif ($image -match
                '^com\.example\.BB10Browser44(?:Debug)?\.' -and
                $image -cne $DName) {
            $competingBrowserPids.Add($processId)
        }
        elseif ($image -match
                '^/apps/(com\.example\.BB10Browser44(?:Debug)?\.[^/]+)/native/' -and
                $Matches[1] -cne $DName) {
            $competingBrowserPids.Add($processId)
        }
    }
    $brightness = $null
    for ($lineIndex = $backlightBeginIndex + 1;
            $lineIndex -lt $backlightEndIndex; $lineIndex++) {
        $line = $lines[$lineIndex]
        if ($line -match '^CurrentBrightness:n:([0-9]+(?:\.[0-9]+)?)$') {
            $brightness = [double]::Parse($Matches[1],
                [Globalization.CultureInfo]::InvariantCulture)
            break
        }
    }
    $targetUnique = [int64[]]@((
            $uiPids.ToArray() + $webPids.ToArray() +
            $networkPids.ToArray()) | Sort-Object -Unique)
    $competingUnique = [int64[]]@($competingBrowserPids.ToArray() |
        Sort-Object -Unique)
    $threadProbeUnique = [int64[]]@((
            $targetUnique + $competingUnique) | Sort-Object -Unique)
    $targetActive = [Collections.Generic.List[int64]]::new()
    $targetStopped = [Collections.Generic.List[int64]]::new()
    $competingActive = [Collections.Generic.List[int64]]::new()
    $competingStopped = [Collections.Generic.List[int64]]::new()
    $threadObservationValid = $true
    if ($threadProbeUnique.Count -gt 0) {
        $threadCommands = @($threadProbeUnique | ForEach-Object {
            "pidin -p $_ threads 2>/dev/null"
        })
        $threadRaw = Invoke-Device -Command ($threadCommands -join '; ') `
            -AllowFailure
        if ($threadRaw.ExitCode -ne 0) {
            $threadObservationValid = $false
        }
        else {
            foreach ($observedPid in $threadProbeUnique) {
                $mainThreadLines = [string[]]@($threadRaw.Lines |
                    Where-Object {
                        $_ -match "^\s*$observedPid\s+1\s+"
                    })
                if ($mainThreadLines.Count -ne 1) {
                    $threadObservationValid = $false
                    continue
                }
                $threadParts = [string[]]@(
                    $mainThreadLines[0].Trim() -split '\s+')
                if ($threadParts.Count -lt 5) {
                    $threadObservationValid = $false
                }
                elseif ($threadParts[4] -ceq 'STOPPED') {
                    if ($targetUnique -contains $observedPid) {
                        $targetStopped.Add($observedPid)
                    }
                    if ($competingUnique -contains $observedPid) {
                        $competingStopped.Add($observedPid)
                    }
                }
                else {
                    if ($targetUnique -contains $observedPid) {
                        $targetActive.Add($observedPid)
                    }
                    if ($competingUnique -contains $observedPid) {
                        $competingActive.Add($observedPid)
                    }
                }
            }
        }
    }
    if (-not $threadObservationValid) {
        $script:DeviceUnknownCount++
    }
    $cachedStoppedWebPids = [int64[]]@(
        $targetStopped.ToArray() | Where-Object {
            $_ -in $webPids.ToArray()
        })
    $nonWebStoppedTargetPids = [int64[]]@(
        $targetStopped.ToArray() | Where-Object {
            $_ -notin $webPids.ToArray()
        })
    $activeWebProcessCount =
        $webPids.Count - $cachedStoppedWebPids.Count
    $targetCompositionValid =
        $nonWebStoppedTargetPids.Count -eq 0 -and
        $targetStopped.Count -eq $cachedStoppedWebPids.Count -and
        $targetActive.Count -eq (2 + $activeWebProcessCount)
    # With the WebProcess cache enabled, cross-origin navigation can retain up
    # to three cached WebProcesses beside the active process. WPE/GLib
    # intentionally SIGSTOPs cached processes after 30 seconds and SIGCONTs
    # them when reused, so a stopped WebProcess is healthy cache state when
    # UI, Network and at least one WebProcess remain active.
    $healthy = $uiPids.Count -eq 1 -and
        $webPids.Count -in @(1, 2, 3, 4) -and
        $activeWebProcessCount -ge 1 -and
        $networkPids.Count -eq 1 -and $threadObservationValid -and
        $targetCompositionValid -and
        $competingActive.Count -eq 0 -and
        $null -ne $brightness -and
        $brightness -gt 0
    $startupReady = $uiPids.Count -eq 1 -and
        $webPids.Count -in @(0, 1, 2, 3, 4) -and
        $activeWebProcessCount -ge 0 -and
        $networkPids.Count -eq 1 -and $threadObservationValid -and
        $targetCompositionValid -and
        $competingActive.Count -eq 0 -and
        $null -ne $brightness -and
        $brightness -gt 0
    # Cross-origin process swaps can briefly expose the bounded steady pool
    # plus one incoming WebProcess. Dwell permits that fifth process only for
    # a short settle window; the final gate remains capped at four.
    $navigationReady = $uiPids.Count -eq 1 -and
        $webPids.Count -in @(0, 1, 2, 3, 4, 5) -and
        $activeWebProcessCount -ge 0 -and
        $networkPids.Count -eq 1 -and $threadObservationValid -and
        $targetCompositionValid -and
        $competingActive.Count -eq 0 -and
        $null -ne $brightness -and
        $brightness -gt 0
    [pscustomobject]@{
        State = $(if (-not $threadObservationValid) {
            'UNKNOWN'
        } elseif ($healthy) { 'HEALTHY' } else { 'DEGRADED' })
        StartupReady = $startupReady
        NavigationReady = $navigationReady
        UiPid = $(if ($uiPids.Count -eq 1) { $uiPids[0] } else { $null })
        UiPids = [int64[]]$uiPids.ToArray()
        WebPids = [int64[]]$webPids.ToArray()
        ActiveWebProcessCount = $activeWebProcessCount
        CachedStoppedWebPids = $cachedStoppedWebPids
        NetworkPids = [int64[]]$networkPids.ToArray()
        SiblingDebugPids = [int64[]]$siblingDebugPids.ToArray()
        TargetActivePids = [int64[]]$targetActive.ToArray()
        TargetStoppedPids = [int64[]]$targetStopped.ToArray()
        CompetingBrowserPids = $competingUnique
        CompetingActivePids = [int64[]]$competingActive.ToArray()
        CompetingStoppedPids = [int64[]]$competingStopped.ToArray()
        Brightness = $brightness
        Raw = $raw.Text
    }
}

function Convert-QnxMemorySizeToKiB {
    param([Parameter(Mandatory = $true)][string]$Text)

    $normalized = $Text.Trim()
    if ($normalized -notmatch
            '^(?<value>[0-9]+(?:[.][0-9]+)?)(?<unit>[KMG]?)$') {
        return $null
    }
    $value = 0.0
    if (-not [double]::TryParse(
            $Matches['value'],
            [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$value)) {
        return $null
    }
    $kib = switch ($Matches['unit']) {
        'G' { $value * 1024.0 * 1024.0 }
        'M' { $value * 1024.0 }
        'K' { $value }
        default { $value / 1024.0 }
    }
    [int64][Math]::Ceiling($kib)
}

function Get-DeviceMemorySnapshot {
    param([Parameter(Mandatory = $true)][object]$Snapshot)

    $failureReasons = [Collections.Generic.List[string]]::new()
    if ($Snapshot.State -cne 'HEALTHY' -or $null -eq $Snapshot.UiPid) {
        $failureReasons.Add('health-snapshot-invalid')
    }
    if ($Snapshot.NetworkPids.Count -ne 1) {
        $failureReasons.Add('network-process-count-invalid')
    }
    $activeWebPids = [int64[]]@($Snapshot.WebPids | Where-Object {
            $_ -notin $Snapshot.CachedStoppedWebPids
        })
    if ($activeWebPids.Count -lt 1) {
        $failureReasons.Add('active-web-process-missing')
    }
    if ($failureReasons.Count -gt 0) {
        return [pscustomobject]@{
            Complete = $false
            FailureReason = ($failureReasons -join ';')
            SystemMemTotalKiB = $null
            SystemMemFreeKiB = $null
            UiDataKiB = $null
            WebActiveDataKiB = $null
            WebCachedDataKiB = $null
            WebTotalDataKiB = $null
            NetworkDataKiB = $null
            BrowserTotalDataKiB = $null
            Raw = ''
        }
    }

    $pidRoles = [ordered]@{}
    $pidRoles["$($Snapshot.UiPid)"] = 'ui'
    foreach ($processId in $activeWebPids) {
        $pidRoles["$processId"] = 'web-active'
    }
    foreach ($processId in [int64[]]$Snapshot.CachedStoppedWebPids) {
        $pidRoles["$processId"] = 'web-cached'
    }
    $pidRoles["$($Snapshot.NetworkPids[0])"] = 'network'

    $begin = '__BB10_LIVE_MEMORY_BEGIN__'
    $end = '__BB10_LIVE_MEMORY_END__'
    $commands = [Collections.Generic.List[string]]::new()
    $commands.Add("echo $begin")
    $commands.Add(
        "grep -E '^(MemTotal|MemFree):' /proc/meminfo 2>/dev/null")
    foreach ($pidText in $pidRoles.Keys) {
        $commands.Add(
            "echo MEMORY_PID:${pidText}:$($pidRoles[$pidText])")
        $commands.Add(
            "pidin -p $pidText -F %a,%c,%d,%m,%n 2>/dev/null | sed -n '2p'")
    }
    $commands.Add("echo $end")
    $raw = Invoke-Device -Command ($commands -join '; ') -AllowFailure

    $lines = [string[]]@($raw.Lines)
    if ($raw.ExitCode -ne 0 -or
            -not [string]::IsNullOrEmpty($raw.InvocationError)) {
        $failureReasons.Add('memory-command-failed')
    }
    if (@($lines | Where-Object { $_ -ceq $begin }).Count -ne 1 -or
            @($lines | Where-Object { $_ -ceq $end }).Count -ne 1) {
        $failureReasons.Add('memory-boundary-invalid')
    }

    $systemTotalKiB = $null
    $systemFreeKiB = $null
    $dataByPid = @{}
    foreach ($line in $lines) {
        if ($line -match '^MemTotal:\s+(?<value>[0-9]+)\s+kB$') {
            $systemTotalKiB = [int64]$Matches['value']
            continue
        }
        if ($line -match '^MemFree:\s+(?<value>[0-9]+)\s+kB$') {
            $systemFreeKiB = [int64]$Matches['value']
            continue
        }
        if ($line -notmatch
                '^\s*(?<pid>[0-9]+),\s*[^,]+,\s*(?<data>[^,]+),') {
            continue
        }
        $pidText = $Matches['pid']
        if (-not $pidRoles.Contains($pidText) -or
                $dataByPid.ContainsKey($pidText)) {
            continue
        }
        $dataKiB = Convert-QnxMemorySizeToKiB -Text $Matches['data']
        if ($null -ne $dataKiB) {
            $dataByPid[$pidText] = [int64]$dataKiB
        }
    }
    if ($null -eq $systemTotalKiB -or $null -eq $systemFreeKiB) {
        $failureReasons.Add('system-memory-missing')
    }
    foreach ($pidText in $pidRoles.Keys) {
        if (-not $dataByPid.ContainsKey($pidText)) {
            $failureReasons.Add("process-data-missing-$pidText")
        }
    }

    $sumRole = {
        param([string]$Role)
        $values = @($pidRoles.Keys | Where-Object {
                $pidRoles[$_] -ceq $Role -and $dataByPid.ContainsKey($_)
            } | ForEach-Object { [int64]$dataByPid[$_] })
        if ($values.Count -eq 0) { return [int64]0 }
        [int64](($values | Measure-Object -Sum).Sum)
    }
    $uiDataKiB = & $sumRole 'ui'
    $webActiveDataKiB = & $sumRole 'web-active'
    $webCachedDataKiB = & $sumRole 'web-cached'
    $networkDataKiB = & $sumRole 'network'
    $webTotalDataKiB = $webActiveDataKiB + $webCachedDataKiB
    $browserTotalDataKiB =
        $uiDataKiB + $webTotalDataKiB + $networkDataKiB
    $complete = $failureReasons.Count -eq 0

    [pscustomobject]@{
        Complete = $complete
        FailureReason = ($failureReasons -join ';')
        SystemMemTotalKiB = $(if ($complete) {
            $systemTotalKiB
        } else { $null })
        SystemMemFreeKiB = $(if ($complete) {
            $systemFreeKiB
        } else { $null })
        UiDataKiB = $(if ($complete) { $uiDataKiB } else { $null })
        WebActiveDataKiB = $(if ($complete) {
            $webActiveDataKiB
        } else { $null })
        WebCachedDataKiB = $(if ($complete) {
            $webCachedDataKiB
        } else { $null })
        WebTotalDataKiB = $(if ($complete) {
            $webTotalDataKiB
        } else { $null })
        NetworkDataKiB = $(if ($complete) {
            $networkDataKiB
        } else { $null })
        BrowserTotalDataKiB = $(if ($complete) {
            $browserTotalDataKiB
        } else { $null })
        Raw = $raw.Text
    }
}

function Wait-StartupReadySnapshot {
    param([ValidateRange(1, 300)][int]$TimeoutSeconds)

    $watch = [Diagnostics.Stopwatch]::StartNew()
    $lastSnapshot = $null
    do {
        $lastSnapshot = Get-DeviceSnapshot
        if ($lastSnapshot.StartupReady) {
            $watch.Stop()
            return $lastSnapshot
        }
        Start-Sleep -Milliseconds 500
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    $details = if ($null -eq $lastSnapshot) {
        'snapshot=missing'
    }
    else {
        "state=$($lastSnapshot.State) ui=$($lastSnapshot.UiPids.Count) " +
        "web=$($lastSnapshot.WebPids.Count) " +
        "network=$($lastSnapshot.NetworkPids.Count) " +
        "brightness=$($lastSnapshot.Brightness)"
    }
    throw "Debug browser did not become startup-ready in $TimeoutSeconds seconds: $details"
}

function ConvertFrom-KeyValueRecord {
    param([Parameter(Mandatory = $true)][string]$Text)

    $lines = @($Text -split "`r?`n" | Where-Object { $_ -ne '' })
    $requiredKeys = @('seq', 'state', 'reason', 'generation', 'nav_ms',
        'requested_origin', 'observed_origin', 'start_observed', 'profile',
        'pid', 'complete')
    if ($lines.Count -ne ($requiredKeys.Count + 1) -or
            $lines[0] -cne 'BB10LIVE1' -or
            $lines[$lines.Count - 1] -cne 'complete=1') {
        return $null
    }
    $values = [ordered]@{}
    foreach ($line in $lines[1..($lines.Count - 1)]) {
        $separator = $line.IndexOf('=')
        if ($separator -le 0) { return $null }
        $key = $line.Substring(0, $separator)
        $value = $line.Substring($separator + 1)
        if ($requiredKeys -cnotcontains $key -or $values.Contains($key)) {
            return $null
        }
        $values[$key] = $value
    }
    foreach ($required in $requiredKeys) {
        if (-not $values.Contains($required)) { return $null }
    }
    if ($values['complete'] -cne '1' -or
            $values['state'] -cnotin @('ready', 'accepted', 'started',
                'redirecting', 'committed', 'finished', 'failed') -or
            $values['reason'] -notmatch '^[A-Za-z0-9._-]{1,96}$' -or
            $values['seq'] -notmatch '^\d{1,10}$' -or
            $values['generation'] -notmatch '^\d{1,10}$' -or
            $values['nav_ms'] -notmatch '^-?\d{1,18}$' -or
            $values['pid'] -notmatch '^\d{1,18}$' -or
            $values['start_observed'] -notmatch '^[01]$' -or
            $values['profile'] -notmatch '^[A-Za-z0-9._-]{1,96}$' -or
            $values['requested_origin'].Length -ge 384 -or
            $values['observed_origin'].Length -ge 384 -or
            $values['requested_origin'] -match '\s' -or
            $values['observed_origin'] -match '\s') {
        return $null
    }
    try {
        $sequence = [uint64]$values['seq']
        $generation = [uint64]$values['generation']
        $navigationMs = [int64]$values['nav_ms']
        $processId = [int64]$values['pid']
    }
    catch {
        return $null
    }
    if ($sequence -gt [uint32]::MaxValue -or
            $generation -gt [uint32]::MaxValue -or $processId -le 0) {
        return $null
    }
    [pscustomobject]@{
        Sequence = $sequence
        State = $values['state']
        Reason = $values['reason']
        Generation = $generation
        NavigationMs = $navigationMs
        RequestedOrigin = $values['requested_origin']
        ObservedOrigin = $values['observed_origin']
        StartObserved = $values['start_observed'] -ceq '1'
        Profile = $values['profile']
        Pid = $processId
        Raw = $Text
    }
}

function Get-LiveAck {
    if ([string]::IsNullOrEmpty($remoteAck)) {
        throw 'PID-scoped live ACK path is not initialized.'
    }
    $raw = Invoke-Device -Command "cat $remoteAck 2>/dev/null" -AllowFailure
    if ($raw.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($raw.Text)) {
        $script:ProtocolMissCount++
        return $null
    }
    $parsed = ConvertFrom-KeyValueRecord -Text $raw.Text
    if ($null -eq $parsed) {
        $script:ProtocolMissCount++
        return $null
    }
    $script:LastAckText = $raw.Text
    $parsed
}

function Wait-LiveControllerReady {
    param([Parameter(Mandatory = $true)][int64]$ExpectedPid)

    $deadline = [DateTimeOffset]::UtcNow.AddSeconds(
        $ControllerReadyTimeoutSeconds)
    while ([DateTimeOffset]::UtcNow -lt $deadline) {
        $ack = Get-LiveAck
        if ($null -ne $ack -and $ack.Pid -eq $ExpectedPid -and
                $ack.State -ceq 'ready' -and
                $ack.Profile -ceq $benchmarkProfile -and
                -not $ack.StartObserved) {
            $script:ControlSequence = [uint64]$ack.Sequence
            return $ack
        }
        Start-Sleep -Milliseconds $PollMilliseconds
    }
    throw "Live controller did not publish ready for UI pid=$ExpectedPid"
}

function Publish-LiveCommand {
    param(
        [Parameter(Mandatory = $true)][uint64]$Sequence,
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][int64]$UiPid
    )

    if ($Url -notmatch '^https://[^\s]+$' -or $Url.Length -ge 384) {
        throw "Unsafe benchmark URL: $Url"
    }
    if ([string]::IsNullOrEmpty($remoteControl) -or $UiPid -le 0 -or
            $remoteControl -cne "$remoteControlPrefix-$UiPid") {
        throw 'PID-scoped live control path is not initialized.'
    }
    $localControl = Join-Path $resultRoot "control-$Sequence.txt"
    $record = "BB10LIVE1`nseq=$Sequence`npid=$UiPid`naction=navigate`n" +
        "url=$Url`ncomplete=1`n"
    Write-Utf8Text -Path $localControl -Text $record
    # A QNX /dev/shmem object created by cp does not preserve the path/open
    # identity contract used by the in-app reader. Move the exact prior
    # PID-scoped object into a unique evidence directory when preservation is
    # requested; the legacy mode removes it. PSCP then creates the final object
    # directly. A partial upload cannot pass the complete=1 parser and is
    # replaced by the next attempt.
    $clear = if ($PreserveDeviceArtifacts) {
        $preservedControl =
            "$remotePreserveDir/control-seq-$Sequence-before.txt"
        $preservedAck =
            "$remotePreserveDir/ack-seq-$Sequence-before.txt"
        Invoke-Device -Command (
            "set -e; mkdir -p $remotePreserveDir; " +
            "if [ -e $remoteControl ]; then " +
            "test -f $remoteControl; test ! -L $remoteControl; " +
            "test ! -e $preservedControl; " +
            "mv $remoteControl $preservedControl; fi; " +
            "if [ -f $remoteAck ]; then " +
            "test ! -L $remoteAck; test ! -e $preservedAck; " +
            "cp -p $remoteAck $preservedAck; fi; " +
            "test ! -e $remoteControl; echo CONTROL_PRESERVED"
        ) -AllowFailure
    } else {
        Invoke-Device `
            -Command ("rm -f $remoteControl && " +
                "test ! -e $remoteControl && echo CONTROL_CLEARED") `
            -AllowFailure
    }
    if ($clear.ExitCode -ne 0) {
        throw "Could not prepare prior live command seq=$Sequence"
    }
    $copy = Copy-ToDevice -LocalPath $localControl -RemotePath $remoteControl
    # PSCP can return before the QNX /dev/shmem pathname becomes visible to a
    # second SSH session. Poll the exact final object briefly, then rely on
    # Wait-LiveNavigation's sequence/PID/origin ACK contract for acceptance.
    $publishAttempts = [Collections.Generic.List[object]]::new()
    $publish = $null
    $publishDeadline = [DateTimeOffset]::UtcNow.AddSeconds(10)
    do {
        $publish = Invoke-Device `
            -Command ("test -f $remoteControl && " +
                "chmod 600 $remoteControl && " +
                "test -f $remoteControl && ls -ln $remoteControl") `
            -AllowFailure
        $publishAttempts.Add([pscustomobject]@{
            attempt = $publishAttempts.Count + 1
            exit_code = $publish.ExitCode
            output = $publish.Text
        })
        if ($publish.ExitCode -eq 0) { break }
        Start-Sleep -Milliseconds 250
    } while ([DateTimeOffset]::UtcNow -lt $publishDeadline)
    if ($null -eq $publish -or $publish.ExitCode -ne 0) {
        throw "Could not publish live command seq=$Sequence"
    }
    $publishEvidence = @($publishAttempts.ToArray() | ForEach-Object {
            "attempt=$($_.attempt) rc=$($_.exit_code) output=$($_.output)"
        }) -join "`n"
    [pscustomobject]@{
        LocalRecord = $localControl
        RemoteControl = $remoteControl
        ClearOutput = $clear.Text
        CopyOutput = $copy.Text
        PublishAttempts = $publishAttempts.Count
        PublishOutput = $publishEvidence
    }
}

function Wait-LiveNavigation {
    param(
        [Parameter(Mandatory = $true)][uint64]$Sequence,
        [Parameter(Mandatory = $true)][int64]$ExpectedPid,
        [Parameter(Mandatory = $true)][string]$ExpectedOrigin,
        [Parameter(Mandatory = $true)][int]$TimeoutSeconds,
        [Parameter(Mandatory = $true)][string]$StatePath
    )

    $deadline = [DateTimeOffset]::UtcNow.AddSeconds($TimeoutSeconds)
    $states = [Collections.Generic.List[object]]::new()
    $lastStateKey = ''
    $lastHealthCheck = [DateTimeOffset]::MinValue
    $webSettleDeadline = [DateTimeOffset]::MinValue
    $consecutiveUnknown = 0
    while ([DateTimeOffset]::UtcNow -lt $deadline) {
        try {
            $ack = Get-LiveAck
        }
        catch {
            $ack = $null
        }
        if ($null -ne $ack -and $ack.Pid -eq $ExpectedPid -and
                $ack.Sequence -eq $Sequence) {
            if ($ack.Profile -cne $benchmarkProfile -or
                    $ack.RequestedOrigin -cne $ExpectedOrigin) {
                Write-JsonArray -Path $StatePath -Items $states.ToArray()
                throw "ACK contract mismatch for seq=$Sequence"
            }
            $stateKey = "$($ack.State)|$($ack.Generation)|$($ack.ObservedOrigin)"
            if ($stateKey -cne $lastStateKey) {
                $states.Add([pscustomobject]@{
                    observed_utc = [DateTimeOffset]::UtcNow.ToString('o')
                    state = $ack.State
                    reason = $ack.Reason
                    generation = $ack.Generation
                    nav_ms = $ack.NavigationMs
                    requested_origin = $ack.RequestedOrigin
                    observed_origin = $ack.ObservedOrigin
                    start_observed = $ack.StartObserved
                    profile = $ack.Profile
                })
                $lastStateKey = $stateKey
                Write-JsonArray -Path $StatePath -Items $states.ToArray()
            }
            if ($ack.State -in @('finished', 'failed')) {
                if ($ack.Generation -le 0 -or -not $ack.StartObserved -or
                        $ack.ObservedOrigin -cne $ExpectedOrigin) {
                    throw "Unbound terminal ACK for seq=$Sequence state=$($ack.State) generation=$($ack.Generation)"
                }
                return [pscustomobject]@{
                    Terminal = $ack
                    States = [object[]]$states.ToArray()
                    TimedOut = $false
                }
            }
        }
        if (([DateTimeOffset]::UtcNow - $lastHealthCheck).TotalSeconds -ge 10) {
            $snapshot = Get-DeviceSnapshot
            $lastHealthCheck = [DateTimeOffset]::UtcNow
            $transientTotalFive = (
                $snapshot.NavigationReady -and
                $snapshot.UiPid -eq $ExpectedPid -and
                $snapshot.WebPids.Count -eq 5)
            if ($snapshot.State -ceq 'UNKNOWN') {
                $consecutiveUnknown++
                if ($consecutiveUnknown -ge 3) {
                    Write-JsonArray -Path $StatePath -Items $states.ToArray()
                    throw "Device health remained UNKNOWN during seq=$Sequence"
                }
            }
            elseif ($snapshot.UiPid -ne $ExpectedPid) {
                Write-JsonArray -Path $StatePath -Items $states.ToArray()
                throw "Browser health changed during seq=$Sequence state=$($snapshot.State)"
            }
            elseif ($transientTotalFive) {
                if ($webSettleDeadline -eq [DateTimeOffset]::MinValue) {
                    $webSettleDeadline =
                        [DateTimeOffset]::UtcNow.AddSeconds(30)
                }
                elseif ([DateTimeOffset]::UtcNow -ge $webSettleDeadline) {
                    Write-JsonArray -Path $StatePath `
                        -Items $states.ToArray()
                    throw "WebProcess did not settle during seq=$Sequence"
                }
                $consecutiveUnknown = 0
            }
            elseif ($snapshot.State -eq 'DEGRADED' -and
                    -not $snapshot.NavigationReady) {
                Write-JsonArray -Path $StatePath -Items $states.ToArray()
                throw "Browser health changed during seq=$Sequence state=$($snapshot.State)"
            }
            else {
                $consecutiveUnknown = 0
                $webSettleDeadline = [DateTimeOffset]::MinValue
            }
        }
        Start-Sleep -Milliseconds $PollMilliseconds
    }
    Write-JsonArray -Path $StatePath -Items $states.ToArray()
    throw "Live navigation timed out after $TimeoutSeconds seconds for seq=$Sequence"
}

function Test-JsonNumericValue {
    param([AllowNull()][object]$Value)

    return $Value -is [byte] -or $Value -is [sbyte] -or
        $Value -is [int16] -or $Value -is [uint16] -or
        $Value -is [int32] -or $Value -is [uint32] -or
        $Value -is [int64] -or $Value -is [uint64] -or
        $Value -is [single] -or $Value -is [double] -or
        $Value -is [decimal]
}

function Get-TimingEvidence {
    param(
        [Parameter(Mandatory = $true)][uint64]$Generation,
        [Parameter(Mandatory = $true)][string]$ExpectedOrigin,
        [ValidateRange(30, 180)]
        [int]$TimeoutSeconds = 30
    )

    $deadline = [DateTimeOffset]::UtcNow.AddSeconds($TimeoutSeconds)
    $lastText = ''
    $eventPrefix = '^t_ms=\d+ process_ms=\d+ '
    $pagePattern = $eventPrefix + 'event=PAGE_TIMING generation=' +
        $Generation + ' current_generation=' + $Generation +
        ' data=(\{.+\})$'
    $pageFailurePattern = $eventPrefix +
        'event=PAGE_TIMING_FAILED generation=' + $Generation + '(?: .*)?$'
    $scrollPattern = $eventPrefix + 'event=LIVE_SCROLL_PROBE generation=' +
        $Generation + ' data=(\{.+\})$'
    $scrollFailurePattern = $eventPrefix +
        'event=LIVE_SCROLL_PROBE_FAILED generation=' + $Generation +
        '(?: .*)?$'
    do {
        $timing = Invoke-Device -Command "cat $remoteTiming 2>/dev/null" -AllowFailure
        if ($timing.ExitCode -eq 0) {
            $lastText = $timing.Text
            $hasPage = @($timing.Lines | Where-Object {
                $_ -match $pagePattern
            }).Count -gt 0
            $hasPageFailure = @($timing.Lines | Where-Object {
                $_ -match $pageFailurePattern
            }).Count -gt 0
            $hasScroll = @($timing.Lines | Where-Object {
                $_ -match $scrollPattern
            }).Count -gt 0
            $hasScrollFailure = @($timing.Lines | Where-Object {
                $_ -match $scrollFailurePattern
            }).Count -gt 0
            if (($hasPage -or $hasPageFailure) -and
                    ($hasScroll -or $hasScrollFailure)) {
                break
            }
        }
        else {
            $script:ProtocolMissCount++
        }
        Start-Sleep -Milliseconds $PollMilliseconds
    } while ([DateTimeOffset]::UtcNow -lt $deadline)

    $commitRows = [Collections.Generic.List[object]]::new()
    $loadRows = [Collections.Generic.List[object]]::new()
    $pageRows = [Collections.Generic.List[object]]::new()
    $pageFailures = [Collections.Generic.List[string]]::new()
    $scrollRows = [Collections.Generic.List[object]]::new()
    $scrollFailures = [Collections.Generic.List[string]]::new()
    $commitPattern = $eventPrefix + 'event=NAV_COMMIT generation=' +
        $Generation + ' nav_ms=(\d+) uri=(\S+) free_mb=-?\d+$'
    $loadPattern = $eventPrefix + 'event=NAV_LOAD_FINISHED generation=' +
        $Generation + ' nav_ms=(\d+) uri=(\S+) free_mb=-?\d+$'
    foreach ($line in ($lastText -split "`r?`n")) {
        if ($line -match $commitPattern) {
            $commitRows.Add([pscustomobject]@{
                Milliseconds = [int64]$Matches[1]
                Origin = $Matches[2]
            })
        }
        elseif ($line -match $loadPattern) {
            $loadRows.Add([pscustomobject]@{
                Milliseconds = [int64]$Matches[1]
                Origin = $Matches[2]
            })
        }
        elseif ($line -match $pagePattern) {
            try {
                $pageRows.Add(($Matches[1] | ConvertFrom-Json))
            }
            catch {
                $pageFailures.Add('page-json-invalid')
            }
        }
        elseif ($line -match $pageFailurePattern) {
            $pageFailures.Add($line)
        }
        elseif ($line -match $scrollPattern) {
            try {
                $candidate = $Matches[1] | ConvertFrom-Json
                if ($candidate.origin -ceq $ExpectedOrigin) {
                    $scrollRows.Add($candidate)
                }
            }
            catch {
                $scrollFailures.Add('scroll-json-invalid')
            }
        }
        elseif ($line -match $scrollFailurePattern) {
            $scrollFailures.Add($line)
        }
    }

    $failureReasons = @()
    if ($commitRows.Count -ne 1) {
        $failureReasons += "commit-count-$($commitRows.Count)"
    }
    elseif ($commitRows[0].Origin -cne $ExpectedOrigin) {
        $failureReasons += 'commit-origin-mismatch'
    }
    if ($loadRows.Count -ne 1) {
        $failureReasons += "load-finished-count-$($loadRows.Count)"
    }
    elseif ($loadRows[0].Origin -cne $ExpectedOrigin) {
        $failureReasons += 'load-finished-origin-mismatch'
    }
    if ($pageFailures.Count -gt 0) {
        $failureReasons += 'page-timing-failed'
    }
    if ($pageRows.Count -ne 1) {
        $failureReasons += "page-timing-count-$($pageRows.Count)"
    }
    if ($scrollFailures.Count -gt 0) {
        $failureReasons += 'scroll-probe-failed'
    }
    if ($scrollRows.Count -ne 1) {
        $failureReasons += "scroll-probe-count-$($scrollRows.Count)"
    }

    $page = if ($pageRows.Count -eq 1) { $pageRows[0] } else { $null }
    if ($null -ne $page) {
        $numericFieldsValid = $true
        $fieldRanges = [ordered]@{
            'firstPaintMs' = @(0.0, 600000.0)
            'firstContentfulPaintMs' = @(0.0, 600000.0)
            'domContentMs' = @(0.0, 600000.0)
            'loadEventMs' = @(0.0, 600000.0)
            'resourceCount' = @(0.0, 100000.0)
            'transferKB' = @(0.0, 10485760.0)
        }
        foreach ($field in $fieldRanges.Keys) {
            $property = $page.PSObject.Properties[$field]
            if ($null -eq $property -or
                    -not (Test-JsonNumericValue -Value $property.Value)) {
                $failureReasons += "page-field-invalid-$field"
                $numericFieldsValid = $false
                continue
            }
            $numericValue = [double]$property.Value
            # WPE 2.44.4 does not expose Paint Timing entries for every SPA.
            # The injected observer intentionally uses exactly -1 for an
            # unavailable paint entry. Native load, DOM, load-event and
            # resource evidence remain mandatory and are validated below.
            if ($field -in @('firstPaintMs',
                    'firstContentfulPaintMs') -and
                    $numericValue -eq -1.0) {
                continue
            }
            $range = $fieldRanges[$field]
            if ([double]::IsNaN($numericValue) -or
                    [double]::IsInfinity($numericValue) -or
                    $numericValue -lt [double]$range[0] -or
                    $numericValue -gt [double]$range[1]) {
                $failureReasons += "page-field-out-of-range-$field"
                $numericFieldsValid = $false
            }
        }
        if ($numericFieldsValid -and
                [double]$page.loadEventMs -lt [double]$page.domContentMs) {
            $failureReasons += 'page-event-order-invalid'
        }
    }
    $scroll = if ($scrollRows.Count -eq 1) {
        $scrollRows[0]
    } else { $null }
    if ($null -ne $scroll) {
        if ($scroll.schema -cne 'bb10-scroll-v1') {
            $failureReasons += 'scroll-schema-invalid'
        }
        if ($scroll.status -notin @('ok', 'no-scroll-range')) {
            $failureReasons += 'scroll-status-invalid'
        }
        if ($scroll.origin -cne $ExpectedOrigin) {
            $failureReasons += 'scroll-origin-mismatch'
        }
        $scrollRanges = [ordered]@{
            'viewportHeight' = @(1.0, 10000.0)
            'heightBefore' = @(0.0, 100000000.0)
            'heightAfter' = @(0.0, 100000000.0)
            'distancePx' = @(0.0, 10000000.0)
            'domBefore' = @(-1.0, 1000000.0)
            'domAfter' = @(-1.0, 1000000.0)
            'resourceBefore' = @(0.0, 1000000.0)
            'resourceAfter' = @(0.0, 1000000.0)
            'transferBeforeKB' = @(0.0, 10485760.0)
            'transferAfterKB' = @(0.0, 10485760.0)
            'imageBefore' = @(0.0, 1000000.0)
            'imageAfter' = @(0.0, 1000000.0)
            'imageCompleteBefore' = @(0.0, 1000000.0)
            'imageCompleteAfter' = @(0.0, 1000000.0)
            'frameCount' = @(0.0, 1000.0)
            'elapsedMs' = @(0.0, 600000.0)
            'frameP50Ms' = @(-1.0, 600000.0)
            'frameP95Ms' = @(-1.0, 600000.0)
            'frameMaxMs' = @(-1.0, 600000.0)
            'framesOver34' = @(0.0, 1000.0)
            'framesOver50' = @(0.0, 1000.0)
        }
        foreach ($field in $scrollRanges.Keys) {
            $property = $scroll.PSObject.Properties[$field]
            if ($null -eq $property -or
                    -not (Test-JsonNumericValue -Value $property.Value)) {
                $failureReasons += "scroll-field-invalid-$field"
                continue
            }
            $numericValue = [double]$property.Value
            $range = $scrollRanges[$field]
            if ([double]::IsNaN($numericValue) -or
                    [double]::IsInfinity($numericValue) -or
                    $numericValue -lt [double]$range[0] -or
                    $numericValue -gt [double]$range[1]) {
                $failureReasons += "scroll-field-out-of-range-$field"
            }
        }
        if ($scroll.returnedTop -isnot [bool] -or
                -not [bool]$scroll.returnedTop) {
            $failureReasons += 'scroll-return-invalid'
        }
        if ($scroll.status -ceq 'ok' -and
                ([int]$scroll.frameCount -lt 30 -or
                 [double]$scroll.distancePx -lt 64.0)) {
            $failureReasons += 'scroll-run-incomplete'
        }
        if ($scroll.status -ceq 'no-scroll-range' -and
                ([int]$scroll.frameCount -ne 0 -or
                 [double]$scroll.distancePx -ge 64.0)) {
            $failureReasons += 'scroll-no-range-invalid'
        }
        if ([int]$scroll.framesOver50 -gt [int]$scroll.framesOver34 -or
                [int]$scroll.framesOver34 -gt [int]$scroll.frameCount) {
            $failureReasons += 'scroll-frame-count-order-invalid'
        }
    }

    [pscustomobject]@{
        CommitMs = $(if ($commitRows.Count -eq 1) {
            $commitRows[0].Milliseconds
        } else { $null })
        LoadFinishedMs = $(if ($loadRows.Count -eq 1) {
            $loadRows[0].Milliseconds
        } else { $null })
        Page = $page
        Scroll = $scroll
        EvidenceComplete = $failureReasons.Count -eq 0
        FailureReason = ($failureReasons -join ',')
        Raw = $lastText
    }
}

function Add-WorkloadRow {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [Collections.Generic.List[object]]$Target,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$ExpectedOrigin,
        [Parameter(Mandatory = $true)][int]$Run,
        [Parameter(Mandatory = $true)][int]$DwellSeconds
    )

    $Target.Add([pscustomobject]@{
        Name = $Name
        Url = $Url
        ExpectedOrigin = $ExpectedOrigin
        Run = $Run
        DwellSeconds = $DwellSeconds
    })
}

function Assert-TerminalAck {
    param(
        [Parameter(Mandatory = $true)][object]$Ack,
        [Parameter(Mandatory = $true)][object]$ExpectedTerminal,
        [Parameter(Mandatory = $true)][int64]$ExpectedPid,
        [Parameter(Mandatory = $true)][string]$ExpectedOrigin
    )

    if ($Ack.Pid -ne $ExpectedPid -or
            $Ack.Sequence -ne $ExpectedTerminal.Sequence -or
            $Ack.State -cne $ExpectedTerminal.State -or
            $Ack.Reason -cne $ExpectedTerminal.Reason -or
            $Ack.Generation -ne $ExpectedTerminal.Generation -or
            $Ack.NavigationMs -ne $ExpectedTerminal.NavigationMs -or
            $Ack.RequestedOrigin -cne $ExpectedOrigin -or
            $Ack.ObservedOrigin -cne $ExpectedOrigin -or
            -not $Ack.StartObserved -or
            $Ack.Profile -cne $benchmarkProfile) {
        throw "Terminal ACK changed after seq=$($ExpectedTerminal.Sequence)"
    }
}

function Wait-HealthyDwell {
    param(
        [Parameter(Mandatory = $true)][int]$Seconds,
        [Parameter(Mandatory = $true)][int64]$ExpectedPid,
        [Parameter(Mandatory = $true)][string]$ExpectedOrigin,
        [Parameter(Mandatory = $true)][object]$ExpectedTerminal,
        [Parameter(Mandatory = $true)][string]$HistoryPath
    )

    $history = [Collections.Generic.List[object]]::new()
    $deadline = [DateTimeOffset]::UtcNow.AddSeconds($Seconds)
    $webSettleDeadline = [DateTimeOffset]::UtcNow.AddSeconds(30)
    $consecutiveUnknown = 0
    $finalSnapshot = $null
    while ($true) {
        $snapshot = Get-DeviceSnapshot
        $ack = $null
        try { $ack = Get-LiveAck } catch { $ack = $null }
        $transientTotalFiveWebSettle = (
            $snapshot.NavigationReady -and
            $snapshot.UiPid -eq $ExpectedPid -and
            $snapshot.WebPids.Count -eq 5 -and
            [DateTimeOffset]::UtcNow -lt $webSettleDeadline)
        $history.Add([pscustomobject]@{
            observed_utc = [DateTimeOffset]::UtcNow.ToString('o')
            state = $snapshot.State
            navigation_ready = $snapshot.NavigationReady
            transient_total_five_web_settle =
                $transientTotalFiveWebSettle
            ui_pid = $snapshot.UiPid
            web_pids = [int64[]]$snapshot.WebPids
            active_web_process_count = $snapshot.ActiveWebProcessCount
            cached_stopped_web_pids =
                [int64[]]$snapshot.CachedStoppedWebPids
            network_pids = [int64[]]$snapshot.NetworkPids
            sibling_debug_pids = [int64[]]$snapshot.SiblingDebugPids
            target_active_pids = [int64[]]$snapshot.TargetActivePids
            target_stopped_pids = [int64[]]$snapshot.TargetStoppedPids
            competing_active_pids = [int64[]]$snapshot.CompetingActivePids
            competing_stopped_pids = [int64[]]$snapshot.CompetingStoppedPids
            brightness = $snapshot.Brightness
            ack_state = $(if ($null -ne $ack) { $ack.State } else { 'UNKNOWN' })
            ack_generation = $(if ($null -ne $ack) { $ack.Generation } else { $null })
        })
        Write-JsonArray -Path $HistoryPath -Items $history.ToArray()

        if ($snapshot.State -ceq 'UNKNOWN' -or $null -eq $ack) {
            $finalSnapshot = $null
            $consecutiveUnknown++
            if ($consecutiveUnknown -ge 3) {
                throw "Device/ACK remained UNKNOWN during dwell for seq=$($ExpectedTerminal.Sequence)"
            }
        }
        elseif ($snapshot.State -cne 'HEALTHY' -or
                $snapshot.UiPid -ne $ExpectedPid) {
            if ($transientTotalFiveWebSettle) {
                Assert-TerminalAck -Ack $ack `
                    -ExpectedTerminal $ExpectedTerminal `
                    -ExpectedPid $ExpectedPid `
                    -ExpectedOrigin $ExpectedOrigin
                $consecutiveUnknown = 0
                $finalSnapshot = $null
            }
            else {
                throw "Browser health gate failed during dwell for seq=$($ExpectedTerminal.Sequence)"
            }
        }
        else {
            Assert-TerminalAck -Ack $ack -ExpectedTerminal $ExpectedTerminal `
                -ExpectedPid $ExpectedPid -ExpectedOrigin $ExpectedOrigin
            $consecutiveUnknown = 0
            $finalSnapshot = $snapshot
        }

        $remaining = ($deadline - [DateTimeOffset]::UtcNow).TotalSeconds
        if ($remaining -le 0) { break }
        $sleepSeconds = [Math]::Min(10.0, $remaining)
        Start-Sleep -Milliseconds ([int][Math]::Ceiling($sleepSeconds * 1000.0))
    }
    if ($null -eq $finalSnapshot) {
        throw "No final healthy snapshot for seq=$($ExpectedTerminal.Sequence)"
    }
    $finalSnapshot
}

$workloads = [Collections.Generic.List[object]]::new()
$roundMeasure = @(
    $NaverRuns,
    $DaumRuns,
    $YouTubeRuns,
    $TelegramRuns,
    $GoogleRuns,
    $DcInsideRuns,
    $NamuwikiRuns,
    $RuliwebRuns,
    $RedditRuns,
    $DogdripRuns
) |
    Measure-Object -Maximum
$roundCount = [int]$roundMeasure.Maximum
for ($round = 1; $round -le $roundCount; $round++) {
    # Round-robin ordering reduces network/time drift compared with running
    # every repetition of one site as a single block.
    if ($round -le $NaverRuns) {
        Add-WorkloadRow $workloads 'naver' 'https://m.naver.com/' `
            'https://m.naver.com' $round 20
    }
    if ($round -le $DaumRuns) {
        Add-WorkloadRow $workloads 'daum' 'https://m.daum.net/' `
            'https://m.daum.net' $round 20
    }
    if ($round -le $YouTubeRuns) {
        Add-WorkloadRow $workloads 'youtube' 'https://m.youtube.com/' `
            'https://m.youtube.com' $round 45
    }
    if ($round -le $TelegramRuns) {
        Add-WorkloadRow $workloads 'telegram' 'https://web.telegram.org/k/' `
            'https://web.telegram.org' $round 60
    }
    if ($round -le $GoogleRuns) {
        Add-WorkloadRow $workloads 'google' 'https://www.google.com/?hl=ko' `
            'https://www.google.com' $round 15
    }
    if ($round -le $DcInsideRuns) {
        Add-WorkloadRow $workloads 'dcinside' 'https://m.dcinside.com/' `
            'https://m.dcinside.com' $round 30
    }
    if ($round -le $NamuwikiRuns) {
        Add-WorkloadRow $workloads 'namuwiki' 'https://namu.wiki/' `
            'https://namu.wiki' $round 30
    }
    if ($round -le $RuliwebRuns) {
        Add-WorkloadRow $workloads 'ruliweb' 'https://m.ruliweb.com/' `
            'https://m.ruliweb.com' $round 30
    }
    if ($round -le $RedditRuns) {
        Add-WorkloadRow $workloads 'reddit' `
            'https://www.reddit.com/r/blackberry/' `
            'https://www.reddit.com' $round 45
    }
    if ($round -le $DogdripRuns) {
        Add-WorkloadRow $workloads 'dogdrip' `
            'https://www.dogdrip.net/' `
            'https://www.dogdrip.net' $round 45
    }
}
for ($articleRun = 0; $articleRun -lt $DogdripUrls.Count; $articleRun++) {
    Add-WorkloadRow $workloads 'dogdrip-post' `
        $DogdripUrls[$articleRun] 'https://www.dogdrip.net' `
        ($articleRun + 1) $DogdripPostDwellSeconds
}
# Slack stays last because its authenticated SPA can replace WebProcess during
# long hydration and should remain visible when the unattended run completes.
for ($slackRun = 1; $slackRun -le $SlackRuns; $slackRun++) {
    Add-WorkloadRow $workloads 'slack' 'https://app.slack.com/client/' `
        'https://app.slack.com' $slackRun 240
}
if ($workloads.Count -eq 0) {
    throw 'At least one site run must be selected.'
}

$results = [Collections.Generic.List[object]]::new()
$initial = $null
$ready = $null
$lastHealth = $null
$summary = $null
$runErrorRecord = $null
$runErrorMessage = ''
$completed = $false
$slackFinalVerified = $false
$profileValues = [ordered]@{
    'page-animation-frame-ms' = '16'
    'interaction-page-animation-frame-ms' =
        "$InteractionPageAnimationFrameMilliseconds"
    'settling-page-animation-frame-ms' = '16'
    'idle-frame-ms' = "$IdleFrameMilliseconds"
    'idle-animation-frame-ms' = "$IdleAnimationFrameMilliseconds"
    'jsc-jit' = 'baseline'
    'jsc-baseline-threshold' = '1000'
    'jsc-dfg-threshold' = 'default'
    'large-image-async-visible' = 'off'
    'font-preload-head-scan' = 'off'
    'fcp-image-admission' = 'off'
    'image-decoder-priority-boost' = 'off'
    'image-decode-telemetry' = 'off'
    'jpeg-subsampling-max-level' = '0'
    'webp-subsampling-max-level' = '0'
    'dom-cache-preserve-hits' = 'off'
    'loading-visible-tiles-only' = 'on'
    'webprocess-prewarm' = 'off'
    'dns-prefetch' = 'naver'
    'idle-prepaint-viewports' = '2'
    'idle-prepaint-viewports-mid' = '4'
    'idle-prepaint-viewports-max' = '6'
    'ram-http-cache-limit-mb' = '192'
    'style-dedup-cache-entries' = '1024'
    'selector-query-cache-entries' = '512'
    'loading-style-frame-coalesce' = 'off'
    'worker-microtask-budget' = '0'
    'messageport-handler-coalescing' = 'off'
    'naver-telemetry-filter' = 'on'
    'ua' = 'safari'
    'preconnect' = 'off'
    'scroll-first-raster' = 'on'
    'cull-offscreen-tiles' = 'on'
    'scroll-raster-idle-tiles' = '3'
    'scroll-raster-idle-tiles-max' = '4'
    'idle-upload-tiles' = '3'
    'idle-upload-tiles-max' = '4'
}
switch ($TestProfile) {
    'jit-off' {
        $profileValues['jsc-jit'] = 'off'
    }
    'baseline1000' {}
    'baseline5000' {
        $profileValues['jsc-baseline-threshold'] = '5000'
    }
    'dfg3000' {
        $profileValues['jsc-jit'] = 'dfg'
        $profileValues['jsc-dfg-threshold'] = '3000'
    }
    'large-image-on' {
        $profileValues['large-image-async-visible'] = 'on'
    }
    'image-priority-on' {
        $profileValues['image-decoder-priority-boost'] = 'on'
    }
    'prepaint-246' {
        $profileValues['idle-prepaint-viewports'] = '2'
        $profileValues['idle-prepaint-viewports-mid'] = '4'
        $profileValues['idle-prepaint-viewports-max'] = '6'
    }
    'prepaint-3610' {}
    'cache-192' {}
    'cache-384' {
        $profileValues['ram-http-cache-limit-mb'] = '384'
    }
    'webprocess-prewarm' {
        $profileValues['webprocess-prewarm'] = 'on'
    }
    'production-baseline' {
        $profileValues['webprocess-prewarm'] = 'on'
    }
    'production-font-preload-full' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['font-preload-head-scan'] = 'off'
    }
    'production-font-preload-head-scan' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['font-preload-head-scan'] = 'on'
    }
    'production-image-subsampling-0' {
        $profileValues['webprocess-prewarm'] = 'on'
    }
    'production-jpeg-subsampling-1' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
    }
    'production-image-subsampling-1' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
        $profileValues['webp-subsampling-max-level'] = '1'
    }
    'production-frame-60' {
        $profileValues['webprocess-prewarm'] = 'on'
    }
    'production-prepaint-246' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['idle-prepaint-viewports'] = '2'
        $profileValues['idle-prepaint-viewports-mid'] = '4'
        $profileValues['idle-prepaint-viewports-max'] = '6'
    }
    'production-prepaint-3610' {
        $profileValues['webprocess-prewarm'] = 'on'
    }
    'production-jit-off' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jsc-jit'] = 'off'
    }
    'production-dom-cache' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['dom-cache-preserve-hits'] = 'on'
    }
    'production-large-image' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['large-image-async-visible'] = 'on'
    }
    'production-fcp-image-admission' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['fcp-image-admission'] = 'on'
    }
    'production-image-priority' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['image-decoder-priority-boost'] = 'on'
    }
    'production-cache-384' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['ram-http-cache-limit-mb'] = '384'
    }
    'production-style-cache' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['style-dedup-cache-entries'] = '4096'
        $profileValues['selector-query-cache-entries'] = '2048'
    }
    'production-style-coalesce' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['loading-style-frame-coalesce'] = 'on'
    }
    'production-dns-naver' {
        $profileValues['webprocess-prewarm'] = 'on'
    }
    'production-naver-telemetry-filter-off' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
        $profileValues['naver-telemetry-filter'] = 'off'
    }
    'production-naver-telemetry-filter-on' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
    }
    'production-naver-prepaint-246' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
        $profileValues['idle-prepaint-viewports'] = '2'
        $profileValues['idle-prepaint-viewports-mid'] = '4'
        $profileValues['idle-prepaint-viewports-max'] = '6'
    }
    'production-naver-prepaint-3610' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
    }
    'production-naver-ua-safari' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
    }
    'production-naver-ua-chromium' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
        $profileValues['ua'] = 'chromium'
    }
    'production-naver-fcp-image-on' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['jpeg-subsampling-max-level'] = '1'
        $profileValues['fcp-image-admission'] = 'on'
    }
    'production-dns-link' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['dns-prefetch'] = 'on'
    }
    'production-preconnect-naver' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['preconnect'] = 'naver'
    }
    'production-worker-32' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '32'
    }
    'production-worker-64' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '64'
    }
    'production-worker-96' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '96'
    }
    'production-worker-128' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '128'
    }
    'production-worker-256' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '256'
    }
    'production-worker-512' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '512'
    }
    'production-messageport' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['messageport-handler-coalescing'] = 'on'
    }
    'production-worker-128-messageport' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '128'
        $profileValues['messageport-handler-coalescing'] = 'on'
    }
    'production-worker-256-messageport' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '256'
        $profileValues['messageport-handler-coalescing'] = 'on'
    }
    'production-worker-512-messageport' {
        $profileValues['webprocess-prewarm'] = 'on'
        $profileValues['worker-microtask-budget'] = '512'
        $profileValues['messageport-handler-coalescing'] = 'on'
    }
    default {
        throw "Unhandled test profile: $TestProfile"
    }
}
$requiredSettings = [ordered]@{
    'live-benchmark-control' = 'on'
    'active-frame-ms' = '16'
    'startup-timing' = 'on'
    'app-diagnostics' = 'off'
    'keep-awake' = 'on'
    'cache-model' = 'document-viewer'
    'content-filter' = 'on'
    'diagnostic-trace' = 'off'
    'dns-prefetch' = $profileValues['dns-prefetch']
    'dom-probe' = 'off'
    'dom-cache-preserve-hits' =
        $profileValues['dom-cache-preserve-hits']
    'idle-animation-frame-ms' = $profileValues['idle-animation-frame-ms']
    'idle-frame-ms' = $profileValues['idle-frame-ms']
    'interaction-metrics' = 'off'
    'interaction-page-animation-frame-ms' =
        $profileValues['interaction-page-animation-frame-ms']
    'fcp-image-admission' = $profileValues['fcp-image-admission']
    'image-decoder-priority-boost' =
        $profileValues['image-decoder-priority-boost']
    'image-decode-telemetry' = $profileValues['image-decode-telemetry']
    'jpeg-subsampling-max-level' =
        $profileValues['jpeg-subsampling-max-level']
    'webp-subsampling-max-level' =
        $profileValues['webp-subsampling-max-level']
    'jsc-compile-report' = 'off'
    'jsc-concurrent-gc' = 'auto'
    'jsc-concurrent-jit' = 'off'
    'jsc-gc-markers' = 'auto'
    'jsc-gc-telemetry' = 'off'
    'jsc-jit' = $profileValues['jsc-jit']
    'jsc-jit-scale' = '100'
    'jsc-regexp-jit' = 'off'
    'jsc-baseline-threshold' = $profileValues['jsc-baseline-threshold']
    'jsc-dfg-threshold' = $profileValues['jsc-dfg-threshold']
    'jsc-ram' = '768'
    'keyboard-metrics' = 'off'
    'large-image-async-visible' = $profileValues['large-image-async-visible']
    'font-preload-head-scan' = $profileValues['font-preload-head-scan']
    'loading-frame-ms' = '16'
    'loading-style-frame-coalesce' =
        $profileValues['loading-style-frame-coalesce']
    'loading-visible-tiles-only' = $profileValues['loading-visible-tiles-only']
    'idle-prepaint-viewports' = $profileValues['idle-prepaint-viewports']
    'idle-prepaint-viewports-mid' = $profileValues['idle-prepaint-viewports-mid']
    'idle-prepaint-viewports-max' = $profileValues['idle-prepaint-viewports-max']
    'memory-resource-cache-mb' = '128'
    'memory-pressure-monitor' = 'off'
    'memory-pressure-trace' = 'off'
    'messageport-handler-coalescing' =
        $profileValues['messageport-handler-coalescing']
    'scroll-first-raster' = $profileValues['scroll-first-raster']
    'cull-offscreen-tiles' = $profileValues['cull-offscreen-tiles']
    'scroll-raster-idle-tiles' =
        $profileValues['scroll-raster-idle-tiles']
    'scroll-raster-idle-tiles-max' =
        $profileValues['scroll-raster-idle-tiles-max']
    'idle-upload-tiles' = $profileValues['idle-upload-tiles']
    'idle-upload-tiles-max' = $profileValues['idle-upload-tiles-max']
    'mimalloc-collect' = 'off'
    'network-trace' = 'off'
    'nicosia-painting-threads' = '2'
    'page-animation-frame-ms' = $profileValues['page-animation-frame-ms']
    'page-cache' = 'on'
    'painting-outstanding-cap' = '2'
    'performance-probe' = 'off'
    'preconnect' = $profileValues['preconnect']
    'prefault-libs' = 'on'
    'qnx-interactive-fifo' = 'on'
    'qnx-interactive-priority' = '11'
    'qnx-interactive-qos' = 'on'
    'qnx-render-timer-fallback' = 'off'
    'ram-http-cache' = 'on'
    'ram-http-cache-limit-mb' = $profileValues['ram-http-cache-limit-mb']
    'ram-http-cache-model' = 'web-browser'
    'ram-http-cache-persist' = 'off'
    'selector-query-cache-entries' =
        $profileValues['selector-query-cache-entries']
    'settling-page-animation-frame-ms' =
        $profileValues['settling-page-animation-frame-ms']
    'slack-captcha-probe' = 'off'
    'slack-ua' = 'supported-safari'
    'style-dedup-cache-entries' =
        $profileValues['style-dedup-cache-entries']
    'telegram-cold-idb-retry' = 'off'
    'telegram-worker-mode' = 'main'
    'test-auto-start-url' = 'off'
    'texture-budget-mb' = '160'
    'gpu-fence' = "$GpuFence"
    'gpu-direct-scroll-fence' = "$GpuDirectScrollFence"
    'ua' = $profileValues['ua']
    'webassembly' = 'off'
    'webcore-phase-telemetry' = 'off'
    'webfont-block' = 'on'
    'webkit-ipc-trace' = 'off'
    'webprocess-prewarm' = $profileValues['webprocess-prewarm']
    'webprocess-allocator' = 'system'
    'worker-microtask-budget' = $profileValues['worker-microtask-budget']
    'youtube-mobile-mode' = 'on'
}

try {
    $script:CurrentStage = 'initial-health'
    $initial = Wait-StartupReadySnapshot `
        -TimeoutSeconds $ControllerReadyTimeoutSeconds
    Write-Utf8Text -Path (Join-Path $resultRoot 'initial-device.txt') `
        -Text $initial.Raw
    $mapCommands = [Collections.Generic.List[string]]::new()
    $mapCommands.Add("echo UI_PID:$($initial.UiPid)")
    $mapCommands.Add("pidin -p $($initial.UiPid) map 2>/dev/null")
    $mapCommands.Add("pidin -p $($initial.UiPid) libs 2>/dev/null")
    foreach ($webPid in $initial.WebPids) {
        $mapCommands.Add("echo WEB_PID:$webPid")
        $mapCommands.Add("pidin -p $webPid map 2>/dev/null")
        $mapCommands.Add("pidin -p $webPid libs 2>/dev/null")
    }
    foreach ($networkPid in $initial.NetworkPids) {
        $mapCommands.Add("echo NETWORK_PID:$networkPid")
        $mapCommands.Add("pidin -p $networkPid map 2>/dev/null")
        $mapCommands.Add("pidin -p $networkPid libs 2>/dev/null")
    }
    $initialMaps = Invoke-Device -Command ($mapCommands -join '; ') `
        -AllowFailure
    Write-Utf8Text -Path (Join-Path $resultRoot 'initial-maps.txt') `
        -Text $initialMaps.Text
    $remoteControl = "$remoteControlPrefix-$($initial.UiPid)"
    $remoteAck = "$remoteAckPrefix-$($initial.UiPid)"

    $script:CurrentStage = 'settings-contract'
    $settings = Invoke-Device -Command "cat $sharedSettings 2>/dev/null"
    Write-Utf8Text -Path (Join-Path $resultRoot 'effective-settings.txt') `
        -Text $settings.Text
    $parsedSettings = ConvertFrom-ConsolidatedSettings -Lines $settings.Lines
    foreach ($parsedSetting in $parsedSettings.Counts.GetEnumerator()) {
        if ($parsedSetting.Value -ne 1) {
            throw "Shared settings duplicate key: $($parsedSetting.Key) count=$($parsedSetting.Value)"
        }
    }
    $settingsProof = [Collections.Generic.List[object]]::new()
    foreach ($entry in $requiredSettings.GetEnumerator()) {
        if (-not $parsedSettings.Counts.ContainsKey($entry.Key) -or
                $parsedSettings.Counts[$entry.Key] -ne 1 -or
                $parsedSettings.Values[$entry.Key] -cne $entry.Value) {
            $actual = if ($parsedSettings.Values.ContainsKey($entry.Key)) {
                $parsedSettings.Values[$entry.Key]
            } else { '(missing)' }
            throw "Shared settings contract mismatch: $($entry.Key)=$($entry.Value) actual=$actual"
        }
        $settingsProof.Add([pscustomobject]@{
            key = $entry.Key
            value = $entry.Value
            exact_count = $parsedSettings.Counts[$entry.Key]
        })
    }
    Write-JsonArray -Path (Join-Path $resultRoot 'settings-contract.json') `
        -Items $settingsProof.ToArray()

    $script:CurrentStage = 'controller-ready'
    $ready = Wait-LiveControllerReady -ExpectedPid $initial.UiPid
    Write-Utf8Text -Path (Join-Path $resultRoot 'controller-ready.txt') `
        -Text $ready.Raw

    foreach ($workload in $workloads) {
        $script:CurrentWorkload = $workload
        $script:CurrentGeneration = [uint64]0
        $script:CurrentStage = 'sequence-allocation'
        if ($script:ControlSequence -ge [uint32]::MaxValue) {
            throw 'Live controller sequence exhausted.'
        }
        $script:ControlSequence++
        $sequence = [uint64]$script:ControlSequence
        $script:CurrentSequence = $sequence
        $runDir = Join-Path $resultRoot ("{0}-r{1:D2}-seq{2}" -f
            $workload.Name, $workload.Run, $sequence)
        $script:CurrentRunDir = $runDir
        New-Item -ItemType Directory -Force -Path $runDir | Out-Null

        $script:CurrentStage = 'command-publication'
        $publication = Publish-LiveCommand -Sequence $sequence `
            -Url $workload.Url -UiPid $initial.UiPid
        Write-Utf8Text -Path (Join-Path $runDir 'publication.txt') `
            -Text ("remote_control=$($publication.RemoteControl)`n" +
                "clear_output=$($publication.ClearOutput)`n" +
                "copy_output=$($publication.CopyOutput)`n" +
                "publish_attempts=$($publication.PublishAttempts)`n" +
                "publish_output=$($publication.PublishOutput)`n")

        $statesPath = Join-Path $runDir 'states.json'
        $script:CurrentStage = 'navigation-wait'
        $navigation = Wait-LiveNavigation -Sequence $sequence `
            -ExpectedPid $initial.UiPid `
            -ExpectedOrigin $workload.ExpectedOrigin `
            -TimeoutSeconds $NavigationTimeoutSeconds `
            -StatePath $statesPath
        $terminal = $navigation.Terminal
        Write-JsonArray -Path $statesPath -Items $navigation.States
        $generation = [uint64]$terminal.Generation
        $script:CurrentGeneration = $generation

        $script:CurrentStage = 'timing-evidence'
        if ($terminal.State -ceq 'finished') {
            $timingTimeoutSeconds = if ($workload.Name -in @(
                    'reddit', 'dogdrip', 'dogdrip-post')) {
                120
            } else { 30 }
            $timing = Get-TimingEvidence -Generation $generation `
                -ExpectedOrigin $workload.ExpectedOrigin `
                -TimeoutSeconds $timingTimeoutSeconds
        }
        else {
            $timing = [pscustomobject]@{
                CommitMs = $null
                LoadFinishedMs = $null
                Page = $null
                Scroll = $null
                EvidenceComplete = $false
                FailureReason = "terminal-$($terminal.State)-$($terminal.Reason)"
                Raw = ''
            }
        }
        Write-Utf8Text -Path (Join-Path $runDir 'timing.log') `
            -Text $timing.Raw

        $verifiedDwell = if ($terminal.State -ceq 'finished') {
            [int]$workload.DwellSeconds
        } else { 0 }
        $script:CurrentStage = 'dwell-health'
        $lastHealth = Wait-HealthyDwell -Seconds $verifiedDwell `
            -ExpectedPid $initial.UiPid `
            -ExpectedOrigin $workload.ExpectedOrigin `
            -ExpectedTerminal $terminal `
            -HistoryPath (Join-Path $runDir 'dwell-health.json')
        Write-Utf8Text -Path (Join-Path $runDir 'device-final.txt') `
            -Text $lastHealth.Raw

        $script:CurrentStage = 'memory-evidence'
        $memory = Get-DeviceMemorySnapshot -Snapshot $lastHealth
        Write-Utf8Text -Path (Join-Path $runDir 'memory-final.txt') `
            -Text $memory.Raw
        $gpuSlog = Invoke-Device -Command (
            "slog2info 2>/dev/null | " +
            "grep -e 'hang_check' -e 'Too large command set' " +
            "-e 'GPU is alive' | tail -n 240"
        ) -AllowFailure
        Write-Utf8Text -Path (Join-Path $runDir 'gpu-slog-tail.txt') `
            -Text $gpuSlog.Text

        $navigationSuccess = $terminal.State -ceq 'finished' -and
            $timing.EvidenceComplete -and
            $lastHealth.State -ceq 'HEALTHY'
        $controllerPreNavigationMs = $null
        if ($null -ne $timing.LoadFinishedMs -and
                [double]$terminal.NavigationMs -ge
                    [double]$timing.LoadFinishedMs) {
            $controllerPreNavigationMs =
                [double]$terminal.NavigationMs -
                [double]$timing.LoadFinishedMs
        }
        $controllerCommitMs = if (
                $null -ne $controllerPreNavigationMs -and
                $null -ne $timing.CommitMs) {
            [double]$controllerPreNavigationMs +
                [double]$timing.CommitMs
        } else { $null }
        $controllerFirstContentfulPaintMs = if (
                $null -ne $controllerPreNavigationMs -and
                $null -ne $timing.Page -and
                [double]$timing.Page.firstContentfulPaintMs -ge 0.0) {
            [double]$controllerPreNavigationMs +
                [double]$timing.Page.firstContentfulPaintMs
        } else { $null }
        $controllerDomContentMs = if (
                $null -ne $controllerPreNavigationMs -and
                $null -ne $timing.Page) {
            [double]$controllerPreNavigationMs +
                [double]$timing.Page.domContentMs
        } else { $null }
        $controllerLoadEventMs = if (
                $null -ne $controllerPreNavigationMs -and
                $null -ne $timing.Page) {
            [double]$controllerPreNavigationMs +
                [double]$timing.Page.loadEventMs
        } else { $null }
        $row = [pscustomobject]@{
            test_profile = $TestProfile
            site = $workload.Name
            run = $workload.Run
            sequence = $sequence
            url = $workload.Url
            expected_origin = $workload.ExpectedOrigin
            requested_origin = $terminal.RequestedOrigin
            observed_origin = $terminal.ObservedOrigin
            attempt_complete = $true
            completion_stage = 'result-publication'
            navigation_success = $navigationSuccess
            webapp_ready = 'not_measured'
            input_latency = 'not_measured'
            video_playback = 'not_measured'
            frame_rate = 'not_measured'
            terminal_state = $terminal.State
            terminal_reason = $terminal.Reason
            generation = $generation
            start_observed = $terminal.StartObserved
            controller_profile = $terminal.Profile
            controller_nav_ms = $terminal.NavigationMs
            controller_pre_navigation_ms =
                $controllerPreNavigationMs
            controller_commit_ms = $controllerCommitMs
            controller_first_contentful_paint_ms =
                $controllerFirstContentfulPaintMs
            controller_dom_content_ms = $controllerDomContentMs
            controller_load_event_ms = $controllerLoadEventMs
            timing_evidence_complete = $timing.EvidenceComplete
            timing_failure_reason = $timing.FailureReason
            commit_ms = $timing.CommitMs
            native_load_finished_ms = $timing.LoadFinishedMs
            first_paint_ms = $(if ($null -ne $timing.Page) {
                $timing.Page.firstPaintMs
            } else { $null })
            first_paint_available = $timing.EvidenceComplete -and
                $null -ne $timing.Page -and
                [double]$timing.Page.firstPaintMs -ge 0.0
            first_contentful_paint_ms = $(if ($null -ne $timing.Page) {
                $timing.Page.firstContentfulPaintMs
            } else { $null })
            first_contentful_paint_available = $timing.EvidenceComplete -and
                $null -ne $timing.Page -and
                [double]$timing.Page.firstContentfulPaintMs -ge 0.0
            dom_content_ms = $(if ($null -ne $timing.Page) {
                $timing.Page.domContentMs
            } else { $null })
            load_event_ms = $(if ($null -ne $timing.Page) {
                $timing.Page.loadEventMs
            } else { $null })
            resource_count = $(if ($null -ne $timing.Page) {
                $timing.Page.resourceCount
            } else { $null })
            transfer_kb = $(if ($null -ne $timing.Page) {
                $timing.Page.transferKB
            } else { $null })
            scroll_probe_complete = $timing.EvidenceComplete -and
                $null -ne $timing.Scroll
            scroll_probe_status = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.status
            } else { $null })
            scroll_distance_px = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.distancePx
            } else { $null })
            scroll_frame_count = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.frameCount
            } else { $null })
            scroll_frame_p50_ms = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.frameP50Ms
            } else { $null })
            scroll_frame_p95_ms = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.frameP95Ms
            } else { $null })
            scroll_frame_max_ms = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.frameMaxMs
            } else { $null })
            scroll_frames_over_34 = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.framesOver34
            } else { $null })
            scroll_frames_over_50 = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.framesOver50
            } else { $null })
            scroll_returned_to_start = $(if ($null -ne $timing.Scroll) {
                $timing.Scroll.returnedTop
            } else { $null })
            lazy_resource_delta = $(if ($null -ne $timing.Scroll) {
                [int64]$timing.Scroll.resourceAfter -
                    [int64]$timing.Scroll.resourceBefore
            } else { $null })
            lazy_transfer_kb = $(if ($null -ne $timing.Scroll) {
                [int64]$timing.Scroll.transferAfterKB -
                    [int64]$timing.Scroll.transferBeforeKB
            } else { $null })
            scroll_dom_node_delta = $(if ($null -ne $timing.Scroll) {
                [int64]$timing.Scroll.domAfter -
                    [int64]$timing.Scroll.domBefore
            } else { $null })
            scroll_image_delta = $(if ($null -ne $timing.Scroll) {
                [int64]$timing.Scroll.imageAfter -
                    [int64]$timing.Scroll.imageBefore
            } else { $null })
            scroll_complete_image_delta = $(if ($null -ne $timing.Scroll) {
                [int64]$timing.Scroll.imageCompleteAfter -
                    [int64]$timing.Scroll.imageCompleteBefore
            } else { $null })
            scroll_height_delta = $(if ($null -ne $timing.Scroll) {
                [int64]$timing.Scroll.heightAfter -
                    [int64]$timing.Scroll.heightBefore
            } else { $null })
            memory_snapshot_complete = $memory.Complete
            memory_failure_reason = $memory.FailureReason
            system_mem_total_kib = $memory.SystemMemTotalKiB
            system_mem_free_kib = $memory.SystemMemFreeKiB
            ui_data_kib = $memory.UiDataKiB
            web_active_data_kib = $memory.WebActiveDataKiB
            web_cached_data_kib = $memory.WebCachedDataKiB
            web_total_data_kib = $memory.WebTotalDataKiB
            network_data_kib = $memory.NetworkDataKiB
            browser_total_data_kib = $memory.BrowserTotalDataKiB
            verified_dwell_seconds = $verifiedDwell
            ui_pid = $lastHealth.UiPid
            web_pid = $(if ($lastHealth.WebPids.Count -eq 1) {
                $lastHealth.WebPids[0]
            } else { $null })
            web_pids = ($lastHealth.WebPids -join ',')
            web_process_count = $lastHealth.WebPids.Count
            active_web_process_count =
                $lastHealth.ActiveWebProcessCount
            cached_stopped_web_pids =
                ($lastHealth.CachedStoppedWebPids -join ',')
            cached_stopped_web_process_count =
                $lastHealth.CachedStoppedWebPids.Count
            network_pid = $(if ($lastHealth.NetworkPids.Count -eq 1) {
                $lastHealth.NetworkPids[0]
            } else { $null })
            brightness = $lastHealth.Brightness
            process_state = $lastHealth.State
            cache_contract = 'single-ui-process-storage-preserved-web-network-observed'
            diagnostics_contract = 'startup-timing-only-app-diagnostics-off'
            observed_utc = [DateTimeOffset]::UtcNow.ToString('o')
        }
        $script:CurrentStage = 'result-publication'
        $results.Add($row)
        Write-Utf8Text -Path (Join-Path $runDir 'result.json') `
            -Text ($row | ConvertTo-Json -Depth 12)

        if ($workload.Name -ceq 'slack' -and
                $workload.Run -eq $SlackRuns -and $navigationSuccess) {
            $slackFinalVerified = $true
        }
    }

    $script:CurrentStage = 'final-health'
    $finalSnapshot = Get-DeviceSnapshot
    Write-Utf8Text -Path (Join-Path $resultRoot 'final-device.txt') `
        -Text $finalSnapshot.Raw
    if ($finalSnapshot.State -cne 'HEALTHY' -or
            $finalSnapshot.UiPid -ne $initial.UiPid) {
        throw 'Final Debug browser health gate failed.'
    }
    $lastHealth = $finalSnapshot
    $script:CurrentWorkload = $null
    $script:CurrentSequence = [uint64]0
    $script:CurrentGeneration = [uint64]0
    $script:CurrentStage = 'completed'
    $script:CurrentRunDir = ''
    $completed = $true
}
catch {
    $runErrorRecord = $_
    $runErrorMessage = $_.Exception.Message
    $attemptAck = $null
    if (-not [string]::IsNullOrWhiteSpace($script:LastAckText)) {
        $parsedAck = ConvertFrom-KeyValueRecord -Text $script:LastAckText
        if ($null -ne $parsedAck -and
                $parsedAck.Sequence -eq $script:CurrentSequence) {
            $attemptAck = $parsedAck
        }
    }
    $alreadyRecorded = if ($script:CurrentSequence -gt 0) {
        ([object[]]$results.ToArray() | Where-Object {
            $_.sequence -eq $script:CurrentSequence
        } | Measure-Object).Count -gt 0
    }
    else { $false }
    if ($null -ne $script:CurrentWorkload -and
            $script:CurrentSequence -gt 0 -and -not $alreadyRecorded) {
        $incompleteRow = [pscustomobject]@{
            test_profile = $TestProfile
            site = $script:CurrentWorkload.Name
            run = $script:CurrentWorkload.Run
            sequence = $script:CurrentSequence
            url = $script:CurrentWorkload.Url
            expected_origin = $script:CurrentWorkload.ExpectedOrigin
            requested_origin = $(if ($null -ne $attemptAck) {
                $attemptAck.RequestedOrigin
            } else { $null })
            observed_origin = $(if ($null -ne $attemptAck) {
                $attemptAck.ObservedOrigin
            } else { $null })
            attempt_complete = $false
            completion_stage = $script:CurrentStage
            navigation_success = $false
            webapp_ready = 'not_measured'
            input_latency = 'not_measured'
            video_playback = 'not_measured'
            frame_rate = 'not_measured'
            terminal_state = $(if ($null -ne $attemptAck) {
                $attemptAck.State
            } else { 'incomplete' })
            terminal_reason = 'harness-exception'
            generation = $(if ($script:CurrentGeneration -gt 0) {
                $script:CurrentGeneration
            } elseif ($null -ne $attemptAck) {
                $attemptAck.Generation
            } else { [uint64]0 })
            start_observed = $(if ($null -ne $attemptAck) {
                $attemptAck.StartObserved
            } else { $false })
            controller_profile = $(if ($null -ne $attemptAck) {
                $attemptAck.Profile
            } else { $null })
            controller_nav_ms = $(if ($null -ne $attemptAck) {
                $attemptAck.NavigationMs
            } else { $null })
            controller_pre_navigation_ms = $null
            controller_commit_ms = $null
            controller_first_contentful_paint_ms = $null
            controller_dom_content_ms = $null
            controller_load_event_ms = $null
            timing_evidence_complete = $false
            timing_failure_reason = "harness-stage-$($script:CurrentStage)"
            commit_ms = $null
            native_load_finished_ms = $null
            first_paint_ms = $null
            first_paint_available = $false
            first_contentful_paint_ms = $null
            first_contentful_paint_available = $false
            dom_content_ms = $null
            load_event_ms = $null
            resource_count = $null
            transfer_kb = $null
            scroll_probe_complete = $false
            scroll_probe_status = $null
            scroll_distance_px = $null
            scroll_frame_count = $null
            scroll_frame_p50_ms = $null
            scroll_frame_p95_ms = $null
            scroll_frame_max_ms = $null
            scroll_frames_over_34 = $null
            scroll_frames_over_50 = $null
            scroll_returned_to_start = $null
            lazy_resource_delta = $null
            lazy_transfer_kb = $null
            scroll_dom_node_delta = $null
            scroll_image_delta = $null
            scroll_complete_image_delta = $null
            scroll_height_delta = $null
            memory_snapshot_complete = $false
            memory_failure_reason = "harness-stage-$($script:CurrentStage)"
            system_mem_total_kib = $null
            system_mem_free_kib = $null
            ui_data_kib = $null
            web_active_data_kib = $null
            web_cached_data_kib = $null
            web_total_data_kib = $null
            network_data_kib = $null
            browser_total_data_kib = $null
            verified_dwell_seconds = 0
            ui_pid = $(if ($null -ne $initial) { $initial.UiPid } else { $null })
            web_pid = $null
            web_pids = $null
            web_process_count = 0
            active_web_process_count = 0
            cached_stopped_web_pids = $null
            cached_stopped_web_process_count = 0
            network_pid = $null
            brightness = $null
            process_state = 'not-observed-at-failure'
            cache_contract = 'single-ui-process-storage-preserved-web-network-observed'
            diagnostics_contract = 'startup-timing-only-app-diagnostics-off'
            observed_utc = [DateTimeOffset]::UtcNow.ToString('o')
        }
        $results.Add($incompleteRow)
        if (-not [string]::IsNullOrEmpty($script:CurrentRunDir) -and
                (Test-Path -LiteralPath $script:CurrentRunDir -PathType Container)) {
            Write-Utf8Text -Path (Join-Path $script:CurrentRunDir `
                    'result-incomplete.json') `
                -Text ($incompleteRow | ConvertTo-Json -Depth 12)
        }
    }
    $failure = [pscustomobject]@{
        schema = 'wpe2444-live-benchmark-failure-v1'
        test_profile = $TestProfile
        failed_utc = [DateTimeOffset]::UtcNow.ToString('o')
        error = $runErrorMessage
        current_site = $(if ($null -ne $script:CurrentWorkload) {
            $script:CurrentWorkload.Name
        } else { $null })
        current_run = $(if ($null -ne $script:CurrentWorkload) {
            $script:CurrentWorkload.Run
        } else { $null })
        current_sequence = $script:CurrentSequence
        current_generation = $script:CurrentGeneration
        current_stage = $script:CurrentStage
        completed_results = $results.Count
        last_ack = $script:LastAckText
        device_unknown_count = $script:DeviceUnknownCount
        protocol_miss_count = $script:ProtocolMissCount
    }
    Write-Utf8Text -Path (Join-Path $resultRoot 'FAILURE.json') `
        -Text ($failure | ConvertTo-Json -Depth 12)
    try {
        $failureSnapshot = Get-DeviceSnapshot
        Write-Utf8Text -Path (Join-Path $resultRoot 'failure-device.txt') `
            -Text $failureSnapshot.Raw
    }
    catch {
        # Preserve the original failure; a disconnected phone is already
        # represented by the UNKNOWN count and the PLINK output above.
    }
    try {
        $failureLogs = Invoke-Device -Command (
            "echo SHARED_DEBUG; " +
            "tail -n 240 /accounts/1000/shared/misc/BB10Browser44/debug.log 2>/dev/null; " +
            "echo APP_STDERR; " +
            "tail -n 240 /accounts/1000/appdata/$DName/data/logs/stderr.log 2>/dev/null; " +
            "echo SYSTEM_SLOG; slog2info 2>/dev/null | tail -n 500"
        ) -AllowFailure
        Write-Utf8Text -Path (Join-Path $resultRoot 'failure-logs.txt') `
            -Text $failureLogs.Text
    }
    catch {
        # The primary failure remains authoritative if log collection races
        # process teardown or the USB transport is temporarily unavailable.
    }
}
finally {
    $resultArray = [object[]]$results.ToArray()
    $csvPath = Join-Path $resultRoot 'results.csv'
    if ($resultArray.Count -gt 0) {
        $resultArray | Export-Csv -LiteralPath $csvPath `
            -NoTypeInformation -Encoding UTF8
    }
    else {
        $resultColumns = @(
            'test_profile', 'site', 'run', 'sequence', 'url', 'expected_origin',
            'requested_origin', 'observed_origin', 'attempt_complete',
            'completion_stage', 'navigation_success', 'webapp_ready',
            'input_latency', 'video_playback', 'frame_rate',
            'terminal_state', 'terminal_reason', 'generation',
            'start_observed', 'controller_profile', 'controller_nav_ms',
            'controller_pre_navigation_ms', 'controller_commit_ms',
            'controller_first_contentful_paint_ms',
            'controller_dom_content_ms', 'controller_load_event_ms',
            'timing_evidence_complete', 'timing_failure_reason',
            'commit_ms', 'native_load_finished_ms', 'first_paint_ms',
            'first_paint_available', 'first_contentful_paint_ms',
            'first_contentful_paint_available', 'dom_content_ms', 'load_event_ms',
            'resource_count', 'transfer_kb', 'scroll_probe_complete',
            'scroll_probe_status', 'scroll_distance_px', 'scroll_frame_count',
            'scroll_frame_p50_ms', 'scroll_frame_p95_ms',
            'scroll_frame_max_ms', 'scroll_frames_over_34',
            'scroll_frames_over_50', 'scroll_returned_to_start',
            'lazy_resource_delta', 'lazy_transfer_kb',
            'scroll_dom_node_delta', 'scroll_image_delta',
            'scroll_complete_image_delta', 'scroll_height_delta',
            'memory_snapshot_complete', 'memory_failure_reason',
            'system_mem_total_kib', 'system_mem_free_kib', 'ui_data_kib',
            'web_active_data_kib', 'web_cached_data_kib',
            'web_total_data_kib', 'network_data_kib',
            'browser_total_data_kib',
            'verified_dwell_seconds',
            'ui_pid', 'web_pid', 'web_pids', 'web_process_count',
            'active_web_process_count', 'cached_stopped_web_pids',
            'cached_stopped_web_process_count',
            'network_pid', 'brightness',
            'process_state', 'cache_contract', 'diagnostics_contract',
            'observed_utc'
        )
        $csvHeader = (@($resultColumns | ForEach-Object {
            '"' + $_ + '"'
        }) -join ',') + "`r`n"
        Write-Utf8Text -Path $csvPath -Text $csvHeader
    }
    Write-JsonArray -Path (Join-Path $resultRoot 'results.json') `
        -Items $resultArray
    $successCount = ($resultArray | Where-Object {
        $_.navigation_success
    } | Measure-Object).Count
    $summary = [pscustomobject]@{
        schema = 'wpe2444-live-benchmark-v5'
        created_utc = [DateTimeOffset]::UtcNow.ToString('o')
        status = $(if ($completed) { 'completed' } else { 'failed' })
        error = $runErrorMessage
        dname = $DName
        test_profile = $TestProfile
        profile_settings = $profileValues
        gpu_fence = $GpuFence
        gpu_direct_scroll_fence = $GpuDirectScrollFence
        dogdrip_article_url_count = $DogdripUrls.Count
        dogdrip_post_dwell_seconds = $DogdripPostDwellSeconds
        ui_pid = $(if ($null -ne $initial) { $initial.UiPid } else { $null })
        controller_ready = $(if ($null -ne $ready) { $ready.State } else { $null })
        controller_profile = $(if ($null -ne $ready) { $ready.Profile } else { $null })
        result_count = $resultArray.Count
        navigation_success_count = $successCount
        navigation_failure_count = $resultArray.Count - $successCount
        scroll_probe_success_count = ($resultArray | Where-Object {
            $_.scroll_probe_complete
        } | Measure-Object).Count
        memory_snapshot_success_count = ($resultArray | Where-Object {
            $_.memory_snapshot_complete
        } | Measure-Object).Count
        device_unknown_count = $script:DeviceUnknownCount
        protocol_miss_count = $script:ProtocolMissCount
        cache_contract = 'single-ui-process-storage-preserved-web-network-observed'
        webapp_readiness = 'not-measured'
        input_latency = 'not-measured'
        video_playback = 'not-measured'
        frame_rate = 'bounded-three-viewport-rAF-scroll-probe'
        release_measurement = 'not-performed-debug-controller-only'
        preserve_device_artifacts = [bool]$PreserveDeviceArtifacts
        preserved_device_directory = if ($PreserveDeviceArtifacts) {
            $remotePreserveDir
        } else {
            ''
        }
        slack_left_foreground = $completed -and $slackFinalVerified
        output_root = $resultRoot
    }
    Write-Utf8Text -Path (Join-Path $resultRoot 'summary.json') `
        -Text ($summary | ConvertTo-Json -Depth 12)
}

if (-not $completed) {
    throw $runErrorRecord
}
$summary
