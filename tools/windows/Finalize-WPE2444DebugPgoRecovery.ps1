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
    [string]$ExpectedSerializationFixedCollectorSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedRecoveryScriptSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{40}$')]
    [string]$ExpectedRecoveryGitCommit,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedFinalizerSha256,

    [switch]$PreflightOnly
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
$target = 'root@169.254.0.1'
$puttyDir = 'C:\bb10dev\bb10ssh\putty'
$plink = Join-Path $puttyDir 'PLINK.EXE'
$pscp = Join-Path $puttyDir 'PSCP.EXE'
$keyPath = 'C:\bb10dev\bb10ssh\private.ppk'
$resultRoot = Join-Path $root "device-results\$resultSet"
$work = Join-Path $resultRoot "$pgoSession-debug-$Token"
$templateRoot = Join-Path $resultRoot `
    "$pgoSession-debug-$TemplateFailureToken"
$templateFailurePath =
    Join-Path $templateRoot 'COLLECTOR_FAILURE.json'
$resultPath = Join-Path $work 'DEBUG_RECOVERY_RESULT.json'
$formalResultPath = Join-Path $work 'COLLECTOR_RESULT.json'
$evidencePath =
    Join-Path $work 'DEBUG_RECOVERY_EVIDENCE.json'
$llvmEvidencePath =
    Join-Path $work 'DEBUG_RECOVERY_LLVM_VALIDATION.txt'
$runDirectory = Join-Path $work "runs\$runId"
$runManifestPath =
    Join-Path $runDirectory 'RUN_FETCH_MANIFEST.json'
$cleanupJournalPath =
    Join-Path $work 'DEBUG_RECOVERY_CLEANUP_JOURNAL.json'
$profilesLocal = Join-Path $runDirectory 'profiles'
$snapshotSettingsPath =
    Join-Path $work 'settings-snapshot\settings.conf'
$collectorPath = Join-Path `
    $root 'tools\windows\Collect-WPE2444PgoTraining.ps1'
$collectionCollectorPath = Join-Path `
    $root 'tools\windows\Collect-WPE2444PgoTraining.candidate.ps1'
$remoteSharedDir =
    '/accounts/1000/shared/misc/BB10Browser44'
$remoteSettings = "$remoteSharedDir/settings.conf"
$remoteSessionRoot =
    "$remoteSharedDir/pgo/$pgoSession"
$remotePreservedProfileDir =
    "$remoteSessionRoot/debug-preserved-$Token"
$remoteRunProfileDir =
    "$remotePreservedProfileDir/$runId"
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
$script:cleanupJournalValidated = $false

foreach ($required in @(
    $plink,
    $pscp,
    $keyPath,
    $templateFailurePath,
    $evidencePath,
    $llvmEvidencePath,
    $runManifestPath,
    $snapshotSettingsPath,
    $collectorPath,
    $collectionCollectorPath
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required finalizer input is missing: $required"
    }
}
if (Test-Path -LiteralPath $resultPath) {
    throw "Final recovery result already exists: $resultPath"
}
if (Test-Path -LiteralPath $formalResultPath) {
    throw "A formal collector result must not exist for recovery-only evidence"
}

$finalizerSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $PSCommandPath).Hash.ToLowerInvariant()
if ($finalizerSha256 -cne
        $ExpectedFinalizerSha256.ToLowerInvariant()) {
    throw 'Recovery finalizer SHA-256 mismatch'
}
if ((Get-FileHash -Algorithm SHA256 `
        -LiteralPath $collectionCollectorPath).Hash.ToLowerInvariant() -cne
        $ExpectedCollectionCollectorSha256.ToLowerInvariant()) {
    throw 'Collection-time collector SHA-256 mismatch'
}
if ((Get-FileHash -Algorithm SHA256 `
        -LiteralPath $collectorPath).Hash.ToLowerInvariant() -cne
        $ExpectedSerializationFixedCollectorSha256.ToLowerInvariant()) {
    throw 'Serialization-fixed collector SHA-256 mismatch'
}

$oldPreference = $ErrorActionPreference
$ErrorActionPreference = 'Continue'
try {
    $commitType = @(
        & git -C $root cat-file -t `
            $ExpectedRecoveryGitCommit 2>&1
    )
    $commitTypeRc = $LASTEXITCODE
}
finally {
    $ErrorActionPreference = $oldPreference
}
if ($commitTypeRc -ne 0 -or
        $commitType.Count -ne 1 -or
        "$($commitType[0])".Trim() -cne 'commit') {
    throw 'Recovery script Git commit is unavailable'
}
$recoveryGitSpec =
    "$ExpectedRecoveryGitCommit`:tools/windows/Recover-WPE2444DebugPgoResult.ps1"
$gitInfo = New-Object Diagnostics.ProcessStartInfo
$gitInfo.FileName = 'git.exe'
$gitInfo.Arguments =
    "-C `"$root`" show $recoveryGitSpec"
$gitInfo.UseShellExecute = $false
$gitInfo.CreateNoWindow = $true
$gitInfo.RedirectStandardOutput = $true
$gitInfo.RedirectStandardError = $true
$gitProcess = New-Object Diagnostics.Process
$gitProcess.StartInfo = $gitInfo
$gitBlobStream = New-Object IO.MemoryStream
try {
    if (-not $gitProcess.Start()) {
        throw 'Failed to start Git recovery provenance reader'
    }
    $gitProcess.StandardOutput.BaseStream.CopyTo(
        $gitBlobStream)
    $gitError = $gitProcess.StandardError.ReadToEnd()
    $gitProcess.WaitForExit()
    if ($gitProcess.ExitCode -ne 0) {
        throw "Failed to read recovery script Git blob: $gitError"
    }
    $gitBlobBytes = $gitBlobStream.ToArray()
}
finally {
    $gitBlobStream.Dispose()
    $gitProcess.Dispose()
}
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    $recoveryGitBlobSha256 =
        ([BitConverter]::ToString(
                $sha256.ComputeHash($gitBlobBytes))).Replace(
                    '-', '').ToLowerInvariant()
}
finally {
    $sha256.Dispose()
}
$strictUtf8 = New-Object Text.UTF8Encoding($false, $true)
$gitBlobText = $strictUtf8.GetString($gitBlobBytes)
if ($gitBlobText.Contains("`r")) {
    throw 'Recovery script Git blob unexpectedly contains CR bytes'
}
$checkedOutRecoveryBytes =
    $strictUtf8.GetBytes($gitBlobText.Replace("`n", "`r`n"))
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    $checkedOutRecoverySha256 =
        ([BitConverter]::ToString(
                $sha256.ComputeHash(
                    $checkedOutRecoveryBytes))).Replace(
                        '-', '').ToLowerInvariant()
}
finally {
    $sha256.Dispose()
}
if ($checkedOutRecoverySha256 -cne
        $ExpectedRecoveryScriptSha256.ToLowerInvariant()) {
    throw 'Recovery Git commit does not reproduce the executed Windows script SHA-256'
}

function Invoke-Device {
    param([Parameter(Mandatory = $true)][string]$Command)

    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $lines = @(
            & $plink -batch -ssh $target -i $keyPath `
                $Command 2>&1
        )
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "Device command failed rc=$rc command=$Command output=$($lines -join ' | ')"
    }
    return @($lines | ForEach-Object { "$_" })
}

function Get-RemoteState {
    param([Parameter(Mandatory = $true)][string]$Path)

    $lines = @(Invoke-Device `
        "if [ -L '$Path' ]; then echo UNSAFE; exit 71; elif [ -f '$Path' ]; then echo REGULAR; elif [ -d '$Path' ]; then echo DIRECTORY; elif [ -e '$Path' ]; then echo NONREGULAR; else echo ABSENT; fi")
    if ($lines.Count -ne 1 -or
            $lines[0].Trim() -notin @(
                'REGULAR',
                'DIRECTORY',
                'NONREGULAR',
                'ABSENT'
            )) {
        throw "Remote state is malformed: $Path"
    }
    return $lines[0].Trim()
}

function Get-RemoteDirectoryNames {
    param([Parameter(Mandatory = $true)][string]$Directory)

    $marker = '__BB10_FINALIZER_LS_COMPLETE__'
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
            throw "Unexpected owned-directory entry directory=$Directory name=$name"
        }
        if ((Get-RemoteState `
                -Path "$Directory/$name") -cne 'REGULAR') {
            throw "Owned-directory entry is not regular directory=$Directory name=$name"
        }
    }
    $owner = ((Invoke-Device `
        "cat '$Directory/$OwnerName'") -join '').Trim()
    if ($owner -cne $Token) {
        throw "Owned directory token mismatch directory=$Directory owner=$owner"
    }
    return $names
}

function Remove-RemoteOwnedDirectoryIfPresent {
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [Parameter(Mandatory = $true)][string]$OwnerName,
        [Parameter(Mandatory = $true)][string[]]$AllowedNames
    )

    $state = Get-RemoteState -Path $Directory
    if ($state -ceq 'ABSENT') {
        if (-not $script:cleanupJournalValidated) {
            throw "Owned cleanup target is absent without a validated journal: $Directory"
        }
        return
    }
    if ($state -cne 'DIRECTORY') {
        throw "Owned cleanup target is not a directory: $Directory"
    }
    $names = @(Get-RemoteDirectoryNames `
        -Directory $Directory)
    if ($names.Count -eq 0) {
        if (-not $script:cleanupJournalValidated) {
            throw "Empty owned cleanup target lacks a validated journal: $Directory"
        }
        $emptyOutput = @(Invoke-Device `
            "set -e; test -d '$Directory'; test ! -L '$Directory'; entries=`$(LC_ALL=C ls -1a '$Directory' | grep -Ev '^[.][.]?$' || true); test -z `"`$entries`"; rm -r '$Directory'; test ! -e '$Directory'; test ! -L '$Directory'; echo OWNED_DIRECTORY_REMOVED")
        if ($emptyOutput -notcontains
                'OWNED_DIRECTORY_REMOVED') {
            throw "Empty owned directory cleanup was not verified: $Directory"
        }
        return
    }
    $names = @(Assert-RemoteOwnedDirectory `
        -Directory $Directory -OwnerName $OwnerName `
        -AllowedNames $AllowedNames)
    $parts = @('set -e')
    foreach ($name in @($names | Where-Object {
                $_ -cne $OwnerName
            })) {
        $parts += "rm -f '$Directory/$name'"
    }
    $parts +=
        "entries=`$(LC_ALL=C ls -1a '$Directory' | grep -Ev '^[.][.]?$' || true)"
    $parts += "test `"`$entries`" = '$OwnerName'"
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

    if ((Get-RemoteState -Path $Remote) -cne 'REGULAR') {
        throw "Remote copy input is not regular: $Remote"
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

$template =
    Get-Content -LiteralPath $templateFailurePath -Raw |
    ConvertFrom-Json
$evidence =
    Get-Content -LiteralPath $evidencePath -Raw |
    ConvertFrom-Json
$run =
    Get-Content -LiteralPath $runManifestPath -Raw |
    ConvertFrom-Json

if ("$($evidence.schema)" -cne
        'bb10browser44-wpe2444-debug-pgo-recovery-v1' -or
        "$($evidence.token)" -cne $Token -or
        "$($evidence.validation_status)" -cne 'pass' -or
        [bool]$evidence.mergeable -or
        [bool]$evidence.e3_eligible -or
        [bool]$evidence.formal_collector_result_created -or
        "$($evidence.source_collector_sha256)" -cne
            $ExpectedCollectionCollectorSha256.ToLowerInvariant() -or
        "$($evidence.serialization_fixed_collector_sha256)" -cne
            $ExpectedSerializationFixedCollectorSha256.ToLowerInvariant() -or
        "$($evidence.recovery_script_sha256)" -cne
            $ExpectedRecoveryScriptSha256.ToLowerInvariant()) {
    throw 'Debug recovery evidence identity or exclusion policy mismatch'
}
if ("$($run.schema)" -cne
        'bb10browser44-wpe2444-debug-pgo-recovery-run-v1' -or
        "$($run.run_id)" -cne $runId -or
        "$($run.flavor)" -cne 'Debug' -or
        [bool]$run.collector_result_required -or
        [bool]$run.formal_collector_pass -or
        -not [bool]$run.recovery_only -or
        [bool]$run.mergeable -or
        [bool]$run.e3_eligible -or
        [bool]$run.release_merge_candidate -or
        [int]$run.weight -ne 0 -or
        [bool]$run.normal_term_verified -or
        [bool]$run.profile_stable_across_term_verified -or
        "$($run.collection_collector_sha256)" -cne
            $ExpectedCollectionCollectorSha256.ToLowerInvariant() -or
        "$($run.serialization_fixed_collector_sha256)" -cne
            $ExpectedSerializationFixedCollectorSha256.ToLowerInvariant() -or
        "$($run.recovery_script_sha256)" -cne
            $ExpectedRecoveryScriptSha256.ToLowerInvariant()) {
    throw 'Debug recovery run identity or exclusion policy mismatch'
}

$profiles = @($run.profiles)
if ($profiles.Count -ne 3 -or
        [int]$run.profile_count -ne 3 -or
        [int]$evidence.profile_count -ne 3) {
    throw 'Recovery result must contain exactly three Debug profiles'
}
$profileBytes = [long]0
$profileNames = @()
foreach ($profile in $profiles) {
    $name = "$($profile.name)"
    if ($name -cnotmatch
            '^[1-9][0-9]*-[A-Za-z0-9_.-]+[.]profraw$' -or
            $name -cin $profileNames) {
        throw "Unsafe or duplicate local profile name: $name"
    }
    $profileNames += $name
    $localProfile = Join-Path $profilesLocal $name
    if (-not (Test-Path -LiteralPath `
            $localProfile -PathType Leaf)) {
        throw "Local recovery profile is missing: $localProfile"
    }
    $item = Get-Item -LiteralPath $localProfile
    $sha = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $localProfile).Hash.ToLowerInvariant()
    if ([long]$item.Length -ne [long]$profile.bytes -or
            $sha -cne "$($profile.sha256)" -or
            -not [bool]$profile.double_scp_sha256_verified -or
            "$($profile.first_scp_sha256)" -cne $sha -or
            "$($profile.second_scp_sha256)" -cne $sha) {
        throw "Local recovery profile verification failed: $name"
    }
    $profileBytes += [long]$item.Length
}
$actualLocalNames = @(
    Get-ChildItem -LiteralPath $profilesLocal -Force |
    ForEach-Object { "$($_.Name)" } |
    Sort-Object -CaseSensitive
)
if (($actualLocalNames -join "`n") -cne
        (@($profileNames | Sort-Object -CaseSensitive) -join "`n") -or
        [long]$run.profile_bytes -ne $profileBytes -or
        [long]$evidence.profile_bytes -ne $profileBytes) {
    throw 'Local recovery profile inventory mismatch'
}

$llvmLines = @([IO.File]::ReadAllLines($llvmEvidencePath))
foreach ($llvmMarker in @(
    'llvm_version=17.0.6',
    'DEBUG_RECOVERY_LLVM_VALIDATION=PASS',
    'status=pass'
)) {
    if (@($llvmLines | Where-Object {
                $_.Trim() -ceq $llvmMarker
            }).Count -ne 1) {
        throw "LLVM evidence marker is missing or duplicated: $llvmMarker"
    }
}
if (@($llvmLines | Where-Object {
            $_ -cmatch '^Total functions: [1-9][0-9]*$'
        }).Count -ne 1 -or
        @($llvmLines | Where-Object {
            $_ -cmatch '^DEBUG_PROFDATA_SHA256=[0-9a-f]{64}$'
        }).Count -ne 1) {
    throw 'LLVM evidence totals or profdata hash are invalid'
}

$processRows = @(Invoke-Device 'pidin ar 2>/dev/null')
if (@($processRows | Where-Object {
            $_ -match
                'BB10Browser44|WPEWebProcess|WPENetworkProcess|pdebug'
        }).Count -ne 0) {
    throw 'Browser or pdebug is running during final recovery cleanup'
}
foreach ($activePath in @(
    "$remoteSessionRoot/debug",
    '/var/tmp/bb10browser44-pgo-training.lock',
    '/var/tmp/bb10browser44-interaction-ab.lock'
)) {
    if ((Get-RemoteState -Path $activePath) -cne 'ABSENT') {
        throw "Active collector state exists during final cleanup: $activePath"
    }
}

$settingsCopy = Join-Path `
    $work "finalizer-current-settings-$Token.conf"
if (Test-Path -LiteralPath $settingsCopy) {
    throw "Finalizer settings copy already exists: $settingsCopy"
}
try {
    Copy-FromDevice -Remote $remoteSettings `
        -Local $settingsCopy
    if ((Get-FileHash -Algorithm SHA256 `
            -LiteralPath $settingsCopy).Hash.ToLowerInvariant() -cne
            (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $snapshotSettingsPath).Hash.ToLowerInvariant()) {
        throw 'Live settings no longer match the recovered snapshot'
    }
}
finally {
    if (Test-Path -LiteralPath $settingsCopy) {
        Remove-Item -Force -LiteralPath $settingsCopy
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
$ownedContracts = @(
    [pscustomobject]@{
        Directory = $remoteRestoreStage
        Allowed = $restoreStageAllowed
    },
    [pscustomobject]@{
        Directory = $remoteRestoreJournal
        Allowed = $restoreJournalAllowed
    },
    [pscustomobject]@{
        Directory = $remoteBackup
        Allowed = $backupAllowed
    },
    [pscustomobject]@{
        Directory = $remoteArchivedLocks[0]
        Allowed = @('owner')
    },
    [pscustomobject]@{
        Directory = $remoteArchivedLocks[1]
        Allowed = @('owner')
    }
)

$preCleanupEvidenceSha256 =
    (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $evidencePath).Hash.ToLowerInvariant()
$preCleanupRunSha256 =
    (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $runManifestPath).Hash.ToLowerInvariant()
$preCleanupLlvmSha256 =
    (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $llvmEvidencePath).Hash.ToLowerInvariant()
$expectedCleanupPaths = @(
    $remotePreservedProfileDir,
    $remoteRestoreStage,
    $remoteRestoreJournal,
    $remoteBackup
) + $remoteArchivedLocks
$cleanupJournal = $null
if (Test-Path -LiteralPath $cleanupJournalPath) {
    $cleanupJournal =
        Get-Content -LiteralPath $cleanupJournalPath -Raw |
        ConvertFrom-Json
    $evidenceMatchesJournal =
        "$($evidence.device_cleanup_status)" -ceq
            'pending-finalizer' -and
        "$($cleanupJournal.pre_cleanup_evidence_sha256)" -ceq
            $preCleanupEvidenceSha256
    $evidenceAlreadyCompleted =
        "$($evidence.device_cleanup_status)" -ceq
            'complete' -and
        "$($evidence.cleanup_finalizer_sha256)" -ceq
            $finalizerSha256
    if ("$($cleanupJournal.schema)" -cne
            'bb10browser44-wpe2444-debug-recovery-cleanup-journal-v1' -or
            "$($cleanupJournal.token)" -cne $Token -or
            "$($cleanupJournal.cleanup_finalizer_sha256)" -cne
                $finalizerSha256 -or
            "$($cleanupJournal.run_manifest_sha256)" -cne
                $preCleanupRunSha256 -or
            "$($cleanupJournal.llvm_evidence_sha256)" -cne
                $preCleanupLlvmSha256 -or
            (@($cleanupJournal.exact_owned_paths |
                    ForEach-Object { "$_" }) -join "`n") -cne
                ($expectedCleanupPaths -join "`n") -or
            -not ($evidenceMatchesJournal -or
                $evidenceAlreadyCompleted)) {
        throw 'Recovery cleanup journal identity mismatch'
    }
    $script:cleanupJournalValidated = $true
}

$expectedInitialRootNames = @(
    '.collector-owner',
    $runId
) | Sort-Object -CaseSensitive
$profileRootState =
    Get-RemoteState -Path $remotePreservedProfileDir
$profileCleanupMode = ''
if ($profileRootState -ceq 'DIRECTORY') {
    $rootNames = @(Get-RemoteDirectoryNames `
        -Directory $remotePreservedProfileDir)
    if (($rootNames -join "`n") -ceq
            ($expectedInitialRootNames -join "`n")) {
        $runNames = @(Get-RemoteDirectoryNames `
            -Directory $remoteRunProfileDir)
        if ($runNames.Count -ne 0 -or
                ((Invoke-Device `
                    "cat '$remotePreservedProfileDir/.collector-owner'") -join '').Trim() -cne
                    $Token) {
            throw 'Initial recovery profile cleanup state is not exact'
        }
        $profileCleanupMode = 'initial'
    }
    elseif ($rootNames.Count -eq 1 -and
            $rootNames[0] -ceq '.collector-owner') {
        if (-not $script:cleanupJournalValidated -or
                ((Invoke-Device `
                    "cat '$remotePreservedProfileDir/.collector-owner'") -join '').Trim() -cne
                    $Token) {
            throw 'Profile cleanup resume state lacks a validated owner'
        }
        $profileCleanupMode = 'run-removed'
    }
    elseif ($rootNames.Count -eq 0 -and
            $script:cleanupJournalValidated) {
        $profileCleanupMode = 'owner-removed'
    }
    else {
        throw 'Partially cleaned recovery profile state is not exact'
    }
}
elseif ($profileRootState -ceq 'ABSENT' -and
        $script:cleanupJournalValidated) {
    $profileCleanupMode = 'complete'
}
else {
    throw 'Recovery profile cleanup target has an unsafe or unjournaled state'
}

if (-not $script:cleanupJournalValidated) {
    if ($profileCleanupMode -cne 'initial') {
        throw 'A fresh cleanup journal requires the exact initial profile state'
    }
    foreach ($contract in $ownedContracts) {
        if ((Get-RemoteState `
                -Path $contract.Directory) -cne 'DIRECTORY') {
            throw "Fresh owned cleanup target is missing: $($contract.Directory)"
        }
        [void](Assert-RemoteOwnedDirectory `
            -Directory $contract.Directory `
            -OwnerName 'owner' `
            -AllowedNames $contract.Allowed)
    }
    if ($PreflightOnly) {
        Write-Output 'DEBUG_RECOVERY_CLEANUP_PREFLIGHT=PASS'
        exit 0
    }
    $cleanupJournal = [pscustomobject][ordered]@{
        schema_version = 1
        schema =
            'bb10browser44-wpe2444-debug-recovery-cleanup-journal-v1'
        created_utc = [DateTime]::UtcNow.ToString('o')
        token = $Token
        cleanup_finalizer_sha256 = $finalizerSha256
        pre_cleanup_evidence_sha256 =
            $preCleanupEvidenceSha256
        run_manifest_sha256 = $preCleanupRunSha256
        llvm_evidence_sha256 = $preCleanupLlvmSha256
        exact_owned_paths = $expectedCleanupPaths
    }
    [IO.File]::WriteAllText(
        $cleanupJournalPath,
        (($cleanupJournal | ConvertTo-Json -Depth 8) + "`n"),
        $utf8NoBom)
    $script:cleanupJournalValidated = $true
}
else {
    foreach ($contract in $ownedContracts) {
        $ownedState =
            Get-RemoteState -Path $contract.Directory
        if ($ownedState -ceq 'DIRECTORY') {
            $ownedNames = @(Get-RemoteDirectoryNames `
                -Directory $contract.Directory)
            if ($ownedNames.Count -gt 0) {
                [void](Assert-RemoteOwnedDirectory `
                    -Directory $contract.Directory `
                    -OwnerName 'owner' `
                    -AllowedNames $contract.Allowed)
            }
        }
        elseif ($ownedState -cne 'ABSENT') {
            throw "Journaled owned cleanup target is unsafe: $($contract.Directory)"
        }
    }
}
if ($PreflightOnly) {
    Write-Output 'DEBUG_RECOVERY_CLEANUP_PREFLIGHT=PASS'
    exit 0
}

if ($profileCleanupMode -ceq 'initial') {
    $runCleanupOutput = @(Invoke-Device `
        "set -e; test -d '$remoteRunProfileDir'; test ! -L '$remoteRunProfileDir'; entries=`$(LC_ALL=C ls -1a '$remoteRunProfileDir' | grep -Ev '^[.][.]?$' || true); test -z `"`$entries`"; rm -r '$remoteRunProfileDir'; test ! -e '$remoteRunProfileDir'; test ! -L '$remoteRunProfileDir'; echo RECOVERY_RUN_DIRECTORY_REMOVED")
    if ($runCleanupOutput -notcontains
            'RECOVERY_RUN_DIRECTORY_REMOVED') {
        throw 'Recovery run directory cleanup was not verified'
    }
}
$profileRootState =
    Get-RemoteState -Path $remotePreservedProfileDir
if ($profileRootState -ceq 'DIRECTORY') {
    $rootNames = @(Get-RemoteDirectoryNames `
        -Directory $remotePreservedProfileDir)
    if ($rootNames.Count -eq 1 -and
            $rootNames[0] -ceq '.collector-owner') {
        $rootCleanupOutput = @(Invoke-Device `
            "set -e; test -d '$remotePreservedProfileDir'; test ! -L '$remotePreservedProfileDir'; test -f '$remotePreservedProfileDir/.collector-owner'; test ! -L '$remotePreservedProfileDir/.collector-owner'; test `"`$(cat '$remotePreservedProfileDir/.collector-owner')`" = '$Token'; entries=`$(LC_ALL=C ls -1a '$remotePreservedProfileDir' | grep -Ev '^[.][.]?$' || true); test `"`$entries`" = '.collector-owner'; rm -r '$remotePreservedProfileDir'; test ! -e '$remotePreservedProfileDir'; test ! -L '$remotePreservedProfileDir'; echo RECOVERY_PROFILE_DIRECTORY_REMOVED")
    }
    elseif ($rootNames.Count -eq 0 -and
            $script:cleanupJournalValidated) {
        $rootCleanupOutput = @(Invoke-Device `
            "set -e; test -d '$remotePreservedProfileDir'; test ! -L '$remotePreservedProfileDir'; entries=`$(LC_ALL=C ls -1a '$remotePreservedProfileDir' | grep -Ev '^[.][.]?$' || true); test -z `"`$entries`"; rm -r '$remotePreservedProfileDir'; test ! -e '$remotePreservedProfileDir'; test ! -L '$remotePreservedProfileDir'; echo RECOVERY_PROFILE_DIRECTORY_REMOVED")
    }
    else {
        throw 'Recovery profile root changed before final removal'
    }
    if ($rootCleanupOutput -notcontains
            'RECOVERY_PROFILE_DIRECTORY_REMOVED') {
        throw 'Recovery profile directory cleanup was not verified'
    }
}
elseif ($profileRootState -cne 'ABSENT') {
    throw 'Recovery profile root is unsafe after run cleanup'
}

Remove-RemoteOwnedDirectoryIfPresent `
    -Directory $remoteRestoreStage -OwnerName 'owner' `
    -AllowedNames $restoreStageAllowed
Remove-RemoteOwnedDirectoryIfPresent `
    -Directory $remoteRestoreJournal -OwnerName 'owner' `
    -AllowedNames $restoreJournalAllowed
Remove-RemoteOwnedDirectoryIfPresent `
    -Directory $remoteBackup -OwnerName 'owner' `
    -AllowedNames $backupAllowed
foreach ($archivedLock in $remoteArchivedLocks) {
    Remove-RemoteOwnedDirectoryIfPresent `
        -Directory $archivedLock -OwnerName 'owner' `
        -AllowedNames @('owner')
}

foreach ($cleanedPath in @(
    $remotePreservedProfileDir,
    $remoteRestoreStage,
    $remoteRestoreJournal,
    $remoteBackup
) + $remoteArchivedLocks) {
    if ((Get-RemoteState -Path $cleanedPath) -cne 'ABSENT') {
        throw "Recovery cleanup did not remove exact owned state: $cleanedPath"
    }
}

$evidence.device_cleanup_status = 'complete'
$evidence | Add-Member -Force -NotePropertyName `
    cleanup_finalizer_sha256 `
    -NotePropertyValue $finalizerSha256
$evidence | Add-Member -Force -NotePropertyName `
    cleanup_completed_utc `
    -NotePropertyValue ([DateTime]::UtcNow.ToString('o'))
$cleanupJournalSha256 =
    (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $cleanupJournalPath).Hash.ToLowerInvariant()
$evidence | Add-Member -Force -NotePropertyName `
    cleanup_journal_relative_path `
    -NotePropertyValue 'DEBUG_RECOVERY_CLEANUP_JOURNAL.json'
$evidence | Add-Member -Force -NotePropertyName `
    cleanup_journal_sha256 `
    -NotePropertyValue $cleanupJournalSha256
$evidence | Add-Member -Force -NotePropertyName `
    recovery_script_git_blob_sha256 `
    -NotePropertyValue $recoveryGitBlobSha256
[IO.File]::WriteAllText(
    $evidencePath,
    (($evidence | ConvertTo-Json -Depth 14) + "`n"),
    $utf8NoBom)
$evidenceSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $evidencePath).Hash.ToLowerInvariant()
$runManifestSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $runManifestPath).Hash.ToLowerInvariant()
$llvmEvidenceSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $llvmEvidencePath).Hash.ToLowerInvariant()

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
        $ExpectedSerializationFixedCollectorSha256.ToLowerInvariant()
    recovery_script_sha256 =
        $ExpectedRecoveryScriptSha256.ToLowerInvariant()
    recovery_script_git_commit =
        $ExpectedRecoveryGitCommit.ToLowerInvariant()
    recovery_script_git_blob_sha256 =
        $recoveryGitBlobSha256
    cleanup_finalizer_sha256 = $finalizerSha256
    cleanup_journal_relative_path =
        'DEBUG_RECOVERY_CLEANUP_JOURNAL.json'
    cleanup_journal_sha256 = $cleanupJournalSha256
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
    active_collector_locks_absent = $true
    profile_count = $profiles.Count
    profile_bytes = $profileBytes
    run_manifest_relative_path =
        "runs/$runId/RUN_FETCH_MANIFEST.json"
    run_manifest_sha256 = $runManifestSha256
    debug_recovery_evidence_relative_path =
        'DEBUG_RECOVERY_EVIDENCE.json'
    debug_recovery_evidence_sha256 = $evidenceSha256
    llvm_evidence_relative_path =
        'DEBUG_RECOVERY_LLVM_VALIDATION.txt'
    llvm_evidence_sha256 = $llvmEvidenceSha256
    result_directory = $work
}
[IO.File]::WriteAllText(
    $resultPath,
    (($recoveryResult | ConvertTo-Json -Depth 14) + "`n"),
    $utf8NoBom)

Write-Output "DEBUG_RECOVERY_RESULT=$resultPath"
Write-Output "DEBUG_RECOVERY_EVIDENCE_SHA256=$evidenceSha256"
Write-Output "DEBUG_RECOVERY_PROFILE_COUNT=$($profiles.Count)"
Write-Output "DEBUG_RECOVERY_PROFILE_BYTES=$profileBytes"
Write-Output 'DEBUG_RECOVERY_FORMAL_COLLECTOR_PASS=FALSE'
Write-Output 'DEBUG_RECOVERY_E3_ELIGIBLE=FALSE'
Write-Output 'DEBUG_RECOVERY_STATUS=PASS'
