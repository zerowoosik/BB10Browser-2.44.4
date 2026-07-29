[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BarRel,

    [Parameter(Mandatory = $true)]
    [string]$ProvenanceRel,

    [Parameter(Mandatory = $true)]
    [string]$WinnerSettingsRel,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedProvenanceSha256,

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

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedWinnerSettingsSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedProfileRuntimeSha256,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9_.-]*[A-Za-z0-9])?$')]
    [string]$DName,

    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9_.-]{0,62}[A-Za-z0-9])?$')]
    [string]$PgoSession,

    [Parameter(Mandatory = $true)]
    [ValidateRange(1, 65535)]
    [int]$ExpectedBuildId,

    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor = 'Release',

    [ValidateSet('off', 'hot-baseline')]
    [string]$JitPolicy = 'hot-baseline',

    [ValidateSet(1000, 2000, 4000)]
    [int]$HotBaselineThreshold = 1000,

    [ValidatePattern('^[A-Za-z0-9](?:[A-Za-z0-9_.-]*[A-Za-z0-9])?$')]
    [string]$ResultSet = 'pgo-training',

    [ValidateRange(128, 8192)]
    [int]$MinimumSharedFreeMB = 256,

    [ValidateRange(64, 4096)]
    [int]$MinimumAppsFreeMB = 128,

    [ValidateRange(128, 16384)]
    [int]$MinimumWindowsFreeMB = 512,

    [ValidateRange(16, 4096)]
    [int]$MaximumRunProfileMB = 192,

    [ValidateRange(32, 8192)]
    [int]$MaximumTotalProfileMB = 512,

    [ValidateRange(3, 128)]
    [int]$MaximumProfilesPerRun = 24,

    [ValidateRange(4, 256)]
    [int]$MaximumProfilesTotal = 64,

    [ValidateRange(20, 180)]
    [int]$LaunchTimeoutSeconds = 60,

    [ValidateRange(20, 180)]
    [int]$StopTimeoutSeconds = 180,

    [ValidateRange(10, 120)]
    [int]$InventoryTimeoutSeconds = 30,

    [ValidateSet('169.254.0.1')]
    [string]$DeviceHost = '169.254.0.1',

    [ValidateSet('root')]
    [string]$DeviceUser = 'root',

    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk',

    [ValidateSet('C:\Program Files\Docker\Docker\resources\bin\docker.exe')]
    [string]$DockerPath =
        'C:\Program Files\Docker\Docker\resources\bin\docker.exe',

    [switch]$ContinueReleaseFromPinnedV3,

    [ValidatePattern('^(?:|[0-9]{8}-[0-9]{6}-[0-9a-f]{8})$')]
    [string]$ResumeDebugToken = '',

    [switch]$ResumeDebugCheckpointAttested,

    [ValidateSet('manual-interactive', 'unattended-load-only')]
    [string]$CollectionMode = 'manual-interactive'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$expectedE2RepairAuthority =
    'e2-network-dump-v2-repair-v2'
$expectedE2RepairProfile =
    'bb10browser-2444-e2-pgo-generate-r4'
$expectedE2RepairManifestSha256 =
    'a9597b85fa5679e4361868a437559a12bbbf9712689ae4c419172cb401d61503'
$expectedE2RepairArtifactGateSha256 =
    'ff5e3c33873bd2637137a03b7aad513105255454c06acc44696de6da8a2586c6'
$expectedE2RepairCompleteSha256 =
    '6cbfd889b86fa8dcb79750a1cf84c9b0bd24a44f68a4147730c251b01cbb534d'
$expectedE2RepairInstallHashSha256 =
    'd3daadadf301382edcfbfb41a18ad020207111a66ddd5a85a87dee9831feeb1e'
$expectedE2RepairSourceTreeSha256 =
    '6c178407d476b0ca307832ff0b09c1fbf6c5a4921069a6c93ff1ddf38a523dcb'
$expectedE2RepairBuildCheckpointSha256 =
    'd82fc9e558f771033feb2811da846fe97731e26fa7c095cefd55cc326ae1e36e'
$expectedE2RepairEngineSha256 =
    '2210d5fd14d480c78f28c48a2b0ce4a8bf0b206a8c7ae97bcbd122f2a65ed161'
$expectedE2RepairStagedEngineSha256 =
    '4d55fa5fd57a1d59ad7d0f3c39682e21d988b7c3ebea34920d4be99927c6e6d9'
$expectedE2RepairWebProcessSha256 =
    '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
$expectedE2RepairNetworkProcessSha256 =
    'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
$expectedE2RepairInjectedBundleSha256 =
    '9a431330597fbbdc58f08e59b91a2fbdb01bccac2fe790fea7a97f48a701bfb3'
$expectedE2RepairToolGitHead =
    '2853111089fcd564e82d80f493f89f62212fc5f1'
$expectedE2RepairToolTree =
    'bdbf58d39a3dc910411944d72d4225bfa70c7889'
$expectedE2RepairToolBundleSha256 =
    'd99ad45886a88a45fc119bf08dd86d382d390ee98163dfe561cff34376c9eeb7'
$expectedE2RepairToolArchiveSha256 =
    'f4a4a778f5a0512f9f548c523e3b1a33962171f88ada994fcb1d943b83156e10'
$expectedE2RepairVolumeOwner =
    'aae9b61aa0c64afb8d1958c620dd3a66'
$expectedE2ParentR3VolumeOwner =
    '1f04df5fc4cf49b8bc1746c790a722bc'
$expectedE2RepairShellSha256 =
    '2e53095ad511c78959bbea6c5ea865b8ce608966c96c7970aa384959dd74cf94'
$expectedE2ParentR3Profile =
    'bb10browser-2444-e2-pgo-generate-r3'
$expectedE2ParentR3EngineSha256 =
    'e5bac98a243e7caa27baeda094b8a4091801677a6b74a61b8824c5d413b89d30'
$expectedE2ParentR3WebProcessSha256 =
    '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
$expectedE2ParentR3NetworkProcessSha256 =
    'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
$expectedE2ParentR3ManifestSha256 =
    'bdb25011c393a673b310abca27d96ba54512e4560acca168299e4bd501364479'
$expectedE2ParentR3ArtifactGateSha256 =
    '04578e06f860f7613806d1b15872a61fc5218d90d1d76cbdf40172f4e71cf543'
$expectedE2ParentR3CompleteSha256 =
    '921874505d0ed8fed391c8292336a18e386c9765a77c737dafa0c19c6a7966cf'
$expectedE2ParentR3PostbuildSha256 =
    'ab911d3c0cfa63c8fae7e3657ef86a20e984743d2d884fe1e62eda0e9017c045'
$expectedE2ParentR3LibraryHashSha256 =
    '81829991b3969c84a21f9a68b120e84f2c835939ff61fb55e60372a64463413b'
$expectedE2ParentR3ToolsHashSha256 =
    'd5f1f66aaba2e75af78cde8e0bde9c9cc79fa8ea6048b11884c1dec1198cd1a0'
$expectedE2ParentR3AllocatorEvidenceSha256 =
    'ecba68f6c800fd3e9c7297d31edc200aba82678a9cab85e6dc0e4b3d9f1cca4c'
$expectedE2ParentR3EvidenceIndexSha256 =
    '36b02f0a300bde8f7a727e275b963eb6728db665749b8dfdda35d8b001544c0f'
$expectedE2ParentR3ArchiveEntryCount = [int64]211
$expectedE2ParentR3ArchiveTreeSha256 =
    '32bd183d2e4e249be042084e94bca27f5b3fe2f7d1b3ed5c9cd471d8c9b90dff'
$expectedE2RepairExplicitDump =
    'ui-web-finalize-network-usr2-main-context-v2'
$continuationSourceRootRel =
    'device-results\b142-r4-final3-unattended-load-only-release-v3\b142-e2-r4-general-web-v1-release-20260729-114228-bd870616'
$continuationSourceFailureSha256 =
    'feeddd7c34aec8464a6f9daf6f110465dea73b6c523dfde1bb2bc67fc44aa526'
$continuationSourceCollectorSha256 =
    '19261b04a8f9e56883933fd707ba727380285b1b0de68d8e6758d2aa7d60c680'
$continuationAdoptedRunIds = @(
    'r01-release-load-local-core',
    'r02-release-load-naver',
    'r03-release-load-wikipedia',
    'r04-release-load-youtube',
    'r05-release-load-telegram'
)
$continuationNewRunIds = @(
    'r07-release-load-daum'
)
$continuationFailedRunId = 'r06-release-load-slack'
$continueRelease = [bool]$ContinueReleaseFromPinnedV3
$unattendedLoadOnly =
    $CollectionMode -ceq 'unattended-load-only'
if ($ExpectedBuildId -ne 142) {
    throw "E2 PGO training collector requires exact app build B142: $ExpectedBuildId"
}
$resumeDebug = -not [string]::IsNullOrEmpty($ResumeDebugToken)
if ($resumeDebug -and
        ($BuildFlavor -cne 'Debug' -or
            -not $ResumeDebugCheckpointAttested)) {
    throw 'Debug recovery requires BuildFlavor=Debug and explicit checkpoint attestation'
}
if (-not $resumeDebug -and $ResumeDebugCheckpointAttested) {
    throw 'Debug checkpoint attestation cannot be supplied without a recovery token'
}
if ($resumeDebug -and $unattendedLoadOnly) {
    throw 'Unattended load-only collection cannot resume a manually attested Debug checkpoint'
}
if ($continueRelease -and
        ($resumeDebug -or
            $BuildFlavor -cne 'Release' -or
            -not $unattendedLoadOnly -or
            $JitPolicy -cne 'hot-baseline' -or
            $HotBaselineThreshold -ne 1000)) {
    throw 'Pinned v3 continuation requires fresh Release unattended-load-only hot-baseline threshold 1000'
}
if ($unattendedLoadOnly -and $JitPolicy -cne 'hot-baseline') {
    throw 'Unattended load-only collection requires Hot-baseline JIT training'
}
if ($StopTimeoutSeconds -lt 180) {
    throw 'PGO collection requires StopTimeoutSeconds=180 for the bounded 120-second cooperative profile drain'
}

$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$flavorLower = $BuildFlavor.ToLowerInvariant()
$applicationId = if ($BuildFlavor -eq 'Debug') {
    'com.example.BB10Browser44Debug'
}
else {
    'com.example.BB10Browser44'
}
$expectedDNamePrefix = "$applicationId."
if (-not $DName.StartsWith(
        $expectedDNamePrefix,
        [StringComparison]::Ordinal)) {
    throw "DName does not belong to flavor=$BuildFlavor application=$applicationId`: $DName"
}

$remoteSharedDir = '/accounts/1000/shared/misc/BB10Browser44'
$remoteSharedSettings = "$remoteSharedDir/settings.conf"
$remotePgoRoot = "$remoteSharedDir/pgo"
$remoteSessionRoot = "$remotePgoRoot/$PgoSession"
$remoteProfileDir = "$remoteSessionRoot/$flavorLower"
$pgoProfilePattern = '%p-%m.profraw'
$expectedProfileFile = "$remoteProfileDir/$pgoProfilePattern"
$profileDumpMethod =
    'fixed-network-sigusr2-preterm-ui-term-v2'
$continuationProfileDumpMethod =
    'immutable-prefix-r01-r05-cooperative-v2-suffix-r07-cooperative-v2-network-usr2-ui-term-v1'
$llvmImageRef = 'bb10browser-clang17-qnx:2444-r1'
$llvmImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$minimumLargeProfileBytes = [long]20 * [long]1048576
$maximumTinyProfileBytes = [long]1 * [long]1048576
$networkProfileSignalName = 'USR2'
$networkProfileSignalNumber = 17
$expectedProfileCountRanges = [ordered]@{
    ui = [ordered]@{ minimum = 1; maximum = 1 }
    network = [ordered]@{ minimum = 1; maximum = 2 }
    web = [ordered]@{ minimum = 3; maximum = 3 }
}
$installedNative = "/apps/$DName/native"
$installedEntry = "$installedNative/BB10Browser44"
$installedEngine = "$installedNative/lib/libWPEWebKit-2.0.so.1"
$installedWebProcess =
    "$installedNative/libexec/wpe-webkit-2.0/WPEWebProcess.bin"
$installedNetworkProcess =
    "$installedNative/libexec/wpe-webkit-2.0/WPENetworkProcess.bin"
$installedInjectedBundle =
    "$installedNative/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so"
$installedSettings = "$installedNative/data/settings.conf"
$profilePolicy = 'general-web-v1'
$collectionPolicy = if ($unattendedLoadOnly) {
    'general-web-unattended-load-only-v1'
}
else {
    $profilePolicy
}
$promotionScope = if ($unattendedLoadOnly) {
    'candidate-unattended-only'
}
else {
    'canonical-manual-interactive'
}
$loadObservationPolicy =
    'fixed-start-url-core-residency-display-awake-v1'
$manualAttestationRequired = -not $unattendedLoadOnly
$localFixtureAssetName = 'pgo-general-core.html'
$localFixtureBarPath = "native/assets/$localFixtureAssetName"
$installedLocalFixture =
    "$installedNative/assets/$localFixtureAssetName"
$localFixtureUrl = "file://$installedLocalFixture"
$jitTrainingPolicy = if ($JitPolicy -ceq 'hot-baseline') {
    "hot-baseline-threshold-$HotBaselineThreshold-concurrent-off-v1"
}
else {
    'jit-off-v1'
}

$token = if ($resumeDebug) {
    $ResumeDebugToken
}
else {
    "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$([Guid]::NewGuid().ToString('N').Substring(0, 8))"
}
$remoteLock = '/var/tmp/bb10browser44-pgo-training.lock'
$interactionAbLock = '/var/tmp/bb10browser44-interaction-ab.lock'
$remoteBackup = "/var/tmp/bb10browser44-pgo-$token-settings-backup"
$remoteRestoreStage = "$remoteSharedDir/.pgo-$token-restore-stage"
$remoteRestoreJournal = "$remoteSharedDir/.pgo-$token-restore-journal"
$remoteProfileOwner = "$remoteProfileDir/.collector-owner"

$resultRoot = Join-Path $root "device-results\$ResultSet"
$work = Join-Path $resultRoot "$PgoSession-$flavorLower-$token"
$snapshotLocal = Join-Path $work 'settings-snapshot'
$runsLocal = Join-Path $work 'runs'
$frozenBar = Join-Path $work 'input.bar'
$frozenProvenancePath = Join-Path $work 'bar.provenance.json'
$frozenWinnerSettings = Join-Path $work 'winner.settings.conf'
$packagedDescriptorLocal = Join-Path $work 'packaged-bar-descriptor.xml'
$installedDescriptorLocal = Join-Path $work 'installed-bar-descriptor.xml'
$installedStageEvidenceLocal =
    Join-Path $work 'installed-build-provenance'
$continuationOriginLocal = Join-Path $work 'continuation-origin'
$continuationFailureCopy = Join-Path `
    $continuationOriginLocal 'COLLECTOR_FAILURE.source.json'
$finalManifestPath = Join-Path $work 'COLLECTOR_RESULT.json'
$failureManifestPath = Join-Path $work 'COLLECTOR_FAILURE.json'

function Resolve-ProjectRelativeFile {
    param(
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$Label
    )

    if ([IO.Path]::IsPathRooted($RelativePath)) {
        throw "$Label must be a project-relative path: $RelativePath"
    }
    $candidate = [IO.Path]::GetFullPath((Join-Path $root $RelativePath))
    $prefix = $root.TrimEnd('\') + '\'
    if (-not $candidate.StartsWith(
            $prefix,
            [StringComparison]::OrdinalIgnoreCase)) {
        throw "$Label escapes the project root: $RelativePath"
    }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
        throw "$Label is missing: $candidate"
    }
    return $candidate
}

function Normalize-Sha256 {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    if ($Value -notmatch '^[0-9A-Fa-f]{64}$') {
        throw "Invalid SHA-256 value: $Value"
    }
    return $Value.ToLowerInvariant()
}

function Get-TextSha256 {
    param(
        [AllowEmptyString()]
        [Parameter(Mandatory = $true)]
        [string]$Value
    )

    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Value)
        return ([BitConverter]::ToString(
                $algorithm.ComputeHash($bytes))).Replace(
            '-',
            '').ToLowerInvariant()
    }
    finally {
        $algorithm.Dispose()
    }
}

function Get-RequiredProperty {
    param(
        [Parameter(Mandatory = $true)][object]$Object,
        [Parameter(Mandatory = $true)][string]$Name
    )

    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property) {
        throw "Provenance is missing mandatory property: $Name"
    }
    return $property.Value
}

function Get-CompactJson {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Value
    )

    return ($Value | ConvertTo-Json -Depth 32 -Compress)
}

function Resolve-CollectorRelativeFile {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CollectorRoot,

        [Parameter(Mandatory = $true)]
        [string]$RelativePath,

        [Parameter(Mandatory = $true)]
        [string]$Label
    )

    $normalizedRelativePath =
        $RelativePath.Replace('\', '/')
    if ([string]::IsNullOrWhiteSpace($RelativePath) -or
            [IO.Path]::IsPathRooted($RelativePath) -or
            $normalizedRelativePath.Contains(':') -or
            $normalizedRelativePath -match
                '(^|/)[.]{1,2}(/|$)') {
        throw "$Label is not a safe collector-relative path: $RelativePath"
    }
    $collectorRootFull = [IO.Path]::GetFullPath($CollectorRoot)
    $candidate = [IO.Path]::GetFullPath((Join-Path `
        $collectorRootFull $normalizedRelativePath.Replace('/', '\')))
    $prefix = $collectorRootFull.TrimEnd('\') + '\'
    if (-not $candidate.StartsWith(
            $prefix,
            [StringComparison]::OrdinalIgnoreCase)) {
        throw "$Label escapes the collector root: $RelativePath"
    }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
        throw "$Label is missing: $candidate"
    }
    $item = Get-Item -Force -LiteralPath $candidate
    if (($item.Attributes -band
            [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "$Label cannot be a reparse point: $candidate"
    }
    return $candidate
}

function Get-CollectorTreeEvidence {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CollectorRoot,

        [Parameter(Mandatory = $true)]
        [string]$TreeRoot
    )

    $collectorRootFull = [IO.Path]::GetFullPath($CollectorRoot)
    $treeRootFull = [IO.Path]::GetFullPath($TreeRoot)
    $collectorPrefix = $collectorRootFull.TrimEnd('\') + '\'
    if ($treeRootFull -cne $collectorRootFull -and
            -not $treeRootFull.StartsWith(
                $collectorPrefix,
                [StringComparison]::OrdinalIgnoreCase)) {
        throw "Tree root escapes collector root: $TreeRoot"
    }
    if (-not (Test-Path -LiteralPath $treeRootFull `
            -PathType Container)) {
        throw "Collector tree root is missing: $treeRootFull"
    }

    $rootItem = Get-Item -Force -LiteralPath $treeRootFull
    if (($rootItem.Attributes -band
            [IO.FileAttributes]::ReparsePoint) -ne 0) {
        throw "Collector tree root cannot be a reparse point: $treeRootFull"
    }
    $allItems = @(Get-ChildItem -Force -Recurse `
        -LiteralPath $treeRootFull)
    $unsafeItems = @($allItems | Where-Object {
            ($_.Attributes -band
                [IO.FileAttributes]::ReparsePoint) -ne 0
        })
    if ($unsafeItems.Count -gt 0) {
        throw "Collector tree contains a reparse point: $($unsafeItems.FullName -join ',')"
    }

    $entries =
        New-Object 'System.Collections.Generic.List[object]'
    foreach ($file in @($allItems | Where-Object {
                -not $_.PSIsContainer
            })) {
        $relative = $file.FullName.Substring(
            $collectorRootFull.Length).TrimStart(
            [char[]]@('\', '/')).Replace('\', '/')
        if ([string]::IsNullOrEmpty($relative) -or
                $relative.Contains(':') -or
                $relative -match '(^|/)[.]{1,2}(/|$)') {
            throw "Collector tree produced an unsafe relative path: $relative"
        }
        $sha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $file.FullName).Hash.ToLowerInvariant()
        $line = "$relative|$([long]$file.Length)|$sha256"
        $entries.Add([pscustomobject][ordered]@{
                relative_path = $relative
                bytes = [long]$file.Length
                sha256 = $sha256
                canonical_line = $line
            })
    }
    $lines = [string[]]@($entries | ForEach-Object {
            "$($_.canonical_line)"
        })
    [Array]::Sort($lines, [StringComparer]::Ordinal)
    $canonical = $lines -join "`n"
    $bytes = [long]0
    foreach ($entry in $entries) {
        $bytes += [long]$entry.bytes
    }
    return [pscustomobject][ordered]@{
        file_count = $entries.Count
        file_bytes = $bytes
        tree_sha256 = Get-TextSha256 -Value $canonical
        canonical = $canonical
        entries = $entries.ToArray()
    }
}

function Import-PinnedReleaseContinuation {
    $sourceRoot = [IO.Path]::GetFullPath((Join-Path `
        $root $continuationSourceRootRel))
    $projectPrefix = $root.TrimEnd('\') + '\'
    if (-not $sourceRoot.StartsWith(
            $projectPrefix,
            [StringComparison]::OrdinalIgnoreCase) -or
            -not (Test-Path -LiteralPath $sourceRoot `
                -PathType Container)) {
        throw "Pinned continuation source root is missing or unsafe: $sourceRoot"
    }
    if (Test-Path -LiteralPath (Join-Path `
            $sourceRoot 'COLLECTOR_RESULT.json')) {
        throw "Pinned continuation source unexpectedly has a terminal success result: $sourceRoot"
    }

    $sourceTreeBefore = Get-CollectorTreeEvidence `
        -CollectorRoot $sourceRoot -TreeRoot $sourceRoot
    $sourceFailurePath = Resolve-CollectorRelativeFile `
        -CollectorRoot $sourceRoot `
        -RelativePath 'COLLECTOR_FAILURE.json' `
        -Label 'Pinned continuation failure manifest'
    $sourceFailureSha256 = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $sourceFailurePath).Hash.ToLowerInvariant()
    if ($sourceFailureSha256 -cne
            $continuationSourceFailureSha256) {
        throw "Pinned continuation failure SHA mismatch actual=$sourceFailureSha256 expected=$continuationSourceFailureSha256"
    }
    $sourceFailure = Get-Content -Raw `
        -LiteralPath $sourceFailurePath | ConvertFrom-Json

    $sourceContracts = @(
        [pscustomobject]@{
            Name = 'schema_version'
            Value = '7'
        },
        [pscustomobject]@{
            Name = 'schema'
            Value =
                'bb10browser44-wpe2444-e2-pgo-training-collector-v7'
        },
        [pscustomobject]@{
            Name = 'status'
            Value = 'fail'
        },
        [pscustomobject]@{
            Name = 'collection_status'
            Value = 'failed-evidence-preserved'
        },
        [pscustomobject]@{
            Name = 'collector_sha256'
            Value = $continuationSourceCollectorSha256
        },
        [pscustomobject]@{
            Name = 'pgo_session'
            Value = $PgoSession
        },
        [pscustomobject]@{
            Name = 'build_id'
            Value = "$ExpectedBuildId"
        },
        [pscustomobject]@{
            Name = 'flavor'
            Value = 'Release'
        },
        [pscustomobject]@{
            Name = 'build_flavor'
            Value = 'Release'
        },
        [pscustomobject]@{
            Name = 'dname'
            Value = $DName
        },
        [pscustomobject]@{
            Name = 'collection_mode'
            Value = 'unattended-load-only'
        },
        [pscustomobject]@{
            Name = 'collection_policy'
            Value = $collectionPolicy
        },
        [pscustomobject]@{
            Name = 'promotion_scope'
            Value = $promotionScope
        },
        [pscustomobject]@{
            Name = 'bar_sha256'
            Value = $expected.bar
        },
        [pscustomobject]@{
            Name = 'engine_sha256'
            Value = $expected.engine
        },
        [pscustomobject]@{
            Name = 'settings_sha256'
            Value = $expected.settings
        },
        [pscustomobject]@{
            Name = 'winner_settings_sha256'
            Value = $expected.winner_settings
        },
        [pscustomobject]@{
            Name = 'profile_runtime_sha256'
            Value = $expected.profile_runtime
        },
        [pscustomobject]@{
            Name = 'provenance_sha256'
            Value = $expected.provenance
        },
        [pscustomobject]@{
            Name = 'parent_e1_git_head'
            Value = $parentE1GitHead
        },
        [pscustomobject]@{
            Name = 'parent_e1_webkit_sha256'
            Value = $parentE1WebKitSha256
        }
    )
    foreach ($contract in $sourceContracts) {
        $actual = "$(
            Get-RequiredProperty -Object $sourceFailure `
                -Name $contract.Name
        )"
        if ($actual -cne "$($contract.Value)") {
            throw "Pinned continuation source mismatch field=$($contract.Name) actual=$actual expected=$($contract.Value)"
        }
    }
    $failureEvidence = Get-RequiredProperty `
        -Object $sourceFailure -Name 'failure_run_evidence'
    if ($null -eq $failureEvidence -or
            "$(Get-RequiredProperty -Object $failureEvidence `
                -Name 'run_id')" -cne
                $continuationFailedRunId) {
        throw "Pinned continuation source failure run is not $continuationFailedRunId"
    }

    $sourceRuns = @(
        Get-RequiredProperty -Object $sourceFailure -Name 'runs'
    )
    $sourceRunIds = @($sourceRuns | ForEach-Object {
            "$(Get-RequiredProperty -Object $_ -Name 'run_id')"
        })
    if (($sourceRunIds -join "`n") -cne
            ($continuationAdoptedRunIds -join "`n")) {
        throw "Pinned continuation source completed run set mismatch actual=$($sourceRunIds -join ',') expected=$($continuationAdoptedRunIds -join ',')"
    }

    $importedRuns =
        New-Object 'System.Collections.Generic.List[object]'
    $adoptedRunEvidence =
        New-Object 'System.Collections.Generic.List[object]'
    $aggregateEntries =
        New-Object 'System.Collections.Generic.List[object]'
    $adoptedProfileCount = 0
    $adoptedProfileBytes = [long]0

    foreach ($runId in $continuationAdoptedRunIds) {
        $failureRunMatches = @($sourceRuns | Where-Object {
                "$(Get-RequiredProperty -Object $_ `
                    -Name 'run_id')" -ceq $runId
            })
        if ($failureRunMatches.Count -ne 1) {
            throw "Pinned continuation source run is missing or duplicated: $runId"
        }
        $failureRun = $failureRunMatches[0]
        if ([bool](Get-RequiredProperty -Object $failureRun `
                -Name 'release_merge_candidate') -or
                [int](Get-RequiredProperty -Object $failureRun `
                    -Name 'weight') -ne 0 -or
                -not [bool](Get-RequiredProperty `
                    -Object $failureRun `
                    -Name 'intended_release_merge_candidate') -or
                [int](Get-RequiredProperty -Object $failureRun `
                    -Name 'intended_weight') -ne 1) {
            throw "Pinned continuation source run demotion is invalid: $runId"
        }

        $fetchRelative =
            "runs/$runId/RUN_FETCH_MANIFEST.json"
        if ("$(Get-RequiredProperty -Object $failureRun `
                -Name 'fetch_manifest_relative_path')" -cne
                $fetchRelative) {
            throw "Pinned continuation fetch path mismatch run=$runId"
        }
        $fetchPath = Resolve-CollectorRelativeFile `
            -CollectorRoot $sourceRoot `
            -RelativePath $fetchRelative `
            -Label "Pinned run fetch manifest $runId"
        $fetchSha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $fetchPath).Hash.ToLowerInvariant()
        if ($fetchSha256 -cne "$(
                Get-RequiredProperty -Object $failureRun `
                    -Name 'fetch_manifest_sha256'
            )") {
            throw "Pinned run fetch manifest SHA mismatch run=$runId"
        }
        $fetchRun = Get-Content -Raw `
            -LiteralPath $fetchPath | ConvertFrom-Json
        if ("$(Get-RequiredProperty -Object $fetchRun `
                -Name 'run_id')" -cne $runId -or
                "$(Get-RequiredProperty -Object $fetchRun `
                    -Name 'collector_sha256')" -cne
                    $continuationSourceCollectorSha256 -or
                -not [bool](Get-RequiredProperty -Object $fetchRun `
                    -Name 'collector_result_required') -or
                -not [bool](Get-RequiredProperty -Object $fetchRun `
                    -Name 'release_merge_candidate') -or
                [int](Get-RequiredProperty -Object $fetchRun `
                    -Name 'weight') -ne 1 -or
                -not [bool](Get-RequiredProperty -Object $fetchRun `
                    -Name 'candidate_merge_eligible')) {
            throw "Pinned original run manifest is not a weight-one Release candidate: $runId"
        }

        $reconstructed = [ordered]@{}
        foreach ($property in $failureRun.PSObject.Properties) {
            if ($property.Name -in @(
                    'fetch_manifest_sha256',
                    'intended_release_merge_candidate',
                    'intended_weight'
                )) {
                continue
            }
            $value = $property.Value
            if ($property.Name -ceq
                    'release_merge_candidate') {
                $value = [bool](Get-RequiredProperty `
                    -Object $failureRun `
                    -Name 'intended_release_merge_candidate')
            }
            elseif ($property.Name -ceq 'weight') {
                $value = [int](Get-RequiredProperty `
                    -Object $failureRun `
                    -Name 'intended_weight')
            }
            $reconstructed[$property.Name] = $value
        }
        if ((Get-CompactJson -Value (
                    [pscustomobject]$reconstructed
                )) -cne (Get-CompactJson -Value $fetchRun)) {
            throw "Pinned source failure run does not reconstruct to its immutable fetch manifest: $runId"
        }

        foreach ($lineage in @(
            [pscustomobject]@{
                Name = 'pgo_session'
                Value = $PgoSession
            },
            [pscustomobject]@{
                Name = 'parent_e1_git_head'
                Value = $parentE1GitHead
            },
            [pscustomobject]@{
                Name = 'parent_e1_webkit_sha256'
                Value = $parentE1WebKitSha256
            },
            [pscustomobject]@{
                Name = 'bar_sha256'
                Value = $expected.bar
            },
            [pscustomobject]@{
                Name = 'engine_sha256'
                Value = $expected.engine
            },
            [pscustomobject]@{
                Name = 'settings_sha256'
                Value = $expected.settings
            },
            [pscustomobject]@{
                Name = 'profile_runtime_sha256'
                Value = $expected.profile_runtime
            },
            [pscustomobject]@{
                Name = 'flavor'
                Value = 'Release'
            },
            [pscustomobject]@{
                Name = 'execution_mode'
                Value = 'unattended-load-only'
            },
            [pscustomobject]@{
                Name = 'collection_policy'
                Value = $collectionPolicy
            },
            [pscustomobject]@{
                Name = 'promotion_scope'
                Value = $promotionScope
            }
        )) {
            $actualLineage = "$(
                Get-RequiredProperty -Object $fetchRun `
                    -Name $lineage.Name
            )"
            if ($actualLineage -cne "$($lineage.Value)") {
                throw "Pinned run lineage mismatch run=$runId field=$($lineage.Name)"
            }
        }

        $settingsRelative =
            "runs/$runId/run.settings.conf"
        if ("$(Get-RequiredProperty -Object $fetchRun `
                -Name 'run_settings_relative_path')" -cne
                $settingsRelative) {
            throw "Pinned run settings path mismatch run=$runId"
        }
        $settingsPath = Resolve-CollectorRelativeFile `
            -CollectorRoot $sourceRoot `
            -RelativePath $settingsRelative `
            -Label "Pinned run settings $runId"
        $settingsHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $settingsPath).Hash.ToLowerInvariant()
        if ($settingsHash -cne "$(
                Get-RequiredProperty -Object $fetchRun `
                    -Name 'run_settings_sha256'
            )") {
            throw "Pinned run settings SHA mismatch run=$runId"
        }

        $profiles = @(
            Get-RequiredProperty -Object $fetchRun -Name 'profiles'
        )
        $profileCount = [int](Get-RequiredProperty `
            -Object $fetchRun -Name 'profile_count')
        $profileBytes = [long](Get-RequiredProperty `
            -Object $fetchRun -Name 'profile_bytes')
        $profileBytesSum = [long]0
        if ($profiles.Count -ne $profileCount -or
                $profileCount -lt 5 -or
                $profileCount -gt 6) {
            throw "Pinned run profile count is invalid run=$runId count=$profileCount"
        }
        foreach ($profile in $profiles) {
            $profileName = "$(
                Get-RequiredProperty -Object $profile -Name 'name'
            )"
            if ($profileName -cnotmatch
                    '^[A-Za-z0-9._-]+[.]profraw$') {
                throw "Pinned run profile name is unsafe run=$runId name=$profileName"
            }
            $profileRelative =
                "runs/$runId/profiles/$profileName"
            if ("$(Get-RequiredProperty -Object $profile `
                    -Name 'relative_path')" -cne
                    $profileRelative) {
                throw "Pinned run profile path mismatch run=$runId name=$profileName"
            }
            $profilePath = Resolve-CollectorRelativeFile `
                -CollectorRoot $sourceRoot `
                -RelativePath $profileRelative `
                -Label "Pinned run profile $runId/$profileName"
            $profileItem = Get-Item -LiteralPath $profilePath
            $recordedBytes = [long](Get-RequiredProperty `
                -Object $profile -Name 'bytes')
            $recordedSha256 = "$(
                Get-RequiredProperty -Object $profile -Name 'sha256'
            )"
            $actualProfileSha256 =
                (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath $profilePath).Hash.ToLowerInvariant()
            if ([long]$profileItem.Length -ne $recordedBytes -or
                    $actualProfileSha256 -cne
                        $recordedSha256) {
                throw "Pinned run profile identity mismatch run=$runId name=$profileName"
            }
            $profileBytesSum += $recordedBytes
        }
        if ($profileBytesSum -ne $profileBytes) {
            throw "Pinned run profile byte sum mismatch run=$runId actual=$profileBytesSum expected=$profileBytes"
        }

        foreach ($mapRecord in @(
                Get-RequiredProperty -Object $fetchRun `
                    -Name 'map_records'
            )) {
            $mapRelative = "$(
                Get-RequiredProperty -Object $mapRecord `
                    -Name 'map_relative_path'
            )"
            if (-not $mapRelative.StartsWith(
                    "runs/$runId/maps/",
                    [StringComparison]::Ordinal)) {
                throw "Pinned run map path escapes its run: $mapRelative"
            }
            $mapPath = Resolve-CollectorRelativeFile `
                -CollectorRoot $sourceRoot `
                -RelativePath $mapRelative `
                -Label "Pinned run map $runId"
            $mapSha256 = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $mapPath).Hash.ToLowerInvariant()
            if ($mapSha256 -cne "$(
                    Get-RequiredProperty -Object $mapRecord `
                        -Name 'map_sha256'
                )") {
                throw "Pinned run map SHA mismatch run=$runId path=$mapRelative"
            }
        }

        $llvmEvidence = Get-RequiredProperty `
            -Object $fetchRun `
            -Name 'llvm17_individual_validation'
        if (-not [bool](Get-RequiredProperty `
                -Object $llvmEvidence -Name 'verified')) {
            throw "Pinned run LLVM17 evidence is not verified: $runId"
        }
        $llvmRelative =
            "runs/$runId/LLVM17_PROFILE_VALIDATION.txt"
        if ("$(Get-RequiredProperty -Object $llvmEvidence `
                -Name 'evidence_relative_path')" -cne
                $llvmRelative) {
            throw "Pinned run LLVM17 evidence path mismatch: $runId"
        }
        $llvmPath = Resolve-CollectorRelativeFile `
            -CollectorRoot $sourceRoot `
            -RelativePath $llvmRelative `
            -Label "Pinned run LLVM17 evidence $runId"
        $llvmSha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $llvmPath).Hash.ToLowerInvariant()
        if ($llvmSha256 -cne "$(
                Get-RequiredProperty -Object $llvmEvidence `
                    -Name 'evidence_sha256'
            )") {
            throw "Pinned run LLVM17 evidence SHA mismatch: $runId"
        }

        $sourceRunDirectory = Join-Path `
            (Join-Path $sourceRoot 'runs') $runId
        $sourceRunTree = Get-CollectorTreeEvidence `
            -CollectorRoot $sourceRoot `
            -TreeRoot $sourceRunDirectory
        $destinationRunDirectory = Join-Path $runsLocal $runId
        if (Test-Path -LiteralPath $destinationRunDirectory) {
            throw "Continuation destination run already exists: $destinationRunDirectory"
        }
        Copy-Item -Recurse -LiteralPath $sourceRunDirectory `
            -Destination $destinationRunDirectory
        $destinationRunTree = Get-CollectorTreeEvidence `
            -CollectorRoot $work `
            -TreeRoot $destinationRunDirectory
        if ($sourceRunTree.file_count -ne
                $destinationRunTree.file_count -or
                $sourceRunTree.file_bytes -ne
                    $destinationRunTree.file_bytes -or
                $sourceRunTree.tree_sha256 -cne
                    $destinationRunTree.tree_sha256 -or
                $sourceRunTree.canonical -cne
                    $destinationRunTree.canonical) {
            throw "Continuation run byte-copy count mismatch: $runId"
        }
        foreach ($entry in $destinationRunTree.entries) {
            $aggregateEntries.Add($entry)
        }

        $fetchRun | Add-Member -NotePropertyName `
            fetch_manifest_sha256 `
            -NotePropertyValue $fetchSha256
        $importedRuns.Add($fetchRun)
        $adoptedProfileCount += $profileCount
        $adoptedProfileBytes += $profileBytes
        $adoptedRunEvidence.Add(
            [pscustomobject][ordered]@{
                run_id = $runId
                fetch_manifest_sha256 = $fetchSha256
                profile_count = $profileCount
                profile_bytes = $profileBytes
                referenced_file_count =
                    $destinationRunTree.file_count
                referenced_tree_sha256 =
                    $destinationRunTree.tree_sha256
            })
    }

    if ([int](Get-RequiredProperty -Object $sourceFailure `
            -Name 'completed_profile_count') -ne
            $adoptedProfileCount -or
            [long](Get-RequiredProperty -Object $sourceFailure `
                -Name 'completed_profile_bytes') -ne
                $adoptedProfileBytes) {
        throw "Pinned continuation source completed profile totals do not match the adopted runs"
    }
    if (Test-Path -LiteralPath (Join-Path `
            $runsLocal $continuationFailedRunId)) {
        throw "Partial source r06 was imported into the continuation result"
    }

    New-Item -ItemType Directory -Path `
        $continuationOriginLocal | Out-Null
    Copy-Item -LiteralPath $sourceFailurePath `
        -Destination $continuationFailureCopy
    $copiedFailureSha256 = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $continuationFailureCopy).Hash.ToLowerInvariant()
    if ($copiedFailureSha256 -cne
            $continuationSourceFailureSha256) {
        throw "Continuation source failure copy is not byte exact"
    }
    $sourceTreeAfter = Get-CollectorTreeEvidence `
        -CollectorRoot $sourceRoot -TreeRoot $sourceRoot
    if ($sourceTreeBefore.file_count -ne
            $sourceTreeAfter.file_count -or
            $sourceTreeBefore.file_bytes -ne
                $sourceTreeAfter.file_bytes -or
            $sourceTreeBefore.tree_sha256 -cne
                $sourceTreeAfter.tree_sha256 -or
            $sourceTreeBefore.canonical -cne
                $sourceTreeAfter.canonical) {
        throw "Pinned continuation source root changed during immutable import"
    }

    $aggregateLines = [string[]]@($aggregateEntries |
        ForEach-Object {
            "$($_.relative_path)|$($_.bytes)|$($_.sha256)"
        })
    [Array]::Sort(
        $aggregateLines,
        [StringComparer]::Ordinal)
    $aggregateCanonical = $aggregateLines -join "`n"
    return [pscustomobject][ordered]@{
        runs = $importedRuns.ToArray()
        profile_count = $adoptedProfileCount
        profile_bytes = $adoptedProfileBytes
        release_continuation = [pscustomobject][ordered]@{
            schema_version = 1
            schema =
                'bb10browser44-wpe2444-e2-pgo-release-continuation-v1'
            mode = 'immutable-prefix-copy-new-suffix'
            source_failure_relative_path =
                'continuation-origin/COLLECTOR_FAILURE.source.json'
            source_failure_sha256 =
                $continuationSourceFailureSha256
            source_collector_sha256 =
                $continuationSourceCollectorSha256
            continuation_collector_sha256 =
                $collectorSha256
            source_failed_run_id =
                $continuationFailedRunId
            adopted_run_ids =
                @($continuationAdoptedRunIds)
            newly_collected_run_ids =
                @($continuationNewRunIds)
            adopted_profile_count =
                $adoptedProfileCount
            adopted_profile_bytes =
                $adoptedProfileBytes
            adopted_file_count =
                $aggregateEntries.Count
            adopted_tree_sha256 =
                Get-TextSha256 -Value $aggregateCanonical
            source_root_mutated = $false
            byte_copy_sha256_verified = $true
            adopted_runs = $adoptedRunEvidence.ToArray()
        }
    }
}

function Get-UniqueRegexCapture {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Pattern,
        [Parameter(Mandatory = $true)][string]$Label
    )

    $regexMatches = [regex]::Matches($Text, $Pattern)
    if ($regexMatches.Count -ne 1 -or
            $regexMatches[0].Groups.Count -lt 2) {
        throw "$Label must have exactly one matching capture; found=$($regexMatches.Count)"
    }
    return $regexMatches[0].Groups[1].Value
}

function Assert-UniqueLiteralLine {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Line,
        [Parameter(Mandatory = $true)][string]$Label
    )

    $pattern =
        '(?m)^' + [regex]::Escape($Line) + '\r?$'
    $lineMatches = [regex]::Matches($Text, $pattern)
    if ($lineMatches.Count -ne 1) {
        throw "$Label must contain exactly one line '$Line'; found=$($lineMatches.Count)"
    }
}

function Get-UniqueEvidenceValue {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Label
    )

    return Get-UniqueRegexCapture `
        -Text $Text `
        -Pattern (
            '(?m)^' + [regex]::Escape($Name) +
            '=([^\r\n]+)\r?$'
        ) `
        -Label "$Label $Name"
}

function Assert-EvidenceValue {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Expected,
        [Parameter(Mandatory = $true)][string]$Label
    )

    $actual = Get-UniqueEvidenceValue `
        -Text $Text -Name $Name -Label $Label
    if ($actual -cne $Expected) {
        throw "$Label value mismatch field=$Name actual=$actual expected=$Expected"
    }
}

function Get-EvidenceSha256 {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Label
    )

    return Normalize-Sha256 (Get-UniqueEvidenceValue `
        -Text $Text -Name $Name -Label $Label)
}

function Get-Sha256ListFileSha256 {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$Label
    )

    return Normalize-Sha256 (Get-UniqueRegexCapture `
        -Text $Text `
        -Pattern (
            '(?m)^([0-9a-f]{64})  \./' +
            [regex]::Escape($RelativePath) + '\r?$'
        ) `
        -Label "$Label $RelativePath")
}

function Get-BarDescriptorText {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BarPath,

        [Parameter(Mandatory = $true)]
        [string]$ExpectedEntryPath
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($BarPath)
    try {
        $entries = @($archive.Entries | Where-Object {
                $_.FullName -cmatch
                    '^native/\.descriptor-[A-Za-z0-9_.-]+\.xml$'
            })
        if ($entries.Count -ne 1 -or
                $entries[0].FullName -cne $ExpectedEntryPath) {
            $actualEntries = @($entries | ForEach-Object {
                    $_.FullName
                }) -join ','
            throw "BAR packaged descriptor identity mismatch expected=$ExpectedEntryPath found=$($entries.Count) actual=$actualEntries"
        }
        $stream = $entries[0].Open()
        try {
            $reader = [IO.StreamReader]::new(
                $stream,
                [Text.Encoding]::UTF8,
                $true)
            try {
                return $reader.ReadToEnd()
            }
            finally {
                $reader.Dispose()
            }
        }
        finally {
            $stream.Dispose()
        }
    }
    finally {
        $archive.Dispose()
    }
}

function Get-BarAssetEvidence {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BarPath,

        [Parameter(Mandatory = $true)]
        [string]$ExpectedEntryPath
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($BarPath)
    try {
        $entries = @($archive.Entries | Where-Object {
                $_.FullName.Equals(
                    $ExpectedEntryPath,
                    [StringComparison]::OrdinalIgnoreCase)
            })
        if ($entries.Count -ne 1 -or
                $entries[0].FullName -cne $ExpectedEntryPath) {
            $actualEntries = @($entries | ForEach-Object {
                    $_.FullName
                }) -join ','
            throw "BAR fixture identity mismatch expected=$ExpectedEntryPath found=$($entries.Count) actual=$actualEntries"
        }
        if ([long]$entries[0].Length -lt 4096 -or
                [long]$entries[0].Length -gt 262144) {
            throw "BAR fixture size is outside the bounded policy path=$ExpectedEntryPath bytes=$($entries[0].Length)"
        }

        $stream = $entries[0].Open()
        $algorithm = [Security.Cryptography.SHA256]::Create()
        try {
            $sha256 = ([BitConverter]::ToString(
                    $algorithm.ComputeHash($stream))).Replace(
                '-',
                '').ToLowerInvariant()
        }
        finally {
            $algorithm.Dispose()
            $stream.Dispose()
        }
        return [pscustomobject][ordered]@{
            bar_path = $ExpectedEntryPath
            bytes = [long]$entries[0].Length
            sha256 = $sha256
        }
    }
    finally {
        $archive.Dispose()
    }
}

function Assert-E2Descriptor {
    param(
        [Parameter(Mandatory = $true)][string]$DescriptorText,
        [Parameter(Mandatory = $true)][string]$Label
    )

    try {
        [xml]$descriptorXml = $DescriptorText
    }
    catch {
        throw "$Label is not valid XML: $($_.Exception.Message)"
    }

    $idNodes = @($descriptorXml.SelectNodes('//*[local-name()="id"]'))
    if ($idNodes.Count -ne 1 -or
            "$($idNodes[0].InnerText)" -cne $applicationId) {
        throw "$Label application id mismatch expected=$applicationId"
    }

    $buildIdNodes =
        @($descriptorXml.SelectNodes('//*[local-name()="buildId"]'))
    $descriptorBuildId = 0
    if ($buildIdNodes.Count -ne 1 -or
            -not [int]::TryParse(
                "$($buildIdNodes[0].InnerText)",
                [ref]$descriptorBuildId) -or
            $descriptorBuildId -ne $ExpectedBuildId) {
        throw "$Label buildId mismatch expected=$ExpectedBuildId"
    }

    $profileNodes = @($descriptorXml.SelectNodes('//*[local-name()="env"]') |
        Where-Object {
            $_.GetAttribute('var') -ceq 'LLVM_PROFILE_FILE'
        })
    if ($profileNodes.Count -ne 1) {
        throw "$Label must contain exactly one descriptor-time LLVM_PROFILE_FILE environment entry"
    }
    $actualPattern = $profileNodes[0].GetAttribute('value')
    if ($actualPattern -cne $expectedProfileFile) {
        throw "$Label LLVM_PROFILE_FILE mismatch actual=$actualPattern expected=$expectedProfileFile"
    }
}

function Invoke-Device {
    param(
        [Parameter(Mandatory = $true)][string]$Command
    )

    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $plink -batch -ssh $target -i $KeyPath $Command 2>&1)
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

function Get-RemoteRegularFileState {
    param(
        [Parameter(Mandatory = $true)][string]$Path
    )

    $lines = @(Invoke-Device `
        "if [ -L '$Path' ]; then echo UNSAFE_SYMLINK; exit 76; elif [ -f '$Path' ]; then echo REGULAR; elif [ -e '$Path' ]; then echo UNSAFE_NONREGULAR; exit 76; else echo ABSENT; fi")
    if ($lines.Count -ne 1 -or
            $lines[0].Trim() -notin @('REGULAR', 'ABSENT')) {
        throw "Remote regular-file state is invalid: $Path"
    }
    return $lines[0].Trim()
}

function Assert-RemoteRegularFile {
    param(
        [Parameter(Mandatory = $true)][string]$Path
    )

    if ((Get-RemoteRegularFileState -Path $Path) -cne 'REGULAR') {
        throw "Remote file is absent or not a non-symlink regular file: $Path"
    }
}

function Copy-FromDevice {
    param(
        [Parameter(Mandatory = $true)][string]$Remote,
        [Parameter(Mandatory = $true)][string]$Local
    )

    Assert-RemoteRegularFile -Path $Remote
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
    param(
        [Parameter(Mandatory = $true)]
        [string]$RemotePath
    )

    $temporary = Join-Path $work `
        "device-sha-$([Guid]::NewGuid().ToString('N')).bin"
    try {
        Copy-FromDevice -Remote $RemotePath -Local $temporary
        return (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $temporary).Hash.ToLowerInvariant()
    }
    finally {
        if (Test-Path -LiteralPath $temporary) {
            Remove-Item -Force -LiteralPath $temporary
        }
    }
}

function Get-DeviceCksum {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RemotePath
    )

    Assert-RemoteRegularFile -Path $RemotePath
    $output = @(Invoke-Device "cksum '$RemotePath'")
    if ($output.Count -ne 1) {
        throw "Device cksum returned an unexpected row count path=$RemotePath count=$($output.Count)"
    }
    $match = [regex]::Match(
        $output[0],
        "^\s*([0-9]+)\s+([0-9]+)\s+$([regex]::Escape($RemotePath))\s*$")
    if (-not $match.Success) {
        throw "Device cksum output is malformed path=$RemotePath output=$($output[0])"
    }
    $crc = [uint64]0
    $bytes = [uint64]0
    if (-not [uint64]::TryParse(
            $match.Groups[1].Value,
            [ref]$crc) -or
            -not [uint64]::TryParse(
                $match.Groups[2].Value,
                [ref]$bytes)) {
        throw "Device cksum values are invalid path=$RemotePath"
    }
    return [pscustomobject][ordered]@{
        crc = $crc
        bytes = $bytes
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
        throw 'Display state has no CurrentBrightness value'
    }

    $brightness = 0.0
    if (-not [double]::TryParse(
            $brightnessText,
            [Globalization.NumberStyles]::Float,
            [Globalization.CultureInfo]::InvariantCulture,
            [ref]$brightness)) {
        throw "Malformed CurrentBrightness value: $brightnessText"
    }
    return $brightness
}

function Assert-DisplayAwake {
    $brightness = Get-DisplayBrightness
    if ($brightness -le 0.0) {
        throw 'Device display is off; wake and unlock it before profile collection'
    }
    return $brightness
}

function Confirm-DeviceUnlocked {
    [void](Assert-DisplayAwake)
    $confirmation = Read-Host `
        'On the PHONE, wake and unlock the screen. Type UNLOCKED here to continue'
    if ($confirmation -cne 'UNLOCKED') {
        throw 'Screen unlock confirmation was not provided'
    }
    return Assert-DisplayAwake
}

function Get-DeviceFreeKiB {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $marker = '__BB10_DF_COMPLETE__'
    $lines = @(Invoke-Device "set -e; df -k '$Path'; echo '$marker'")
    if ($lines.Count -lt 2 -or $lines[-1].Trim() -cne $marker) {
        throw "df did not return a complete result for path=$Path"
    }

    $dataLines = @($lines[0..($lines.Count - 2)] |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($dataLines.Count -lt 1) {
        throw "df returned no filesystem row for path=$Path"
    }
    $parts = @($dataLines[-1].Trim() -split '\s+')
    $capacityIndex = -1
    for ($index = 0; $index -lt $parts.Count; $index++) {
        if ($parts[$index] -match '^[0-9]+%$') {
            $capacityIndex = $index
            break
        }
    }
    if ($capacityIndex -lt 1) {
        throw "Could not locate the capacity column in df output: $($dataLines[-1])"
    }

    $available = [long]0
    if (-not [long]::TryParse(
            $parts[$capacityIndex - 1],
            [ref]$available) -or $available -lt 0) {
        throw "Could not parse available KiB from df output: $($dataLines[-1])"
    }
    return $available
}

function Assert-WindowsFreeSpace {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $fullPath = [IO.Path]::GetFullPath($Path)
    $drive = @(Get-PSDrive -PSProvider FileSystem |
        Where-Object {
            $fullPath.StartsWith(
                "$($_.Root)",
                [StringComparison]::OrdinalIgnoreCase)
        } |
        Sort-Object -Property { $_.Root.Length } -Descending |
        Select-Object -First 1)
    if ($drive.Count -ne 1) {
        throw "Could not resolve a filesystem drive for result path: $fullPath"
    }

    $requiredBytes =
        ([long]$MinimumWindowsFreeMB +
            [long]$MaximumTotalProfileMB) * [long]1048576
    if ([long]$drive[0].Free -lt $requiredBytes) {
        throw "Windows result drive is too full free=$($drive[0].Free) required=$requiredBytes"
    }
    return [long]$drive[0].Free
}

function Assert-DeviceStorage {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Stage
    )

    $sharedFreeKiB = Get-DeviceFreeKiB -Path $remoteSharedDir
    $appsFreeKiB = Get-DeviceFreeKiB -Path $installedNative
    $sharedRequiredKiB =
        ([long]$MinimumSharedFreeMB +
            [long]$MaximumRunProfileMB) * [long]1024
    $appsRequiredKiB = [long]$MinimumAppsFreeMB * [long]1024
    if ($sharedFreeKiB -lt $sharedRequiredKiB) {
        throw "Shared storage preflight failed stage=$Stage free_kib=$sharedFreeKiB required_kib=$sharedRequiredKiB"
    }
    if ($appsFreeKiB -lt $appsRequiredKiB) {
        throw "Apps storage preflight failed stage=$Stage free_kib=$appsFreeKiB required_kib=$appsRequiredKiB"
    }
    return [pscustomobject][ordered]@{
        stage = $Stage
        shared_free_kib = $sharedFreeKiB
        apps_free_kib = $appsFreeKiB
    }
}

function Get-RemoteDirectoryNames {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory
    )

    $marker = '__BB10_DIRECTORY_LIST_COMPLETE__'
    $lines = @(Invoke-Device `
        "set -e; test -d '$Directory'; LC_ALL=C ls -1a '$Directory'; echo '$marker'")
    if ($lines.Count -lt 1 -or $lines[-1].Trim() -cne $marker) {
        throw "Directory listing did not complete: $Directory"
    }
    $names = @()
    if ($lines.Count -gt 1) {
        foreach ($line in $lines[0..($lines.Count - 2)]) {
            $name = "$line"
            if ($name -ceq '.' -or $name -ceq '..') {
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
            throw "Case-colliding names cannot be copied safely: $($caseFolded[$folded]),$name"
        }
        $caseFolded[$folded] = $name
    }
    return $sorted
}

function Get-RemoteTopLevelTxtNames {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory
    )

    $names = @()
    foreach ($name in @(Get-RemoteDirectoryNames -Directory $Directory)) {
        if (-not $name.EndsWith('.txt', [StringComparison]::Ordinal)) {
            continue
        }
        if ($name -notmatch '^[A-Za-z0-9_.-]+\.txt$') {
            throw "Unsafe top-level knob name: $name"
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

function Get-RemoteOwnedDirectoryState {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory,

        [Parameter(Mandatory = $true)]
        [string]$OwnerName,

        [Parameter(Mandatory = $true)]
        [string[]]$AllowedNames
    )

    $probe = @(Invoke-Device `
        "if [ ! -e '$Directory' ] && [ ! -L '$Directory' ]; then echo ABSENT; elif [ -d '$Directory' ] && [ ! -L '$Directory' ]; then echo DIRECTORY; else echo FOREIGN_UNSAFE; fi")
    if ($probe.Count -ne 1) {
        throw "Owned-directory state probe was ambiguous: $Directory"
    }
    $state = $probe[0].Trim()
    if ($state -ceq 'ABSENT' -or
            $state -ceq 'FOREIGN_UNSAFE') {
        return $state
    }
    if ($state -cne 'DIRECTORY') {
        throw "Owned-directory state probe was malformed: $Directory state=$state"
    }

    $names = @(Get-RemoteDirectoryNames -Directory $Directory)
    $unexpectedNames = @($names | Where-Object {
            $_ -cnotin $AllowedNames
        })
    if ($unexpectedNames.Count -gt 0 -or
            $OwnerName -cnotin $names) {
        return 'FOREIGN_CONTENT'
    }
    foreach ($name in $names) {
        if ((Get-RemoteRegularFileState `
                -Path "$Directory/$name") -cne 'REGULAR') {
            return 'FOREIGN_UNSAFE'
        }
    }
    $owner = ((Invoke-Device `
        "cat '$Directory/$OwnerName'") -join '').Trim()
    if ($owner -cne $token) {
        return 'FOREIGN_OWNER'
    }
    return 'OWNED_SAFE'
}

function Get-PidinRows {
    $marker = '__BB10_PIDIN_COMPLETE__'
    $lines = @(Invoke-Device "set -e; pidin ar 2>/dev/null; echo '$marker'")
    if ($lines.Count -lt 1 -or $lines[-1].Trim() -cne $marker) {
        throw 'pidin process inventory did not complete'
    }

    $rows = @()
    if ($lines.Count -gt 1) {
        foreach ($line in $lines[0..($lines.Count - 2)]) {
            if ($line -match '^\s*(\d+)\s+(\S+)') {
                $rows += [pscustomobject][ordered]@{
                    Pid = [int]$Matches[1]
                    Image = $Matches[2]
                    Line = "$line"
                }
            }
        }
    }
    return $rows
}

function Get-DNameProcesses {
    $prefix = "/apps/$DName/native/"
    return @(Get-PidinRows | Where-Object {
            $_.Image -eq $DName -or
            $_.Image.StartsWith($prefix, [StringComparison]::Ordinal)
        })
}

function Assert-NoSiblingBrowser {
    $targetPrefix = "/apps/$DName/native/"
    $siblings = @(Get-PidinRows | Where-Object {
            $_.Image -match '^com\.example\.BB10Browser44' -or
            $_.Image -match '^/apps/com\.example\.BB10Browser44'
        } | Where-Object {
            $_.Image -ne $DName -and
            -not $_.Image.StartsWith(
                $targetPrefix,
                [StringComparison]::Ordinal)
        })
    if ($siblings.Count -gt 0) {
        throw "Another BB10Browser44 flavor is running; close it manually: $($siblings.Line -join ' | ')"
    }
}

function Assert-DNameStopped {
    $remaining = @(Get-DNameProcesses)
    if ($remaining.Count -gt 0) {
        throw "DName is not fully stopped: $($remaining.Line -join ' | ')"
    }
}

function Publish-DNameTerminationEvidence {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Evidence,

        [AllowNull()]
        [System.Collections.IDictionary]$RunContext = $null
    )

    if ($null -ne $RunContext) {
        $RunContext['TerminationEvidence'] = $Evidence
    }
}

function Stop-DNameProcesses {
    param(
        [switch]$RequireRunning,
        [switch]$RequireTermSent,

        [AllowNull()]
        [object[]]$ExpectedCoreProcesses = @(),

        [AllowNull()]
        [System.Collections.IDictionary]$RunContext = $null,

        [AllowNull()]
        [ref]$ProgressEvidence
    )

    $processes = @(Get-DNameProcesses)
    if ($processes.Count -eq 0) {
        if ($RequireRunning) {
            throw 'Expected the exact DName process set to be running before TERM'
        }
        $notRunningEvidence = [pscustomobject][ordered]@{
            process_set_was_running = $false
            requested_signal = ''
            term_target_pid = 0
            term_delivery = 'not-required'
            normal_term_sent = $false
            child_process_count_before = 0
            web_process_count_before = 0
            network_process_count_before = 0
            exact_dname_pids_before = @()
            child_pids_before = @()
            exact_dname_processes_before = @()
            child_processes_before = @()
            fixed_core_processes_expected =
                @($ExpectedCoreProcesses)
            fixed_core_identity_verified = $false
            exact_dname_exit_verified = $true
            child_exit_verified = $true
            remaining_pids_after = @()
            respawn_or_new_pid_observed = $false
            abrupt_cleanup_used = $false
            elapsed_ms = [long]0
        }
        Publish-DNameTerminationEvidence `
            -Evidence $notRunningEvidence `
            -RunContext $RunContext
        if ($null -ne $ProgressEvidence) {
            $ProgressEvidence.Value =
                $notRunningEvidence
        }
        return $notRunningEvidence
    }

    $entryProcesses = @($processes | Where-Object { $_.Image -eq $DName })
    if ($entryProcesses.Count -ne 1) {
        throw "Expected exactly one entry PID before TERM; found=$($entryProcesses.Count) processes=$($processes.Line -join ' | ')"
    }

    $entryPid = [int]$entryProcesses[0].Pid
    $beforePids = @($processes.Pid | ForEach-Object { [int]$_ } |
        Sort-Object)
    $childPids = @($processes | Where-Object {
            [int]$_.Pid -ne $entryPid
        } | ForEach-Object {
            [int]$_.Pid
        } | Sort-Object)
    $processRecords = @($processes | ForEach-Object {
            [pscustomobject][ordered]@{
                pid = [int]$_.Pid
                image = "$($_.Image)"
                role = Get-ProcessRole -Process $_
            }
        } | Sort-Object role, pid)
    if (@($ExpectedCoreProcesses).Count -gt 0) {
        $expectedCanonical = @($ExpectedCoreProcesses |
            Sort-Object role, pid | ForEach-Object {
                "$($_.role)|$($_.pid)|$($_.image)"
            }) -join "`n"
        $actualCanonical = @($processRecords |
            Sort-Object role, pid | ForEach-Object {
                "$($_.role)|$($_.pid)|$($_.image)"
            }) -join "`n"
        if (@($ExpectedCoreProcesses).Count -ne 3 -or
                $processRecords.Count -ne 3 -or
                $actualCanonical -cne $expectedCanonical) {
            throw "Refusing TERM after PID change or respawn expected=$expectedCanonical actual=$actualCanonical"
        }
        $expectedUi = @($ExpectedCoreProcesses | Where-Object {
                "$($_.role)" -ceq 'ui'
            })
        if ($expectedUi.Count -ne 1 -or
                [int]$expectedUi[0].pid -ne $entryPid) {
            throw "Refusing TERM because current UI PID differs from the fixed launch UI PID current=$entryPid expected=$($expectedUi.pid -join ',')"
        }
    }
    $childProcessRecords = @($processRecords | Where-Object {
            [int]$_.pid -ne $entryPid
        })
    $webProcessCount = @($childProcessRecords | Where-Object {
            $_.role -ceq 'web'
        }).Count
    $networkProcessCount = @($childProcessRecords | Where-Object {
            $_.role -ceq 'network'
        }).Count
    if (($RequireRunning -or $RequireTermSent) -and
            ($childProcessRecords.Count -lt 2 -or
                $webProcessCount -lt 1 -or
                $networkProcessCount -lt 1)) {
        throw "Training stop requires a complete UI/Web/Network process set before TERM: children=$($childProcessRecords.Count) web=$webProcessCount network=$networkProcessCount processes=$($processes.Line -join ' | ')"
    }
    if ($RequireTermSent) {
        if ($null -eq $RunContext) {
            throw 'UI TERM requires a run context with verified Network dump evidence'
        }
        if (-not [bool]$RunContext.NetworkDumpAttempted -or
                -not [bool]$RunContext.NetworkDumpSignalDelivered -or
                -not [bool]$RunContext.NetworkDumpVerified) {
            throw "UI TERM requires a verified fixed-Network pre-TERM profile dump run=$($RunContext.Id)"
        }
        $networkRecord = @($processRecords | Where-Object {
                "$($_.role)" -ceq 'network'
            })
        if ($networkRecord.Count -ne 1 -or
                [int]$networkRecord[0].pid -ne
                    [int]$RunContext.NetworkDumpTargetPid) {
            throw "UI TERM Network PID differs from the verified dump target run=$($RunContext.Id) expected=$($RunContext.NetworkDumpTargetPid) actual=$($networkRecord.pid -join ',')"
        }
    }
    if ($null -ne $RunContext -and
            [bool]$RunContext.TermAttempted) {
        throw "Refusing a duplicate TERM for run=$($RunContext.Id) first_target=$($RunContext.TermTargetPid) current_target=$entryPid"
    }

    $terminationProgressEvidence = [pscustomobject][ordered]@{
        evidence_state = 'pre-term-observed'
        process_set_was_running = $true
        requested_signal = 'TERM'
        term_attempted_once = $false
        term_target_pid = $entryPid
        term_delivery = 'not-attempted'
        term_command_output = @()
        term_error = ''
        post_term_process_probe_completed = $false
        normal_term_sent = $false
        child_process_count_before =
            $childProcessRecords.Count
        web_process_count_before = $webProcessCount
        network_process_count_before =
            $networkProcessCount
        exact_dname_pids_before = $beforePids
        child_pids_before = $childPids
        exact_dname_processes_before =
            $processRecords
        child_processes_before =
            $childProcessRecords
        fixed_core_processes_expected =
            @($ExpectedCoreProcesses)
        fixed_core_identity_verified =
            [bool](@($ExpectedCoreProcesses).Count -eq 3)
        exact_dname_exit_verified = $false
        child_exit_verified = $false
        remaining_pids_after = $beforePids
        remaining_processes_after =
            $processRecords
        respawn_or_new_pid_observed = $false
        respawn_or_new_processes = @()
        abrupt_cleanup_used = $false
        wait_samples = 0
        elapsed_ms = [long]0
        verified = $false
    }
    Publish-DNameTerminationEvidence `
        -Evidence $terminationProgressEvidence `
        -RunContext $RunContext
    if ($null -ne $ProgressEvidence) {
        $ProgressEvidence.Value =
            $terminationProgressEvidence
    }

    if ($null -ne $RunContext) {
        $RunContext.TermAttempted = $true
        $RunContext.TermTargetPid = $entryPid
    }
    $terminationProgressEvidence.evidence_state =
        'term-command-in-flight'
    $terminationProgressEvidence.term_attempted_once = $true
    try {
        $termOutput = @(Invoke-Device `
            "if kill -TERM $entryPid 2>/dev/null; then echo TERM_SENT:$entryPid; elif [ ! -d '/proc/$entryPid' ]; then echo TERM_RACED:$entryPid; else echo TERM_FAILED:$entryPid; exit 78; fi")
    }
    catch {
        $terminationProgressEvidence.evidence_state =
            'term-command-failed'
        $terminationProgressEvidence.term_delivery =
            'command-failed'
        $terminationProgressEvidence.term_error =
            "$($_.Exception.Message)"
        throw
    }
    $terminationProgressEvidence.term_command_output =
        @($termOutput)
    $termDelivery = if ($termOutput -contains "TERM_SENT:$entryPid") {
        'sent'
    }
    elseif ($termOutput -contains "TERM_RACED:$entryPid") {
        'raced-after-observation'
    }
    else {
        ''
    }
    $terminationProgressEvidence.evidence_state =
        'post-term-delivery-observed'
    $terminationProgressEvidence.term_delivery =
        $termDelivery
    $terminationProgressEvidence.normal_term_sent =
        [bool]($termDelivery -ceq 'sent')
    if ([string]::IsNullOrEmpty($termDelivery)) {
        $terminationProgressEvidence.term_error =
            'TERM command output did not confirm delivery'
        throw "TERM was not confirmed for exact entry PID=$entryPid"
    }
    if ($RequireTermSent -and $termDelivery -cne 'sent') {
        $terminationProgressEvidence.term_error =
            'Training run requires confirmed TERM delivery'
        throw "Training run requires confirmed TERM delivery, not a race: entry_pid=$entryPid"
    }

    $watch = [Diagnostics.Stopwatch]::StartNew()
    $waitSamples = 0
    do {
        Start-Sleep -Milliseconds 250
        $waitSamples++
        $remaining = @(Get-DNameProcesses)
        $remainingRecords = @($remaining | ForEach-Object {
                [pscustomobject][ordered]@{
                    pid = [int]$_.Pid
                    image = "$($_.Image)"
                    role = Get-ProcessRole -Process $_
                }
            } | Sort-Object role, pid)
        $terminationProgressEvidence.evidence_state =
            'waiting-for-graceful-exit'
        $terminationProgressEvidence.post_term_process_probe_completed =
            $true
        $terminationProgressEvidence.wait_samples =
            $waitSamples
        $terminationProgressEvidence.elapsed_ms =
            [long]$watch.ElapsedMilliseconds
        $terminationProgressEvidence.remaining_pids_after =
            @($remainingRecords | ForEach-Object {
                    [int]$_.pid
                } | Sort-Object)
        $terminationProgressEvidence.remaining_processes_after =
            $remainingRecords
        $terminationProgressEvidence.child_exit_verified =
            [bool](@($remainingRecords | Where-Object {
                        [int]$_.pid -ne $entryPid
                    }).Count -eq 0)
        if (@($ExpectedCoreProcesses).Count -gt 0) {
            $expectedPids = @($ExpectedCoreProcesses |
                ForEach-Object { [int]$_.pid })
            $unexpected = @($remaining | Where-Object {
                    [int]$_.Pid -notin $expectedPids
                })
            if ($unexpected.Count -gt 0) {
                $terminationProgressEvidence.evidence_state =
                    'respawn-or-new-pid-observed'
                $terminationProgressEvidence.respawn_or_new_pid_observed =
                    $true
                $terminationProgressEvidence.respawn_or_new_processes =
                    @($remainingRecords | Where-Object {
                            [int]$_.pid -notin
                                $expectedPids
                        })
                $terminationProgressEvidence.term_error =
                    'New or respawned DName PID appeared after TERM'
                throw "New or respawned DName PID appeared after TERM; no further signal is permitted: $($unexpected.Line -join ' | ')"
            }
        }
    } while ($remaining.Count -gt 0 -and
        $watch.Elapsed.TotalSeconds -lt $StopTimeoutSeconds)
    $watch.Stop()
    if ($remaining.Count -gt 0) {
        $terminationProgressEvidence.evidence_state =
            'graceful-exit-timeout'
        $terminationProgressEvidence.elapsed_ms =
            [long]$watch.ElapsedMilliseconds
        $terminationProgressEvidence.term_error =
            "Graceful exact-DName stop timed out after $StopTimeoutSeconds seconds"
        throw "Graceful exact-DName stop timed out after $StopTimeoutSeconds seconds; abrupt cleanup is forbidden: $($remaining.Line -join ' | ')"
    }
    $terminationEvidence = [pscustomobject][ordered]@{
        process_set_was_running = $true
        requested_signal = 'TERM'
        term_target_pid = $entryPid
        term_delivery = $termDelivery
        normal_term_sent = [bool]($termDelivery -ceq 'sent')
        child_process_count_before = $childProcessRecords.Count
        web_process_count_before = $webProcessCount
        network_process_count_before = $networkProcessCount
        exact_dname_pids_before = $beforePids
        child_pids_before = $childPids
        exact_dname_processes_before = $processRecords
        child_processes_before = $childProcessRecords
        fixed_core_processes_expected =
            @($ExpectedCoreProcesses)
        fixed_core_identity_verified =
            [bool](@($ExpectedCoreProcesses).Count -eq 3)
        exact_dname_exit_verified = $true
        child_exit_verified = $true
        remaining_pids_after = @()
        respawn_or_new_pid_observed = $false
        abrupt_cleanup_used = $false
        wait_samples = $waitSamples
        elapsed_ms = [long]$watch.ElapsedMilliseconds
    }
    Publish-DNameTerminationEvidence `
        -Evidence $terminationEvidence `
        -RunContext $RunContext
    if ($null -ne $ProgressEvidence) {
        $ProgressEvidence.Value =
            $terminationEvidence
    }
    return $terminationEvidence
}

function Acquire-DeviceLock {
    $command = "set -e; if ! mkdir '$remoteLock' 2>/dev/null; then echo PGO_LOCK_BUSY; cat '$remoteLock/owner' 2>/dev/null; exit 73; fi; test ! -L '$remoteLock'; echo '$token' > '$remoteLock/owner'; test -f '$remoteLock/owner'; test ! -L '$remoteLock/owner'; if ! mkdir '$interactionAbLock' 2>/dev/null; then rm -f '$remoteLock/owner'; rm -r '$remoteLock'; echo INTERACTION_AB_LOCK_BUSY; exit 73; fi; test ! -L '$interactionAbLock'; echo '$token' > '$interactionAbLock/owner'; test -f '$interactionAbLock/owner'; test ! -L '$interactionAbLock/owner'; sync; echo LOCK_ACQUIRED"
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'LOCK_ACQUIRED') {
        throw "Device lock was not acquired: $($output -join ' | ')"
    }
}

function Release-DeviceLock {
    $command = "set -e; for d in '$interactionAbLock' '$remoteLock'; do test -d `"`$d`"; test ! -L `"`$d`"; entries=`$(LC_ALL=C ls -1a `"`$d`" | grep -Ev '^[.][.]?$'); test `"`$entries`" = 'owner'; test -f `"`$d/owner`"; test ! -L `"`$d/owner`"; owner=`$(cat `"`$d/owner`"); if [ `"`$owner`" != '$token' ]; then echo LOCK_OWNER_MISMATCH:`$d:`$owner; exit 74; fi; done; rm -f '$interactionAbLock/owner'; rm -r '$interactionAbLock'; rm -f '$remoteLock/owner'; rm -r '$remoteLock'; sync; test ! -e '$interactionAbLock'; test ! -L '$interactionAbLock'; test ! -e '$remoteLock'; test ! -L '$remoteLock'; echo LOCK_RELEASED"
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'LOCK_RELEASED') {
        throw "Device lock release was not verified: $($output -join ' | ')"
    }
}

function Get-DeviceLockOwnershipState {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory
    )

    $command = "if [ ! -e '$Directory' ] && [ ! -L '$Directory' ]; then echo ABSENT; elif [ -L '$Directory' ] || [ ! -d '$Directory' ]; then echo FOREIGN_UNSAFE; else entries=`$(LC_ALL=C ls -1a '$Directory' | grep -Ev '^[.][.]?$'); if [ `"`$entries`" = 'owner' ] && [ -f '$Directory/owner' ] && [ ! -L '$Directory/owner' ]; then owner=`$(cat '$Directory/owner'); if [ `"`$owner`" = '$token' ]; then echo OWNED_EXACT; else echo FOREIGN_OWNER; fi; else echo FOREIGN_CONTENT; fi; fi"
    $output = @(Invoke-Device $command)
    if ($output.Count -ne 1 -or
            $output[0].Trim() -notin @(
                'ABSENT',
                'OWNED_EXACT',
                'FOREIGN_OWNER',
                'FOREIGN_CONTENT',
                'FOREIGN_UNSAFE'
            )) {
        throw "Could not classify device lock state: $Directory"
    }
    return $output[0].Trim()
}

function Remove-OwnedDeviceLockFragment {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory
    )

    $command = "set -e; test -d '$Directory'; test ! -L '$Directory'; entries=`$(LC_ALL=C ls -1a '$Directory' | grep -Ev '^[.][.]?$'); test `"`$entries`" = 'owner'; test -f '$Directory/owner'; test ! -L '$Directory/owner'; owner=`$(cat '$Directory/owner'); test `"`$owner`" = '$token'; rm -f '$Directory/owner'; rm -r '$Directory'; sync; test ! -e '$Directory'; test ! -L '$Directory'; echo LOCK_FRAGMENT_RELEASED"
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'LOCK_FRAGMENT_RELEASED') {
        throw "Owned device lock fragment release was not verified: $Directory"
    }
}

function Reconcile-UnconfirmedDeviceLockAcquisition {
    foreach ($directory in @($interactionAbLock, $remoteLock)) {
        $state = Get-DeviceLockOwnershipState -Directory $directory
        if ($state -ceq 'OWNED_EXACT') {
            Remove-OwnedDeviceLockFragment -Directory $directory
        }
    }
    $remainingStates =
        New-Object 'System.Collections.Generic.List[string]'
    foreach ($directory in @($interactionAbLock, $remoteLock)) {
        $state = Get-DeviceLockOwnershipState -Directory $directory
        if ($state -cne 'ABSENT') {
            $remainingStates.Add("$directory=$state")
        }
    }
    if ($remainingStates.Count -gt 0) {
        throw "Device lock acquisition remains unresolved; no foreign or incomplete lock was removed: $($remainingStates -join ',')"
    }
    $script:lockAcquisitionReconciled = $true
}

function Get-CoreProcessSetSnapshot {
    $processes = @(Get-DNameProcesses)
    $records = @($processes | ForEach-Object {
            [pscustomobject][ordered]@{
                pid = [int]$_.Pid
                image = "$($_.Image)"
                role = Get-ProcessRole -Process $_
            }
        })
    $ui = @($records | Where-Object { $_.role -ceq 'ui' })
    $web = @($records | Where-Object { $_.role -ceq 'web' })
    $network = @($records | Where-Object {
            $_.role -ceq 'network'
        })
    $other = @($records | Where-Object {
            $_.role -ceq 'other'
        })
    if ($ui.Count -ne 1 -or $web.Count -ne 1 -or
            $network.Count -ne 1 -or $other.Count -ne 0 -or
            $records.Count -ne 3) {
        throw "Immediate core process snapshot is not exact UI1/Network1/Web1: $($records | ConvertTo-Json -Compress)"
    }
    return @($records | Sort-Object role, pid)
}

function Wait-CoreProcessSet {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $processes = @(Get-DNameProcesses)
        $records = @($processes | ForEach-Object {
                [pscustomobject][ordered]@{
                    pid = [int]$_.Pid
                    image = "$($_.Image)"
                    role = Get-ProcessRole -Process $_
                }
            })
        $ui = @($records | Where-Object { $_.role -ceq 'ui' })
        $web = @($records | Where-Object { $_.role -ceq 'web' })
        $network = @($records | Where-Object {
                $_.role -ceq 'network'
            })
        $other = @($records | Where-Object {
                $_.role -ceq 'other'
            })
        if ($ui.Count -eq 1 -and $web.Count -eq 1 -and
                $network.Count -eq 1 -and $other.Count -eq 0 -and
                $records.Count -eq 3) {
            $watch.Stop()
            return @($records | Sort-Object role, pid)
        }
        if ($ui.Count -gt 1 -or $web.Count -gt 1 -or
                $network.Count -gt 1 -or $other.Count -gt 0) {
            throw "Core process set is duplicated or contains an unexpected DName process: $($records | ConvertTo-Json -Compress)"
        }
        Start-Sleep -Milliseconds 500
    } while ($watch.Elapsed.TotalSeconds -lt $LaunchTimeoutSeconds)
    $watch.Stop()
    throw "Exact UI1/Network1/Web1 process set did not become ready within $LaunchTimeoutSeconds seconds"
}

function Get-ProcessRole {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Process
    )

    if ($Process.Image -eq $DName) {
        return 'ui'
    }
    if ($Process.Image.EndsWith(
            '/WPEWebProcess.bin',
            [StringComparison]::Ordinal)) {
        return 'web'
    }
    if ($Process.Image.EndsWith(
            '/WPENetworkProcess.bin',
            [StringComparison]::Ordinal)) {
        return 'network'
    }
    return 'other'
}

function Capture-ProcessMaps {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[a-z0-9][a-z0-9-]*$')]
        [string]$Checkpoint,

        [switch]$AllowDisplayOff
    )

    if (-not $AllowDisplayOff) {
        [void](Assert-DisplayAwake)
    }
    $initialCapture = [string]::IsNullOrEmpty(
        "$($RunContext.FixedCoreProcessCanonical)")
    $retryInitialLaunch = [bool](
        $initialCapture -and $Checkpoint -ceq 'launch-ready')
    $captureWatch = [Diagnostics.Stopwatch]::StartNew()
    $captureAttempt = 0
    $lastRetryReason = ''
    $acceptedProcesses = @()
    $acceptedMapCaptures = @()

    do {
        $captureAttempt++
        if ($captureAttempt -eq 1) {
            $processes = @(Wait-CoreProcessSet)
        }
        else {
            try {
                $processes = @(Get-CoreProcessSetSnapshot)
            }
            catch {
                $snapshotError = "$($_.Exception.Message)"
                if (-not $retryInitialLaunch -or
                        -not $snapshotError.StartsWith(
                            'Immediate core process snapshot is not exact UI1/Network1/Web1:',
                            [StringComparison]::Ordinal)) {
                    throw
                }
                $lastRetryReason = $snapshotError
                if ($captureWatch.Elapsed.TotalSeconds -ge
                        $LaunchTimeoutSeconds) {
                    $captureWatch.Stop()
                    throw "Stable launch-ready process/map set did not appear within $LaunchTimeoutSeconds seconds run=$($RunContext.Id) attempts=$captureAttempt last_reason=$lastRetryReason"
                }
                Start-Sleep -Milliseconds 500
                continue
            }
        }

        $canonicalProcessSet = @(
            $processes | Sort-Object role, pid |
                ForEach-Object {
                    "$($_.role)|$($_.pid)|$($_.image)"
                }
        ) -join "`n"
        if (-not $initialCapture -and
                "$($RunContext.FixedCoreProcessCanonical)" -cne
                    $canonicalProcessSet) {
            throw "Core PID identity changed or respawned run=$($RunContext.Id) checkpoint=$Checkpoint expected=$($RunContext.FixedCoreProcessCanonical) actual=$canonicalProcessSet"
        }

        $attemptMapCaptures =
            New-Object 'System.Collections.Generic.List[object]'
        $retryReason = ''
        foreach ($process in $processes) {
            $processId = [int]$process.pid
            $completeMarker = "__BB10_MAP_COMPLETE_$processId"
            $missingBeforeMarker =
                "__BB10_MAP_PID_MISSING_BEFORE_$processId"
            $missingAfterMarker =
                "__BB10_MAP_PID_MISSING_AFTER_$processId"
            $lines = @(Invoke-Device `
                "if [ ! -d '/proc/$processId' ]; then echo '$missingBeforeMarker'; exit 0; fi; pidin -p $processId map 2>/dev/null; map_rc=`$?; if [ ! -d '/proc/$processId' ]; then echo '$missingAfterMarker'; exit 0; fi; if [ `"`$map_rc`" -ne 0 ]; then exit `"`$map_rc`"; fi; echo '$completeMarker'")
            if ($lines -contains $missingBeforeMarker -or
                    $lines -contains $missingAfterMarker) {
                $retryReason =
                    "pid disappeared during map capture pid=$processId"
                break
            }
            if ($lines.Count -lt 2 -or
                    $lines[-1].Trim() -cne $completeMarker) {
                throw "Process map did not complete checkpoint=$Checkpoint pid=$processId"
            }
            $mapLines = @($lines[0..($lines.Count - 2)])
            # QNX pidin clips the left edge of long map names to its fixed
            # 20-character name column, so libWPEWebKit-2.0.so.1 is reported
            # as WPEWebKit-2.0.so.1. Require the exact map-row shape and
            # accept either the unclipped or observed QNX spelling.
            $mappedEngine = ($mapLines -join "`n") -match
                '(?m)^\s+(?:lib)?WPEWebKit-2[.]0[.]so[.]1\s+@[0-9a-fA-F]+\s+'
            $attemptMapCaptures.Add(
                [pscustomobject][ordered]@{
                    pid = $processId
                    image = "$($process.image)"
                    role = "$($process.role)"
                    engine_mapped = [bool]$mappedEngine
                    map_lines = [string[]]$mapLines
                })
        }

        if ([string]::IsNullOrEmpty($retryReason)) {
            try {
                $postMapProcesses = @(Get-CoreProcessSetSnapshot)
            }
            catch {
                $snapshotError = "$($_.Exception.Message)"
                if (-not $retryInitialLaunch -or
                        -not $snapshotError.StartsWith(
                            'Immediate core process snapshot is not exact UI1/Network1/Web1:',
                            [StringComparison]::Ordinal)) {
                    throw
                }
                $retryReason =
                    "process set changed after map capture: $snapshotError"
            }
        }
        if ([string]::IsNullOrEmpty($retryReason)) {
            $postMapCanonical = @(
                $postMapProcesses | Sort-Object role, pid |
                    ForEach-Object {
                        "$($_.role)|$($_.pid)|$($_.image)"
                    }
            ) -join "`n"
            if ($postMapCanonical -cne $canonicalProcessSet) {
                $retryReason =
                    "process set changed during map capture before=$canonicalProcessSet after=$postMapCanonical"
            }
        }
        if ([string]::IsNullOrEmpty($retryReason) -and
                $attemptMapCaptures.Count -ne 3) {
            throw "Core process map capture count mismatch checkpoint=$Checkpoint expected=3 actual=$($attemptMapCaptures.Count)"
        }
        if ([string]::IsNullOrEmpty($retryReason) -and
                $retryInitialLaunch) {
            $unmappedAttempt = @($attemptMapCaptures |
                Where-Object { -not $_.engine_mapped })
            if ($unmappedAttempt.Count -gt 0) {
                $retryReason =
                    "instrumented engine map not ready pids=$($unmappedAttempt.pid -join ',')"
            }
        }

        if ([string]::IsNullOrEmpty($retryReason)) {
            $acceptedProcesses = @($processes)
            $acceptedMapCaptures =
                $attemptMapCaptures.ToArray()
            break
        }
        if (-not $retryInitialLaunch) {
            throw "Core PID identity changed during map capture run=$($RunContext.Id) checkpoint=$Checkpoint reason=$retryReason"
        }
        $lastRetryReason = $retryReason
        if ($captureWatch.Elapsed.TotalSeconds -ge
                $LaunchTimeoutSeconds) {
            $checkpointDirectory = Join-Path `
                $RunContext.LocalDirectory "maps\$Checkpoint"
            New-Item -ItemType Directory -Force `
                $checkpointDirectory | Out-Null
            foreach ($mapCapture in $attemptMapCaptures) {
                $mapPath = Join-Path $checkpointDirectory `
                    "pid-$([int]$mapCapture.pid)-map.txt"
                [IO.File]::WriteAllLines(
                    $mapPath,
                    [string[]]$mapCapture.map_lines,
                    $utf8NoBom)
            }
            $captureWatch.Stop()
            throw "Stable launch-ready process/map set did not appear within $LaunchTimeoutSeconds seconds run=$($RunContext.Id) attempts=$captureAttempt last_reason=$lastRetryReason preserved_maps=$($attemptMapCaptures.Count)"
        }
        Start-Sleep -Milliseconds 500
    } while ($true)
    $captureWatch.Stop()

    if ($initialCapture) {
        $RunContext.FixedCoreProcessCanonical =
            $canonicalProcessSet
        $RunContext.FixedCoreProcesses =
            @($acceptedProcesses)
    }
    $checkpointDirectory =
        Join-Path $RunContext.LocalDirectory "maps\$Checkpoint"
    New-Item -ItemType Directory -Force $checkpointDirectory | Out-Null

    foreach ($mapCapture in $acceptedMapCaptures) {
        $processId = [int]$mapCapture.pid
        [void]$RunContext.ObservedPids.Add($processId)
        $mapPath = Join-Path $checkpointDirectory `
            "pid-$processId-map.txt"
        [IO.File]::WriteAllLines(
            $mapPath,
            [string[]]$mapCapture.map_lines,
            $utf8NoBom)
        $mapHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $mapPath).Hash.ToLowerInvariant()
        if ([bool]$mapCapture.engine_mapped) {
            [void]$RunContext.MappedPids.Add($processId)
        }
        $RunContext.MapRecords.Add([pscustomobject][ordered]@{
                checkpoint = $Checkpoint
                pid = $processId
                image = "$($mapCapture.image)"
                role = "$($mapCapture.role)"
                engine_mapped =
                    [bool]$mapCapture.engine_mapped
                map_relative_path =
                    "runs/$($RunContext.Id)/maps/$Checkpoint/pid-$processId-map.txt"
                map_sha256 = $mapHash
            })
    }

    $coreRecords = @($RunContext.MapRecords | Where-Object {
            $_.checkpoint -eq $Checkpoint -and
            $_.role -in @('ui', 'web', 'network')
        })
    $unmappedCore = @($coreRecords | Where-Object {
            -not $_.engine_mapped
        })
    if ($coreRecords.Count -ne 3 -or
            @($coreRecords | Group-Object role | Where-Object {
                    $_.Count -ne 1
                }).Count -gt 0 -or
            $unmappedCore.Count -gt 0) {
        throw "Instrumented engine is not mapped in every core process checkpoint=$Checkpoint records=$($unmappedCore | ConvertTo-Json -Compress)"
    }
}

function Set-ConfigValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)][string]$Value
    )

    if ($Name -notmatch '^[A-Za-z0-9_.-]+$') {
        throw "Invalid settings key: $Name"
    }
    if ([string]::IsNullOrWhiteSpace($Value) -or
            $Value -match '[\r\n]') {
        throw "Invalid settings value for key=$Name"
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
    if (-not $found) {
        $lines += "$Name=$Value"
    }
    [IO.File]::WriteAllLines(
        $Path,
        [string[]]$lines,
        $utf8NoBom)
}

function New-RunSettings {
    param(
        [Parameter(Mandatory = $true)][string]$Destination,
        [Parameter(Mandatory = $true)][string]$StartUrl
    )

    $frozenHash = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $frozenWinnerSettings).Hash.ToLowerInvariant()
    if ($frozenHash -ne $expected.winner_settings) {
        throw "Frozen winner settings changed before run generation actual=$frozenHash expected=$($expected.winner_settings)"
    }
    Copy-Item -LiteralPath $frozenWinnerSettings -Destination $Destination
    $values = [ordered]@{
        'start-url' = $StartUrl
        'test-auto-start-url' = 'on'
        'dns-prefetch' = 'off'
        'keep-awake' = 'on'
        'auto-recover' = 'off'
        'app-diagnostics' = 'off'
        'dom-probe' = 'off'
        'capability-probe' = 'off'
        'performance-probe' = 'off'
        'diagnostic-trace' = 'off'
        'network-trace' = 'off'
        'webkit-ipc-trace' = 'off'
        'interaction-metrics' = 'off'
        'memory-pressure-trace' = 'off'
        'jsc-compile-report' = 'off'
        'sampling-profiler' = 'off'
        'jsc-jit' = if ($JitPolicy -ceq 'hot-baseline') {
            'baseline'
        }
        else {
            'off'
        }
        'jsc-concurrent-jit' = 'off'
        'jsc-regexp-jit' = 'off'
        'jsc-jit-scale' = '100'
        'jsc-ram' = '768'
        'jsc-baseline-threshold' = if (
            $JitPolicy -ceq 'hot-baseline'
        ) {
            "$HotBaselineThreshold"
        }
        else {
            'default'
        }
        'jsc-dfg-threshold' = 'default'
        'webassembly' = 'off'
        'startup-smoke' = 'off'
        'startup-timing' = 'off'
        'ram-http-cache' = 'on'
        'ram-http-cache-limit-mb' = '192'
        'ram-http-cache-persist' = 'off'
        'memory-resource-cache-mb' = '128'
        'page-cache' = 'on'
        'chrome-view-smoke' = 'off'
        'content-filter' = 'on'
        'webfont-block' = 'on'
        'nettle-benchmark' = 'off'
        'gl-repro' = 'off'
        'child-log-dir' = '/dev/shmem'
    }
    foreach ($entry in $values.GetEnumerator()) {
        Set-ConfigValue -Path $Destination `
            -Name $entry.Key -Value "$($entry.Value)"
    }
}

function Apply-RunSettings {
    param(
        [Parameter(Mandatory = $true)][string]$LocalPath,
        [Parameter(Mandatory = $true)][string]$RunId
    )

    $localHash = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $LocalPath).Hash.ToLowerInvariant()
    $priorState = Get-RemoteRegularFileState -Path $remoteSharedSettings
    $priorWasPresent = $priorState -ceq 'REGULAR'
    $priorHash = $null
    $priorCksum = $null
    if ($priorWasPresent) {
        $priorCksumBefore =
            Get-DeviceCksum -RemotePath $remoteSharedSettings
        $priorHash =
            Get-DeviceSha256 -RemotePath $remoteSharedSettings
        $priorCksumAfter =
            Get-DeviceCksum -RemotePath $remoteSharedSettings
        if ($priorCksumBefore.crc -ne $priorCksumAfter.crc -or
                $priorCksumBefore.bytes -ne $priorCksumAfter.bytes) {
            throw "Live settings changed while hashing before apply run=$RunId"
        }
        $expectedPriorHash = if (
            $null -ne $script:lastAppliedSettingsHash
        ) {
            $script:lastAppliedSettingsHash
        }
        elseif ($script:settingsWasPresent) {
            $script:snapshotHashes['settings.conf']
        }
        else {
            $null
        }
        if ($null -eq $expectedPriorHash -or
                $priorHash -ne $expectedPriorHash) {
            throw "Live settings changed before apply run=$RunId actual=$priorHash expected=$expectedPriorHash"
        }
        $priorCksum = $priorCksumAfter
    }
    elseif ($null -ne $script:lastAppliedSettingsHash -or
            $script:settingsWasPresent) {
        throw "Expected live settings are absent before apply run=$RunId"
    }

    $remoteNew = "$remoteSharedDir/.pgo-$token-$RunId-settings-new"
    [void]$script:remoteTemporaryFiles.Add($remoteNew)
    $script:settingsMutationInFlight = $true
    $script:intendedSettingsHash = $localHash
    $script:priorSettingsWasPresent = $priorWasPresent
    $script:priorSettingsHash = $priorHash
    try {
        Copy-ToDevice -Local $LocalPath -Remote $remoteNew
        $uploadedHash = Get-DeviceSha256 -RemotePath $remoteNew
        if ($uploadedHash -ne $localHash) {
            throw "Uploaded settings SHA mismatch run=$RunId local=$localHash device=$uploadedHash"
        }
        $priorGuard = if ($priorWasPresent) {
            "test -f '$remoteSharedSettings'; test ! -L '$remoteSharedSettings'; set -- `$(cksum '$remoteSharedSettings'); test `"`$#`" -eq 3; test `"`$1`" = '$($priorCksum.crc)'; test `"`$2`" = '$($priorCksum.bytes)'; test `"`$3`" = '$remoteSharedSettings'"
        }
        else {
            "test ! -e '$remoteSharedSettings'; test ! -L '$remoteSharedSettings'"
        }
        $output = @(Invoke-Device `
            "set -e; test -f '$remoteNew'; test ! -L '$remoteNew'; $priorGuard; chmod 644 '$remoteNew'; mv '$remoteNew' '$remoteSharedSettings'; sync; echo SETTINGS_APPLIED")
        if ($output -notcontains 'SETTINGS_APPLIED') {
            throw "Run settings were not applied run=$RunId"
        }
        Resolve-RunSettingsMutation
    }
    catch {
        $applyFailure = $_.Exception.Message
        try {
            Resolve-RunSettingsMutation
        }
        catch {
            throw "$applyFailure; live settings mutation reconciliation failed: $($_.Exception.Message)"
        }
        throw $applyFailure
    }
    return $localHash
}

function Resolve-RunSettingsMutation {
    if (-not $script:settingsMutationInFlight) {
        return
    }

    $liveState = Get-RemoteRegularFileState -Path $remoteSharedSettings
    if ($liveState -ceq 'REGULAR') {
        $liveHash = Get-DeviceSha256 -RemotePath $remoteSharedSettings
        if ($liveHash -eq $script:intendedSettingsHash) {
            $script:lastAppliedSettingsHash =
                $script:intendedSettingsHash
        }
        elseif ($script:priorSettingsWasPresent -and
                $liveHash -eq $script:priorSettingsHash) {
            $script:lastAppliedSettingsHash =
                $script:priorSettingsHash
        }
        else {
            throw "Live settings are neither pre-apply nor intended content actual=$liveHash prior=$($script:priorSettingsHash) intended=$($script:intendedSettingsHash)"
        }
    }
    elseif (-not $script:priorSettingsWasPresent) {
        $script:lastAppliedSettingsHash = $null
    }
    else {
        throw 'Live settings are absent after an ambiguous settings mutation'
    }

    foreach ($temporaryPath in $script:remoteTemporaryFiles.ToArray()) {
        if ($temporaryPath -notmatch
                '^/accounts/1000/shared/misc/BB10Browser44/\.pgo-[A-Za-z0-9_.-]+-settings-new$') {
            continue
        }
        if ((Get-RemoteRegularFileState -Path $temporaryPath) -ceq
                'ABSENT') {
            [void]$script:remoteTemporaryFiles.Remove(
                $temporaryPath)
        }
    }
    $script:settingsMutationInFlight = $false
}

function New-SettingsSnapshot {
    $settingsState =
        Get-RemoteRegularFileState -Path $remoteSharedSettings
    $script:settingsWasPresent = $settingsState -ceq 'REGULAR'
    $script:snapshotKnobNames =
        @(Get-RemoteTopLevelTxtNames -Directory $remoteSharedDir)
    $script:snapshotHashes = @{}
    if ($script:settingsWasPresent) {
        $script:snapshotHashes['settings.conf'] =
            Get-DeviceSha256 -RemotePath $remoteSharedSettings
    }
    foreach ($name in $script:snapshotKnobNames) {
        $script:snapshotHashes[$name] =
            Get-DeviceSha256 -RemotePath "$remoteSharedDir/$name"
    }

    $commands = New-Object 'System.Collections.Generic.List[string]'
    $commands.Add('set -e')
    $commands.Add('umask 077')
    $commands.Add(
        "if [ -e '$remoteBackup' ] || [ -L '$remoteBackup' ]; then echo BACKUP_EXISTS; exit 79; fi")
    $commands.Add("mkdir '$remoteBackup'")
    $commands.Add("test ! -L '$remoteBackup'")
    $commands.Add(
        "echo '$token' > '$remoteBackup/owner'")
    if ($script:settingsWasPresent) {
        $commands.Add(
            "cp -p '$remoteSharedSettings' '$remoteBackup/settings.conf'")
        $commands.Add(
            "echo '1' > '$remoteBackup/settings.present'")
    }
    else {
        $commands.Add(
            "echo '0' > '$remoteBackup/settings.present'")
    }
    foreach ($name in $script:snapshotKnobNames) {
        $commands.Add(
            "cp -p '$remoteSharedDir/$name' '$remoteBackup/$name'")
    }
    $commands.Add('sync')
    $commands.Add('echo SETTINGS_SNAPSHOT_CREATED')
    $output = @(Invoke-Device ($commands -join '; '))
    if ($output -notcontains 'SETTINGS_SNAPSHOT_CREATED') {
        throw 'Settings snapshot creation was not confirmed'
    }
    $script:snapshotCreated = $true

    Assert-RemoteRegularFile -Path "$remoteBackup/owner"
    $backupOwner = ((Invoke-Device `
        "cat '$remoteBackup/owner'") -join '').Trim()
    if ($backupOwner -cne $token) {
        throw "Settings snapshot owner mismatch expected=$token actual=$backupOwner"
    }
    Assert-RemoteRegularFile -Path "$remoteBackup/settings.present"
    $backupPresence = ((Invoke-Device `
        "cat '$remoteBackup/settings.present'") -join '').Trim()
    if ($backupPresence -notin @('0', '1') -or
            ($backupPresence -eq '1') -ne $script:settingsWasPresent) {
        throw 'Settings snapshot presence marker mismatch'
    }
    $backupNames =
        @(Get-RemoteTopLevelTxtNames -Directory $remoteBackup)
    if (($backupNames -join "`n") -cne
            ($script:snapshotKnobNames -join "`n")) {
        throw 'Settings snapshot top-level knob set mismatch'
    }

    New-Item -ItemType Directory -Force $snapshotLocal | Out-Null
    [IO.File]::WriteAllText(
        (Join-Path $snapshotLocal 'settings.present'),
        $(if ($script:settingsWasPresent) { "1`n" } else { "0`n" }),
        $utf8NoBom)
    if ($script:settingsWasPresent) {
        $localSettings = Join-Path $snapshotLocal 'settings.conf'
        Copy-FromDevice -Remote "$remoteBackup/settings.conf" `
            -Local $localSettings
        $localHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $localSettings).Hash.ToLowerInvariant()
        if ($localHash -ne $script:snapshotHashes['settings.conf']) {
            throw 'Local settings snapshot hash mismatch'
        }
    }
    foreach ($name in $script:snapshotKnobNames) {
        $localKnob = Join-Path $snapshotLocal $name
        Copy-FromDevice -Remote "$remoteBackup/$name" -Local $localKnob
        $localHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $localKnob).Hash.ToLowerInvariant()
        if ($localHash -ne $script:snapshotHashes[$name]) {
            throw "Local knob snapshot hash mismatch name=$name"
        }
    }
}

function Assert-SettingsSnapshotUnchanged {
    Assert-RemoteRegularFile -Path "$remoteBackup/owner"
    $backupOwner = ((Invoke-Device `
        "cat '$remoteBackup/owner'") -join '').Trim()
    if ($backupOwner -cne $token) {
        throw "Rollback snapshot owner changed expected=$token actual=$backupOwner"
    }
    Assert-RemoteRegularFile -Path "$remoteBackup/settings.present"
    $backupPresence = ((Invoke-Device `
        "cat '$remoteBackup/settings.present'") -join '').Trim()
    if ($backupPresence -notin @('0', '1') -or
            ($backupPresence -eq '1') -ne $script:settingsWasPresent) {
        throw 'Rollback snapshot presence marker changed'
    }
    $backupNames =
        @(Get-RemoteTopLevelTxtNames -Directory $remoteBackup)
    if (($backupNames -join "`n") -cne
            ($script:snapshotKnobNames -join "`n")) {
        throw 'Rollback snapshot knob set changed'
    }
    if ($script:settingsWasPresent) {
        $backupHash =
            Get-DeviceSha256 -RemotePath "$remoteBackup/settings.conf"
        if ($backupHash -ne $script:snapshotHashes['settings.conf']) {
            throw 'Rollback snapshot settings hash changed'
        }
    }
    foreach ($name in $script:snapshotKnobNames) {
        $backupHash =
            Get-DeviceSha256 -RemotePath "$remoteBackup/$name"
        if ($backupHash -ne $script:snapshotHashes[$name]) {
            throw "Rollback snapshot knob hash changed name=$name"
        }
    }
}

function Restore-SettingsSnapshot {
    Assert-DNameStopped
    Assert-SettingsSnapshotUnchanged

    $currentNames =
        @(Get-RemoteTopLevelTxtNames -Directory $remoteSharedDir)
    if (($currentNames -join "`n") -cne
            ($script:snapshotKnobNames -join "`n")) {
        throw "Live knob set changed during collection; refusing to remove unknown files expected=$($script:snapshotKnobNames -join ',') actual=$($currentNames -join ',')"
    }
    $currentSettingsState =
        Get-RemoteRegularFileState -Path $remoteSharedSettings
    $expectedLiveSettingsHash = $null
    if ($null -ne $script:lastAppliedSettingsHash) {
        if ($currentSettingsState -cne 'REGULAR') {
            throw 'Collector-applied live settings disappeared before restore'
        }
        $expectedLiveSettingsHash = $script:lastAppliedSettingsHash
    }
    elseif ($script:settingsWasPresent) {
        if ($currentSettingsState -cne 'REGULAR') {
            throw 'Original live settings disappeared before restore'
        }
        $expectedLiveSettingsHash =
            $script:snapshotHashes['settings.conf']
    }
    elseif ($currentSettingsState -cne 'ABSENT') {
        throw 'A concurrent settings file appeared before restore'
    }
    if ($null -ne $expectedLiveSettingsHash) {
        $currentSettingsHash =
            Get-DeviceSha256 -RemotePath $remoteSharedSettings
        if ($currentSettingsHash -ne $expectedLiveSettingsHash) {
            throw "Live settings changed concurrently; refusing restore expected=$expectedLiveSettingsHash actual=$currentSettingsHash"
        }
    }
    foreach ($name in $currentNames) {
        $currentKnobHash =
            Get-DeviceSha256 -RemotePath "$remoteSharedDir/$name"
        if ($currentKnobHash -ne $script:snapshotHashes[$name]) {
            throw "Live knob changed concurrently; refusing restore name=$name expected=$($script:snapshotHashes[$name]) actual=$currentKnobHash"
        }
    }

    $stageCommands = New-Object 'System.Collections.Generic.List[string]'
    $stageCommands.Add('set -e')
    $stageCommands.Add(
        "if [ -e '$remoteRestoreStage' ] || [ -L '$remoteRestoreStage' ]; then echo RESTORE_STAGE_EXISTS; exit 80; fi")
    $stageCommands.Add("mkdir '$remoteRestoreStage'")
    $stageCommands.Add("test ! -L '$remoteRestoreStage'")
    $stageCommands.Add(
        "echo '$token' > '$remoteRestoreStage/owner'")
    if ($script:settingsWasPresent) {
        $stageCommands.Add(
            "test -f '$remoteBackup/settings.conf' && test ! -L '$remoteBackup/settings.conf' && cp -p '$remoteBackup/settings.conf' '$remoteRestoreStage/settings.conf'")
    }
    foreach ($name in $script:snapshotKnobNames) {
        $stageCommands.Add(
            "test -f '$remoteBackup/$name' && test ! -L '$remoteBackup/$name' && cp -p '$remoteBackup/$name' '$remoteRestoreStage/$name'")
    }
    $stageCommands.Add('sync')
    $stageCommands.Add('echo RESTORE_STAGE_CREATED')
    $script:restoreStageCreationAttempted = $true
    $stageOutput = @(Invoke-Device ($stageCommands -join '; '))
    if ($stageOutput -notcontains 'RESTORE_STAGE_CREATED') {
        throw 'Settings restore stage was not created'
    }
    $script:restoreStageCreationState = 'created'

    if ($script:settingsWasPresent) {
        $stageHash =
            Get-DeviceSha256 -RemotePath "$remoteRestoreStage/settings.conf"
        if ($stageHash -ne $script:snapshotHashes['settings.conf']) {
            throw 'Restore-stage settings hash mismatch'
        }
    }
    foreach ($name in $script:snapshotKnobNames) {
        $stageHash =
            Get-DeviceSha256 -RemotePath "$remoteRestoreStage/$name"
        if ($stageHash -ne $script:snapshotHashes[$name]) {
            throw "Restore-stage knob hash mismatch name=$name"
        }
    }

    $journalCommands =
        New-Object 'System.Collections.Generic.List[string]'
    $journalCommands.Add('set -e')
    $journalCommands.Add(
        "if [ -e '$remoteRestoreJournal' ] || [ -L '$remoteRestoreJournal' ]; then echo RESTORE_JOURNAL_EXISTS; exit 81; fi")
    $journalCommands.Add("mkdir '$remoteRestoreJournal'")
    $journalCommands.Add("test ! -L '$remoteRestoreJournal'")
    $journalCommands.Add(
        "echo '$token' > '$remoteRestoreJournal/owner'")
    if ($currentSettingsState -ceq 'REGULAR') {
        $journalCommands.Add(
            "test -f '$remoteSharedSettings' && test ! -L '$remoteSharedSettings' && cp -p '$remoteSharedSettings' '$remoteRestoreJournal/settings.conf' && echo '1' > '$remoteRestoreJournal/settings.present'")
    }
    else {
        $journalCommands.Add(
            "test ! -e '$remoteSharedSettings' && test ! -L '$remoteSharedSettings' && echo '0' > '$remoteRestoreJournal/settings.present'")
    }
    foreach ($name in $currentNames) {
        $journalCommands.Add(
            "test -f '$remoteSharedDir/$name' && test ! -L '$remoteSharedDir/$name' && cp -p '$remoteSharedDir/$name' '$remoteRestoreJournal/$name'")
    }
    $journalCommands.Add('sync')
    $journalCommands.Add('echo RESTORE_JOURNAL_CREATED')
    $script:restoreJournalCreationAttempted = $true
    $journalOutput = @(Invoke-Device ($journalCommands -join '; '))
    if ($journalOutput -notcontains 'RESTORE_JOURNAL_CREATED') {
        throw 'Settings restore journal was not created'
    }
    $script:restoreJournalCreationState = 'created'
    Assert-RemoteRegularFile -Path "$remoteRestoreJournal/settings.present"
    $journalPresence = ((Invoke-Device `
        "cat '$remoteRestoreJournal/settings.present'") -join '').Trim()
    if ($journalPresence -notin @('0', '1') -or
            ($journalPresence -eq '1') -ne
                ($currentSettingsState -ceq 'REGULAR')) {
        throw 'Restore journal settings presence differs from verified live state'
    }
    if ($currentSettingsState -ceq 'REGULAR') {
        $journalSettingsHash =
            Get-DeviceSha256 -RemotePath `
                "$remoteRestoreJournal/settings.conf"
        if ($journalSettingsHash -ne $expectedLiveSettingsHash) {
            throw "Restore journal settings hash differs from verified live state expected=$expectedLiveSettingsHash actual=$journalSettingsHash"
        }
    }
    foreach ($name in $currentNames) {
        $journalKnobHash =
            Get-DeviceSha256 -RemotePath `
                "$remoteRestoreJournal/$name"
        if ($journalKnobHash -ne $script:snapshotHashes[$name]) {
            throw "Restore journal knob hash differs from verified live state name=$name"
        }
    }

    $liveSettingsCksum = $null
    $stageSettingsCksum = $null
    if ($currentSettingsState -ceq 'REGULAR') {
        $liveSettingsCksum =
            Get-DeviceCksum -RemotePath $remoteSharedSettings
        $journalSettingsCksum = Get-DeviceCksum -RemotePath `
            "$remoteRestoreJournal/settings.conf"
        if ($liveSettingsCksum.crc -ne
                $journalSettingsCksum.crc -or
                $liveSettingsCksum.bytes -ne
                    $journalSettingsCksum.bytes) {
            throw 'Restore journal settings cksum differs from verified live settings'
        }
    }
    if ($script:settingsWasPresent) {
        $stageSettingsCksum = Get-DeviceCksum -RemotePath `
            "$remoteRestoreStage/settings.conf"
    }
    $liveKnobCksums = @{}
    $stageKnobCksums = @{}
    foreach ($name in $currentNames) {
        $liveKnobCksums[$name] =
            Get-DeviceCksum -RemotePath "$remoteSharedDir/$name"
        $journalKnobCksum = Get-DeviceCksum -RemotePath `
            "$remoteRestoreJournal/$name"
        if ($liveKnobCksums[$name].crc -ne
                $journalKnobCksum.crc -or
                $liveKnobCksums[$name].bytes -ne
                    $journalKnobCksum.bytes) {
            throw "Restore journal knob cksum differs from verified live state name=$name"
        }
    }
    foreach ($name in $script:snapshotKnobNames) {
        $stageKnobCksums[$name] =
            Get-DeviceCksum -RemotePath `
                "$remoteRestoreStage/$name"
    }

    $commitStarted = $false
    try {
        $commitCommands =
            New-Object 'System.Collections.Generic.List[string]'
        $commitCommands.Add('set -e')
        if ($currentSettingsState -ceq 'REGULAR') {
            $commitCommands.Add(
                "test -f '$remoteSharedSettings' && test ! -L '$remoteSharedSettings'; set -- `$(cksum '$remoteSharedSettings'); test `"`$#`" -eq 3; test `"`$1`" = '$($liveSettingsCksum.crc)'; test `"`$2`" = '$($liveSettingsCksum.bytes)'; test `"`$3`" = '$remoteSharedSettings'")
        }
        else {
            $commitCommands.Add(
                "test ! -e '$remoteSharedSettings' && test ! -L '$remoteSharedSettings'")
        }
        foreach ($name in $currentNames) {
            $liveKnobCksum = $liveKnobCksums[$name]
            $commitCommands.Add(
                "test -f '$remoteSharedDir/$name' && test ! -L '$remoteSharedDir/$name'; set -- `$(cksum '$remoteSharedDir/$name'); test `"`$#`" -eq 3; test `"`$1`" = '$($liveKnobCksum.crc)'; test `"`$2`" = '$($liveKnobCksum.bytes)'; test `"`$3`" = '$remoteSharedDir/$name'")
        }
        if ($script:settingsWasPresent) {
            $commitCommands.Add(
                "test -f '$remoteRestoreStage/settings.conf' && test ! -L '$remoteRestoreStage/settings.conf'; set -- `$(cksum '$remoteRestoreStage/settings.conf'); test `"`$#`" -eq 3; test `"`$1`" = '$($stageSettingsCksum.crc)'; test `"`$2`" = '$($stageSettingsCksum.bytes)'; test `"`$3`" = '$remoteRestoreStage/settings.conf'")
        }
        foreach ($name in $script:snapshotKnobNames) {
            $stageKnobCksum = $stageKnobCksums[$name]
            $commitCommands.Add(
                "test -f '$remoteRestoreStage/$name' && test ! -L '$remoteRestoreStage/$name'; set -- `$(cksum '$remoteRestoreStage/$name'); test `"`$#`" -eq 3; test `"`$1`" = '$($stageKnobCksum.crc)'; test `"`$2`" = '$($stageKnobCksum.bytes)'; test `"`$3`" = '$remoteRestoreStage/$name'")
        }
        $commitCommands.Add("rm -f '$remoteSharedSettings'")
        foreach ($name in $currentNames) {
            $commitCommands.Add("rm -f '$remoteSharedDir/$name'")
        }
        if ($script:settingsWasPresent) {
            $commitCommands.Add(
                "mv '$remoteRestoreStage/settings.conf' '$remoteSharedSettings'")
        }
        foreach ($name in $script:snapshotKnobNames) {
            $commitCommands.Add(
                "mv '$remoteRestoreStage/$name' '$remoteSharedDir/$name'")
        }
        $commitCommands.Add('sync')
        $commitCommands.Add('echo SETTINGS_RESTORE_COMMITTED')
        $commitStarted = $true
        $commitOutput = @(Invoke-Device ($commitCommands -join '; '))
        if ($commitOutput -notcontains 'SETTINGS_RESTORE_COMMITTED') {
            throw 'Settings restore commit was not confirmed'
        }

        $restoredNames =
            @(Get-RemoteTopLevelTxtNames -Directory $remoteSharedDir)
        if (($restoredNames -join "`n") -cne
                ($script:snapshotKnobNames -join "`n")) {
            throw 'Restored knob set mismatch'
        }
        $restoredState =
            Get-RemoteRegularFileState -Path $remoteSharedSettings
        if (($restoredState -ceq 'REGULAR') -ne
                $script:settingsWasPresent) {
            throw 'Restored settings presence mismatch'
        }
        if ($script:settingsWasPresent) {
            $restoredHash =
                Get-DeviceSha256 -RemotePath $remoteSharedSettings
            if ($restoredHash -ne
                    $script:snapshotHashes['settings.conf']) {
                throw 'Restored settings hash mismatch'
            }
        }
        foreach ($name in $script:snapshotKnobNames) {
            $restoredHash =
                Get-DeviceSha256 -RemotePath "$remoteSharedDir/$name"
            if ($restoredHash -ne $script:snapshotHashes[$name]) {
                throw "Restored knob hash mismatch name=$name"
            }
        }
    }
    catch {
        $restoreFailure = $_.Exception.Message
        if ($commitStarted) {
            try {
                $rollbackCommands =
                    New-Object 'System.Collections.Generic.List[string]'
                $rollbackCommands.Add('set -e')
                $rollbackCommands.Add(
                    "test -f '$remoteRestoreJournal/settings.present' && test ! -L '$remoteRestoreJournal/settings.present'")
                $rollbackCommands.Add(
                    "if [ `"`$(cat '$remoteRestoreJournal/settings.present')`" = '1' ]; then test -f '$remoteRestoreJournal/settings.conf' && test ! -L '$remoteRestoreJournal/settings.conf'; fi")
                foreach ($name in $currentNames) {
                    $rollbackCommands.Add(
                        "test -f '$remoteRestoreJournal/$name' && test ! -L '$remoteRestoreJournal/$name'")
                }
                $rollbackCommands.Add("rm -f '$remoteSharedSettings'")
                foreach ($name in $currentNames) {
                    $rollbackCommands.Add(
                        "rm -f '$remoteSharedDir/$name'")
                }
                $rollbackCommands.Add(
                    "if [ `"`$(cat '$remoteRestoreJournal/settings.present')`" = '1' ]; then cp -p '$remoteRestoreJournal/settings.conf' '$remoteSharedSettings'; fi")
                foreach ($name in $currentNames) {
                    $rollbackCommands.Add(
                        "cp -p '$remoteRestoreJournal/$name' '$remoteSharedDir/$name'")
                }
                $rollbackCommands.Add('sync')
                $rollbackCommands.Add('echo RESTORE_JOURNAL_ROLLED_BACK')
                $rollbackOutput =
                    @(Invoke-Device ($rollbackCommands -join '; '))
                if ($rollbackOutput -notcontains
                        'RESTORE_JOURNAL_ROLLED_BACK') {
                    throw 'Restore journal rollback was not confirmed'
                }
            }
            catch {
                $restoreFailure =
                    "$restoreFailure; journal rollback failed: $($_.Exception.Message)"
            }
        }
        throw $restoreFailure
    }
}

function Initialize-RemoteProfileDirectory {
    $command = @(
        'set -e',
        'umask 077',
        "mkdir -p '$remotePgoRoot'",
        "test ! -L '$remotePgoRoot'",
        "mkdir -p '$remoteSessionRoot'",
        "test ! -L '$remoteSessionRoot'",
        "if [ -e '$remoteProfileDir' ] || [ -L '$remoteProfileDir' ]; then echo PROFILE_DIR_EXISTS; exit 82; fi",
        "mkdir '$remoteProfileDir'",
        "test ! -L '$remoteProfileDir'",
        "echo '$token' > '$remoteProfileOwner'",
        "test -f '$remoteProfileOwner'",
        "test ! -L '$remoteProfileOwner'",
        "chmod 0777 '$remoteProfileDir'",
        "sync",
        'echo PROFILE_DIR_CREATED'
    ) -join '; '
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'PROFILE_DIR_CREATED') {
        throw "Remote profile directory creation was not confirmed: $remoteProfileDir"
    }
}

function Remove-EmptyOwnedProfileDirectoryFragment {
    if ($remoteProfileDir -cne
            "/accounts/1000/shared/misc/BB10Browser44/pgo/$PgoSession/$flavorLower") {
        throw "Refusing partial profile cleanup outside exact session path: $remoteProfileDir"
    }
    $command = "set -e; test -d '$remoteProfileDir'; test ! -L '$remoteProfileDir'; entries=`$(LC_ALL=C ls -1a '$remoteProfileDir' | grep -Ev '^[.][.]?$'); test `"`$entries`" = '.collector-owner'; test -f '$remoteProfileOwner'; test ! -L '$remoteProfileOwner'; owner=`$(cat '$remoteProfileOwner'); test `"`$owner`" = '$token'; rm -f '$remoteProfileOwner'; rm -r '$remoteProfileDir'; sync; test ! -e '$remoteProfileDir'; test ! -L '$remoteProfileDir'; echo PROFILE_FRAGMENT_REMOVED"
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'PROFILE_FRAGMENT_REMOVED') {
        throw "Owned partial profile directory removal was not verified: $remoteProfileDir"
    }
}

function Get-ProfileInventory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory
    )

    $names = @(Get-RemoteDirectoryNames -Directory $Directory |
        Where-Object {
            $_.EndsWith('.profraw', [StringComparison]::Ordinal)
        })
    foreach ($name in $names) {
        if ($name -notmatch
                '^(?<pid>[1-9][0-9]*)-(?<module>[A-Za-z0-9_.-]+)\.profraw$') {
            throw "Unsafe or unexpected profraw filename directory=$Directory name=$name"
        }
    }

    $marker = '__BB10_PROFILE_INVENTORY_COMPLETE__'
    $commands = New-Object 'System.Collections.Generic.List[string]'
    $commands.Add('set -e')
    foreach ($name in $names) {
        $commands.Add(
            "if [ -f '$Directory/$name' ] && [ ! -L '$Directory/$name' ]; then b=`$(wc -c < '$Directory/$name'); set -- `$b; b=`$1; echo '$name':`$b; else echo PROFILE_NOT_REGULAR:$name; exit 83; fi")
    }
    $commands.Add("echo '$marker'")
    $lines = @(Invoke-Device ($commands -join '; '))
    if ($lines.Count -lt 1 -or $lines[-1].Trim() -cne $marker) {
        throw "Profile inventory did not complete: $Directory"
    }

    $records = @()
    if ($lines.Count -gt 1) {
        foreach ($line in $lines[0..($lines.Count - 2)]) {
            if ($line -notmatch
                    '^(?<name>[A-Za-z0-9._-]+\.profraw):\s*(?<bytes>[0-9]+)\s*$') {
                throw "Malformed profile inventory line: $line"
            }
            $profileName = $Matches['name']
            $profileBytesText = $Matches['bytes']
            $bytes = [long]0
            if (-not [long]::TryParse($profileBytesText, [ref]$bytes)) {
                throw "Malformed profile byte count: $line"
            }
            if ($profileName -notmatch
                    '^(?<pid>[1-9][0-9]*)-(?<module>[A-Za-z0-9_.-]+)\.profraw$') {
                throw "Malformed profile identity: $line"
            }
            $profilePid = [int]$Matches['pid']
            $profileModule = $Matches['module']
            $records += [pscustomobject][ordered]@{
                name = $profileName
                pid = $profilePid
                module = $profileModule
                bytes = $bytes
            }
        }
    }
    return @($records | Sort-Object name -CaseSensitive)
}

function Get-InventoryCanonical {
    param(
        [AllowEmptyCollection()]
        [object[]]$Inventory
    )

    return (@($Inventory | ForEach-Object {
                "$($_.name)|$($_.pid)|$($_.bytes)"
            }) -join "`n")
}

function Wait-StableProfileInventory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory,

        [switch]$RequireNonEmpty,

        [ref]$Evidence
    )

    $lastCanonical = $null
    $stableSamples = 0
    $sampleCount = 0
    $sampleRecords =
        New-Object 'System.Collections.Generic.List[object]'
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $sampleCount++
        $inventory = @(Get-ProfileInventory -Directory $Directory)
        $canonical =
            Get-InventoryCanonical -Inventory $inventory
        $sampleRecords.Add([pscustomobject][ordered]@{
                sample_index = $sampleCount
                profile_count = $inventory.Count
                profile_bytes = Get-InventoryBytes -Inventory $inventory
                inventory_sha256 = Get-TextSha256 -Value $canonical
            })
        if ($null -ne $lastCanonical -and
                $canonical -ceq $lastCanonical) {
            $stableSamples++
        }
        else {
            $lastCanonical = $canonical
            $stableSamples = 1
        }
        if ($stableSamples -ge 3 -and
                (-not $RequireNonEmpty -or $inventory.Count -gt 0)) {
            $watch.Stop()
            foreach ($record in $inventory) {
                if ([long]$record.bytes -le 0) {
                    throw "Stable profile is empty: $($record.name)"
                }
            }
            if ($null -ne $Evidence) {
                $Evidence.Value = [pscustomobject][ordered]@{
                    verified = $true
                    required_consecutive_samples = 3
                    observed_consecutive_samples = $stableSamples
                    total_samples = $sampleCount
                    sample_interval_ms = 1000
                    profile_count = $inventory.Count
                    profile_bytes =
                        Get-InventoryBytes -Inventory $inventory
                    canonical_inventory_sha256 =
                        Get-TextSha256 -Value $canonical
                    stable_samples = @($sampleRecords |
                        Select-Object -Last 3)
                    elapsed_ms = [long]$watch.ElapsedMilliseconds
                }
            }
            return $inventory
        }
        Start-Sleep -Seconds 1
    } while ($watch.Elapsed.TotalSeconds -lt $InventoryTimeoutSeconds)
    $watch.Stop()
    if ($RequireNonEmpty -and $inventory.Count -eq 0) {
        throw "Required non-empty profile inventory did not appear before timeout: $Directory"
    }
    throw "Profile inventory did not stabilize after writer shutdown: $Directory"
}

function Get-InventoryBytes {
    param(
        [AllowEmptyCollection()]
        [object[]]$Inventory
    )

    $total = [long]0
    foreach ($record in @($Inventory)) {
        $total += [long]$record.bytes
    }
    return $total
}

function Get-CoreProcessCanonical {
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Processes
    )

    return (@($Processes | Sort-Object role, pid | ForEach-Object {
                "$($_.role)|$($_.pid)|$($_.image)"
            }) -join "`n")
}

function Assert-FixedCoreProcessSnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [string]$Stage
    )

    $fixed = @($RunContext.FixedCoreProcesses)
    if ($fixed.Count -ne 3) {
        throw "Fixed core process set is incomplete run=$($RunContext.Id) stage=$Stage count=$($fixed.Count)"
    }
    $current = @(Get-CoreProcessSetSnapshot)
    $expectedCanonical = Get-CoreProcessCanonical -Processes $fixed
    $actualCanonical = Get-CoreProcessCanonical -Processes $current
    if ($actualCanonical -cne $expectedCanonical) {
        throw "Core PID identity changed before cooperative profile completion run=$($RunContext.Id) stage=$Stage expected=$expectedCanonical actual=$actualCanonical"
    }
    return $current
}

function Invoke-NetworkPreTermProfileDump {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext
    )

    if ([bool]$RunContext.NetworkDumpAttempted) {
        throw "Refusing duplicate Network profile signal run=$($RunContext.Id) target=$($RunContext.NetworkDumpTargetPid)"
    }
    if ([bool]$RunContext.TermAttempted) {
        throw "Network profile signal must precede UI TERM run=$($RunContext.Id)"
    }

    $current = @(Assert-FixedCoreProcessSnapshot `
        -RunContext $RunContext -Stage 'pre-network-signal')
    $network = @($current | Where-Object {
            "$($_.role)" -ceq 'network'
        })
    if ($network.Count -ne 1) {
        throw "Expected one fixed Network PID before profile signal run=$($RunContext.Id) count=$($network.Count)"
    }
    $networkPid = [int]$network[0].pid
    $preSignalInventory =
        @(Get-ProfileInventory -Directory $remoteProfileDir)
    if ($preSignalInventory.Count -ne 0) {
        throw "Network profile signal requires an empty profile root run=$($RunContext.Id) profiles=$($preSignalInventory | ConvertTo-Json -Compress)"
    }

    $signalTable = @(Invoke-Device `
        "mapped=`$(kill -l $networkProfileSignalNumber 2>/dev/null) || exit 77; echo SIGNAL_$networkProfileSignalNumber=`$mapped")
    $signalTableText = $signalTable -join "`n"
    if ($signalTableText -cne
            "SIGNAL_$networkProfileSignalNumber=$networkProfileSignalName") {
        throw "QNX signal mapping does not expose the pinned SIGUSR2=17 contract: $signalTableText"
    }

    $RunContext.NetworkDumpAttempted = $true
    $RunContext.NetworkDumpTargetPid = $networkPid
    $signalOutput = @(Invoke-Device `
        "if kill -$networkProfileSignalName $networkPid 2>/dev/null; then echo NETWORK_PROFILE_SIGNAL_SENT:$networkPid; elif [ ! -d '/proc/$networkPid' ]; then echo NETWORK_PROFILE_SIGNAL_RACED:$networkPid; else echo NETWORK_PROFILE_SIGNAL_FAILED:$networkPid; exit 78; fi")
    if ($signalOutput -notcontains
            "NETWORK_PROFILE_SIGNAL_SENT:$networkPid") {
        throw "Network profile signal was not delivered to the fixed PID run=$($RunContext.Id) pid=$networkPid output=$($signalOutput -join ' | ')"
    }
    $RunContext.NetworkDumpSignalDelivered = $true

    $watch = [Diagnostics.Stopwatch]::StartNew()
    $lastFingerprint = $null
    $stableSamples = 0
    $sampleIndex = 0
    $samples =
        New-Object 'System.Collections.Generic.List[object]'
    do {
        $sampleIndex++
        [void](Assert-FixedCoreProcessSnapshot `
            -RunContext $RunContext `
            -Stage "network-profile-sample-$sampleIndex")
        $inventory =
            @(Get-ProfileInventory -Directory $remoteProfileDir)
        $foreign = @($inventory | Where-Object {
                [int]$_.pid -ne $networkPid
            })
        if ($foreign.Count -gt 0 -or $inventory.Count -gt 1) {
            throw "Only one fixed-Network profile is allowed before UI TERM run=$($RunContext.Id) network_pid=$networkPid profiles=$($inventory | ConvertTo-Json -Compress)"
        }

        $fingerprint = $null
        $cksum = $null
        $largeVerified = $false
        if ($inventory.Count -eq 1) {
            $record = $inventory[0]
            if ([int]$record.pid -ne $networkPid) {
                throw "Pre-TERM profile PID differs from fixed Network PID run=$($RunContext.Id) expected=$networkPid actual=$($record.pid)"
            }
            $cksum = Get-DeviceCksum `
                -RemotePath "$remoteProfileDir/$($record.name)"
            if ([uint64]$cksum.bytes -eq [uint64]$record.bytes -and
                    [long]$record.bytes -gt
                        $minimumLargeProfileBytes) {
                $largeVerified = $true
                $fingerprint =
                    "$($record.name)|$($record.bytes)|$($cksum.crc)"
            }
        }
        if ($largeVerified -and $null -ne $lastFingerprint -and
                "$fingerprint" -ceq "$lastFingerprint") {
            $stableSamples++
        }
        elseif ($largeVerified) {
            $lastFingerprint = "$fingerprint"
            $stableSamples = 1
        }
        else {
            $lastFingerprint = $null
            $stableSamples = 0
        }
        $samples.Add([pscustomobject][ordered]@{
                sample_index = $sampleIndex
                process_count = 3
                profile_count = $inventory.Count
                profile_name = if ($inventory.Count -eq 1) {
                    "$($inventory[0].name)"
                }
                else {
                    ''
                }
                profile_bytes = if ($inventory.Count -eq 1) {
                    [long]$inventory[0].bytes
                }
                else {
                    [long]0
                }
                cksum_crc = if ($null -ne $cksum) {
                    [uint64]$cksum.crc
                }
                else {
                    [uint64]0
                }
                cksum_bytes = if ($null -ne $cksum) {
                    [uint64]$cksum.bytes
                }
                else {
                    [uint64]0
                }
                large_profile_verified = $largeVerified
                stable_count = $stableSamples
            })
        if ($stableSamples -ge 3) {
            $watch.Stop()
            $RunContext.NetworkDumpVerified = $true
            $evidence = [pscustomobject][ordered]@{
                method = $profileDumpMethod
                signal_name = $networkProfileSignalName
                signal_number = $networkProfileSignalNumber
                signal_table_verified = $true
                signal_table_sha256 =
                    Get-TextSha256 -Value $signalTableText
                signal_delivery = 'sent'
                target_role = 'network'
                target_pid = $networkPid
                fixed_pid_identity_verified = $true
                pre_signal_profile_count = 0
                pre_signal_empty_verified = $true
                post_signal_profile_count = 1
                only_fixed_network_profile_before_term = $true
                minimum_large_profile_bytes =
                    $minimumLargeProfileBytes
                required_consecutive_samples = 3
                observed_consecutive_samples = $stableSamples
                sample_interval_ms = 1000
                elapsed_ms = [long]$watch.ElapsedMilliseconds
                stable_samples = @($samples | Select-Object -Last 3)
                process_alive_during_stable_samples = $true
                verified = $true
            }
            $RunContext.NetworkDumpEvidence = $evidence
            return $evidence
        }
        Start-Sleep -Seconds 1
    } while ($watch.Elapsed.TotalSeconds -lt
        $InventoryTimeoutSeconds)
    $watch.Stop()
    throw "Fixed Network profile did not become large and checksum-stable before UI TERM run=$($RunContext.Id) pid=$networkPid timeout=$InventoryTimeoutSeconds"
}

function Assert-CooperativeProfileSet {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [object[]]$Inventory
    )

    $fixed = @($RunContext.FixedCoreProcesses)
    if ($fixed.Count -ne 3 -or $Inventory.Count -lt 5 -or
            $Inventory.Count -gt 6) {
        throw "Cooperative flush requires fixed UI1/Network1/Web1 and five or six profiles run=$($RunContext.Id) processes=$($fixed.Count) profiles=$($Inventory.Count)"
    }
    $fixedPids = @($fixed | ForEach-Object { [int]$_.pid })
    $foreign = @($Inventory | Where-Object {
            [int]$_.pid -notin $fixedPids
        })
    if ($foreign.Count -gt 0) {
        throw "Profile belongs to a new, stale, or respawned PID run=$($RunContext.Id) profiles=$($foreign | ConvertTo-Json -Compress)"
    }

    $roleEvidence =
        New-Object 'System.Collections.Generic.List[object]'
    $normalizedProfileNames =
        New-Object 'System.Collections.Generic.List[string]'
    $excludedOptionalNetworkProfiles =
        New-Object 'System.Collections.Generic.List[string]'
    foreach ($role in @('ui', 'network', 'web')) {
        $roleProcesses = @($fixed | Where-Object {
                "$($_.role)" -ceq $role
            })
        if ($roleProcesses.Count -ne 1) {
            throw "Fixed process role is missing or duplicated run=$($RunContext.Id) role=$role count=$($roleProcesses.Count)"
        }
        $rolePid = [int]$roleProcesses[0].pid
        $profiles = @($Inventory | Where-Object {
                [int]$_.pid -eq $rolePid
            } | Sort-Object name -CaseSensitive)
        $minimumCount =
            [int]$expectedProfileCountRanges[$role].minimum
        $maximumCount =
            [int]$expectedProfileCountRanges[$role].maximum
        if ($profiles.Count -lt $minimumCount -or
                $profiles.Count -gt $maximumCount) {
            $profileNames = @($profiles | ForEach-Object {
                    "$($_.name)"
                })
            throw "Cooperative profile role count mismatch run=$($RunContext.Id) role=$role pid=$rolePid actual=$($profiles.Count) expected=$minimumCount..$maximumCount profiles=$($profileNames -join ',')"
        }
        $large = @($profiles | Where-Object {
                [long]$_.bytes -gt $minimumLargeProfileBytes
            })
        if ($large.Count -ne 1) {
            throw "Cooperative profile role must have exactly one large engine profile over 20 MiB run=$($RunContext.Id) role=$role pid=$rolePid sizes=$($profiles.bytes -join ',')"
        }
        $tiny = @($profiles | Where-Object {
                [long]$_.bytes -le $minimumLargeProfileBytes
            })
        $oversizedTiny = @($tiny | Where-Object {
                [long]$_.bytes -gt $maximumTinyProfileBytes
            })
        if ($oversizedTiny.Count -gt 0) {
            throw "Optional profile exceeds the one-MiB tiny cap run=$($RunContext.Id) role=$role pid=$rolePid profiles=$($oversizedTiny | ConvertTo-Json -Compress)"
        }
        if ($role -ceq 'network') {
            $normalizedProfileNames.Add("$($large[0].name)")
            foreach ($profile in $tiny) {
                $excludedOptionalNetworkProfiles.Add(
                    "$($profile.name)")
            }
        }
        else {
            foreach ($profile in $profiles) {
                $normalizedProfileNames.Add("$($profile.name)")
            }
        }
        $roleEvidence.Add([pscustomobject][ordered]@{
                role = $role
                pid = $rolePid
                minimum_profile_count = $minimumCount
                maximum_profile_count = $maximumCount
                actual_profile_count = $profiles.Count
                profile_names = @($profiles | ForEach-Object {
                        "$($_.name)"
                    })
                large_profile_names = @($large | ForEach-Object {
                        "$($_.name)"
                    })
                tiny_profile_names = @($tiny | ForEach-Object {
                        "$($_.name)"
                    })
                minimum_large_profile_bytes =
                    $minimumLargeProfileBytes
                maximum_tiny_profile_bytes =
                    $maximumTinyProfileBytes
                large_profile_verified = $true
            })
    }
    if ($normalizedProfileNames.Count -ne 5 -or
            $excludedOptionalNetworkProfiles.Count -gt 1) {
        throw "Normalized profile selection is not exact UI1/Network1/Web3 run=$($RunContext.Id) normalized=$($normalizedProfileNames.Count) excluded=$($excludedOptionalNetworkProfiles.Count)"
    }
    return [pscustomobject][ordered]@{
        method = $profileDumpMethod
        minimum_profile_count = 5
        maximum_profile_count = 6
        actual_profile_count = $Inventory.Count
        profile_count_ranges = $expectedProfileCountRanges
        exact_normalized_profile_count = 5
        normalized_profile_names =
            @($normalizedProfileNames | Sort-Object -CaseSensitive)
        excluded_optional_network_profile_names =
            @($excludedOptionalNetworkProfiles |
                Sort-Object -CaseSensitive)
        fixed_core_processes = @($fixed)
        role_evidence = $roleEvidence.ToArray()
        verified = $true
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
        $output = @(& $DockerPath @Arguments 2>&1)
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

function Assert-Llvm17ProfilesIndividually {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [object[]]$Profiles
    )

    if ($Profiles.Count -lt 5 -or $Profiles.Count -gt 6) {
        throw "LLVM17 individual validation requires five or six profiles run=$($RunContext.Id)"
    }
    $expectedProfileCount = $Profiles.Count
    $actualImageId = @(
        Invoke-DockerChecked -Arguments @(
            'image',
            'inspect',
            '--format',
            '{{.Id}}',
            $llvmImageRef
        ) -Operation 'Inspect pinned LLVM17 image'
    )
    if ($actualImageId.Count -ne 1 -or
            $actualImageId[0].Trim() -cne $llvmImageId) {
        throw "Pinned LLVM17 image identity mismatch actual=$($actualImageId -join ' | ') expected=$llvmImageId"
    }

    $containerName = "bb10browser44-pgo-llvm-$(
        $token.Replace('-', '')
    )-$($RunContext.Id)"
    if ($containerName -notmatch '^[A-Za-z0-9_.-]+$') {
        throw "Unsafe LLVM17 validation container name: $containerName"
    }
    $existing = @(
        Invoke-DockerChecked -Arguments @(
            'ps',
            '-a',
            '--filter',
            "name=^/$containerName$",
            '--format',
            '{{.ID}}'
        ) -Operation 'Check LLVM17 validation container'
    )
    if (@($existing | Where-Object {
                -not [string]::IsNullOrWhiteSpace($_)
            }).Count -ne 0) {
        throw "LLVM17 validation container already exists: $containerName"
    }

    $scriptPath = Join-Path $RunContext.LocalDirectory `
        'llvm17-validate-profiles.sh'
    $evidencePath = Join-Path $RunContext.LocalDirectory `
        'LLVM17_PROFILE_VALIDATION.txt'
    foreach ($fresh in @($scriptPath, $evidencePath)) {
        if (Test-Path -LiteralPath $fresh) {
            throw "Fresh LLVM17 validation path already exists: $fresh"
        }
    }
    $containerId = ''
    try {
        $created = @(
            Invoke-DockerChecked -Arguments @(
                'create',
                '--name',
                $containerName,
                '--label',
                'bb10browser.scope=wpe2444-pgo-llvm-validation',
                '--label',
                "bb10browser.token=$token",
                $llvmImageId,
                'bash',
                '-lc',
                'mkdir -p /work/raw /work/verified && exec tail -f /dev/null'
            ) -Operation 'Create LLVM17 validation container'
        )
        if ($created.Count -ne 1 -or
                $created[0].Trim() -cnotmatch '^[0-9a-f]{64}$') {
            throw 'Docker did not return one LLVM17 validation container ID'
        }
        $containerId = $created[0].Trim()
        [void](Invoke-DockerChecked -Arguments @(
                'start',
                $containerId
            ) -Operation 'Start LLVM17 validation container')
        foreach ($profile in $Profiles) {
            if ("$($profile.name)" -cnotmatch
                    '^[A-Za-z0-9._-]+[.]profraw$') {
                throw "Unsafe local profile name for LLVM17 validation: $($profile.name)"
            }
            $localProfile = Join-Path `
                (Join-Path $RunContext.LocalDirectory 'profiles') `
                "$($profile.name)"
            [void](Invoke-DockerChecked -Arguments @(
                    'cp',
                    $localProfile,
                    "${containerId}:/work/raw/$($profile.name)"
                ) -Operation "Seed LLVM17 profile $($profile.name)")
        }

        $profileNames = @($Profiles |
            Sort-Object name -CaseSensitive |
            ForEach-Object { "$($_.name)" })
        $quotedNames = @($profileNames | ForEach-Object {
                "'$_'"
            }) -join ' '
        $program = @"
set -euo pipefail
llvm-profdata-17 --version | grep -Fq 'LLVM version 17.0.6'
names=($quotedNames)
test "`$`{#names[@]`}" -eq $expectedProfileCount
for name in "`$`{names[@]`}" ; do
    raw="/work/raw/`$name"
    out="/work/verified/`$name.profdata"
    show="/work/verified/`$name.show"
    test -s "`$raw"
    LC_ALL=C llvm-profdata-17 merge -o "`$out" "`$raw"
    test -s "`$out"
    LC_ALL=C llvm-profdata-17 show --all-functions --counts "`$out" > "`$show"
    grep -Eq 'Total functions: [1-9][0-9]*' "`$show"
    sha=`$(sha256sum "`$out" | awk '{ print `$1 }')
    printf 'LLVM17_PROFILE_OK:%s:%s\n' "`$name" "`$sha"
done
echo LLVM17_INDIVIDUAL_VALIDATION=PASS
"@
        $program = $program.Replace("`r`n", "`n").Replace("`r", "`n")
        [IO.File]::WriteAllText(
            $scriptPath,
            $program,
            $utf8NoBom)
        [void](Invoke-DockerChecked -Arguments @(
                'cp',
                $scriptPath,
                "${containerId}:/work/validate.sh"
            ) -Operation 'Seed LLVM17 validation program')
        $validationOutput = @(
            Invoke-DockerChecked -Arguments @(
                'exec',
                $containerId,
                'bash',
                '/work/validate.sh'
            ) -Operation 'Validate each profile with LLVM17'
        )
        $okLines = @($validationOutput | Where-Object {
                $_ -cmatch
                    '^LLVM17_PROFILE_OK:[A-Za-z0-9._-]+[.]profraw:[0-9a-f]{64}$'
            })
        if ($validationOutput -notcontains
                'LLVM17_INDIVIDUAL_VALIDATION=PASS' -or
                $okLines.Count -ne $expectedProfileCount) {
            throw "LLVM17 individual validation evidence is incomplete run=$($RunContext.Id) output=$($validationOutput -join ' | ')"
        }
        [IO.File]::WriteAllLines(
            $evidencePath,
            [string[]]$validationOutput,
            $utf8NoBom)
        return [pscustomobject][ordered]@{
            verified = $true
            llvm_version = '17.0.6'
            image_ref = $llvmImageRef
            image_id = $llvmImageId
            individual_profile_count = $expectedProfileCount
            evidence_relative_path =
                "runs/$($RunContext.Id)/LLVM17_PROFILE_VALIDATION.txt"
            evidence_sha256 =
                (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath $evidencePath).Hash.ToLowerInvariant()
        }
    }
    finally {
        if (Test-Path -LiteralPath $scriptPath) {
            Remove-Item -Force -LiteralPath $scriptPath
        }
        if (-not [string]::IsNullOrEmpty($containerId)) {
            try {
                [void](Invoke-DockerChecked -Arguments @(
                        'rm',
                        '-f',
                        $containerId
                    ) -Operation 'Remove LLVM17 validation container')
            }
            catch {
                throw "LLVM17 validation container cleanup failed id=$containerId error=$($_.Exception.Message)"
            }
        }
    }
}

function Assert-RunProfileBounds {
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Inventory,

        [Parameter(Mandatory = $true)]
        [long]$PriorTotalBytes
    )

    if ($Inventory.Count -gt $MaximumProfilesPerRun) {
        throw "Run produced too many profiles count=$($Inventory.Count) maximum=$MaximumProfilesPerRun"
    }
    $runBytes = Get-InventoryBytes -Inventory $Inventory
    if ($runBytes -gt
            ([long]$MaximumRunProfileMB * [long]1048576)) {
        throw "Run profiles exceed byte cap bytes=$runBytes maximum_mb=$MaximumRunProfileMB"
    }
    if ($PriorTotalBytes + $runBytes -gt
            ([long]$MaximumTotalProfileMB * [long]1048576)) {
        throw "Total profiles exceed byte cap prior=$PriorTotalBytes run=$runBytes maximum_mb=$MaximumTotalProfileMB"
    }
    return $runBytes
}

function Move-RunProfiles {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RunId,

        [Parameter(Mandatory = $true)]
        [object[]]$Inventory
    )

    if ($RunId -notmatch '^[a-z0-9][a-z0-9-]*$') {
        throw "Unsafe run id: $RunId"
    }
    $remoteRunDirectory = "$remoteProfileDir/$RunId"
    $commands = New-Object 'System.Collections.Generic.List[string]'
    $commands.Add('set -e')
    $commands.Add(
        "if [ -e '$remoteRunDirectory' ] || [ -L '$remoteRunDirectory' ]; then echo RUN_DIR_EXISTS; exit 84; fi")
    $commands.Add("mkdir '$remoteRunDirectory'")
    $commands.Add("test ! -L '$remoteRunDirectory'")
    foreach ($record in $Inventory) {
        $commands.Add(
            "test -f '$remoteProfileDir/$($record.name)' && test ! -L '$remoteProfileDir/$($record.name)' && mv '$remoteProfileDir/$($record.name)' '$remoteRunDirectory/$($record.name)'")
    }
    $commands.Add('sync')
    $commands.Add('echo RUN_PROFILES_MOVED')
    $output = @(Invoke-Device ($commands -join '; '))
    if ($output -notcontains 'RUN_PROFILES_MOVED') {
        throw "Run profile move was not confirmed run=$RunId"
    }

    $sourceStability = $null
    $sourceAfter =
        @(Wait-StableProfileInventory -Directory $remoteProfileDir `
            -Evidence ([ref]$sourceStability))
    if ($sourceAfter.Count -ne 0) {
        throw "Profile root is not empty after exact run move run=$RunId"
    }
    $archiveStability = $null
    $archiveInventory = @(Wait-StableProfileInventory `
        -Directory $remoteRunDirectory -RequireNonEmpty `
        -Evidence ([ref]$archiveStability))
    if ((Get-InventoryCanonical -Inventory $archiveInventory) -cne
            (Get-InventoryCanonical -Inventory $Inventory)) {
        throw "Archived run inventory differs after move run=$RunId"
    }
    return [pscustomobject][ordered]@{
        remote_directory = $remoteRunDirectory
        inventory = $archiveInventory
        source_stability = $sourceStability
        archive_stability = $archiveStability
    }
}

function Assert-ProfilePidCoverage {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [object[]]$Inventory
    )

    foreach ($record in $Inventory) {
        if (-not $RunContext.ObservedPids.Contains([int]$record.pid)) {
            throw "Profile PID was never observed in exact DName process inventory run=$($RunContext.Id) pid=$($record.pid) file=$($record.name)"
        }
    }
    foreach ($mappedPid in $RunContext.MappedPids) {
        $profileMatches = @($Inventory | Where-Object {
                [int]$_.pid -eq [int]$mappedPid
            })
        if ($profileMatches.Count -lt 1) {
            throw "Engine-mapped PID emitted no profile run=$($RunContext.Id) pid=$mappedPid"
        }
    }
}

function Copy-AndVerifyRunProfiles {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [string]$RemoteRunDirectory,

        [Parameter(Mandatory = $true)]
        [object[]]$Inventory,

        [ref]$PostCopyStability
    )

    $profilesLocal = Join-Path $RunContext.LocalDirectory 'profiles'
    New-Item -ItemType Directory -Force $profilesLocal | Out-Null
    $profileRecords = @()
    $copyIndex = 0
    foreach ($record in $Inventory) {
        $copyIndex++
        $remotePath = "$RemoteRunDirectory/$($record.name)"
        $remoteCksumBefore =
            Get-DeviceCksum -RemotePath $remotePath
        # Windows PowerShell 5 and PSCP still hit the legacy MAX_PATH limit.
        # The canonical profile destination is safe, but adding the original
        # filename plus token to both partial names exceeded 260 characters.
        # Keep the two untrusted copies in the shorter run root and promote
        # only after their hashes and remote cksums agree.
        $firstPartial = Join-Path $RunContext.LocalDirectory `
            "pgo-copy-$copyIndex-a.tmp"
        $secondPartial = Join-Path $RunContext.LocalDirectory `
            "pgo-copy-$copyIndex-b.tmp"
        $final = Join-Path $profilesLocal $record.name
        if ($firstPartial.Length -ge 240 -or
                $secondPartial.Length -ge 240 -or
                $final.Length -ge 240) {
            throw "Local profile path exceeds the conservative PSCP limit run=$($RunContext.Id) first_length=$($firstPartial.Length) second_length=$($secondPartial.Length) final_length=$($final.Length)"
        }
        foreach ($freshPath in @(
            $firstPartial,
            $secondPartial,
            $final
        )) {
            if (Test-Path -LiteralPath $freshPath) {
                throw "Fresh local profile path already exists: $freshPath"
            }
        }
        try {
            Copy-FromDevice -Remote $remotePath -Local $firstPartial
            $firstBytes = (Get-Item -LiteralPath $firstPartial).Length
            $firstHash = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $firstPartial).Hash.ToLowerInvariant()

            Copy-FromDevice -Remote $remotePath -Local $secondPartial
            $secondBytes = (Get-Item -LiteralPath $secondPartial).Length
            $secondHash = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $secondPartial).Hash.ToLowerInvariant()
            $remoteCksumAfter =
                Get-DeviceCksum -RemotePath $remotePath
            if ([uint64]$remoteCksumBefore.bytes -ne
                    [uint64]$record.bytes -or
                    [uint64]$remoteCksumAfter.bytes -ne
                        [uint64]$record.bytes -or
                    [uint64]$remoteCksumBefore.crc -ne
                        [uint64]$remoteCksumAfter.crc -or
                    $firstBytes -ne [long]$record.bytes -or
                    $secondBytes -ne [long]$record.bytes -or
                    $firstBytes -ne $secondBytes -or
                    $firstHash -ne $secondHash) {
                throw "Double-SCP profile mismatch file=$($record.name) inventory_bytes=$($record.bytes) remote_cksum_before=$($remoteCksumBefore.crc):$($remoteCksumBefore.bytes) remote_cksum_after=$($remoteCksumAfter.crc):$($remoteCksumAfter.bytes) first_bytes=$firstBytes second_bytes=$secondBytes first_sha=$firstHash second_sha=$secondHash"
            }
            Move-Item -LiteralPath $firstPartial -Destination $final
            $finalBytes = (Get-Item -LiteralPath $final).Length
            $finalHash = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $final).Hash.ToLowerInvariant()
            if ($finalBytes -ne $firstBytes -or
                    $finalHash -ne $firstHash) {
                throw "Final profile promotion mismatch file=$($record.name)"
            }
        }
        finally {
            foreach ($partialPath in @(
                $firstPartial,
                $secondPartial
            )) {
                if (Test-Path -LiteralPath $partialPath) {
                    Remove-Item -Force -LiteralPath $partialPath
                }
            }
        }
        $profileRecords += [pscustomobject][ordered]@{
            name = $record.name
            pid = [int]$record.pid
            module = $record.module
            bytes = [long]$record.bytes
            sha256 = $finalHash
            remote_cksum_before_scp_crc =
                [uint64]$remoteCksumBefore.crc
            remote_cksum_before_scp_bytes =
                [uint64]$remoteCksumBefore.bytes
            remote_cksum_after_scp_crc =
                [uint64]$remoteCksumAfter.crc
            remote_cksum_after_scp_bytes =
                [uint64]$remoteCksumAfter.bytes
            remote_cksum_stable_verified = $true
            first_scp_bytes = [long]$firstBytes
            first_scp_sha256 = $firstHash
            second_scp_bytes = [long]$secondBytes
            second_scp_sha256 = $secondHash
            double_scp_sha256_verified = $true
            relative_path =
                "runs/$($RunContext.Id)/profiles/$($record.name)"
        }
    }

    $postCopyEvidence = $null
    $postCopyInventory = @(Wait-StableProfileInventory `
        -Directory $RemoteRunDirectory -RequireNonEmpty `
        -Evidence ([ref]$postCopyEvidence))
    if ((Get-InventoryCanonical -Inventory $postCopyInventory) -cne
            (Get-InventoryCanonical -Inventory $Inventory)) {
        throw "Remote run inventory changed during fetch run=$($RunContext.Id)"
    }
    if ($null -ne $PostCopyStability) {
        $PostCopyStability.Value = $postCopyEvidence
    }
    Assert-DNameStopped
    return $profileRecords
}

function Remove-RemoteFileVerified {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )

    $output = @(Invoke-Device `
        "if rm -f '$Path' && test ! -e '$Path' && test ! -L '$Path'; then echo FILE_ABSENT; else echo FILE_REMOVE_FAILED; exit 85; fi")
    if ($output -notcontains 'FILE_ABSENT') {
        throw "Exact remote file removal was not verified: $Path"
    }
}

function Remove-ProfileDirectoryVerified {
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$ExpectedRunResults
    )

    $expectedPrefix =
        '/accounts/1000/shared/misc/BB10Browser44/pgo/'
    if (-not $remoteProfileDir.StartsWith(
            $expectedPrefix,
            [StringComparison]::Ordinal) -or
            $remoteProfileDir -cne
                "/accounts/1000/shared/misc/BB10Browser44/pgo/$PgoSession/$flavorLower") {
        throw "Refusing profile cleanup outside exact E2 flavor session: $remoteProfileDir"
    }

    $profileDirectoryProbe = @(Invoke-Device `
        "if [ -d '$remoteProfileDir' ] && [ ! -L '$remoteProfileDir' ]; then echo PROFILE_DIR_REGULAR; else echo PROFILE_DIR_UNSAFE; exit 86; fi")
    if ($profileDirectoryProbe.Count -ne 1 -or
            $profileDirectoryProbe[0].Trim() -cne
                'PROFILE_DIR_REGULAR') {
        throw "Profile directory is absent, a symlink, or not a directory: $remoteProfileDir"
    }
    Assert-RemoteRegularFile -Path $remoteProfileOwner
    $owner = ((Invoke-Device "cat '$remoteProfileOwner'") -join '').Trim()
    if ($owner -cne $token) {
        throw "Profile owner mismatch expected=$token actual=$owner"
    }

    $expectedRunIds = @($ExpectedRunResults | ForEach-Object {
            "$($_.run_id)"
        } | Sort-Object -CaseSensitive)
    if ($expectedRunIds.Count -le 0 -or
            @($expectedRunIds | Sort-Object -CaseSensitive -Unique).Count -ne
                $expectedRunIds.Count) {
        throw 'Profile cleanup requires a non-empty unique recorded run set'
    }
    foreach ($runId in $expectedRunIds) {
        if ($runId -notmatch '^[a-z0-9][a-z0-9-]*$') {
            throw "Recorded run id is unsafe: $runId"
        }
    }
    $expectedTopLevelNames = @(
        @('.collector-owner') + $expectedRunIds |
            Sort-Object -CaseSensitive
    )
    $actualTopLevelNames =
        @(Get-RemoteDirectoryNames -Directory $remoteProfileDir)
    if (($actualTopLevelNames -join "`n") -cne
            ($expectedTopLevelNames -join "`n")) {
        throw "Profile cleanup refused unexpected top-level entries expected=$($expectedTopLevelNames -join ',') actual=$($actualTopLevelNames -join ',')"
    }

    foreach ($runResult in $ExpectedRunResults) {
        $runId = "$($runResult.run_id)"
        $runDirectory = "$remoteProfileDir/$runId"
        if ("$($runResult.remote_directory)" -cne $runDirectory) {
            throw "Recorded run directory mismatch run=$runId"
        }
        $runDirectoryProbe = @(Invoke-Device `
            "if [ -d '$runDirectory' ] && [ ! -L '$runDirectory' ]; then echo RUN_DIR_REGULAR; else echo RUN_DIR_UNSAFE; exit 86; fi")
        if ($runDirectoryProbe.Count -ne 1 -or
                $runDirectoryProbe[0].Trim() -cne
                    'RUN_DIR_REGULAR') {
            throw "Recorded run directory is unsafe: $runDirectory"
        }
        $recordedProfiles = @($runResult.profiles)
        if ($recordedProfiles.Count -le 0) {
            throw "Recorded run has no profiles: $runId"
        }
        $expectedProfileNames = @($recordedProfiles |
            ForEach-Object { "$($_.name)" } |
            Sort-Object -CaseSensitive)
        if (@($expectedProfileNames |
                    Sort-Object -CaseSensitive -Unique).Count -ne
                $expectedProfileNames.Count) {
            throw "Recorded run has duplicate profile names: $runId"
        }
        $actualProfileNames =
            @(Get-RemoteDirectoryNames -Directory $runDirectory)
        if (($actualProfileNames -join "`n") -cne
                ($expectedProfileNames -join "`n")) {
            throw "Profile cleanup refused unexpected run entries run=$runId expected=$($expectedProfileNames -join ',') actual=$($actualProfileNames -join ',')"
        }
        $liveInventory =
            @(Get-ProfileInventory -Directory $runDirectory)
        foreach ($recordedProfile in $recordedProfiles) {
            $recordedName = "$($recordedProfile.name)"
            $liveMatches = @($liveInventory | Where-Object {
                    $_.name -ceq $recordedName
                })
            if ($liveMatches.Count -ne 1 -or
                    [long]$liveMatches[0].bytes -ne
                        [long]$recordedProfile.bytes) {
                throw "Profile cleanup inventory differs from recorded evidence run=$runId file=$recordedName"
            }
        }
    }

    foreach ($runResult in $ExpectedRunResults) {
        $runId = "$($runResult.run_id)"
        $runDirectory = "$remoteProfileDir/$runId"
        foreach ($recordedProfile in @($runResult.profiles)) {
            Remove-RemoteFileVerified `
                -Path "$runDirectory/$($recordedProfile.name)"
        }
        $runRemoval = @(Invoke-Device `
            "set -e; test -d '$runDirectory'; test ! -L '$runDirectory'; entries=`$(LC_ALL=C ls -1a '$runDirectory' | grep -Ev '^[.][.]?$' || true); test -z `"`$entries`"; rm -r '$runDirectory'; test ! -e '$runDirectory'; test ! -L '$runDirectory'; echo RUN_DIR_REMOVED")
        if ($runRemoval -notcontains 'RUN_DIR_REMOVED') {
            throw "Exact run directory removal was not verified: $runDirectory"
        }
    }
    Remove-RemoteFileVerified -Path $remoteProfileOwner
    $profileRemoval = @(Invoke-Device `
        "set -e; test -d '$remoteProfileDir'; test ! -L '$remoteProfileDir'; entries=`$(LC_ALL=C ls -1a '$remoteProfileDir' | grep -Ev '^[.][.]?$' || true); test -z `"`$entries`"; rm -r '$remoteProfileDir'; test ! -e '$remoteProfileDir'; test ! -L '$remoteProfileDir'; sync; echo PROFILE_DIR_REMOVED")
    if ($profileRemoval -notcontains 'PROFILE_DIR_REMOVED') {
        throw "Exact profile directory cleanup was not verified: $remoteProfileDir"
    }
}

function Remove-StateDirectoryVerified {
    param(
        [Parameter(Mandatory = $true)][string]$Directory,
        [Parameter(Mandatory = $true)][string[]]$ExpectedNames
    )

    if ($Directory -notin @(
            $remoteRestoreStage,
            $remoteRestoreJournal,
            $remoteBackup
        )) {
        throw "Refusing cleanup of an unrecognized state directory: $Directory"
    }
    $directoryProbe = @(Invoke-Device `
        "if [ -d '$Directory' ] && [ ! -L '$Directory' ]; then echo STATE_DIR_REGULAR; else echo STATE_DIR_UNSAFE; exit 88; fi")
    if ($directoryProbe.Count -ne 1 -or
            $directoryProbe[0].Trim() -cne 'STATE_DIR_REGULAR') {
        throw "Owned state directory is absent or unsafe: $Directory"
    }
    $expected = @($ExpectedNames |
        Sort-Object -CaseSensitive -Unique)
    if ($expected.Count -ne $ExpectedNames.Count -or
            $expected -notcontains 'owner') {
        throw "Owned state expected-name contract is invalid: $Directory"
    }
    $actual = @(Get-RemoteDirectoryNames -Directory $Directory)
    if (($actual -join "`n") -cne ($expected -join "`n")) {
        throw "Owned state cleanup refused unexpected entries directory=$Directory expected=$($expected -join ',') actual=$($actual -join ',')"
    }
    foreach ($name in $expected) {
        Assert-RemoteRegularFile -Path "$Directory/$name"
    }
    $owner = ((Invoke-Device "cat '$Directory/owner'") -join '').Trim()
    if ($owner -cne $token) {
        throw "Owned state directory owner mismatch directory=$Directory"
    }
    foreach ($name in $expected) {
        Remove-RemoteFileVerified -Path "$Directory/$name"
    }
    $removeOutput = @(Invoke-Device `
        "set -e; test -d '$Directory'; test ! -L '$Directory'; entries=`$(LC_ALL=C ls -1a '$Directory' | grep -Ev '^[.][.]?$' || true); test -z `"`$entries`"; rm -r '$Directory'; test ! -e '$Directory'; test ! -L '$Directory'; sync; echo STATE_DIR_REMOVED")
    if ($removeOutput -notcontains 'STATE_DIR_REMOVED') {
        throw "Owned state directory removal was not verified: $Directory"
    }
}

function New-LaunchPayload {
    param(
        [Parameter(Mandatory = $true)]
        [string]$RunId,

        [Parameter(Mandatory = $true)]
        [string]$LocalPath
    )

    $requestId = "bb10browser44-pgo-$token-$RunId"
    $payload = "@control`nmsg::launchApp`ndat:json:{`"dname`":`"$DName`"}`nid::$requestId`n"
    [IO.File]::WriteAllText(
        $LocalPath,
        $payload,
        [Text.Encoding]::ASCII)
}

function Invoke-ManualCheckpoint {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[a-z0-9][a-z0-9-]*$')]
        [string]$Checkpoint,

        [Parameter(Mandatory = $true)]
        [string]$Instruction
    )

    [void](Assert-DisplayAwake)
    $expectedAttestation = "DONE-$Checkpoint"
    $operatorAttestation = Read-Host `
        "[$($RunContext.Id) $Checkpoint] On the PHONE: $Instruction Then stop touching the phone and type $expectedAttestation"
    if ($operatorAttestation -cne $expectedAttestation) {
        throw "Manual workload checkpoint attestation mismatch checkpoint=$Checkpoint"
    }
    Capture-ProcessMaps -RunContext $RunContext `
        -Checkpoint $Checkpoint
    $RunContext['OperatorConfirmations'] =
        [int]$RunContext['OperatorConfirmations'] + 1
    $RunContext['OperatorAttestations'].Add(
        [pscustomobject][ordered]@{
            checkpoint = $Checkpoint
            expected_token = $expectedAttestation
            verified = $true
        })
}

function Invoke-UnattendedCheckpoint {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[a-z0-9][a-z0-9-]*$')]
        [string]$Checkpoint,

        [Parameter(Mandatory = $true)]
        [ValidateRange(15, 180)]
        [int]$DwellSeconds
    )

    if (-not [bool]$RunContext.StartUrlSettingsVerified -or
            -not [bool]$RunContext.NavigatorLaunchRequested) {
        throw "Unattended launch evidence is incomplete run=$($RunContext.Id)"
    }
    if ([string]::IsNullOrEmpty(
            "$($RunContext.FixedCoreProcessCanonical)") -or
            @($RunContext.FixedCoreProcesses).Count -ne 3) {
        throw "Unattended fixed process identity is absent run=$($RunContext.Id)"
    }

    $sampleIntervalMilliseconds = 5000
    $sampleIntervalToleranceMilliseconds = 2500
    $samples =
        New-Object 'System.Collections.Generic.List[object]'
    $brightnessBefore = Assert-DisplayAwake
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $requiredSampleCount =
        [int](($DwellSeconds * 1000) /
            $sampleIntervalMilliseconds)
    for ($sampleIndex = 1;
            $sampleIndex -le $requiredSampleCount;
            $sampleIndex++) {
        $sampleTargetMilliseconds =
            [long]$sampleIndex *
                [long]$sampleIntervalMilliseconds
        $remainingMilliseconds =
            [Math]::Max(
                0,
                $sampleTargetMilliseconds -
                    [long]$watch.ElapsedMilliseconds)
        if ($remainingMilliseconds -gt 0) {
            Start-Sleep -Milliseconds (
                [int]$remainingMilliseconds)
        }
        $sampleStartedElapsedMilliseconds =
            [long]$watch.ElapsedMilliseconds
        $sampleLatenessMilliseconds =
            $sampleStartedElapsedMilliseconds -
                $sampleTargetMilliseconds
        if ($sampleLatenessMilliseconds -gt
                $sampleIntervalToleranceMilliseconds) {
            throw "Unattended sample missed its fixed start interval run=$($RunContext.Id) checkpoint=$Checkpoint target_ms=$sampleTargetMilliseconds started_ms=$sampleStartedElapsedMilliseconds tolerance_ms=$sampleIntervalToleranceMilliseconds"
        }
        $sampleBrightness = Assert-DisplayAwake
        $sampleProcesses = @(Get-CoreProcessSetSnapshot)
        $sampleCompletedElapsedMilliseconds =
            [long]$watch.ElapsedMilliseconds
        $sampleCanonical = @(
            $sampleProcesses |
                Sort-Object role, pid |
                ForEach-Object {
                    "$($_.role)|$($_.pid)|$($_.image)"
                }
        ) -join "`n"
        if ("$($RunContext.FixedCoreProcessCanonical)" -cne
                $sampleCanonical) {
            throw "Unattended core PID identity changed run=$($RunContext.Id) checkpoint=$Checkpoint expected=$($RunContext.FixedCoreProcessCanonical) actual=$sampleCanonical"
        }
        $samples.Add([pscustomobject][ordered]@{
                target_elapsed_ms =
                    $sampleTargetMilliseconds
                actual_elapsed_ms =
                    $sampleStartedElapsedMilliseconds
                capture_completed_elapsed_ms =
                    $sampleCompletedElapsedMilliseconds
                capture_duration_ms =
                    $sampleCompletedElapsedMilliseconds -
                        $sampleStartedElapsedMilliseconds
                lateness_ms =
                    $sampleLatenessMilliseconds
                display_brightness = $sampleBrightness
                display_awake = [bool]($sampleBrightness -gt 0.0)
                fixed_core_identity_verified = $true
                core_processes = @($sampleProcesses)
            })
    }
    $watch.Stop()

    $actualDwellMilliseconds = [long]$watch.ElapsedMilliseconds
    if ($actualDwellMilliseconds -lt ([long]$DwellSeconds * 1000)) {
        throw "Unattended dwell window was short run=$($RunContext.Id) checkpoint=$Checkpoint actual_ms=$actualDwellMilliseconds requested_seconds=$DwellSeconds"
    }
    if ($samples.Count -ne $requiredSampleCount) {
        throw "Unattended sampling window is incomplete run=$($RunContext.Id) checkpoint=$Checkpoint actual=$($samples.Count) expected=$requiredSampleCount"
    }
    Capture-ProcessMaps -RunContext $RunContext `
        -Checkpoint $Checkpoint
    $brightnessAfter = Assert-DisplayAwake
    $startMapRecords = @($RunContext.MapRecords | Where-Object {
            $_.checkpoint -ceq 'launch-ready' -and
            $_.role -in @('ui', 'web', 'network')
        })
    $endMapRecords = @($RunContext.MapRecords | Where-Object {
            $_.checkpoint -ceq $Checkpoint -and
            $_.role -in @('ui', 'web', 'network')
        })
    $engineMappedAtStartAndEnd =
        $startMapRecords.Count -eq 3 -and
        $endMapRecords.Count -eq 3 -and
        @(@($startMapRecords) + @($endMapRecords) | Where-Object {
                -not $_.engine_mapped
            }).Count -eq 0
    if (-not $engineMappedAtStartAndEnd) {
        throw "Unattended engine map evidence is incomplete run=$($RunContext.Id) checkpoint=$Checkpoint"
    }
    $fixtureDeadlineWindowCovered =
        [bool]($RunContext.Site -cne 'local-core' -or
            $actualDwellMilliseconds -ge 12000)
    $RunContext['AutomaticCheckpointCount'] =
        [int]$RunContext['AutomaticCheckpointCount'] + 1
    $evidence = [pscustomobject][ordered]@{
        checkpoint = $Checkpoint
        requested_dwell_seconds = $DwellSeconds
        actual_dwell_ms = $actualDwellMilliseconds
        sample_interval_ms = $sampleIntervalMilliseconds
        sample_interval_tolerance_ms =
            $sampleIntervalToleranceMilliseconds
        sample_count = $samples.Count
        samples = $samples.ToArray()
        start_url_settings_verified = $true
        navigator_launch_requested = $true
        display_awake_before = [bool]($brightnessBefore -gt 0.0)
        display_awake_after = [bool]($brightnessAfter -gt 0.0)
        display_brightness_before = $brightnessBefore
        display_brightness_after = $brightnessAfter
        display_awake_all_samples = $true
        fixed_core_identity_all_samples = $true
        engine_mapped_at_start_and_end =
            $engineMappedAtStartAndEnd
        navigation_completion_verified = $false
        dom_completion_verified = $false
        operator_interaction_requested = $false
        collector_input_injected = $false
        physical_user_interaction_observed = 'not-monitored'
    }
    if ($RunContext.Site -ceq 'local-core') {
        $evidence | Add-Member -NotePropertyName `
            fixture_auto_deadline_ms -NotePropertyValue 12000
        $evidence | Add-Member -NotePropertyName `
            fixture_deadline_window_covered `
            -NotePropertyValue $fixtureDeadlineWindowCovered
        $evidence | Add-Member -NotePropertyName `
            fixture_dom_completion_observed `
            -NotePropertyValue $false
    }
    $RunContext['UnattendedLoadEvidence'] = $evidence
}

function New-Workloads {
    if ($unattendedLoadOnly) {
        if ($BuildFlavor -eq 'Debug') {
            return @(
                [pscustomobject][ordered]@{
                    Id = 'r01-debug-load-local-core-smoke'
                    WorkloadId =
                        'debug-load-local-core-flush-smoke'
                    Site = 'local-core'
                    Url = $localFixtureUrl
                    MergeCandidate = $false
                    MergeWeight = 0
                    UnattendedDwellSeconds = 30
                    Instructions = @(
                        [pscustomobject]@{
                            Checkpoint =
                                'local-core-unattended-load-smoke'
                            Text =
                                'Timed local fixture load only; no operator action or DOM completion claim.'
                        }
                    )
                }
            )
        }

        return @(
            [pscustomobject][ordered]@{
                Id = 'r01-release-load-local-core'
                WorkloadId =
                    'release-load-local-core-js-dom-css-layout-raf'
                Site = 'local-core'
                Url = $localFixtureUrl
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 30
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint =
                            'local-core-unattended-load'
                        Text =
                            'Timed local fixture load only; no operator action or DOM completion claim.'
                    }
                )
            },
            [pscustomobject][ordered]@{
                Id = 'r02-release-load-naver'
                WorkloadId =
                    'release-load-naver-navigation'
                Site = 'naver'
                Url = 'https://m.naver.com/'
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 90
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint = 'naver-unattended-load'
                        Text =
                            'Timed Naver start-page load only; no navigation completion claim.'
                    }
                )
            },
            [pscustomobject][ordered]@{
                Id = 'r03-release-load-wikipedia'
                WorkloadId =
                    'release-load-wikipedia-content'
                Site = 'wikipedia'
                Url =
                    'https://en.m.wikipedia.org/wiki/Web_browser'
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 90
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint =
                            'wikipedia-unattended-load'
                        Text =
                            'Timed Wikipedia article load only; no navigation completion claim.'
                    }
                )
            },
            [pscustomobject][ordered]@{
                Id = 'r04-release-load-youtube'
                WorkloadId =
                    'release-load-youtube-list'
                Site = 'youtube-list'
                Url = 'https://m.youtube.com/'
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 120
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint =
                            'youtube-unattended-load'
                        Text =
                            'Timed YouTube list load only; playback and navigation completion are not claimed.'
                    }
                )
            },
            [pscustomobject][ordered]@{
                Id = 'r05-release-load-telegram'
                WorkloadId =
                    'release-load-telegram-webapp'
                Site = 'telegram'
                Url = 'https://web.telegram.org/k/'
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 150
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint =
                            'telegram-unattended-load'
                        Text =
                            'Timed Telegram web-app load only; session navigation is not claimed.'
                    }
                )
            },
            [pscustomobject][ordered]@{
                Id = 'r06-release-load-slack'
                WorkloadId =
                    'release-load-slack-webapp'
                Site = 'slack'
                Url = 'https://app.slack.com/client/'
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 180
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint = 'slack-unattended-load'
                        Text =
                            'Timed Slack web-app load only; session navigation is not claimed.'
                    }
                )
            },
            [pscustomobject][ordered]@{
                Id = 'r07-release-load-daum'
                WorkloadId =
                    'release-load-daum-navigation'
                Site = 'daum'
                Url = 'https://m.daum.net/'
                MergeCandidate = $true
                MergeWeight = 1
                UnattendedDwellSeconds = 90
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint = 'daum-unattended-load'
                        Text =
                            'Timed Daum start-page load only; no navigation completion claim.'
                    }
                )
            }
        )
    }

    $typingPhrase =
        'bb10 pgo typing 0123456789 abcdefghijklmnopqrstuvwxyz'
    if ($BuildFlavor -eq 'Debug') {
        return @(
            [pscustomobject][ordered]@{
                Id = 'r01-debug-local-core-smoke'
                WorkloadId = 'debug-local-core-flush-smoke'
                Site = 'local-core'
                Url = $localFixtureUrl
                MergeCandidate = $false
                MergeWeight = 0
                Instructions = @(
                    [pscustomobject]@{
                        Checkpoint = 'local-core-smoke'
                        Text = "Wait for WPE2444_PGO_GENERAL_CORE_COMPLETE. The page itself runs synthetic focus/input/change during rAF; then physically type exactly: $typingPhrase . Scroll both lists. This is flush smoke only."
                    }
                )
            }
        )
    }

    return @(
        [pscustomobject][ordered]@{
            Id = 'r01-release-local-core'
            WorkloadId =
                'release-local-core-js-dom-css-layout-input-raf'
            Site = 'local-core'
            Url = $localFixtureUrl
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'local-core-general-workload'
                    Text = "Wait for WPE2444_PGO_GENERAL_CORE_COMPLETE and confirm the status reports DOM, query, layout, frame, microtask, synthetic-editing, and final Worker completion. Scroll the generated card/list panels several times. Then physically type this non-sensitive phrase into the input, textarea, and contenteditable fields: $typingPhrase . Select and delete part of it once."
                }
            )
        },
        [pscustomobject][ordered]@{
            Id = 'r02-release-naver'
            WorkloadId = 'release-naver-general-navigation'
            Site = 'naver'
            Url = 'https://m.naver.com/'
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'naver-general-workload'
                    Text = "Wait for Naver home to settle, reload it once, open one ordinary content page, and make five full-screen scrolls. Focus Naver search, physically type: $typingPhrase . Submit once and scroll the result list. Do not type private text."
                }
            )
        },
        [pscustomobject][ordered]@{
            Id = 'r03-release-wikipedia'
            WorkloadId = 'release-wikipedia-content-navigation'
            Site = 'wikipedia'
            Url = 'https://en.m.wikipedia.org/wiki/Web_browser'
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'wikipedia-general-workload'
                    Text = "Wait for the article to settle, follow two internal article links, go back, and scroll long text/image sections. Open Wikipedia search, physically type this non-sensitive phrase, inspect results, and return without editing content: $typingPhrase"
                }
            )
        },
        [pscustomobject][ordered]@{
            Id = 'r04-release-youtube-list'
            WorkloadId = 'release-youtube-list-input'
            Site = 'youtube-list'
            Url = 'https://m.youtube.com/'
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'youtube-list-general-workload'
                    Text = "Wait for the mobile YouTube home/list UI, scroll five full screens, open search, physically type: $typingPhrase , and inspect/open only list/results UI. Video playback is not required."
                }
            )
        },
        [pscustomobject][ordered]@{
            Id = 'r05-release-telegram'
            WorkloadId = 'release-telegram-webapp-input'
            Site = 'telegram'
            Url = 'https://web.telegram.org/k/'
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'telegram-general-workload'
                    Text = "Allow the existing Telegram session to load, open one existing chat, and scroll the chat list/history. Use a Telegram search field, physically type: $typingPhrase , then delete it. Do not press Enter or send anything."
                }
            )
        },
        [pscustomobject][ordered]@{
            Id = 'r06-release-slack'
            WorkloadId = 'release-slack-webapp-input'
            Site = 'slack'
            Url = 'https://app.slack.com/client/'
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'slack-general-workload'
                    Text = "Allow 100 to 120 seconds for Slack to warm, open two existing channels, and scroll their lists. Use Slack search, physically type: $typingPhrase , then delete it. Do not press Enter or send anything."
                }
            )
        },
        [pscustomobject][ordered]@{
            Id = 'r07-release-daum'
            WorkloadId = 'release-daum-general-navigation'
            Site = 'daum'
            Url = 'https://m.daum.net/'
            MergeCandidate = $true
            MergeWeight = 1
            Instructions = @(
                [pscustomobject]@{
                    Checkpoint = 'daum-general-workload'
                    Text = "Wait for Daum mobile home to settle, reload it once, open two ordinary content pages, go back, and scroll their lists/articles. Focus Daum search, physically type: $typingPhrase . Submit once and scroll the result list. Do not type private text."
                }
            )
        }
    )
}

$sourceBar = Resolve-ProjectRelativeFile `
    -RelativePath $BarRel -Label 'BAR'
$sourceProvenancePath = Resolve-ProjectRelativeFile `
    -RelativePath $ProvenanceRel -Label 'BAR provenance'
$sourceWinnerSettings = Resolve-ProjectRelativeFile `
    -RelativePath $WinnerSettingsRel -Label 'Winner settings'
$collectorPath = (Resolve-Path -LiteralPath $PSCommandPath).Path
$collectorSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $collectorPath).Hash.ToLowerInvariant()
if ($collectorSha256 -notmatch '^[0-9a-f]{64}$') {
    throw "Collector SHA-256 is invalid: $collectorSha256"
}

foreach ($required in @(
    $plink,
    $pscp,
    $KeyPath,
    $DockerPath
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required Windows/device tool is missing: $required"
    }
}
if ($resumeDebug) {
    if (-not (Test-Path -LiteralPath $work -PathType Container) -or
            -not (Test-Path -LiteralPath $runsLocal `
                -PathType Container)) {
        throw "Debug recovery result directory is missing: $work"
    }
    foreach ($terminalManifest in @(
        $finalManifestPath,
        $failureManifestPath
    )) {
        if (Test-Path -LiteralPath $terminalManifest) {
            throw "Debug recovery refuses a terminal collector result: $terminalManifest"
        }
    }
    foreach ($frozenInput in @(
        $frozenBar,
        $frozenProvenancePath,
        $frozenWinnerSettings
    )) {
        if (-not (Test-Path -LiteralPath $frozenInput `
                -PathType Leaf)) {
            throw "Debug recovery frozen input is missing: $frozenInput"
        }
    }
}
else {
    if (Test-Path -LiteralPath $work) {
        throw "Fresh result directory already exists: $work"
    }
    New-Item -ItemType Directory -Path $work | Out-Null
    New-Item -ItemType Directory -Path $runsLocal | Out-Null
    Copy-Item -LiteralPath $sourceBar -Destination $frozenBar
    Copy-Item -LiteralPath $sourceProvenancePath `
        -Destination $frozenProvenancePath
    Copy-Item -LiteralPath $sourceWinnerSettings `
        -Destination $frozenWinnerSettings
}
$bar = $frozenBar
$provenancePath = $frozenProvenancePath
$winnerSettings = $frozenWinnerSettings

$expected = [ordered]@{
    provenance = Normalize-Sha256 $ExpectedProvenanceSha256
    bar = Normalize-Sha256 $ExpectedBarSha256
    entry = Normalize-Sha256 $ExpectedInstalledEntrySha256
    engine = Normalize-Sha256 $ExpectedInstalledEngineSha256
    settings = Normalize-Sha256 $ExpectedInstalledSettingsSha256
    winner_settings = Normalize-Sha256 $ExpectedWinnerSettingsSha256
    profile_runtime = Normalize-Sha256 $ExpectedProfileRuntimeSha256
}
$actualProvenanceHash = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $provenancePath).Hash.ToLowerInvariant()
$actualBarHash = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $bar).Hash.ToLowerInvariant()
$actualWinnerSettingsHash = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $winnerSettings).Hash.ToLowerInvariant()
if ($actualProvenanceHash -ne $expected.provenance) {
    throw "Provenance SHA mismatch actual=$actualProvenanceHash expected=$($expected.provenance)"
}
if ($actualBarHash -ne $expected.bar) {
    throw "BAR SHA mismatch actual=$actualBarHash expected=$($expected.bar)"
}
if ($actualWinnerSettingsHash -ne $expected.winner_settings) {
    throw "Winner settings SHA mismatch actual=$actualWinnerSettingsHash expected=$($expected.winner_settings)"
}
$localFixtureEvidence = Get-BarAssetEvidence -BarPath $bar `
    -ExpectedEntryPath $localFixtureBarPath
$localFixtureSha256 = "$($localFixtureEvidence.sha256)"
if ($localFixtureSha256 -notmatch '^[0-9a-f]{64}$') {
    throw "Packaged local fixture SHA-256 is invalid: $localFixtureSha256"
}

$provenance = Get-Content -LiteralPath $provenancePath -Raw |
    ConvertFrom-Json
$requireE2 = Get-RequiredProperty `
    -Object $provenance -Name 'require_e2_pgo_generate'
$requireE3 = Get-RequiredProperty `
    -Object $provenance -Name 'require_e3_pgo_use'
if ($requireE2 -isnot [bool] -or $requireE2 -ne $true) {
    throw 'PGO collector requires require_e2_pgo_generate=true'
}
if ($requireE3 -isnot [bool] -or $requireE3 -ne $false) {
    throw 'PGO collector requires require_e3_pgo_use=false'
}
if ("$(Get-RequiredProperty -Object $provenance -Name 'pgo_stage')" -cne
        'e2-generate') {
    throw 'PGO collector requires pgo_stage=e2-generate'
}
if ("$(Get-RequiredProperty -Object $provenance -Name 'pgo_mode')" -cne
        'generate') {
    throw 'PGO collector requires pgo_mode=generate'
}
if ("$(Get-RequiredProperty -Object $provenance -Name 'pgo_session')" -cne
        $PgoSession) {
    throw 'PGO session does not match provenance'
}
if ("$(Get-RequiredProperty -Object $provenance -Name 'pgo_profile_pattern')" -cne
        $pgoProfilePattern) {
    throw "PGO profile pattern mismatch expected=$pgoProfilePattern"
}
if ("$(Get-RequiredProperty -Object $provenance -Name 'pgo_profile_file')" -cne
        $expectedProfileFile) {
    throw "PGO profile file mismatch expected=$expectedProfileFile"
}
if ("$(Get-RequiredProperty -Object $provenance -Name 'build_flavor')" -cne
        $BuildFlavor) {
    throw "Build flavor does not match provenance: $BuildFlavor"
}
if ([int](Get-RequiredProperty -Object $provenance -Name 'build_id') -ne
        $ExpectedBuildId) {
    throw "Build id does not match provenance: $ExpectedBuildId"
}
$pgoAllocatorPolicy =
    "$(Get-RequiredProperty -Object $provenance -Name 'pgo_allocator_policy')"
if ($pgoAllocatorPolicy -cne 'system') {
    throw "PGO collector requires the system allocator: $pgoAllocatorPolicy"
}
$runtimeAppVersion =
    "$(Get-RequiredProperty -Object $provenance -Name 'runtime_app_version')"
if ($runtimeAppVersion -cne 'b141-e1-runtime-r1') {
    throw "PGO collector runtime app version mismatch: $runtimeAppVersion"
}
$packageProfile =
    "$(Get-RequiredProperty -Object $provenance -Name 'package_profile')"
$expectedPackageProfile = "b$ExpectedBuildId-e2-pgo-generate-r4"
if ($packageProfile -cne $expectedPackageProfile) {
    throw "PGO collector package profile mismatch actual=$packageProfile expected=$expectedPackageProfile"
}

$provenanceHashes = [ordered]@{
    bar = Normalize-Sha256 "$(Get-RequiredProperty -Object $provenance -Name 'bar_sha256')"
    entry = Normalize-Sha256 "$(Get-RequiredProperty -Object $provenance -Name 'entry_sha256')"
    engine = Normalize-Sha256 "$(Get-RequiredProperty -Object $provenance -Name 'engine_sha256')"
    settings = Normalize-Sha256 "$(Get-RequiredProperty -Object $provenance -Name 'settings_sha256')"
    profile_runtime = Normalize-Sha256 "$(Get-RequiredProperty -Object $provenance -Name 'profile_runtime_sha256')"
}
foreach ($name in $provenanceHashes.Keys) {
    if ($provenanceHashes[$name] -ne $expected[$name]) {
        throw "Provenance/external SHA mismatch component=$name provenance=$($provenanceHashes[$name]) expected=$($expected[$name])"
    }
}

$parentE1GitHead =
    "$(Get-RequiredProperty -Object $provenance -Name 'parent_e1_git_head')"
if ($parentE1GitHead -cnotmatch '^[0-9a-f]{40}$') {
    throw "Invalid canonical parent_e1_git_head: $parentE1GitHead"
}
$parentE1WebKitSha256 = Normalize-Sha256 `
    "$(Get-RequiredProperty -Object $provenance -Name 'parent_e1_webkit_sha256')"
$packageDescriptorSha256 = Normalize-Sha256 `
    "$(Get-RequiredProperty -Object $provenance -Name 'package_descriptor_sha256')"
$packageDescriptorName =
    "$(Get-RequiredProperty -Object $provenance -Name 'package_descriptor_name')"
if ($packageDescriptorName -notmatch
        '^\.descriptor-[A-Za-z0-9_.-]+\.xml$') {
    throw "Unsafe package descriptor name in provenance: $packageDescriptorName"
}
$packageDescriptorEntryPath = "native/$packageDescriptorName"
$provenanceDescriptorEntry =
    "$(Get-RequiredProperty -Object $provenance -Name 'package_descriptor_entry')"
if ($provenanceDescriptorEntry -cne $packageDescriptorEntryPath) {
    throw "Package descriptor entry/name mismatch entry=$provenanceDescriptorEntry name=$packageDescriptorName"
}
$installedDescriptor = "$installedNative/$packageDescriptorName"

$stageEvidence = [ordered]@{
    active_manifest = [ordered]@{
        name_field = 'pgo_stage_manifest'
        hash_field = 'pgo_stage_manifest_sha256'
        expected_name =
            'E2_PGO_NETWORK_DUMP_V2_REPAIR_MANIFEST.txt'
        expected_sha256 = $expectedE2RepairManifestSha256
    }
    active_artifact_gate = [ordered]@{
        name_field = 'pgo_stage_artifact_gate'
        hash_field = 'pgo_stage_artifact_gate_sha256'
        expected_name =
            'E2_PGO_NETWORK_DUMP_V2_REPAIR_GATE.txt'
        expected_sha256 = $expectedE2RepairArtifactGateSha256
    }
    active_install_hash_manifest = [ordered]@{
        name_field = 'pgo_stage_library_hash_manifest'
        hash_field = 'pgo_stage_library_hash_manifest_sha256'
        expected_name =
            'E2_PGO_NETWORK_DUMP_V2_REPAIR_INSTALL_SHA256.txt'
        expected_sha256 = $expectedE2RepairInstallHashSha256
    }
    staged_hash_manifest = [ordered]@{
        name_field = 'pgo_stage_staged_hash_manifest'
        hash_field = 'pgo_stage_staged_hash_manifest_sha256'
        expected_name = 'e2-pgo-generate-staged-sha256.txt'
    }
    repair_complete = [ordered]@{
        name_field = 'e2_repair_complete'
        hash_field = 'e2_repair_complete_sha256'
        expected_name =
            'E2_PGO_NETWORK_DUMP_V2_REPAIR_COMPLETE.txt'
        expected_sha256 = $expectedE2RepairCompleteSha256
    }
    repair_build_checkpoint = [ordered]@{
        hash_field = 'e2_repair_build_checkpoint_sha256'
        expected_name =
            'E2_PGO_NETWORK_DUMP_V2_REPAIR_BUILD_CHECKPOINT.txt'
        expected_sha256 =
            $expectedE2RepairBuildCheckpointSha256
    }
    parent_r3_index = [ordered]@{
        name_field = 'e2_repair_parent_r3_evidence_index'
        hash_field =
            'e2_repair_parent_r3_evidence_index_sha256'
        expected_name =
            'parent-r3/PARENT_R3_EVIDENCE_SHA256.txt'
        expected_sha256 =
            $expectedE2ParentR3EvidenceIndexSha256
    }
    parent_r3_manifest = [ordered]@{
        name_field = 'e2_parent_r3_build_manifest'
        hash_field = 'e2_parent_r3_build_manifest_sha256'
        expected_name =
            'parent-r3/E2_PGO_GENERATE_BUILD_MANIFEST.txt'
        expected_sha256 = $expectedE2ParentR3ManifestSha256
    }
    parent_r3_artifact_gate = [ordered]@{
        name_field = 'e2_parent_r3_artifact_gate'
        hash_field = 'e2_parent_r3_artifact_gate_sha256'
        expected_name =
            'parent-r3/E2_PGO_GENERATE_ARTIFACT_GATE.txt'
        expected_sha256 =
            $expectedE2ParentR3ArtifactGateSha256
    }
    parent_r3_complete = [ordered]@{
        name_field = 'e2_parent_r3_complete'
        hash_field = 'e2_parent_r3_complete_sha256'
        expected_name =
            'parent-r3/E2_PGO_GENERATE_COMPLETE.txt'
        expected_sha256 = $expectedE2ParentR3CompleteSha256
    }
    parent_r3_postbuild = [ordered]@{
        name_field = 'e2_parent_r3_postbuild'
        hash_field = 'e2_parent_r3_postbuild_sha256'
        expected_name =
            'parent-r3/E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt'
        expected_sha256 = $expectedE2ParentR3PostbuildSha256
    }
    parent_r3_library_hash_manifest = [ordered]@{
        name_field = 'e2_parent_r3_library_hash_manifest'
        hash_field =
            'e2_parent_r3_library_hash_manifest_sha256'
        expected_name =
            'parent-r3/e2-pgo-generate-library-sha256.txt'
        expected_sha256 =
            $expectedE2ParentR3LibraryHashSha256
    }
    parent_r3_tools_hash_manifest = [ordered]@{
        name_field = 'e2_parent_r3_tools_hash_manifest'
        hash_field =
            'e2_parent_r3_tools_hash_manifest_sha256'
        expected_name =
            'parent-r3/e2-pgo-generate-tools-sha256.txt'
        expected_sha256 = $expectedE2ParentR3ToolsHashSha256
    }
    parent_r3_allocator_evidence = [ordered]@{
        name_field = 'pgo_allocator_evidence'
        hash_field = 'pgo_allocator_evidence_sha256'
        expected_name =
            'parent-r3/PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
        expected_sha256 =
            $expectedE2ParentR3AllocatorEvidenceSha256
    }
}
foreach ($component in $stageEvidence.Keys) {
    $contract = $stageEvidence[$component]
    $actualName = if ($contract.Contains('name_field')) {
        "$(
            Get-RequiredProperty -Object $provenance `
                -Name $contract.name_field
        )"
    }
    else {
        "$($contract.expected_name)"
    }
    if ($actualName -cne $contract.expected_name) {
        throw "Invalid E2 stage evidence name component=$component actual=$actualName expected=$($contract.expected_name)"
    }
    $contract['name'] = $actualName
    $contract['sha256'] = Normalize-Sha256 "$(
        Get-RequiredProperty -Object $provenance -Name $contract.hash_field
    )"
    if ($contract.Contains('expected_sha256') -and
            $contract.sha256 -cne $contract.expected_sha256) {
        throw "Pinned E2 evidence SHA mismatch component=$component actual=$($contract.sha256) expected=$($contract.expected_sha256)"
    }
}
$pgoStageSourceEngineSha256 = Normalize-Sha256 "$(
    Get-RequiredProperty -Object $provenance `
        -Name 'pgo_stage_source_engine_sha256'
)"
$pgoStageStagedEngineSha256 = Normalize-Sha256 "$(
        Get-RequiredProperty -Object $provenance `
        -Name 'pgo_stage_staged_engine_sha256'
)"
$requiredLiteralProvenance = @(
    [pscustomobject]@{
        Name = 'pgo_active_authority'
        Value = $expectedE2RepairAuthority
    },
    [pscustomobject]@{
        Name = 'e2_repair_profile'
        Value = $expectedE2RepairProfile
    },
    [pscustomobject]@{
        Name = 'e2_repair_engine_recompiled'
        Value = '1'
    },
    [pscustomobject]@{
        Name = 'e2_repair_engine_relinked'
        Value = '1'
    },
    [pscustomobject]@{
        Name = 'e2_repair_explicit_profile_dump'
        Value = $expectedE2RepairExplicitDump
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_evidence_role'
        Value = 'lineage-only'
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_profile'
        Value = $expectedE2ParentR3Profile
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_component_hash_policy'
        Value = 'match-parent-engine'
    },
    [pscustomobject]@{
        Name = 'pgo_allocator_evidence_role'
        Value = 'parent-r3-lineage-only'
    },
    [pscustomobject]@{
        Name = 'pgo_stage_tools_hash_manifest'
        Value = 'none'
    },
    [pscustomobject]@{
        Name = 'pgo_stage_tools_hash_manifest_sha256'
        Value = 'none'
    },
    [pscustomobject]@{
        Name = 'e2_postbuild_finalization_manifest'
        Value = 'none'
    },
    [pscustomobject]@{
        Name = 'e2_postbuild_finalization_manifest_sha256'
        Value = 'none'
    },
    [pscustomobject]@{
        Name = 'pgo_engine_recompiled_during_finalization'
        Value = 'none'
    }
)
foreach ($literalContract in $requiredLiteralProvenance) {
    $actualLiteral = "$(
        Get-RequiredProperty -Object $provenance `
            -Name $literalContract.Name
    )"
    if ($actualLiteral -cne "$($literalContract.Value)") {
        throw "E2 r4 provenance mismatch field=$($literalContract.Name) actual=$actualLiteral expected=$($literalContract.Value)"
    }
}
$requiredShaProvenance = @(
    [pscustomobject]@{
        Name = 'e2_repair_source_tree_sha256'
        Value = $expectedE2RepairSourceTreeSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_build_checkpoint_sha256'
        Value = $expectedE2RepairBuildCheckpointSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_active_engine_sha256'
        Value = $expectedE2RepairEngineSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_active_web_process_sha256'
        Value = $expectedE2RepairWebProcessSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_active_network_process_sha256'
        Value = $expectedE2RepairNetworkProcessSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_active_injected_bundle_sha256'
        Value = $expectedE2RepairInjectedBundleSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_tool_git_head'
        Value = $expectedE2RepairToolGitHead
        Length = 40
    },
    [pscustomobject]@{
        Name = 'e2_repair_tool_tree'
        Value = $expectedE2RepairToolTree
        Length = 40
    },
    [pscustomobject]@{
        Name = 'e2_repair_tool_bundle_sha256'
        Value = $expectedE2RepairToolBundleSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_tool_archive_sha256'
        Value = $expectedE2RepairToolArchiveSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_volume_owner'
        Value = $expectedE2RepairVolumeOwner
        Length = 32
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_volume_owner'
        Value = $expectedE2ParentR3VolumeOwner
        Length = 32
    },
    [pscustomobject]@{
        Name = 'e2_repair_shell_sha256'
        Value = $expectedE2RepairShellSha256
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_engine_sha256'
        Value = $expectedE2ParentR3EngineSha256
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_web_process_sha256'
        Value = $expectedE2ParentR3WebProcessSha256
    },
    [pscustomobject]@{
        Name = 'e2_parent_r3_network_process_sha256'
        Value = $expectedE2ParentR3NetworkProcessSha256
    },
    [pscustomobject]@{
        Name = 'e2_repair_parent_r3_archive_tree_sha256'
        Value = $expectedE2ParentR3ArchiveTreeSha256
    }
)
foreach ($shaContract in $requiredShaProvenance) {
    $actualSha = "$(
        Get-RequiredProperty -Object $provenance `
            -Name $shaContract.Name
    )"
    $expectedLength = if (
        $null -ne $shaContract.PSObject.Properties['Length']
    ) {
        [int]$shaContract.Length
    }
    else {
        64
    }
    if ($actualSha -cnotmatch "^[0-9a-f]{$expectedLength}$" -or
            $actualSha -cne "$($shaContract.Value)") {
        throw "Pinned E2 identity mismatch field=$($shaContract.Name) actual=$actualSha expected=$($shaContract.Value)"
    }
}
$parentArchiveEntryCountText =
    "$(Get-RequiredProperty -Object $provenance `
        -Name 'e2_repair_parent_r3_archive_entry_count')"
$parentArchiveEntryCount = [int64]0
if (-not [int64]::TryParse(
        $parentArchiveEntryCountText,
        [ref]$parentArchiveEntryCount) -or
        $parentArchiveEntryCount -ne
            $expectedE2ParentR3ArchiveEntryCount) {
    throw "Pinned E2 parent-r3 archive count mismatch: $parentArchiveEntryCountText"
}
$e2RepairToolGitHead = $expectedE2RepairToolGitHead
$e2RepairToolTree = $expectedE2RepairToolTree
$e2RepairToolBundleSha256 =
    $expectedE2RepairToolBundleSha256
$e2RepairToolArchiveSha256 =
    $expectedE2RepairToolArchiveSha256
$e2RepairEngineRecompiled = [int64]1
$e2RepairEngineRelinked = [int64]1
if ($pgoStageSourceEngineSha256 -cne
        $expectedE2RepairEngineSha256 -or
        $pgoStageStagedEngineSha256 -cne
            $expectedE2RepairStagedEngineSha256 -or
        $expected.engine -cne $expectedE2RepairStagedEngineSha256) {
    throw "Packaged r4 active/staged engine mismatch active=$pgoStageSourceEngineSha256 staged=$pgoStageStagedEngineSha256 installed_expected=$($expected.engine)"
}
$packagedDescriptorVerified = $false
$installedDescriptorVerified = $false
$barDescriptorText = Get-BarDescriptorText -BarPath $bar `
    -ExpectedEntryPath $packageDescriptorEntryPath
Assert-E2Descriptor -DescriptorText $barDescriptorText `
    -Label 'Packaged BAR descriptor'

$frozenWinnerSettingsHash = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $frozenWinnerSettings).Hash.ToLowerInvariant()
if ($frozenWinnerSettingsHash -ne $expected.winner_settings) {
    throw "Frozen winner settings SHA mismatch actual=$frozenWinnerSettingsHash expected=$($expected.winner_settings)"
}
[IO.File]::WriteAllText(
    $packagedDescriptorLocal,
    $barDescriptorText,
    $utf8NoBom)
$packagedDescriptorHash = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $packagedDescriptorLocal).Hash.ToLowerInvariant()
if ($packagedDescriptorHash -ne $packageDescriptorSha256) {
    throw "Packaged descriptor SHA mismatch actual=$packagedDescriptorHash expected=$packageDescriptorSha256"
}
$packagedDescriptorVerified = $true

$windowsFreeBefore = Assert-WindowsFreeSpace -Path $work
$workloads = @(New-Workloads)
if ($BuildFlavor -eq 'Release') {
    $expectedReleaseRuns = if ($unattendedLoadOnly) {
        @(
            [pscustomobject]@{
                Id = 'r01-release-load-local-core'
                WorkloadId =
                    'release-load-local-core-js-dom-css-layout-raf'
                Site = 'local-core'
                Url = $localFixtureUrl
                UnattendedDwellSeconds = 30
            },
            [pscustomobject]@{
                Id = 'r02-release-load-naver'
                WorkloadId = 'release-load-naver-navigation'
                Site = 'naver'
                Url = 'https://m.naver.com/'
                UnattendedDwellSeconds = 90
            },
            [pscustomobject]@{
                Id = 'r03-release-load-wikipedia'
                WorkloadId = 'release-load-wikipedia-content'
                Site = 'wikipedia'
                Url =
                    'https://en.m.wikipedia.org/wiki/Web_browser'
                UnattendedDwellSeconds = 90
            },
            [pscustomobject]@{
                Id = 'r04-release-load-youtube'
                WorkloadId = 'release-load-youtube-list'
                Site = 'youtube-list'
                Url = 'https://m.youtube.com/'
                UnattendedDwellSeconds = 120
            },
            [pscustomobject]@{
                Id = 'r05-release-load-telegram'
                WorkloadId = 'release-load-telegram-webapp'
                Site = 'telegram'
                Url = 'https://web.telegram.org/k/'
                UnattendedDwellSeconds = 150
            },
            [pscustomobject]@{
                Id = 'r06-release-load-slack'
                WorkloadId = 'release-load-slack-webapp'
                Site = 'slack'
                Url = 'https://app.slack.com/client/'
                UnattendedDwellSeconds = 180
            },
            [pscustomobject]@{
                Id = 'r07-release-load-daum'
                WorkloadId = 'release-load-daum-navigation'
                Site = 'daum'
                Url = 'https://m.daum.net/'
                UnattendedDwellSeconds = 90
            }
        )
    }
    else {
        @(
            [pscustomobject]@{
                Id = 'r01-release-local-core'
                WorkloadId =
                    'release-local-core-js-dom-css-layout-input-raf'
                Site = 'local-core'
                Url = $localFixtureUrl
            },
            [pscustomobject]@{
                Id = 'r02-release-naver'
                WorkloadId = 'release-naver-general-navigation'
                Site = 'naver'
                Url = 'https://m.naver.com/'
            },
            [pscustomobject]@{
                Id = 'r03-release-wikipedia'
                WorkloadId =
                    'release-wikipedia-content-navigation'
                Site = 'wikipedia'
                Url =
                    'https://en.m.wikipedia.org/wiki/Web_browser'
            },
            [pscustomobject]@{
                Id = 'r04-release-youtube-list'
                WorkloadId = 'release-youtube-list-input'
                Site = 'youtube-list'
                Url = 'https://m.youtube.com/'
            },
            [pscustomobject]@{
                Id = 'r05-release-telegram'
                WorkloadId = 'release-telegram-webapp-input'
                Site = 'telegram'
                Url = 'https://web.telegram.org/k/'
            },
            [pscustomobject]@{
                Id = 'r06-release-slack'
                WorkloadId = 'release-slack-webapp-input'
                Site = 'slack'
                Url = 'https://app.slack.com/client/'
            },
            [pscustomobject]@{
                Id = 'r07-release-daum'
                WorkloadId = 'release-daum-general-navigation'
                Site = 'daum'
                Url = 'https://m.daum.net/'
            }
        )
    }
    if ($workloads.Count -ne $expectedReleaseRuns.Count) {
        throw "Release workload policy must contain exactly seven runs actual=$($workloads.Count)"
    }
    for ($policyIndex = 0;
            $policyIndex -lt $expectedReleaseRuns.Count;
            $policyIndex++) {
        $actualRun = $workloads[$policyIndex]
        $expectedRun = $expectedReleaseRuns[$policyIndex]
        if ("$($actualRun.Id)" -cne "$($expectedRun.Id)" -or
                "$($actualRun.WorkloadId)" -cne
                    "$($expectedRun.WorkloadId)" -or
                "$($actualRun.Site)" -cne "$($expectedRun.Site)" -or
                "$($actualRun.Url)" -cne "$($expectedRun.Url)" -or
                ($unattendedLoadOnly -and
                    [int]$actualRun.UnattendedDwellSeconds -ne
                        [int]$expectedRun.UnattendedDwellSeconds) -or
                -not [bool]$actualRun.MergeCandidate -or
                [int]$actualRun.MergeWeight -ne 1) {
            throw "Release workload policy mismatch index=$policyIndex id=$($actualRun.Id)"
        }
        $runUri = [Uri]"$($actualRun.Url)"
        $expectedScheme = if ($actualRun.Site -ceq 'local-core') {
            'file'
        }
        else {
            'https'
        }
        if ($runUri.Scheme -cne $expectedScheme -or
                ($actualRun.Site -ceq 'local-core' -and
                    ($runUri.Host -cne '' -or
                        $runUri.AbsolutePath -cne
                            $installedLocalFixture)) -or
                ($actualRun.Site -cne 'local-core' -and
                    [string]::IsNullOrWhiteSpace($runUri.Host))) {
            throw "Release workload URL policy mismatch id=$($actualRun.Id) scheme=$($runUri.Scheme) host=$($runUri.Host) path=$($runUri.AbsolutePath)"
        }
    }
    $totalWeight = [int](($workloads |
            Measure-Object -Property MergeWeight -Sum).Sum)
    if ($totalWeight -ne 7) {
        throw "Release workload policy must have seven equal weight units actual=$totalWeight"
    }
    if ($continueRelease) {
        $expectedContinuationRunIds = @(
            $continuationAdoptedRunIds +
                $continuationNewRunIds
        )
        $activeContinuationWorkloads = @($workloads |
            Where-Object {
                "$($_.Id)" -cin
                    $expectedContinuationRunIds
            })
        $activeContinuationRunIds = @(
            $activeContinuationWorkloads |
                ForEach-Object { "$($_.Id)" }
        )
        $activeContinuationWeight = [int]((
            $activeContinuationWorkloads |
                Measure-Object -Property MergeWeight -Sum
        ).Sum)
        if (($activeContinuationRunIds -join "`n") -cne
                ($expectedContinuationRunIds -join "`n") -or
                $activeContinuationWorkloads.Count -ne 6 -or
                $activeContinuationWeight -ne 6 -or
                "$($workloads[5].Id)" -cne
                    $continuationFailedRunId) {
            throw "Pinned continuation workload scope mismatch active=$($activeContinuationRunIds -join ',') weight=$activeContinuationWeight failed_slot=$($workloads[5].Id)"
        }
    }
}
else {
    $expectedDebugRunId = if ($unattendedLoadOnly) {
        'r01-debug-load-local-core-smoke'
    }
    else {
        'r01-debug-local-core-smoke'
    }
    $expectedDebugWorkloadId = if ($unattendedLoadOnly) {
        'debug-load-local-core-flush-smoke'
    }
    else {
        'debug-local-core-flush-smoke'
    }
    if ($workloads.Count -ne 1 -or
            "$($workloads[0].Id)" -cne
                $expectedDebugRunId -or
            "$($workloads[0].WorkloadId)" -cne
                $expectedDebugWorkloadId -or
            "$($workloads[0].Site)" -cne 'local-core' -or
            "$($workloads[0].Url)" -cne $localFixtureUrl -or
            ($unattendedLoadOnly -and
                [int]$workloads[0].UnattendedDwellSeconds -ne
                    30) -or
            ([Uri]"$($workloads[0].Url)").AbsolutePath -cne
                $installedLocalFixture -or
            [bool]$workloads[0].MergeCandidate -or
            [int]$workloads[0].MergeWeight -ne 0) {
        throw 'Debug policy must contain only the zero-weight local-core flush smoke'
    }
}

$continuationImport = if ($continueRelease) {
    Import-PinnedReleaseContinuation
}
else {
    $null
}

$script:settingsWasPresent = $false
$script:snapshotCreated = $false
$script:snapshotKnobNames = @()
$script:snapshotHashes = @{}
$script:lastAppliedSettingsHash = $null
$script:settingsMutationInFlight = $false
$script:intendedSettingsHash = $null
$script:priorSettingsWasPresent = $false
$script:priorSettingsHash = $null
$script:acquisitionAttempted = $false
$script:lockAcquisitionReconciled = $false
$script:profileDirectoryCreationAttempted = $false
$script:profileDirectoryCreationState = 'not-attempted'
$script:snapshotCreationAttempted = $false
$script:snapshotCreationState = 'not-attempted'
$script:restoreStageCreationAttempted = $false
$script:restoreStageCreationState = 'not-attempted'
$script:restoreJournalCreationAttempted = $false
$script:restoreJournalCreationState = 'not-attempted'
$script:remoteTemporaryFiles =
    New-Object 'System.Collections.Generic.List[string]'
$lockHeld = $false
$deviceSessionStarted = $false
$mutationStarted = $false
$preflightLockReleased = $false
$profileDirectoryCreated = $false
$profileCollectionVerified = $false
$installedStageEvidenceVerified = $false
$restoreVerified = $false
$finalStopVerified = $false
$remoteProfileCleanupVerified = $false
$primaryError = $null
$recoveryErrors = New-Object 'System.Collections.Generic.List[string]'
$runResults = @()
if ($continueRelease) {
    $runResults = @($continuationImport.runs)
}
$deviceRunResults = @()
$storageSamples = @()
$totalProfileBytes = if ($continueRelease) {
    [long]$continuationImport.profile_bytes
}
else {
    [long]0
}
$totalProfileCount = if ($continueRelease) {
    [int]$continuationImport.profile_count
}
else {
    0
}
$normalizedProfileCount = 0
$engineLargeProfileCount = 0
$preflightBrightness = 0.0
$parentAllocatorBuildGraphSha256 = 'none'
$installedRepairHashes = [ordered]@{
    web_process = 'none'
    network_process = 'none'
    injected_bundle = 'none'
}
$installedLocalFixtureSha256 = 'none'
$installedLocalFixtureVerified = $false
$currentRunId = ''
$currentRunContext = $null
$currentRunFlushEvidence = $null
$currentRunTerminationEvidence = $null
$provisionalProfileInventory = @()
$firstRunIndex = if ($continueRelease) {
    6
}
else {
    0
}

try {
    [void](Invoke-Device 'echo DEVICE_SSH_OK; date; uname -a')
    $deviceSessionStarted = $true
    $storageSamples += Assert-DeviceStorage -Stage 'preflight'
    if ($resumeDebug) {
        $preflightBrightness = Get-DisplayBrightness
        $script:acquisitionAttempted = $true
        foreach ($lockDirectory in @(
            $remoteLock,
            $interactionAbLock
        )) {
            $lockState = Get-DeviceLockOwnershipState `
                -Directory $lockDirectory
            if ($lockState -cne 'OWNED_EXACT') {
                throw "Debug recovery lock is not owned by the recovery token path=$lockDirectory state=$lockState"
            }
        }
        $lockHeld = $true
        $script:lockAcquisitionReconciled = $true
    }
    else {
        Assert-NoSiblingBrowser
        $preflightBrightness = if ($unattendedLoadOnly) {
            Assert-DisplayAwake
        }
        else {
            Confirm-DeviceUnlocked
        }

        $script:acquisitionAttempted = $true
        Acquire-DeviceLock
        $lockHeld = $true
        $script:lockAcquisitionReconciled = $true
        [void](Assert-DisplayAwake)
        Assert-NoSiblingBrowser
    }

    $installedHashes = [ordered]@{
        entry = Get-DeviceSha256 -RemotePath $installedEntry
        engine = Get-DeviceSha256 -RemotePath $installedEngine
        settings = Get-DeviceSha256 -RemotePath $installedSettings
    }
    foreach ($name in $installedHashes.Keys) {
        if ($installedHashes[$name] -ne $expected[$name]) {
            throw "Installed SHA mismatch component=$name installed=$($installedHashes[$name]) expected=$($expected[$name])"
        }
    }
    $installedRepairHashes = [ordered]@{
        web_process =
            Get-DeviceSha256 -RemotePath $installedWebProcess
        network_process =
            Get-DeviceSha256 -RemotePath $installedNetworkProcess
        injected_bundle =
            Get-DeviceSha256 -RemotePath $installedInjectedBundle
    }
    $expectedInstalledRepairHashes = [ordered]@{
        web_process = $expectedE2RepairWebProcessSha256
        network_process = $expectedE2RepairNetworkProcessSha256
        injected_bundle = $expectedE2RepairInjectedBundleSha256
    }
    foreach ($repairComponent in $installedRepairHashes.Keys) {
        if ($installedRepairHashes[$repairComponent] -cne
                $expectedInstalledRepairHashes[$repairComponent]) {
            throw "Installed E2 r4 repair hash mismatch component=$repairComponent installed=$($installedRepairHashes[$repairComponent]) expected=$($expectedInstalledRepairHashes[$repairComponent])"
        }
    }
    $installedLocalFixtureSha256 =
        Get-DeviceSha256 -RemotePath $installedLocalFixture
    if ($installedLocalFixtureSha256 -cne $localFixtureSha256) {
        throw "Installed local fixture SHA mismatch installed=$installedLocalFixtureSha256 packaged=$localFixtureSha256"
    }
    $installedLocalFixtureVerified = $true

    Copy-FromDevice -Remote $installedDescriptor `
        -Local $installedDescriptorLocal
    $installedDescriptorText =
        [IO.File]::ReadAllText($installedDescriptorLocal)
    Assert-E2Descriptor -DescriptorText $installedDescriptorText `
        -Label 'Installed descriptor'
    $installedDescriptorHash = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $installedDescriptorLocal).Hash.ToLowerInvariant()
    if ($installedDescriptorHash -ne $packageDescriptorSha256) {
        throw "Installed descriptor SHA mismatch actual=$installedDescriptorHash expected=$packageDescriptorSha256"
    }
    $installedDescriptorVerified = $true

    New-Item -ItemType Directory -Force `
        $installedStageEvidenceLocal | Out-Null
    foreach ($component in $stageEvidence.Keys) {
        $contract = $stageEvidence[$component]
        $installedEvidence =
            "$installedNative/lib/build-provenance/$($contract.name)"
        $localEvidence = [IO.Path]::GetFullPath((Join-Path `
            $installedStageEvidenceLocal `
            $contract.name.Replace('/', '\')))
        $localEvidencePrefix =
            [IO.Path]::GetFullPath(
                $installedStageEvidenceLocal).TrimEnd('\') + '\'
        if (-not $localEvidence.StartsWith(
                $localEvidencePrefix,
                [StringComparison]::OrdinalIgnoreCase)) {
            throw "Installed evidence destination escapes the result root: $($contract.name)"
        }
        $localEvidenceParent = Split-Path -Parent $localEvidence
        New-Item -ItemType Directory -Force `
            -Path $localEvidenceParent | Out-Null
        Copy-FromDevice -Remote $installedEvidence -Local $localEvidence
        $installedEvidenceHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $localEvidence).Hash.ToLowerInvariant()
        if ($installedEvidenceHash -ne $contract.sha256) {
            throw "Installed E2 stage evidence SHA mismatch component=$component path=$installedEvidence actual=$installedEvidenceHash expected=$($contract.sha256)"
        }
        $contract['local_path'] = $localEvidence
    }

    $installedRepairManifestText = [IO.File]::ReadAllText(
        $stageEvidence.active_manifest.local_path)
    $installedRepairGateText = [IO.File]::ReadAllText(
        $stageEvidence.active_artifact_gate.local_path)
    $installedRepairCompleteText = [IO.File]::ReadAllText(
        $stageEvidence.repair_complete.local_path)
    foreach ($repairContract in @(
        [pscustomobject]@{
            Text = $installedRepairManifestText
            Label = 'Installed E2 r4 repair manifest'
            Lines = @(
                'schema=wpe2444-e2-network-dump-v2-repair-manifest-v2',
                "profile=$expectedE2RepairProfile",
                'stage=e2-generate',
                'pgo_mode=generate',
                'pgo=generate-instrumented',
                'training_only=1',
                'profile_filename_pattern=%p-%m.profraw',
                'engine_recompiled=1',
                'engine_relinked=1',
                "explicit_profile_dump=$expectedE2RepairExplicitDump",
                'allocator_policy=system',
                'mimalloc_compile_time=off',
                'canonical_parent_r3_evidence=byte-exact-preserved',
                'canonical_parent_r3_location=parent-r3',
                'canonical_parent_r3_component_hashes=lineage-only',
                'active_repair_is_old_e2_canonical=0',
                'authoritative_repair_output=artifact-install',
                'status=pass'
            )
        },
        [pscustomobject]@{
            Text = $installedRepairGateText
            Label = 'Installed E2 r4 repair gate'
            Lines = @(
                'schema=wpe2444-e2-network-dump-v2-repair-artifact-gate-v2',
                "profile=$expectedE2RepairProfile",
                'stage=e2-generate',
                'binary_validation_scope=all-shipped-elf',
                'shipped_elf_set=match-e1-and-parent-r3',
                'install_path_set=match-parent-r3',
                'allocator_policy=system',
                'mimalloc_compile_time=off',
                'canonical_parent_r3_evidence=byte-exact-preserved',
                'canonical_parent_r3_location=parent-r3',
                'canonical_parent_r3_component_hashes=lineage-only',
                'canonical_parent_r3_complete_is_provenance-only',
                'active_repair_is_old_e2_canonical=0',
                'authoritative_repair_output=artifact-install',
                'status=pass'
            )
        },
        [pscustomobject]@{
            Text = $installedRepairCompleteText
            Label = 'Installed E2 r4 repair complete'
            Lines = @(
                'schema=wpe2444-e2-network-dump-v2-repair-complete-v2',
                "profile=$expectedE2RepairProfile",
                'stage=e2-generate',
                'canonical_parent_r3_evidence=byte-exact-preserved',
                'canonical_parent_r3_location=parent-r3',
                'canonical_parent_r3_component_hashes=lineage-only',
                'canonical_parent_r3_complete_is_provenance-only',
                'active_repair_is_old_e2_canonical=0',
                'authoritative_repair_output=artifact-install',
                'status=pass'
            )
        }
    )) {
        foreach ($requiredLine in $repairContract.Lines) {
            Assert-UniqueLiteralLine `
                -Text $repairContract.Text `
                -Line $requiredLine `
                -Label $repairContract.Label
        }
    }

    foreach ($manifestIdentity in @(
        [pscustomobject]@{
            Name = 'parent_e1_git_head'
            Value = $parentE1GitHead
        },
        [pscustomobject]@{
            Name = 'parent_e1_webkit_sha256'
            Value = $parentE1WebKitSha256
        },
        [pscustomobject]@{
            Name = 'profile_runtime_sha256'
            Value = $expected.profile_runtime
        },
        [pscustomobject]@{
            Name = 'repair_tool_git_head'
            Value = $e2RepairToolGitHead
        },
        [pscustomobject]@{
            Name = 'repair_tool_tree'
            Value = $e2RepairToolTree
        },
        [pscustomobject]@{
            Name = 'repair_tool_bundle_sha256'
            Value = $e2RepairToolBundleSha256
        },
        [pscustomobject]@{
            Name = 'repair_tool_archive_sha256'
            Value = $e2RepairToolArchiveSha256
        }
    )) {
        Assert-EvidenceValue `
            -Text $installedRepairManifestText `
            -Name $manifestIdentity.Name `
            -Expected $manifestIdentity.Value `
            -Label 'Installed E2 r4 repair manifest'
    }

    Assert-EvidenceValue `
        -Text $installedRepairGateText `
        -Name 'repair_manifest_sha256' `
        -Expected $stageEvidence.active_manifest.sha256 `
        -Label 'Installed E2 r4 repair gate'
    foreach ($completeLink in @(
        [pscustomobject]@{
            Name = 'repair_manifest_sha256'
            Value = $stageEvidence.active_manifest.sha256
        },
        [pscustomobject]@{
            Name = 'repair_gate_sha256'
            Value = $stageEvidence.active_artifact_gate.sha256
        }
    )) {
        Assert-EvidenceValue `
            -Text $installedRepairCompleteText `
            -Name $completeLink.Name `
            -Expected $completeLink.Value `
            -Label 'Installed E2 r4 repair complete'
    }

    $repairCrossFields = @(
        'build_checkpoint_sha256',
        'source_tree_sha256',
        'parent_e1_git_head',
        'parent_e1_webkit_sha256',
        'parent_e1_build_manifest_sha256',
        'parent_e1_artifact_gate_sha256',
        'parent_engine_sha256',
        'parent_web_process_sha256',
        'parent_network_process_sha256',
        'active_engine_sha256',
        'active_web_process_sha256',
        'active_network_process_sha256',
        'active_injected_bundle_sha256',
        'install_hash_manifest_sha256',
        'repair_abi_gate_sha256',
        'repair_hashes_sha256',
        'repair_source_delta_sha256',
        'repair_rebuilt_outputs_sha256',
        'repair_contract_sha256',
        'parent_r3_evidence_sha256',
        'parent_r3_archive_entry_count',
        'parent_r3_archive_tree_sha256',
        'source_delta',
        'explicit_dump_source_set_sha256'
    )
    foreach ($repairCrossField in $repairCrossFields) {
        $manifestCrossValue = Get-UniqueEvidenceValue `
            -Text $installedRepairManifestText `
            -Name $repairCrossField `
            -Label 'Installed E2 r4 repair manifest'
        foreach ($crossEvidence in @(
            [pscustomobject]@{
                Text = $installedRepairGateText
                Label = 'Installed E2 r4 repair gate'
            },
            [pscustomobject]@{
                Text = $installedRepairCompleteText
                Label = 'Installed E2 r4 repair complete'
            }
        )) {
            Assert-EvidenceValue `
                -Text $crossEvidence.Text `
                -Name $repairCrossField `
                -Expected $manifestCrossValue `
                -Label $crossEvidence.Label
        }
    }

    foreach ($activeHashContract in @(
        [pscustomobject]@{
            Name = 'active_engine_sha256'
            Value = $expectedE2RepairEngineSha256
        },
        [pscustomobject]@{
            Name = 'active_web_process_sha256'
            Value = $expectedE2RepairWebProcessSha256
        },
        [pscustomobject]@{
            Name = 'active_network_process_sha256'
            Value = $expectedE2RepairNetworkProcessSha256
        },
        [pscustomobject]@{
            Name = 'active_injected_bundle_sha256'
            Value = $expectedE2RepairInjectedBundleSha256
        },
        [pscustomobject]@{
            Name = 'build_checkpoint_sha256'
            Value = $expectedE2RepairBuildCheckpointSha256
        },
        [pscustomobject]@{
            Name = 'source_tree_sha256'
            Value = $expectedE2RepairSourceTreeSha256
        },
        [pscustomobject]@{
            Name = 'install_hash_manifest_sha256'
            Value = $expectedE2RepairInstallHashSha256
        },
        [pscustomobject]@{
            Name = 'parent_r3_evidence_sha256'
            Value = $expectedE2ParentR3EvidenceIndexSha256
        },
        [pscustomobject]@{
            Name = 'parent_r3_archive_tree_sha256'
            Value = $expectedE2ParentR3ArchiveTreeSha256
        }
    )) {
        Assert-EvidenceValue `
            -Text $installedRepairManifestText `
            -Name $activeHashContract.Name `
            -Expected $activeHashContract.Value `
            -Label 'Installed E2 r4 repair manifest'
    }
    Assert-EvidenceValue `
        -Text $installedRepairManifestText `
        -Name 'parent_r3_archive_entry_count' `
        -Expected "$expectedE2ParentR3ArchiveEntryCount" `
        -Label 'Installed E2 r4 repair manifest'

    $installedRepairInstallHashText = [IO.File]::ReadAllText(
        $stageEvidence.active_install_hash_manifest.local_path)
    foreach ($installedTreeContract in @(
        [pscustomobject]@{
            Path = 'lib/libWPEWebKit-2.0.so.1.3.5'
            Sha256 = $expectedE2RepairEngineSha256
        },
        [pscustomobject]@{
            Path = 'libexec/wpe-webkit-2.0/WPEWebProcess'
            Sha256 = $expectedE2RepairWebProcessSha256
        },
        [pscustomobject]@{
            Path = 'libexec/wpe-webkit-2.0/WPENetworkProcess'
            Sha256 = $expectedE2RepairNetworkProcessSha256
        },
        [pscustomobject]@{
            Path =
                'lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so'
            Sha256 = $expectedE2RepairInjectedBundleSha256
        }
    )) {
        $installedTreeSha256 = Get-Sha256ListFileSha256 `
            -Text $installedRepairInstallHashText `
            -RelativePath $installedTreeContract.Path `
            -Label 'Installed E2 r4 repair install manifest'
        if ($installedTreeSha256 -cne $installedTreeContract.Sha256) {
            throw "Installed E2 r4 install-tree hash mismatch path=$($installedTreeContract.Path) actual=$installedTreeSha256 expected=$($installedTreeContract.Sha256)"
        }
    }

    $installedParentIndexText = [IO.File]::ReadAllText(
        $stageEvidence.parent_r3_index.local_path)
    foreach ($parentIndexContract in @(
        [pscustomobject]@{
            Name = 'schema'
            Value =
                'wpe2444-e2-network-dump-v2-parent-r3-evidence-index-v1'
        },
        [pscustomobject]@{
            Name = 'profile'
            Value = $expectedE2ParentR3Profile
        },
        [pscustomobject]@{
            Name = 'engine_sha256'
            Value = $expectedE2ParentR3EngineSha256
        },
        [pscustomobject]@{
            Name = 'build_manifest_sha256'
            Value = $expectedE2ParentR3ManifestSha256
        },
        [pscustomobject]@{
            Name = 'artifact_gate_sha256'
            Value = $expectedE2ParentR3ArtifactGateSha256
        },
        [pscustomobject]@{
            Name = 'complete_sha256'
            Value = $expectedE2ParentR3CompleteSha256
        },
        [pscustomobject]@{
            Name = 'postbuild_sha256'
            Value = $expectedE2ParentR3PostbuildSha256
        },
        [pscustomobject]@{
            Name = 'library_hash_sha256'
            Value = $expectedE2ParentR3LibraryHashSha256
        },
        [pscustomobject]@{
            Name = 'allocator_sha256'
            Value = $expectedE2ParentR3AllocatorEvidenceSha256
        },
        [pscustomobject]@{
            Name = 'archive_entry_count'
            Value = "$expectedE2ParentR3ArchiveEntryCount"
        },
        [pscustomobject]@{
            Name = 'archive_tree_sha256'
            Value = $expectedE2ParentR3ArchiveTreeSha256
        },
        [pscustomobject]@{
            Name = 'archive_tree_contract'
            Value =
                'relative-path,type,mode,size,content-sha256'
        },
        [pscustomobject]@{
            Name = 'canonical_files'
            Value = 'byte-exact-readonly-parent'
        },
        [pscustomobject]@{
            Name = 'status'
            Value = 'pass'
        }
    )) {
        Assert-EvidenceValue `
            -Text $installedParentIndexText `
            -Name $parentIndexContract.Name `
            -Expected $parentIndexContract.Value `
            -Label 'Installed E2 parent-r3 evidence index'
    }

    $installedParentManifestText = [IO.File]::ReadAllText(
        $stageEvidence.parent_r3_manifest.local_path)
    foreach ($parentManifestLine in @(
        "profile=$expectedE2ParentR3Profile",
        'stage=e2-generate',
        'pgo_mode=generate',
        'training_only=1'
    )) {
        Assert-UniqueLiteralLine `
            -Text $installedParentManifestText `
            -Line $parentManifestLine `
            -Label 'Installed E2 parent-r3 build manifest'
    }
    $installedParentGateText = [IO.File]::ReadAllText(
        $stageEvidence.parent_r3_artifact_gate.local_path)
    Assert-UniqueLiteralLine `
        -Text $installedParentGateText `
        -Line "profile=$expectedE2ParentR3Profile" `
        -Label 'Installed E2 parent-r3 artifact gate'
    Assert-UniqueLiteralLine `
        -Text $installedParentGateText `
        -Line 'status=pass' `
        -Label 'Installed E2 parent-r3 artifact gate'
    Assert-EvidenceValue `
        -Text $installedParentGateText `
        -Name 'candidate_sha256' `
        -Expected $expectedE2ParentR3EngineSha256 `
        -Label 'Installed E2 parent-r3 artifact gate'

    $installedParentPostbuildText = [IO.File]::ReadAllText(
        $stageEvidence.parent_r3_postbuild.local_path)
    foreach ($parentPostbuildLine in @(
        'schema=wpe2444-e2-postbuild-finalization-v1',
        "profile=$expectedE2ParentR3Profile",
        'engine_recompiled=0',
        'engine_relinked=0',
        'status=pass'
    )) {
        Assert-UniqueLiteralLine `
            -Text $installedParentPostbuildText `
            -Line $parentPostbuildLine `
            -Label 'Installed E2 parent-r3 postbuild lineage'
    }

    $installedParentLibraryHashText = [IO.File]::ReadAllText(
        $stageEvidence.parent_r3_library_hash_manifest.local_path)
    $parentLibraryEngineSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture `
            -Text $installedParentLibraryHashText `
            -Pattern (
                '(?m)^([0-9A-Fa-f]{64})\s+' +
                '\S*libWPEWebKit-2\.0\.so\.1\.3\.5\r?$'
            ) `
            -Label 'Installed E2 parent-r3 library engine')
    if ($parentLibraryEngineSha256 -cne
            $expectedE2ParentR3EngineSha256) {
        throw "Parent-r3 library hash must remain lineage-only parent=$parentLibraryEngineSha256 expected=$expectedE2ParentR3EngineSha256"
    }

    $installedParentAllocatorText = [IO.File]::ReadAllText(
        $stageEvidence.parent_r3_allocator_evidence.local_path)
    foreach ($parentAllocatorLine in @(
        'schema=wpe2444-pgo-system-allocator-v1',
        'stage=e2-generate',
        'allocator_policy=system',
        'mimalloc_compile_time=off',
        'status=pass'
    )) {
        Assert-UniqueLiteralLine `
            -Text $installedParentAllocatorText `
            -Line $parentAllocatorLine `
            -Label 'Installed E2 parent-r3 allocator lineage'
    }
    $parentAllocatorBuildGraphSha256 = Get-EvidenceSha256 `
        -Text $installedParentAllocatorText `
        -Name 'build_graph_audit_sha256' `
        -Label 'Installed E2 parent-r3 allocator lineage'

    $installedStagedHashText = [IO.File]::ReadAllText(
        $stageEvidence.staged_hash_manifest.local_path)
    $stagedManifestEngineSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedStagedHashText `
            -Pattern '(?m)^([0-9A-Fa-f]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\r?$' `
            -Label 'Installed E2 staged-hash engine')
    if ($stagedManifestEngineSha256 -cne
            $pgoStageStagedEngineSha256) {
        throw "Installed staged-hash/staged-engine SHA mismatch manifest=$stagedManifestEngineSha256 staged=$pgoStageStagedEngineSha256"
    }
    $installedStageEvidenceVerified = $true

    $mutationStarted = $true
    if ($resumeDebug) {
        $script:profileDirectoryCreationAttempted = $true
        $profileState = Get-RemoteOwnedDirectoryState `
            -Directory $remoteProfileDir `
            -OwnerName '.collector-owner' `
            -AllowedNames @('.collector-owner')
        if ($profileState -cne 'OWNED_SAFE') {
            throw "Debug recovery profile directory is not the exact empty owned directory state=$profileState"
        }
        $profileDirectoryCreated = $true
        $script:profileDirectoryCreationState = 'created'

        $snapshotPresencePath =
            Join-Path $snapshotLocal 'settings.present'
        if (-not (Test-Path -LiteralPath $snapshotPresencePath `
                -PathType Leaf)) {
            throw "Debug recovery settings presence snapshot is missing: $snapshotPresencePath"
        }
        $snapshotPresence = [IO.File]::ReadAllText(
            $snapshotPresencePath).Trim()
        if ($snapshotPresence -cnotin @('0', '1')) {
            throw "Debug recovery settings presence snapshot is invalid: $snapshotPresence"
        }
        $script:settingsWasPresent =
            [bool]($snapshotPresence -ceq '1')
        $script:snapshotKnobNames = @(
            Get-ChildItem -LiteralPath $snapshotLocal -File |
                Where-Object {
                    $_.Name.EndsWith(
                        '.txt',
                        [StringComparison]::Ordinal)
                } |
                ForEach-Object { $_.Name } |
                Sort-Object -CaseSensitive
        )
        $script:snapshotHashes = @{}
        if ($script:settingsWasPresent) {
            $snapshotSettingsPath =
                Join-Path $snapshotLocal 'settings.conf'
            if (-not (Test-Path -LiteralPath `
                    $snapshotSettingsPath -PathType Leaf)) {
                throw "Debug recovery settings snapshot is missing: $snapshotSettingsPath"
            }
            $script:snapshotHashes['settings.conf'] =
                (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath $snapshotSettingsPath).Hash.ToLowerInvariant()
        }
        foreach ($name in $script:snapshotKnobNames) {
            $script:snapshotHashes[$name] =
                (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath (Join-Path `
                        $snapshotLocal $name)).Hash.ToLowerInvariant()
        }
        $script:snapshotCreationAttempted = $true
        $script:snapshotCreationState = 'created'
        $script:snapshotCreated = $true
        Assert-SettingsSnapshotUnchanged
    }
    else {
        [void](Stop-DNameProcesses)
        Assert-DNameStopped
        Assert-NoSiblingBrowser
        $script:profileDirectoryCreationAttempted = $true
        Initialize-RemoteProfileDirectory
        $profileDirectoryCreated = $true
        $script:profileDirectoryCreationState = 'created'
        $script:snapshotCreationAttempted = $true
        New-SettingsSnapshot
        $script:snapshotCreationState = 'created'
    }

    for ($runIndex = $firstRunIndex;
            $runIndex -lt $workloads.Count;
            $runIndex++) {
        $workload = $workloads[$runIndex]
        $runId = "$($workload.Id)"
        if ($continueRelease -and
                $runId -cnotin $continuationNewRunIds) {
            throw "Continuation attempted an unapproved suffix run index=$runIndex run=$runId"
        }
        $currentRunId = $runId
        $currentRunFlushEvidence = $null
        $currentRunTerminationEvidence = $null
        $provisionalProfileInventory = @()
        $runDirectory = Join-Path $runsLocal $runId
        if ($resumeDebug) {
            New-Item -ItemType Directory -Force `
                $runDirectory | Out-Null
        }
        else {
            if (Test-Path -LiteralPath $runDirectory) {
                throw "Fresh collection run directory already exists: $runDirectory"
            }
            New-Item -ItemType Directory `
                -Path $runDirectory | Out-Null
        }
        $workloadUri = [Uri]"$($workload.Url)"
        $runContext = [ordered]@{
            Id = $runId
            WorkloadId = "$($workload.WorkloadId)"
            Site = "$($workload.Site)"
            UrlScheme = $workloadUri.Scheme
            UrlHost = $workloadUri.Host
            UrlPath = $workloadUri.AbsolutePath
            LocalDirectory = $runDirectory
            MergeCandidate = [bool]$workload.MergeCandidate
            MergeWeight = [int]$workload.MergeWeight
            ObservedPids =
                New-Object 'System.Collections.Generic.HashSet[int]'
            MappedPids =
                New-Object 'System.Collections.Generic.HashSet[int]'
            MapRecords =
                New-Object 'System.Collections.Generic.List[object]'
            FixedCoreProcessCanonical = ''
            FixedCoreProcesses = @()
            NetworkDumpAttempted = $false
            NetworkDumpTargetPid = 0
            NetworkDumpSignalDelivered = $false
            NetworkDumpVerified = $false
            NetworkDumpEvidence = $null
            TermAttempted = $false
            TermTargetPid = 0
            TerminationEvidence = $null
            OperatorConfirmations = 0
            OperatorAttestations =
                New-Object 'System.Collections.Generic.List[object]'
            AutomaticCheckpointCount = 0
            StartUrlSettingsVerified = $false
            NavigatorLaunchRequested = $false
            UnattendedLoadEvidence = $null
        }
        $currentRunContext = $runContext

        $rootInventory = @(Wait-StableProfileInventory `
            -Directory $remoteProfileDir)
        if ($rootInventory.Count -ne 0) {
            throw "Profile root was not empty before run=$runId"
        }
        $storageSamples +=
            Assert-DeviceStorage -Stage "before-$runId"
        $runSettings = Join-Path $runDirectory 'run.settings.conf'
        $launchLocal = Join-Path $runDirectory 'launch.pps'
        $remoteLaunch = "/var/tmp/bb10browser44-pgo-$token-$runId.pps"
        if ($resumeDebug) {
            if ($runIndex -ne 0 -or
                    $runId -cne
                        'r01-debug-local-core-smoke') {
                throw "Debug recovery encountered an unexpected workload index=$runIndex run=$runId"
            }
            foreach ($existingRunInput in @(
                $runSettings,
                $launchLocal
            )) {
                if (-not (Test-Path -LiteralPath `
                        $existingRunInput -PathType Leaf)) {
                    throw "Debug recovery run input is missing: $existingRunInput"
                }
            }
            $runSettingsHash =
                (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath $runSettings).Hash.ToLowerInvariant()
            $liveSettingsHash =
                Get-DeviceSha256 -RemotePath $remoteSharedSettings
            if ($liveSettingsHash -cne $runSettingsHash) {
                throw "Debug recovery live settings differ from the frozen run settings live=$liveSettingsHash frozen=$runSettingsHash"
            }
            $script:lastAppliedSettingsHash = $runSettingsHash
            if ((Get-RemoteRegularFileState `
                    -Path $remoteLaunch) -cne 'REGULAR') {
                throw "Debug recovery launch request is missing or unsafe: $remoteLaunch"
            }
            [void]$script:remoteTemporaryFiles.Add($remoteLaunch)

            $launchReadyDirectory = Join-Path `
                $runDirectory 'maps\launch-ready'
            if (-not (Test-Path -LiteralPath `
                    $launchReadyDirectory -PathType Container)) {
                throw "Debug recovery launch-ready map directory is missing: $launchReadyDirectory"
            }
            $expectedLaunchPids = @(
                Get-ChildItem -LiteralPath `
                    $launchReadyDirectory -File |
                    ForEach-Object {
                        if ($_.Name -cnotmatch
                                '^pid-(?<pid>[1-9][0-9]*)-map[.]txt$') {
                            throw "Debug recovery launch-ready map name is unsafe: $($_.Name)"
                        }
                        [int]$Matches['pid']
                    } |
                    Sort-Object -Unique
            )
            $currentProcesses = @(Wait-CoreProcessSet)
            $currentCore = @($currentProcesses | Where-Object {
                    (Get-ProcessRole -Process $_) -in
                        @('ui', 'web', 'network')
                })
            $currentCorePids = @($currentCore |
                ForEach-Object { [int]$_.Pid } |
                Sort-Object -Unique)
            $currentRoles = @($currentCore |
                ForEach-Object {
                    Get-ProcessRole -Process $_
                } | Sort-Object)
            if ($expectedLaunchPids.Count -ne 3 -or
                    $currentCorePids.Count -ne 3 -or
                    ($expectedLaunchPids -join ',') -cne
                        ($currentCorePids -join ',') -or
                    ($currentRoles -join ',') -cne
                        'network,ui,web') {
                throw "Debug recovery process identity changed expected=$($expectedLaunchPids -join ',') current=$($currentCorePids -join ',') roles=$($currentRoles -join ',')"
            }
            Capture-ProcessMaps -RunContext $runContext `
                -Checkpoint 'launch-ready' `
                -AllowDisplayOff
            foreach ($instruction in $workload.Instructions) {
                $runContext['OperatorConfirmations'] =
                    [int]$runContext['OperatorConfirmations'] + 1
                $runContext['OperatorAttestations'].Add(
                    [pscustomobject][ordered]@{
                        checkpoint = "$($instruction.Checkpoint)"
                        expected_token =
                            "DONE-$($instruction.Checkpoint)"
                        verified = $true
                        recovered_from_host_input_channel_loss =
                            $true
                    })
            }
        }
        else {
            Assert-DNameStopped
            Assert-NoSiblingBrowser
            [void](Assert-DisplayAwake)

            New-RunSettings -Destination $runSettings `
                -StartUrl "$($workload.Url)"
            $runSettingsHash =
                Apply-RunSettings -LocalPath $runSettings `
                    -RunId $runId
            $runContext['StartUrlSettingsVerified'] = $true
            [void]$script:remoteTemporaryFiles.Add($remoteLaunch)
            New-LaunchPayload -RunId $runId `
                -LocalPath $launchLocal
            Copy-ToDevice -Local $launchLocal `
                -Remote $remoteLaunch
            [void](Invoke-Device `
                "cat '$remoteLaunch' > /pps/system/navigator/control")
            $runContext['NavigatorLaunchRequested'] = $true
            Capture-ProcessMaps -RunContext $runContext `
                -Checkpoint 'launch-ready'

            foreach ($instruction in $workload.Instructions) {
                if ($unattendedLoadOnly) {
                    Invoke-UnattendedCheckpoint `
                        -RunContext $runContext `
                        -Checkpoint "$($instruction.Checkpoint)" `
                        -DwellSeconds (
                            [int]$workload.UnattendedDwellSeconds)
                }
                else {
                    Invoke-ManualCheckpoint -RunContext $runContext `
                        -Checkpoint "$($instruction.Checkpoint)" `
                        -Instruction "$($instruction.Text)"
                }
            }
        }
        if ($unattendedLoadOnly) {
            if ([int]$runContext.OperatorConfirmations -ne 0 -or
                    $runContext.OperatorAttestations.Count -ne 0 -or
                    [int]$runContext.AutomaticCheckpointCount -ne
                        $workload.Instructions.Count -or
                    $null -eq
                        $runContext.UnattendedLoadEvidence) {
                throw "Unattended workload checkpoint set is incomplete run=$runId"
            }
        }
        elseif ([int]$runContext.OperatorConfirmations -ne
                    $workload.Instructions.Count -or
                $runContext.OperatorAttestations.Count -ne
                    $workload.Instructions.Count -or
                [int]$runContext.AutomaticCheckpointCount -ne 0 -or
                $null -ne $runContext.UnattendedLoadEvidence) {
            throw "Manual workload attestation set is incomplete run=$runId"
        }
        Capture-ProcessMaps -RunContext $runContext `
            -Checkpoint 'pre-term' `
            -AllowDisplayOff:$resumeDebug

        $preSignalInventory =
            @(Get-ProfileInventory -Directory $remoteProfileDir)
        if ($preSignalInventory.Count -ne 0) {
            throw "Cooperative V2 run emitted profiles before Network signal run=$runId profiles=$($preSignalInventory | ConvertTo-Json -Compress)"
        }
        $networkDumpEvidence =
            Invoke-NetworkPreTermProfileDump `
                -RunContext $runContext
        $preTermInventory =
            @(Get-ProfileInventory -Directory $remoteProfileDir)
        if ($preTermInventory.Count -ne 1 -or
                [int]$preTermInventory[0].pid -ne
                    [int]$runContext.NetworkDumpTargetPid -or
                [long]$preTermInventory[0].bytes -le
                    $minimumLargeProfileBytes) {
            throw "Pre-TERM inventory lost the verified fixed-Network large profile run=$runId profiles=$($preTermInventory | ConvertTo-Json -Compress)"
        }

        $currentRunTerminationEvidence = Stop-DNameProcesses `
            -RequireRunning -RequireTermSent `
            -ExpectedCoreProcesses $runContext.FixedCoreProcesses `
            -RunContext $runContext `
            -ProgressEvidence `
                ([ref]$currentRunTerminationEvidence)
        $terminationEvidence = $currentRunTerminationEvidence
        Assert-DNameStopped
        [void](Invoke-Device 'sync')
        $postTermStability = $null
        $inventory = @(Wait-StableProfileInventory `
            -Directory $remoteProfileDir -RequireNonEmpty `
            -Evidence ([ref]$postTermStability))
        Assert-ProfilePidCoverage -RunContext $runContext `
            -Inventory $inventory
        $cooperativeProfileEvidence =
            Assert-CooperativeProfileSet `
                -RunContext $runContext -Inventory $inventory
        $currentRunFlushEvidence = [pscustomobject][ordered]@{
            method = $profileDumpMethod
            pre_signal_profile_count = 0
            pre_signal_empty_verified = $true
            network_pre_term_dump = $networkDumpEvidence
            pre_term_profile_count = 1
            pre_term_network_large_verified = $true
            fixed_core_processes =
                @($runContext.FixedCoreProcesses)
            only_fixed_network_received_usr2 = $true
            only_fixed_ui_received_term = $true
            network_signal_preceded_ui_term = $true
            no_forced_termination = $true
            no_respawn_or_new_pid = $true
            post_term_inventory = @($inventory)
            post_term_stability = $postTermStability
            profile_contract = $cooperativeProfileEvidence
        }
        $runBytes = Assert-RunProfileBounds `
            -Inventory $inventory -PriorTotalBytes $totalProfileBytes
        if ($totalProfileCount + $inventory.Count -gt
                $MaximumProfilesTotal) {
            throw "Total profile count exceeds cap prior=$totalProfileCount run=$($inventory.Count) maximum=$MaximumProfilesTotal"
        }

        $archive = Move-RunProfiles -RunId $runId `
            -Inventory $inventory
        $postCopyStability = $null
        $profileRecords = @(Copy-AndVerifyRunProfiles `
            -RunContext $runContext `
            -RemoteRunDirectory $archive.remote_directory `
            -Inventory $archive.inventory `
            -PostCopyStability ([ref]$postCopyStability))
        $llvm17Evidence = Assert-Llvm17ProfilesIndividually `
            -RunContext $runContext -Profiles $profileRecords
        Remove-RemoteFileVerified -Path $remoteLaunch
        [void]$script:remoteTemporaryFiles.Remove($remoteLaunch)

        $releaseMergeCandidate =
            [bool]($BuildFlavor -eq 'Release' -and
                $runContext.MergeCandidate)
        $weight = if ($releaseMergeCandidate) {
            [int]$runContext.MergeWeight
        }
        else {
            0
        }
        $normalTermVerified =
            [bool]$terminationEvidence.normal_term_sent -and
            "$($terminationEvidence.term_delivery)" -ceq 'sent' -and
            "$($terminationEvidence.requested_signal)" -ceq 'TERM' -and
            -not [bool]$terminationEvidence.abrupt_cleanup_used
        $childExitVerified =
            [bool]$terminationEvidence.child_exit_verified -and
            [bool]$terminationEvidence.exact_dname_exit_verified
        $profileStableVerified =
            [bool]$postTermStability.verified -and
            [int]$postTermStability.observed_consecutive_samples -ge 3 -and
            [bool]$archive.archive_stability.verified -and
            [int]$archive.archive_stability.observed_consecutive_samples -ge 3 -and
            [bool]$postCopyStability.verified -and
            [int]$postCopyStability.observed_consecutive_samples -ge 3 -and
            [bool]$cooperativeProfileEvidence.verified -and
            [bool]$llvm17Evidence.verified
        if (-not $normalTermVerified -or
                -not $childExitVerified -or
                -not $profileStableVerified) {
            throw "Run flush evidence is incomplete run=$runId normal_term=$normalTermVerified child_exit=$childExitVerified profile_stable=$profileStableVerified"
        }

        $totalProfileBytes += $runBytes
        $totalProfileCount += $inventory.Count
        $storageSamples +=
            Assert-DeviceStorage -Stage "after-$runId"
        $runResult = [pscustomobject][ordered]@{
            schema_version = if ($unattendedLoadOnly) { 6 } else { 5 }
            schema = if ($unattendedLoadOnly) {
                'bb10browser44-wpe2444-e2-pgo-run-fetch-v6'
            }
            else {
                'bb10browser44-wpe2444-e2-pgo-run-fetch-v5'
            }
            collector_result_required = $true
            profile_policy = $profilePolicy
            collector_sha256 = $collectorSha256
            pgo_session = $PgoSession
            parent_e1_git_head = $parentE1GitHead
            parent_e1_webkit_sha256 = $parentE1WebKitSha256
            bar_sha256 = $expected.bar
            engine_sha256 = $expected.engine
            settings_sha256 = $expected.settings
            profile_runtime_sha256 = $expected.profile_runtime
            jit_training_policy = $jitTrainingPolicy
            jit_tier = if ($JitPolicy -ceq 'hot-baseline') {
                'baseline'
            }
            else {
                'off'
            }
            jit_baseline_threshold = if (
                $JitPolicy -ceq 'hot-baseline'
            ) {
                [int]$HotBaselineThreshold
            }
            else {
                'default'
            }
            jit_dfg = $false
            jit_concurrent = $false
            jit_regexp = $false
            run_id = $runId
            workload_id = "$($workload.WorkloadId)"
            site = "$($workload.Site)"
            url_scheme = $runContext.UrlScheme
            url_host = $runContext.UrlHost
            url_path = $runContext.UrlPath
            flavor = $BuildFlavor
            release_merge_candidate = $releaseMergeCandidate
            weight = [int]$weight
            run_settings_relative_path =
                "runs/$runId/run.settings.conf"
            run_settings_sha256 = $runSettingsHash
            physical_input_injected = $false
            operator_confirmations =
                [int]$runContext.OperatorConfirmations
            operator_attestations =
                $runContext.OperatorAttestations.ToArray()
            observed_pids = @($runContext.ObservedPids |
                Sort-Object)
            engine_mapped_pids = @($runContext.MappedPids |
                Sort-Object)
            map_records = $runContext.MapRecords.ToArray()
            fixed_core_processes =
                @($runContext.FixedCoreProcesses)
            cooperative_profile_flush_evidence =
                $currentRunFlushEvidence
            normal_term_verified = $normalTermVerified
            child_exit_verified = $childExitVerified
            profile_stable_verified = $profileStableVerified
            llvm17_individual_validation = $llvm17Evidence
            double_scp_sha256_verified =
                [bool](@($profileRecords | Where-Object {
                            -not $_.double_scp_sha256_verified -or
                            -not $_.remote_cksum_stable_verified -or
                            [uint64]$_.remote_cksum_before_scp_crc -ne
                                [uint64]$_.remote_cksum_after_scp_crc -or
                            [uint64]$_.remote_cksum_before_scp_bytes -ne
                                [uint64]$_.remote_cksum_after_scp_bytes -or
                            [uint64]$_.remote_cksum_before_scp_bytes -ne
                                [uint64]$_.bytes -or
                            $_.first_scp_sha256 -cne
                                $_.second_scp_sha256 -or
                            [long]$_.first_scp_bytes -ne
                                [long]$_.second_scp_bytes -or
                            [long]$_.first_scp_bytes -ne
                                [long]$_.bytes
                        }).Count -eq 0)
            termination_evidence = $terminationEvidence
            stop_timeout_seconds = $StopTimeoutSeconds
            profile_stability_evidence = [pscustomobject][ordered]@{
                post_term = $postTermStability
                source_empty_after_move = $archive.source_stability
                archived_after_move = $archive.archive_stability
                archived_after_double_scp = $postCopyStability
            }
            remote_directory = $archive.remote_directory
            fetch_manifest_relative_path =
                "runs/$runId/RUN_FETCH_MANIFEST.json"
            profile_count = $profileRecords.Count
            profile_bytes = $runBytes
            profiles = $profileRecords
        }
        if ($unattendedLoadOnly) {
            $runResult | Add-Member -NotePropertyName `
                execution_mode `
                -NotePropertyValue 'unattended-load-only'
            $runResult | Add-Member -NotePropertyName `
                collection_policy `
                -NotePropertyValue $collectionPolicy
            $runResult | Add-Member -NotePropertyName `
                promotion_scope `
                -NotePropertyValue $promotionScope
            $runResult | Add-Member -NotePropertyName `
                canonical_promotion_allowed `
                -NotePropertyValue $false
            $runResult | Add-Member -NotePropertyName `
                candidate_merge_eligible `
                -NotePropertyValue $releaseMergeCandidate
            $runResult | Add-Member -NotePropertyName `
                profile_shutdown_drain_policy `
                -NotePropertyValue `
                    'view-close-750ms-ui1-network1to2-web3-web-exit-stable-or-120000ms-v5'
            $runResult | Add-Member -NotePropertyName `
                view_close_drain_ms -NotePropertyValue 750
            $runResult | Add-Member -NotePropertyName `
                process_close_drain_ms -NotePropertyValue 120000
            $runResult | Add-Member -NotePropertyName `
                unattended_load_evidence `
                -NotePropertyValue `
                    $runContext.UnattendedLoadEvidence
        }
        if ($workload.Site -ceq 'local-core') {
            $runResult | Add-Member -NotePropertyName `
                local_fixture_sha256 `
                -NotePropertyValue $localFixtureSha256
            $runResult | Add-Member -NotePropertyName `
                local_fixture_installed_sha256 `
                -NotePropertyValue $installedLocalFixtureSha256
            $runResult | Add-Member -NotePropertyName `
                local_fixture_installed_verified `
                -NotePropertyValue $installedLocalFixtureVerified
            $runResult | Add-Member -NotePropertyName `
                fixture_in_page_synthetic_events `
                -NotePropertyValue $true
        }
        $runJsonPath = Join-Path $runDirectory 'RUN_FETCH_MANIFEST.json'
        [IO.File]::WriteAllText(
            $runJsonPath,
            (($runResult | ConvertTo-Json -Depth 12) + "`n"),
            $utf8NoBom)
        $runManifestHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $runJsonPath).Hash.ToLowerInvariant()
        $runResult | Add-Member -NotePropertyName `
            fetch_manifest_sha256 -NotePropertyValue $runManifestHash
        $runResults += $runResult
        $deviceRunResults += $runResult
        $currentRunId = ''
        $currentRunContext = $null
        $currentRunFlushEvidence = $null
        $currentRunTerminationEvidence = $null
        $provisionalProfileInventory = @()
    }

    Assert-DNameStopped
    $finalRootInventory = @(Wait-StableProfileInventory `
        -Directory $remoteProfileDir)
    if ($finalRootInventory.Count -ne 0) {
        throw 'Top-level profile directory contains unassigned profiles after all runs'
    }
    $expectedRunResultCount = if ($continueRelease) {
        $continuationAdoptedRunIds.Count +
            $continuationNewRunIds.Count
    }
    else {
        $workloads.Count
    }
    if ($runResults.Count -ne $expectedRunResultCount -or
            $totalProfileCount -le 0 -or
            $totalProfileBytes -le 0) {
        throw 'Profile collection did not produce a complete non-empty run set'
    }
    if ($BuildFlavor -eq 'Release') {
        $mergeCandidateRuns = @($runResults | Where-Object {
                $_.release_merge_candidate -and [int]$_.weight -gt 0
            })
        $mergeCandidateProfiles = [int](($mergeCandidateRuns |
                Measure-Object -Property profile_count -Sum).Sum)
        if ($mergeCandidateRuns.Count -ne $runResults.Count -or
                $mergeCandidateProfiles -ne $totalProfileCount) {
            throw 'Every Release profile must be an explicit merge candidate'
        }
    }
    else {
        $mergeCandidateRuns = @($runResults | Where-Object {
                $_.release_merge_candidate -or [int]$_.weight -ne 0
            })
        if ($mergeCandidateRuns.Count -ne 0) {
            throw 'Debug smoke profiles cannot be promoted to merge input'
        }
    }
    if ($continueRelease) {
        $expectedResultRunIds = @(
            $continuationAdoptedRunIds +
                $continuationNewRunIds
        )
        $actualResultRunIds = @($runResults |
            ForEach-Object { "$($_.run_id)" })
        if (($actualResultRunIds -join "`n") -cne
                ($expectedResultRunIds -join "`n")) {
            throw "Continuation result run order mismatch actual=$($actualResultRunIds -join ',') expected=$($expectedResultRunIds -join ',')"
        }
        $collectorSha256AfterCollection = (
            Get-FileHash -Algorithm SHA256 `
                -LiteralPath $collectorPath
        ).Hash.ToLowerInvariant()
        if ($collectorSha256AfterCollection -cne
                $collectorSha256) {
            throw "Continuation collector changed during collection initial=$collectorSha256 final=$collectorSha256AfterCollection"
        }
        $deviceRunIds = @($deviceRunResults |
            ForEach-Object { "$($_.run_id)" })
        if (($deviceRunIds -join "`n") -cne
                ($continuationNewRunIds -join "`n")) {
            throw "Continuation device-collected suffix run set mismatch actual=$($deviceRunIds -join ',') expected=$($continuationNewRunIds -join ',')"
        }
        foreach ($runResult in $runResults) {
            $runId = "$($runResult.run_id)"
            $expectedCollectorSha256 = if (
                $runId -cin $continuationAdoptedRunIds
            ) {
                $continuationSourceCollectorSha256
            }
            elseif ($runId -cin $continuationNewRunIds) {
                $collectorSha256
            }
            else {
                throw "Continuation result has an unexpected run: $runId"
            }
            if ("$($runResult.collector_sha256)" -cne
                    $expectedCollectorSha256) {
                throw "Continuation run collector SHA mismatch run=$runId actual=$($runResult.collector_sha256) expected=$expectedCollectorSha256"
            }
            $flushEvidence = Get-RequiredProperty `
                -Object $runResult `
                -Name 'cooperative_profile_flush_evidence'
            $profileContract = Get-RequiredProperty `
                -Object $flushEvidence `
                -Name 'profile_contract'
            if ($null -eq $profileContract -or
                    -not [bool]$profileContract.verified) {
                throw "Continuation run profile contract is absent or unverified: $runId"
            }
            $normalizedRunCount = @(
                Get-RequiredProperty `
                    -Object $profileContract `
                    -Name 'normalized_profile_names'
            ).Count
            if ($normalizedRunCount -ne 5) {
                throw "Continuation normalized run count must be exact run=$runId actual=$normalizedRunCount expected=5"
            }
            $roleEvidence =
                @($profileContract.role_evidence)
            $runLargeCount = [int]((
                $roleEvidence | ForEach-Object {
                    @($_.large_profile_names).Count
                } | Measure-Object -Sum
            ).Sum)
            if ($roleEvidence.Count -ne 3 -or
                    $runLargeCount -ne 3) {
                throw "Continuation run does not have exact UI/Network/Web engine-large coverage run=$runId roles=$($roleEvidence.Count) large=$runLargeCount"
            }
            $normalizedProfileCount +=
                $normalizedRunCount
            $engineLargeProfileCount +=
                $runLargeCount
        }
        if ($normalizedProfileCount -ne 30 -or
                $engineLargeProfileCount -ne 18) {
            throw "Continuation aggregate profile contract mismatch normalized=$normalizedProfileCount expected=30 engine_large=$engineLargeProfileCount expected_large=18"
        }
    }
    $profileCollectionVerified = $true
}
catch {
    $primaryError = $_
}
finally {
    if ($script:acquisitionAttempted -and -not $lockHeld -and
            -not $script:lockAcquisitionReconciled) {
        try {
            Reconcile-UnconfirmedDeviceLockAcquisition
            if (-not $mutationStarted) {
                $preflightLockReleased = $true
            }
        }
        catch {
            $recoveryErrors.Add(
                "unconfirmed lock acquisition reconciliation failed: $($_.Exception.Message)")
        }
    }

    if ($script:profileDirectoryCreationAttempted -and
            -not $profileDirectoryCreated) {
        try {
            $profileCreationState = Get-RemoteOwnedDirectoryState `
                -Directory $remoteProfileDir `
                -OwnerName '.collector-owner' `
                -AllowedNames @('.collector-owner')
            $script:profileDirectoryCreationState =
                $profileCreationState.ToLowerInvariant()
            if ($profileCreationState -ceq 'OWNED_SAFE') {
                Remove-EmptyOwnedProfileDirectoryFragment
                $script:profileDirectoryCreationState =
                    'cleaned-partial'
            }
            elseif ($profileCreationState -cne 'ABSENT') {
                $recoveryErrors.Add(
                    "profile directory creation state is unresolved path=$remoteProfileDir state=$profileCreationState")
            }
        }
        catch {
            $script:profileDirectoryCreationState =
                'probe-failed'
            $recoveryErrors.Add(
                "profile directory creation reconciliation failed: $($_.Exception.Message)")
        }
    }
    if ($script:snapshotCreationAttempted -and
            $script:snapshotCreationState -cne 'created') {
        try {
            $backupAllowedNames = @(
                'owner',
                'settings.present',
                'settings.conf'
            ) + $script:snapshotKnobNames
            $snapshotCreationState =
                Get-RemoteOwnedDirectoryState `
                    -Directory $remoteBackup `
                    -OwnerName 'owner' `
                    -AllowedNames $backupAllowedNames
            $script:snapshotCreationState =
                $snapshotCreationState.ToLowerInvariant()
            if ($snapshotCreationState -ceq
                    'OWNED_SAFE') {
                $script:snapshotCreationState =
                    'owned-safe-preserved'
            }
            elseif ($snapshotCreationState -cne 'ABSENT') {
                $recoveryErrors.Add(
                    "settings snapshot creation state is unresolved path=$remoteBackup state=$snapshotCreationState")
            }
        }
        catch {
            $script:snapshotCreationState =
                'probe-failed'
            $recoveryErrors.Add(
                "settings snapshot creation reconciliation failed: $($_.Exception.Message)")
        }
    }
    if ($deviceSessionStarted -and $mutationStarted) {
        try {
            if ($null -ne $currentRunContext) {
                if (@($currentRunContext.FixedCoreProcesses).Count -ne 3) {
                    $unfixed = @(Get-DNameProcesses)
                    if ($unfixed.Count -gt 0) {
                        throw "Final TERM withheld because the active run never fixed an exact UI/Network/Web PID set: $($unfixed.Line -join ' | ')"
                    }
                }
                elseif ([bool]$currentRunContext.TermAttempted) {
                    $alreadySignalled = @(Get-DNameProcesses)
                    if ($alreadySignalled.Count -gt 0) {
                        throw "Final TERM withheld because run=$($currentRunContext.Id) already attempted TERM once for UI PID=$($currentRunContext.TermTargetPid); remaining=$($alreadySignalled.Line -join ' | ')"
                    }
                }
                elseif (-not
                        [bool]$currentRunContext.NetworkDumpVerified) {
                    $unsignalled = @(Get-DNameProcesses)
                    if ($unsignalled.Count -gt 0) {
                        throw "Final TERM withheld because run=$($currentRunContext.Id) has no verified fixed-Network pre-TERM profile dump; processes remain alive for safe failure diagnosis: $($unsignalled.Line -join ' | ')"
                    }
                }
                else {
                    $currentRunTerminationEvidence =
                        Stop-DNameProcesses `
                        -RequireTermSent `
                        -ExpectedCoreProcesses `
                            $currentRunContext.FixedCoreProcesses `
                        -RunContext $currentRunContext `
                        -ProgressEvidence `
                            ([ref]$currentRunTerminationEvidence)
                }
            }
            else {
                Assert-DNameStopped
            }
            Assert-DNameStopped
            $finalStopVerified = $true
        }
        catch {
            $recoveryErrors.Add(
                "final exact-DName stop failed: $($_.Exception.Message)")
        }
    }
    if ($null -ne $primaryError -and
            -not [string]::IsNullOrEmpty($currentRunId) -and
            $profileDirectoryCreated) {
        try {
            $provisionalProfileInventory =
                @(Get-ProfileInventory `
                    -Directory $remoteProfileDir)
        }
        catch {
            $recoveryErrors.Add(
                "provisional failure profile inventory failed: $($_.Exception.Message)")
        }
    }

    if ($script:settingsMutationInFlight) {
        try {
            Resolve-RunSettingsMutation
        }
        catch {
            $recoveryErrors.Add(
                "ambiguous settings mutation reconciliation failed: $($_.Exception.Message)")
        }
    }

    if ($snapshotCreated) {
        if (-not $finalStopVerified) {
            $recoveryErrors.Add(
                'settings restore withheld because exact-DName stop was not proven')
        }
        else {
            try {
                Restore-SettingsSnapshot
                $restoreVerified = $true
            }
            catch {
                $recoveryErrors.Add(
                    "settings restore failed: $($_.Exception.Message)")
            }
        }
    }

    foreach ($restoreStateContract in @(
        [pscustomobject]@{
            Attempted = $script:restoreStageCreationAttempted
            Current = $script:restoreStageCreationState
            Directory = $remoteRestoreStage
            Allowed = @('owner', 'settings.conf') +
                $script:snapshotKnobNames
            Kind = 'stage'
        },
        [pscustomobject]@{
            Attempted = $script:restoreJournalCreationAttempted
            Current = $script:restoreJournalCreationState
            Directory = $remoteRestoreJournal
            Allowed = @(
                'owner',
                'settings.present',
                'settings.conf'
            ) + $script:snapshotKnobNames
            Kind = 'journal'
        }
    )) {
        if (-not $restoreStateContract.Attempted -or
                $restoreStateContract.Current -ceq 'created') {
            continue
        }
        try {
            $restoreCreationState =
                Get-RemoteOwnedDirectoryState `
                    -Directory $restoreStateContract.Directory `
                    -OwnerName 'owner' `
                    -AllowedNames $restoreStateContract.Allowed
            $normalizedRestoreState =
                $restoreCreationState.ToLowerInvariant()
            if ($restoreCreationState -ceq 'OWNED_SAFE') {
                $normalizedRestoreState =
                    'owned-safe-preserved'
            }
            elseif ($restoreCreationState -cne 'ABSENT') {
                $recoveryErrors.Add(
                    "restore $($restoreStateContract.Kind) creation state is unresolved path=$($restoreStateContract.Directory) state=$restoreCreationState")
            }
            if ($restoreStateContract.Kind -ceq 'stage') {
                $script:restoreStageCreationState =
                    $normalizedRestoreState
            }
            else {
                $script:restoreJournalCreationState =
                    $normalizedRestoreState
            }
        }
        catch {
            if ($restoreStateContract.Kind -ceq 'stage') {
                $script:restoreStageCreationState =
                    'probe-failed'
            }
            else {
                $script:restoreJournalCreationState =
                    'probe-failed'
            }
            $recoveryErrors.Add(
                "restore $($restoreStateContract.Kind) creation reconciliation failed: $($_.Exception.Message)")
        }
    }

    if ($deviceSessionStarted -and $finalStopVerified) {
        foreach ($temporaryPath in $script:remoteTemporaryFiles) {
            try {
                $probe = @(Invoke-Device `
                    "if [ -e '$temporaryPath' ] || [ -L '$temporaryPath' ]; then rm -f '$temporaryPath'; fi; if [ ! -e '$temporaryPath' ] && [ ! -L '$temporaryPath' ]; then echo TEMP_ABSENT; else exit 87; fi")
                if ($probe -notcontains 'TEMP_ABSENT') {
                    throw "temporary path cleanup not confirmed: $temporaryPath"
                }
            }
            catch {
                $recoveryErrors.Add(
                    "temporary file cleanup failed path=$temporaryPath error=$($_.Exception.Message)")
            }
        }
    }

    $safePreflightLockRelease =
        $lockHeld -and
        -not $mutationStarted -and
        -not $snapshotCreated -and
        -not $profileDirectoryCreated -and
        $script:remoteTemporaryFiles.Count -eq 0
    if ($safePreflightLockRelease) {
        try {
            Release-DeviceLock
            $lockHeld = $false
            $preflightLockReleased = $true
        }
        catch {
            $recoveryErrors.Add(
                "preflight lock release failed: $($_.Exception.Message)")
        }
    }

    $safeForProfileCleanup =
        $null -eq $primaryError -and
        $recoveryErrors.Count -eq 0 -and
        $profileCollectionVerified -and
        $restoreVerified -and
        $finalStopVerified -and
        $profileDirectoryCreated
    if ($safeForProfileCleanup) {
        try {
            Remove-ProfileDirectoryVerified `
                -ExpectedRunResults $deviceRunResults
            $remoteProfileCleanupVerified = $true
            $script:profileDirectoryCreationState =
                'cleaned'
        }
        catch {
            $recoveryErrors.Add(
                "profile directory cleanup failed: $($_.Exception.Message)")
        }
    }

    $safeForStateCleanup =
        $null -eq $primaryError -and
        $recoveryErrors.Count -eq 0 -and
        $remoteProfileCleanupVerified -and
        $restoreVerified -and
        $finalStopVerified
    if ($safeForStateCleanup) {
        try {
            Remove-StateDirectoryVerified `
                -Directory $remoteRestoreStage `
                -ExpectedNames @('owner')
            $script:restoreStageCreationState = 'cleaned'
            Remove-StateDirectoryVerified `
                -Directory $remoteRestoreJournal `
                -ExpectedNames (@(
                    'owner',
                    'settings.present',
                    'settings.conf'
                ) + $script:snapshotKnobNames)
            $script:restoreJournalCreationState = 'cleaned'
            $backupExpectedNames = @(
                'owner',
                'settings.present'
            ) + $script:snapshotKnobNames
            if ($script:settingsWasPresent) {
                $backupExpectedNames += 'settings.conf'
            }
            Remove-StateDirectoryVerified `
                -Directory $remoteBackup `
                -ExpectedNames $backupExpectedNames
            $script:snapshotCreationState = 'cleaned'
            if ($lockHeld) {
                Release-DeviceLock
                $lockHeld = $false
            }
        }
        catch {
            $recoveryErrors.Add(
                "collector state cleanup failed: $($_.Exception.Message)")
        }
    }
}

$finalLockStates = @()
if ($deviceSessionStarted -and
        $script:acquisitionAttempted -and
        ($lockHeld -or -not $script:lockAcquisitionReconciled)) {
    foreach ($lockDirectory in @($remoteLock, $interactionAbLock)) {
        $lockState = try {
            Get-DeviceLockOwnershipState -Directory $lockDirectory
        }
        catch {
            'PROBE_FAILED'
        }
        $finalLockStates += [pscustomobject][ordered]@{
            path = $lockDirectory
            state = $lockState
        }
    }
}

$success =
    $null -eq $primaryError -and
    $recoveryErrors.Count -eq 0 -and
    $packagedDescriptorVerified -and
    $installedDescriptorVerified -and
    $installedStageEvidenceVerified -and
    $profileCollectionVerified -and
    $restoreVerified -and
    $finalStopVerified -and
    $remoteProfileCleanupVerified -and
    $script:profileDirectoryCreationState -ceq 'cleaned' -and
    $script:snapshotCreationState -ceq 'cleaned' -and
    $script:restoreStageCreationState -ceq 'cleaned' -and
    $script:restoreJournalCreationState -ceq 'cleaned' -and
    -not $script:settingsMutationInFlight -and
    (-not $script:acquisitionAttempted -or
        $script:lockAcquisitionReconciled) -and
    -not $lockHeld

$resultStatus = if ($success) {
    'pass'
}
else {
    'fail'
}
$collectionStatus = if ($success) {
    if ($BuildFlavor -eq 'Release') {
        if ($unattendedLoadOnly) {
            'release-unattended-load-only-fetched-restored-cleaned'
        }
        else {
            'release-training-fetched-restored-cleaned'
        }
    }
    else {
        if ($unattendedLoadOnly) {
            'debug-unattended-load-only-flush-smoke-fetched-restored-cleaned-excluded'
        }
        else {
            'debug-flush-smoke-fetched-restored-cleaned-excluded'
        }
    }
}
else {
    'failed-evidence-preserved'
}
$preservedSettingsBackup = if (-not $success -and
        $script:snapshotCreationAttempted -and
        $script:snapshotCreationState -notin @(
            'absent',
            'cleaned'
        )) {
    $remoteBackup
}
else {
    ''
}
$preservedLock = (@($finalLockStates | Where-Object {
            $_.state -cne 'ABSENT'
        } | ForEach-Object {
            $_.path
        }) -join ';')
$preservedProfileDirectory = if (-not $success -and
        $script:profileDirectoryCreationAttempted -and
        $script:profileDirectoryCreationState -notin @(
            'absent',
            'cleaned',
            'cleaned-partial'
        ) -and -not $remoteProfileCleanupVerified) {
    $remoteProfileDir
}
else {
    ''
}
$primaryErrorMessage = if ($null -eq $primaryError) {
    ''
}
else {
    $primaryError.Exception.Message
}
if (-not $success) {
    foreach ($failedRun in $runResults) {
        $failedRun | Add-Member -NotePropertyName `
            intended_release_merge_candidate `
            -NotePropertyValue `
                ([bool]$failedRun.release_merge_candidate)
        $failedRun | Add-Member -NotePropertyName intended_weight `
            -NotePropertyValue ([int]$failedRun.weight)
        $failedRun.release_merge_candidate = $false
        $failedRun.weight = 0
    }
}

$provisionalProfileCount =
    @($provisionalProfileInventory).Count
$provisionalProfileBytes =
    Get-InventoryBytes `
        -Inventory @($provisionalProfileInventory)
$reportedProfileCount =
    $totalProfileCount + $provisionalProfileCount
$reportedProfileBytes =
    $totalProfileBytes + $provisionalProfileBytes
$failureRunEvidence = if (-not $success -and
        -not [string]::IsNullOrEmpty($currentRunId)) {
    [pscustomobject][ordered]@{
        run_id = $currentRunId
        merge_candidate = $false
        weight = 0
        map_records = if ($null -eq $currentRunContext) {
            @()
        }
        else {
            $currentRunContext.MapRecords.ToArray()
        }
        cooperative_flush_evidence =
            $currentRunFlushEvidence
        network_dump_attempted_once = if (
            $null -eq $currentRunContext) {
            $false
        }
        else {
            [bool]$currentRunContext.NetworkDumpAttempted
        }
        network_dump_target_pid = if (
            $null -eq $currentRunContext) {
            0
        }
        else {
            [int]$currentRunContext.NetworkDumpTargetPid
        }
        network_dump_signal_delivered = if (
            $null -eq $currentRunContext) {
            $false
        }
        else {
            [bool]$currentRunContext.NetworkDumpSignalDelivered
        }
        network_dump_verified = if (
            $null -eq $currentRunContext) {
            $false
        }
        else {
            [bool]$currentRunContext.NetworkDumpVerified
        }
        network_dump_evidence = if (
            $null -eq $currentRunContext) {
            $null
        }
        else {
            $currentRunContext.NetworkDumpEvidence
        }
        termination_evidence = if (
            $null -ne $currentRunTerminationEvidence
        ) {
            $currentRunTerminationEvidence
        }
        elseif ($null -ne $currentRunContext) {
            $currentRunContext.TerminationEvidence
        }
        else {
            $null
        }
        term_attempted_once = if ($null -eq $currentRunContext) {
            $false
        }
        else {
            [bool]$currentRunContext.TermAttempted
        }
        term_target_pid = if ($null -eq $currentRunContext) {
            0
        }
        else {
            [int]$currentRunContext.TermTargetPid
        }
        provisional_profile_count =
            $provisionalProfileCount
        provisional_profile_bytes =
            $provisionalProfileBytes
        provisional_profiles =
            @($provisionalProfileInventory)
    }
}
else {
    $null
}
if ($unattendedLoadOnly -and
        $null -ne $failureRunEvidence) {
    $failureOperatorAttestations = if (
        $null -eq $currentRunContext) {
        @()
    }
    else {
        $currentRunContext.OperatorAttestations.ToArray()
    }
    $failureUnattendedLoadEvidence = if (
        $null -eq $currentRunContext) {
        $null
    }
    else {
        $currentRunContext.UnattendedLoadEvidence
    }
    $failureRunEvidence | Add-Member -NotePropertyName `
        operator_attestations -NotePropertyValue `
        $failureOperatorAttestations
    $failureRunEvidence | Add-Member -NotePropertyName `
        unattended_load_evidence -NotePropertyValue `
        $failureUnattendedLoadEvidence
}
$cooperativeProfileContract = if ($continueRelease) {
    [pscustomobject][ordered]@{
        contract_scope =
            'immutable-prefix-r01-r05-new-suffix-r07'
        prefix_run_ids = @($continuationAdoptedRunIds)
        suffix_run_ids = @($continuationNewRunIds)
        total_successful_runs = 6
        minimum_total_profiles = 5
        maximum_total_profiles = 6
        profile_count_ranges = $expectedProfileCountRanges
        exact_normalized_profiles_per_run = 5
        exact_total_normalized_profiles = 30
        actual_total_normalized_profiles =
            $normalizedProfileCount
        exact_total_engine_large_profiles = 18
        actual_total_engine_large_profiles =
            $engineLargeProfileCount
        minimum_large_profile_bytes_per_role =
            $minimumLargeProfileBytes
        maximum_optional_tiny_profile_bytes =
            $maximumTinyProfileBytes
        fixed_network_signal_name =
            $networkProfileSignalName
        fixed_network_signal_number =
            $networkProfileSignalNumber
        pre_signal_profile_root_empty_required = $true
        pre_term_network_large_stable_samples = 3
        only_fixed_network_receives_usr2 = $true
        only_fixed_ui_receives_term = $true
        network_signal_precedes_ui_term = $true
        debugger_injected_dump_allowed = $false
        missing_optional_web_tiny_profiles_synthesized =
            $false
        profile_copy_or_duplication_allowed = $false
        forced_device_termination_allowed = $false
        app_drain_requires_pid_shape = $true
        app_drain_requires_web_child_exit = $true
        app_drain_allows_predumped_network_alive = $true
        collector_requires_final_exact_dname_exit = $true
        app_drain_stable_samples = 3
        app_drain_sample_interval_nominal_ms = 1000
        app_drain_max_ms = 120000
        llvm17_individual_validation_required = $true
    }
}
else {
    [pscustomobject][ordered]@{
        minimum_total_profiles = 5
        maximum_total_profiles = 6
        profile_count_ranges = $expectedProfileCountRanges
        exact_normalized_profiles_per_run = 5
        minimum_large_profile_bytes_per_role =
            $minimumLargeProfileBytes
        maximum_optional_tiny_profile_bytes =
            $maximumTinyProfileBytes
        fixed_network_signal_name = $networkProfileSignalName
        fixed_network_signal_number =
            $networkProfileSignalNumber
        pre_signal_profile_root_empty_required = $true
        pre_term_network_large_stable_samples = 3
        only_fixed_network_receives_usr2 = $true
        only_fixed_ui_receives_term = $true
        network_signal_precedes_ui_term = $true
        debugger_injected_dump_allowed = $false
        forced_device_termination_allowed = $false
        app_drain_requires_pid_shape = $true
        app_drain_requires_web_child_exit = $true
        app_drain_allows_predumped_network_alive = $true
        collector_requires_final_exact_dname_exit = $true
        app_drain_stable_samples = 3
        app_drain_sample_interval_nominal_ms = 1000
        app_drain_max_ms = 120000
        llvm17_individual_validation_required = $true
    }
}

$result = [pscustomobject][ordered]@{
    schema_version = 7
    schema =
        'bb10browser44-wpe2444-e2-pgo-training-collector-v7'
    created_utc = [DateTime]::UtcNow.ToString('o')
    status = $resultStatus
    collection_status = $collectionStatus
    mergeable = [bool]($success -and
        $BuildFlavor -eq 'Release' -and
        -not $unattendedLoadOnly)
    profile_policy = $profilePolicy
    collector_sha256 = $collectorSha256
    collector_relative_path =
        'tools/windows/Collect-WPE2444PgoTraining.ps1'
    local_fixture_bar_path = $localFixtureBarPath
    local_fixture_installed_path = $installedLocalFixture
    local_fixture_url = $localFixtureUrl
    local_fixture_bytes = [long]$localFixtureEvidence.bytes
    local_fixture_sha256 = $localFixtureSha256
    local_fixture_packaged_sha256 = $localFixtureSha256
    local_fixture_installed_sha256 = $installedLocalFixtureSha256
    local_fixture_installed_verified = $installedLocalFixtureVerified
    local_fixture_in_page_synthetic_events = $true
    pgo_stage = 'e2-generate'
    pgo_mode = 'generate'
    runtime_app_version = $runtimeAppVersion
    package_profile = $packageProfile
    pgo_session = $PgoSession
    pgo_profile_pattern = $pgoProfilePattern
    pgo_profile_file = $expectedProfileFile
    jit_training_policy = $jitTrainingPolicy
    jit_training = [pscustomobject][ordered]@{
        requested_policy = $JitPolicy
        tier = if ($JitPolicy -ceq 'hot-baseline') {
            'baseline'
        }
        else {
            'off'
        }
        baseline_threshold = if (
            $JitPolicy -ceq 'hot-baseline'
        ) {
            [int]$HotBaselineThreshold
        }
        else {
            'default'
        }
        dfg = $false
        concurrent = $false
        regexp = $false
        policy_scale_percent = 100
        webassembly = $false
        compile_reporting = $false
        sampling_profiler = $false
    }
    profile_dump_method = if ($continueRelease) {
        $continuationProfileDumpMethod
    }
    else {
        $profileDumpMethod
    }
    stop_timeout_seconds = $StopTimeoutSeconds
    inventory_timeout_seconds = $InventoryTimeoutSeconds
    cooperative_profile_contract =
        $cooperativeProfileContract
    llvm17_image_ref = $llvmImageRef
    llvm17_image_id = $llvmImageId
    profile_runtime_sha256 = $expected.profile_runtime
    parent_e1_git_head = $parentE1GitHead
    parent_e1_webkit_sha256 = $parentE1WebKitSha256
    build_id = $ExpectedBuildId
    flavor = $BuildFlavor
    build_flavor = $BuildFlavor
    debug_profiles_excluded = [bool]($BuildFlavor -eq 'Debug')
    release_profiles_merge_candidates =
        [bool]($success -and
            $BuildFlavor -eq 'Release' -and
            -not $unattendedLoadOnly)
    dname = $DName
    application_id = $applicationId
    device_host = $DeviceHost
    bar_rel = $BarRel
    provenance_rel = $ProvenanceRel
    winner_settings_rel = $WinnerSettingsRel
    provenance_sha256 = $expected.provenance
    bar_sha256 = $expected.bar
    entry_sha256 = $expected.entry
    engine_sha256 = $expected.engine
    settings_sha256 = $expected.settings
    installed_entry_sha256 = $expected.entry
    installed_engine_sha256 = $expected.engine
    installed_settings_sha256 = $expected.settings
    winner_settings_sha256 = $expected.winner_settings
    package_descriptor_sha256 = $packageDescriptorSha256
    package_descriptor_name = $packageDescriptorName
    package_descriptor_bar_path = $packageDescriptorEntryPath
    installed_descriptor_path = $installedDescriptor
    pgo_active_authority = $expectedE2RepairAuthority
    pgo_stage_manifest = $stageEvidence.active_manifest.name
    pgo_stage_manifest_sha256 =
        $stageEvidence.active_manifest.sha256
    pgo_stage_artifact_gate =
        $stageEvidence.active_artifact_gate.name
    pgo_stage_artifact_gate_sha256 =
        $stageEvidence.active_artifact_gate.sha256
    pgo_stage_library_hash_manifest =
        $stageEvidence.active_install_hash_manifest.name
    pgo_stage_library_hash_manifest_sha256 =
        $stageEvidence.active_install_hash_manifest.sha256
    pgo_stage_staged_hash_manifest =
        $stageEvidence.staged_hash_manifest.name
    pgo_stage_staged_hash_manifest_sha256 =
        $stageEvidence.staged_hash_manifest.sha256
    pgo_stage_tools_hash_manifest = 'none'
    pgo_stage_tools_hash_manifest_sha256 = 'none'
    e2_postbuild_finalization_manifest = 'none'
    e2_postbuild_finalization_manifest_sha256 = 'none'
    pgo_engine_recompiled_during_finalization = 'none'
    e2_repair_complete = $stageEvidence.repair_complete.name
    e2_repair_complete_sha256 =
        $stageEvidence.repair_complete.sha256
    e2_repair_profile = $expectedE2RepairProfile
    e2_repair_source_tree_sha256 =
        $expectedE2RepairSourceTreeSha256
    e2_repair_build_checkpoint_sha256 =
        $stageEvidence.repair_build_checkpoint.sha256
    e2_repair_active_engine_sha256 =
        $expectedE2RepairEngineSha256
    e2_repair_active_web_process_sha256 =
        $expectedE2RepairWebProcessSha256
    e2_repair_active_network_process_sha256 =
        $expectedE2RepairNetworkProcessSha256
    e2_repair_active_injected_bundle_sha256 =
        $expectedE2RepairInjectedBundleSha256
    e2_repair_parent_r3_evidence_index =
        $stageEvidence.parent_r3_index.name
    e2_repair_parent_r3_evidence_index_sha256 =
        $stageEvidence.parent_r3_index.sha256
    e2_repair_parent_r3_archive_entry_count =
        [int64]$parentArchiveEntryCount
    e2_repair_parent_r3_archive_tree_sha256 =
        $expectedE2ParentR3ArchiveTreeSha256
    e2_repair_tool_git_head = $e2RepairToolGitHead
    e2_repair_tool_tree = $e2RepairToolTree
    e2_repair_tool_bundle_sha256 =
        $e2RepairToolBundleSha256
    e2_repair_tool_archive_sha256 =
        $e2RepairToolArchiveSha256
    e2_repair_volume_owner = $expectedE2RepairVolumeOwner
    e2_parent_r3_volume_owner =
        $expectedE2ParentR3VolumeOwner
    e2_repair_shell_sha256 = $expectedE2RepairShellSha256
    e2_repair_engine_recompiled =
        [int64]$e2RepairEngineRecompiled
    e2_repair_engine_relinked =
        [int64]$e2RepairEngineRelinked
    e2_repair_explicit_profile_dump =
        $expectedE2RepairExplicitDump
    e2_parent_r3_evidence_role = 'lineage-only'
    e2_parent_r3_profile = $expectedE2ParentR3Profile
    e2_parent_r3_engine_sha256 =
        $expectedE2ParentR3EngineSha256
    e2_parent_r3_web_process_sha256 =
        $expectedE2ParentR3WebProcessSha256
    e2_parent_r3_network_process_sha256 =
        $expectedE2ParentR3NetworkProcessSha256
    e2_parent_r3_build_manifest =
        $stageEvidence.parent_r3_manifest.name
    e2_parent_r3_build_manifest_sha256 =
        $stageEvidence.parent_r3_manifest.sha256
    e2_parent_r3_artifact_gate =
        $stageEvidence.parent_r3_artifact_gate.name
    e2_parent_r3_artifact_gate_sha256 =
        $stageEvidence.parent_r3_artifact_gate.sha256
    e2_parent_r3_complete =
        $stageEvidence.parent_r3_complete.name
    e2_parent_r3_complete_sha256 =
        $stageEvidence.parent_r3_complete.sha256
    e2_parent_r3_postbuild =
        $stageEvidence.parent_r3_postbuild.name
    e2_parent_r3_postbuild_sha256 =
        $stageEvidence.parent_r3_postbuild.sha256
    e2_parent_r3_library_hash_manifest =
        $stageEvidence.parent_r3_library_hash_manifest.name
    e2_parent_r3_library_hash_manifest_sha256 =
        $stageEvidence.parent_r3_library_hash_manifest.sha256
    e2_parent_r3_tools_hash_manifest =
        $stageEvidence.parent_r3_tools_hash_manifest.name
    e2_parent_r3_tools_hash_manifest_sha256 =
        $stageEvidence.parent_r3_tools_hash_manifest.sha256
    e2_parent_r3_component_hash_policy =
        'match-parent-engine'
    pgo_allocator_policy = $pgoAllocatorPolicy
    pgo_allocator_evidence =
        $stageEvidence.parent_r3_allocator_evidence.name
    pgo_allocator_evidence_sha256 =
        $stageEvidence.parent_r3_allocator_evidence.sha256
    pgo_allocator_evidence_role = 'parent-r3-lineage-only'
    pgo_allocator_build_graph_sha256 =
        $parentAllocatorBuildGraphSha256
    pgo_stage_source_engine_sha256 = $pgoStageSourceEngineSha256
    pgo_stage_staged_engine_sha256 = $pgoStageStagedEngineSha256
    installed_web_process_sha256 =
        $installedRepairHashes.web_process
    installed_network_process_sha256 =
        $installedRepairHashes.network_process
    installed_injected_bundle_sha256 =
        $installedRepairHashes.injected_bundle
    packaged_descriptor_verified = $packagedDescriptorVerified
    installed_descriptor_verified = $installedDescriptorVerified
    descriptor_time_llvm_profile_file_verified =
        [bool]($packagedDescriptorVerified -and
            $installedDescriptorVerified)
    installed_stage_evidence_verified = $installedStageEvidenceVerified
    installed_stage_evidence_relative_directory =
        'installed-build-provenance'
    physical_input_injected = $false
    manual_attestation_required = $manualAttestationRequired
    privacy = 'no-dom-no-session-no-cookie-no-typed-text-capture'
    preflight_display_brightness = $preflightBrightness
    windows_free_bytes_before = $windowsFreeBefore
    storage_samples = $storageSamples
    settings_was_present = $script:settingsWasPresent
    settings_snapshot_knob_names = $script:snapshotKnobNames
    settings_snapshot_hashes = $script:snapshotHashes
    settings_snapshot_created = $snapshotCreated
    settings_snapshot_creation_attempted =
        $script:snapshotCreationAttempted
    settings_snapshot_creation_state =
        $script:snapshotCreationState
    last_applied_settings_sha256 = if (
        $null -eq $script:lastAppliedSettingsHash
    ) {
        'none'
    }
    else {
        $script:lastAppliedSettingsHash
    }
    settings_mutation_in_flight =
        $script:settingsMutationInFlight
    intended_settings_sha256 = if (
        $null -eq $script:intendedSettingsHash
    ) {
        'none'
    }
    else {
        $script:intendedSettingsHash
    }
    settings_restore_verified = $restoreVerified
    device_mutation_started = $mutationStarted
    device_lock_acquisition_attempted =
        $script:acquisitionAttempted
    device_lock_acquisition_reconciled =
        $script:lockAcquisitionReconciled
    device_lock_final_states = $finalLockStates
    preflight_lock_released = $preflightLockReleased
    final_exact_dname_stop_verified = $finalStopVerified
    profile_collection_verified = $profileCollectionVerified
    remote_profile_cleanup_verified =
        $remoteProfileCleanupVerified
    remote_profile_creation_attempted =
        $script:profileDirectoryCreationAttempted
    remote_profile_creation_state =
        $script:profileDirectoryCreationState
    restore_stage_creation_attempted =
        $script:restoreStageCreationAttempted
    restore_stage_creation_state =
        $script:restoreStageCreationState
    restore_journal_creation_attempted =
        $script:restoreJournalCreationAttempted
    restore_journal_creation_state =
        $script:restoreJournalCreationState
    remote_profile_directory = $remoteProfileDir
    preserved_profile_directory = $preservedProfileDirectory
    preserved_settings_backup = $preservedSettingsBackup
    preserved_restore_stage = if (-not $success -and
        $script:restoreStageCreationAttempted -and
        $script:restoreStageCreationState -notin @(
            'absent',
            'cleaned'
        )) {
        $remoteRestoreStage
    }
    else {
        ''
    }
    preserved_restore_journal = if (-not $success -and
        $script:restoreJournalCreationAttempted -and
        $script:restoreJournalCreationState -notin @(
            'absent',
            'cleaned'
        )) {
        $remoteRestoreJournal
    }
    else {
        ''
    }
    preserved_lock = $preservedLock
    profile_count = $reportedProfileCount
    profile_bytes = $reportedProfileBytes
    completed_profile_count = $totalProfileCount
    completed_profile_bytes = $totalProfileBytes
    provisional_profile_count =
        $provisionalProfileCount
    provisional_profile_bytes =
        $provisionalProfileBytes
    failure_run_evidence = $failureRunEvidence
    runs = $runResults
    primary_error = $primaryErrorMessage
    recovery_errors = $recoveryErrors.ToArray()
    result_directory = $work
}

if ($continueRelease) {
    $result | Add-Member -NotePropertyName `
        release_continuation `
        -NotePropertyValue `
            $continuationImport.release_continuation
}

if ($unattendedLoadOnly) {
    $result | Add-Member -NotePropertyName collection_mode `
        -NotePropertyValue 'unattended-load-only'
    $result | Add-Member -NotePropertyName collection_policy `
        -NotePropertyValue $collectionPolicy
    $result | Add-Member -NotePropertyName promotion_scope `
        -NotePropertyValue $promotionScope
    $result | Add-Member -NotePropertyName `
        operator_interaction_requested -NotePropertyValue $false
    $result | Add-Member -NotePropertyName `
        collector_input_injected -NotePropertyValue $false
    $result | Add-Member -NotePropertyName `
        physical_user_interaction_observed `
        -NotePropertyValue 'not-monitored'
    $result | Add-Member -NotePropertyName `
        navigation_completion_verified -NotePropertyValue $false
    $result | Add-Member -NotePropertyName `
        load_observation_policy `
        -NotePropertyValue $loadObservationPolicy
    $result | Add-Member -NotePropertyName `
        canonical_promotion_allowed -NotePropertyValue $false
    $result | Add-Member -NotePropertyName `
        candidate_merge_eligible -NotePropertyValue (
            [bool]($success -and
                $BuildFlavor -eq 'Release'))
    $result | Add-Member -NotePropertyName `
        candidate_release_profiles_merge_candidates `
        -NotePropertyValue (
            [bool]($success -and
                $BuildFlavor -eq 'Release'))
    $result | Add-Member -NotePropertyName `
        profile_shutdown_drain_policy `
        -NotePropertyValue `
            'view-close-750ms-ui1-network1to2-web3-web-exit-stable-or-120000ms-v5'
    $result | Add-Member -NotePropertyName `
        view_close_drain_ms -NotePropertyValue 750
    $result | Add-Member -NotePropertyName `
        process_close_drain_ms -NotePropertyValue 120000
}

[IO.File]::WriteAllText(
    $(if ($success) { $finalManifestPath } else { $failureManifestPath }),
    (($result | ConvertTo-Json -Depth 14) + "`n"),
    $utf8NoBom)

if (-not $success) {
    $primaryMessage = if ($null -eq $primaryError) {
        'none'
    }
    else {
        $primaryError.Exception.Message
    }
    $preservedRestoreStage = "$($result.preserved_restore_stage)"
    $preservedRestoreJournal = "$($result.preserved_restore_journal)"
    throw "PGO collection failed; evidence preserved profile_dir=$preservedProfileDirectory settings_backup=$preservedSettingsBackup restore_stage=$preservedRestoreStage restore_journal=$preservedRestoreJournal lock=$preservedLock result=$failureManifestPath primary=$primaryMessage recovery=$($recoveryErrors -join ' | ')"
}

if ($BuildFlavor -eq 'Release') {
    if ($unattendedLoadOnly) {
        Write-Output `
            "WPE2444_E2_PGO_RELEASE_UNATTENDED_LOAD_ONLY_OK profiles=$totalProfileCount bytes=$totalProfileBytes result=$finalManifestPath"
    }
    else {
        Write-Output `
            "WPE2444_E2_PGO_RELEASE_TRAINING_OK profiles=$totalProfileCount bytes=$totalProfileBytes result=$finalManifestPath"
    }
}
else {
    if ($unattendedLoadOnly) {
        Write-Output `
            "WPE2444_E2_PGO_DEBUG_UNATTENDED_LOAD_ONLY_FLUSH_SMOKE_OK excluded_from_merge=true profiles=$totalProfileCount bytes=$totalProfileBytes result=$finalManifestPath"
    }
    else {
        Write-Output `
            "WPE2444_E2_PGO_DEBUG_FLUSH_SMOKE_OK excluded_from_merge=true profiles=$totalProfileCount bytes=$totalProfileBytes result=$finalManifestPath"
    }
}
