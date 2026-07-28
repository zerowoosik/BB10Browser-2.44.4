[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9]{8}-[0-9]{6}-[0-9a-f]{8}$')]
    [string]$Token,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9]{8}-[0-9]{6}-[0-9a-f]{8}$')]
    [string]$TemplateFailureToken,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedCollectionCollectorSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedRecoveryCollectorSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedRecoveryScriptSha256
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$utf8NoBom = New-Object Text.UTF8Encoding($false)
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$resultSet = 'b142-general-web-v1'
$pgoSession = 'b142-e2-general-web-v1'
$runId = 'r01-debug-local-core-smoke'
$dName =
    'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b'
$deviceHost = '169.254.0.1'
$target = "root@$deviceHost"
$puttyDir = 'C:\bb10dev\bb10ssh\putty'
$plink = Join-Path $puttyDir 'PLINK.EXE'
$pscp = Join-Path $puttyDir 'PSCP.EXE'
$keyPath = 'C:\bb10dev\bb10ssh\private.ppk'
$docker =
    'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$imageRef = 'bb10browser-clang17-qnx:2444-r1'
$expectedImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$resultRoot = Join-Path $root "device-results\$resultSet"
$work = Join-Path $resultRoot "$pgoSession-debug-$Token"
$templateRoot = Join-Path $resultRoot `
    "$pgoSession-debug-$TemplateFailureToken"
$templateFailurePath =
    Join-Path $templateRoot 'COLLECTOR_FAILURE.json'
$resultPath = Join-Path $work 'DEBUG_RECOVERY_RESULT.json'
$failurePath = Join-Path $work 'COLLECTOR_FAILURE.json'
$recoveryEvidencePath =
    Join-Path $work 'DEBUG_RECOVERY_EVIDENCE.json'
$llvmEvidencePath =
    Join-Path $work 'DEBUG_RECOVERY_LLVM_VALIDATION.txt'
$runDirectory = Join-Path $work "runs\$runId"
$profileDumpDirectory = Join-Path $runDirectory 'profile-dump'
$profilesLocal = Join-Path $runDirectory 'profiles'
$runManifestPath =
    Join-Path $runDirectory 'RUN_FETCH_MANIFEST.json'
$remoteSessionRoot =
    "/accounts/1000/shared/misc/BB10Browser44/pgo/$pgoSession"
$remoteActiveProfileDir = "$remoteSessionRoot/debug"
$remotePreservedProfileDir =
    "$remoteSessionRoot/debug-preserved-$Token"
$remoteRunProfileDir = "$remotePreservedProfileDir/$runId"
$remoteSharedDir =
    '/accounts/1000/shared/misc/BB10Browser44'
$remoteSettings = "$remoteSharedDir/settings.conf"
$remoteBackup =
    "/var/tmp/bb10browser44-pgo-$Token-settings-backup"
$remoteRestoreStage =
    "$remoteSharedDir/.pgo-$Token-restore-stage"
$remoteRestoreJournal =
    "$remoteSharedDir/.pgo-$Token-restore-journal"
$remoteArchivedLocks = @(
    "/var/tmp/bb10browser44-pgo-training.lock.failed-$Token",
    "/var/tmp/bb10browser44-interaction-ab.lock.failed-$Token"
)
$expectedProfilePattern =
    "$remoteActiveProfileDir/%p-%m.profraw"
$expectedOpcodeCsv =
    'b5d0,af02,480c,490d,4478,4479,6800,f8d1'
$expectedReturnGadgetHalfword = '4770'
$collectorPath = Join-Path `
    $root 'tools\windows\Collect-WPE2444PgoTraining.ps1'
$collectionCollectorPath = Join-Path `
    $root 'tools\windows\Collect-WPE2444PgoTraining.candidate.ps1'

foreach ($required in @(
    $plink,
    $pscp,
    $keyPath,
    $docker,
    $collectorPath,
    $collectionCollectorPath,
    $templateFailurePath
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required recovery input is missing: $required"
    }
}
if (-not (Test-Path -LiteralPath $work -PathType Container)) {
    throw "Collector result directory is missing: $work"
}
foreach ($terminal in @(
    $resultPath,
    $failurePath,
    $recoveryEvidencePath,
    $llvmEvidencePath,
    $runManifestPath
)) {
    if (Test-Path -LiteralPath $terminal) {
        throw "Recovery output already exists: $terminal"
    }
}
if ((Get-FileHash -Algorithm SHA256 `
        -LiteralPath $collectionCollectorPath).Hash.ToLowerInvariant() -cne
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()) {
    throw 'Collection-time collector SHA-256 mismatch'
}
if ((Get-FileHash -Algorithm SHA256 `
        -LiteralPath $collectorPath).Hash.ToLowerInvariant() -cne
        $ExpectedRecoveryCollectorSha256.ToLowerInvariant()) {
    throw 'Recovery collector SHA-256 mismatch'
}
$recoveryScriptSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $PSCommandPath).Hash.ToLowerInvariant()
if ($recoveryScriptSha256 -cne
        $ExpectedRecoveryScriptSha256.ToLowerInvariant()) {
    throw 'Recovery script SHA-256 mismatch'
}

function Get-TextSha256 {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Value
    )

    $sha = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Value)
        return ([BitConverter]::ToString(
                $sha.ComputeHash($bytes))).Replace(
                    '-', '').ToLowerInvariant()
    }
    finally {
        $sha.Dispose()
    }
}

function Invoke-Device {
    param([Parameter(Mandatory = $true)][string]$Command)

    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(
            & $plink -batch -ssh $target -i $keyPath `
                $Command 2>&1
        )
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "Device command failed rc=$rc command=$Command output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
}

function Get-RemoteFileState {
    param([Parameter(Mandatory = $true)][string]$Path)

    $lines = @(Invoke-Device `
        "if [ -L '$Path' ]; then echo UNSAFE; exit 71; elif [ -f '$Path' ]; then echo REGULAR; elif [ -e '$Path' ]; then echo NONREGULAR; else echo ABSENT; fi")
    if ($lines.Count -ne 1 -or
            $lines[0].Trim() -notin @(
                'REGULAR',
                'NONREGULAR',
                'ABSENT'
            )) {
        throw "Remote file state is malformed: $Path"
    }
    return $lines[0].Trim()
}

function Get-RemoteDirectoryNames {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $marker = '__BB10_RECOVERY_LS_COMPLETE__'
    $lines = @(Invoke-Device `
        "set -e; test -d '$Directory'; test ! -L '$Directory'; LC_ALL=C ls -1a '$Directory'; echo '$marker'")
    if ($lines.Count -lt 3 -or
            $lines[-1].Trim() -cne $marker) {
        throw "Remote directory listing is incomplete: $Directory"
    }
    return @($lines[0..($lines.Count - 2)] |
        Where-Object {
            $_.Trim() -notin @('.', '..') -and
            -not [string]::IsNullOrWhiteSpace($_)
        } |
        ForEach-Object { $_.Trim() } |
        Sort-Object -CaseSensitive)
}

function Assert-RemoteOwnedDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [Parameter(Mandatory = $true)][string]$OwnerName,
        [Parameter(Mandatory = $true)][string[]]$AllowedNames
    )

    $names = @(Get-RemoteDirectoryNames -Directory $Directory)
    if ($OwnerName -cnotin $names) {
        throw "Owned directory lacks its owner file: $Directory"
    }
    foreach ($name in $names) {
        if ($name -cnotin $AllowedNames) {
            throw "Owned directory contains an unexpected entry directory=$Directory name=$name"
        }
        if ((Get-RemoteFileState `
                -Path "$Directory/$name") -cne 'REGULAR') {
            throw "Owned directory entry is not a regular file directory=$Directory name=$name"
        }
    }
    $owner = ((Invoke-Device `
        "cat '$Directory/$OwnerName'") -join '').Trim()
    if ($owner -cne $Token) {
        throw "Owned directory token mismatch directory=$Directory owner=$owner"
    }
    return $names
}

function Remove-RemoteOwnedDirectory {
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [Parameter(Mandatory = $true)][string]$OwnerName,
        [Parameter(Mandatory = $true)][string[]]$AllowedNames
    )

    $names = @(Assert-RemoteOwnedDirectory `
        -Directory $Directory -OwnerName $OwnerName `
        -AllowedNames $AllowedNames)
    $parts = @('set -e')
    foreach ($name in $names) {
        $parts += "rm -f '$Directory/$name'"
    }
    $parts +=
        "entries=`$(LC_ALL=C ls -1a '$Directory' | grep -Ev '^[.][.]?$' || true)"
    $parts += "test -z `"`$entries`""
    $parts += "rm -r '$Directory'"
    $parts +=
        "test ! -e '$Directory' && test ! -L '$Directory'"
    $parts += 'echo OWNED_DIRECTORY_REMOVED'
    $output = @(Invoke-Device ($parts -join '; '))
    if ($output -notcontains 'OWNED_DIRECTORY_REMOVED') {
        throw "Owned directory cleanup was not verified: $Directory"
    }
}

function Copy-FromDevice {
    param(
        [Parameter(Mandatory = $true)][string]$Remote,
        [Parameter(Mandatory = $true)][string]$Local
    )

    if ((Get-RemoteFileState -Path $Remote) -cne 'REGULAR') {
        throw "Remote copy input is not a regular file: $Remote"
    }
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(
            & $pscp -batch -scp -i $keyPath `
                "${target}:$Remote" $Local 2>&1
        )
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "Device copy failed rc=$rc remote=$Remote output=$($output -join ' | ')"
    }
}

function Get-DeviceCksum {
    param([Parameter(Mandatory = $true)][string]$Path)

    $lines = @(Invoke-Device "cksum '$Path'")
    if ($lines.Count -ne 1 -or
            $lines[0] -notmatch
                '^\s*(?<crc>[0-9]+)\s+(?<bytes>[0-9]+)\s+\S+\s*$') {
        throw "Device cksum is malformed path=$Path output=$($lines -join ' | ')"
    }
    return [pscustomobject][ordered]@{
        crc = [uint64]$Matches['crc']
        bytes = [uint64]$Matches['bytes']
    }
}

function Get-ProfileInventory {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $names = @(Get-RemoteDirectoryNames -Directory $Directory |
        Where-Object {
            $_.EndsWith('.profraw', [StringComparison]::Ordinal)
        })
    $records = @()
    foreach ($name in $names) {
        if ($name -cnotmatch
                '^(?<pid>[1-9][0-9]*)-(?<module>[A-Za-z0-9_.-]+)[.]profraw$') {
            throw "Unsafe profile filename: $name"
        }
        $state = Get-DeviceCksum -Path "$Directory/$name"
        if ([uint64]$state.bytes -le 0) {
            throw "Profile is empty: $name"
        }
        $records += [pscustomobject][ordered]@{
            name = $name
            pid = [int]$Matches['pid']
            module = "$($Matches['module'])"
            bytes = [long]$state.bytes
        }
    }
    return @($records | Sort-Object name -CaseSensitive)
}

function Get-InventoryCanonical {
    param([AllowEmptyCollection()][object[]]$Inventory)

    return (@($Inventory |
            Sort-Object name -CaseSensitive |
            ForEach-Object {
                "$($_.name)|$($_.pid)|$($_.bytes)"
            }) -join "`n")
}

function Get-StabilityEvidence {
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [AllowEmptyCollection()][object[]]$ExpectedInventory
    )

    [string]$canonical =
        Get-InventoryCanonical -Inventory $ExpectedInventory
    $count = @($ExpectedInventory).Count
    $bytes = [long]0
    if ($count -gt 0) {
        $bytes = [long](($ExpectedInventory |
                Measure-Object -Property bytes -Sum).Sum)
    }
    $samples = @()
    for ($sampleIndex = 1; $sampleIndex -le 3; $sampleIndex++) {
        $actual = @(Get-ProfileInventory -Directory $Directory)
        $actualCanonical =
            Get-InventoryCanonical -Inventory $actual
        if ($actualCanonical -cne $canonical) {
            throw "Profile inventory changed during recovery directory=$Directory"
        }
        $samples += [pscustomobject][ordered]@{
            sample_index = $sampleIndex
            profile_count = $count
            profile_bytes = $bytes
            inventory_sha256 =
                Get-TextSha256 -Value $canonical
        }
        if ($sampleIndex -lt 3) {
            Start-Sleep -Seconds 1
        }
    }
    return [pscustomobject][ordered]@{
        verified = $true
        required_consecutive_samples = 3
        observed_consecutive_samples = 3
        total_samples = 3
        sample_interval_ms = 1000
        profile_count = $count
        profile_bytes = $bytes
        canonical_inventory_sha256 =
            Get-TextSha256 -Value $canonical
        stable_samples = $samples
        elapsed_ms = 2000
    }
}

function Assert-UniqueMarker {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string[]]$Lines,
        [Parameter(Mandatory = $true)][string]$Marker,
        [Parameter(Mandatory = $true)][string]$Context
    )

    if (@($Lines | Where-Object {
                $_.Trim() -ceq $Marker
            }).Count -ne 1) {
        throw "Required marker is missing or duplicated context=$Context marker=$Marker"
    }
}

function Invoke-DockerChecked {
    param(
        [Parameter(Mandatory = $true)][string[]]$Arguments,
        [Parameter(Mandatory = $true)][string]$Operation
    )

    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $docker @Arguments 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "$Operation failed rc=$rc output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
}

$template = Get-Content -LiteralPath `
    $templateFailurePath -Raw | ConvertFrom-Json
if ("$($template.status)" -cne 'fail' -or
        "$($template.collector_sha256)" -cne
            $ExpectedRecoveryCollectorSha256.ToLowerInvariant() -or
        "$($template.build_flavor)" -cne 'Debug' -or
        "$($template.pgo_session)" -cne $pgoSession -or
        "$($template.dname)" -cne $dName) {
    throw 'Template collector failure identity mismatch'
}

foreach ($localContract in @(
    [pscustomobject]@{
        Path = Join-Path $work 'input.bar'
        Sha = "$($template.bar_sha256)"
    },
    [pscustomobject]@{
        Path = Join-Path $work 'bar.provenance.json'
        Sha = "$($template.provenance_sha256)"
    },
    [pscustomobject]@{
        Path = Join-Path $work 'winner.settings.conf'
        Sha = "$($template.winner_settings_sha256)"
    },
    [pscustomobject]@{
        Path = Join-Path $work 'packaged-bar-descriptor.xml'
        Sha = "$($template.package_descriptor_sha256)"
    },
    [pscustomobject]@{
        Path = Join-Path $work 'installed-bar-descriptor.xml'
        Sha = "$($template.package_descriptor_sha256)"
    }
)) {
    if (-not (Test-Path -LiteralPath `
            $localContract.Path -PathType Leaf) -or
            (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $localContract.Path).Hash.ToLowerInvariant() -cne
                $localContract.Sha) {
        throw "Frozen collector input mismatch: $($localContract.Path)"
    }
}

$installedNative = "/apps/$dName/native"
foreach ($deviceContract in @(
    [pscustomobject]@{
        Remote = "$installedNative/BB10Browser44"
        Sha = "$($template.installed_entry_sha256)"
    },
    [pscustomobject]@{
        Remote = "$installedNative/lib/libWPEWebKit-2.0.so.1"
        Sha = "$($template.installed_engine_sha256)"
    },
    [pscustomobject]@{
        Remote = "$installedNative/data/settings.conf"
        Sha = "$($template.installed_settings_sha256)"
    },
    [pscustomobject]@{
        Remote = "$installedNative/assets/pgo-general-core.html"
        Sha = "$($template.local_fixture_sha256)"
    },
    [pscustomobject]@{
        Remote = '/usr/bin/pdebug'
        Sha = "$($template.profile_dump_pdebug_sha256)"
    }
)) {
    $temporaryDeviceCopy = Join-Path $work `
        "recovery-device-$([Guid]::NewGuid().ToString('N')).bin"
    try {
        Copy-FromDevice -Remote $deviceContract.Remote `
            -Local $temporaryDeviceCopy
        $actualSha = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $temporaryDeviceCopy).Hash.ToLowerInvariant()
        if ($actualSha -cne $deviceContract.Sha) {
            throw "Installed device identity mismatch: $($deviceContract.Remote)"
        }
    }
    finally {
        if (Test-Path -LiteralPath $temporaryDeviceCopy) {
            Remove-Item -Force -LiteralPath $temporaryDeviceCopy
        }
    }
}

$deviceRows = @(Invoke-Device 'pidin ar 2>/dev/null')
if (@($deviceRows | Where-Object {
            $_ -match 'BB10Browser44|WPEWebProcess|WPENetworkProcess|pdebug'
        }).Count -ne 0) {
    throw 'Browser or pdebug is running during Debug recovery'
}
foreach ($activePath in @(
    $remoteActiveProfileDir,
    '/var/tmp/bb10browser44-pgo-training.lock',
    '/var/tmp/bb10browser44-interaction-ab.lock'
)) {
    $probe = @(Invoke-Device `
        "if [ -e '$activePath' ] || [ -L '$activePath' ]; then echo PRESENT; else echo ABSENT; fi")
    if ($probe.Count -ne 1 -or
            $probe[0].Trim() -cne 'ABSENT') {
        throw "Active collector state unexpectedly exists: $activePath"
    }
}

$sourceNames = @(Get-RemoteDirectoryNames `
    -Directory $remotePreservedProfileDir)
if (((Invoke-Device `
        "cat '$remotePreservedProfileDir/.collector-owner'") -join '').Trim() -cne
        $Token) {
    throw 'Preserved profile owner token mismatch'
}
$rootProfileNames = @($sourceNames | Where-Object {
        $_.EndsWith('.profraw',
            [StringComparison]::Ordinal)
    })
$profilesAlreadyMoved = $false
$inventoryDirectory = $remotePreservedProfileDir
if ('.collector-owner' -cin $sourceNames -and
        $rootProfileNames.Count -eq 3 -and
        @($sourceNames | Where-Object {
                $_ -cne '.collector-owner' -and
                -not $_.EndsWith('.profraw',
                    [StringComparison]::Ordinal)
            }).Count -eq 0) {
    $runState = @(Invoke-Device `
        "if [ -e '$remoteRunProfileDir' ] || [ -L '$remoteRunProfileDir' ]; then echo PRESENT; else echo ABSENT; fi")
    if ($runState.Count -ne 1 -or
            $runState[0].Trim() -cne 'ABSENT') {
        throw 'Fresh recovery state unexpectedly has a run directory'
    }
}
elseif ($sourceNames.Count -eq 2 -and
        '.collector-owner' -cin $sourceNames -and
        $runId -cin $sourceNames) {
    $movedNames = @(Get-RemoteDirectoryNames `
        -Directory $remoteRunProfileDir)
    if ($movedNames.Count -ne 3 -or
            @($movedNames | Where-Object {
                    -not $_.EndsWith('.profraw',
                        [StringComparison]::Ordinal)
                }).Count -ne 0) {
        throw 'Resumable recovery run directory is not exact'
    }
    $profilesAlreadyMoved = $true
    $inventoryDirectory = $remoteRunProfileDir
}
else {
    throw 'Preserved profile directory does not contain an exact fresh or resumable state'
}
$sourceInventory =
    @(Get-ProfileInventory -Directory $inventoryDirectory)
if ($sourceInventory.Count -ne 3) {
    throw 'Debug recovery requires exactly three profiles'
}
$preservedPreflightStability = Get-StabilityEvidence `
    -Directory $inventoryDirectory `
    -ExpectedInventory $sourceInventory

$rolesByPid = @{}
$dumpRecords = @()
foreach ($stdoutFile in @(
    Get-ChildItem -LiteralPath $profileDumpDirectory `
        -File -Filter 'pid-*-*.stdout.txt' |
        Sort-Object Name
)) {
    if ($stdoutFile.Name -cnotmatch
            '^pid-(?<pid>[1-9][0-9]*)-(?<role>ui|web|network)[.]stdout[.]txt$') {
        throw "Unsafe GDB stdout filename: $($stdoutFile.Name)"
    }
    $pidValue = [int]$Matches['pid']
    $role = "$($Matches['role'])"
    if ($rolesByPid.ContainsKey("$pidValue") -or
            $rolesByPid.Values -contains $role) {
        throw 'Duplicate PID or role in GDB recovery evidence'
    }
    $rolesByPid["$pidValue"] = $role
    $stem = "pid-$pidValue-$role"
    $gdbPath = Join-Path $profileDumpDirectory "$stem.gdb"
    $stderrPath = Join-Path `
        $profileDumpDirectory "$stem.stderr.txt"
    $pdebugLogPath = Join-Path `
        $profileDumpDirectory "$stem.pdebug.log"
    foreach ($evidencePath in @(
        $gdbPath,
        $stderrPath,
        $pdebugLogPath
    )) {
        if (-not (Test-Path -LiteralPath `
                $evidencePath -PathType Leaf)) {
            throw "Profile dump evidence is missing: $evidencePath"
        }
    }
    $stdout = @([IO.File]::ReadAllLines($stdoutFile.FullName))
    $stderr = @([IO.File]::ReadAllLines($stderrPath))
    foreach ($marker in @(
        'BB10_PGO_OPCODE_OK=1',
        "BB10_PGO_OPCODE_OBSERVED=$expectedOpcodeCsv",
        "BB10_PGO_OPCODE_MATCH=$expectedOpcodeCsv",
        "BB10_PGO_RETURN_GADGET_OBSERVED=$expectedReturnGadgetHalfword",
        "BB10_PGO_RETURN_GADGET_OK=$expectedReturnGadgetHalfword",
        "BB10_PGO_FILENAME_PATTERN=$expectedProfilePattern",
        'BB10_PGO_PROFILE_DUMPED_BEFORE=0',
        'BB10_PGO_CALL_BEGIN=1',
        'BB10_PGO_REGISTER_CALL=1',
        'BB10_PGO_LR_SET=1',
        'BB10_PGO_RESUME_MATH_OK=1',
        'BB10_PGO_RECOVERY_JUMP_BEGIN=1',
        'BB10_PGO_RECOVERY_JUMP_OK=1',
        'BB10_PGO_PROFILE_DUMPED_AFTER=1',
        'BB10_PGO_DUMP_RC=0',
        'BB10_PGO_CALL_END=1',
        'BB10_PGO_DETACHED=1'
    )) {
        Assert-UniqueMarker -Lines $stdout `
            -Marker $marker -Context $stem
    }
    if (@($stdout + $stderr | Where-Object {
                $_ -match 'BB10_PGO_OPCODE_(?:MISMATCH|OK=0)'
            }).Count -ne 0) {
        throw "GDB opcode mismatch evidence is present: $stem"
    }
    $cleanReturn = @($stdout | Where-Object {
            $_.Trim() -ceq 'BB10_PGO_RETURN_OK=1'
        }).Count -eq 1 -and
        @($stdout | Where-Object {
                $_.Trim() -ceq 'BB10_PGO_RETURN_OK=0'
            }).Count -eq 0 -and
        @($stdout + $stderr | Where-Object {
                $_ -match '^Program received signal '
            }).Count -eq 0
    $recoveredReturn = @($stdout | Where-Object {
            $_.Trim() -ceq 'BB10_PGO_RETURN_OK=0'
        }).Count -eq 1 -and
        @($stdout | Where-Object {
                $_.Trim() -ceq 'BB10_PGO_RETURN_OK=1'
            }).Count -eq 0 -and
        @($stdout + $stderr | Where-Object {
                $_ -match '^Program received signal '
            }).Count -eq 1 -and
        @($stdout + $stderr | Where-Object {
                $_.Trim() -ceq
                    'Program received signal SIGSEGV, Segmentation fault.'
            }).Count -eq 1
    if ($cleanReturn -eq $recoveredReturn) {
        throw "GDB return evidence is invalid: $stem"
    }
    $matchingProfile = @($sourceInventory | Where-Object {
            [int]$_.pid -eq $pidValue
        })
    if ($matchingProfile.Count -ne 1) {
        throw "Profile PID does not match GDB evidence: $pidValue"
    }
    $dumpRecords += [pscustomobject][ordered]@{
        pid = $pidValue
        role = $role
        profile_name = "$($matchingProfile[0].name)"
        profile_module = "$($matchingProfile[0].module)"
        profile_bytes = [long]$matchingProfile[0].bytes
        gdb_command_relative_path =
            "runs/$runId/profile-dump/$stem.gdb"
        gdb_command_sha256 =
            (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $gdbPath).Hash.ToLowerInvariant()
        gdb_stdout_relative_path =
            "runs/$runId/profile-dump/$stem.stdout.txt"
        gdb_stdout_sha256 =
            (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $stdoutFile.FullName).Hash.ToLowerInvariant()
        gdb_stderr_relative_path =
            "runs/$runId/profile-dump/$stem.stderr.txt"
        gdb_stderr_sha256 =
            (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $stderrPath).Hash.ToLowerInvariant()
        pdebug_log_relative_path =
            "runs/$runId/profile-dump/$stem.pdebug.log"
        pdebug_log_sha256 =
            (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $pdebugLogPath).Hash.ToLowerInvariant()
        opcode_match_verified = $true
        opcode_halfwords = @($expectedOpcodeCsv -split ',')
        return_gadget_halfword =
            $expectedReturnGadgetHalfword
        dump_return_code = 0
        clean_return_trampoline = $cleanReturn
        recovered_post_dump_sigsegv = $recoveredReturn
        recovery_jump_verified = $true
        pdebug_log_persisted = $true
        pdebug_one_shot_exit_verified = $false
        gdb_exit_code_persisted = $false
        original_collector_marker_gate_pass_inferred =
            $true
        recovered_after_ps51_result_serialization_failure =
            $true
    }
}
if ($dumpRecords.Count -ne 3 -or
        (@($rolesByPid.Values | Sort-Object) -join ',') -cne
            'network,ui,web') {
    throw 'GDB recovery evidence does not cover UI/Web/Network'
}
$inventoryPids = @($sourceInventory |
    ForEach-Object { [int]$_.pid } |
    Sort-Object)
$dumpPids = @($dumpRecords |
    ForEach-Object { [int]$_.pid } |
    Sort-Object)
if (($inventoryPids -join ',') -cne ($dumpPids -join ',')) {
    throw 'Profile and GDB PID sets differ'
}

$mapRecords = @()
foreach ($checkpoint in @(
    'launch-ready',
    'local-core-smoke',
    'pre-term'
)) {
    $mapDirectory = Join-Path `
        $runDirectory "maps\$checkpoint"
    $mapFiles = @(
        Get-ChildItem -LiteralPath $mapDirectory `
            -File -Filter 'pid-*-map.txt' |
            Sort-Object Name
    )
    if ($mapFiles.Count -ne 3) {
        throw "Map checkpoint does not contain three files: $checkpoint"
    }
    foreach ($mapFile in $mapFiles) {
        if ($mapFile.Name -cnotmatch
                '^pid-(?<pid>[1-9][0-9]*)-map[.]txt$') {
            throw "Unsafe map filename: $($mapFile.Name)"
        }
        $mapPid = [int]$Matches['pid']
        if (-not $rolesByPid.ContainsKey("$mapPid")) {
            throw "Map PID has no GDB role: $mapPid"
        }
        $mapText = [IO.File]::ReadAllText($mapFile.FullName)
        if ($mapText -cnotmatch
                '(?m)^\s+(?:lib)?WPEWebKit-2[.]0[.]so[.]1\s+@[0-9a-fA-F]+\s+') {
            throw "Engine map is absent checkpoint=$checkpoint pid=$mapPid"
        }
        $role = "$($rolesByPid["$mapPid"])"
        $image = switch ($role) {
            'ui' { $dName }
            'web' {
                "$installedNative/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
            }
            'network' {
                "$installedNative/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
            }
        }
        $mapRecords += [pscustomobject][ordered]@{
            checkpoint = $checkpoint
            pid = $mapPid
            image = $image
            role = $role
            engine_mapped = $true
            map_relative_path =
                "runs/$runId/maps/$checkpoint/$($mapFile.Name)"
            map_sha256 =
                (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath $mapFile.FullName).Hash.ToLowerInvariant()
        }
    }
}

if (-not $profilesAlreadyMoved) {
    $moveParts = @(
        'set -e',
        "test -d '$remotePreservedProfileDir'",
        "test ! -L '$remotePreservedProfileDir'",
        "test ! -e '$remoteRunProfileDir'",
        "mkdir '$remoteRunProfileDir'",
        "test ! -L '$remoteRunProfileDir'"
    )
    foreach ($profile in $sourceInventory) {
        $moveParts +=
            "test -f '$remotePreservedProfileDir/$($profile.name)'"
        $moveParts +=
            "test ! -L '$remotePreservedProfileDir/$($profile.name)'"
        $moveParts +=
            "mv '$remotePreservedProfileDir/$($profile.name)' '$remoteRunProfileDir/$($profile.name)'"
    }
    $moveParts += 'sync'
    $moveParts += 'echo RECOVERY_PROFILES_MOVED'
    $moveOutput = @(Invoke-Device ($moveParts -join '; '))
    if ($moveOutput -notcontains 'RECOVERY_PROFILES_MOVED') {
        throw 'Recovery profile move was not verified'
    }
}
$emptyInventory = @()
$sourceEmptyStability = Get-StabilityEvidence `
    -Directory $remotePreservedProfileDir `
    -ExpectedInventory $emptyInventory
$archiveInventory =
    @(Get-ProfileInventory -Directory $remoteRunProfileDir)
if ((Get-InventoryCanonical -Inventory $archiveInventory) -cne
        (Get-InventoryCanonical -Inventory $sourceInventory)) {
    throw 'Archived recovery inventory differs from its source'
}
$archiveStability = Get-StabilityEvidence `
    -Directory $remoteRunProfileDir `
    -ExpectedInventory $sourceInventory

if (Test-Path -LiteralPath $profilesLocal) {
    $localProfileItems = @(
        Get-ChildItem -LiteralPath $profilesLocal -Force
    )
    $expectedLocalProfileNames = @($sourceInventory |
        ForEach-Object { "$($_.name)" } |
        Sort-Object -CaseSensitive)
    $actualLocalProfileNames = @($localProfileItems |
        ForEach-Object { "$($_.Name)" } |
        Sort-Object -CaseSensitive)
    if (@($localProfileItems | Where-Object {
                $_.PSIsContainer -or
                $_.Name -cnotin $expectedLocalProfileNames
            }).Count -ne 0 -or
            ($actualLocalProfileNames -join "`n") -cne
                ($expectedLocalProfileNames -join "`n")) {
        throw 'Existing recovery profile directory is not an exact resumable state'
    }
}
else {
    New-Item -ItemType Directory -Path $profilesLocal |
        Out-Null
}
$profileRecords = @()
foreach ($profile in $sourceInventory) {
    $remoteProfile =
        "$remoteRunProfileDir/$($profile.name)"
    $firstPartial = Join-Path $profilesLocal `
        "$($profile.name).first-$Token"
    $secondPartial = Join-Path $profilesLocal `
        "$($profile.name).second-$Token"
    $finalProfile = Join-Path $profilesLocal $profile.name
    foreach ($fresh in @(
        $firstPartial,
        $secondPartial
    )) {
        if (Test-Path -LiteralPath $fresh) {
            throw "Recovery profile output already exists: $fresh"
        }
    }
    $before = Get-DeviceCksum -Path $remoteProfile
    try {
        Copy-FromDevice -Remote $remoteProfile `
            -Local $firstPartial
        $middle = Get-DeviceCksum -Path $remoteProfile
        Copy-FromDevice -Remote $remoteProfile `
            -Local $secondPartial
        $after = Get-DeviceCksum -Path $remoteProfile
        $firstItem = Get-Item -LiteralPath $firstPartial
        $secondItem = Get-Item -LiteralPath $secondPartial
        $firstSha = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $firstPartial).Hash.ToLowerInvariant()
        $secondSha = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $secondPartial).Hash.ToLowerInvariant()
        if ([uint64]$before.crc -ne [uint64]$middle.crc -or
                [uint64]$before.crc -ne [uint64]$after.crc -or
                [uint64]$before.bytes -ne [uint64]$middle.bytes -or
                [uint64]$before.bytes -ne [uint64]$after.bytes -or
                [long]$before.bytes -ne [long]$profile.bytes -or
                [long]$firstItem.Length -ne [long]$profile.bytes -or
                [long]$secondItem.Length -ne [long]$profile.bytes -or
                $firstSha -cne $secondSha) {
            throw "Recovery double-copy verification failed profile=$($profile.name)"
        }
        if (Test-Path -LiteralPath $finalProfile) {
            $finalItem = Get-Item -LiteralPath $finalProfile
            $finalSha = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $finalProfile).Hash.ToLowerInvariant()
            if ([long]$finalItem.Length -ne
                    [long]$profile.bytes -or
                    $finalSha -cne $firstSha) {
                throw "Existing recovery profile does not match the fresh double copy: $($profile.name)"
            }
            Remove-Item -Force -LiteralPath $firstPartial
        }
        else {
            Move-Item -LiteralPath $firstPartial `
                -Destination $finalProfile
            $finalSha = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $finalProfile).Hash.ToLowerInvariant()
        }
        if ($finalSha -cne $firstSha) {
            throw "Recovery final profile hash mismatch: $($profile.name)"
        }
        $profileRecords += [pscustomobject][ordered]@{
            name = "$($profile.name)"
            pid = [int]$profile.pid
            module = "$($profile.module)"
            bytes = [long]$profile.bytes
            sha256 = $finalSha
            remote_cksum_before_scp_crc =
                [uint64]$before.crc
            remote_cksum_before_scp_bytes =
                [uint64]$before.bytes
            remote_cksum_after_scp_crc =
                [uint64]$after.crc
            remote_cksum_after_scp_bytes =
                [uint64]$after.bytes
            remote_cksum_stable_verified = $true
            first_scp_bytes = [long]$firstItem.Length
            first_scp_sha256 = $firstSha
            second_scp_bytes = [long]$secondItem.Length
            second_scp_sha256 = $secondSha
            double_scp_sha256_verified = $true
            relative_path =
                "runs/$runId/profiles/$($profile.name)"
        }
    }
    finally {
        foreach ($partial in @(
            $firstPartial,
            $secondPartial
        )) {
            if (Test-Path -LiteralPath $partial) {
                Remove-Item -Force -LiteralPath $partial
            }
        }
    }
}
$postCopyStability = Get-StabilityEvidence `
    -Directory $remoteRunProfileDir `
    -ExpectedInventory $sourceInventory

$actualImageId = @(
    Invoke-DockerChecked -Arguments @(
        'image',
        'inspect',
        '--format',
        '{{.Id}}',
        $imageRef
    ) -Operation 'Inspect pinned LLVM image'
)
if ($actualImageId.Count -ne 1 -or
        $actualImageId[0].Trim() -cne $expectedImageId) {
    throw "Pinned LLVM image identity mismatch: $($actualImageId -join ' | ')"
}
$containerName =
    "bb10browser44-debug-recovery-$($Token.Replace('-', ''))"
$llvmProgramPath = Join-Path $work `
    "recovery-llvm-$Token.sh"
if (Test-Path -LiteralPath $llvmProgramPath) {
    throw "Recovery LLVM program already exists: $llvmProgramPath"
}
$existingContainer = @(
    Invoke-DockerChecked -Arguments @(
        'ps',
        '-a',
        '--filter',
        "name=^/$containerName$",
        '--format',
        '{{.ID}}'
    ) -Operation 'Check recovery validation container'
)
if (@($existingContainer | Where-Object {
            -not [string]::IsNullOrWhiteSpace($_)
        }).Count -ne 0) {
    throw "Recovery validation container already exists: $containerName"
}
$containerId = ''
$llvmOutput = @()
try {
    $createOutput = @(
        Invoke-DockerChecked -Arguments @(
            'create',
            '--name',
            $containerName,
            '--label',
            'bb10browser.scope=wpe2444-debug-pgo-recovery',
            '--label',
            "bb10browser.token=$Token",
            $expectedImageId,
            'bash',
            '-lc',
            'mkdir -p /work/raw && exec tail -f /dev/null'
        ) -Operation 'Create Debug recovery validation container'
    )
    if ($createOutput.Count -ne 1 -or
            $createOutput[0].Trim() -cnotmatch
                '^[0-9a-f]{64}$') {
        throw 'Docker did not return a unique recovery container ID'
    }
    $containerId = $createOutput[0].Trim()
    [void](Invoke-DockerChecked -Arguments @(
            'start',
            $containerId
        ) -Operation 'Start Debug recovery validation container')
    foreach ($profile in $profileRecords) {
        $hostProfile = Join-Path `
            $profilesLocal $profile.name
        [void](Invoke-DockerChecked -Arguments @(
                'cp',
                $hostProfile,
                "${containerId}:/work/raw/$($profile.name)"
            ) -Operation "Seed recovery profile $($profile.name)")
    }
    $quotedInputs = @($profileRecords |
        Sort-Object name -CaseSensitive |
        ForEach-Object {
            "'/work/raw/$($_.name)'"
        }) -join ' '
    $llvmProgram = @"
set -euo pipefail
llvm-profdata-17 --version | grep -Fq 'LLVM version 17.0.6'
inputs=($quotedInputs)
test "`$`{#inputs[@]`}" -eq 3
LC_ALL=C llvm-profdata-17 merge -o /work/debug.first.profdata "`$`{inputs[@]`}"
LC_ALL=C llvm-profdata-17 merge -o /work/debug.second.profdata "`$`{inputs[@]`}"
test -s /work/debug.first.profdata
cmp /work/debug.first.profdata /work/debug.second.profdata
LC_ALL=C llvm-profdata-17 show --all-functions --counts /work/debug.first.profdata > /work/debug.show.txt
grep -Eq 'Total functions: [1-9][0-9]*' /work/debug.show.txt
grep -E 'Total functions: [1-9][0-9]*' /work/debug.show.txt | tail -n 1
printf 'DEBUG_PROFDATA_SHA256=%s\n' "`$(sha256sum /work/debug.first.profdata | awk '{ print `$1 }')"
echo DEBUG_RECOVERY_LLVM_VALIDATION=PASS
"@
    $llvmProgram =
        $llvmProgram.Replace("`r`n", "`n")
    $llvmProgram =
        $llvmProgram.Replace("`r", "`n")
    [IO.File]::WriteAllText(
        $llvmProgramPath,
        $llvmProgram,
        $utf8NoBom)
    [void](Invoke-DockerChecked -Arguments @(
            'cp',
            $llvmProgramPath,
            "${containerId}:/work/validate.sh"
        ) -Operation 'Seed Debug recovery LLVM validation program')
    $llvmOutput = @(
        Invoke-DockerChecked -Arguments @(
            'exec',
            $containerId,
            'bash',
            '/work/validate.sh'
        ) -Operation 'Validate recovered Debug profiles'
    )
    if ($llvmOutput -notcontains
            'DEBUG_RECOVERY_LLVM_VALIDATION=PASS' -or
            @($llvmOutput | Where-Object {
                    $_ -cmatch
                        '^DEBUG_PROFDATA_SHA256=[0-9a-f]{64}$'
                }).Count -ne 1 -or
            @($llvmOutput | Where-Object {
                    $_ -match
                        'Total functions: [1-9][0-9]*'
                }).Count -lt 1) {
        throw "LLVM recovery validation markers are incomplete: $($llvmOutput -join ' | ')"
    }
}
finally {
    if (Test-Path -LiteralPath $llvmProgramPath) {
        Remove-Item -Force -LiteralPath $llvmProgramPath
    }
    if (-not [string]::IsNullOrEmpty($containerId)) {
        try {
            [void](Invoke-DockerChecked -Arguments @(
                    'rm',
                    '-f',
                    $containerId
                ) -Operation 'Remove Debug recovery validation container')
        }
        catch {
            throw "Recovery validation container cleanup failed: $($_.Exception.Message)"
        }
    }
}
[IO.File]::WriteAllLines(
    $llvmEvidencePath,
    [string[]](@(
        'schema=wpe2444-debug-recovery-llvm-v1',
        "token=$Token",
        "image=$expectedImageId",
        'llvm_version=17.0.6'
    ) + $llvmOutput + @(
        'status=pass'
    )),
    $utf8NoBom)

$snapshotSettingsPath =
    Join-Path $work 'settings-snapshot\settings.conf'
if (-not (Test-Path -LiteralPath `
        $snapshotSettingsPath -PathType Leaf)) {
    throw 'Original settings snapshot is missing'
}
$currentSettingsCopy = Join-Path `
    $work "recovery-current-settings-$Token.conf"
try {
    Copy-FromDevice -Remote $remoteSettings `
        -Local $currentSettingsCopy
    $snapshotSettingsSha = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $snapshotSettingsPath).Hash.ToLowerInvariant()
    $currentSettingsSha = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $currentSettingsCopy).Hash.ToLowerInvariant()
    if ($snapshotSettingsSha -cne $currentSettingsSha) {
        throw 'Live settings do not match the original frozen snapshot'
    }
}
finally {
    if (Test-Path -LiteralPath $currentSettingsCopy) {
        Remove-Item -Force -LiteralPath $currentSettingsCopy
    }
}

$knobNames = @($template.settings_snapshot_knob_names |
    ForEach-Object { "$_" })
$backupAllowed = @(
    'owner',
    'settings.present',
    'settings.conf'
) + $knobNames
$restoreStageAllowed = @(
    'owner',
    'settings.conf'
) + $knobNames
$restoreJournalAllowed = @(
    'owner',
    'settings.present',
    'settings.conf'
) + $knobNames
[void](Assert-RemoteOwnedDirectory `
    -Directory $remoteBackup -OwnerName 'owner' `
    -AllowedNames $backupAllowed)
[void](Assert-RemoteOwnedDirectory `
    -Directory $remoteRestoreStage -OwnerName 'owner' `
    -AllowedNames $restoreStageAllowed)
[void](Assert-RemoteOwnedDirectory `
    -Directory $remoteRestoreJournal -OwnerName 'owner' `
    -AllowedNames $restoreJournalAllowed)
foreach ($archivedLock in $remoteArchivedLocks) {
    [void](Assert-RemoteOwnedDirectory `
        -Directory $archivedLock -OwnerName 'owner' `
        -AllowedNames @('owner'))
}

$uiRecord = $rolesByPid.GetEnumerator() |
    Where-Object { $_.Value -ceq 'ui' } |
    Select-Object -First 1
if ($null -eq $uiRecord) {
    throw 'Recovered process set has no UI PID'
}
$uiPid = [int]$uiRecord.Key
$processRecords = @()
foreach ($pidValue in $dumpPids) {
    $role = "$($rolesByPid["$pidValue"])"
    $image = switch ($role) {
        'ui' { $dName }
        'web' {
            "$installedNative/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
        }
        'network' {
            "$installedNative/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
        }
    }
    $processRecords += [pscustomobject][ordered]@{
        pid = [int]$pidValue
        image = $image
        role = $role
    }
}
$childRecords = @($processRecords | Where-Object {
        $_.role -in @('web', 'network')
    })
$terminationEvidence = [pscustomobject][ordered]@{
    process_set_observed_during_profile_dump = $true
    normal_term_evidence_persisted = $false
    normal_term_sent = $false
    requested_signal = 'not-persisted'
    term_delivery = 'not-persisted'
    abrupt_cleanup_evidence_persisted = $false
    abrupt_cleanup_used = 'not-persisted'
    observed_ui_pid_during_profile_dump = $uiPid
    observed_exact_dname_pids_during_profile_dump =
        @($processRecords | ForEach-Object { [int]$_.pid })
    observed_child_pids_during_profile_dump =
        @($childRecords | ForEach-Object { [int]$_.pid })
    observed_exact_dname_processes_during_profile_dump =
        $processRecords
    observed_child_processes_during_profile_dump =
        $childRecords
    exact_dname_exit_after_term_verified = $false
    child_exit_after_term_verified = $false
    browser_absent_at_recovery_preflight = $true
    reconstruction_policy = 'do-not-infer-unpersisted-term'
    collection_collector_sha256 =
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()
}

$runSettingsPath =
    Join-Path $runDirectory 'run.settings.conf'
$runSettingsSha = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $runSettingsPath).Hash.ToLowerInvariant()
$profileBytes = [long](($profileRecords |
        Measure-Object -Property bytes -Sum).Sum)
$dumpEvidence = [pscustomobject][ordered]@{
    method = "$($template.profile_dump_method)"
    dump_before_term_verified = $false
    dump_completed_before_collector_failure_verified =
        $true
    target_count = 3
    target_pids = $dumpPids
    engine_module_policy =
        "$($template.profile_dump_engine_module_policy)"
    dumps = $dumpRecords
    preserved_inventory_at_recovery_preflight =
        $sourceInventory
    recovery_mode =
        'post-dump-ps51-list-serialization-failure'
    profile_unchanged_across_term_verified = $false
    profile_unchanged_across_term_evidence_persisted =
        $false
    preserved_profile_stable_at_recovery_verified =
        $true
}
$runResult = [pscustomobject][ordered]@{
    schema_version = 1
    schema =
        'bb10browser44-wpe2444-debug-pgo-recovery-run-v1'
    result_kind = 'debug-recovery-only'
    collector_result_required = $false
    formal_collector_pass = $false
    recovery_only = $true
    mergeable = $false
    e3_eligible = $false
    profile_policy = "$($template.profile_policy)"
    collector_sha256 =
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()
    collection_collector_sha256 =
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()
    serialization_fixed_collector_sha256 =
        $ExpectedRecoveryCollectorSha256.ToLowerInvariant()
    recovery_script_sha256 = $recoveryScriptSha256
    pgo_session = $pgoSession
    parent_e1_git_head = "$($template.parent_e1_git_head)"
    parent_e1_webkit_sha256 =
        "$($template.parent_e1_webkit_sha256)"
    bar_sha256 = "$($template.bar_sha256)"
    engine_sha256 = "$($template.engine_sha256)"
    settings_sha256 = "$($template.settings_sha256)"
    profile_runtime_sha256 =
        "$($template.profile_runtime_sha256)"
    run_id = $runId
    workload_id = 'debug-local-core-flush-smoke'
    site = 'local-core'
    url_scheme = 'file'
    url_host = ''
    url_path =
        "/apps/$dName/native/assets/pgo-general-core.html"
    flavor = 'Debug'
    release_merge_candidate = $false
    weight = 0
    run_settings_relative_path =
        "runs/$runId/run.settings.conf"
    run_settings_sha256 = $runSettingsSha
    physical_input_injected = $false
    operator_confirmations = 1
    operator_attestations = @(
        [pscustomobject][ordered]@{
            checkpoint = 'local-core-smoke'
            expected_token = 'DONE-local-core-smoke'
            verified = $true
            recovered_from_ps51_result_serialization_failure =
                $true
        }
    )
    observed_pids = $dumpPids
    engine_mapped_pids = $dumpPids
    map_records = $mapRecords
    explicit_profile_dump_evidence = $dumpEvidence
    normal_term_verified = $false
    child_exit_after_term_verified = $false
    profile_stable_across_term_verified = $false
    preserved_profile_stable_at_recovery_verified =
        $true
    double_scp_sha256_verified = $true
    termination_evidence = $terminationEvidence
    profile_stability_evidence = [pscustomobject][ordered]@{
        preserved_at_recovery_preflight =
            $preservedPreflightStability
        source_empty_after_move = $sourceEmptyStability
        archived_after_move = $archiveStability
        archived_after_double_scp = $postCopyStability
    }
    remote_directory = $remoteRunProfileDir
    fetch_manifest_relative_path =
        "runs/$runId/RUN_FETCH_MANIFEST.json"
    profile_count = $profileRecords.Count
    profile_bytes = $profileBytes
    profiles = $profileRecords
    local_fixture_sha256 =
        "$($template.local_fixture_sha256)"
    local_fixture_installed_sha256 =
        "$($template.local_fixture_installed_sha256)"
    local_fixture_installed_verified = $true
    fixture_in_page_synthetic_events = $true
}
[IO.File]::WriteAllText(
    $runManifestPath,
    (($runResult | ConvertTo-Json -Depth 16) + "`n"),
    $utf8NoBom)
$runManifestSha = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $runManifestPath).Hash.ToLowerInvariant()
$runResult | Add-Member -NotePropertyName `
    fetch_manifest_sha256 -NotePropertyValue $runManifestSha

$recoveryEvidence = [pscustomobject][ordered]@{
    schema_version = 1
    schema =
        'bb10browser44-wpe2444-debug-pgo-recovery-v1'
    created_utc = [DateTime]::UtcNow.ToString('o')
    token = $Token
    source_result_directory = $work
    source_collector_sha256 =
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()
    serialization_fixed_collector_sha256 =
        $ExpectedRecoveryCollectorSha256.ToLowerInvariant()
    recovery_script_sha256 = $recoveryScriptSha256
    template_failure_token = $TemplateFailureToken
    template_failure_sha256 =
        (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $templateFailurePath).Hash.ToLowerInvariant()
    failure =
        'windows-powershell-5-generic-list-result-serialization'
    physical_checkpoint_attested_before_failure = $true
    physical_input_injected = $false
    debug_profiles_excluded = $true
    mergeable = $false
    formal_collector_result_created = $false
    e3_eligible = $false
    normal_term_evidence_persisted = $false
    profile_unchanged_across_term_evidence_persisted =
        $false
    gdb_exact_marker_revalidation = $true
    gdb_exit_code_persisted = $false
    profile_count = $profileRecords.Count
    profile_bytes = $profileBytes
    profile_sha256 = @($profileRecords | ForEach-Object {
            [pscustomobject][ordered]@{
                name = "$($_.name)"
                sha256 = "$($_.sha256)"
            }
        })
    map_checkpoint_count = 3
    gdb_dump_count = $dumpRecords.Count
    deterministic_llvm_validation = $true
    llvm_evidence_relative_path =
        'DEBUG_RECOVERY_LLVM_VALIDATION.txt'
    llvm_evidence_sha256 =
        (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $llvmEvidencePath).Hash.ToLowerInvariant()
    settings_restore_sha256 = $snapshotSettingsSha
    validation_status = 'pass'
    device_cleanup_status = 'pending-finalizer'
}
[IO.File]::WriteAllText(
    $recoveryEvidencePath,
    (($recoveryEvidence |
            ConvertTo-Json -Depth 12) + "`n"),
    $utf8NoBom)
$recoveryEvidenceSha = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $recoveryEvidencePath).Hash.ToLowerInvariant()

$profileDeleteParts = @(
    'set -e',
    "test -d '$remoteRunProfileDir'",
    "test ! -L '$remoteRunProfileDir'"
)
foreach ($profile in $sourceInventory) {
    $profileDeleteParts +=
        "test -f '$remoteRunProfileDir/$($profile.name)'"
    $profileDeleteParts +=
        "test ! -L '$remoteRunProfileDir/$($profile.name)'"
    $profileDeleteParts +=
        "rm -f '$remoteRunProfileDir/$($profile.name)'"
}
$profileDeleteParts +=
    "entries=`$(LC_ALL=C ls -1a '$remoteRunProfileDir' | grep -Ev '^[.][.]?$' || true)"
$profileDeleteParts += "test -z `"`$entries`""
$profileDeleteParts += "rm -r '$remoteRunProfileDir'"
$profileDeleteParts +=
    "test -f '$remotePreservedProfileDir/.collector-owner'"
$profileDeleteParts +=
    "test ! -L '$remotePreservedProfileDir/.collector-owner'"
$profileDeleteParts +=
    "test `"`$(cat '$remotePreservedProfileDir/.collector-owner')`" = '$Token'"
$profileDeleteParts +=
    "rm -f '$remotePreservedProfileDir/.collector-owner'"
$profileDeleteParts +=
    "entries=`$(LC_ALL=C ls -1a '$remotePreservedProfileDir' | grep -Ev '^[.][.]?$' || true)"
$profileDeleteParts += "test -z `"`$entries`""
$profileDeleteParts +=
    "rm -r '$remotePreservedProfileDir'"
$profileDeleteParts +=
    "test ! -e '$remotePreservedProfileDir'"
$profileDeleteParts += 'sync'
$profileDeleteParts += 'echo RECOVERY_PROFILE_STATE_REMOVED'
$profileDeleteOutput = @(
    Invoke-Device ($profileDeleteParts -join '; ')
)
if ($profileDeleteOutput -notcontains
        'RECOVERY_PROFILE_STATE_REMOVED') {
    throw 'Recovered device profile cleanup was not verified'
}
Remove-RemoteOwnedDirectory `
    -Directory $remoteRestoreStage -OwnerName 'owner' `
    -AllowedNames $restoreStageAllowed
Remove-RemoteOwnedDirectory `
    -Directory $remoteRestoreJournal -OwnerName 'owner' `
    -AllowedNames $restoreJournalAllowed
Remove-RemoteOwnedDirectory `
    -Directory $remoteBackup -OwnerName 'owner' `
    -AllowedNames $backupAllowed
foreach ($archivedLock in $remoteArchivedLocks) {
    Remove-RemoteOwnedDirectory `
        -Directory $archivedLock -OwnerName 'owner' `
        -AllowedNames @('owner')
}

$recoveryResult = [pscustomobject][ordered]@{
    schema_version = 1
    schema =
        'bb10browser44-wpe2444-debug-pgo-recovery-result-v1'
    status = 'pass'
    result_kind = 'debug-recovery-only'
    created_utc = [DateTime]::UtcNow.ToString('o')
    token = $Token
    pgo_session = $pgoSession
    build_flavor = 'Debug'
    dname = $dName
    collector_sha256 =
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()
    collection_collector_sha256 =
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()
    serialization_fixed_collector_sha256 =
        $ExpectedRecoveryCollectorSha256.ToLowerInvariant()
    recovery_script_sha256 = $recoveryScriptSha256
    recovered_after_ps51_list_serialization_failure =
        $true
    formal_collector_result_created = $false
    formal_collector_pass = $false
    recovery_only = $true
    debug_profiles_excluded = $true
    mergeable = $false
    release_merge_candidate = $false
    e3_eligible = $false
    physical_input_injected = $false
    operator_checkpoint_recovered = $true
    normal_term_evidence_persisted = $false
    normal_term_verified = $false
    profile_unchanged_across_term_evidence_persisted =
        $false
    profile_stable_across_term_verified = $false
    gdb_exact_marker_revalidation = $true
    gdb_exit_code_persisted = $false
    deterministic_llvm_validation = $true
    settings_restore_verified = $true
    remote_profile_cleanup_verified = $true
    owned_settings_state_cleanup_verified = $true
    active_collector_locks_absent_at_preflight = $true
    profile_count = $profileRecords.Count
    profile_bytes = $profileBytes
    runs = @($runResult)
    debug_recovery_evidence_relative_path =
        'DEBUG_RECOVERY_EVIDENCE.json'
    debug_recovery_evidence_sha256 = $recoveryEvidenceSha
    llvm_evidence_relative_path =
        'DEBUG_RECOVERY_LLVM_VALIDATION.txt'
    llvm_evidence_sha256 =
        (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $llvmEvidencePath).Hash.ToLowerInvariant()
    result_directory = $work
}

[IO.File]::WriteAllText(
    $resultPath,
    (($recoveryResult | ConvertTo-Json -Depth 18) + "`n"),
    $utf8NoBom)

Write-Output "DEBUG_RECOVERY_RESULT=$resultPath"
Write-Output "DEBUG_RECOVERY_EVIDENCE_SHA256=$recoveryEvidenceSha"
Write-Output "DEBUG_RECOVERY_PROFILE_COUNT=$($profileRecords.Count)"
Write-Output "DEBUG_RECOVERY_PROFILE_BYTES=$profileBytes"
Write-Output 'DEBUG_RECOVERY_FORMAL_COLLECTOR_PASS=FALSE'
Write-Output 'DEBUG_RECOVERY_E3_ELIGIBLE=FALSE'
Write-Output 'DEBUG_RECOVERY_STATUS=PASS'
