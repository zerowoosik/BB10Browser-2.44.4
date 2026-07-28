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
    [int]$StopTimeoutSeconds = 60,

    [ValidateRange(10, 120)]
    [int]$InventoryTimeoutSeconds = 30,

    [ValidateSet('169.254.0.1')]
    [string]$DeviceHost = '169.254.0.1',

    [ValidateSet('root')]
    [string]$DeviceUser = 'root',

    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk',

    [ValidateSet('C:\bbndk_api\host_10_3_1_12\win32\x86\usr\bin\ntoarm-gdb.exe')]
    [string]$GdbPath =
        'C:\bbndk_api\host_10_3_1_12\win32\x86\usr\bin\ntoarm-gdb.exe',

    [ValidateSet('C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142\native\BB10Browser44')]
    [string]$GdbUiExecutable =
        'C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142\native\BB10Browser44',

    [ValidateSet('C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142\native\libexec\wpe-webkit-2.0\WPEWebProcess.bin')]
    [string]$GdbWebExecutable =
        'C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142\native\libexec\wpe-webkit-2.0\WPEWebProcess.bin',

    [ValidateSet('C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142\native\libexec\wpe-webkit-2.0\WPENetworkProcess.bin')]
    [string]$GdbNetworkExecutable =
        'C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142\native\libexec\wpe-webkit-2.0\WPENetworkProcess.bin',

    [ValidateSet('C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142-release\native\BB10Browser44')]
    [string]$GdbReleaseUiExecutable =
        'C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142-release\native\BB10Browser44',

    [ValidateSet('C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142-release\native\libexec\wpe-webkit-2.0\WPEWebProcess.bin')]
    [string]$GdbReleaseWebExecutable =
        'C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142-release\native\libexec\wpe-webkit-2.0\WPEWebProcess.bin',

    [ValidateSet('C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142-release\native\libexec\wpe-webkit-2.0\WPENetworkProcess.bin')]
    [string]$GdbReleaseNetworkExecutable =
        'C:\bb10dev\BB10Browser44\.bb10-build\pgo-gdb-symbols-b142-release\native\libexec\wpe-webkit-2.0\WPENetworkProcess.bin',

    [ValidateSet(41205)]
    [int]$PdebugPort = 41205,

    [ValidatePattern('^(?:|[0-9]{8}-[0-9]{6}-[0-9a-f]{8})$')]
    [string]$ResumeDebugToken = '',

    [switch]$ResumeDebugCheckpointAttested
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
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
    'one-shot-pdebug-gdb-return-gadget-v5-thread-aware'
$profileDumpOffset = [uint64]0x053d2880
$profileDumpReturnGadgetOffset = [uint64]0x053d30de
$profileDumpReturnGadgetHalfword = '4770'
$profileDumpFilenameStateOffset = [uint64]0x06e9f4b8
$profileDumpProfileDumpedOffset = [uint64]0x06e9f574
$profileDumpExpectedHalfwords = @(
    'b5d0',
    'af02',
    '480c',
    '490d',
    '4478',
    '4479',
    '6800',
    'f8d1'
)
$profileDumpExpectedOpcodeCsv =
    $profileDumpExpectedHalfwords -join ','
$profileDumpModulePolicy =
    'runtime-resolved-single-nonzero-profile-per-pid'
$profileDumpObservedUiExitModuleBaseline =
    '2511694450814896673_0'
$profileDumpSourceEngineSha256 =
    'ae5fc45854fe22309962dafc6de7e1826c044eccb45fe0ace927135a32ba3943'
$profileDumpStagedEngineSha256 =
    '9236bffaeeec497c20aa1be4885953c075daf47f4343b0985fcf93f4763d3131'
$profileDumpGdbSha256 =
    '5ad38cc53f47289ed939760fb4601aae84ada21542a93de244979cc737e992e5'
$profileDumpPdebugSha256 =
    'e71a4780717f0314ea64c17584bd0ea2ff73c98d616d6291261e5f95b66b91ca'
$profileDumpGdbProgramContractsByFlavor = [ordered]@{
    Debug = [ordered]@{
        ui = [ordered]@{
            path = $GdbUiExecutable
            sha256 =
                '499f947138bc7607cd7964252a977102145ee5157756599dcd14d83be3fa117e'
        }
        web = [ordered]@{
            path = $GdbWebExecutable
            sha256 =
                '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
        }
        network = [ordered]@{
            path = $GdbNetworkExecutable
            sha256 =
                'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
        }
    }
    Release = [ordered]@{
        ui = [ordered]@{
            path = $GdbReleaseUiExecutable
            sha256 =
                'a9db22f744e13c898dd781b5ca3b8e3ff76e86e0c7674b2d5053524da6c992a8'
        }
        web = [ordered]@{
            path = $GdbReleaseWebExecutable
            sha256 =
                '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
        }
        network = [ordered]@{
            path = $GdbReleaseNetworkExecutable
            sha256 =
                'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
        }
    }
}
$profileDumpGdbProgramContracts =
    $profileDumpGdbProgramContractsByFlavor[$BuildFlavor]
if ($null -eq $profileDumpGdbProgramContracts) {
    throw "Pinned GDB inferior executable contract is missing for flavor=$BuildFlavor"
}
$pdebugPath = '/usr/bin/pdebug'
$installedNative = "/apps/$DName/native"
$installedEntry = "$installedNative/BB10Browser44"
$installedEngine = "$installedNative/lib/libWPEWebKit-2.0.so.1"
$installedSettings = "$installedNative/data/settings.conf"
$profilePolicy = 'general-web-v1'
$localFixtureAssetName = 'pgo-general-core.html'
$localFixtureBarPath = "native/assets/$localFixtureAssetName"
$installedLocalFixture =
    "$installedNative/assets/$localFixtureAssetName"
$localFixtureUrl = "file://$installedLocalFixture"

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

function Stop-DNameProcesses {
    param(
        [switch]$RequireRunning,
        [switch]$RequireTermSent
    )

    $processes = @(Get-DNameProcesses)
    if ($processes.Count -eq 0) {
        if ($RequireRunning) {
            throw 'Expected the exact DName process set to be running before TERM'
        }
        return [pscustomobject][ordered]@{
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
            exact_dname_exit_verified = $true
            child_exit_verified = $true
            remaining_pids_after = @()
            abrupt_cleanup_used = $false
            elapsed_ms = [long]0
        }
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
        } | Sort-Object pid)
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
    $termOutput = @(Invoke-Device `
        "if kill -TERM $entryPid 2>/dev/null; then echo TERM_SENT:$entryPid; elif [ ! -d '/proc/$entryPid' ]; then echo TERM_RACED:$entryPid; else echo TERM_FAILED:$entryPid; exit 78; fi")
    $termDelivery = if ($termOutput -contains "TERM_SENT:$entryPid") {
        'sent'
    }
    elseif ($termOutput -contains "TERM_RACED:$entryPid") {
        'raced-after-observation'
    }
    else {
        ''
    }
    if ([string]::IsNullOrEmpty($termDelivery)) {
        throw "TERM was not confirmed for exact entry PID=$entryPid"
    }
    if ($RequireTermSent -and $termDelivery -cne 'sent') {
        throw "Training run requires confirmed TERM delivery, not a race: entry_pid=$entryPid"
    }

    $watch = [Diagnostics.Stopwatch]::StartNew()
    $waitSamples = 0
    do {
        Start-Sleep -Milliseconds 250
        $waitSamples++
        $remaining = @(Get-DNameProcesses)
    } while ($remaining.Count -gt 0 -and
        $watch.Elapsed.TotalSeconds -lt $StopTimeoutSeconds)
    $watch.Stop()
    if ($remaining.Count -gt 0) {
        throw "Graceful exact-DName stop timed out after $StopTimeoutSeconds seconds; abrupt cleanup is forbidden: $($remaining.Line -join ' | ')"
    }
    return [pscustomobject][ordered]@{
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
        exact_dname_exit_verified = $true
        child_exit_verified = $true
        remaining_pids_after = @()
        abrupt_cleanup_used = $false
        wait_samples = $waitSamples
        elapsed_ms = [long]$watch.ElapsedMilliseconds
    }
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

function Wait-CoreProcessSet {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $processes = @(Get-DNameProcesses)
        $entries = @($processes | Where-Object { $_.Image -eq $DName })
        $web = @($processes | Where-Object {
                $_.Image.EndsWith(
                    '/WPEWebProcess.bin',
                    [StringComparison]::Ordinal)
            })
        $network = @($processes | Where-Object {
                $_.Image.EndsWith(
                    '/WPENetworkProcess.bin',
                    [StringComparison]::Ordinal)
            })
        if ($entries.Count -eq 1 -and
                $web.Count -ge 1 -and $network.Count -ge 1) {
            $watch.Stop()
            return $processes
        }
        if ($entries.Count -gt 1) {
            throw "More than one entry process exists for DName=$DName"
        }
        Start-Sleep -Milliseconds 500
    } while ($watch.Elapsed.TotalSeconds -lt $LaunchTimeoutSeconds)
    $watch.Stop()
    throw "Core UI/Web/Network process set did not become ready within $LaunchTimeoutSeconds seconds"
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
    $processes = @(Wait-CoreProcessSet)
    $checkpointDirectory =
        Join-Path $RunContext.LocalDirectory "maps\$Checkpoint"
    New-Item -ItemType Directory -Force $checkpointDirectory | Out-Null

    foreach ($process in $processes) {
        $processId = [int]$process.Pid
        [void]$RunContext.ObservedPids.Add($processId)
        $marker = "__BB10_MAP_COMPLETE_$processId"
        $lines = @(Invoke-Device `
            "set -e; pidin -p $processId map 2>/dev/null; echo '$marker'")
        if ($lines.Count -lt 2 -or $lines[-1].Trim() -cne $marker) {
            throw "Process map did not complete checkpoint=$Checkpoint pid=$processId"
        }
        $mapLines = @($lines[0..($lines.Count - 2)])
        $mapPath = Join-Path $checkpointDirectory `
            "pid-$processId-map.txt"
        [IO.File]::WriteAllLines(
            $mapPath,
            [string[]]$mapLines,
            $utf8NoBom)
        $mapHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $mapPath).Hash.ToLowerInvariant()
        # QNX pidin clips the left edge of long map names to its fixed
        # 20-character name column, so libWPEWebKit-2.0.so.1 is reported as
        # WPEWebKit-2.0.so.1. Require the exact map-row shape and accept either
        # the unclipped or observed QNX spelling.
        $mappedEngine = ($mapLines -join "`n") -match
            '(?m)^\s+(?:lib)?WPEWebKit-2[.]0[.]so[.]1\s+@[0-9a-fA-F]+\s+'
        if ($mappedEngine) {
            [void]$RunContext.MappedPids.Add($processId)
        }
        $RunContext.MapRecords.Add([pscustomobject][ordered]@{
                checkpoint = $Checkpoint
                pid = $processId
                image = "$($process.Image)"
                role = Get-ProcessRole -Process $process
                engine_mapped = [bool]$mappedEngine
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
    if ($unmappedCore.Count -gt 0) {
        throw "Instrumented engine is not mapped in every core process checkpoint=$Checkpoint records=$($unmappedCore | ConvertTo-Json -Compress)"
    }
}

function Get-PdebugProcesses {
    return @(Get-PidinRows | Where-Object {
            $_.Image -ceq 'pdebug'
        })
}

function Test-PdebugPortListening {
    $output = @(Invoke-Device `
        "if netstat -an | grep -E '[.]$PdebugPort[[:space:]].*[[:space:]]LISTEN[[:space:]]*$' >/dev/null; then echo LISTENING; else echo NOT_LISTENING; fi")
    if ($output.Count -ne 1 -or
            $output[0].Trim() -cnotin @(
                'LISTENING',
                'NOT_LISTENING'
            )) {
        throw "pdebug port probe was malformed port=$PdebugPort output=$($output -join ' | ')"
    }
    return [bool]($output[0].Trim() -ceq 'LISTENING')
}

function Assert-PdebugIdle {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Stage
    )

    $processes = @(Get-PdebugProcesses)
    if ($processes.Count -ne 0) {
        throw "Foreign or stale pdebug process blocks profile dump stage=$Stage processes=$($processes.Line -join ' | ')"
    }
    if (Test-PdebugPortListening) {
        throw "Foreign or stale pdebug listener blocks profile dump stage=$Stage port=$PdebugPort"
    }
}

function Get-OwnedOneShotPdebugProcesses {
    $pattern =
        "^\s*(?<pid>[1-9][0-9]*)\s+pdebug\s+-1\s+$PdebugPort\s*$"
    return @(Get-PdebugProcesses | Where-Object {
            $_.Line -match $pattern -and
            [int]$_.Pid -eq [int]$Matches['pid']
        })
}

function Get-PdebugLogFdEvidence {
    param(
        [Parameter(Mandatory = $true)]
        [int]$ProcessId,

        [Parameter(Mandatory = $true)]
        [string]$LogFile
    )

    if ($LogFile -notmatch
            '^/var/tmp/bb10browser44-pgo-[A-Za-z0-9-]+-pid-[1-9][0-9]*-(?:ui|web|network)-pdebug[.]log$') {
        throw "Unsafe one-shot pdebug log path: $LogFile"
    }
    $marker = "__BB10_PDEBUG_FDS_COMPLETE_$ProcessId"
    $lines = @(Invoke-Device `
        "set -e; pidin -p $ProcessId fds 2>/dev/null; echo '$marker'")
    if ($lines.Count -lt 2 -or
            $lines[-1].Trim() -cne $marker) {
        throw "pdebug FD inventory did not complete pid=$ProcessId"
    }
    $fdLines = @($lines[0..($lines.Count - 2)])
    $escapedLog = [regex]::Escape($LogFile)
    $matches = @()
    foreach ($line in $fdLines) {
        $match = [regex]::Match(
            "$line",
            "^\s*(?<fd>[12])\s+[0-9]+\s+\S+\s+[0-9]+\s+$escapedLog\s*$")
        if ($match.Success) {
            $matches += [pscustomobject][ordered]@{
                fd = [int]$match.Groups['fd'].Value
                line = "$line"
            }
        }
    }
    $fds = @($matches | ForEach-Object {
            [int]$_.fd
        } | Sort-Object)
    if ($matches.Count -ne 2 -or
            ($fds -join ',') -cne '1,2') {
        throw "pdebug does not own the token-specific stdout/stderr log pid=$ProcessId log=$LogFile fds=$($fdLines -join ' | ')"
    }
    return [pscustomobject][ordered]@{
        pid = $ProcessId
        log_path = $LogFile
        stdout_fd = 1
        stderr_fd = 2
        verified = $true
        inventory_sha256 =
            Get-TextSha256 -Value ($fdLines -join "`n")
        matching_lines = @($matches.line)
    }
}

function Wait-OwnedOneShotPdebugReady {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $allPdebug = @(Get-PdebugProcesses)
        $owned = @(Get-OwnedOneShotPdebugProcesses)
        if ($allPdebug.Count -gt 0 -and
                ($owned.Count -ne 1 -or
                    $allPdebug.Count -ne $owned.Count)) {
            throw "Unexpected pdebug process appeared while starting one-shot listener: $($allPdebug.Line -join ' | ')"
        }
        if ($owned.Count -eq 1) {
            $script:activeOneShotPdebugPid =
                [int]$owned[0].Pid
        }
        if ($owned.Count -eq 1 -and
                (Test-PdebugPortListening)) {
            $watch.Stop()
            return [pscustomobject][ordered]@{
                pid = [int]$owned[0].Pid
                line = "$($owned[0].Line)"
                ready_elapsed_ms = [long]$watch.ElapsedMilliseconds
            }
        }
        Start-Sleep -Milliseconds 100
    } while ($watch.Elapsed.TotalSeconds -lt 10)
    $watch.Stop()
    throw "One-shot pdebug did not become ready port=$PdebugPort"
}

function Wait-OwnedOneShotPdebugExit {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $allPdebug = @(Get-PdebugProcesses)
        $owned = @(Get-OwnedOneShotPdebugProcesses)
        if ($allPdebug.Count -gt 0 -and
                ($owned.Count -ne $allPdebug.Count)) {
            throw "Foreign pdebug process appeared while waiting for one-shot exit: $($allPdebug.Line -join ' | ')"
        }
        $listening = Test-PdebugPortListening
        if ($allPdebug.Count -eq 0 -and -not $listening) {
            $watch.Stop()
            $script:activeOneShotPdebugPid = 0
            return [long]$watch.ElapsedMilliseconds
        }
        Start-Sleep -Milliseconds 100
    } while ($watch.Elapsed.TotalSeconds -lt 15)
    $watch.Stop()
    throw "One-shot pdebug did not exit after GDB detach port=$PdebugPort processes=$($allPdebug.Line -join ' | ') listening=$listening"
}

function Stop-OwnedOneShotPdebug {
    param(
        [Parameter(Mandatory = $true)]
        [string]$OwnerFile,

        [Parameter(Mandatory = $true)]
        [string]$LogFile,

        [switch]$PreserveDiagnostics
    )

    if ($OwnerFile -notmatch
            '^/var/tmp/bb10browser44-pgo-[A-Za-z0-9-]+-pid-[1-9][0-9]*-(?:ui|web|network)-pdebug[.]pid$') {
        throw "Unsafe one-shot pdebug owner path: $OwnerFile"
    }
    if ($LogFile -notmatch
            '^/var/tmp/bb10browser44-pgo-[A-Za-z0-9-]+-pid-[1-9][0-9]*-(?:ui|web|network)-pdebug[.]log$') {
        throw "Unsafe one-shot pdebug log path: $LogFile"
    }
    $ownerState = Get-RemoteRegularFileState -Path $OwnerFile
    $ownerText = ''
    if ($ownerState -ceq 'REGULAR') {
        $ownerLines = @(Invoke-Device "cat '$OwnerFile'")
        if ($ownerLines.Count -ne 1 -or
                $ownerLines[0].Trim() -notmatch
                    "^$([regex]::Escape($token))[|](?<launcher_pid>pending|[1-9][0-9]*)[|](?<owner_pid>pending|[1-9][0-9]*)[|]$PdebugPort$") {
            throw "One-shot pdebug owner file is malformed: $OwnerFile"
        }
        $ownerText = $ownerLines[0].Trim()
    }

    $allPdebug = @(Get-PdebugProcesses)
    if ($allPdebug.Count -eq 0) {
        if (Test-PdebugPortListening) {
            throw "pdebug port remains open without an attributable process port=$PdebugPort"
        }
        if ($ownerState -ceq 'REGULAR' -and
                -not $PreserveDiagnostics) {
            Remove-RemoteFileVerified -Path $OwnerFile
            [void]$script:pdebugDiagnosticFiles.Remove(
                $OwnerFile)
        }
        $script:activeOneShotPdebugPid = 0
        $script:activeOneShotPdebugOwnerFile = ''
        $script:activeOneShotPdebugLogFile = ''
        return
    }
    if ($ownerState -cne 'REGULAR') {
        throw "Refusing to stop pdebug without this run's owner file: $($allPdebug.Line -join ' | ')"
    }

    $owned = @(Get-OwnedOneShotPdebugProcesses)
    if ($owned.Count -ne 1 -or
            $allPdebug.Count -ne $owned.Count) {
        throw "Refusing to stop foreign or ambiguous pdebug process set: $($allPdebug.Line -join ' | ')"
    }
    $ownedPid = [int]$owned[0].Pid
    if ($script:activeOneShotPdebugPid -ne 0 -and
            $script:activeOneShotPdebugPid -ne $ownedPid) {
        throw "Refusing to stop pdebug PID that differs from the launched one active=$($script:activeOneShotPdebugPid) observed=$ownedPid"
    }
    $ownerParts = @($ownerText.Split('|'))
    if ($ownerParts.Count -ne 4) {
        throw "One-shot pdebug owner field count is invalid: $OwnerFile"
    }
    $ownerPidText = $ownerParts[2]
    if ($ownerPidText -cne 'pending' -and
            [int]$ownerPidText -ne $ownedPid) {
        throw "Refusing to stop pdebug PID that differs from owner file owner=$ownerPidText observed=$ownedPid"
    }
    [void](Get-PdebugLogFdEvidence `
        -ProcessId $ownedPid -LogFile $LogFile)
    $pattern = "^[[:space:]]*$ownedPid[[:space:]]+pdebug[[:space:]]+-1[[:space:]]+$PdebugPort[[:space:]]*$"
    $command = "set -e; if [ -d '/proc/$ownedPid' ]; then pidin ar | grep -E '$pattern' >/dev/null; kill -TERM $ownedPid; fi; i=0; while [ -d '/proc/$ownedPid' ]; do i=`$((i + 1)); test `"`$i`" -lt 50; sleep 1; done; if netstat -an | grep -E '[.]$PdebugPort[[:space:]].*[[:space:]]LISTEN[[:space:]]*$' >/dev/null; then exit 91; fi; echo PDEBUG_CLEANUP_OK"
    $output = @(Invoke-Device $command)
    if ($output -notcontains 'PDEBUG_CLEANUP_OK') {
        throw "Owned one-shot pdebug cleanup was not confirmed pid=$ownedPid"
    }
    if (-not $PreserveDiagnostics) {
        Remove-RemoteFileVerified -Path $OwnerFile
        [void]$script:pdebugDiagnosticFiles.Remove(
            $OwnerFile)
    }
    $script:activeOneShotPdebugPid = 0
    $script:activeOneShotPdebugOwnerFile = ''
    $script:activeOneShotPdebugLogFile = ''
}

function Get-PreTermProfileDumpTargets {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext
    )

    $records = @($RunContext.MapRecords | Where-Object {
            $_.checkpoint -ceq 'pre-term' -and
            $_.role -in @('ui', 'web', 'network') -and
            [bool]$_.engine_mapped
        } | Sort-Object pid)
    $duplicatePids = @($records | Group-Object pid |
        Where-Object { $_.Count -ne 1 })
    if ($records.Count -ne 3 -or $duplicatePids.Count -gt 0) {
        throw "Pre-TERM dump target set is incomplete or duplicated run=$($RunContext.Id) records=$($records | ConvertTo-Json -Compress)"
    }

    $uiCount = @($records | Where-Object {
            $_.role -ceq 'ui'
        }).Count
    $webCount = @($records | Where-Object {
            $_.role -ceq 'web'
        }).Count
    $networkCount = @($records | Where-Object {
            $_.role -ceq 'network'
        }).Count
    if ($uiCount -ne 1 -or $webCount -ne 1 -or
            $networkCount -ne 1) {
        throw "Pre-TERM dump requires exactly one UI/Web/Network process run=$($RunContext.Id) ui=$uiCount web=$webCount network=$networkCount"
    }

    $targetPids = @($records | ForEach-Object {
            [int]$_.pid
        } | Sort-Object)
    $historicalMappedPids = @($RunContext.MappedPids |
        ForEach-Object { [int]$_ } | Sort-Object)
    if (($targetPids -join ',') -cne
            ($historicalMappedPids -join ',')) {
        throw "Engine-mapped PID churn is not eligible for training run=$($RunContext.Id) pre_term=$($targetPids -join ',') observed_mapped=$($historicalMappedPids -join ',')"
    }
    return $records
}

function Get-ProfileCksumSnapshot {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Directory,

        [Parameter(Mandatory = $true)]
        [object[]]$Inventory
    )

    $records = @()
    foreach ($profile in @($Inventory | Sort-Object name -CaseSensitive)) {
        $state = Get-DeviceCksum `
            -RemotePath "$Directory/$($profile.name)"
        if ([uint64]$state.bytes -ne [uint64]$profile.bytes) {
            throw "Profile cksum byte count differs from inventory profile=$($profile.name) cksum=$($state.bytes) inventory=$($profile.bytes)"
        }
        $records += [pscustomobject][ordered]@{
            name = "$($profile.name)"
            pid = [int]$profile.pid
            module = "$($profile.module)"
            bytes = [uint64]$state.bytes
            crc = [uint64]$state.crc
        }
    }
    return $records
}

function Get-ProfileCksumCanonical {
    param(
        [AllowEmptyCollection()]
        [object[]]$Snapshot
    )

    return (@($Snapshot | Sort-Object name -CaseSensitive |
            ForEach-Object {
                "$($_.name)|$($_.pid)|$($_.module)|$($_.bytes)|$($_.crc)"
            }) -join "`n")
}

function Assert-ExplicitEngineProfileCoverage {
    param(
        [Parameter(Mandatory = $true)]
        [object[]]$Targets,

        [Parameter(Mandatory = $true)]
        [object[]]$Inventory
    )

    if ($Inventory.Count -ne $Targets.Count) {
        throw "Explicit engine dump must create exactly one profile per target expected=$($Targets.Count) actual=$($Inventory.Count)"
    }
    foreach ($targetRecord in $Targets) {
        $targetPid = [int]$targetRecord.pid
        $matches = @($Inventory | Where-Object {
                [int]$_.pid -eq $targetPid
            })
        if ($matches.Count -ne 1 -or
                [long]$matches[0].bytes -le 0) {
            throw "Explicit engine profile is missing, empty, or ambiguous pid=$targetPid role=$($targetRecord.role) module_policy=$profileDumpModulePolicy matches=$($matches | ConvertTo-Json -Compress)"
        }
    }
}

function Convert-QnxMapSizeToBytes {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Value,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [string]$Unit
    )

    $numeric = [uint64]0
    if (-not [uint64]::TryParse($Value, [ref]$numeric)) {
        throw "Invalid QNX map size value=$Value unit=$Unit"
    }
    $multiplier = switch -CaseSensitive ($Unit) {
        '' { [uint64]1 }
        'K' { [uint64]1024 }
        'M' { [uint64]1048576 }
        'G' { [uint64]1073741824 }
        default {
            throw "Invalid QNX map size unit=$Unit"
        }
    }
    if ($numeric -gt
            ([uint64]::MaxValue / $multiplier)) {
        throw "QNX map size overflows uint64 value=$Value unit=$Unit"
    }
    return [uint64]($numeric * $multiplier)
}

function Get-EngineTextMapping {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$MapLines,

        [Parameter(Mandatory = $true)]
        [int]$ProcessId
    )

    $allMappings = @()
    $namedEngineMappings = @()
    $mapPattern =
        '^\s+(?<image>\S+)\s+@\s*(?<base>[0-9A-Fa-f]{1,8})\s+(?<code>[0-9]+)(?<code_unit>[KMG]?)\s+(?<data>[0-9]+)(?<data_unit>[KMG]?)\s*$'
    foreach ($line in $MapLines) {
        $match = [regex]::Match("$line", $mapPattern)
        if (-not $match.Success) {
            continue
        }
        $mapping = [pscustomobject][ordered]@{
            line = "$line"
            image = $match.Groups['image'].Value
            base = [Convert]::ToUInt64(
                $match.Groups['base'].Value,
                16)
            code_bytes = Convert-QnxMapSizeToBytes `
                -Value $match.Groups['code'].Value `
                -Unit $match.Groups['code_unit'].Value
            data_bytes = Convert-QnxMapSizeToBytes `
                -Value $match.Groups['data'].Value `
                -Unit $match.Groups['data_unit'].Value
        }
        $allMappings += $mapping
        if ($mapping.image -cmatch
                '^(?:lib)?WPEWebKit-2[.]0[.]so[.]1$') {
            $namedEngineMappings += $mapping
        }
    }
    if ($allMappings.Count -lt 1) {
        throw "No executable mapping rows were parsed pid=$ProcessId"
    }
    $minimumEngineTextBytes = [uint64]67108864
    $candidates = @($namedEngineMappings | Where-Object {
            [uint64]$_.code_bytes -ge $minimumEngineTextBytes
        })
    $selectionPolicy = 'named-wpewebkit-large-text'
    if ($candidates.Count -eq 0) {
        $candidates = @($allMappings | Where-Object {
                [uint64]$_.code_bytes -ge
                    $minimumEngineTextBytes -and
                ([uint64]$_.base -band [uint64]0xfff) -eq 0
            })
        $selectionPolicy =
            'unique-largest-large-text-opcode-verified'
    }
    if ($candidates.Count -lt 1) {
        throw "No large engine text mapping candidate was parsed pid=$ProcessId named_rows=$($namedEngineMappings.line -join ' | ')"
    }
    $ordered = @($candidates |
        Sort-Object -Property code_bytes -Descending)
    if ($ordered.Count -gt 1 -and
            [uint64]$ordered[0].code_bytes -eq
                [uint64]$ordered[1].code_bytes) {
        throw "Largest engine text mapping candidate is tied pid=$ProcessId policy=$selectionPolicy rows=$($ordered.line -join ' | ')"
    }
    $selected = $ordered[0]
    Add-Member -InputObject $selected `
        -NotePropertyName selection_policy `
        -NotePropertyValue $selectionPolicy
    if ([uint64]$selected.code_bytes -lt
            $minimumEngineTextBytes) {
        throw "Largest engine text mapping is too small pid=$ProcessId bytes=$($selected.code_bytes)"
    }
    if (([uint64]$selected.base -band [uint64]0xfff) -ne 0) {
        throw "Engine text base is not page aligned pid=$ProcessId base=$($selected.base)"
    }
    if ($profileDumpOffset + [uint64]16 -gt
            [uint64]$selected.code_bytes -or
            $profileDumpReturnGadgetOffset + [uint64]2 -gt
            [uint64]$selected.code_bytes) {
        throw "Profile dump or return gadget offset is outside engine text mapping pid=$ProcessId dump_offset=$profileDumpOffset return_gadget_offset=$profileDumpReturnGadgetOffset code_bytes=$($selected.code_bytes)"
    }
    if ([uint64]$selected.base -gt [uint64]4294967295 -or
            [uint64]$selected.base + $profileDumpOffset +
                [uint64]16 -gt [uint64]4294967295 -or
            [uint64]$selected.base +
                $profileDumpReturnGadgetOffset +
                [uint64]2 -gt [uint64]4294967295) {
        throw "Computed profile dump or return gadget address exceeds QNX ARM address space pid=$ProcessId"
    }
    return $selected
}

function Invoke-OneCoreProfileDump {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext,

        [Parameter(Mandatory = $true)]
        [object]$TargetRecord
    )

    $processId = [int]$TargetRecord.pid
    $role = "$($TargetRecord.role)"
    if ($role -cnotin @('ui', 'web', 'network')) {
        throw "Unsupported profile dump role pid=$processId role=$role"
    }

    $mapRecords = @($RunContext.MapRecords | Where-Object {
            $_.checkpoint -ceq 'pre-term' -and
            [int]$_.pid -eq $processId -and
            "$($_.role)" -ceq $role -and
            [bool]$_.engine_mapped
        })
    if ($mapRecords.Count -ne 1) {
        throw "Expected one verified pre-TERM map record pid=$processId role=$role count=$($mapRecords.Count)"
    }
    $mapPath = Join-Path $RunContext.LocalDirectory `
        "maps\pre-term\pid-$processId-map.txt"
    if (-not (Test-Path -LiteralPath $mapPath -PathType Leaf)) {
        throw "Verified pre-TERM map file is missing pid=$processId path=$mapPath"
    }
    $mapHash = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $mapPath).Hash.ToLowerInvariant()
    if ($mapHash -cne "$($mapRecords[0].map_sha256)") {
        throw "Pre-TERM map SHA changed before dump pid=$processId"
    }

    $engineTextMapping = Get-EngineTextMapping `
        -MapLines ([IO.File]::ReadAllLines($mapPath)) `
        -ProcessId $processId
    $textBase = [uint64]$engineTextMapping.base
    $dumpAddress = $textBase + $profileDumpOffset
    if ($dumpAddress -lt $textBase -or
            ($dumpAddress -band [uint64]1) -ne 0) {
        throw "Profile dump address overflow or alignment failure pid=$processId base=$textBase offset=$profileDumpOffset"
    }
    $thumbCallAddress = $dumpAddress -bor [uint64]1
    $returnGadgetAddress =
        $textBase + $profileDumpReturnGadgetOffset
    if ($returnGadgetAddress -lt $textBase -or
            ($returnGadgetAddress -band [uint64]1) -ne 0) {
        throw "Profile return gadget address overflow or alignment failure pid=$processId base=$textBase offset=$profileDumpReturnGadgetOffset"
    }
    $returnGadgetThumbAddress =
        $returnGadgetAddress -bor [uint64]1
    $filenameStateAddress =
        $textBase + $profileDumpFilenameStateOffset
    $profileDumpedAddress =
        $textBase + $profileDumpProfileDumpedOffset
    foreach ($runtimeAddress in @(
        $filenameStateAddress,
        $profileDumpedAddress
    )) {
        if ($runtimeAddress -lt $textBase -or
                $runtimeAddress -gt [uint64]4294967295) {
            throw "Profile runtime state address overflow pid=$processId address=$runtimeAddress"
        }
    }

    $liveMatches = @(Get-DNameProcesses | Where-Object {
            [int]$_.Pid -eq $processId
        })
    if ($liveMatches.Count -ne 1 -or
            (Get-ProcessRole -Process $liveMatches[0]) -cne $role) {
        throw "Profile dump target changed after pre-TERM map pid=$processId role=$role"
    }
    Assert-PdebugIdle -Stage "before-$($RunContext.Id)-$processId"

    $dumpDirectory = Join-Path `
        $RunContext.LocalDirectory 'profile-dump'
    New-Item -ItemType Directory -Force `
        -Path $dumpDirectory | Out-Null
    $stem = "pid-$processId-$role"
    $gdbCommandPath = Join-Path $dumpDirectory "$stem.gdb"
    $gdbStdoutPath = Join-Path $dumpDirectory "$stem.stdout.txt"
    $gdbStderrPath = Join-Path $dumpDirectory "$stem.stderr.txt"
    $localPdebugLog = Join-Path $dumpDirectory "$stem.pdebug.log"
    foreach ($freshPath in @(
        $gdbCommandPath,
        $gdbStdoutPath,
        $gdbStderrPath,
        $localPdebugLog
    )) {
        if (Test-Path -LiteralPath $freshPath) {
            throw "Fresh profile dump evidence path already exists: $freshPath"
        }
    }

    $opcodeChecks = @()
    for ($opcodeIndex = 0;
            $opcodeIndex -lt $profileDumpExpectedHalfwords.Count;
            $opcodeIndex++) {
        $opcodeChecks +=
            ('$bb10_dump_address[{0}] == 0x{1}' -f
                $opcodeIndex,
                $profileDumpExpectedHalfwords[$opcodeIndex])
    }
    $gdbProgramContract =
        $profileDumpGdbProgramContracts[$role]
    if ($null -eq $gdbProgramContract) {
        throw "Pinned GDB inferior executable is missing for role=$role"
    }
    $gdbProgramPath =
        "$($gdbProgramContract.path)".Replace('\', '/')
    $gdbLines = @(
        'set confirm off',
        'set pagination off',
        'set verbose off',
        'set language c',
        'set remotetimeout 30',
        ('file "{0}"' -f $gdbProgramPath),
        "target qnx ${DeviceHost}:$PdebugPort",
        "attach $processId",
        ('set $bb10_filename_pattern = *(unsigned int *)0x{0:x}' -f
            $filenameStateAddress),
        ('set $bb10_profile_dumped_before = *(unsigned int *)0x{0:x}' -f
            $profileDumpedAddress),
        'printf "BB10_PGO_PROFILE_DUMPED_BEFORE=%u\n", $bb10_profile_dumped_before',
        'if $bb10_filename_pattern != 0',
        'printf "BB10_PGO_FILENAME_PATTERN=%s\n", (char *)$bb10_filename_pattern',
        'else',
        'printf "BB10_PGO_FILENAME_PATTERN=ABSENT\n"',
        'end',
        ('set $bb10_dump_address = (unsigned short *)0x{0:x}' -f
            $dumpAddress),
        ('set $bb10_return_gadget = (unsigned short *)0x{0:x}' -f
            $returnGadgetAddress),
        ('printf "BB10_PGO_OPCODE_OBSERVED=%04x,%04x,%04x,%04x,%04x,%04x,%04x,%04x\n", $bb10_dump_address[0], $bb10_dump_address[1], $bb10_dump_address[2], $bb10_dump_address[3], $bb10_dump_address[4], $bb10_dump_address[5], $bb10_dump_address[6], $bb10_dump_address[7]'),
        'printf "BB10_PGO_RETURN_GADGET_OBSERVED=%04x\n", $bb10_return_gadget[0]',
        ('if {0} && $bb10_return_gadget[0] == 0x{1}' -f
            ($opcodeChecks -join ' && '),
            $profileDumpReturnGadgetHalfword),
        ('printf "BB10_PGO_OPCODE_OK=1\n"'),
        ('printf "BB10_PGO_OPCODE_MATCH={0}\n"' -f
            $profileDumpExpectedOpcodeCsv),
        ('printf "BB10_PGO_RETURN_GADGET_OK={0}\n"' -f
            $profileDumpReturnGadgetHalfword),
        'set $bb10_saved_r0 = (unsigned int)$r0',
        'set $bb10_saved_r1 = (unsigned int)$r1',
        'set $bb10_saved_r2 = (unsigned int)$r2',
        'set $bb10_saved_r3 = (unsigned int)$r3',
        'set $bb10_saved_r4 = (unsigned int)$r4',
        'set $bb10_saved_r5 = (unsigned int)$r5',
        'set $bb10_saved_r6 = (unsigned int)$r6',
        'set $bb10_saved_r7 = (unsigned int)$r7',
        'set $bb10_saved_r8 = (unsigned int)$r8',
        'set $bb10_saved_r9 = (unsigned int)$r9',
        'set $bb10_saved_r10 = (unsigned int)$r10',
        'set $bb10_saved_r11 = (unsigned int)$r11',
        'set $bb10_saved_r12 = (unsigned int)$r12',
        'set $bb10_saved_sp = (unsigned int)$sp',
        'set $bb10_saved_lr = (unsigned int)$lr',
        'set $bb10_saved_pc = (unsigned int)$pc',
        'set $bb10_saved_cpsr = (unsigned int)$cpsr',
        'printf "BB10_PGO_ORIGINAL_CONTEXT=pc:%08x,cpsr:%08x\n", $bb10_saved_pc, $bb10_saved_cpsr',
        'set $bb10_original_resume_address = (unsigned int)$bb10_saved_pc',
        'set $bb10_call_return_pc = (unsigned int)$bb10_saved_pc + 4',
        'if ((unsigned int)$bb10_saved_cpsr & 0x20) != 0',
        'set $bb10_original_resume_address = (unsigned int)$bb10_original_resume_address | 1',
        'set $bb10_call_return_pc = (unsigned int)$bb10_saved_pc + 2',
        'end',
        'set $bb10_call_return_address = (unsigned int)$bb10_call_return_pc',
        'if ((unsigned int)$bb10_saved_cpsr & 0x20) != 0',
        'set $bb10_call_return_address = (unsigned int)$bb10_call_return_address | 1',
        'end',
        'printf "BB10_PGO_RESUME_MATH_OK=1\n"',
        'set $bb10_dump_thread = $_thread',
        'printf "BB10_PGO_DUMP_THREAD=%d\n", $bb10_dump_thread',
        'set scheduler-locking step',
        'printf "BB10_PGO_DUMP_SCHEDULER=step\n"',
        'handle SIGSEGV stop nopass print',
        'handle SIGBUS stop nopass print',
        'handle SIGILL stop nopass print',
        'tbreak *$bb10_call_return_pc if $_thread == $bb10_dump_thread',
        'printf "BB10_PGO_CALL_BEGIN=1\n"',
        'printf "BB10_PGO_REGISTER_CALL=1\n"',
        'set $lr = (unsigned int)$bb10_call_return_address',
        'printf "BB10_PGO_LR_SET=1\n"',
        ('printf "BB10_PGO_PRECALL_CONTEXT=pc:%08x,lr:%08x,sp:%08x,cpsr:%08x,target:0x{0:x},return_pc:%08x\n", $pc, $lr, $sp, $cpsr, $bb10_call_return_pc' -f
            $thumbCallAddress),
        ('jump *0x{0:x}' -f $thumbCallAddress),
        'set scheduler-locking on',
        'printf "BB10_PGO_RECOVERY_SCHEDULER=on\n"',
        'set $bb10_return_thread = $_thread',
        'printf "BB10_PGO_RETURN_THREAD=%d\n", $bb10_return_thread',
        'if $bb10_return_thread == $bb10_dump_thread',
        'printf "BB10_PGO_RETURN_THREAD_OK=1\n"',
        'else',
        'printf "BB10_PGO_RETURN_THREAD_OK=0\n"',
        'end',
        'set $bb10_return_pc = (unsigned int)$r15',
        'set $bb10_dump_rc = (unsigned int)$r0',
        ('set $bb10_profile_dumped_after = *(unsigned int *)0x{0:x}' -f
            $profileDumpedAddress),
        'printf "BB10_PGO_RETURN_CONTEXT=pc:%08x,rc:%d\n", $bb10_return_pc, $bb10_dump_rc',
        'printf "BB10_PGO_PROFILE_DUMPED_AFTER=%u\n", $bb10_profile_dumped_after',
        'if $bb10_return_pc == $bb10_call_return_pc',
        'printf "BB10_PGO_RETURN_OK=1\n"',
        'else',
        'printf "BB10_PGO_RETURN_OK=0\n"',
        'end',
        'delete breakpoints',
        'set $r0 = $bb10_saved_r0',
        'set $r1 = $bb10_saved_r1',
        'set $r2 = $bb10_saved_r2',
        'set $r3 = $bb10_saved_r3',
        'set $r4 = $bb10_saved_r4',
        'set $r5 = $bb10_saved_r5',
        'set $r6 = $bb10_saved_r6',
        'set $r7 = $bb10_saved_r7',
        'set $r8 = $bb10_saved_r8',
        'set $r9 = $bb10_saved_r9',
        'set $r10 = $bb10_saved_r10',
        'set $r11 = $bb10_saved_r11',
        'set $r12 = $bb10_saved_r12',
        'set $sp = (unsigned int)$bb10_saved_sp',
        'set $lr = (unsigned int)$bb10_saved_lr',
        'set $cpsr = (unsigned int)$bb10_saved_cpsr',
        'printf "BB10_PGO_RECOVERY_JUMP_BEGIN=1\n"',
        'tbreak *$bb10_saved_pc if $_thread == $bb10_dump_thread',
        'set $lr = (unsigned int)$bb10_original_resume_address',
        ('jump *0x{0:x}' -f $returnGadgetThumbAddress),
        'set $bb10_recovery_thread = $_thread',
        'printf "BB10_PGO_RECOVERY_THREAD=%d\n", $bb10_recovery_thread',
        'if $bb10_recovery_thread == $bb10_dump_thread',
        'printf "BB10_PGO_RECOVERY_THREAD_OK=1\n"',
        'else',
        'printf "BB10_PGO_RECOVERY_THREAD_OK=0\n"',
        'end',
        'set $bb10_recovery_pc = (unsigned int)$r15',
        'set $bb10_recovery_cpsr = (unsigned int)$cpsr',
        'printf "BB10_PGO_RECOVERY_CONTEXT=pc:%08x,cpsr:%08x\n", $bb10_recovery_pc, $bb10_recovery_cpsr',
        'if $bb10_recovery_pc == $bb10_saved_pc && ($bb10_recovery_cpsr & 0x20) == ($bb10_saved_cpsr & 0x20)',
        'printf "BB10_PGO_RECOVERY_JUMP_OK=1\n"',
        'else',
        'printf "BB10_PGO_RECOVERY_JUMP_OK=0\n"',
        'end',
        'set $lr = (unsigned int)$bb10_saved_lr',
        'set scheduler-locking step',
        'printf "BB10_PGO_DUMP_RC=%d\n", $bb10_dump_rc',
        'printf "BB10_PGO_CALL_END=1\n"',
        'else',
        'printf "BB10_PGO_OPCODE_OK=0\n"',
        'printf "BB10_PGO_OPCODE_MISMATCH\n"',
        'end',
        'detach',
        'printf "BB10_PGO_DETACHED=1\n"',
        'quit'
    )
    if (@($gdbLines | Where-Object {
                $_ -match
                    '^jump [*]0x[0-9a-f]+$'
            }).Count -ne 2 -or
            @($gdbLines | Where-Object {
                $_ -match
                    '^jump [*][$]bb10_'
            }).Count -ne 0 -or
            @($gdbLines | Where-Object {
                $_ -match '[(][(]int [(][*][)][(][)][)]'
            }).Count -ne 0) {
        throw "GDB command must contain one profile dump jump and one recovery jump pid=$processId"
    }
    [IO.File]::WriteAllLines(
        $gdbCommandPath,
        [string[]]$gdbLines,
        $utf8NoBom)
    $gdbCommandSha256 = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $gdbCommandPath).Hash.ToLowerInvariant()

    $remotePdebugLog =
        "/var/tmp/bb10browser44-pgo-$token-$($RunContext.Id)-$stem-pdebug.log"
    $remotePdebugOwner =
        "/var/tmp/bb10browser44-pgo-$token-$($RunContext.Id)-$stem-pdebug.pid"
    [void]$script:pdebugDiagnosticFiles.Add($remotePdebugLog)
    [void]$script:pdebugDiagnosticFiles.Add($remotePdebugOwner)
    $script:activeOneShotPdebugOwnerFile =
        $remotePdebugOwner
    $script:activeOneShotPdebugLogFile =
        $remotePdebugLog
    if ($null -ne $script:currentProfileDumpTarget) {
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName gdb_command_relative_path `
            -NotePropertyValue `
                "runs/$($RunContext.Id)/profile-dump/$stem.gdb"
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName gdb_command_sha256 `
            -NotePropertyValue $gdbCommandSha256
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName gdb_program_path `
            -NotePropertyValue "$($gdbProgramContract.path)"
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName gdb_program_sha256 `
            -NotePropertyValue "$($gdbProgramContract.sha256)"
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName gdb_stdout_relative_path `
            -NotePropertyValue `
                "runs/$($RunContext.Id)/profile-dump/$stem.stdout.txt"
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName gdb_stderr_relative_path `
            -NotePropertyValue `
                "runs/$($RunContext.Id)/profile-dump/$stem.stderr.txt"
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName remote_pdebug_log `
            -NotePropertyValue $remotePdebugLog
        $script:currentProfileDumpTarget | Add-Member `
            -NotePropertyName remote_pdebug_owner `
            -NotePropertyValue $remotePdebugOwner
    }
    $operationError = $null
    $cleanupError = $null
    $pdebugReady = $null
    $pdebugLauncherPid = 0
    $pdebugFdEvidence = $null
    $pdebugExitElapsedMs = [long]0
    $gdbExitCode = -1
    $dumpWatch = [Diagnostics.Stopwatch]::StartNew()
    try {
        if ((Get-RemoteRegularFileState `
                -Path $remotePdebugLog) -cne 'ABSENT') {
            throw "Fresh remote pdebug log already exists: $remotePdebugLog"
        }
        if ((Get-RemoteRegularFileState `
                -Path $remotePdebugOwner) -cne 'ABSENT') {
            throw "Fresh remote pdebug owner already exists: $remotePdebugOwner"
        }
        $startOutput = @(Invoke-Device `
            "set -e; if pidin ar | grep '[p]debug' >/dev/null; then echo PDEBUG_PROCESS_BUSY; exit 90; fi; if netstat -an | grep -E '[.]$PdebugPort[[:space:]].*[[:space:]]LISTEN[[:space:]]*$' >/dev/null; then echo PDEBUG_PORT_BUSY; exit 90; fi; umask 077; echo '$token|pending|pending|$PdebugPort' > '$remotePdebugOwner'; test -f '$remotePdebugOwner'; test ! -L '$remotePdebugOwner'; ( exec pdebug -1 $PdebugPort ) > '$remotePdebugLog' 2>&1 & launcher=`$!; echo '$token|'`$launcher'|pending|$PdebugPort' > '$remotePdebugOwner'; sync; echo PDEBUG_START_REQUESTED:`$launcher")
        if ($startOutput.Count -ne 1 -or
                $startOutput[0] -notmatch
                    '^PDEBUG_START_REQUESTED:(?<launcher>[1-9][0-9]*)$') {
            throw "One-shot pdebug start was not confirmed pid=$processId"
        }
        $pdebugLauncherPid =
            [int]$Matches['launcher']
        $pdebugReady = Wait-OwnedOneShotPdebugReady
        $pdebugFdEvidence = Get-PdebugLogFdEvidence `
            -ProcessId ([int]$pdebugReady.pid) `
            -LogFile $remotePdebugLog
        $pdebugRegistration = @(Invoke-Device `
            "set -e; test -f '$remotePdebugOwner'; test ! -L '$remotePdebugOwner'; test `"`$(cat '$remotePdebugOwner')`" = '$token|$pdebugLauncherPid|pending|$PdebugPort'; pidin ar | grep -E '^[[:space:]]*$($pdebugReady.pid)[[:space:]]+pdebug[[:space:]]+-1[[:space:]]+$PdebugPort[[:space:]]*$' >/dev/null; echo '$token|$pdebugLauncherPid|$($pdebugReady.pid)|$PdebugPort' > '$remotePdebugOwner'; sync; test `"`$(cat '$remotePdebugOwner')`" = '$token|$pdebugLauncherPid|$($pdebugReady.pid)|$PdebugPort'; echo PDEBUG_OWNER_REGISTERED")
        if ($pdebugRegistration -notcontains
                'PDEBUG_OWNER_REGISTERED') {
            throw "One-shot pdebug PID registration failed pid=$processId"
        }

        $gdbProcess = Start-Process -FilePath $GdbPath `
            -ArgumentList @(
                '-nx',
                '-batch',
                '-x',
                $gdbCommandPath
            ) `
            -PassThru -NoNewWindow `
            -RedirectStandardOutput $gdbStdoutPath `
            -RedirectStandardError $gdbStderrPath
        if (-not $gdbProcess.WaitForExit(120000)) {
            $gdbProcess.Kill()
            $gdbProcess.WaitForExit()
            throw "GDB profile dump timed out pid=$processId role=$role"
        }
        $gdbProcess.WaitForExit()
        $gdbExitCode = [int]$gdbProcess.ExitCode
        $pdebugExitElapsedMs = Wait-OwnedOneShotPdebugExit
    }
    catch {
        $operationError = $_
    }
    finally {
        try {
            Stop-OwnedOneShotPdebug `
                -OwnerFile $remotePdebugOwner `
                -LogFile $remotePdebugLog `
                -PreserveDiagnostics:($null -ne
                    $operationError)
        }
        catch {
            $cleanupError = $_
        }
        if ($null -ne $script:currentProfileDumpTarget) {
            foreach ($artifactContract in @(
                [pscustomobject]@{
                    Name = 'gdb_stdout_sha256'
                    Path = $gdbStdoutPath
                },
                [pscustomobject]@{
                    Name = 'gdb_stderr_sha256'
                    Path = $gdbStderrPath
                }
            )) {
                $artifactHash = if (Test-Path `
                        -LiteralPath $artifactContract.Path `
                        -PathType Leaf) {
                    (Get-FileHash -Algorithm SHA256 `
                        -LiteralPath $artifactContract.Path).Hash.ToLowerInvariant()
                }
                else {
                    'absent'
                }
                $script:currentProfileDumpTarget | Add-Member `
                    -NotePropertyName $artifactContract.Name `
                    -NotePropertyValue $artifactHash
            }
        }
        $dumpWatch.Stop()
    }
    if ($null -ne $operationError) {
        $cleanupMessage = if ($null -eq $cleanupError) {
            'none'
        }
        else {
            $cleanupError.Exception.Message
        }
        throw "Explicit profile dump failed pid=$processId role=$role error=$($operationError.Exception.Message) cleanup=$cleanupMessage"
    }
    if ($null -ne $cleanupError) {
        throw "Explicit profile dump cleanup failed pid=$processId role=$role error=$($cleanupError.Exception.Message)"
    }

    $gdbStdout = @([IO.File]::ReadAllLines($gdbStdoutPath))
    $gdbStderr = @([IO.File]::ReadAllLines($gdbStderrPath))
    $opcodeObservedMarker =
        "BB10_PGO_OPCODE_OBSERVED=$profileDumpExpectedOpcodeCsv"
    $opcodeMarker =
        "BB10_PGO_OPCODE_MATCH=$profileDumpExpectedOpcodeCsv"
    $cleanReturnCount = @($gdbStdout |
        Where-Object {
            $_.Trim() -ceq 'BB10_PGO_RETURN_OK=1'
        }).Count
    $recoveredReturnCount = @($gdbStdout |
        Where-Object {
            $_.Trim() -ceq 'BB10_PGO_RETURN_OK=0'
        }).Count
    $returnSignalLines = @($gdbStdout + $gdbStderr |
        Where-Object {
            $_ -match '^Program received signal '
        })
    $cleanReturn =
        $cleanReturnCount -eq 1 -and
        $recoveredReturnCount -eq 0 -and
        $returnSignalLines.Count -eq 0
    $recoveredSemanticReturn =
        $cleanReturnCount -eq 0 -and
        $recoveredReturnCount -eq 1 -and
        $returnSignalLines.Count -eq 1 -and
        $returnSignalLines[0].Trim() -ceq
            'Program received signal SIGSEGV, Segmentation fault.'
    $recoveryMarkersValid =
        @($gdbStdout | Where-Object {
                $_.Trim() -ceq
                    'BB10_PGO_RECOVERY_JUMP_BEGIN=1'
            }).Count -eq 1 -and
        @($gdbStdout | Where-Object {
                $_.Trim() -ceq
                    'BB10_PGO_RECOVERY_JUMP_OK=1'
            }).Count -eq 1
    $dumpThreadLines = @($gdbStdout | Where-Object {
            $_.Trim() -match
                '^BB10_PGO_DUMP_THREAD=(?<thread>[1-9][0-9]*)$'
        })
    $returnThreadLines = @($gdbStdout | Where-Object {
            $_.Trim() -match
                '^BB10_PGO_RETURN_THREAD=(?<thread>[1-9][0-9]*)$'
        })
    $recoveryThreadLines = @($gdbStdout | Where-Object {
            $_.Trim() -match
                '^BB10_PGO_RECOVERY_THREAD=(?<thread>[1-9][0-9]*)$'
        })
    $gdbThread = 0
    $threadMarkersValid = $false
    if ($dumpThreadLines.Count -eq 1 -and
            $returnThreadLines.Count -eq 1 -and
            $recoveryThreadLines.Count -eq 1) {
        $dumpThreadMatch = [regex]::Match(
            $dumpThreadLines[0].Trim(),
            '^BB10_PGO_DUMP_THREAD=(?<thread>[1-9][0-9]*)$')
        $returnThreadMatch = [regex]::Match(
            $returnThreadLines[0].Trim(),
            '^BB10_PGO_RETURN_THREAD=(?<thread>[1-9][0-9]*)$')
        $recoveryThreadMatch = [regex]::Match(
            $recoveryThreadLines[0].Trim(),
            '^BB10_PGO_RECOVERY_THREAD=(?<thread>[1-9][0-9]*)$')
        $gdbThread = [int]$dumpThreadMatch.Groups['thread'].Value
        $threadMarkersValid =
            $gdbThread -gt 0 -and
            [int]$returnThreadMatch.Groups['thread'].Value -eq
                $gdbThread -and
            [int]$recoveryThreadMatch.Groups['thread'].Value -eq
                $gdbThread
    }
    if ($gdbExitCode -ne 0 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq $opcodeObservedMarker
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq $opcodeMarker
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        "BB10_PGO_RETURN_GADGET_OBSERVED=$profileDumpReturnGadgetHalfword"
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        "BB10_PGO_RETURN_GADGET_OK=$profileDumpReturnGadgetHalfword"
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq 'BB10_PGO_OPCODE_OK=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        "BB10_PGO_FILENAME_PATTERN=$expectedProfileFile"
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_PROFILE_DUMPED_BEFORE=0'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq 'BB10_PGO_CALL_BEGIN=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_REGISTER_CALL=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_RESUME_MATH_OK=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_DUMP_SCHEDULER=step'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_RECOVERY_SCHEDULER=on'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_RETURN_THREAD_OK=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_RECOVERY_THREAD_OK=1'
                }).Count -ne 1 -or
            -not $threadMarkersValid -or
            -not ($cleanReturn -or
                $recoveredSemanticReturn) -or
            -not $recoveryMarkersValid -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq
                        'BB10_PGO_PROFILE_DUMPED_AFTER=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq 'BB10_PGO_DUMP_RC=0'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq 'BB10_PGO_CALL_END=1'
                }).Count -ne 1 -or
            @($gdbStdout | Where-Object {
                    $_.Trim() -ceq 'BB10_PGO_DETACHED=1'
                }).Count -ne 1 -or
            @($gdbStdout + $gdbStderr | Where-Object {
                    $_ -match
                        'BB10_PGO_OPCODE_(?:MISMATCH|OK=0)'
                }).Count -ne 0) {
        throw "GDB profile dump markers are invalid pid=$processId role=$role rc=$gdbExitCode stdout=$($gdbStdout -join ' | ') stderr=$($gdbStderr -join ' | ')"
    }

    $postDumpMatches = @(Get-DNameProcesses | Where-Object {
            [int]$_.Pid -eq $processId
        })
    if ($postDumpMatches.Count -ne 1 -or
            (Get-ProcessRole -Process $postDumpMatches[0]) -cne
                $role) {
        throw "Profile dump target exited or changed after GDB detach pid=$processId role=$role"
    }
    [void](Invoke-Device 'sync')
    $profileWatch = [Diagnostics.Stopwatch]::StartNew()
    do {
        $inventory = @(Get-ProfileInventory `
            -Directory $remoteProfileDir)
        $profileMatches = @($inventory | Where-Object {
                [int]$_.pid -eq $processId -and
                [long]$_.bytes -gt 0
            })
        $pidProfiles = @($inventory | Where-Object {
                [int]$_.pid -eq $processId
            })
        if ($profileMatches.Count -eq 1 -and
                $pidProfiles.Count -eq 1) {
            break
        }
        Start-Sleep -Milliseconds 250
    } while ($profileWatch.Elapsed.TotalSeconds -lt
        $InventoryTimeoutSeconds)
    $profileWatch.Stop()
    if ($profileMatches.Count -ne 1 -or
            $pidProfiles.Count -ne 1) {
        throw "Explicit engine profile did not appear uniquely pid=$processId role=$role module_policy=$profileDumpModulePolicy inventory=$($inventory | ConvertTo-Json -Compress)"
    }

    if ((Get-RemoteRegularFileState `
            -Path $remotePdebugLog) -cne 'REGULAR') {
        throw "One-shot pdebug log is missing or unsafe: $remotePdebugLog"
    }
    Copy-FromDevice -Remote $remotePdebugLog `
        -Local $localPdebugLog
    $pdebugLogSha256 = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $localPdebugLog).Hash.ToLowerInvariant()
    Remove-RemoteFileVerified -Path $remotePdebugLog
    [void]$script:pdebugDiagnosticFiles.Remove($remotePdebugLog)

    return [pscustomobject][ordered]@{
        method = $profileDumpMethod
        pid = $processId
        role = $role
        engine_text_image =
            "$($engineTextMapping.image)"
        engine_text_selection_policy =
            "$($engineTextMapping.selection_policy)"
        engine_text_base =
            ('0x{0:x8}' -f $textBase)
        engine_text_bytes =
            [uint64]$engineTextMapping.code_bytes
        dump_offset =
            ('0x{0:x8}' -f $profileDumpOffset)
        dump_address =
            ('0x{0:x8}' -f $dumpAddress)
        thumb_call_address =
            ('0x{0:x8}' -f $thumbCallAddress)
        return_gadget_offset =
            ('0x{0:x8}' -f
                $profileDumpReturnGadgetOffset)
        return_gadget_address =
            ('0x{0:x8}' -f
                $returnGadgetThumbAddress)
        return_gadget_halfword =
            $profileDumpReturnGadgetHalfword
        opcode_halfwords = @($profileDumpExpectedHalfwords)
        opcode_match_verified = $true
        dump_return_code = 0
        scheduler_policy =
            'step-during-dump-on-during-register-recovery'
        gdb_thread = $gdbThread
        return_thread_verified = $threadMarkersValid
        recovery_thread_verified = $threadMarkersValid
        clean_return_trampoline = $cleanReturn
        recovered_post_dump_sigsegv =
            $recoveredSemanticReturn
        recovery_jump_verified =
            $recoveryMarkersValid
        process_alive_after_detach = $true
        pdebug_port = $PdebugPort
        pdebug_pid = [int]$pdebugReady.pid
        pdebug_launcher_pid = $pdebugLauncherPid
        pdebug_process_line = "$($pdebugReady.line)"
        pdebug_log_fd_ownership =
            $pdebugFdEvidence
        pdebug_ready_elapsed_ms =
            [long]$pdebugReady.ready_elapsed_ms
        pdebug_exit_elapsed_ms = $pdebugExitElapsedMs
        pdebug_one_shot_exit_verified = $true
        gdb_exit_code = $gdbExitCode
        gdb_command_relative_path =
            "runs/$($RunContext.Id)/profile-dump/$stem.gdb"
        gdb_command_sha256 = $gdbCommandSha256
        gdb_program_path =
            "$($gdbProgramContract.path)"
        gdb_program_sha256 =
            "$($gdbProgramContract.sha256)"
        gdb_stdout_relative_path =
            "runs/$($RunContext.Id)/profile-dump/$stem.stdout.txt"
        gdb_stdout_sha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $gdbStdoutPath).Hash.ToLowerInvariant()
        gdb_stderr_relative_path =
            "runs/$($RunContext.Id)/profile-dump/$stem.stderr.txt"
        gdb_stderr_sha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $gdbStderrPath).Hash.ToLowerInvariant()
        pdebug_log_relative_path =
            "runs/$($RunContext.Id)/profile-dump/$stem.pdebug.log"
        pdebug_log_sha256 = $pdebugLogSha256
        profile_name = "$($profileMatches[0].name)"
        profile_module = "$($profileMatches[0].module)"
        profile_bytes = [long]$profileMatches[0].bytes
        elapsed_ms = [long]$dumpWatch.ElapsedMilliseconds
    }
}

function Invoke-CoreProfileDumps {
    param(
        [Parameter(Mandatory = $true)]
        [System.Collections.IDictionary]$RunContext
    )

    $before = @(Get-ProfileInventory -Directory $remoteProfileDir)
    if ($before.Count -ne 0) {
        throw "Profile root must be empty immediately before explicit dumps run=$($RunContext.Id)"
    }
    Assert-PdebugIdle -Stage "before-core-dumps-$($RunContext.Id)"
    $targets = @(Get-PreTermProfileDumpTargets `
        -RunContext $RunContext)
    $dumpRecords =
        New-Object 'System.Collections.Generic.List[object]'
    foreach ($role in @('web', 'network', 'ui')) {
        foreach ($targetRecord in @($targets | Where-Object {
                    $_.role -ceq $role
                } | Sort-Object pid)) {
            $script:currentProfileDumpTarget =
                [pscustomobject][ordered]@{
                    pid = [int]$targetRecord.pid
                    role = "$($targetRecord.role)"
                    state = 'started-not-retryable'
                }
            try {
                $dumpRecord = Invoke-OneCoreProfileDump `
                    -RunContext $RunContext `
                    -TargetRecord $targetRecord
            }
            catch {
                $script:currentProfileDumpError =
                    $_.Exception.Message
                throw
            }
            $dumpRecords.Add($dumpRecord)
            $RunContext.ProfileDumpAttempts.Add($dumpRecord)
            $script:currentProfileDumpTarget = $null
        }
    }
    Assert-PdebugIdle -Stage "after-core-dumps-$($RunContext.Id)"
    $stability = $null
    $inventory = @(Wait-StableProfileInventory `
        -Directory $remoteProfileDir -RequireNonEmpty `
        -Evidence ([ref]$stability))
    Assert-ProfilePidCoverage -RunContext $RunContext `
        -Inventory $inventory
    Assert-ExplicitEngineProfileCoverage `
        -Targets $targets -Inventory $inventory
    $cksum = @(Get-ProfileCksumSnapshot `
        -Directory $remoteProfileDir -Inventory $inventory)
    return [pscustomobject][ordered]@{
        method = $profileDumpMethod
        dump_before_term_verified = $true
        target_count = $targets.Count
        target_pids = @($targets | ForEach-Object {
                [int]$_.pid
            } | Sort-Object)
        engine_module_policy = $profileDumpModulePolicy
        engine_modules = @($dumpRecords | ForEach-Object {
                "$($_.profile_module)"
            } | Sort-Object -Unique)
        observed_ui_exit_module_baseline =
            $profileDumpObservedUiExitModuleBaseline
        engine_source_sha256 =
            $profileDumpSourceEngineSha256
        engine_staged_sha256 =
            $profileDumpStagedEngineSha256
        dump_offset =
            ('0x{0:x8}' -f $profileDumpOffset)
        return_gadget_offset =
            ('0x{0:x8}' -f
                $profileDumpReturnGadgetOffset)
        return_gadget_halfword =
            $profileDumpReturnGadgetHalfword
        expected_opcode_halfwords =
            @($profileDumpExpectedHalfwords)
        gdb_sha256 = $profileDumpGdbSha256
        gdb_programs = @(
            foreach ($programRole in
                    $profileDumpGdbProgramContracts.Keys) {
                $programContract =
                    $profileDumpGdbProgramContracts[$programRole]
                [pscustomobject][ordered]@{
                    role = "$programRole"
                    path = "$($programContract.path)"
                    sha256 = "$($programContract.sha256)"
                }
            }
        )
        pdebug_sha256 = $profileDumpPdebugSha256
        pdebug_one_shot = $true
        dumps = $dumpRecords.ToArray()
        pre_term_stability = $stability
        pre_term_inventory = @($inventory)
        pre_term_cksum = @($cksum)
        pre_term_cksum_canonical_sha256 =
            Get-TextSha256 -Value `
                (Get-ProfileCksumCanonical -Snapshot $cksum)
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
        'startup-smoke' = 'off'
        'startup-timing' = 'off'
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
    foreach ($record in $Inventory) {
        $remotePath = "$RemoteRunDirectory/$($record.name)"
        $remoteCksumBefore =
            Get-DeviceCksum -RemotePath $remotePath
        $firstPartial = Join-Path $profilesLocal `
            "$($record.name).scp1-partial-$token"
        $secondPartial = Join-Path $profilesLocal `
            "$($record.name).scp2-partial-$token"
        $final = Join-Path $profilesLocal $record.name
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

    $expectedRunIds = @($runResults | ForEach-Object {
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

    foreach ($runResult in $runResults) {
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

    foreach ($runResult in $runResults) {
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

function New-Workloads {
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
                    Checkpoint = 'local-core-dom-css-layout'
                    Text = 'Wait for WPE2444_PGO_GENERAL_CORE_COMPLETE, then scroll through the generated card and list panels several times.'
                },
                [pscustomobject]@{
                    Checkpoint = 'local-core-js-microtasks'
                    Text = 'Confirm the completion marker remains visible and the status reports DOM, query, layout, frame, microtask, synthetic-editing, and a final Worker status.'
                },
                [pscustomobject]@{
                    Checkpoint = 'local-core-input-raf'
                    Text = "The fixture already ran deterministic in-page synthetic focus/input/change events during rAF; collector physical_input_injected remains false. Now physically type this non-sensitive phrase into the input, textarea, and contenteditable fields: $typingPhrase . Select and delete part of it once."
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
                    Checkpoint = 'naver-load-scroll'
                    Text = 'Wait for Naver home to settle, reload it once, open one ordinary content page, and make five full-screen scrolls.'
                },
                [pscustomobject]@{
                    Checkpoint = 'naver-physical-typing'
                    Text = "Focus the Naver search field and physically type: $typingPhrase . Submit the search once and scroll the result list. Do not type private text."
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
                    Checkpoint = 'wikipedia-load-scroll'
                    Text = 'Wait for the article to settle, follow two internal article links, go back, and scroll long text and image sections.'
                },
                [pscustomobject]@{
                    Checkpoint = 'wikipedia-navigation'
                    Text = "Open Wikipedia search, physically type this non-sensitive phrase, inspect results, and return without editing content: $typingPhrase"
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
                    Checkpoint = 'youtube-list-scroll'
                    Text = 'Wait for the mobile YouTube home/list UI, scroll five full screens, open search, and inspect the result list. Video playback is not required.'
                },
                [pscustomobject]@{
                    Checkpoint = 'youtube-physical-typing'
                    Text = "Physically type this non-sensitive phrase into YouTube search: $typingPhrase . Open only the list/results UI."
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
                    Checkpoint = 'telegram-list-scroll'
                    Text = 'Allow the existing Telegram session to load, open one existing chat, and scroll the chat list and history. Do not send anything.'
                },
                [pscustomobject]@{
                    Checkpoint = 'telegram-physical-typing'
                    Text = "Use a Telegram search field, physically type: $typingPhrase , then delete it. Do not press Enter and do not send a message."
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
                    Checkpoint = 'slack-channel-scroll'
                    Text = 'Allow 100 to 120 seconds for Slack to warm, open two existing channels, and scroll their lists. Do not send anything.'
                },
                [pscustomobject]@{
                    Checkpoint = 'slack-physical-typing'
                    Text = "Use Slack search, physically type: $typingPhrase , then delete it. Do not press Enter and do not send a message."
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
    $GdbPath
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required Windows/device tool is missing: $required"
    }
}
$gdbSha256 = (Get-FileHash -Algorithm SHA256 `
    -LiteralPath $GdbPath).Hash.ToLowerInvariant()
if ($gdbSha256 -cne $profileDumpGdbSha256) {
    throw "Pinned QNX GDB SHA mismatch actual=$gdbSha256 expected=$profileDumpGdbSha256 path=$GdbPath"
}
foreach ($role in $profileDumpGdbProgramContracts.Keys) {
    $contract = $profileDumpGdbProgramContracts[$role]
    if (-not (Test-Path -LiteralPath $contract.path -PathType Leaf)) {
        throw "Pinned GDB inferior executable is missing flavor=$BuildFlavor role=$role path=$($contract.path)"
    }
    $actualProgramHash =
        (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $contract.path).Hash.ToLowerInvariant()
    if ($actualProgramHash -cne $contract.sha256) {
        throw "Pinned GDB inferior executable SHA mismatch flavor=$BuildFlavor role=$role actual=$actualProgramHash expected=$($contract.sha256) path=$($contract.path)"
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
$expectedPackageProfile = "b$ExpectedBuildId-e2-pgo-generate-r2"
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
    manifest = [ordered]@{
        name_field = 'pgo_stage_manifest'
        hash_field = 'pgo_stage_manifest_sha256'
        expected_name = 'E2_PGO_GENERATE_BUILD_MANIFEST.txt'
    }
    artifact_gate = [ordered]@{
        name_field = 'pgo_stage_artifact_gate'
        hash_field = 'pgo_stage_artifact_gate_sha256'
        expected_name = 'E2_PGO_GENERATE_ARTIFACT_GATE.txt'
    }
    library_hash_manifest = [ordered]@{
        name_field = 'pgo_stage_library_hash_manifest'
        hash_field = 'pgo_stage_library_hash_manifest_sha256'
        expected_name = 'e2-pgo-generate-library-sha256.txt'
    }
    staged_hash_manifest = [ordered]@{
        name_field = 'pgo_stage_staged_hash_manifest'
        hash_field = 'pgo_stage_staged_hash_manifest_sha256'
        expected_name = 'e2-pgo-generate-staged-sha256.txt'
    }
    tools_hash_manifest = [ordered]@{
        name_field = 'pgo_stage_tools_hash_manifest'
        hash_field = 'pgo_stage_tools_hash_manifest_sha256'
        expected_name = 'e2-pgo-generate-tools-sha256.txt'
    }
    allocator_evidence = [ordered]@{
        name_field = 'pgo_allocator_evidence'
        hash_field = 'pgo_allocator_evidence_sha256'
        expected_name = 'PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
    }
}
foreach ($component in $stageEvidence.Keys) {
    $contract = $stageEvidence[$component]
    $actualName = "$(
        Get-RequiredProperty -Object $provenance -Name $contract.name_field
    )"
    if ($actualName -cne $contract.expected_name -or
            $actualName -notmatch '^[A-Za-z0-9_.-]+\.txt$') {
        throw "Invalid E2 stage evidence name component=$component actual=$actualName expected=$($contract.expected_name)"
    }
    $contract['name'] = $actualName
    $contract['sha256'] = Normalize-Sha256 "$(
        Get-RequiredProperty -Object $provenance -Name $contract.hash_field
    )"
}
$pgoStageSourceEngineSha256 = Normalize-Sha256 "$(
    Get-RequiredProperty -Object $provenance `
        -Name 'pgo_stage_source_engine_sha256'
)"
$pgoStageStagedEngineSha256 = Normalize-Sha256 "$(
    Get-RequiredProperty -Object $provenance `
        -Name 'pgo_stage_staged_engine_sha256'
)"
if ($pgoStageStagedEngineSha256 -ne $expected.engine) {
    throw "Packaged staged-engine/provenance engine SHA mismatch staged=$pgoStageStagedEngineSha256 engine=$($expected.engine)"
}
if ($pgoStageSourceEngineSha256 -cne
        $profileDumpSourceEngineSha256 -or
        $pgoStageStagedEngineSha256 -cne
            $profileDumpStagedEngineSha256) {
    throw "Explicit dump offset is pinned to one exact E2 engine source=$pgoStageSourceEngineSha256 staged=$pgoStageStagedEngineSha256"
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
    $expectedReleaseRuns = @(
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
            WorkloadId = 'release-wikipedia-content-navigation'
            Site = 'wikipedia'
            Url = 'https://en.m.wikipedia.org/wiki/Web_browser'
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
        }
    )
    if ($workloads.Count -ne $expectedReleaseRuns.Count) {
        throw "Release workload policy must contain exactly six runs actual=$($workloads.Count)"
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
    if ($totalWeight -ne 6) {
        throw "Release workload policy must have six equal weight units actual=$totalWeight"
    }
}
else {
    if ($workloads.Count -ne 1 -or
            "$($workloads[0].Id)" -cne
                'r01-debug-local-core-smoke' -or
            "$($workloads[0].WorkloadId)" -cne
                'debug-local-core-flush-smoke' -or
            "$($workloads[0].Site)" -cne 'local-core' -or
            "$($workloads[0].Url)" -cne $localFixtureUrl -or
            ([Uri]"$($workloads[0].Url)").AbsolutePath -cne
                $installedLocalFixture -or
            [bool]$workloads[0].MergeCandidate -or
            [int]$workloads[0].MergeWeight -ne 0) {
        throw 'Debug policy must contain only the zero-weight local-core flush smoke'
    }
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
$script:pdebugDiagnosticFiles =
    New-Object 'System.Collections.Generic.List[string]'
$script:activeOneShotPdebugPid = 0
$script:activeOneShotPdebugOwnerFile = ''
$script:activeOneShotPdebugLogFile = ''
$script:currentProfileDumpAttempts =
    New-Object 'System.Collections.Generic.List[object]'
$script:currentProfileDumpTarget = $null
$script:currentProfileDumpError = ''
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
$storageSamples = @()
$totalProfileBytes = [long]0
$totalProfileCount = 0
$preflightBrightness = 0.0
$manifestToolBundleSha256 = 'none'
$shippedElfCountText = '0'
$validatedElfCountText = '0'
$allocatorBuildGraphSha256 = 'none'
$installedLocalFixtureSha256 = 'none'
$installedLocalFixtureVerified = $false
$devicePdebugSha256 = 'none'
$currentRunId = ''
$currentRunContext = $null
$currentRunDumpEvidence = $null
$currentRunTerminationEvidence = $null
$provisionalProfileInventory = @()

try {
    [void](Invoke-Device 'echo DEVICE_SSH_OK; date; uname -a')
    $deviceSessionStarted = $true
    Assert-PdebugIdle -Stage 'collector-preflight'
    $devicePdebugSha256 =
        Get-DeviceSha256 -RemotePath $pdebugPath
    if ($devicePdebugSha256 -cne
            $profileDumpPdebugSha256) {
        throw "Pinned device pdebug SHA mismatch actual=$devicePdebugSha256 expected=$profileDumpPdebugSha256"
    }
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
        $preflightBrightness = Confirm-DeviceUnlocked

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
        $localEvidence = Join-Path `
            $installedStageEvidenceLocal $contract.name
        Copy-FromDevice -Remote $installedEvidence -Local $localEvidence
        $installedEvidenceHash = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $localEvidence).Hash.ToLowerInvariant()
        if ($installedEvidenceHash -ne $contract.sha256) {
            throw "Installed E2 stage evidence SHA mismatch component=$component path=$installedEvidence actual=$installedEvidenceHash expected=$($contract.sha256)"
        }
        $contract['local_path'] = $localEvidence
    }

    $installedStageManifestText = [IO.File]::ReadAllText(
        $stageEvidence.manifest.local_path)
    Assert-UniqueLiteralLine -Text $installedStageManifestText `
        -Line 'profile=bb10browser-2444-e2-pgo-generate-r2' `
        -Label 'Installed E2 stage manifest'
    Assert-UniqueLiteralLine -Text $installedStageManifestText `
        -Line 'stage=e2-generate' -Label 'Installed E2 stage manifest'
    Assert-UniqueLiteralLine -Text $installedStageManifestText `
        -Line 'pgo_mode=generate' -Label 'Installed E2 stage manifest'
    Assert-UniqueLiteralLine -Text $installedStageManifestText `
        -Line 'training_only=1' -Label 'Installed E2 stage manifest'
    Assert-UniqueLiteralLine -Text $installedStageManifestText `
        -Line 'allocator_policy=system' `
        -Label 'Installed E2 stage manifest'
    Assert-UniqueLiteralLine -Text $installedStageManifestText `
        -Line 'mimalloc_compile_time=off' `
        -Label 'Installed E2 stage manifest'
    $manifestParentGit = Get-UniqueRegexCapture `
        -Text $installedStageManifestText `
        -Pattern '(?m)^parent_e1_git_head=([0-9a-f]{40})\r?$' `
        -Label 'Installed E2 stage-manifest parent Git'
    $manifestParentWebKit = Get-UniqueRegexCapture `
        -Text $installedStageManifestText `
        -Pattern '(?m)^parent_e1_webkit_sha256=([0-9a-f]{64})\r?$' `
        -Label 'Installed E2 stage-manifest parent WebKit'
    $manifestProfileRuntime = Get-UniqueRegexCapture `
        -Text $installedStageManifestText `
        -Pattern '(?m)^profile_runtime_sha256=([0-9a-f]{64})\r?$' `
        -Label 'Installed E2 stage-manifest profile runtime'
    $manifestToolBundleSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedStageManifestText `
            -Pattern '(?m)^tool_bundle_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 stage-manifest tool bundle')
    if ($manifestParentGit -cne $parentE1GitHead -or
            $manifestParentWebKit -cne $parentE1WebKitSha256 -or
            $manifestProfileRuntime -cne $expected.profile_runtime -or
            $manifestToolBundleSha256 -cne
                $stageEvidence.tools_hash_manifest.sha256) {
        throw 'Installed E2 stage-manifest canonical identity differs from BAR provenance'
    }

    $installedArtifactGateText = [IO.File]::ReadAllText(
        $stageEvidence.artifact_gate.local_path)
    Assert-UniqueLiteralLine -Text $installedArtifactGateText `
        -Line 'status=pass' -Label 'Installed E2 artifact gate'
    Assert-UniqueLiteralLine -Text $installedArtifactGateText `
        -Line 'binary_validation_scope=all-shipped-elf' `
        -Label 'Installed E2 artifact gate'
    Assert-UniqueLiteralLine -Text $installedArtifactGateText `
        -Line 'shipped_elf_set=match-e1' `
        -Label 'Installed E2 artifact gate'
    Assert-UniqueLiteralLine -Text $installedArtifactGateText `
        -Line 'allocator_policy=system' `
        -Label 'Installed E2 artifact gate'
    Assert-UniqueLiteralLine -Text $installedArtifactGateText `
        -Line 'mimalloc_compile_time=off' `
        -Label 'Installed E2 artifact gate'
    $manifestAllocatorEvidenceSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedStageManifestText `
            -Pattern '(?m)^system_allocator_evidence_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 stage-manifest allocator evidence')
    $artifactAllocatorEvidenceSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedArtifactGateText `
            -Pattern '(?m)^system_allocator_evidence_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 artifact-gate allocator evidence')
    if ($manifestAllocatorEvidenceSha256 -cne
            $stageEvidence.allocator_evidence.sha256 -or
            $artifactAllocatorEvidenceSha256 -cne
                $stageEvidence.allocator_evidence.sha256) {
        throw 'Installed E2 allocator evidence SHA differs across provenance, manifest, and artifact gate'
    }
    $installedAllocatorEvidenceText = [IO.File]::ReadAllText(
        $stageEvidence.allocator_evidence.local_path)
    foreach ($allocatorKey in @(
        'schema',
        'stage',
        'allocator_policy',
        'webkit_use_system_malloc',
        'mimalloc_compile_time',
        'mimalloc_source_patch',
        'mimalloc_env',
        'mimalloc_mounts',
        'mimalloc_link_inputs',
        'mimalloc_symbols',
        'mimalloc_dynamic_dependency',
        'mimalloc_archive_artifacts',
        'validated_elf_count',
        'build_graph_audit_sha256',
        'status'
    )) {
        if ([regex]::Matches(
                $installedAllocatorEvidenceText,
                "(?m)^$([regex]::Escape($allocatorKey))=[^\r\n]*\r?$"
            ).Count -ne 1) {
            throw "Installed E2 system allocator evidence key is missing or duplicated: $allocatorKey"
        }
    }
    foreach ($allocatorContract in @(
        'schema=wpe2444-pgo-system-allocator-v1',
        'stage=e2-generate',
        'allocator_policy=system',
        'webkit_use_system_malloc=on',
        'mimalloc_compile_time=off',
        'mimalloc_source_patch=inherited-dormant',
        'mimalloc_env=absent',
        'mimalloc_mounts=absent',
        'mimalloc_link_inputs=absent-all-commands-response-files',
        'mimalloc_symbols=absent-all-shipped-elf',
        'mimalloc_dynamic_dependency=absent',
        'mimalloc_archive_artifacts=absent',
        'status=pass'
    )) {
        Assert-UniqueLiteralLine -Text $installedAllocatorEvidenceText `
            -Line $allocatorContract `
            -Label 'Installed E2 system allocator evidence'
    }
    $allocatorBuildGraphSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedAllocatorEvidenceText `
            -Pattern '(?m)^build_graph_audit_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 system allocator build graph')
    $manifestBuildGraphSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedStageManifestText `
            -Pattern '(?m)^build_graph_audit_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 stage-manifest build graph')
    $artifactBuildGraphSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedArtifactGateText `
            -Pattern '(?m)^build_graph_audit_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 artifact-gate build graph')
    if ($allocatorBuildGraphSha256 -cne
            $manifestBuildGraphSha256 -or
            $allocatorBuildGraphSha256 -cne
                $artifactBuildGraphSha256) {
        throw 'Installed E2 allocator build-graph SHA differs across allocator evidence, manifest, and artifact gate'
    }
    $artifactToolBundleSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedArtifactGateText `
            -Pattern '(?m)^tool_bundle_sha256=([0-9a-f]{64})\r?$' `
            -Label 'Installed E2 artifact-gate tool bundle')
    if ($artifactToolBundleSha256 -cne $manifestToolBundleSha256) {
        throw 'Installed E2 manifest/artifact-gate tool bundle SHA mismatch'
    }
    $shippedElfCountText = Get-UniqueRegexCapture `
        -Text $installedArtifactGateText `
        -Pattern '(?m)^shipped_elf_count=([1-9][0-9]*)\r?$' `
        -Label 'Installed E2 artifact-gate shipped ELF count'
    $validatedElfCountText = Get-UniqueRegexCapture `
        -Text $installedArtifactGateText `
        -Pattern '(?m)^validated_elf_count=([1-9][0-9]*)\r?$' `
        -Label 'Installed E2 artifact-gate validated ELF count'
    $manifestShippedElfCountText = Get-UniqueRegexCapture `
        -Text $installedStageManifestText `
        -Pattern '(?m)^shipped_elf_count=([1-9][0-9]*)\r?$' `
        -Label 'Installed E2 stage-manifest shipped ELF count'
    $manifestValidatedElfCountText = Get-UniqueRegexCapture `
        -Text $installedStageManifestText `
        -Pattern '(?m)^validated_elf_count=([1-9][0-9]*)\r?$' `
        -Label 'Installed E2 stage-manifest validated ELF count'
    if ([int64]$shippedElfCountText -ne
            [int64]$validatedElfCountText -or
            $shippedElfCountText -cne
                $manifestShippedElfCountText -or
            $validatedElfCountText -cne
                $manifestValidatedElfCountText) {
        throw "Installed E2 artifact-gate ELF counts differ shipped=$shippedElfCountText validated=$validatedElfCountText"
    }
    $allocatorValidatedElfCountText = Get-UniqueRegexCapture `
        -Text $installedAllocatorEvidenceText `
        -Pattern '(?m)^validated_elf_count=([1-9][0-9]*)\r?$' `
        -Label 'Installed E2 system allocator validated ELF count'
    if ($allocatorValidatedElfCountText -cne $validatedElfCountText) {
        throw "Installed E2 allocator/PGO validated ELF counts differ allocator=$allocatorValidatedElfCountText pgo=$validatedElfCountText"
    }
    $artifactCandidateSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedArtifactGateText `
            -Pattern '(?m)^candidate_sha256=([0-9A-Fa-f]{64})\r?$' `
            -Label 'Installed E2 artifact-gate candidate')
    if ($artifactCandidateSha256 -ne $pgoStageSourceEngineSha256) {
        throw "Installed artifact-gate/source-engine SHA mismatch candidate=$artifactCandidateSha256 source=$pgoStageSourceEngineSha256"
    }

    $installedLibraryHashText = [IO.File]::ReadAllText(
        $stageEvidence.library_hash_manifest.local_path)
    $libraryEngineSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedLibraryHashText `
            -Pattern '(?m)^([0-9A-Fa-f]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\r?$' `
            -Label 'Installed E2 library-hash engine')
    if ($libraryEngineSha256 -ne $pgoStageSourceEngineSha256) {
        throw "Installed library-hash/source-engine SHA mismatch library=$libraryEngineSha256 source=$pgoStageSourceEngineSha256"
    }

    $installedStagedHashText = [IO.File]::ReadAllText(
        $stageEvidence.staged_hash_manifest.local_path)
    $stagedManifestEngineSha256 = Normalize-Sha256 `
        (Get-UniqueRegexCapture -Text $installedStagedHashText `
            -Pattern '(?m)^([0-9A-Fa-f]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\r?$' `
            -Label 'Installed E2 staged-hash engine')
    if ($stagedManifestEngineSha256 -ne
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

    for ($runIndex = 0; $runIndex -lt $workloads.Count; $runIndex++) {
        $workload = $workloads[$runIndex]
        $runId = "$($workload.Id)"
        $currentRunId = $runId
        $currentRunDumpEvidence = $null
        $currentRunTerminationEvidence = $null
        $provisionalProfileInventory = @()
        $script:currentProfileDumpAttempts =
            New-Object 'System.Collections.Generic.List[object]'
        $script:currentProfileDumpTarget = $null
        $script:currentProfileDumpError = ''
        $runDirectory = Join-Path $runsLocal $runId
        New-Item -ItemType Directory -Force $runDirectory | Out-Null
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
            ProfileDumpAttempts =
                $script:currentProfileDumpAttempts
            OperatorConfirmations = 0
            OperatorAttestations =
                New-Object 'System.Collections.Generic.List[object]'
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
            [void](Stop-DNameProcesses)
            Assert-DNameStopped
            Assert-NoSiblingBrowser
            [void](Assert-DisplayAwake)

            New-RunSettings -Destination $runSettings `
                -StartUrl "$($workload.Url)"
            $runSettingsHash =
                Apply-RunSettings -LocalPath $runSettings `
                    -RunId $runId
            [void]$script:remoteTemporaryFiles.Add($remoteLaunch)
            New-LaunchPayload -RunId $runId `
                -LocalPath $launchLocal
            Copy-ToDevice -Local $launchLocal `
                -Remote $remoteLaunch
            [void](Invoke-Device `
                "cat '$remoteLaunch' > /pps/system/navigator/control")
            Capture-ProcessMaps -RunContext $runContext `
                -Checkpoint 'launch-ready'

            foreach ($instruction in $workload.Instructions) {
                Invoke-ManualCheckpoint -RunContext $runContext `
                    -Checkpoint "$($instruction.Checkpoint)" `
                    -Instruction "$($instruction.Text)"
            }
        }
        if ([int]$runContext.OperatorConfirmations -ne
                $workload.Instructions.Count -or
                $runContext.OperatorAttestations.Count -ne
                    $workload.Instructions.Count) {
            throw "Manual workload attestation set is incomplete run=$runId"
        }
        Capture-ProcessMaps -RunContext $runContext `
            -Checkpoint 'pre-term' `
            -AllowDisplayOff:$resumeDebug

        $currentRunDumpEvidence =
            Invoke-CoreProfileDumps -RunContext $runContext
        $provisionalProfileInventory =
            @($currentRunDumpEvidence.pre_term_inventory)
        Capture-ProcessMaps -RunContext $runContext `
            -Checkpoint 'post-dump' `
            -AllowDisplayOff:$resumeDebug

        $currentRunTerminationEvidence = Stop-DNameProcesses `
            -RequireRunning -RequireTermSent
        $terminationEvidence = $currentRunTerminationEvidence
        Assert-DNameStopped
        [void](Invoke-Device 'sync')
        $postTermStability = $null
        $inventory = @(Wait-StableProfileInventory `
            -Directory $remoteProfileDir -RequireNonEmpty `
            -Evidence ([ref]$postTermStability))
        Assert-ProfilePidCoverage -RunContext $runContext `
            -Inventory $inventory
        $explicitTargets = @(Get-PreTermProfileDumpTargets `
            -RunContext $runContext)
        Assert-ExplicitEngineProfileCoverage `
            -Targets $explicitTargets -Inventory $inventory
        $postTermCksum = @(Get-ProfileCksumSnapshot `
            -Directory $remoteProfileDir -Inventory $inventory)
        $preTermCksumCanonical = Get-ProfileCksumCanonical `
            -Snapshot $currentRunDumpEvidence.pre_term_cksum
        $postTermCksumCanonical = Get-ProfileCksumCanonical `
            -Snapshot $postTermCksum
        if ($postTermCksumCanonical -cne
                $preTermCksumCanonical) {
            throw "Explicitly dumped profile set changed across UI TERM run=$runId before=$preTermCksumCanonical after=$postTermCksumCanonical"
        }
        $currentRunDumpEvidence | Add-Member `
            -NotePropertyName post_term_inventory `
            -NotePropertyValue @($inventory)
        $currentRunDumpEvidence | Add-Member `
            -NotePropertyName post_term_cksum `
            -NotePropertyValue @($postTermCksum)
        $currentRunDumpEvidence | Add-Member `
            -NotePropertyName post_term_cksum_canonical_sha256 `
            -NotePropertyValue `
                (Get-TextSha256 -Value $postTermCksumCanonical)
        $currentRunDumpEvidence | Add-Member `
            -NotePropertyName profile_unchanged_across_term_verified `
            -NotePropertyValue $true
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
            [bool]$currentRunDumpEvidence.pre_term_stability.verified -and
            [int]$currentRunDumpEvidence.pre_term_stability.observed_consecutive_samples -ge 3 -and
            [bool]$currentRunDumpEvidence.profile_unchanged_across_term_verified -and
            [bool]$postTermStability.verified -and
            [int]$postTermStability.observed_consecutive_samples -ge 3 -and
            [bool]$archive.archive_stability.verified -and
            [int]$archive.archive_stability.observed_consecutive_samples -ge 3 -and
            [bool]$postCopyStability.verified -and
            [int]$postCopyStability.observed_consecutive_samples -ge 3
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
            schema_version = 2
            schema = 'bb10browser44-wpe2444-e2-pgo-run-fetch-v2'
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
            explicit_profile_dump_evidence =
                $currentRunDumpEvidence
            normal_term_verified = $normalTermVerified
            child_exit_verified = $childExitVerified
            profile_stable_verified = $profileStableVerified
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
        $currentRunId = ''
        $currentRunContext = $null
        $currentRunDumpEvidence = $null
        $currentRunTerminationEvidence = $null
        $provisionalProfileInventory = @()
        $script:currentProfileDumpAttempts =
            New-Object 'System.Collections.Generic.List[object]'
        $script:currentProfileDumpTarget = $null
        $script:currentProfileDumpError = ''
    }

    Assert-DNameStopped
    $finalRootInventory = @(Wait-StableProfileInventory `
        -Directory $remoteProfileDir)
    if ($finalRootInventory.Count -ne 0) {
        throw 'Top-level profile directory contains unassigned profiles after all runs'
    }
    if ($runResults.Count -ne $workloads.Count -or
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
    $profileCollectionVerified = $true
}
catch {
    $primaryError = $_
}
finally {
    if (-not [string]::IsNullOrEmpty(
            $script:activeOneShotPdebugOwnerFile)) {
        try {
            Stop-OwnedOneShotPdebug `
                -OwnerFile $script:activeOneShotPdebugOwnerFile `
                -LogFile $script:activeOneShotPdebugLogFile `
                -PreserveDiagnostics
        }
        catch {
            $recoveryErrors.Add(
                "active one-shot pdebug reconciliation failed: $($_.Exception.Message)")
        }
    }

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
            [void](Stop-DNameProcesses)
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
        $profileDirectoryCreated -and
        $script:activeOneShotPdebugPid -eq 0 -and
        [string]::IsNullOrEmpty(
            $script:activeOneShotPdebugOwnerFile) -and
        [string]::IsNullOrEmpty(
            $script:activeOneShotPdebugLogFile) -and
        $script:pdebugDiagnosticFiles.Count -eq 0
    if ($safeForProfileCleanup) {
        try {
            Remove-ProfileDirectoryVerified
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
    $script:activeOneShotPdebugPid -eq 0 -and
    [string]::IsNullOrEmpty(
        $script:activeOneShotPdebugOwnerFile) -and
    [string]::IsNullOrEmpty(
        $script:activeOneShotPdebugLogFile) -and
    $script:pdebugDiagnosticFiles.Count -eq 0 -and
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
        'release-training-fetched-restored-cleaned'
    }
    else {
        'debug-flush-smoke-fetched-restored-cleaned-excluded'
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
        completed_dump_attempts =
            $script:currentProfileDumpAttempts.ToArray()
        in_flight_dump_target =
            $script:currentProfileDumpTarget
        dump_error = $script:currentProfileDumpError
        complete_dump_evidence =
            $currentRunDumpEvidence
        termination_evidence =
            $currentRunTerminationEvidence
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

$result = [pscustomobject][ordered]@{
    schema_version = 2
    schema = 'bb10browser44-wpe2444-e2-pgo-training-collector-v2'
    created_utc = [DateTime]::UtcNow.ToString('o')
    status = $resultStatus
    collection_status = $collectionStatus
    mergeable = [bool]($success -and $BuildFlavor -eq 'Release')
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
    profile_dump_method = $profileDumpMethod
    profile_dump_engine_module_policy =
        $profileDumpModulePolicy
    profile_dump_observed_ui_exit_module_baseline =
        $profileDumpObservedUiExitModuleBaseline
    profile_dump_offset =
        ('0x{0:x8}' -f $profileDumpOffset)
    profile_dump_return_gadget_offset =
        ('0x{0:x8}' -f
            $profileDumpReturnGadgetOffset)
    profile_dump_return_gadget_halfword =
        $profileDumpReturnGadgetHalfword
    profile_dump_expected_opcode_halfwords =
        @($profileDumpExpectedHalfwords)
    profile_dump_source_engine_sha256 =
        $profileDumpSourceEngineSha256
    profile_dump_staged_engine_sha256 =
        $profileDumpStagedEngineSha256
    profile_dump_gdb_path = $GdbPath
    profile_dump_gdb_sha256 = $gdbSha256
    profile_dump_gdb_programs = @(
        foreach ($programRole in
                $profileDumpGdbProgramContracts.Keys) {
            $programContract =
                $profileDumpGdbProgramContracts[$programRole]
            [pscustomobject][ordered]@{
                role = "$programRole"
                path = "$($programContract.path)"
                sha256 = "$($programContract.sha256)"
            }
        }
    )
    profile_dump_pdebug_path = $pdebugPath
    profile_dump_pdebug_sha256 =
        $devicePdebugSha256
    profile_dump_pdebug_port = $PdebugPort
    profile_dump_pdebug_one_shot = $true
    profile_dump_reconciled =
        [bool]($script:activeOneShotPdebugPid -eq 0 -and
            [string]::IsNullOrEmpty(
                $script:activeOneShotPdebugOwnerFile) -and
            [string]::IsNullOrEmpty(
                $script:activeOneShotPdebugLogFile))
    pdebug_diagnostic_paths =
        $script:pdebugDiagnosticFiles.ToArray()
    profile_runtime_sha256 = $expected.profile_runtime
    parent_e1_git_head = $parentE1GitHead
    parent_e1_webkit_sha256 = $parentE1WebKitSha256
    build_id = $ExpectedBuildId
    flavor = $BuildFlavor
    build_flavor = $BuildFlavor
    debug_profiles_excluded = [bool]($BuildFlavor -eq 'Debug')
    release_profiles_merge_candidates =
        [bool]($success -and $BuildFlavor -eq 'Release')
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
    pgo_stage_manifest = $stageEvidence.manifest.name
    pgo_stage_manifest_sha256 = $stageEvidence.manifest.sha256
    pgo_stage_artifact_gate = $stageEvidence.artifact_gate.name
    pgo_stage_artifact_gate_sha256 =
        $stageEvidence.artifact_gate.sha256
    pgo_stage_library_hash_manifest =
        $stageEvidence.library_hash_manifest.name
    pgo_stage_library_hash_manifest_sha256 =
        $stageEvidence.library_hash_manifest.sha256
    pgo_stage_staged_hash_manifest =
        $stageEvidence.staged_hash_manifest.name
    pgo_stage_staged_hash_manifest_sha256 =
        $stageEvidence.staged_hash_manifest.sha256
    pgo_stage_tools_hash_manifest =
        $stageEvidence.tools_hash_manifest.name
    pgo_stage_tools_hash_manifest_sha256 =
        $stageEvidence.tools_hash_manifest.sha256
    pgo_tool_bundle_sha256 = $manifestToolBundleSha256
    pgo_shipped_elf_count = [int64]$shippedElfCountText
    pgo_validated_elf_count = [int64]$validatedElfCountText
    pgo_allocator_policy = $pgoAllocatorPolicy
    pgo_allocator_evidence = $stageEvidence.allocator_evidence.name
    pgo_allocator_evidence_sha256 =
        $stageEvidence.allocator_evidence.sha256
    pgo_allocator_build_graph_sha256 = $allocatorBuildGraphSha256
    pgo_stage_source_engine_sha256 = $pgoStageSourceEngineSha256
    pgo_stage_staged_engine_sha256 = $pgoStageStagedEngineSha256
    packaged_descriptor_verified = $packagedDescriptorVerified
    installed_descriptor_verified = $installedDescriptorVerified
    descriptor_time_llvm_profile_file_verified =
        [bool]($packagedDescriptorVerified -and
            $installedDescriptorVerified)
    installed_stage_evidence_verified = $installedStageEvidenceVerified
    installed_stage_evidence_relative_directory =
        'installed-build-provenance'
    physical_input_injected = $false
    manual_attestation_required = $true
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
    Write-Output `
        "WPE2444_E2_PGO_RELEASE_TRAINING_OK profiles=$totalProfileCount bytes=$totalProfileBytes result=$finalManifestPath"
}
else {
    Write-Output `
        "WPE2444_E2_PGO_DEBUG_FLUSH_SMOKE_OK excluded_from_merge=true profiles=$totalProfileCount bytes=$totalProfileBytes result=$finalManifestPath"
}
