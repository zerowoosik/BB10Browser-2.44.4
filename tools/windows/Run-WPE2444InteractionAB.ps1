[CmdletBinding(DefaultParameterSetName = 'Legacy')]
param(
    [Parameter(Mandatory = $true)]
    [string]$BarRel,

    [Parameter(Mandatory = $true)]
    [string]$ProvenanceRel,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedBarSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedInstalledEntrySha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedInstalledEngineSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedInstalledSettingsSha256,

    [Parameter(Mandatory = $true, ParameterSetName = 'Legacy')]
    [ValidateSet('prefault-libs', 'connection-limits', 'ram-cache',
        'dns-prefetch', 'preconnect')]
    [string]$Experiment,

    [Parameter(Mandatory = $true, ParameterSetName = 'Legacy')]
    [string]$AValue,

    [Parameter(Mandatory = $true, ParameterSetName = 'Legacy')]
    [string]$BValue,

    [ValidateSet('ABBA', 'BAAB')]
    [string]$Order = 'ABBA',

    # Run the same transactional ABBA/BAAB experiment without waiting for
    # physical gestures. This mode measures prefault/navigation/page timing
    # and is intended for settings that can be screened fully remotely.
    [switch]$StartupOnly,

    # Preserve loadEvent/process timing when WPE exposes no FCP paint entry.
    # Such rows are explicitly marked and never count as valid FCP evidence.
    [switch]$AllowMissingFcp,

    [ValidateRange(0, 3)]
    [int]$StartupNavigationRetries = 1,

    # QNX Screen/EGL can release a stopped process before the Adreno driver
    # has reclaimed all context resources. Keep this outside the stop helper
    # so restore/final cleanup does not pay the delay repeatedly.
    [ValidateRange(0, 60)]
    [int]$InterRunCooldownSeconds = 30,

    [ValidateRange(1, 20)]
    [int]$GesturesPerPhase = 5,

    [ValidateRange(20, 240)]
    [int]$CommitTimeoutSeconds = 90,

    [ValidateRange(20, 300)]
    [int]$LoadTimeoutSeconds = 150,

    [ValidatePattern('^(?=.{1,253}$)(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)*[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?$')]
    [string]$ExpectedHost = 'm.naver.com',

    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9_.-]*[A-Za-z0-9])?$')]
    [string]$ResultSet = 'interaction-ab',

    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9_.-]*[A-Za-z0-9])?$')]
    [string]$DName = 'com.example.BB10Browser44.testRel_10Browser44d41af1d8',

    [ValidateSet('169.254.0.1')]
    [string]$DeviceHost = '169.254.0.1',

    [ValidateSet('root')]
    [string]$DeviceUser = 'root',

    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk',

    # E1 profiles always start from the complete packaged-off vector and then
    # apply only the named candidate override. C1 combines only explicitly
    # selected winners from completed isolated runs. These new parameters are
    # appended so every original positional invocation keeps its old meaning.
    [Parameter(Mandatory = $true, ParameterSetName = 'E1')]
    [ValidateSet('N1', 'N2', 'N3', 'N4', 'T1', 'T2', 'C1')]
    [string]$E1Experiment,

    [Parameter(ParameterSetName = 'E1')]
    [ValidateSet('N1', 'N2', 'N3', 'N4', 'T1', 'T2')]
    [string[]]$E1C1Winners = @(),

    # E1 always pins both JSC and RegExp JIT off. This switch provides the
    # same fixed-JIT control to the original experiments without changing
    # their default behavior.
    [switch]$ForceJscJitOff,

    # Physical keyboard input is never injected. This explicit phase pauses
    # at a Read-Host gate, gathers only the RAM-backed E1 keyboard timing file,
    # and is separate from the existing pointer/trackpad gesture phase.
    [switch]$KeyboardTypingPhase,

    # Keep every device-side test artifact by moving it to a token-scoped
    # directory on the same filesystem. No QNX directory-removal path runs.
    [switch]$PreserveDeviceArtifacts,

    # Measure T1/T2 on the shipped E3 engine with the production JIT and
    # visible-tile winner instead of the historical JIT-off E1 baseline.
    [switch]$ProductionE3Profile,

    # Use the packaged general-core page so the physical input field is
    # deterministic and independent of the network.
    [switch]$PackagedKeyboardFixture,

    [ValidateRange(5, 200)]
    [int]$KeyboardSamplesPerPhase = 30
)

$ErrorActionPreference = 'Stop'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$isE1Experiment = $PSCmdlet.ParameterSetName -eq 'E1'
$e1SelectedWinners = @()
$e1EffectiveWinners = @()
$e1SourceEngineHash = ''
$effectiveExperiment = "$Experiment"

if ($StartupOnly -and $KeyboardTypingPhase) {
    throw '-StartupOnly and -KeyboardTypingPhase are mutually exclusive.'
}
if ($KeyboardTypingPhase -and -not $isE1Experiment) {
    throw '-KeyboardTypingPhase is available only with -E1Experiment.'
}
if (($ProductionE3Profile -or $PackagedKeyboardFixture) -and
        -not $KeyboardTypingPhase) {
    throw '-ProductionE3Profile and -PackagedKeyboardFixture require -KeyboardTypingPhase.'
}
if ($ProductionE3Profile -and -not $isE1Experiment) {
    throw '-ProductionE3Profile is available only with -E1Experiment.'
}
if ($isE1Experiment) {
    # Release hard-forces startup-timing and keyboard-metrics off. Keep the
    # legacy default untouched, but make an E1 measurement select Debug unless
    # the caller explicitly names a dname.
    if (-not $PSBoundParameters.ContainsKey('DName')) {
        $DName =
            'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b'
    }
    $e1SelectedWinners = @($E1C1Winners | Sort-Object -Unique)
    if ($E1Experiment -eq 'C1' -and $e1SelectedWinners.Count -eq 0) {
        throw 'E1 C1 requires at least one explicit -E1C1Winners value.'
    }
    if ($E1Experiment -ne 'C1' -and $e1SelectedWinners.Count -gt 0) {
        throw '-E1C1Winners is valid only when -E1Experiment C1 is selected.'
    }
    $e1EffectiveWinners = @($e1SelectedWinners)
    if ($e1EffectiveWinners -contains 'T2' -and
            $e1EffectiveWinners -notcontains 'T1') {
        $e1EffectiveWinners += 'T1'
    }
    $e1EffectiveWinners = @($e1EffectiveWinners | Sort-Object -Unique)
    if ($KeyboardTypingPhase -and $E1Experiment -notin @('T1', 'T2', 'C1')) {
        throw '-KeyboardTypingPhase is restricted to E1 T1, T2, or C1.'
    }
    if ($KeyboardTypingPhase -and $E1Experiment -eq 'C1' -and
            $e1EffectiveWinners -notcontains 'T1') {
        throw 'E1 C1 keyboard typing requires T1 or T2 in -E1C1Winners.'
    }

    # Reuse the established result/summary fields without assigning an E1
    # label to the Legacy-only ValidateSet parameter variable.
    $effectiveExperiment = "e1-$($E1Experiment.ToLowerInvariant())"
    $AValue = if ($E1Experiment -eq 'T2') {
        'keyboard-core'
    } else {
        'full-e1-baseline'
    }
    $BValue = if ($E1Experiment -eq 'C1') {
        "winner-combination:$($e1SelectedWinners -join '+')"
    } else {
        "candidate:$E1Experiment"
    }
}

$e1BaselineVector = [ordered]@{
    'webprocess-allocator' = 'system'
    'mimalloc-collect' = 'off'
    'worker-microtask-budget' = '0'
    'messageport-handler-coalescing' = 'off'
    'style-dedup-cache-entries' = '1024'
    'selector-query-cache-entries' = '512'
    'dom-cache-preserve-hits' = 'off'
    'large-image-async-visible' = 'off'
    'fcp-image-admission' = 'off'
    'image-decoder-priority-boost' = 'off'
    'loading-visible-tiles-only' = 'off'
    'loading-style-frame-coalesce' = 'off'
    'qnx-render-timer-fallback' = 'off'
    'keyboard-priority' = 'off'
    'keyboard-event-match-ms' = '32'
    'keyboard-present-max-age-ms' = '1500'
    'keyboard-visible-paint' = 'off'
    'keyboard-force-render' = 'off'
    'keyboard-metrics' = 'off'
    'keyboard-visible-tile-budget' = '2'
    'keyboard-page-animation-frame-ms' = '16'
    'webcore-phase-telemetry' = 'off'
    'webcore-phase-report-ms' = '5000'
    'jsc-gc-telemetry' = 'off'
    'jsc-jit' = 'off'
    'jsc-regexp-jit' = 'off'
    'webassembly' = 'off'
}
if ($ProductionE3Profile) {
    $e1BaselineVector['loading-visible-tiles-only'] = 'on'
    $e1BaselineVector['jsc-jit'] = 'baseline'
    $e1BaselineVector['jsc-concurrent-jit'] = 'off'
    $e1BaselineVector['jsc-baseline-threshold'] = '1000'
    $e1BaselineVector['jsc-dfg-threshold'] = 'default'
    $e1BaselineVector['jsc-jit-scale'] = '100'
    $e1BaselineVector['jsc-ram'] = '768'
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$remoteSharedDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteSharedSettings = "$remoteSharedDir/settings.conf"
$remoteDebugLog = "$remoteSharedDir/debug.log"
$remoteTiming = '/dev/shmem/bb10browser44-timing.log'
$installedNative = "/apps/$DName/native"
$installedEntry = "$installedNative/BB10Browser44"
$installedEngine = "$installedNative/lib/libWPEWebKit-2.0.so.1"
$installedSettings = "$installedNative/data/settings.conf"
$token = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$([Guid]::NewGuid().ToString('N').Substring(0, 8))"
$remoteLock = '/var/tmp/bb10browser44-interaction-ab.lock'
$remoteBackup = "/var/tmp/bb10browser44-interaction-ab-$token-backup"
$remoteRestoreStage = "$remoteSharedDir/.interaction-ab-$token-stage"
$remoteRestoreJournal = "$remoteSharedDir/.interaction-ab-$token-journal"
$remoteLaunch = "/var/tmp/bb10browser44-interaction-ab-$token.pps"
$remoteVarPreserve =
    "/var/tmp/bb10browser44-interaction-preserved-$token"
$remoteSharedPreserve =
    "$remoteSharedDir/interaction-preserved-$token"
$remoteShmemPreserve =
    "/dev/shmem/bb10browser44-interaction-preserved-$token"
$packagedKeyboardUri =
    "file:///apps/$DName/native/assets/pgo-general-core.html"
$script:preservedFileOrdinal = 0
$script:settingsPublishOrdinal = 0
$resultRoot = Join-Path $root "device-results\$ResultSet"
$work = Join-Path $resultRoot "$token-$effectiveExperiment-$Order"
$snapshotLocal = Join-Path $work 'settings-snapshot'
$launchLocal = Join-Path $work 'launch.pps'
$installedSettingsLocal = Join-Path $work 'installed-settings.conf'
$baseSettingsLocal = Join-Path $work 'effective-base.conf'
$variantFiles = @{
    A = (Join-Path $work 'variant-A.settings.conf')
    B = (Join-Path $work 'variant-B.settings.conf')
}

foreach ($required in @($plink, $pscp, $KeyPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required Windows/device tool is missing: $required"
    }
}

function Resolve-ProjectRelativeFile {
    param(
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$Label
    )

    if ([IO.Path]::IsPathRooted($RelativePath)) {
        throw "$Label must be an exact project-relative path: $RelativePath"
    }
    $candidate = [IO.Path]::GetFullPath((Join-Path $root $RelativePath))
    $prefix = $root.TrimEnd('\') + '\'
    if (-not $candidate.StartsWith($prefix,
            [StringComparison]::OrdinalIgnoreCase)) {
        throw "$Label escapes the project root: $RelativePath"
    }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
        throw "$Label is missing: $candidate"
    }
    return $candidate
}

function Normalize-Sha256 {
    param([Parameter(Mandatory = $true)][string]$Value)
    if ($Value -notmatch '^[0-9A-Fa-f]{64}$') {
        throw "Invalid SHA-256 value: $Value"
    }
    return $Value.ToLowerInvariant()
}

function Invoke-Device {
    param(
        [Parameter(Mandatory = $true)][string]$Command,
        [switch]$AllowFailure
    )

    # Native stderr is an ErrorRecord in Windows PowerShell 5.1. Temporarily
    # relax the preference so the explicit PLINK exit-code gate owns errors.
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
        throw "Device command failed rc=$rc command=$Command output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
}

function Initialize-RemotePreservation {
    if (-not $PreserveDeviceArtifacts) { return }

    $command = (
        "set -e; umask 077; " +
        "test ! -e '$remoteVarPreserve'; test ! -L '$remoteVarPreserve'; " +
        "mkdir '$remoteVarPreserve'; " +
        "echo '$token' > '$remoteVarPreserve/.owner'; " +
        "test ! -e '$remoteSharedPreserve'; " +
        "test ! -L '$remoteSharedPreserve'; " +
        "mkdir '$remoteSharedPreserve'; " +
        "echo '$token' > '$remoteSharedPreserve/.owner'; " +
        "test ! -e '$remoteShmemPreserve'; " +
        "test ! -L '$remoteShmemPreserve'; " +
        "mkdir '$remoteShmemPreserve'; " +
        "echo '$token' > '$remoteShmemPreserve/.owner'; " +
        "sync; echo PRESERVATION_READY"
    )
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'PRESERVATION_READY') {
        throw 'Device artifact preservation directories were not initialized'
    }
}

function Get-RemotePreserveRoot {
    param([Parameter(Mandatory = $true)][string]$Path)

    if ($Path.StartsWith('/dev/shmem/',
            [StringComparison]::Ordinal)) {
        return $remoteShmemPreserve
    }
    if ($Path.StartsWith('/var/tmp/',
            [StringComparison]::Ordinal)) {
        return $remoteVarPreserve
    }
    if ($Path.StartsWith("$remoteSharedDir/",
            [StringComparison]::Ordinal)) {
        return $remoteSharedPreserve
    }
    throw "No same-filesystem preservation root for device path: $Path"
}

function Preserve-RemoteFileIfPresent {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [string]$Label = ''
    )

    if (-not $PreserveDeviceArtifacts) {
        throw 'Preserve-RemoteFileIfPresent requires -PreserveDeviceArtifacts'
    }
    if ($Path -notmatch
            '^/[A-Za-z0-9._/-]+$') {
        throw "Unsafe device file path for preservation: $Path"
    }
    $leaf = @($Path -split '/')[-1]
    if ($leaf -notmatch '^[A-Za-z0-9._-]+$') {
        throw "Unsafe device file leaf for preservation: $leaf"
    }
    $safeLabel = if ([string]::IsNullOrWhiteSpace($Label)) {
        $leaf
    } else {
        $Label
    }
    if ($safeLabel -notmatch '^[A-Za-z0-9._-]+$') {
        throw "Unsafe device preservation label: $safeLabel"
    }
    $script:preservedFileOrdinal++
    $rootForPath = Get-RemotePreserveRoot -Path $Path
    $destination = "{0}/file-{1:D3}-{2}" -f
        $rootForPath, $script:preservedFileOrdinal, $safeLabel
    $command = (
        "set -e; test -d '$rootForPath'; " +
        "test ! -L '$rootForPath'; " +
        "if [ ! -e '$Path' ] && [ ! -L '$Path' ]; then " +
        "echo FILE_ALREADY_ABSENT; " +
        "else test -f '$Path'; test ! -L '$Path'; " +
        "test ! -e '$destination'; test ! -L '$destination'; " +
        "mv '$Path' '$destination'; sync; " +
        "test ! -e '$Path'; test -f '$destination'; " +
        "test ! -L '$destination'; echo FILE_PRESERVED; fi"
    )
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'FILE_ALREADY_ABSENT' -and
            $output -notcontains 'FILE_PRESERVED') {
        throw "Device file preservation was not verified: $Path"
    }
}

function Get-DisplayBrightness {
    $lines = @(Invoke-Device 'cat /pps/services/backlight/display0/state')
    $brightnessText = $null
    foreach ($line in $lines) {
        if ($line -match '^CurrentBrightness:n:([0-9]+(?:\.[0-9]+)?)$') {
            $brightnessText = $Matches[1]
            break
        }
    }
    if ($null -eq $brightnessText) {
        throw 'Display brightness state is missing CurrentBrightness'
    }
    $brightness = 0.0
    if (-not [double]::TryParse($brightnessText,
            [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$brightness)) {
        throw "Display brightness is malformed: $brightnessText"
    }
    return $brightness
}

function Assert-DisplayAwake {
    $brightness = Get-DisplayBrightness
    if ($brightness -le 0.0) {
        throw 'Device display is off (CurrentBrightness=0); wake and unlock it before running A/B'
    }
    return $brightness
}

function Copy-FromDevice {
    param(
        [Parameter(Mandatory = $true)][string]$Remote,
        [Parameter(Mandatory = $true)][string]$Local
    )

    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $pscp -batch -scp -i $KeyPath "${target}:$Remote" $Local 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "PSCP download failed rc=$rc remote=$Remote output=$($output -join ' | ')"
    }
}

function Copy-ToDevice {
    param(
        [Parameter(Mandatory = $true)][string]$Local,
        [Parameter(Mandatory = $true)][string]$Remote
    )

    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $pscp -batch -scp -i $KeyPath $Local "${target}:$Remote" 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "PSCP upload failed rc=$rc local=$Local output=$($output -join ' | ')"
    }
}

function Get-DeviceSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    # The rooted BB10 image does not provide sha256sum. Read the exact file
    # through authenticated SCP and hash it with Windows' Get-FileHash. The
    # unique temporary file is removed on every success/failure path.
    $temporary = Join-Path $env:TEMP `
        "bb10browser44-device-sha-$([Guid]::NewGuid().ToString('N')).bin"
    try {
        Copy-FromDevice -Remote $Path -Local $temporary
        return (Get-FileHash -Algorithm SHA256 -LiteralPath $temporary).Hash.ToLowerInvariant()
    }
    finally {
        if (Test-Path -LiteralPath $temporary) {
            Remove-Item -Force -LiteralPath $temporary
        }
    }
}

function Get-RemoteTopLevelTxtNames {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $names = @()
    foreach ($name in @(Get-RemoteDirectoryNames -Directory $Directory)) {
        if (-not $name.EndsWith('.txt', [StringComparison]::Ordinal)) {
            continue
        }
        if ($name -notmatch '^[A-Za-z0-9_.-]+\.txt$') {
            throw "Unsafe/unexpected top-level knob filename returned by device: $name"
        }
        $probe = @(Invoke-Device `
            "if [ -f '$Directory/$name' ] && [ ! -L '$Directory/$name' ]; then echo TXT_FILE; else echo TXT_NOT_REGULAR; exit 77; fi")
        if ($probe.Count -ne 1 -or $probe[0].Trim() -cne 'TXT_FILE') {
            throw "Top-level .txt entry is not a regular file: $Directory/$name"
        }
        $names += $name
    }
    return @($names | Sort-Object -CaseSensitive)
}

function Get-RemoteDirectoryNames {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $marker = '__BB10_DIRECTORY_LIST_COMPLETE__'
    $lines = @(Invoke-Device `
        "set -e; test -d '$Directory'; test ! -L '$Directory'; LC_ALL=C ls -1a '$Directory'; echo '$marker'")
    if ($lines.Count -lt 1 -or $lines[-1].Trim() -cne $marker) {
        throw "Directory listing did not complete: $Directory"
    }
    $names = @()
    if ($lines.Count -gt 1) {
        foreach ($line in $lines[0..($lines.Count - 2)]) {
            $name = "$line"
            # QNX ls does not implement the expected POSIX -A behavior.
            # Enumerate with -a and remove only the two synthetic entries.
            if ($name -in @('.', '..')) {
                continue
            }
            if ([string]::IsNullOrWhiteSpace($name)) {
                continue
            }
            if ($name -notmatch '^[A-Za-z0-9._-]+$') {
                throw "Unsafe directory entry returned by device directory=$Directory name=$name"
            }
            $names += $name
        }
    }
    $sorted = @($names | Sort-Object -CaseSensitive -Unique)
    if ($sorted.Count -ne $names.Count) {
        throw "Duplicate directory entry returned by device: $Directory"
    }
    $caseFolded = @{}
    foreach ($name in $sorted) {
        $folded = $name.ToLowerInvariant()
        if ($caseFolded.ContainsKey($folded) -and
                $caseFolded[$folded] -cne $name) {
            throw "Case-colliding QNX knob names cannot be snapshotted on Windows: $($caseFolded[$folded]),$name"
        }
        $caseFolded[$folded] = $name
    }
    return $sorted
}

function Remove-RemoteOwnedDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [Parameter(Mandatory = $true)][string[]]$ExpectedNames
    )

    $expected = @($ExpectedNames | Sort-Object -CaseSensitive -Unique)
    if ($expected -notcontains '.owner') {
        throw "Owned directory contract is missing .owner: $Directory"
    }
    foreach ($name in $expected) {
        if ($name -notmatch '^[A-Za-z0-9._-]+$') {
            throw "Unsafe expected owned-directory name: $name"
        }
    }
    $actual = @(Get-RemoteDirectoryNames -Directory $Directory)
    if (($actual -join "`n") -cne ($expected -join "`n")) {
        throw "Owned directory content differs from its exact contract directory=$Directory expected=$($expected -join ',') actual=$($actual -join ',')"
    }
    $owner = ((Invoke-Device `
        "test -f '$Directory/.owner'; test ! -L '$Directory/.owner'; cat '$Directory/.owner'") -join '').Trim()
    if ($owner -cne $token) {
        throw "Owned directory token mismatch directory=$Directory owner=$owner"
    }
    if ($PreserveDeviceArtifacts) {
        $rootForPath = Get-RemotePreserveRoot -Path $Directory
        $leaf = @($Directory -split '/')[-1]
        if ($leaf -notmatch '^[A-Za-z0-9._-]+$') {
            throw "Unsafe owned-directory leaf for preservation: $leaf"
        }
        $destination = "$rootForPath/owned-$leaf"
        $output = @(Invoke-Device (
            "set -e; test -d '$rootForPath'; " +
            "test ! -L '$rootForPath'; " +
            "test ! -e '$destination'; test ! -L '$destination'; " +
            "mv '$Directory' '$destination'; sync; " +
            "test ! -e '$Directory'; test -d '$destination'; " +
            "test ! -L '$destination'; echo OWNED_DIRECTORY_PRESERVED"
        ))
        if ($output -notcontains 'OWNED_DIRECTORY_PRESERVED') {
            throw "Owned directory preservation was not verified: $Directory"
        }
        return
    }
    $commands = @(
        "set -e",
        "test -d '$Directory'",
        "test ! -L '$Directory'"
    )
    foreach ($name in $expected) {
        $commands += "test -f '$Directory/$name'"
        $commands += "test ! -L '$Directory/$name'"
    }
    foreach ($name in $expected) {
        $commands += "rm -f '$Directory/$name'"
    }
    $commands += "entries=`$(LC_ALL=C ls -1A '$Directory' || true)"
    $commands += "test -z `"`$entries`""
    $commands += "rm -r '$Directory'"
    $commands += "sync"
    $commands += "test ! -e '$Directory'"
    $commands += "test ! -L '$Directory'"
    $commands += "echo OWNED_DIRECTORY_REMOVED"
    $output = @(Invoke-Device ($commands -join '; '))
    if ($output -notcontains 'OWNED_DIRECTORY_REMOVED') {
        throw "Owned directory removal was not verified: $Directory"
    }
}

function Get-PidinRows {
    $rows = @()
    foreach ($line in (Invoke-Device 'pidin ar 2>/dev/null')) {
        if ($line -match '^\s*(\d+)\s+(\S+)') {
            $rows += [pscustomobject]@{
                Pid = [int]$Matches[1]
                Image = $Matches[2]
                Line = $line
            }
        }
    }
    return $rows
}

function Get-DNameProcesses {
    $prefix = "/apps/$DName/native/"
    return @(Get-PidinRows | Where-Object {
        $_.Image -eq $DName -or $_.Image.StartsWith($prefix,
            [StringComparison]::Ordinal)
    })
}

function Assert-NoSiblingBrowser {
    $targetPrefix = "/apps/$DName/native/"
    $siblings = @(Get-PidinRows | Where-Object {
        ($_.Image -match '^com\.example\.BB10Browser44') -or
        ($_.Image -match '^/apps/com\.example\.BB10Browser44')
    } | Where-Object {
        $_.Image -ne $DName -and
        -not $_.Image.StartsWith($targetPrefix, [StringComparison]::Ordinal)
    })
    if ($siblings.Count -gt 0) {
        throw "Another BB10Browser44 package is running. The harness will not kill it: $($siblings.Line -join ' | ')"
    }
}

function Stop-DNameProcesses {
    $processes = @(Get-DNameProcesses)
    if ($processes.Count -eq 0) { return }

    $entryProcesses = @($processes | Where-Object { $_.Image -eq $DName })
    if ($entryProcesses.Count -eq 0) {
        throw "Orphaned dname children found; refusing an abrupt stop that can leak a KGSL context: $($processes.Line -join ' | ')"
    }
    foreach ($process in $entryProcesses) {
        Invoke-Device "kill -TERM $($process.Pid) >/dev/null 2>&1" -AllowFailure | Out-Null
    }

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 250
        $remaining = @(Get-DNameProcesses)
    } while ($remaining.Count -gt 0 -and
        $watch.Elapsed.TotalSeconds -lt 15)
    $watch.Stop()
    if ($remaining.Count -gt 0) {
        throw "Graceful dname cleanup timed out after 15s; refusing forced termination because BB10 KGSL retains orphaned EGL contexts: $($remaining.Line -join ' | ')"
    }
}

function Acquire-DeviceLock {
    $command = if ($PreserveDeviceArtifacts) {
        "set -e; if ! mkdir '$remoteLock' 2>/dev/null; then echo LOCK_BUSY; cat '$remoteLock/owner' 2>/dev/null; exit 73; fi; test ! -L '$remoteLock'; if ! echo '$token' > '$remoteLock/owner'; then echo LOCK_OWNER_WRITE_FAILED; exit 75; fi; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; sync; echo LOCK_ACQUIRED"
    } else {
        "set -e; if ! mkdir '$remoteLock' 2>/dev/null; then echo LOCK_BUSY; cat '$remoteLock/owner' 2>/dev/null; exit 73; fi; test ! -L '$remoteLock'; if ! echo '$token' > '$remoteLock/owner'; then rm -f '$remoteLock/owner'; entries=`$(LC_ALL=C ls -1A '$remoteLock' || true); test -z `"`$entries`"; rm -r '$remoteLock'; exit 75; fi; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; sync; echo LOCK_ACQUIRED"
    }
    $output = Invoke-Device $command
    if ($output -notcontains 'LOCK_ACQUIRED') {
        throw "Device lock did not confirm acquisition: $($output -join ' | ')"
    }
}

function Release-DeviceLock {
    $command = if ($PreserveDeviceArtifacts) {
        $preservedLock = "$remoteVarPreserve/owned-lock"
        "set -e; if [ ! -e '$remoteVarPreserve' ]; then test ! -L '$remoteVarPreserve'; mkdir '$remoteVarPreserve'; echo '$token' > '$remoteVarPreserve/.owner'; fi; test -d '$remoteVarPreserve'; test ! -L '$remoteVarPreserve'; test -f '$remoteVarPreserve/.owner'; test ! -L '$remoteVarPreserve/.owner'; preserve_owner=`$(cat '$remoteVarPreserve/.owner'); test `"`$preserve_owner`" = '$token'; test -d '$remoteLock'; test ! -L '$remoteLock'; entries=`$(LC_ALL=C ls -1A '$remoteLock'); test `"`$entries`" = 'owner'; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; owner=`$(cat '$remoteLock/owner'); if [ `"`$owner`" != '$token' ]; then echo LOCK_OWNER_MISMATCH:`$owner; exit 74; fi; test ! -e '$preservedLock'; test ! -L '$preservedLock'; mv '$remoteLock' '$preservedLock'; sync; test ! -e '$remoteLock'; test -d '$preservedLock'; test ! -L '$preservedLock'; echo LOCK_RELEASED"
    } else {
        "set -e; test -d '$remoteLock'; test ! -L '$remoteLock'; entries=`$(LC_ALL=C ls -1A '$remoteLock'); test `"`$entries`" = 'owner'; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; owner=`$(cat '$remoteLock/owner'); if [ `"`$owner`" != '$token' ]; then echo LOCK_OWNER_MISMATCH:`$owner; exit 74; fi; rm -f '$remoteLock/owner'; entries=`$(LC_ALL=C ls -1A '$remoteLock' || true); test -z `"`$entries`"; rm -r '$remoteLock'; sync; test ! -e '$remoteLock'; test ! -L '$remoteLock'; echo LOCK_RELEASED"
    }
    $output = Invoke-Device $command
    if ($output -notcontains 'LOCK_RELEASED') {
        throw "Device lock did not confirm release: $($output -join ' | ')"
    }
}

function Get-DeviceLockOwnershipState {
    $command = "if [ ! -e '$remoteLock' ] && [ ! -L '$remoteLock' ]; then echo ABSENT; elif [ -L '$remoteLock' ] || [ ! -d '$remoteLock' ]; then echo FOREIGN_UNSAFE; else entries=`$(LC_ALL=C ls -1A '$remoteLock'); if [ `"`$entries`" = 'owner' ] && [ -f '$remoteLock/owner' ] && [ ! -L '$remoteLock/owner' ]; then owner=`$(cat '$remoteLock/owner'); if [ `"`$owner`" = '$token' ]; then echo OWNED_EXACT; else echo FOREIGN_OWNER; fi; else echo FOREIGN_CONTENT; fi; fi"
    $output = @(Invoke-Device $command)
    if ($output.Count -ne 1 -or
            $output[0].Trim() -notin @(
                'ABSENT',
                'OWNED_EXACT',
                'FOREIGN_OWNER',
                'FOREIGN_CONTENT',
                'FOREIGN_UNSAFE'
            )) {
        throw 'Could not classify the interaction A/B device lock state'
    }
    return $output[0].Trim()
}

function Remove-OwnedDeviceLockFragment {
    $command = if ($PreserveDeviceArtifacts) {
        $preservedLock = "$remoteVarPreserve/owned-lock-fragment"
        "set -e; if [ ! -e '$remoteVarPreserve' ]; then test ! -L '$remoteVarPreserve'; mkdir '$remoteVarPreserve'; echo '$token' > '$remoteVarPreserve/.owner'; fi; test -d '$remoteVarPreserve'; test ! -L '$remoteVarPreserve'; test -d '$remoteLock'; test ! -L '$remoteLock'; entries=`$(LC_ALL=C ls -1A '$remoteLock'); test `"`$entries`" = 'owner'; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; owner=`$(cat '$remoteLock/owner'); test `"`$owner`" = '$token'; test ! -e '$preservedLock'; test ! -L '$preservedLock'; mv '$remoteLock' '$preservedLock'; sync; test ! -e '$remoteLock'; test -d '$preservedLock'; echo LOCK_FRAGMENT_RELEASED"
    } else {
        "set -e; test -d '$remoteLock'; test ! -L '$remoteLock'; entries=`$(LC_ALL=C ls -1A '$remoteLock'); test `"`$entries`" = 'owner'; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; owner=`$(cat '$remoteLock/owner'); test `"`$owner`" = '$token'; rm -f '$remoteLock/owner'; entries=`$(LC_ALL=C ls -1A '$remoteLock' || true); test -z `"`$entries`"; rm -r '$remoteLock'; sync; test ! -e '$remoteLock'; test ! -L '$remoteLock'; echo LOCK_FRAGMENT_RELEASED"
    }
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'LOCK_FRAGMENT_RELEASED') {
        throw 'Owned interaction A/B device lock fragment release was not verified'
    }
}

function Reconcile-UnconfirmedDeviceLockAcquisition {
    $state = Get-DeviceLockOwnershipState
    if ($state -ceq 'OWNED_EXACT') {
        Remove-OwnedDeviceLockFragment
    }
    $remainingState = Get-DeviceLockOwnershipState
    if ($remainingState -cne 'ABSENT') {
        throw "Device lock acquisition remains unresolved; no foreign or incomplete lock was removed: $remainingState"
    }
    $script:lockAcquisitionReconciled = $true
}

function Wait-AppPid {
    param([ValidateRange(1, 60)][int]$TimeoutSeconds = 20)

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $apps = @(Get-DNameProcesses | Where-Object { $_.Image -eq $DName })
        if ($apps.Count -eq 1) {
            $watch.Stop()
            return $apps[0].Pid
        }
        if ($apps.Count -gt 1) {
            throw "More than one app entry process exists for dname=$DName"
        }
        Start-Sleep -Milliseconds 400
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    throw "App entry process did not launch within $TimeoutSeconds seconds: $DName"
}

function Wait-RemoteFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [ValidateRange(1, 120)][int]$TimeoutSeconds = 30,
        [ValidateRange(0, 2147483647)][int]$AppProcessId = 0
    )

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $probeCommand = if ($AppProcessId -gt 0) {
            "if [ ! -d '/proc/$AppProcessId' ]; then echo APP_GONE:$AppProcessId; " +
                "elif test -f '$Path'; then echo FILE_READY; fi"
        }
        else {
            "test -f '$Path' && echo FILE_READY"
        }
        $probe = Invoke-Device $probeCommand -AllowFailure
        if ($AppProcessId -gt 0 -and
                $probe -contains "APP_GONE:$AppProcessId") {
            $watch.Stop()
            throw "App entry process exited before remote file was created: pid=$AppProcessId path=$Path"
        }
        if ($probe -contains 'FILE_READY') {
            $watch.Stop()
            return
        }
        Start-Sleep -Milliseconds 300
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    throw "Remote file was not created within $TimeoutSeconds seconds: $Path"
}

function Remove-RemoteFileVerified {
    param([Parameter(Mandatory = $true)][string]$Path)

    if ($PreserveDeviceArtifacts) {
        Preserve-RemoteFileIfPresent -Path $Path
        return
    }
    $output = Invoke-Device "if rm -f '$Path' && test ! -e '$Path'; then echo FILE_ABSENT; else echo FILE_REMOVE_FAILED; exit 75; fi"
    if ($output -notcontains 'FILE_ABSENT') {
        throw "Remote file removal was not verified: $Path output=$($output -join ' | ')"
    }
}

function Assert-AppPidAlive {
    param([Parameter(Mandatory = $true)][int]$AppProcessId)

    $matches = @(Get-DNameProcesses | Where-Object {
        [int]$_.Pid -eq $AppProcessId -and $_.Image -eq $DName
    })
    if ($matches.Count -ne 1) {
        throw "App entry process is no longer alive after startup measurement: dname=$DName pid=$AppProcessId"
    }
}

function Get-PidAwareTimingLines {
    param([Parameter(Mandatory = $true)][int]$AppProcessId)

    $marker = "APP_GONE:$AppProcessId"
    $command = "if [ ! -d '/proc/$AppProcessId' ]; then echo '$marker'; " +
        "else cat '$remoteTiming'; fi"
    $lines = @(Invoke-Device $command -AllowFailure)
    if ($lines -contains $marker) {
        throw "App entry process exited during startup measurement: pid=$AppProcessId"
    }
    return $lines
}

function Save-AppMapInfo {
    param(
        [Parameter(Mandatory = $true)][int]$AppProcessId,
        [Parameter(Mandatory = $true)][string]$Path
    )

    $lines = @(Invoke-Device "pidin -p $AppProcessId map 2>/dev/null" -AllowFailure)
    if ($lines.Count -eq 0) {
        $lines = @("MAPINFO_UNAVAILABLE pid=$AppProcessId")
    }
    [IO.File]::WriteAllLines($Path, [string[]]$lines, $utf8NoBom)
}

function Save-StartupFailureDiagnostics {
    param(
        [Parameter(Mandatory = $true)][int]$AppProcessId,
        [Parameter(Mandatory = $true)][string]$RunDirectory,
        [Parameter(Mandatory = $true)][int]$Attempt
    )

    $pidLabel = if ($AppProcessId -gt 0) { "$AppProcessId" } else { 'unobserved' }
    $prefix = Join-Path $RunDirectory `
        ("attempt-{0:D2}-pid-{1}" -f $Attempt, $pidLabel)
    try {
        $slogLines = @()
        if ($AppProcessId -gt 0) {
            $slogPath = "/dev/shmem/slogger2/$DName.$AppProcessId"
            $slogLines = @(Invoke-Device `
                "slog2info -S -l '$slogPath' 2>/dev/null" -AllowFailure)
            if ($slogLines.Count -eq 0) {
                $slogLines = @("SLOG_UNAVAILABLE path=$slogPath")
            }
        }
        else {
            $slogLines = @('SLOG_UNAVAILABLE pid=unobserved')
        }
        [IO.File]::WriteAllLines("${prefix}-slog.txt",
            [string[]]$slogLines, $utf8NoBom)
    }
    catch {
        Write-Warning "Could not save startup slog diagnostics pid=$pidLabel error=$($_.Exception.Message)"
    }

    try {
        $debugLines = @(Invoke-Device `
            "tail -n 200 '$remoteDebugLog' 2>/dev/null" -AllowFailure)
        if ($debugLines.Count -eq 0) {
            $debugLines = @("DEBUG_TAIL_UNAVAILABLE path=$remoteDebugLog")
        }
        [IO.File]::WriteAllLines("${prefix}-debug-tail.txt",
            [string[]]$debugLines, $utf8NoBom)
    }
    catch {
        Write-Warning "Could not save startup debug diagnostics pid=$pidLabel error=$($_.Exception.Message)"
    }
}

function Set-ConfigValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Value
    )

    if ($Name -notmatch '^[A-Za-z0-9_.-]+$') {
        throw "Invalid setting key: $Name"
    }
    if ([string]::IsNullOrWhiteSpace($Value) -or $Value -match '[\r\n]') {
        throw "Invalid setting value for $Name"
    }
    $lines = @([IO.File]::ReadAllLines($Path))
    $pattern = '^\s*' + [Regex]::Escape($Name) + '\s*='
    $found = $false
    for ($index = 0; $index -lt $lines.Count; $index++) {
        if ($lines[$index] -match $pattern) {
            $lines[$index] = "$Name=$Value"
            $found = $true
        }
    }
    if (-not $found) { $lines += "$Name=$Value" }
    [IO.File]::WriteAllLines($Path, [string[]]$lines, $utf8NoBom)
}

function Remove-ConfigValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name
    )

    $pattern = '^\s*' + [Regex]::Escape($Name) + '\s*='
    $lines = @([IO.File]::ReadAllLines($Path) | Where-Object { $_ -notmatch $pattern })
    [IO.File]::WriteAllLines($Path, [string[]]$lines, $utf8NoBom)
}

function Set-OrRemoveConfigValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Value
    )

    if ($Value -ieq 'default') {
        Remove-ConfigValue -Path $Path -Name $Name
    }
    else {
        Set-ConfigValue -Path $Path -Name $Name -Value $Value
    }
}

function Set-CommonMeasurementProfile {
    param([Parameter(Mandatory = $true)][string]$Path)

    # Only the sparse interaction and startup timing streams remain enabled.
    # They are RAM-backed. Heavy DOM, waterfall, per-frame, IPC, network, JSC,
    # GL, memory-pressure and startup-smoke diagnostics are forced off equally
    # in A and B, so they cannot become a hidden second experimental variable.
    $interactionMetricsValue = if ($StartupOnly -or $KeyboardTypingPhase) {
        'off'
    } else {
        'on'
    }
    $values = [ordered]@{
        'interaction-scheduling' = 'on'
        'interaction-metrics' = $interactionMetricsValue
        'startup-timing' = 'on'
        'test-auto-start-url' = 'on'
        'child-log-dir' = '/dev/shmem'
        'keep-awake' = 'on'
        'app-diagnostics' = 'off'
        'performance-probe' = 'off'
        'dom-probe' = 'off'
        'diagnostic-trace' = 'off'
        'network-trace' = 'off'
        'webkit-ipc-trace' = 'off'
        'memory-pressure-trace' = 'off'
        'jsc-compile-report' = 'off'
        'startup-smoke' = 'off'
        'nettle-benchmark' = 'off'
        'gl-repro' = 'off'
    }
    foreach ($entry in $values.GetEnumerator()) {
        Set-ConfigValue -Path $Path -Name $entry.Key -Value $entry.Value
    }
    if ($PackagedKeyboardFixture) {
        Set-ConfigValue -Path $Path -Name 'start-url' `
            -Value $packagedKeyboardUri
    }
}

function Add-E1CandidateOverrides {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$Vector,
        [Parameter(Mandatory = $true)]
        [ValidateSet('N1', 'N2', 'N3', 'N4', 'T1', 'T2')]
        [string]$Candidate
    )

    switch ($Candidate) {
        'N1' {
            # Use the engine's bounded maxima. The device has RAM headroom and
            # the isolated run decides whether fewer repeated parses outweigh
            # the additional cache footprint.
            $Vector['style-dedup-cache-entries'] = '4096'
            $Vector['selector-query-cache-entries'] = '2048'
        }
        'N2' {
            $Vector['dom-cache-preserve-hits'] = 'on'
        }
        'N3' {
            $Vector['loading-style-frame-coalesce'] = 'on'
        }
        'N4' {
            $Vector['webprocess-allocator'] = 'mimalloc'
            # Collection remains fixed off in both variants. This keeps the
            # allocator selector as the only changed runtime policy.
            $Vector['mimalloc-collect'] = 'off'
        }
        'T1' {
            $Vector['keyboard-priority'] = 'on'
        }
        'T2' {
            # T2 is incremental over the T1 core so the A/B changes only the
            # visible-paint and immediate-render policies.
            Add-E1CandidateOverrides -Vector $Vector -Candidate T1
            $Vector['keyboard-visible-paint'] = 'on'
            $Vector['keyboard-force-render'] = 'on'
        }
    }
}

function Get-E1VariantVector {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('A', 'B')]
        [string]$Variant
    )

    $vector = [ordered]@{}
    foreach ($entry in $e1BaselineVector.GetEnumerator()) {
        $vector[$entry.Key] = $entry.Value
    }

    switch ($E1Experiment) {
        'N1' {
            if ($Variant -eq 'B') {
                Add-E1CandidateOverrides -Vector $vector -Candidate N1
            }
        }
        'N2' {
            if ($Variant -eq 'B') {
                Add-E1CandidateOverrides -Vector $vector -Candidate N2
            }
        }
        'N3' {
            if ($Variant -eq 'B') {
                Add-E1CandidateOverrides -Vector $vector -Candidate N3
            }
        }
        'N4' {
            if ($Variant -eq 'B') {
                Add-E1CandidateOverrides -Vector $vector -Candidate N4
            }
        }
        'T1' {
            if ($Variant -eq 'B') {
                Add-E1CandidateOverrides -Vector $vector -Candidate T1
            }
        }
        'T2' {
            Add-E1CandidateOverrides -Vector $vector -Candidate T1
            if ($Variant -eq 'B') {
                Add-E1CandidateOverrides -Vector $vector -Candidate T2
            }
        }
        'C1' {
            if ($Variant -eq 'B') {
                foreach ($winner in $e1EffectiveWinners) {
                    Add-E1CandidateOverrides -Vector $vector `
                        -Candidate $winner
                }
            }
        }
        default {
            throw "Unknown E1 experiment: $E1Experiment"
        }
    }
    # The RAM-only observation channel is identical in both physical-keyboard
    # variants. It records input-to-swap without enabling functional priority,
    # visible-paint, or forced-render behavior in the baseline.
    if ($KeyboardTypingPhase) {
        $vector['keyboard-metrics'] = 'on'
    }
    return $vector
}

function Set-E1VariantProfile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]
        [ValidateSet('A', 'B')]
        [string]$Variant
    )

    # Write every E1 control into both files. No inherited packaged/shared
    # value is allowed to become an accidental second variable.
    $vector = Get-E1VariantVector -Variant $Variant
    foreach ($entry in $vector.GetEnumerator()) {
        Set-ConfigValue -Path $Path -Name $entry.Key -Value $entry.Value
    }
    return $vector
}

function Assert-E1VariantProfile {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)]
        [ValidateSet('A', 'B')]
        [string]$Variant
    )

    $actual = Get-ConfigMap -Path $Path
    $expectedVector = Get-E1VariantVector -Variant $Variant
    foreach ($entry in $expectedVector.GetEnumerator()) {
        if (-not $actual.ContainsKey($entry.Key) -or
                $actual[$entry.Key] -cne $entry.Value) {
            $actualValue = if ($actual.ContainsKey($entry.Key)) {
                $actual[$entry.Key]
            } else {
                '<missing>'
            }
            throw "Incomplete E1 vector variant=$Variant key=$($entry.Key) expected=$($entry.Value) actual=$actualValue"
        }
    }
}

function Get-E1ExpectedDifferenceKeys {
    $keys = switch ($E1Experiment) {
        'N1' {
            @('style-dedup-cache-entries',
                'selector-query-cache-entries')
        }
        'N2' { @('dom-cache-preserve-hits') }
        'N3' { @('loading-style-frame-coalesce') }
        'N4' { @('webprocess-allocator') }
        'T1' { @('keyboard-priority') }
        'T2' { @('keyboard-visible-paint', 'keyboard-force-render') }
        'C1' {
            $combined = @()
            foreach ($winner in $e1EffectiveWinners) {
                $winnerKeys = switch ($winner) {
                    'N1' {
                        @('style-dedup-cache-entries',
                            'selector-query-cache-entries')
                    }
                    'N2' { @('dom-cache-preserve-hits') }
                    'N3' { @('loading-style-frame-coalesce') }
                    'N4' { @('webprocess-allocator') }
                    'T1' { @('keyboard-priority') }
                    'T2' {
                        @('keyboard-visible-paint',
                            'keyboard-force-render')
                    }
                }
                $combined += @($winnerKeys)
            }
            @($combined | Sort-Object -Unique)
        }
    }
    return @($keys | Sort-Object -Unique)
}

function Set-ExperimentValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Value
    )

    $trimmed = $Value.Trim().ToLowerInvariant()
    switch ($effectiveExperiment) {
        'prefault-libs' {
            if ($trimmed -notin @('on', 'off', 'default')) {
                throw "prefault-libs value must be on, off, or default: $Value"
            }
            Set-OrRemoveConfigValue -Path $Path -Name 'prefault-libs' -Value $trimmed
        }
        'connection-limits' {
            if ($trimmed -eq 'default') {
                Remove-ConfigValue -Path $Path -Name 'max-connections-per-host'
                Remove-ConfigValue -Path $Path -Name 'max-connections-total'
                return
            }
            if ($trimmed -notmatch '^(\d+)\s*[,/:]\s*(\d+)$') {
                throw "connection-limits value must be default or HOST,TOTAL: $Value"
            }
            $perHost = [int]$Matches[1]
            $total = [int]$Matches[2]
            if ($perHost -lt 1 -or $perHost -gt 32 -or
                    $total -lt 8 -or $total -gt 128 -or $total -lt $perHost) {
                throw "Invalid connection limits host=$perHost total=$total"
            }
            Set-ConfigValue -Path $Path -Name 'max-connections-per-host' -Value "$perHost"
            Set-ConfigValue -Path $Path -Name 'max-connections-total' -Value "$total"
        }
        'ram-cache' {
            if ($trimmed -eq 'default') {
                Remove-ConfigValue -Path $Path -Name 'memory-resource-cache-mb'
                return
            }
            $parsed = 0
            if (-not [int]::TryParse($trimmed, [ref]$parsed) -or
                    $parsed -lt 0 -or $parsed -gt 128) {
                throw "ram-cache value must be default or an integer from 0 through 128: $Value"
            }
            Set-ConfigValue -Path $Path -Name 'memory-resource-cache-mb' -Value "$parsed"
        }
        'dns-prefetch' {
            if ($trimmed -notin @('on', 'off', 'naver', 'default')) {
                throw "dns-prefetch value must be on, off, naver, or default: $Value"
            }
            Set-OrRemoveConfigValue -Path $Path -Name 'dns-prefetch' -Value $trimmed
        }
        'preconnect' {
            if ($trimmed -notin @('on', 'off', 'naver', 'default')) {
                throw "preconnect value must be on, off, naver, or default: $Value"
            }
            Set-OrRemoveConfigValue -Path $Path -Name 'preconnect' -Value $trimmed
        }
    }
}

function Get-CanonicalExperimentValue {
    param([Parameter(Mandatory = $true)][string]$Value)

    $trimmed = $Value.Trim().ToLowerInvariant()
    if ($isE1Experiment) {
        return $trimmed
    }
    switch ($effectiveExperiment) {
        'prefault-libs' {
            if ($trimmed -notin @('on', 'off', 'default')) {
                throw "prefault-libs value must be on, off, or default: $Value"
            }
            # The app's absent-key default is enabled.
            return $(if ($trimmed -eq 'off') { 'off' } else { 'on' })
        }
        'connection-limits' {
            if ($trimmed -eq 'default') { return 'default' }
            if ($trimmed -notmatch '^(\d+)\s*[,/:]\s*(\d+)$') {
                throw "connection-limits value must be default or HOST,TOTAL: $Value"
            }
            $perHost = [int]$Matches[1]
            $total = [int]$Matches[2]
            if ($perHost -lt 1 -or $perHost -gt 32 -or
                    $total -lt 8 -or $total -gt 128 -or $total -lt $perHost) {
                throw "Invalid connection limits host=$perHost total=$total"
            }
            return "$perHost,$total"
        }
        'ram-cache' {
            if ($trimmed -eq 'default') { return 'default' }
            $parsed = 0
            if (-not [int]::TryParse($trimmed, [ref]$parsed) -or
                    $parsed -lt 0 -or $parsed -gt 128) {
                throw "ram-cache value must be default or an integer from 0 through 128: $Value"
            }
            return "$parsed"
        }
        'dns-prefetch' {
            if ($trimmed -notin @('on', 'off', 'naver', 'default')) {
                throw "dns-prefetch value must be on, off, naver, or default: $Value"
            }
            # B157 gives "on" a distinct meaning: retain the measured Naver
            # host prefetch and additionally enable WebKit link DNS
            # speculation. Keep it distinct from the Naver-only baseline so
            # the harness cannot reject or mislabel that A/B.
            return $(if ($trimmed -in @('on', 'naver')) { $trimmed } else { 'off' })
        }
        'preconnect' {
            if ($trimmed -notin @('on', 'off', 'naver', 'default')) {
                throw "preconnect value must be on, off, naver, or default: $Value"
            }
            return $(if ($trimmed -in @('on', 'naver')) { 'naver' } else { 'off' })
        }
    }
    throw "Unknown experiment: $effectiveExperiment"
}

function Get-ConfigMap {
    param([Parameter(Mandatory = $true)][string]$Path)

    $map = @{}
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith('#') -or
                $trimmed.StartsWith(';')) { continue }
        if ($trimmed -notmatch '^([A-Za-z0-9_.-]+)=(.*)$') {
            throw "Invalid consolidated settings line in $Path`: $line"
        }
        $map[$Matches[1]] = $Matches[2].Trim()
    }
    return $map
}

function Assert-OneVariableDifference {
    param(
        [Parameter(Mandatory = $true)][string]$APath,
        [Parameter(Mandatory = $true)][string]$BPath
    )

    $allowed = if ($isE1Experiment) {
        @(Get-E1ExpectedDifferenceKeys)
    } else {
        @(switch ($effectiveExperiment) {
            'prefault-libs' { @('prefault-libs') }
            'connection-limits' {
                @('max-connections-per-host', 'max-connections-total')
            }
            'ram-cache' { @('memory-resource-cache-mb') }
            'dns-prefetch' { @('dns-prefetch') }
            'preconnect' { @('preconnect') }
        })
    }
    $a = Get-ConfigMap $APath
    $b = Get-ConfigMap $BPath
    $keys = @((@($a.Keys) + @($b.Keys)) | Sort-Object -Unique)
    $different = @()
    foreach ($key in $keys) {
        $aPresent = $a.ContainsKey($key)
        $bPresent = $b.ContainsKey($key)
        if ($aPresent -ne $bPresent -or
                ($aPresent -and $a[$key] -cne $b[$key])) {
            $different += $key
        }
    }
    $unexpected = @($different | Where-Object { $_ -notin $allowed })
    if ($unexpected.Count -gt 0) {
        throw "A/B profiles differ outside experiment=$effectiveExperiment`: $($unexpected -join ',')"
    }
    if ($different.Count -eq 0) {
        throw 'AValue and BValue produce identical effective settings'
    }
    if ($isE1Experiment) {
        $missing = @($allowed | Where-Object { $_ -notin $different })
        if ($missing.Count -gt 0) {
            throw "E1 A/B profiles do not differ on every declared key experiment=$E1Experiment missing=$($missing -join ',')"
        }
    }
    return $different
}

function Apply-VariantSettings {
    param([Parameter(Mandatory = $true)][ValidateSet('A', 'B')][string]$Variant)

    $local = $variantFiles[$Variant]
    $remoteNew = "$remoteSharedSettings.new-$token"
    Copy-ToDevice -Local $local -Remote $remoteNew
    if ($PreserveDeviceArtifacts) {
        $script:settingsPublishOrdinal++
        $previous = "{0}/settings-before-publish-{1:D3}.conf" -f
            $remoteSharedPreserve, $script:settingsPublishOrdinal
        $command = (
            "set -e; test -d '$remoteSharedPreserve'; " +
            "test ! -L '$remoteSharedPreserve'; " +
            "test -f '$remoteNew'; test ! -L '$remoteNew'; " +
            "chmod 644 '$remoteNew'; " +
            "if [ -e '$remoteSharedSettings' ] || " +
            "[ -L '$remoteSharedSettings' ]; then " +
            "test -f '$remoteSharedSettings'; " +
            "test ! -L '$remoteSharedSettings'; " +
            "test ! -e '$previous'; test ! -L '$previous'; " +
            "mv '$remoteSharedSettings' '$previous'; fi; " +
            "test ! -e '$remoteSharedSettings'; " +
            "test ! -L '$remoteSharedSettings'; " +
            "mv '$remoteNew' '$remoteSharedSettings'; sync"
        )
        Invoke-Device $command | Out-Null
    }
    else {
        Invoke-Device "set -e; chmod 644 '$remoteNew'; mv '$remoteNew' '$remoteSharedSettings'; sync" | Out-Null
    }
    $localHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $local).Hash.ToLowerInvariant()
    $deviceHash = Get-DeviceSha256 $remoteSharedSettings
    if ($localHash -ne $deviceHash) {
        throw "Applied variant settings hash mismatch variant=$Variant local=$localHash device=$deviceHash"
    }
    return $localHash
}

function Append-MetricMarker {
    param(
        [Parameter(Mandatory = $true)][string]$MetricPath,
        [Parameter(Mandatory = $true)][ValidateSet('begin', 'end')][string]$Edge,
        [Parameter(Mandatory = $true)]
        [ValidateSet('loading-vertical', 'loaded-vertical', 'trackpad', 'horizontal')]
        [string]$Phase,
        [Parameter(Mandatory = $true)][int]$RunNumber,
        [Parameter(Mandatory = $true)][ValidateSet('A', 'B')][string]$Variant
    )

    $line = "HARNESS_PHASE edge=$Edge name=$Phase run=$RunNumber variant=$Variant"
    Invoke-Device "echo '$line' >> '$MetricPath'" | Out-Null
}

function Get-MetricFields {
    param([Parameter(Mandatory = $true)][string]$Line)

    $fields = @{}
    foreach ($match in [Regex]::Matches($Line,
            '([A-Za-z_][A-Za-z0-9_]*)=([^\s]+)')) {
        $fields[$match.Groups[1].Value] = $match.Groups[2].Value
    }
    return $fields
}

function Get-PhaseGestureResult {
    param(
        [Parameter(Mandatory = $true)][string[]]$Lines,
        [Parameter(Mandatory = $true)]
        [ValidateSet('loading-vertical', 'loaded-vertical', 'trackpad', 'horizontal')]
        [string]$Phase,
        [switch]$RequireClosed
    )

    $requirements = @{
        'loading-vertical' = @{ Kind = 1; Loading = 1; Present = 1 }
        'loaded-vertical' = @{ Kind = 1; Loading = 0; Present = 1 }
        'trackpad' = @{ Kind = 2; Loading = 0; Present = 1 }
        'horizontal' = @{ Kind = 1; Loading = 0; Present = 0 }
    }
    $records = @{}
    $inside = $false
    $beginCount = 0
    $endCount = 0
    foreach ($line in $Lines) {
        if ($line -match '^HARNESS_PHASE edge=begin name=([a-z-]+) ') {
            if ($Matches[1] -eq $Phase) {
                if ($inside -or $beginCount -gt 0) {
                    throw "Duplicate/nested phase begin: $Phase"
                }
                $inside = $true
                $beginCount++
            }
            continue
        }
        if ($line -match '^HARNESS_PHASE edge=end name=([a-z-]+) ') {
            if ($Matches[1] -eq $Phase) {
                if (-not $inside) { throw "Phase end without begin: $Phase" }
                $inside = $false
                $endCount++
            }
            continue
        }
        if (-not $inside -or
                $line -notmatch '\b(APP_INPUT|APP_DISPATCH|APP_SUMMARY)\b') {
            continue
        }
        $recordName = $Matches[1]
        $fields = Get-MetricFields -Line $line
        $sequence = 0
        if (-not $fields.ContainsKey('seq') -or
                -not [int]::TryParse($fields.seq, [ref]$sequence) -or
                $sequence -le 0) {
            throw "Malformed $recordName sequence inside phase=$Phase"
        }
        if (-not $records.ContainsKey($sequence)) { $records[$sequence] = @{} }
        if ($records[$sequence].ContainsKey($recordName)) {
            throw "Duplicate $recordName seq=$sequence inside phase=$Phase"
        }
        $records[$sequence][$recordName] = $fields
    }
    if ($beginCount -ne 1) { throw "Missing phase begin marker: $Phase" }
    if ($RequireClosed -and ($inside -or $endCount -ne 1)) {
        throw "Phase did not close exactly once: $Phase"
    }
    if (-not $RequireClosed -and $endCount -gt 0) {
        throw "Phase closed before live completion check: $Phase"
    }

    $requirement = $requirements[$Phase]
    $qualified = @()
    foreach ($sequence in @($records.Keys | Sort-Object)) {
        $set = $records[$sequence]
        if (-not $set.ContainsKey('APP_INPUT') -or
                -not $set.ContainsKey('APP_DISPATCH') -or
                -not $set.ContainsKey('APP_SUMMARY')) { continue }
        $input = $set.APP_INPUT
        $dispatch = $set.APP_DISPATCH
        $summary = $set.APP_SUMMARY
        $requiredFields = @(
            @($input, @('kind', 'loading', 'input_ms')),
            @($dispatch, @('kind', 'present_expected', 'dispatch_ms')),
            @($summary, @('kind', 'present_expected', 'move_ms', 'axis_ms',
                    'dispatch_ms', 'dispatch_return_ms', 'end_ms', 'reason'))
        )
        $missing = $false
        foreach ($entry in $requiredFields) {
            foreach ($field in $entry[1]) {
                if (-not $entry[0].ContainsKey($field)) { $missing = $true }
            }
        }
        if ($missing) { continue }
        $inputKind = [int]$input.kind
        $inputLoading = [int]$input.loading
        $dispatchKind = [int]$dispatch.kind
        $summaryKind = [int]$summary.kind
        $dispatchPresent = [int]$dispatch.present_expected
        $summaryPresent = [int]$summary.present_expected
        $inputMs = [long]$input.input_ms
        $moveMs = [long]$summary.move_ms
        $axisMs = [long]$summary.axis_ms
        $dispatchMs = [long]$summary.dispatch_ms
        $dispatchReturnMs = [long]$summary.dispatch_return_ms
        $endMs = [long]$summary.end_ms
        if ($inputKind -eq $requirement.Kind -and
                $dispatchKind -eq $requirement.Kind -and
                $summaryKind -eq $requirement.Kind -and
                $inputLoading -eq $requirement.Loading -and
                $dispatchPresent -eq $requirement.Present -and
                $summaryPresent -eq $requirement.Present -and
                $moveMs -ge $inputMs -and $moveMs -gt 0 -and
                $axisMs -ge $inputMs -and $axisMs -gt 0 -and
                $dispatchMs -ge $inputMs -and $dispatchMs -gt 0 -and
                $dispatchReturnMs -ge $dispatchMs -and
                $endMs -ge $dispatchReturnMs -and
                $summary.reason -eq 'settled') {
            $qualified += [int]$sequence
        }
    }
    return [pscustomobject]@{
        Count = $qualified.Count
        Sequences = $qualified
        Closed = (-not $inside -and $endCount -eq 1)
    }
}

function Wait-PhaseGestureCompletion {
    param(
        [Parameter(Mandatory = $true)][string]$MetricPath,
        [Parameter(Mandatory = $true)]
        [ValidateSet('loading-vertical', 'loaded-vertical', 'trackpad', 'horizontal')]
        [string]$Phase,
        [Parameter(Mandatory = $true)][int]$RequiredCount,
        [ValidateRange(1, 30)][int]$TimeoutSeconds = 8
    )

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = @(Invoke-Device "cat '$MetricPath'")
        $result = Get-PhaseGestureResult -Lines $lines -Phase $Phase
        if ($result.Count -ge $RequiredCount) {
            $watch.Stop()
            return $result
        }
        Start-Sleep -Milliseconds 250
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    return $result
}

function Invoke-GesturePhase {
    param(
        [Parameter(Mandatory = $true)][string]$MetricPath,
        [Parameter(Mandatory = $true)]
        [ValidateSet('loading-vertical', 'loaded-vertical', 'trackpad', 'horizontal')]
        [string]$Phase,
        [Parameter(Mandatory = $true)][string]$Instruction,
        [Parameter(Mandatory = $true)][int]$RunNumber,
        [Parameter(Mandatory = $true)][ValidateSet('A', 'B')][string]$Variant
    )

    Append-MetricMarker -MetricPath $MetricPath -Edge begin -Phase $Phase `
        -RunNumber $RunNumber -Variant $Variant
    $completed = 0
    do {
        $remaining = $GesturesPerPhase - $completed
        Read-Host "[$RunNumber/4 $Variant $Phase] $Instruction; perform $remaining separate gesture(s), pause for settle, then press Enter" | Out-Null
        $result = Wait-PhaseGestureCompletion -MetricPath $MetricPath `
            -Phase $Phase -RequiredCount $GesturesPerPhase
        $completed = $result.Count
        if ($completed -lt $GesturesPerPhase) {
            Write-Warning "phase=$Phase has $completed/$GesturesPerPhase completed INPUT-DISPATCH-SUMMARY sequence(s); repeat the remaining gestures"
        }
    } while ($completed -lt $GesturesPerPhase)
    Append-MetricMarker -MetricPath $MetricPath -Edge end -Phase $Phase `
        -RunNumber $RunNumber -Variant $Variant
    return $completed
}

function Wait-StableRemoteSize {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [ValidateRange(2, 10)][int]$StableSamples = 3,
        [ValidateRange(2, 30)][int]$TimeoutSeconds = 12
    )

    $last = -1L
    $same = 0
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $output = Invoke-Device "wc -c < '$Path'" -AllowFailure
        $size = -1L
        foreach ($line in $output) {
            $candidate = 0L
            if ([long]::TryParse($line.Trim(), [ref]$candidate)) {
                $size = $candidate
                break
            }
        }
        if ($size -ge 0 -and $size -eq $last) { $same++ }
        else { $same = 1; $last = $size }
        if ($size -ge 0 -and $same -ge $StableSamples) {
            $watch.Stop()
            return $size
        }
        Start-Sleep -Milliseconds 500
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    throw "Remote file size did not stabilize after writer quiesce: $Path"
}

function Test-E1KeyboardMetricsExpected {
    param(
        [Parameter(Mandatory = $true)]
        [ValidateSet('A', 'B')]
        [string]$Variant
    )

    $vector = Get-E1VariantVector -Variant $Variant
    return $vector['keyboard-metrics'] -eq 'on'
}

function Get-KeyboardMetricSampleCount {
    param([Parameter(Mandatory = $true)][string]$MetricPath)

    $command = "if [ -f '$MetricPath' ]; then grep -c '^WPE_KEY_PRESENT_PROXY feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1 ' '$MetricPath' 2>/dev/null || true; else echo 0; fi"
    $lines = @(Invoke-Device $command -AllowFailure)
    foreach ($line in @($lines | Select-Object -Last 3)) {
        $count = -1
        if ([int]::TryParse($line.Trim(), [ref]$count) -and $count -ge 0) {
            return $count
        }
    }
    throw "Could not count E1 keyboard metrics: $MetricPath output=$($lines -join ' | ')"
}

function Get-AppKeyboardMetricEventCount {
    param(
        [Parameter(Mandatory = $true)][string]$MetricPath,
        [Parameter(Mandatory = $true)]
        [ValidateSet('arrival', 'dispatch')]
        [string]$EventName
    )

    $prefix =
        'APP_KEYBOARD_NATIVE feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1 '
    $command = "if [ -f '$MetricPath' ]; then grep -c '^$prefix" +
        "event=$EventName ' '$MetricPath' 2>/dev/null || true; else echo 0; fi"
    $lines = @(Invoke-Device $command -AllowFailure)
    foreach ($line in @($lines | Select-Object -Last 3)) {
        $count = -1
        if ([int]::TryParse($line.Trim(), [ref]$count) -and $count -ge 0) {
            return $count
        }
    }
    throw "Could not count app keyboard event=$EventName path=$MetricPath output=$($lines -join ' | ')"
}

function Reset-KeyboardMetricWindow {
    param(
        [Parameter(Mandatory = $true)][string]$MetricPath,
        [Parameter(Mandatory = $true)][int]$AppProcessId
    )

    Assert-AppPidAlive -AppProcessId $AppProcessId
    if (-not $PreserveDeviceArtifacts) {
        # Keep the inode: WebProcess already owns an O_APPEND descriptor.
        # Removing and recreating the pathname would strand its writer on an
        # unlinked inode.
        $output = Invoke-Device `
            "set -e; : > '$MetricPath'; sync; echo KEYBOARD_WINDOW_ZEROED"
        if ($output -notcontains 'KEYBOARD_WINDOW_ZEROED') {
            throw "Keyboard metric window was not zeroed: $($output -join ' | ')"
        }
    }
    $bytes = Wait-StableRemoteSize -Path $MetricPath -StableSamples 2
    $count = Get-KeyboardMetricSampleCount -MetricPath $MetricPath
    Assert-AppPidAlive -AppProcessId $AppProcessId
    if ($bytes -ne 0 -or $count -ne 0) {
        $mode = if ($PreserveDeviceArtifacts) {
            'fresh non-destructive'
        } else {
            'zeroed'
        }
        throw "Keyboard metric window did not start empty mode=$mode bytes=$bytes samples=$count"
    }
}

function Get-LatencyPercentile {
    param(
        [Parameter(Mandatory = $true)][long[]]$Values,
        [Parameter(Mandatory = $true)]
        [ValidateRange(0.0, 1.0)]
        [double]$Quantile
    )

    if ($Values.Count -eq 0) {
        throw 'Cannot calculate a percentile from an empty value set.'
    }
    $sorted = @($Values | Sort-Object)
    # Match tools/device/analyze-interaction-metrics.py nearest-rank output.
    $rank = [Math]::Max(1,
        [int][Math]::Ceiling($Quantile * $sorted.Count))
    $index = [Math]::Min($sorted.Count - 1, $rank - 1)
    return [long]$sorted[$index]
}

function Get-LatencyStats {
    param([Parameter(Mandatory = $true)][long[]]$Values)

    $sorted = @($Values | Sort-Object)
    if ($sorted.Count -eq 0) {
        throw 'Cannot summarize an empty latency value set.'
    }
    return [pscustomobject][ordered]@{
        count = $sorted.Count
        p50_ms = Get-LatencyPercentile -Values $sorted -Quantile 0.50
        p95_ms = Get-LatencyPercentile -Values $sorted -Quantile 0.95
        max_ms = [long]$sorted[-1]
    }
}

function Get-OptionalLatencyStats {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [long[]]$Values
    )

    if ($Values.Count -eq 0) {
        return [pscustomobject][ordered]@{
            count = 0
            p50_ms = [long]-1
            p95_ms = [long]-1
            max_ms = [long]-1
        }
    }
    Get-LatencyStats -Values $Values
}

function Get-AppKeyboardMetricSummary {
    param(
        [Parameter(Mandatory = $true)][string]$MetricFile,
        [Parameter(Mandatory = $true)]
        [ValidateRange(1, 200)]
        [int]$ExpectedArrivalCount
    )

    $arrivals = @()
    $dispatches = @()
    $arrivalBySequence = @{}
    $dispatchByArrival = @{}
    $seenDispatchSequence = @{}
    $lastArrivalSequence = 0L
    $lastDispatchSequence = 0L
    foreach ($line in [IO.File]::ReadAllLines($MetricFile)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -notmatch
                '^APP_KEYBOARD_NATIVE feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1 ') {
            throw "Unexpected line in app keyboard metric file: $line"
        }
        $fields = Get-MetricFields -Line $line
        if (-not $fields.ContainsKey('event')) {
            throw "App keyboard metric is missing event: $line"
        }
        $eventName = "$($fields['event'])"
        if ($eventName -eq 'arrival') {
            $values = @{}
            foreach ($field in @('arrival_seq', 'input_ms', 'nav')) {
                $parsed = 0L
                if (-not $fields.ContainsKey($field) -or
                        -not [long]::TryParse("$($fields[$field])",
                            [ref]$parsed)) {
                    throw "Malformed app keyboard arrival field=$field line=$line"
                }
                $values[$field] = $parsed
            }
            $identity = "$($values.arrival_seq)"
            if ($values.arrival_seq -le $lastArrivalSequence -or
                    $values.input_ms -le 0 -or $values.nav -le 0 -or
                    $arrivalBySequence.ContainsKey($identity)) {
                throw "Non-monotonic/duplicate app keyboard arrival: $line"
            }
            $lastArrivalSequence = $values.arrival_seq
            $record = [pscustomobject]$values
            $arrivalBySequence[$identity] = $record
            $arrivals += $record
            continue
        }
        if ($eventName -eq 'dispatch') {
            $values = @{}
            foreach ($field in @('arrival_seq', 'dispatch_seq', 'k1_seq',
                    'input_ms', 'dispatch_ms', 'nav', 'kind',
                    'k1_published')) {
                $parsed = 0L
                if (-not $fields.ContainsKey($field) -or
                        -not [long]::TryParse("$($fields[$field])",
                            [ref]$parsed)) {
                    throw "Malformed app keyboard dispatch field=$field line=$line"
                }
                $values[$field] = $parsed
            }
            $arrivalIdentity = "$($values.arrival_seq)"
            $dispatchIdentity = "$($values.dispatch_seq)"
            if ($values.arrival_seq -le 0 -or
                    $values.dispatch_seq -le $lastDispatchSequence -or
                    $values.input_ms -le 0 -or
                    $values.dispatch_ms -lt $values.input_ms -or
                    $values.nav -le 0 -or $values.kind -lt 1 -or
                    $values.kind -gt 8 -or
                    $values.k1_published -notin @(0, 1) -or
                    (($values.k1_published -eq 1) -ne
                        ($values.k1_seq -gt 0)) -or
                    $dispatchByArrival.ContainsKey($arrivalIdentity) -or
                    $seenDispatchSequence.ContainsKey($dispatchIdentity)) {
                throw "Non-monotonic/duplicate app keyboard dispatch: $line"
            }
            $lastDispatchSequence = $values.dispatch_seq
            $record = [pscustomobject]$values
            $dispatchByArrival[$arrivalIdentity] = $record
            $seenDispatchSequence[$dispatchIdentity] = $true
            $dispatches += $record
            continue
        }
        throw "Unknown app keyboard metric event=$eventName line=$line"
    }

    foreach ($dispatch in $dispatches) {
        $identity = "$($dispatch.arrival_seq)"
        if (-not $arrivalBySequence.ContainsKey($identity)) {
            throw "App keyboard dispatch has no arrival: arrival_seq=$identity"
        }
        $arrival = $arrivalBySequence[$identity]
        if ([long]$dispatch.input_ms -ne [long]$arrival.input_ms -or
                [long]$dispatch.nav -ne [long]$arrival.nav) {
            throw "App keyboard arrival/dispatch identity mismatch: arrival_seq=$identity"
        }
    }

    $rawArrivalCount = $arrivals.Count
    if ($rawArrivalCount -lt $ExpectedArrivalCount) {
        throw "App keyboard metric file contains only $rawArrivalCount/$ExpectedArrivalCount physical arrivals: $MetricFile"
    }
    # Freeze the predetermined first N physical arrivals. Later keys are
    # disclosed but cannot repair a missing dispatch or presentation.
    $selectedArrivals = @($arrivals | Select-Object -First $ExpectedArrivalCount)
    $selectedDispatches = @()
    foreach ($arrival in $selectedArrivals) {
        $identity = "$($arrival.arrival_seq)"
        if ($dispatchByArrival.ContainsKey($identity)) {
            $selectedDispatches += $dispatchByArrival[$identity]
        }
    }
    $publishedCount = @($selectedDispatches | Where-Object {
        [long]$_.k1_published -eq 1
    }).Count
    return [pscustomobject][ordered]@{
        raw_arrival_count = $rawArrivalCount
        arrival_count = $selectedArrivals.Count
        arrivals_after_target_discarded =
            $rawArrivalCount - $selectedArrivals.Count
        dispatch_count = $selectedDispatches.Count
        k1_published_count = $publishedCount
        selected_arrivals = $selectedArrivals
        selected_dispatches = $selectedDispatches
    }
}

function Get-KeyboardMetricSummary {
    param(
        [Parameter(Mandatory = $true)][string]$MetricFile,
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [object[]]$ExpectedDispatches
    )

    $records = @()
    $seen = @{}
    $requiredLongFields = @(
        'token', 'seq', 'nav', 'kind', 'input_ms', 'dispatch_ms',
        'handled_ms', 'scene_ms', 'scene_id', 'frame_begin_ms',
        'apply_done_ms', 'paint_done_ms', 'swap_done_ms', 'did_ms',
        'visible_upload', 'input_to_swap_ms', 'dispatch_to_swap_ms',
        'handled_to_swap_ms', 'scene_to_swap_ms'
    )
    foreach ($line in [IO.File]::ReadAllLines($MetricFile)) {
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -notmatch
                '^WPE_KEY_PRESENT_PROXY feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1 ') {
            throw "Unexpected line in keyboard metric file: $line"
        }
        $fields = Get-MetricFields -Line $line
        $values = @{}
        foreach ($field in $requiredLongFields) {
            $parsed = 0L
            if (-not $fields.ContainsKey($field) -or
                    -not [long]::TryParse("$($fields[$field])",
                        [ref]$parsed)) {
                throw "Malformed keyboard metric field=$field line=$line"
            }
            $values[$field] = $parsed
        }
        $identity = "{0}:{1}" -f $values.nav, $values.seq
        if ($seen.ContainsKey($identity)) {
            throw "Duplicate keyboard metric navigation/sequence: $identity"
        }
        $seen[$identity] = $true

        if ($values.token -le 0 -or $values.seq -le 0 -or
                $values.nav -le 0 -or $values.scene_id -le 0 -or
                $values.kind -lt 1 -or $values.kind -gt 8 -or
                $values.visible_upload -notin @(0, 1) -or
                $values.input_ms -le 0 -or
                $values.dispatch_ms -lt $values.input_ms -or
                $values.handled_ms -lt $values.dispatch_ms -or
                $values.scene_ms -lt $values.handled_ms -or
                $values.frame_begin_ms -lt $values.scene_ms -or
                $values.apply_done_ms -lt $values.frame_begin_ms -or
                $values.paint_done_ms -lt $values.apply_done_ms -or
                $values.swap_done_ms -lt $values.paint_done_ms -or
                $values.did_ms -lt $values.swap_done_ms) {
            throw "Non-monotonic/invalid E1 keyboard metric: $line"
        }
        $deltaSources = [ordered]@{
            'input_to_swap_ms' = 'input_ms'
            'dispatch_to_swap_ms' = 'dispatch_ms'
            'handled_to_swap_ms' = 'handled_ms'
            'scene_to_swap_ms' = 'scene_ms'
        }
        foreach ($delta in $deltaSources.GetEnumerator()) {
            $expectedDelta =
                $values.swap_done_ms - $values[$delta.Value]
            if ($values[$delta.Key] -ne $expectedDelta -or
                    $expectedDelta -lt 0) {
                throw "Invalid keyboard metric delta=$($delta.Key) line=$line"
            }
        }
        $values['input_to_dispatch_ms'] =
            $values.dispatch_ms - $values.input_ms
        $values['dispatch_to_handled_ms'] =
            $values.handled_ms - $values.dispatch_ms
        $values['handled_to_scene_ms'] =
            $values.scene_ms - $values.handled_ms
        $records += [pscustomobject]$values
    }
    $rawSampleCount = $records.Count
    $recordByIdentity = @{}
    foreach ($record in $records) {
        $recordByIdentity[("{0}:{1}" -f $record.nav, $record.seq)] = $record
    }
    $selectedRecords = @()
    $expectedPresentations = 0
    foreach ($dispatch in $ExpectedDispatches) {
        if ([long]$dispatch.k1_published -ne 1) { continue }
        $expectedPresentations++
        $identity = "{0}:{1}" -f $dispatch.nav, $dispatch.k1_seq
        if (-not $recordByIdentity.ContainsKey($identity)) { continue }
        $record = $recordByIdentity[$identity]
        if ([long]$record.input_ms -ne [long]$dispatch.input_ms -or
                [long]$record.dispatch_ms -ne [long]$dispatch.dispatch_ms -or
                [long]$record.nav -ne [long]$dispatch.nav -or
                [long]$record.kind -ne [long]$dispatch.kind) {
            throw "App/engine keyboard timestamp identity mismatch: $identity"
        }
        $selectedRecords += $record
    }

    $visibleCount = @($selectedRecords | Where-Object {
        [long]$_.visible_upload -eq 1
    }).Count
    return [pscustomobject][ordered]@{
        raw_sample_count = $rawSampleCount
        sample_count = $selectedRecords.Count
        expected_presentation_count = $expectedPresentations
        missing_presentation_count =
            $expectedPresentations - $selectedRecords.Count
        samples_after_target_discarded =
            $rawSampleCount - $selectedRecords.Count
        visible_upload_count = $visibleCount
        visible_upload_percent = if ($selectedRecords.Count) {
            [Math]::Round(100.0 * $visibleCount / $selectedRecords.Count, 1)
        } else { 0.0 }
        input_to_dispatch = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object {
                [long]$_.input_to_dispatch_ms })
        dispatch_to_handled = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object {
                [long]$_.dispatch_to_handled_ms })
        handled_to_scene = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object {
                [long]$_.handled_to_scene_ms })
        input_to_swap = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object { [long]$_.input_to_swap_ms })
        dispatch_to_swap = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object { [long]$_.dispatch_to_swap_ms })
        handled_to_swap = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object { [long]$_.handled_to_swap_ms })
        scene_to_swap = Get-OptionalLatencyStats -Values @(
            $selectedRecords | ForEach-Object { [long]$_.scene_to_swap_ms })
    }
}

function New-KeyboardMeasurementResult {
    param(
        [bool]$PhysicalInputRequired = $false,
        [bool]$MetricsExpected = $false
    )

    return [pscustomobject][ordered]@{
        requested_samples = if ($PhysicalInputRequired) {
            $KeyboardSamplesPerPhase
        } else {
            0
        }
        physical_input_required = $PhysicalInputRequired
        # The app-side RAM counter upgrades this only after the first-N native
        # arrival window is parsed and correlated with dispatch records.
        physical_input_count_verified = $false
        complete_metric_sample_count_verified = $false
        response_rate_measured = $false
        injected_input = $false
        metrics_expected = $MetricsExpected
        metrics_available = $false
        comparison_eligible = $false
        status = if ($PhysicalInputRequired) {
            'policy-disabled'
        } else {
            'not-requested'
        }
        file = ''
        bytes = 0L
        sha256 = ''
        app_file = ''
        app_bytes = 0L
        app_sha256 = ''
        raw_arrival_count = 0
        arrival_count = 0
        arrivals_after_target_discarded = 0
        dispatch_count = 0
        k1_published_count = 0
        arrival_to_dispatch_percent = 0.0
        dispatch_to_present_percent = 0.0
        arrival_to_present_percent = 0.0
        raw_sample_count = 0
        sample_count = 0
        samples_after_target_discarded = 0
        visible_upload_count = 0
        visible_upload_percent = 0.0
        input_to_dispatch_p50_ms = [long]-1
        input_to_dispatch_p95_ms = [long]-1
        dispatch_to_handled_p50_ms = [long]-1
        dispatch_to_handled_p95_ms = [long]-1
        handled_to_scene_p50_ms = [long]-1
        handled_to_scene_p95_ms = [long]-1
        input_to_swap_p50_ms = -1L
        input_to_swap_p95_ms = -1L
        dispatch_to_swap_p50_ms = -1L
        dispatch_to_swap_p95_ms = -1L
        handled_to_swap_p50_ms = -1L
        handled_to_swap_p95_ms = -1L
        scene_to_swap_p50_ms = -1L
        scene_to_swap_p95_ms = -1L
    }
}

function Invoke-KeyboardTypingMeasurement {
    param(
        [Parameter(Mandatory = $true)][int]$AppProcessId,
        [Parameter(Mandatory = $true)][int]$RunNumber,
        [Parameter(Mandatory = $true)]
        [ValidateSet('A', 'B')]
        [string]$Variant,
        [Parameter(Mandatory = $true)][string]$RunDirectory,
        [Parameter(Mandatory = $true)][bool]$MetricsExpected
    )

    $result = New-KeyboardMeasurementResult `
        -PhysicalInputRequired $true -MetricsExpected $MetricsExpected

    if (-not $MetricsExpected) {
        Write-Warning "E1 keyboard RAM metrics are disabled by variant=$Variant. Physical typing is retained for equal manual coverage, but this run cannot provide latency percentiles."
        Read-Host "[$RunNumber/4 $Variant keyboard] On the PHONE, focus the same text field and type exactly $KeyboardSamplesPerPhase distinct ASCII keys (IME/JS bridge input is outside E1 coverage). Stop typing, then press Enter in this Windows console" | Out-Null
        Assert-AppPidAlive -AppProcessId $AppProcessId
        $result.status = 'manual-uninstrumented-policy-off'
        return $result
    }

    $metricPath = "/dev/shmem/bb10browser-keyboard-$AppProcessId.metrics"
    $appMetricPath =
        "/dev/shmem/bb10browser-keyboard-$AppProcessId.appmetrics"
    $statePath = "/dev/shmem/bb10browser-keyboard-$AppProcessId.state"
    $stagePath =
        "/dev/shmem/bb10browser-keyboard-ab-$token-$RunNumber.metrics"
    $appStagePath =
        "/dev/shmem/bb10browser-keyboard-ab-$token-$RunNumber.appmetrics"
    [void]$remoteKeyboardPaths.Add($metricPath)
    [void]$remoteKeyboardPaths.Add($appMetricPath)
    [void]$remoteKeyboardPaths.Add($statePath)
    [void]$remoteKeyboardPaths.Add($stagePath)
    [void]$remoteKeyboardPaths.Add($appStagePath)
    Wait-RemoteFile -Path $metricPath -TimeoutSeconds 45 `
        -AppProcessId $AppProcessId
    Wait-RemoteFile -Path $appMetricPath -TimeoutSeconds 45 `
        -AppProcessId $AppProcessId
    Reset-KeyboardMetricWindow -MetricPath $metricPath `
        -AppProcessId $AppProcessId
    Reset-KeyboardMetricWindow -MetricPath $appMetricPath `
        -AppProcessId $AppProcessId

    $arrived = 0
    do {
        $remaining = [Math]::Max(0,
            $KeyboardSamplesPerPhase - $arrived)
        Read-Host "[$RunNumber/4 $Variant keyboard] On the PHONE, focus the same text field and type $remaining more distinct lowercase ASCII letter/digit key(s), without modifiers or key repeat. Stop typing, then press Enter in this Windows console" | Out-Null
        Start-Sleep -Milliseconds 750
        Assert-AppPidAlive -AppProcessId $AppProcessId
        $arrived = Get-AppKeyboardMetricEventCount `
            -MetricPath $appMetricPath -EventName arrival
        if ($arrived -lt $KeyboardSamplesPerPhase) {
            Write-Warning "variant=$Variant has $arrived/$KeyboardSamplesPerPhase verified native key arrival(s); type only the missing physical inputs"
        }
    } while ($arrived -lt $KeyboardSamplesPerPhase)

    # Give the final published scene its full bounded presentation window.
    # Never request replacement keys for missing presentations: doing so would
    # hide the response-rate failure this channel is meant to measure.
    Start-Sleep -Seconds 2
    Assert-AppPidAlive -AppProcessId $AppProcessId

    # The app removes its PID-scoped RAM files during graceful shutdown. Copy
    # byte-identical RAM snapshots while the user is no longer typing, prove
    # source/stage equality, then transfer and hash only immutable stages.
    $stableBytes = Wait-StableRemoteSize -Path $metricPath
    $stableAppBytes = Wait-StableRemoteSize -Path $appMetricPath
    $stableArrivalCount = Get-AppKeyboardMetricEventCount `
        -MetricPath $appMetricPath -EventName arrival
    if ($stableArrivalCount -lt $KeyboardSamplesPerPhase) {
        throw "App keyboard metric source lost arrivals after quiesce arrivals=$stableArrivalCount required=$KeyboardSamplesPerPhase"
    }
    $stageCommand = if ($PreserveDeviceArtifacts) {
        $stateSnapshot =
            "$remoteShmemPreserve/state-run-$RunNumber.state"
        (
            "set -e; test ! -e '$stagePath'; " +
            "test ! -L '$stagePath'; " +
            "test ! -e '$appStagePath'; " +
            "test ! -L '$appStagePath'; " +
            "cp '$metricPath' '$stagePath'; " +
            "cp '$appMetricPath' '$appStagePath'; " +
            "if [ -e '$statePath' ] || [ -L '$statePath' ]; then " +
            "test -f '$statePath'; test ! -L '$statePath'; " +
            "test ! -e '$stateSnapshot'; " +
            "test ! -L '$stateSnapshot'; " +
            "cp '$statePath' '$stateSnapshot'; fi; " +
            "sync; echo KEYBOARD_STAGE_CREATED"
        )
    }
    else {
        "set -e; rm -f '$stagePath' '$appStagePath'; " +
            "cp '$metricPath' '$stagePath'; " +
            "cp '$appMetricPath' '$appStagePath'; " +
            "sync; echo KEYBOARD_STAGE_CREATED"
    }
    $stageOutput = Invoke-Device $stageCommand
    if ($stageOutput -notcontains 'KEYBOARD_STAGE_CREATED') {
        throw "Keyboard metric stage was not created: $($stageOutput -join ' | ')"
    }
    $sourceBytesAfterStage = Wait-StableRemoteSize -Path $metricPath `
        -StableSamples 2
    $appSourceBytesAfterStage = Wait-StableRemoteSize -Path $appMetricPath `
        -StableSamples 2
    $stageBytes = Wait-StableRemoteSize -Path $stagePath -StableSamples 2
    $appStageBytes = Wait-StableRemoteSize -Path $appStagePath `
        -StableSamples 2
    if ($stableBytes -ne $sourceBytesAfterStage -or
            $stableBytes -ne $stageBytes) {
        throw "Keyboard metric changed during snapshot source_before=$stableBytes source_after=$sourceBytesAfterStage stage=$stageBytes"
    }
    if ($stableAppBytes -ne $appSourceBytesAfterStage -or
            $stableAppBytes -ne $appStageBytes) {
        throw "App keyboard metric changed during snapshot source_before=$stableAppBytes source_after=$appSourceBytesAfterStage stage=$appStageBytes"
    }

    $sourceHash = Get-DeviceSha256 $metricPath
    $remoteHash = Get-DeviceSha256 $stagePath
    $appSourceHash = Get-DeviceSha256 $appMetricPath
    $appRemoteHash = Get-DeviceSha256 $appStagePath
    if ($sourceHash -ne $remoteHash) {
        throw "Keyboard metric stage content mismatch source_sha=$sourceHash stage_sha=$remoteHash"
    }
    if ($appSourceHash -ne $appRemoteHash) {
        throw "App keyboard metric stage content mismatch source_sha=$appSourceHash stage_sha=$appRemoteHash"
    }
    $sourceBytesAfterHash = Wait-StableRemoteSize -Path $metricPath `
        -StableSamples 2
    $appSourceBytesAfterHash = Wait-StableRemoteSize -Path $appMetricPath `
        -StableSamples 2
    if ($sourceBytesAfterHash -ne $stableBytes) {
        throw "Keyboard metric source grew during hash verification before=$stableBytes after=$sourceBytesAfterHash"
    }
    if ($appSourceBytesAfterHash -ne $stableAppBytes) {
        throw "App keyboard metric source grew during hash verification before=$stableAppBytes after=$appSourceBytesAfterHash"
    }
    $local = Join-Path $RunDirectory 'keyboard.metrics'
    $appLocal = Join-Path $RunDirectory 'keyboard.appmetrics'
    Copy-FromDevice -Remote $stagePath -Local $local
    Copy-FromDevice -Remote $appStagePath -Local $appLocal
    $localHash = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $local).Hash.ToLowerInvariant()
    $appLocalHash = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $appLocal).Hash.ToLowerInvariant()
    $localBytes = (Get-Item -LiteralPath $local).Length
    $appLocalBytes = (Get-Item -LiteralPath $appLocal).Length
    if ($localBytes -ne $stageBytes -or $localHash -ne $remoteHash) {
        throw "Keyboard metric copy mismatch remote_bytes=$stageBytes local_bytes=$localBytes remote_sha=$remoteHash local_sha=$localHash"
    }
    if ($appLocalBytes -ne $appStageBytes -or
            $appLocalHash -ne $appRemoteHash) {
        throw "App keyboard metric copy mismatch remote_bytes=$appStageBytes local_bytes=$appLocalBytes remote_sha=$appRemoteHash local_sha=$appLocalHash"
    }

    $appSummary = Get-AppKeyboardMetricSummary -MetricFile $appLocal `
        -ExpectedArrivalCount $KeyboardSamplesPerPhase
    $summary = Get-KeyboardMetricSummary -MetricFile $local `
        -ExpectedDispatches $appSummary.selected_dispatches
    $allComplete =
        $appSummary.arrival_count -eq $KeyboardSamplesPerPhase -and
        $appSummary.dispatch_count -eq $KeyboardSamplesPerPhase -and
        $appSummary.k1_published_count -eq $KeyboardSamplesPerPhase -and
        $summary.sample_count -eq $KeyboardSamplesPerPhase
    $result.metrics_available = $true
    $result.response_rate_measured = $true
    $result.physical_input_count_verified = $true
    $result.comparison_eligible = $allComplete
    $result.complete_metric_sample_count_verified = $allComplete
    $result.status = if ($allComplete) {
        'verified-first-n-arrivals-complete-presentations'
    } else {
        'verified-first-n-arrivals-partial-response'
    }
    $result.file = $local
    $result.bytes = $localBytes
    $result.sha256 = $localHash
    $result.app_file = $appLocal
    $result.app_bytes = $appLocalBytes
    $result.app_sha256 = $appLocalHash
    $result.raw_arrival_count = $appSummary.raw_arrival_count
    $result.arrival_count = $appSummary.arrival_count
    $result.arrivals_after_target_discarded =
        $appSummary.arrivals_after_target_discarded
    $result.dispatch_count = $appSummary.dispatch_count
    $result.k1_published_count = $appSummary.k1_published_count
    $result.arrival_to_dispatch_percent = [Math]::Round(
        100.0 * $appSummary.dispatch_count / $appSummary.arrival_count, 1)
    $result.dispatch_to_present_percent = if ($appSummary.dispatch_count) {
        [Math]::Round(
            100.0 * $summary.sample_count / $appSummary.dispatch_count, 1)
    } else { 0.0 }
    $result.arrival_to_present_percent = [Math]::Round(
        100.0 * $summary.sample_count / $appSummary.arrival_count, 1)
    $result.raw_sample_count = $summary.raw_sample_count
    $result.sample_count = $summary.sample_count
    $result.samples_after_target_discarded =
        $summary.samples_after_target_discarded
    $result.visible_upload_count = $summary.visible_upload_count
    $result.visible_upload_percent = $summary.visible_upload_percent
    $result.input_to_dispatch_p50_ms = $summary.input_to_dispatch.p50_ms
    $result.input_to_dispatch_p95_ms = $summary.input_to_dispatch.p95_ms
    $result.dispatch_to_handled_p50_ms =
        $summary.dispatch_to_handled.p50_ms
    $result.dispatch_to_handled_p95_ms =
        $summary.dispatch_to_handled.p95_ms
    $result.handled_to_scene_p50_ms = $summary.handled_to_scene.p50_ms
    $result.handled_to_scene_p95_ms = $summary.handled_to_scene.p95_ms
    $result.input_to_swap_p50_ms = $summary.input_to_swap.p50_ms
    $result.input_to_swap_p95_ms = $summary.input_to_swap.p95_ms
    $result.dispatch_to_swap_p50_ms = $summary.dispatch_to_swap.p50_ms
    $result.dispatch_to_swap_p95_ms = $summary.dispatch_to_swap.p95_ms
    $result.handled_to_swap_p50_ms = $summary.handled_to_swap.p50_ms
    $result.handled_to_swap_p95_ms = $summary.handled_to_swap.p95_ms
    $result.scene_to_swap_p50_ms = $summary.scene_to_swap.p50_ms
    $result.scene_to_swap_p95_ms = $summary.scene_to_swap.p95_ms
    return $result
}

function Get-PhaseCounts {
    param([Parameter(Mandatory = $true)][string]$MetricFile)

    $lines = [IO.File]::ReadAllLines($MetricFile)
    $counts = [ordered]@{}
    foreach ($phase in @('loading-vertical', 'loaded-vertical',
            'trackpad', 'horizontal')) {
        $result = Get-PhaseGestureResult -Lines $lines -Phase $phase -RequireClosed
        $counts[$phase] = $result.Count
        if ($result.Count -lt $GesturesPerPhase) {
            throw "Only $($result.Count)/$GesturesPerPhase completed physical gestures for phase=$phase in $MetricFile"
        }
    }
    return [pscustomobject]$counts
}

function Get-AbsoluteUriHost {
    param([Parameter(Mandatory = $true)][string]$Text)

    try { $uri = [Uri]$Text }
    catch { return '' }
    if (-not $uri.IsAbsoluteUri) { return '' }
    return $uri.DnsSafeHost.ToLowerInvariant()
}

function Test-ExpectedNavigationTarget {
    param([Parameter(Mandatory = $true)][string]$Text)

    if ($PackagedKeyboardFixture) {
        # Startup timing intentionally redacts local file paths. The settings
        # file hash and exact packaged start-url are verified independently.
        return $Text -ceq 'file:[redacted]' -or
            $Text -ceq $packagedKeyboardUri
    }
    return (Get-AbsoluteUriHost $Text) -ieq $ExpectedHost
}

function Get-ExpectedNavigationLabel {
    if ($PackagedKeyboardFixture) {
        return 'uri=file:[redacted]'
    }
    return "host=$ExpectedHost"
}

function Get-TimingFields {
    param([Parameter(Mandatory = $true)][string]$Line)

    return Get-MetricFields -Line $Line
}

function Find-NavigationCommit {
    param([Parameter(Mandatory = $true)][string[]]$Lines)

    for ($index = $Lines.Count - 1; $index -ge 0; $index--) {
        $line = $Lines[$index]
        if ($line -notmatch '\bevent=NAV_COMMIT\b') { continue }
        $fields = Get-TimingFields -Line $line
        if (-not $fields.ContainsKey('generation') -or
                -not $fields.ContainsKey('nav_ms') -or
                -not $fields.ContainsKey('uri')) { continue }
        $generation = 0
        $navMs = -1L
        if (-not [int]::TryParse($fields.generation, [ref]$generation) -or
                -not [long]::TryParse($fields.nav_ms, [ref]$navMs) -or
                $generation -le 0 -or $navMs -lt 0 -or
                -not (Test-ExpectedNavigationTarget $fields.uri)) { continue }
        $startFound = $false
        foreach ($candidate in $Lines) {
            if ($candidate -match '\bevent=NAV_START\b' -and
                    $candidate -match "\bgeneration=$generation\b") {
                $startFields = Get-TimingFields -Line $candidate
                if ($startFields.ContainsKey('uri') -and
                        (Test-ExpectedNavigationTarget $startFields.uri)) {
                    $startFound = $true
                    break
                }
            }
        }
        if (-not $startFound) { continue }
        return [pscustomobject]@{
            Generation = $generation
            Uri = $fields.uri
            NavMs = $navMs
            Line = $line
        }
    }
    return $null
}

function Wait-NavigationCommit {
    param(
        [Parameter(Mandatory = $true)][int]$TimeoutSeconds,
        [Parameter(Mandatory = $true)][int]$AppProcessId
    )

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = @(Get-PidAwareTimingLines -AppProcessId $AppProcessId)
        $record = Find-NavigationCommit -Lines $lines
        if ($null -ne $record) {
            $watch.Stop()
            return $record
        }
        Start-Sleep -Milliseconds 300
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    $target = Get-ExpectedNavigationLabel
    throw "No NAV_START/NAV_COMMIT pair for expected $target within $TimeoutSeconds seconds"
}

function Find-NavigationLoad {
    param(
        [Parameter(Mandatory = $true)][string[]]$Lines,
        [Parameter(Mandatory = $true)][int]$Generation
    )

    foreach ($line in $Lines) {
        if ($line -notmatch '\bevent=NAV_LOAD_FINISHED\b') { continue }
        $fields = Get-TimingFields -Line $line
        $parsedGeneration = 0
        $navMs = -1L
        if ($fields.ContainsKey('generation') -and
                $fields.ContainsKey('nav_ms') -and
                $fields.ContainsKey('uri') -and
                [int]::TryParse($fields.generation, [ref]$parsedGeneration) -and
                [long]::TryParse($fields.nav_ms, [ref]$navMs) -and
                $parsedGeneration -eq $Generation -and $navMs -ge 0 -and
                (Test-ExpectedNavigationTarget $fields.uri)) {
            return [pscustomobject]@{
                Generation = $parsedGeneration
                Uri = $fields.uri
                NavMs = $navMs
                Line = $line
            }
        }
    }
    return $null
}

function Wait-NavigationLoad {
    param(
        [Parameter(Mandatory = $true)][int]$Generation,
        [Parameter(Mandatory = $true)][int]$TimeoutSeconds,
        [Parameter(Mandatory = $true)][int]$AppProcessId
    )

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = @(Get-PidAwareTimingLines -AppProcessId $AppProcessId)
        $record = Find-NavigationLoad -Lines $lines -Generation $Generation
        if ($null -ne $record) {
            $watch.Stop()
            return $record
        }
        Start-Sleep -Milliseconds 300
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    $target = Get-ExpectedNavigationLabel
    throw "No NAV_LOAD_FINISHED for generation=$Generation $target within $TimeoutSeconds seconds"
}

function Find-PageTiming {
    param(
        [Parameter(Mandatory = $true)][string[]]$Lines,
        [Parameter(Mandatory = $true)][int]$Generation
    )

    foreach ($line in $Lines) {
        if ($line -notmatch '\bevent=PAGE_TIMING\b') { continue }
        $fields = Get-TimingFields -Line $line
        $parsedGeneration = 0
        $currentGeneration = 0
        if (-not $fields.ContainsKey('generation') -or
                -not $fields.ContainsKey('current_generation') -or
                -not [int]::TryParse($fields.generation,
                    [ref]$parsedGeneration) -or
                -not [int]::TryParse($fields.current_generation,
                    [ref]$currentGeneration) -or
                $parsedGeneration -ne $Generation -or
                $currentGeneration -ne $Generation -or
                $line -notmatch '\bdata=(\{.*\})\s*$') { continue }
        try { $page = $Matches[1] | ConvertFrom-Json }
        catch { throw "Malformed PAGE_TIMING JSON generation=$Generation line=$line" }
        $fcpMs = [int]$page.firstContentfulPaintMs
        $loadEventMs = [int]$page.loadEventMs
        if ($loadEventMs -lt 0 -or
                ($fcpMs -lt 0 -and -not $AllowMissingFcp)) {
            throw "Incomplete PAGE_TIMING generation=$Generation fcp=$fcpMs load_event=$loadEventMs"
        }
        return [pscustomobject]@{
            Generation = $Generation
            FcpMs = $fcpMs
            FcpComplete = $fcpMs -ge 0
            LoadEventMs = $loadEventMs
            Line = $line
        }
    }
    return $null
}

function Wait-PageTiming {
    param(
        [Parameter(Mandatory = $true)][int]$Generation,
        [ValidateRange(5, 60)][int]$TimeoutSeconds = 20,
        [Parameter(Mandatory = $true)][int]$AppProcessId
    )

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $lines = @(Get-PidAwareTimingLines -AppProcessId $AppProcessId)
        $record = Find-PageTiming -Lines $lines -Generation $Generation
        if ($null -ne $record) {
            $watch.Stop()
            return $record
        }
        if (@($lines | Where-Object {
                    $_ -match '\bevent=PAGE_TIMING_FAILED\b' -and
                    $_ -match "\bgeneration=$Generation\b"
                }).Count -gt 0) {
            throw "PAGE_TIMING_FAILED for generation=$Generation"
        }
        Start-Sleep -Milliseconds 250
    } while ($watch.Elapsed.TotalSeconds -lt $TimeoutSeconds)
    $watch.Stop()
    throw "No valid PAGE_TIMING for generation=$Generation within $TimeoutSeconds seconds"
}

function Invoke-StartupMeasurement {
    param(
        [Parameter(Mandatory = $true)][int]$RunNumber,
        [Parameter(Mandatory = $true)][ValidateSet('A', 'B')][string]$Variant,
        [Parameter(Mandatory = $true)][string]$RunDirectory
    )

    $maximumAttempts = 1 + $StartupNavigationRetries
    for ($attempt = 1; $attempt -le $maximumAttempts; $attempt++) {
        $appPid = 0
        try {
            Stop-DNameProcesses
            Assert-NoSiblingBrowser
            [void](Assert-DisplayAwake)
            Remove-RemoteFileVerified -Path $remoteTiming
            Invoke-Device "cat '$remoteLaunch' > /pps/system/navigator/control" | Out-Null
            $appPid = Wait-AppPid
            $mapInfoPath = Join-Path $RunDirectory `
                ("attempt-{0:D2}-pid-{1}-mapinfo.txt" -f $attempt, $appPid)
            try {
                Save-AppMapInfo -AppProcessId $appPid -Path $mapInfoPath
            }
            catch {
                Write-Warning "Could not save startup map info run=$RunNumber variant=$Variant attempt=$attempt pid=$appPid error=$($_.Exception.Message)"
            }
            Wait-RemoteFile -Path $remoteTiming -TimeoutSeconds 45 `
                -AppProcessId $appPid
            $commit = Wait-NavigationCommit `
                -TimeoutSeconds $CommitTimeoutSeconds -AppProcessId $appPid
            $load = Wait-NavigationLoad -Generation $commit.Generation `
                -TimeoutSeconds $LoadTimeoutSeconds -AppProcessId $appPid
            $pageTiming = Wait-PageTiming -Generation $commit.Generation `
                -AppProcessId $appPid
            Assert-AppPidAlive -AppProcessId $appPid
            return [pscustomobject]@{
                Attempt = $attempt
                AppPid = $appPid
                Commit = $commit
                Load = $load
                PageTiming = $pageTiming
            }
        }
        catch {
            $failure = $_.Exception.Message
            try {
                Save-StartupFailureDiagnostics -AppProcessId $appPid `
                    -RunDirectory $RunDirectory -Attempt $attempt
            }
            catch {
                Write-Warning "Startup failure diagnostics could not be saved run=$RunNumber variant=$Variant attempt=$attempt error=$($_.Exception.Message)"
            }
            try { Stop-DNameProcesses }
            catch {
                throw "Startup retry cleanup failed run=$RunNumber variant=$Variant attempt=$attempt measurement=$failure cleanup=$($_.Exception.Message)"
            }
            try { Remove-RemoteFileVerified -Path $remoteTiming }
            catch {
                throw "Startup retry timing cleanup failed run=$RunNumber variant=$Variant attempt=$attempt measurement=$failure cleanup=$($_.Exception.Message)"
            }
            if ($attempt -ge $maximumAttempts) {
                throw "Startup measurement failed run=$RunNumber variant=$Variant after $maximumAttempts attempt(s): $failure"
            }
            Write-Warning "Retrying startup run=$RunNumber variant=$Variant after attempt=$attempt failure: $failure"
            Start-Sleep -Seconds ([Math]::Max(2, $InterRunCooldownSeconds))
        }
    }
}

function Get-TimingSummary {
    param(
        [Parameter(Mandatory = $true)][string]$TimingFile,
        [Parameter(Mandatory = $true)][int]$Generation
    )

    $lines = [IO.File]::ReadAllLines($TimingFile)
    $commit = Find-NavigationCommit -Lines $lines
    $load = Find-NavigationLoad -Lines $lines -Generation $Generation
    $page = Find-PageTiming -Lines $lines -Generation $Generation
    if ($null -eq $commit -or $commit.Generation -ne $Generation -or
            $null -eq $load -or $null -eq $page) {
        throw "Timing file lacks one coherent completed generation=$Generation"
    }
    $prefaultMs = -1
    $processNavStartMs = -1L
    foreach ($line in $Lines) {
        if ($line -match '\bevent=PREFAULT_DONE\b') {
            $fields = Get-TimingFields -Line $line
            $parsed = -1
            if ($fields.ContainsKey('ms') -and
                    [int]::TryParse($fields.ms, [ref]$parsed)) {
                $prefaultMs = $parsed
            }
        }
        if ($line -match '\bevent=NAV_START\b') {
            $fields = Get-TimingFields -Line $line
            $parsedGeneration = 0
            $parsedProcessMs = -1L
            if ($fields.ContainsKey('generation') -and
                    $fields.ContainsKey('process_ms') -and
                    $fields.ContainsKey('uri') -and
                    [int]::TryParse($fields.generation,
                        [ref]$parsedGeneration) -and
                    [long]::TryParse($fields.process_ms,
                        [ref]$parsedProcessMs) -and
                    $parsedGeneration -eq $Generation -and
                    $parsedProcessMs -ge 0 -and
                    (Test-ExpectedNavigationTarget $fields.uri)) {
                $processNavStartMs = $parsedProcessMs
            }
        }
    }
    $commitFields = Get-TimingFields -Line $commit.Line
    $loadFields = Get-TimingFields -Line $load.Line
    $processNavCommitMs = -1L
    $processLoadFinishedMs = -1L
    if (-not $commitFields.ContainsKey('process_ms') -or
            -not [long]::TryParse($commitFields.process_ms,
                [ref]$processNavCommitMs) -or $processNavCommitMs -lt 0) {
        throw "NAV_COMMIT lacks process_ms for generation=$Generation"
    }
    if (-not $loadFields.ContainsKey('process_ms') -or
            -not [long]::TryParse($loadFields.process_ms,
                [ref]$processLoadFinishedMs) -or $processLoadFinishedMs -lt 0) {
        throw "NAV_LOAD_FINISHED lacks process_ms for generation=$Generation"
    }
    if ($processNavStartMs -lt 0) {
        throw "NAV_START lacks process_ms for generation=$Generation"
    }
    return [pscustomobject]@{
        generation = $Generation
        uri = $commit.Uri
        prefault_ms = $prefaultMs
        nav_commit_ms = $commit.NavMs
        nav_load_finished_ms = $load.NavMs
        fcp_ms = $page.FcpMs
        fcp_complete = $page.FcpComplete
        load_event_ms = $page.LoadEventMs
        process_nav_start_ms = $processNavStartMs
        process_nav_commit_ms = $processNavCommitMs
        process_fcp_ms = if ($page.FcpComplete) {
            $processNavStartMs + $page.FcpMs
        } else { -1L }
        process_load_event_ms = $processNavStartMs + $page.LoadEventMs
        process_load_finished_ms = $processLoadFinishedMs
    }
}

$bar = Resolve-ProjectRelativeFile -RelativePath $BarRel -Label 'BarRel'
$provenancePath = Resolve-ProjectRelativeFile -RelativePath $ProvenanceRel -Label 'ProvenanceRel'
$canonicalAValue = Get-CanonicalExperimentValue -Value $AValue
$canonicalBValue = Get-CanonicalExperimentValue -Value $BValue
if ($canonicalAValue -ceq $canonicalBValue) {
    throw "AValue and BValue are behaviorally identical for experiment=$effectiveExperiment canonical=$canonicalAValue"
}
$expected = [ordered]@{
    bar = Normalize-Sha256 $ExpectedBarSha256
    entry = Normalize-Sha256 $ExpectedInstalledEntrySha256
    engine = Normalize-Sha256 $ExpectedInstalledEngineSha256
    settings = Normalize-Sha256 $ExpectedInstalledSettingsSha256
}
$actualBarHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $bar).Hash.ToLowerInvariant()
if ($actualBarHash -ne $expected.bar) {
    throw "Explicit BAR SHA mismatch actual=$actualBarHash expected=$($expected.bar)"
}
$actualProvenanceHash = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $provenancePath).Hash.ToLowerInvariant()
$provenance = Get-Content -Raw -LiteralPath $provenancePath | ConvertFrom-Json
$provenanceSchema = "$($provenance.schema)"
$isE5ConsolidatedProvenance = $provenanceSchema -ceq
    'wpe2444-e5-consolidated-bar-v1'
$mandatoryProvenanceProperties = @(
    'bar_sha256',
    'entry_sha256',
    'engine_sha256',
    'settings_sha256',
    'app_commit'
)
if ($isE5ConsolidatedProvenance) {
    $mandatoryProvenanceProperties += @(
        'status',
        'build_id',
        'build_flavor',
        'package_profile',
        'e5_artifact_volume',
        'staging_dir',
        'package_descriptor_name'
    )
}
else {
    $mandatoryProvenanceProperties += @('bar_file', 'artifact_volume')
}
foreach ($property in $mandatoryProvenanceProperties) {
    if (-not ($provenance.PSObject.Properties.Name -contains $property) -or
            [string]::IsNullOrWhiteSpace("$($provenance.$property)")) {
        throw "Provenance is missing mandatory property: $property"
    }
}
$actualBarLeaf = Split-Path $bar -Leaf
$provenanceArtifactVolume = ''
if ($isE5ConsolidatedProvenance) {
    if ("$($provenance.status)" -cne 'pass') {
        throw "E5 provenance status is not pass: $($provenance.status)"
    }
    $buildIdText = "$($provenance.build_id)"
    if ($buildIdText -cnotmatch '^[1-9][0-9]*$') {
        throw "E5 provenance build_id is malformed: $buildIdText"
    }
    $buildFlavor = "$($provenance.build_flavor)"
    if ($buildFlavor -notin @('Debug', 'Release') -or
            $actualBarLeaf -cnotmatch
                "-$([regex]::Escape($buildFlavor))-Rooted[.]bar$") {
        throw (
            'E5 provenance flavor/BAR mismatch: ' +
            "flavor=$buildFlavor bar=$actualBarLeaf"
        )
    }
    if ("$($provenance.package_profile)" -cnotmatch
            "^b$([regex]::Escape($buildIdText))-e5-consolidated-r[1-9][0-9]*$") {
        throw (
            'E5 provenance package profile/build mismatch: ' +
            "build_id=$buildIdText profile=$($provenance.package_profile)"
        )
    }
    $barStem = [IO.Path]::GetFileNameWithoutExtension($actualBarLeaf)
    $descriptorPattern =
        '^\.descriptor-' + [regex]::Escape($barStem) +
        '-(?<stamp>[0-9]{8}-[0-9]{6})[.]xml$'
    $descriptorMatch = [regex]::Match(
        "$($provenance.package_descriptor_name)",
        $descriptorPattern
    )
    if (-not $descriptorMatch.Success) {
        throw (
            'E5 provenance descriptor/BAR mismatch: ' +
            "descriptor=$($provenance.package_descriptor_name) " +
            "bar=$actualBarLeaf"
        )
    }
    $expectedStagingLeaf =
        ".staging-$barStem-$($descriptorMatch.Groups['stamp'].Value)"
    $actualStagingLeaf = Split-Path "$($provenance.staging_dir)" -Leaf
    if ($actualStagingLeaf -cne $expectedStagingLeaf) {
        throw (
            'E5 provenance staging/descriptor mismatch: ' +
            "expected=$expectedStagingLeaf " +
            "actual=$actualStagingLeaf"
        )
    }
    $provenanceArtifactVolume = "$($provenance.e5_artifact_volume)"
}
else {
    if ("$($provenance.bar_file)" -cne $actualBarLeaf) {
        throw "Provenance bar_file mismatch actual=$actualBarLeaf recorded=$($provenance.bar_file)"
    }
    $provenanceArtifactVolume = "$($provenance.artifact_volume)"
}
$provenanceHashes = [ordered]@{
    bar = Normalize-Sha256 "$($provenance.bar_sha256)"
    entry = Normalize-Sha256 "$($provenance.entry_sha256)"
    engine = Normalize-Sha256 "$($provenance.engine_sha256)"
    settings = Normalize-Sha256 "$($provenance.settings_sha256)"
}
foreach ($name in $expected.Keys) {
    if ($expected[$name] -ne $provenanceHashes[$name]) {
        throw "Explicit/provenance SHA mismatch component=$name explicit=$($expected[$name]) provenance=$($provenanceHashes[$name])"
    }
}
if ($isE1Experiment) {
    $mandatoryExperimentProperties = @(
        'build_flavor',
        'diagnostic_profile'
    )
    if ($ProductionE3Profile) {
        if ($isE5ConsolidatedProvenance) {
            # E5 preserves the audited E3 app entry while replacing the
            # engine artifact. Its provenance binds both bases and the E5
            # artifact gates instead of copying the older E1/E3 contract
            # fields. Runtime appmetrics below independently prove that the
            # native keyboard-arrival channel is present in the installed
            # entry before any latency result can become eligible.
            $mandatoryExperimentProperties += @(
                'e5_source_engine_sha256',
                'e5_profile',
                'e5_build_manifest_sha256',
                'e5_artifact_gate_sha256',
                'e5_default',
                'product_base_bar',
                'product_base_bar_sha256',
                'product_base_app_commit',
                'product_base_engine_sha256',
                'app_base_bar',
                'app_base_bar_sha256',
                'app_base_entry_sha256',
                'app_base_settings_sha256',
                'app_base_artifact_volume'
            )
        }
        else {
            $mandatoryExperimentProperties += @(
                'e1_runtime_defaults',
                'require_e3_pgo_use',
                'pgo_stage',
                'pgo_stage_complete_status',
                'pgo_stage_staged_engine_sha256',
                'pgo_stage_source_engine_sha256',
                'pgo_parent_e1_artifact_volume',
                'keyboard_state_contract',
                'keyboard_attribution',
                'keyboard_coverage',
                'keyboard_priority_default',
                'keyboard_metrics_default'
            )
        }
    }
    else {
        $mandatoryExperimentProperties += @(
            'e1_runtime_defaults',
            'require_e1_integrated',
            'e1_integrated_source_engine_sha256'
        )
    }
    foreach ($property in $mandatoryExperimentProperties) {
        if (-not ($provenance.PSObject.Properties.Name -contains $property)) {
            throw "Experiment provenance is missing mandatory property: $property"
        }
    }
    if ("$($provenance.build_flavor)" -cne 'Debug' -or
            "$($provenance.diagnostic_profile)" -cne 'debug-opt-in') {
        throw "Keyboard A/B requires the Debug diagnostic package because Release forces startup/keyboard metrics off: flavor=$($provenance.build_flavor) profile=$($provenance.diagnostic_profile)"
    }
    if (-not $isE5ConsolidatedProvenance -and
            "$($provenance.e1_runtime_defaults)" -cne
                'baseline-opt-in-process-restart') {
        throw "Unexpected E1 runtime contract: $($provenance.e1_runtime_defaults)"
    }
    if ($ProductionE3Profile) {
        if ($isE5ConsolidatedProvenance) {
            if ("$($provenance.e5_default)" -cne 'off' -or
                    "$($provenance.e5_profile)" -cnotmatch
                        '^bb10browser-2444-e5-consolidated-r[1-9][0-9]*$' -or
                    "$($provenance.e5_artifact_volume)" -cnotmatch
                        '^bb10browser-2444-artifacts-e5-consolidated-r[1-9][0-9]*$' -or
                    "$($provenance.app_base_artifact_volume)" -cne
                        'bb10browser-2444-artifacts-e3-pgo-use-r4') {
                throw 'Production E5 keyboard measurement contracts do not match the audited consolidated artifact.'
            }
            foreach ($hashProperty in @(
                    'e5_build_manifest_sha256',
                    'e5_artifact_gate_sha256',
                    'product_base_bar_sha256',
                    'product_base_engine_sha256',
                    'app_base_bar_sha256')) {
                [void](Normalize-Sha256 "$($provenance.$hashProperty)")
            }
            $e5AppEntryHash = Normalize-Sha256 `
                "$($provenance.app_base_entry_sha256)"
            $e5AppSettingsHash = Normalize-Sha256 `
                "$($provenance.app_base_settings_sha256)"
            if ($e5AppEntryHash -ne $expected.entry -or
                    $e5AppSettingsHash -ne $expected.settings) {
                throw "Production E5 app-base identity mismatch entry=$e5AppEntryHash settings=$e5AppSettingsHash"
            }
            $e1SourceEngineHash = Normalize-Sha256 `
                "$($provenance.e5_source_engine_sha256)"
        }
        else {
            if ($provenance.require_e3_pgo_use -isnot [bool] -or
                    $provenance.require_e3_pgo_use -ne $true) {
                throw 'Production E3 A/B refuses a BAR not packaged with require_e3_pgo_use=true.'
            }
            if ("$($provenance.pgo_stage)" -cne 'e3-use' -or
                    "$($provenance.pgo_stage_complete_status)" -cne 'pass') {
                throw "Production E3 PGO contract is incomplete stage=$($provenance.pgo_stage) status=$($provenance.pgo_stage_complete_status)"
            }
            $e3StagedEngineHash = Normalize-Sha256 `
                "$($provenance.pgo_stage_staged_engine_sha256)"
            if ($e3StagedEngineHash -ne $expected.engine) {
                throw "Production E3 staged engine hash mismatch provenance=$e3StagedEngineHash expected=$($expected.engine)"
            }
            if ("$($provenance.pgo_parent_e1_artifact_volume)" -cne
                    'bb10browser-2444-artifacts-e1-integrated-r3') {
                throw "Unexpected E3 parent E1 artifact volume: $($provenance.pgo_parent_e1_artifact_volume)"
            }
            if ("$($provenance.keyboard_state_contract)" -cne
                    '384-bytes+3x128+offsets-0-128-256' -or
                    "$($provenance.keyboard_attribution)" -cne
                        'newest-only-32ms-match-no-input-serialization' -or
                    "$($provenance.keyboard_coverage)" -cne
                        'native-web-key-events-only-ime-and-js-bridge-excluded' -or
                    "$($provenance.keyboard_priority_default)" -cne 'off' -or
                    "$($provenance.keyboard_metrics_default)" -cne 'off') {
                throw 'Production E3 keyboard measurement contracts do not match the audited engine.'
            }
            $e1SourceEngineHash = Normalize-Sha256 `
                "$($provenance.pgo_stage_source_engine_sha256)"
        }
    }
    else {
        if ($provenance.require_e1_integrated -isnot [bool] -or
                $provenance.require_e1_integrated -ne $true) {
            throw 'E1 A/B refuses a BAR not packaged with require_e1_integrated=true.'
        }
        # This is the unstripped artifact hash. expected.engine is the
        # independently verified installed/staged DSO after assemble-runtime.sh
        # strips its copy, so those two hashes must not be equated.
        $e1SourceEngineHash = Normalize-Sha256 `
            "$($provenance.e1_integrated_source_engine_sha256)"
    }
}

New-Item -ItemType Directory -Force $snapshotLocal | Out-Null
Copy-Item -LiteralPath $provenancePath `
    -Destination (Join-Path $work 'bar.provenance.json')
$payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::bb10browser44-interaction-ab-$token`n"
[IO.File]::WriteAllText($launchLocal, $payload, [Text.Encoding]::ASCII)

$snapshotCreated = $false
$deviceSessionStarted = $false
$lockHeld = $false
$script:lockAcquisitionAttempted = $false
$script:lockAcquisitionReconciled = $false
$restoreVerified = $false
$finalStopVerified = $false
$primaryError = $null
$restoreError = $null
$preservationInitialized = $false
$settingsWasPresent = $false
$snapshotKnobNames = @()
$snapshotHashes = @{}
$remoteMetricPaths = New-Object 'System.Collections.Generic.List[string]'
$remoteKeyboardPaths = New-Object 'System.Collections.Generic.List[string]'
$e1VariantVectors = [ordered]@{}
$runRows = @()
$activeRunDirectory = ''
$activeAppPid = 0

try {
    # From this point onward every exit path owns dname-scoped shutdown. A
    # wrong/stale install is still rejected before settings or test data are
    # changed, but the selected app is left stopped as promised.
    $preflightDisplayBrightness = Assert-DisplayAwake
    $script:lockAcquisitionAttempted = $true
    Acquire-DeviceLock
    $lockHeld = $true
    $script:lockAcquisitionReconciled = $true
    $deviceSessionStarted = $true
    Initialize-RemotePreservation
    $preservationInitialized = [bool]$PreserveDeviceArtifacts
    Stop-DNameProcesses
    Assert-NoSiblingBrowser

    $deviceHashes = [ordered]@{
        entry = Get-DeviceSha256 $installedEntry
        engine = Get-DeviceSha256 $installedEngine
        settings = Get-DeviceSha256 $installedSettings
    }
    foreach ($name in $deviceHashes.Keys) {
        if ($deviceHashes[$name] -ne $expected[$name]) {
            throw "Installed/provenance SHA mismatch component=$name installed=$($deviceHashes[$name]) expected=$($expected[$name])"
        }
    }

    # Transactional snapshot scope is deliberately narrow: settings.conf and
    # every top-level shared *.txt knob. Cookies, localStorage, IndexedDB,
    # HTTP cache and all appdata paths are never deleted or copied.
    Invoke-Device "mkdir -p '$remoteSharedDir'" | Out-Null
    $sourcePresenceOutput = Invoke-Device "if [ -f '$remoteSharedSettings' ]; then echo 1; else echo 0; fi"
    $sourcePresence = ($sourcePresenceOutput -join '').Trim()
    if ($sourcePresence -notin @('0', '1')) {
        throw "Invalid live settings presence marker: $sourcePresence"
    }
    $settingsWasPresent = $sourcePresence -eq '1'
    $snapshotKnobNames = @(Get-RemoteTopLevelTxtNames $remoteSharedDir)
    if ($settingsWasPresent) {
        $snapshotHashes['settings.conf'] = Get-DeviceSha256 $remoteSharedSettings
    }
    foreach ($name in $snapshotKnobNames) {
        $snapshotHashes[$name] = Get-DeviceSha256 "$remoteSharedDir/$name"
    }
    $snapshotCommand = 'set -e; umask 077; test ! -e "{0}"; test ! -L "{0}"; mkdir "{0}"; echo "{3}" > "{0}/.owner"; test -f "{0}/.owner"; test ! -L "{0}/.owner"; if [ -f "{1}" ] && [ ! -L "{1}" ]; then cp -p "{1}" "{0}/settings.conf"; echo 1 > "{0}/settings.present"; else test ! -L "{1}"; echo 0 > "{0}/settings.present"; fi; for f in "{2}"/*.txt; do [ -f "$f" ] || continue; [ ! -L "$f" ]; cp -p "$f" "{0}/"; done; sync' -f $remoteBackup, $remoteSharedSettings, $remoteSharedDir, $token
    Invoke-Device $snapshotCommand | Out-Null
    $snapshotCreated = $true
    $presence = (Invoke-Device "cat '$remoteBackup/settings.present'") -join ''
    $backupPresence = $presence.Trim()
    if ($backupPresence -notin @('0', '1') -or
            ($backupPresence -eq '1') -ne $settingsWasPresent) {
        throw "Snapshot settings presence mismatch live=$sourcePresence backup=$backupPresence"
    }
    $backupKnobNames = @(Get-RemoteTopLevelTxtNames $remoteBackup)
    if (($backupKnobNames -join "`n") -cne
            ($snapshotKnobNames -join "`n")) {
        throw 'Snapshot top-level *.txt set differs from live source'
    }
    if ($settingsWasPresent) {
        $backupHash = Get-DeviceSha256 "$remoteBackup/settings.conf"
        if ($backupHash -ne $snapshotHashes['settings.conf']) {
            throw "Snapshot settings.conf hash mismatch live=$($snapshotHashes['settings.conf']) backup=$backupHash"
        }
    }
    foreach ($name in $snapshotKnobNames) {
        $backupHash = Get-DeviceSha256 "$remoteBackup/$name"
        if ($backupHash -ne $snapshotHashes[$name]) {
            throw "Snapshot knob hash mismatch name=$name live=$($snapshotHashes[$name]) backup=$backupHash"
        }
    }
    if ($settingsWasPresent) {
        $local = Join-Path $snapshotLocal 'settings.conf'
        Copy-FromDevice "$remoteBackup/settings.conf" $local
        $localHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $local).Hash.ToLowerInvariant()
        if ($localHash -ne $snapshotHashes['settings.conf']) {
            throw "Local settings snapshot hash mismatch local=$localHash device=$($snapshotHashes['settings.conf'])"
        }
    }
    foreach ($name in $snapshotKnobNames) {
        $local = Join-Path $snapshotLocal $name
        Copy-FromDevice "$remoteBackup/$name" $local
        $localHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $local).Hash.ToLowerInvariant()
        if ($localHash -ne $snapshotHashes[$name]) {
            throw "Local knob snapshot hash mismatch name=$name local=$localHash device=$($snapshotHashes[$name])"
        }
    }

    Copy-FromDevice $installedSettings $installedSettingsLocal
    $downloadedInstalledHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $installedSettingsLocal).Hash.ToLowerInvariant()
    if ($downloadedInstalledHash -ne $expected.settings) {
        throw "Downloaded installed settings hash mismatch actual=$downloadedInstalledHash expected=$($expected.settings)"
    }
    if ($settingsWasPresent) {
        Copy-Item -LiteralPath (Join-Path $snapshotLocal 'settings.conf') -Destination $baseSettingsLocal
    }
    else {
        Copy-Item -LiteralPath $installedSettingsLocal -Destination $baseSettingsLocal
        # Legacy knobs are effective only when shared settings.conf is absent.
        foreach ($name in $snapshotKnobNames) {
            $key = $name.Substring(0, $name.Length - 4)
            $value = [IO.File]::ReadAllText((Join-Path $snapshotLocal $name)).Trim()
            Set-ConfigValue -Path $baseSettingsLocal -Name $key -Value $value
        }
    }

    foreach ($variant in @('A', 'B')) {
        Copy-Item -LiteralPath $baseSettingsLocal -Destination $variantFiles[$variant]
        Set-CommonMeasurementProfile -Path $variantFiles[$variant]
        if ($isE1Experiment) {
            $e1VariantVectors[$variant] = Set-E1VariantProfile `
                -Path $variantFiles[$variant] -Variant $variant
            Assert-E1VariantProfile -Path $variantFiles[$variant] `
                -Variant $variant
        }
        else {
            $value = if ($variant -eq 'A') { $AValue } else { $BValue }
            Set-ExperimentValue -Path $variantFiles[$variant] -Value $value
            if ($ForceJscJitOff) {
                Set-ConfigValue -Path $variantFiles[$variant] `
                    -Name 'jsc-jit' -Value 'off'
                Set-ConfigValue -Path $variantFiles[$variant] `
                    -Name 'jsc-regexp-jit' -Value 'off'
            }
        }
    }
    $differentKeys = @(Assert-OneVariableDifference `
        -APath $variantFiles.A -BPath $variantFiles.B)

    Copy-ToDevice -Local $launchLocal -Remote $remoteLaunch
    $sequence = @($Order.ToCharArray() | ForEach-Object { "$_" })
    $collectInteractionMetrics =
        -not $StartupOnly -and -not $KeyboardTypingPhase
    if ($KeyboardTypingPhase) {
        Write-Host "PHYSICAL_KEYBOARD_PHASE mode=manual-phone-input injection=none samples_per_run=$KeyboardSamplesPerPhase metrics=ram-backed"
    }
    for ($index = 0; $index -lt $sequence.Count; $index++) {
        $runNumber = $index + 1
        $variant = $sequence[$index]
        $variantValue = if ($variant -eq 'A') { $AValue } else { $BValue }
        $runDir = Join-Path $work ("run-{0:D2}-{1}" -f $runNumber, $variant)
        New-Item -ItemType Directory -Force $runDir | Out-Null
        $activeRunDirectory = $runDir
        $activeAppPid = 0

        Stop-DNameProcesses
        Assert-NoSiblingBrowser
        $settingsHash = Apply-VariantSettings -Variant $variant
        $startupAttempt = 1
        if ($StartupOnly) {
            $startupMeasurement = Invoke-StartupMeasurement `
                -RunNumber $runNumber -Variant $variant `
                -RunDirectory $runDir
            $startupAttempt = $startupMeasurement.Attempt
            $appPid = $startupMeasurement.AppPid
            $commit = $startupMeasurement.Commit
            $load = $startupMeasurement.Load
            $pageTiming = $startupMeasurement.PageTiming
        }
        else {
            [void](Assert-DisplayAwake)
            Remove-RemoteFileVerified -Path $remoteTiming
            Invoke-Device "cat '$remoteLaunch' > /pps/system/navigator/control" | Out-Null
            $appPid = Wait-AppPid
            $activeAppPid = $appPid
            $mapInfoPath = Join-Path $runDir `
                ("attempt-01-pid-{0}-mapinfo.txt" -f $appPid)
            try {
                Save-AppMapInfo -AppProcessId $appPid -Path $mapInfoPath
            }
            catch {
                Write-Warning "Could not save interaction map info run=$runNumber variant=$variant pid=$appPid error=$($_.Exception.Message)"
            }
        }
        $metricPath = ''
        $metricLocal = ''
        $metricLocalBytes = 0L
        $metricLocalHash = ''
        $keyboardMeasurement = New-KeyboardMeasurementResult
        $phaseCounts = [pscustomobject][ordered]@{
            'loading-vertical' = 0
            'loaded-vertical' = 0
            trackpad = 0
            horizontal = 0
        }
        if ($collectInteractionMetrics) {
            $metricPath = "/dev/shmem/bb10browser-interaction-$appPid.log"
            [void]$remoteMetricPaths.Add($metricPath)
            Wait-RemoteFile -Path $metricPath -TimeoutSeconds 45 `
                -AppProcessId $appPid
        }
        if (-not $StartupOnly) {
            Wait-RemoteFile -Path $remoteTiming -TimeoutSeconds 45 `
                -AppProcessId $appPid
            $commit = Wait-NavigationCommit `
                -TimeoutSeconds $CommitTimeoutSeconds -AppProcessId $appPid
        }

        if ($collectInteractionMetrics) {
            Invoke-GesturePhase -MetricPath $metricPath -Phase loading-vertical `
                -Instruction 'While the page is loading, make one vertical finger drag at a time' `
                -RunNumber $runNumber -Variant $variant | Out-Null
        }
        if (-not $StartupOnly) {
            $load = Wait-NavigationLoad -Generation $commit.Generation `
                -TimeoutSeconds $LoadTimeoutSeconds -AppProcessId $appPid
        }
        if ($collectInteractionMetrics) {
            Start-Sleep -Seconds 2
            Invoke-GesturePhase -MetricPath $metricPath -Phase loaded-vertical `
                -Instruction 'On the loaded page, make one vertical finger drag at a time' `
                -RunNumber $runNumber -Variant $variant | Out-Null
            Invoke-GesturePhase -MetricPath $metricPath -Phase trackpad `
                -Instruction 'Use one distinct up/down trackpad scroll burst at a time' `
                -RunNumber $runNumber -Variant $variant | Out-Null
            Invoke-GesturePhase -MetricPath $metricPath -Phase horizontal `
                -Instruction 'Make one clearly horizontal finger slide at a time' `
                -RunNumber $runNumber -Variant $variant | Out-Null
        }
        if (-not $StartupOnly) {
            $pageTiming = Wait-PageTiming -Generation $commit.Generation `
                -AppProcessId $appPid
        }
        if ($KeyboardTypingPhase) {
            $fixtureSettleSeconds = if ($PackagedKeyboardFixture) {
                13
            } else {
                2
            }
            Start-Sleep -Seconds $fixtureSettleSeconds
            $metricsExpected = Test-E1KeyboardMetricsExpected `
                -Variant $variant
            $keyboardMeasurement = Invoke-KeyboardTypingMeasurement `
                -AppProcessId $appPid -RunNumber $runNumber `
                -Variant $variant -RunDirectory $runDir `
                -MetricsExpected $metricsExpected
        }

        # Stop only this package and all children rooted under its /apps path.
        # Copy only after no writer remains and three size samples agree.
        Stop-DNameProcesses
        if ($collectInteractionMetrics) {
            $metricBytes = Wait-StableRemoteSize -Path $metricPath
            $metricRemoteHash = Get-DeviceSha256 $metricPath
            $metricLocal = Join-Path $runDir 'interaction.log'
            Copy-FromDevice $metricPath $metricLocal
            $metricLocalHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $metricLocal).Hash.ToLowerInvariant()
            $metricLocalBytes = (Get-Item -LiteralPath $metricLocal).Length
            if ($metricLocalBytes -ne $metricBytes -or $metricLocalHash -ne $metricRemoteHash) {
                throw "Stable metric copy mismatch run=$runNumber remote_bytes=$metricBytes local_bytes=$metricLocalBytes remote_sha=$metricRemoteHash local_sha=$metricLocalHash"
            }
            $phaseCounts = Get-PhaseCounts -MetricFile $metricLocal
        }

        $timingBytes = Wait-StableRemoteSize -Path $remoteTiming -StableSamples 2
        $timingRemoteHash = Get-DeviceSha256 $remoteTiming
        $timingLocal = Join-Path $runDir 'startup-timing.log'
        Copy-FromDevice $remoteTiming $timingLocal
        $timingLocalHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $timingLocal).Hash.ToLowerInvariant()
        if ((Get-Item -LiteralPath $timingLocal).Length -ne $timingBytes -or
                $timingLocalHash -ne $timingRemoteHash) {
            throw "Stable timing copy mismatch run=$runNumber"
        }
        $timing = Get-TimingSummary -TimingFile $timingLocal `
            -Generation $commit.Generation

        $row = [ordered]@{
            run = $runNumber
            sequence = $Order
            variant = $variant
            experiment = $effectiveExperiment
            startup_only = [bool]$StartupOnly
            startup_attempt = $startupAttempt
            value = $variantValue
            canonical_value = if ($variant -eq 'A') {
                $canonicalAValue
            } else { $canonicalBValue }
            pid = $appPid
            navigation_generation = $timing.generation
            navigation_uri = $timing.uri
            settings_sha256 = $settingsHash
            interaction_file = $metricLocal
            interaction_bytes = $metricLocalBytes
            interaction_sha256 = $metricLocalHash
            loading_vertical_inputs = $phaseCounts.'loading-vertical'
            loaded_vertical_inputs = $phaseCounts.'loaded-vertical'
            trackpad_inputs = $phaseCounts.trackpad
            horizontal_inputs = $phaseCounts.horizontal
            keyboard_typing_phase = [bool]$KeyboardTypingPhase
            keyboard_requested_samples = `
                $keyboardMeasurement.requested_samples
            keyboard_physical_input_required = `
                $keyboardMeasurement.physical_input_required
            keyboard_physical_input_count_verified = `
                $keyboardMeasurement.physical_input_count_verified
            keyboard_complete_metric_sample_count_verified = `
                $keyboardMeasurement.complete_metric_sample_count_verified
            keyboard_response_rate_measured = `
                $keyboardMeasurement.response_rate_measured
            keyboard_injected_input = $keyboardMeasurement.injected_input
            keyboard_metrics_expected = $keyboardMeasurement.metrics_expected
            keyboard_metrics_available = `
                $keyboardMeasurement.metrics_available
            keyboard_comparison_eligible = `
                $keyboardMeasurement.comparison_eligible
            keyboard_metrics_status = $keyboardMeasurement.status
            keyboard_metrics_file = $keyboardMeasurement.file
            keyboard_metrics_bytes = $keyboardMeasurement.bytes
            keyboard_metrics_sha256 = $keyboardMeasurement.sha256
            keyboard_app_metrics_file = $keyboardMeasurement.app_file
            keyboard_app_metrics_bytes = $keyboardMeasurement.app_bytes
            keyboard_app_metrics_sha256 = $keyboardMeasurement.app_sha256
            keyboard_raw_arrival_count = `
                $keyboardMeasurement.raw_arrival_count
            keyboard_arrival_count = $keyboardMeasurement.arrival_count
            keyboard_arrivals_after_target_discarded = `
                $keyboardMeasurement.arrivals_after_target_discarded
            keyboard_dispatch_count = $keyboardMeasurement.dispatch_count
            keyboard_k1_published_count = `
                $keyboardMeasurement.k1_published_count
            keyboard_arrival_to_dispatch_percent = `
                $keyboardMeasurement.arrival_to_dispatch_percent
            keyboard_dispatch_to_present_percent = `
                $keyboardMeasurement.dispatch_to_present_percent
            keyboard_arrival_to_present_percent = `
                $keyboardMeasurement.arrival_to_present_percent
            keyboard_raw_sample_count = `
                $keyboardMeasurement.raw_sample_count
            keyboard_sample_count = $keyboardMeasurement.sample_count
            keyboard_samples_after_target_discarded = `
                $keyboardMeasurement.samples_after_target_discarded
            keyboard_visible_upload_count = `
                $keyboardMeasurement.visible_upload_count
            keyboard_visible_upload_percent = `
                $keyboardMeasurement.visible_upload_percent
            keyboard_input_to_dispatch_p50_ms = `
                $keyboardMeasurement.input_to_dispatch_p50_ms
            keyboard_input_to_dispatch_p95_ms = `
                $keyboardMeasurement.input_to_dispatch_p95_ms
            keyboard_dispatch_to_handled_p50_ms = `
                $keyboardMeasurement.dispatch_to_handled_p50_ms
            keyboard_dispatch_to_handled_p95_ms = `
                $keyboardMeasurement.dispatch_to_handled_p95_ms
            keyboard_handled_to_scene_p50_ms = `
                $keyboardMeasurement.handled_to_scene_p50_ms
            keyboard_handled_to_scene_p95_ms = `
                $keyboardMeasurement.handled_to_scene_p95_ms
            keyboard_input_to_swap_p50_ms = `
                $keyboardMeasurement.input_to_swap_p50_ms
            keyboard_input_to_swap_p95_ms = `
                $keyboardMeasurement.input_to_swap_p95_ms
            keyboard_dispatch_to_swap_p50_ms = `
                $keyboardMeasurement.dispatch_to_swap_p50_ms
            keyboard_dispatch_to_swap_p95_ms = `
                $keyboardMeasurement.dispatch_to_swap_p95_ms
            keyboard_handled_to_swap_p50_ms = `
                $keyboardMeasurement.handled_to_swap_p50_ms
            keyboard_handled_to_swap_p95_ms = `
                $keyboardMeasurement.handled_to_swap_p95_ms
            keyboard_scene_to_swap_p50_ms = `
                $keyboardMeasurement.scene_to_swap_p50_ms
            keyboard_scene_to_swap_p95_ms = `
                $keyboardMeasurement.scene_to_swap_p95_ms
            prefault_ms = $timing.prefault_ms
            nav_commit_ms = $timing.nav_commit_ms
            nav_load_finished_ms = $timing.nav_load_finished_ms
            fcp_ms = $timing.fcp_ms
            fcp_complete = $timing.fcp_complete
            load_event_ms = $timing.load_event_ms
            process_nav_start_ms = $timing.process_nav_start_ms
            process_nav_commit_ms = $timing.process_nav_commit_ms
            process_fcp_ms = $timing.process_fcp_ms
            process_load_event_ms = $timing.process_load_event_ms
            process_load_finished_ms = $timing.process_load_finished_ms
            commit_evidence = "$($commit.Line)"
            load_evidence = "$($load.Line)"
            page_timing_evidence = "$($pageTiming.Line)"
        }
        $runRows += [pscustomobject]$row
        [pscustomobject]$row | ConvertTo-Json -Depth 5 |
            Set-Content -Encoding ASCII (Join-Path $runDir 'run.json')
        if ($PreserveDeviceArtifacts -and $preservationInitialized) {
            if ($collectInteractionMetrics) {
                Preserve-RemoteFileIfPresent -Path $metricPath `
                    -Label ("interaction-run-{0:D2}.log" -f $runNumber)
            }
            foreach ($keyboardPath in @($remoteKeyboardPaths)) {
                Preserve-RemoteFileIfPresent -Path $keyboardPath `
                    -Label ("keyboard-run-{0:D2}-{1}" -f
                        $runNumber, (@($keyboardPath -split '/')[-1]))
            }
            Preserve-RemoteFileIfPresent -Path $remoteTiming `
                -Label ("timing-run-{0:D2}.log" -f $runNumber)
        }
        elseif (-not $PreserveDeviceArtifacts) {
            if ($collectInteractionMetrics) {
                Invoke-Device "rm -f '$metricPath' '$remoteTiming'" `
                    -AllowFailure | Out-Null
            }
            else {
                Invoke-Device "rm -f '$remoteTiming'" `
                    -AllowFailure | Out-Null
            }
        }
        $activeRunDirectory = ''
        $activeAppPid = 0
        if ($index -lt ($sequence.Count - 1) -and
                $InterRunCooldownSeconds -gt 0) {
            Write-Host "EGL_TEARDOWN_COOLDOWN seconds=$InterRunCooldownSeconds after_run=$runNumber"
            Start-Sleep -Seconds $InterRunCooldownSeconds
            $remaining = @(Get-DNameProcesses)
            if ($remaining.Count -gt 0) {
                throw "DName process reappeared during EGL teardown cooldown: $($remaining.Line -join ' | ')"
            }
        }
    }

    $comparisonValid = @($runRows | Where-Object {
        [int]$_.startup_attempt -ne 1
    }).Count -eq 0
    $fcpComparisonValid = @($runRows | Where-Object {
        -not [bool]$_.fcp_complete
    }).Count -eq 0
    $keyboardComparisonValid = $false
    $keyboardResponseRateMeasured = $false
    if ($KeyboardTypingPhase) {
        $keyboardComparisonValid =
            @($runRows | Where-Object {
                -not [bool]$_.keyboard_metrics_available -or
                -not [bool]$_.keyboard_complete_metric_sample_count_verified -or
                [int]$_.keyboard_sample_count -ne
                    [int]$_.keyboard_requested_samples
            }).Count -eq 0
        $keyboardResponseRateMeasured =
            @($runRows | Where-Object {
                -not [bool]$_.keyboard_response_rate_measured -or
                -not [bool]$_.keyboard_physical_input_count_verified -or
                [int]$_.keyboard_arrival_count -ne
                    [int]$_.keyboard_requested_samples
            }).Count -eq 0
    }
    $keyboardQuantitativeComparisonValid =
        $keyboardComparisonValid -and $keyboardResponseRateMeasured
    $summary = [ordered]@{
        created_utc = [DateTime]::UtcNow.ToString('o')
        experiment = $effectiveExperiment
        experiment_mode = if ($isE1Experiment) { 'e1' } else { 'legacy' }
        e1_experiment = if ($isE1Experiment) { $E1Experiment } else { '' }
        e1_c1_selected_winners = $e1SelectedWinners
        e1_c1_effective_winners = $e1EffectiveWinners
        e1_full_baseline_vector = if ($isE1Experiment) {
            $e1BaselineVector
        } else {
            $null
        }
        e1_variant_vectors = if ($isE1Experiment) {
            $e1VariantVectors
        } else {
            $null
        }
        a_value = $AValue
        b_value = $BValue
        a_canonical_value = $canonicalAValue
        b_canonical_value = $canonicalBValue
        order = $Order
        startup_only = [bool]$StartupOnly
        interaction_metrics_collected = [bool]$collectInteractionMetrics
        keyboard_typing_phase = [bool]$KeyboardTypingPhase
        production_e3_profile = [bool]$ProductionE3Profile
        packaged_keyboard_fixture = [bool]$PackagedKeyboardFixture
        preserve_device_artifacts = [bool]$PreserveDeviceArtifacts
        preserved_var_root = if ($PreserveDeviceArtifacts) {
            $remoteVarPreserve
        } else { '' }
        preserved_shared_root = if ($PreserveDeviceArtifacts) {
            $remoteSharedPreserve
        } else { '' }
        preserved_shmem_root = if ($PreserveDeviceArtifacts) {
            $remoteShmemPreserve
        } else { '' }
        keyboard_samples_per_phase = $KeyboardSamplesPerPhase
        keyboard_comparison_valid = $false
        keyboard_latency_comparison_valid = $keyboardComparisonValid
        keyboard_response_rate_measured = $keyboardResponseRateMeasured
        keyboard_response_rate_comparison_valid =
            $keyboardResponseRateMeasured
        keyboard_quantitative_comparison_valid =
            $keyboardQuantitativeComparisonValid
        keyboard_text_correctness_verified = $false
        keyboard_comparison_scope =
            'first-n-native-arrivals+matched-dispatches+presentations'
        jsc_jit_fixed_off = [bool]((
                $isE1Experiment -and -not $ProductionE3Profile) -or
            $ForceJscJitOff)
        allow_missing_fcp = [bool]$AllowMissingFcp
        startup_navigation_retries = $StartupNavigationRetries
        inter_run_cooldown_seconds = $InterRunCooldownSeconds
        comparison_valid = $comparisonValid
        fcp_comparison_valid = $fcpComparisonValid
        preflight_display_brightness = $preflightDisplayBrightness
        differing_settings_keys = $differentKeys
        dname = $DName
        device = $DeviceHost
        expected_host = $ExpectedHost
        expected_navigation_uri = if ($PackagedKeyboardFixture) {
            $packagedKeyboardUri
        } else { '' }
        bar_rel = $BarRel
        provenance_rel = $ProvenanceRel
        provenance_sha256 = $actualProvenanceHash
        bar_sha256 = $expected.bar
        installed_entry_sha256 = $expected.entry
        installed_engine_sha256 = $expected.engine
        installed_settings_sha256 = $expected.settings
        app_commit = "$($provenance.app_commit)"
        artifact_volume = $provenanceArtifactVolume
        e1_integrated_source_engine_sha256 = if ($isE1Experiment) {
            $e1SourceEngineHash
        } else {
            ''
        }
        settings_was_present = $settingsWasPresent
        snapshot_top_level_txt = $snapshotKnobNames
        snapshot_sha256 = $snapshotHashes
        runs = $runRows
    }
    [pscustomobject]$summary | ConvertTo-Json -Depth 8 |
        Set-Content -Encoding ASCII (Join-Path $work 'summary.json')
    $runRows | Export-Csv -NoTypeInformation -Encoding ASCII `
        (Join-Path $work 'summary.csv')
    if ($StartupOnly -and -not $comparisonValid) {
        throw 'Startup A/B block is invalid for comparison because at least one run required a retry'
    }
}
catch {
    $primaryError = $_
    if (-not $StartupOnly -and
            -not [string]::IsNullOrWhiteSpace($activeRunDirectory)) {
        try {
            Save-StartupFailureDiagnostics -AppProcessId $activeAppPid `
                -RunDirectory $activeRunDirectory -Attempt 1
        }
        catch {
            Write-Warning "Interaction failure diagnostics could not be saved run_dir=$activeRunDirectory pid=$activeAppPid error=$($_.Exception.Message)"
        }
    }
}
finally {
    if ($script:lockAcquisitionAttempted -and
            -not $lockHeld -and
            -not $script:lockAcquisitionReconciled) {
        try {
            Reconcile-UnconfirmedDeviceLockAcquisition
        }
        catch {
            $restoreError = [Exception]::new(
                "unconfirmed lock acquisition reconciliation failed: $($_.Exception.Message)")
        }
    }
    $stoppedForRestore = $false
    if ($deviceSessionStarted) {
        try {
            Stop-DNameProcesses
            $stoppedForRestore = $true
        }
        catch { $restoreError = [Exception]::new($_.Exception.Message) }
    }

    if ($snapshotCreated) {
        if (-not $stoppedForRestore) {
            $message = 'Exact settings restore withheld because dname shutdown was not proven'
            if ($restoreError) {
                $restoreError = [Exception]::new("$($restoreError.Message); $message")
            }
            else { $restoreError = [Exception]::new($message) }
        }
        else {
            $journalCreated = $false
            $restoreCommitStarted = $false
            try {
                # Revalidate the immutable backup before touching live files.
                $backupPresenceText = ((Invoke-Device `
                    "cat '$remoteBackup/settings.present'") -join '').Trim()
                if ($backupPresenceText -notin @('0', '1') -or
                        ($backupPresenceText -eq '1') -ne $settingsWasPresent) {
                    throw 'Device rollback snapshot presence marker changed'
                }
                $backupNames = @(Get-RemoteTopLevelTxtNames $remoteBackup)
                if (($backupNames -join "`n") -cne
                        ($snapshotKnobNames -join "`n")) {
                    throw 'Device rollback snapshot knob set changed'
                }
                if ($settingsWasPresent) {
                    $backupHash = Get-DeviceSha256 "$remoteBackup/settings.conf"
                    if ($backupHash -ne $snapshotHashes['settings.conf']) {
                        throw "Device rollback settings hash changed expected=$($snapshotHashes['settings.conf']) actual=$backupHash"
                    }
                }
                foreach ($name in $snapshotKnobNames) {
                    $backupHash = Get-DeviceSha256 "$remoteBackup/$name"
                    if ($backupHash -ne $snapshotHashes[$name]) {
                        throw "Device rollback knob hash changed name=$name expected=$($snapshotHashes[$name]) actual=$backupHash"
                    }
                }

                # Stage the exact backup on the destination filesystem. cp -p
                # plus same-filesystem mv preserves the original metadata.
                $stageCopies = @()
                if ($settingsWasPresent) {
                    $stageCopies += "cp -p '$remoteBackup/settings.conf' '$remoteRestoreStage/settings.conf'"
                }
                $stageCopyText = if ($stageCopies.Count -gt 0) {
                    $stageCopies -join '; '
                } else { ':' }
                Invoke-Device "set -e; test ! -e '$remoteRestoreStage'; test ! -L '$remoteRestoreStage'; mkdir '$remoteRestoreStage'; echo '$token' > '$remoteRestoreStage/.owner'; test -f '$remoteRestoreStage/.owner'; test ! -L '$remoteRestoreStage/.owner'; $stageCopyText; sync" | Out-Null
                if ($settingsWasPresent) {
                    $stageHash = Get-DeviceSha256 "$remoteRestoreStage/settings.conf"
                    if ($stageHash -ne $snapshotHashes['settings.conf']) {
                        throw "Restore stage settings hash mismatch expected=$($snapshotHashes['settings.conf']) actual=$stageHash"
                    }
                }

                # Journal the currently applied variant. If any commit or
                # post-commit verification step fails, roll this state back.
                $journalCommand = 'set -e; test ! -e "{0}"; test ! -L "{0}"; mkdir "{0}"; echo "{2}" > "{0}/.owner"; test -f "{0}/.owner"; test ! -L "{0}/.owner"; if [ -f "{1}" ] && [ ! -L "{1}" ]; then cp -p "{1}" "{0}/settings.conf"; echo 1 > "{0}/settings.present"; else test ! -L "{1}"; echo 0 > "{0}/settings.present"; fi; sync' -f $remoteRestoreJournal, $remoteSharedSettings, $token
                Invoke-Device $journalCommand | Out-Null
                $journalCreated = $true

                $stageMoves = @()
                if ($settingsWasPresent) {
                    $stageMoves += "mv '$remoteRestoreStage/settings.conf' '$remoteSharedSettings'"
                }
                $stageMoveText = if ($stageMoves.Count -gt 0) {
                    $stageMoves -join '; '
                } else { ':' }
                $restoreCommitStarted = $true
                $commitCommand = if ($PreserveDeviceArtifacts) {
                    $beforeRestore =
                        "$remoteSharedPreserve/settings-before-restore.conf"
                    (
                        "set -e; test -d '$remoteSharedPreserve'; " +
                        "test ! -L '$remoteSharedPreserve'; " +
                        "if [ -e '$remoteSharedSettings' ] || " +
                        "[ -L '$remoteSharedSettings' ]; then " +
                        "test -f '$remoteSharedSettings'; " +
                        "test ! -L '$remoteSharedSettings'; " +
                        "test ! -e '$beforeRestore'; " +
                        "test ! -L '$beforeRestore'; " +
                        "mv '$remoteSharedSettings' '$beforeRestore'; fi; " +
                        "test ! -e '$remoteSharedSettings'; " +
                        "test ! -L '$remoteSharedSettings'; " +
                        "$stageMoveText; sync"
                    )
                }
                else {
                    'set -e; rm -f "{0}"; {1}; sync' -f
                        $remoteSharedSettings, $stageMoveText
                }
                Invoke-Device $commitCommand | Out-Null

                $actualNames = @(Get-RemoteTopLevelTxtNames $remoteSharedDir)
                if (($actualNames -join "`n") -cne
                        ($snapshotKnobNames -join "`n")) {
                    throw "Restored top-level *.txt set mismatch expected=$($snapshotKnobNames -join ',') actual=$($actualNames -join ',')"
                }
                $settingsPresentText = ((Invoke-Device `
                    "if [ -f '$remoteSharedSettings' ]; then echo 1; else echo 0; fi") -join '').Trim()
                if ($settingsPresentText -notin @('0', '1') -or
                        ($settingsPresentText -eq '1') -ne $settingsWasPresent) {
                    throw "Restored settings.conf presence mismatch expected=$settingsWasPresent actual=$settingsPresentText"
                }
                if ($settingsWasPresent) {
                    $actualHash = Get-DeviceSha256 $remoteSharedSettings
                    if ($actualHash -ne $snapshotHashes['settings.conf']) {
                        throw "Restored settings.conf content mismatch expected=$($snapshotHashes['settings.conf']) actual=$actualHash"
                    }
                }
                foreach ($name in $snapshotKnobNames) {
                    $actualHash = Get-DeviceSha256 "$remoteSharedDir/$name"
                    if ($actualHash -ne $snapshotHashes[$name]) {
                        throw "Restored knob content mismatch name=$name expected=$($snapshotHashes[$name]) actual=$actualHash"
                    }
                }
                $restoreVerified = $true
            }
            catch {
                $restoreFailure = $_.Exception.Message
                if ($journalCreated -and $restoreCommitStarted) {
                    try {
                        $rollbackCommand = if ($PreserveDeviceArtifacts) {
                            $failedRestore =
                                "$remoteSharedPreserve/settings-failed-restore.conf"
                            (
                                "set -e; test -d '$remoteSharedPreserve'; " +
                                "test ! -L '$remoteSharedPreserve'; " +
                                "if [ -e '$remoteSharedSettings' ] || " +
                                "[ -L '$remoteSharedSettings' ]; then " +
                                "test -f '$remoteSharedSettings'; " +
                                "test ! -L '$remoteSharedSettings'; " +
                                "test ! -e '$failedRestore'; " +
                                "test ! -L '$failedRestore'; " +
                                "mv '$remoteSharedSettings' '$failedRestore'; " +
                                "fi; test ! -e '$remoteSharedSettings'; " +
                                "test ! -L '$remoteSharedSettings'; " +
                                "if [ `"`$(cat " +
                                "'$remoteRestoreJournal/settings.present')`" " +
                                "= 1 ]; then cp -p " +
                                "'$remoteRestoreJournal/settings.conf' " +
                                "'$remoteSharedSettings'; fi; sync"
                            )
                        }
                        else {
                            'set -e; rm -f "{0}"; if [ "$(cat "{1}/settings.present")" = 1 ]; then cp -p "{1}/settings.conf" "{0}"; fi; sync' -f
                                $remoteSharedSettings, $remoteRestoreJournal
                        }
                        Invoke-Device $rollbackCommand | Out-Null
                    }
                    catch {
                        $restoreFailure = "$restoreFailure; rollback-journal failed: $($_.Exception.Message)"
                    }
                }
                if ($restoreError) {
                    $restoreError = [Exception]::new(
                        "$($restoreError.Message); $restoreFailure")
                }
                else { $restoreError = [Exception]::new($restoreFailure) }
            }
        }
    }

    # Always leave this dname stopped. Never use broad process-name
    # cleanup because Release and Debug may coexist on the device.
    if ($deviceSessionStarted) {
        try {
            Stop-DNameProcesses
            $finalStopVerified = $true
        }
        catch {
            if ($restoreError) {
                $restoreError = [Exception]::new(
                    "$($restoreError.Message); final stop: $($_.Exception.Message)")
            } else { $restoreError = [Exception]::new($_.Exception.Message) }
        }
    }
    if ($deviceSessionStarted -and $finalStopVerified) {
        if ($PreserveDeviceArtifacts -and $preservationInitialized) {
            foreach ($metricPath in $remoteMetricPaths) {
                Preserve-RemoteFileIfPresent -Path $metricPath `
                    -Label (@($metricPath -split '/')[-1])
            }
            foreach ($keyboardPath in $remoteKeyboardPaths) {
                Preserve-RemoteFileIfPresent -Path $keyboardPath `
                    -Label (@($keyboardPath -split '/')[-1])
            }
            Preserve-RemoteFileIfPresent -Path $remoteTiming `
                -Label 'final-timing.log'
            Preserve-RemoteFileIfPresent -Path $remoteLaunch `
                -Label 'launch.pps'
            Preserve-RemoteFileIfPresent `
                -Path "$remoteSharedSettings.new-$token" `
                -Label 'unpublished-settings.conf'
        }
        elseif (-not $PreserveDeviceArtifacts) {
            foreach ($metricPath in $remoteMetricPaths) {
                Invoke-Device "rm -f '$metricPath'" `
                    -AllowFailure | Out-Null
            }
            foreach ($keyboardPath in $remoteKeyboardPaths) {
                Invoke-Device "rm -f '$keyboardPath'" `
                    -AllowFailure | Out-Null
            }
            Invoke-Device "rm -f '$remoteTiming' '$remoteLaunch' '$remoteSharedSettings.new-$token'" -AllowFailure | Out-Null
        }
    }

    $safeState = $finalStopVerified -and
        (-not $snapshotCreated -or $restoreVerified) -and
        (-not $restoreError)
    if ($safeState) {
        if ($snapshotCreated -and $restoreVerified) {
            try {
                $journalPresence = ((Invoke-Device `
                    "cat '$remoteRestoreJournal/settings.present'") -join '').Trim()
                if ($journalPresence -notin @('0', '1')) {
                    throw 'Restore journal settings presence marker is invalid'
                }
                $journalExpectedNames =
                    @('.owner', 'settings.present')
                if ($journalPresence -eq '1') {
                    $journalExpectedNames += 'settings.conf'
                }
                Remove-RemoteOwnedDirectory -Directory $remoteRestoreStage `
                    -ExpectedNames @('.owner')
                Remove-RemoteOwnedDirectory -Directory $remoteRestoreJournal `
                    -ExpectedNames $journalExpectedNames
            }
            catch {
                $restoreError = [Exception]::new(
                    "owned restore-state cleanup: $($_.Exception.Message)")
            }
        }
        if ($lockHeld -and -not $restoreError) {
            try {
                Release-DeviceLock
                $lockHeld = $false
            }
            catch { $restoreError = [Exception]::new($_.Exception.Message) }
        }
        if (-not $primaryError -and -not $restoreError -and
                $snapshotCreated -and $restoreVerified) {
            $backupExpectedNames = @('.owner', 'settings.present') +
                $snapshotKnobNames
            if ($settingsWasPresent) {
                $backupExpectedNames += 'settings.conf'
            }
            try {
                Remove-RemoteOwnedDirectory -Directory $remoteBackup `
                    -ExpectedNames $backupExpectedNames
            }
            catch {
                $restoreError = [Exception]::new(
                    "owned snapshot cleanup: $($_.Exception.Message)")
            }
        }
    }
}

if ($restoreError) {
    $primaryMessage = if ($primaryError) { $primaryError.Exception.Message } else { 'none' }
    throw "Interaction A/B restore/stop failed (device backup preserved at $remoteBackup): primary=$primaryMessage restore=$($restoreError.Message)"
}
if ($primaryError) { throw $primaryError }
if (-not $restoreVerified) {
    throw 'Interaction A/B completed without a verified exact settings restore'
}

if ($StartupOnly) {
    "STARTUP_AB_OK experiment=$effectiveExperiment order=$Order runs=$($runRows.Count) result=$work"
}
elseif ($KeyboardTypingPhase) {
    $keyboardComparisonValid = @($runRows | Where-Object {
        -not [bool]$_.keyboard_metrics_available -or
        -not [bool]$_.keyboard_complete_metric_sample_count_verified -or
        [int]$_.keyboard_sample_count -ne
            [int]$_.keyboard_requested_samples
    }).Count -eq 0
    $keyboardResponseRateMeasured = @($runRows | Where-Object {
        -not [bool]$_.keyboard_response_rate_measured -or
        -not [bool]$_.keyboard_physical_input_count_verified -or
        [int]$_.keyboard_arrival_count -ne
            [int]$_.keyboard_requested_samples
    }).Count -eq 0
    $keyboardQuantitativeComparisonValid =
        $keyboardComparisonValid -and $keyboardResponseRateMeasured
    "KEYBOARD_AB_OK experiment=$effectiveExperiment order=$Order runs=$($runRows.Count) latency_comparison_valid=$keyboardComparisonValid response_rate_measured=$keyboardResponseRateMeasured quantitative_comparison_valid=$keyboardQuantitativeComparisonValid overall_comparison_valid=false result=$work"
    foreach ($row in $runRows) {
        "KEYBOARD_RUN run=$($row.run) variant=$($row.variant) status=$($row.keyboard_metrics_status) arrivals=$($row.keyboard_arrival_count) dispatches=$($row.keyboard_dispatch_count) presentations=$($row.keyboard_sample_count) arrival_to_dispatch_percent=$($row.keyboard_arrival_to_dispatch_percent) dispatch_to_present_percent=$($row.keyboard_dispatch_to_present_percent) arrival_to_present_percent=$($row.keyboard_arrival_to_present_percent) physical_input_count_verified=$($row.keyboard_physical_input_count_verified) input_to_dispatch_p95_ms=$($row.keyboard_input_to_dispatch_p95_ms) dispatch_to_handled_p95_ms=$($row.keyboard_dispatch_to_handled_p95_ms) handled_to_scene_p95_ms=$($row.keyboard_handled_to_scene_p95_ms) scene_to_swap_p95_ms=$($row.keyboard_scene_to_swap_p95_ms) input_to_swap_p95_ms=$($row.keyboard_input_to_swap_p95_ms)"
    }
    if (-not $keyboardComparisonValid) {
        "KEYBOARD_COMPARISON_LIMIT one_or_more_variants_lack_verified_complete_metric_window=true reason=observation-unavailable-or-incomplete-window"
    }
    if (-not $keyboardResponseRateMeasured) {
        "KEYBOARD_COMPARISON_LIMIT response_rate_unmeasured=true reason=app-native-counter-unavailable-or-incomplete"
    }
    "KEYBOARD_COMPARISON_LIMIT overall_comparison_valid=false reason=typed-text-and-visible-caret-correctness-remain-user-assisted"
}
else {
    "INTERACTION_AB_OK experiment=$effectiveExperiment order=$Order runs=$($runRows.Count) result=$work"
    $variantOrdinals = @{ A = 0; B = 0 }
    $analyzerInputs = @()
    foreach ($row in $runRows) {
        $variantOrdinals[$row.variant] = [int]$variantOrdinals[$row.variant] + 1
        $label = "$($row.variant)$($variantOrdinals[$row.variant])"
        $analyzerInputs += "$label=$($row.interaction_file)"
    }
    "ANALYZE_WITH=python tools/device/analyze-interaction-metrics.py $($analyzerInputs -join ' ')"
}
