param(
    [Parameter(Mandatory = $true)]
    [string]$BarRel,
    [Parameter(Mandatory = $true)]
    [string]$StagingDir,
    [Parameter(Mandatory = $true)]
    [string]$BaseStagingDir,
    [Parameter(Mandatory = $true)]
    [string]$DescriptorPath,
    [ValidateRange(1, 65535)]
    [int]$ExpectedBuildId = 154,
    [ValidateSet('Debug', 'Release')]
    [string]$ExpectedFlavor,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{40}$')]
    [string]$ExpectedAppCommit,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedBaseBarSha256,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedEntrySha256
)

# This audit is intentionally a delta audit over an already-passed E3 BAR.
# The experiment may replace one engine DSO, update two provenance files, and
# add the exact E4 evidence set. Every other packaged byte must remain equal.

$ErrorActionPreference = 'Stop'
$expectedBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedE4SourceEngineSha256 =
    'fd459260b7178ccb188efcb09fa4c6d96d4e82b93be6a53fb62029617904969f'
$expectedE4StagedEngineSha256 =
    'd85c8e2eca7cef73c1f6071b7d84fdb4479a59336085196cbbbc43713e9446f9'
$expectedSettingsSha256 =
    '29b7b3b22387d6742737c1e80a51be3a4ce6c70ac3e222f00c74cb2e47ed55a6'
$expectedE4ArtifactVolume =
    'bb10browser-2444-artifacts-e4-image-decode-r1'
$expectedBaseArtifactVolume =
    'bb10browser-2444-artifacts-e3-pgo-use-r4'
$evidenceRelativeRoot = 'lib/build-provenance/e4-image-decode'
$evidenceNames = @(
    'E4_IMAGE_DECODE_BUILD_MANIFEST.txt',
    'E4_IMAGE_DECODE_ARTIFACT_GATE.txt',
    'E4_IMAGE_DECODE_COMPLETE.txt',
    'E4_IMAGE_DECODE_PGO_OVERLAY_CONTRACT.txt',
    'e4-image-decode-source-sha256.txt',
    'e4-image-decode-library-sha256.txt'
)
$mutableBaseFiles = @(
    'lib/libWPEWebKit-2.0.so.1',
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$bar = Join-Path $root $BarRel
$staging = (Resolve-Path -LiteralPath $StagingDir).Path
$baseStaging = (Resolve-Path -LiteralPath $BaseStagingDir).Path
$descriptor = (Resolve-Path -LiteralPath $DescriptorPath).Path
foreach ($scopedPath in @($bar, $staging, $baseStaging, $descriptor)) {
    $fullScopedPath = [IO.Path]::GetFullPath($scopedPath)
    if (-not $fullScopedPath.StartsWith(
            "$root\",
            [StringComparison]::OrdinalIgnoreCase)) {
        throw "E4 audit path escapes the app root: $fullScopedPath"
    }
}
if (-not (Test-Path -LiteralPath $bar -PathType Leaf)) {
    throw "E4 BAR is missing: $bar"
}
if (-not (Test-Path -LiteralPath $descriptor -PathType Leaf)) {
    throw "E4 package descriptor is missing: $descriptor"
}

function Get-LowerSha256 {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
    return $hash.ToLowerInvariant()
}

function Get-RelativeFileMap {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    $prefix = $Path.TrimEnd('\') + '\'
    $map = [Collections.Generic.Dictionary[string, object]]::new(
        [StringComparer]::Ordinal)
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -File) {
        $relative = (
            $file.FullName.Substring($prefix.Length).Replace('\', '/')
        )
        if ($map.ContainsKey($relative)) {
            throw "Duplicate staging relative path: $relative"
        }
        $map.Add($relative, [pscustomobject]@{
            path = $file.FullName
            bytes = [long]$file.Length
            sha256 = Get-LowerSha256 -Path $file.FullName
        })
    }
    return $map
}

function Get-ExactManifestValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,
        [Parameter(Mandatory = $true)]
        [string]$Field,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )
    $fieldPattern = [regex]::Escape($Field)
    $matches = [regex]::Matches(
        $Text,
        "(?m)^$fieldPattern=([^\r\n]*)\r?$")
    if ($matches.Count -ne 1) {
        throw "$Context field is missing or duplicated: $Field"
    }
    return $matches[0].Groups[1].Value
}

function Assert-ManifestRows {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,
        [Parameter(Mandatory = $true)]
        [string[]]$Rows,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )
    foreach ($row in $Rows) {
        $parts = $row.Split('=', 2)
        $actual = Get-ExactManifestValue `
            -Text $Text -Field $parts[0] -Context $Context
        if ($actual -cne $parts[1]) {
            throw "$Context row mismatch: $($parts[0])"
        }
    }
}

function Assert-FileContainsAsciiPatternsLowMemory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string[]]$Patterns,
        [switch]$MustBeAbsent
    )

    $pending = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    $maxPatternLength = 0
    foreach ($pattern in $Patterns) {
        if ([string]::IsNullOrEmpty($pattern)) {
            throw 'E4 binary audit pattern must not be empty'
        }
        [void]$pending.Add($pattern)
        $maxPatternLength = [Math]::Max(
            $maxPatternLength,
            $pattern.Length)
    }

    $stream = [IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] (1024 * 1024)
        $carry = ''
        while ($MustBeAbsent -or $pending.Count -gt 0) {
            $count = $stream.Read($buffer, 0, $buffer.Length)
            if ($count -le 0) { break }
            $chunk = $carry +
                [Text.Encoding]::ASCII.GetString($buffer, 0, $count)
            foreach ($pattern in @($pending)) {
                if ($chunk.IndexOf(
                        $pattern,
                        [StringComparison]::Ordinal) -ge 0) {
                    if ($MustBeAbsent) {
                        throw "E4 engine contains a forbidden marker: $pattern"
                    }
                    [void]$pending.Remove($pattern)
                }
            }
            $carryLength = [Math]::Min(
                $maxPatternLength - 1,
                $chunk.Length)
            $carry = if ($carryLength -gt 0) {
                $chunk.Substring($chunk.Length - $carryLength)
            } else {
                ''
            }
        }
    }
    finally {
        $stream.Dispose()
    }
    if (-not $MustBeAbsent -and $pending.Count -gt 0) {
        throw "E4 engine marker is missing: $(@($pending) -join ', ')"
    }
}

$baseFiles = Get-RelativeFileMap -Path $baseStaging
$candidateFiles = Get-RelativeFileMap -Path $staging
$allowedEvidence = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($evidenceName in $evidenceNames) {
    [void]$allowedEvidence.Add(
        "$evidenceRelativeRoot/$evidenceName")
}
foreach ($baseRelative in $baseFiles.Keys) {
    if (-not $candidateFiles.ContainsKey($baseRelative)) {
        throw "E4 staging dropped a base file: $baseRelative"
    }
    if ($baseRelative -in $mutableBaseFiles) { continue }
    if ($candidateFiles[$baseRelative].sha256 -cne
            $baseFiles[$baseRelative].sha256) {
        throw "E4 changed a forbidden base file: $baseRelative"
    }
}
foreach ($candidateRelative in $candidateFiles.Keys) {
    if ($baseFiles.ContainsKey($candidateRelative)) { continue }
    if (-not $allowedEvidence.Contains($candidateRelative)) {
        throw "E4 staging added an unapproved file: $candidateRelative"
    }
}
if ($candidateFiles.Count -ne
        $baseFiles.Count + $allowedEvidence.Count) {
    throw (
        'E4 staging file-count delta is not exact: ' +
        "base=$($baseFiles.Count) candidate=$($candidateFiles.Count) " +
        "evidence=$($allowedEvidence.Count)"
    )
}

$engineRelative = 'lib/libWPEWebKit-2.0.so.1'
$settingsRelative = 'data/settings.conf'
$entryRelative = 'BB10Browser44'
foreach ($requiredRelative in @(
    $engineRelative,
    $settingsRelative,
    $entryRelative,
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)) {
    if (-not $candidateFiles.ContainsKey($requiredRelative)) {
        throw "E4 staging lacks required file: $requiredRelative"
    }
}
if ($baseFiles[$engineRelative].sha256 -cne
        $expectedBaseEngineSha256) {
    throw 'E4 base staging does not contain the pinned E3 engine'
}
if ($candidateFiles[$engineRelative].sha256 -cne
        $expectedE4StagedEngineSha256) {
    throw 'E4 staging does not contain the pinned stripped E4 engine'
}
if ($candidateFiles[$settingsRelative].sha256 -cne
        $expectedSettingsSha256) {
    throw 'E4 staging settings changed from the measured hot baseline'
}
if ($candidateFiles[$entryRelative].sha256 -cne
        $ExpectedEntrySha256) {
    throw 'E4 staging app executable changed from its audited base'
}

$enginePath = $candidateFiles[$engineRelative].path
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $enginePath -Patterns @(
    'BB10_WPE_IMAGE_DECODER_PRIORITY_BOOST',
    'sync-image-decode'
)
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $enginePath -MustBeAbsent -Patterns @(
    '__llvm_prf_data',
    '__llvm_prf_cnts',
    '__llvm_prf_names',
    'BB10_WPE_MIMALLOC_COLLECT'
)

$settingsText = [IO.File]::ReadAllText(
    $candidateFiles[$settingsRelative].path)
foreach ($requiredSetting in @(
    'image-decoder-priority-boost=off',
    'jsc-gc-telemetry=off',
    'webcore-phase-telemetry=off',
    'jsc-jit=baseline',
    'jsc-concurrent-jit=off',
    'jsc-regexp-jit=off',
    'jsc-baseline-threshold=1000',
    'jsc-ram=768',
    'keep-awake=on'
)) {
    $pattern = "(?m)^$([regex]::Escape($requiredSetting))\r?$"
    if ([regex]::Matches($settingsText, $pattern).Count -ne 1) {
        throw "E4 settings contract is missing: $requiredSetting"
    }
}

$evidenceRoot = Join-Path $staging `
    $evidenceRelativeRoot.Replace('/', '\')
$buildManifest = Join-Path $evidenceRoot `
    'E4_IMAGE_DECODE_BUILD_MANIFEST.txt'
$artifactGate = Join-Path $evidenceRoot `
    'E4_IMAGE_DECODE_ARTIFACT_GATE.txt'
$complete = Join-Path $evidenceRoot `
    'E4_IMAGE_DECODE_COMPLETE.txt'
$buildText = [IO.File]::ReadAllText($buildManifest)
$gateText = [IO.File]::ReadAllText($artifactGate)
$completeText = [IO.File]::ReadAllText($complete)
Assert-ManifestRows -Text $buildText -Context 'E4 build manifest' `
    -Rows @(
        'schema=wpe2444-e4-image-decode-build-v1',
        'profile=bb10browser-2444-e4-image-decode-r1',
        'stage=e4-image-decode',
        'parent_profile=bb10browser-2444-e3-pgo-use-r4',
        "engine_sha256=$expectedE4SourceEngineSha256",
        'pgo_mode=use',
        'pgo_changed_tu_count=2',
        'pgo_strict_tu_count=5',
        'incremental_compiled_tu_count=7',
        'incremental_link_count=1',
        'image_decoder_priority_opt_in=sched-rr-11-call-scoped',
        'synchronous_image_decode_telemetry=debug-opt-in',
        'status=pass'
    )
Assert-ManifestRows -Text $gateText -Context 'E4 artifact gate' `
    -Rows @(
        'schema=wpe2444-e4-image-decode-artifact-gate-v1',
        "candidate_sha256=$expectedE4SourceEngineSha256",
        'public_abi=match-e3',
        'needed_soname=match-e3',
        'arm_attributes=match-e3',
        'pgo_profile_sections=absent',
        'unresolved_profile_runtime=absent',
        'runtime_gate=BB10_WPE_IMAGE_DECODER_PRIORITY_BOOST-default-off',
        'telemetry_gate=BB10_WPE_WEBCORE_PHASE_TELEMETRY-default-off',
        'status=pass'
    )
$buildManifestSha256 = Get-LowerSha256 -Path $buildManifest
$artifactGateSha256 = Get-LowerSha256 -Path $artifactGate
Assert-ManifestRows -Text $completeText -Context 'E4 completion' `
    -Rows @(
        'schema=wpe2444-e4-image-decode-complete-v1',
        "engine_sha256=$expectedE4SourceEngineSha256",
        "build_manifest_sha256=$buildManifestSha256",
        "artifact_gate_sha256=$artifactGateSha256",
        'status=pass'
    )

$packageInputsPath =
    $candidateFiles['lib/build-provenance/PACKAGE_INPUTS.txt'].path
$packageInputsText = [IO.File]::ReadAllText($packageInputsPath)
$descriptorName = Split-Path $descriptor -Leaf
$descriptorEntry = "native/$descriptorName"
Assert-ManifestRows -Text $packageInputsText `
    -Context 'E4 PACKAGE_INPUTS' -Rows @(
        "app_commit=$ExpectedAppCommit",
        "build_id_override=$ExpectedBuildId",
        "build_flavor=$ExpectedFlavor",
        'package_profile=b154-e4-image-decode-r1',
        "package_descriptor_name=$descriptorName",
        "package_descriptor_entry=$descriptorEntry",
        "base_bar_sha256=$ExpectedBaseBarSha256",
        "base_engine_sha256=$expectedBaseEngineSha256",
        "base_artifact_volume=$expectedBaseArtifactVolume",
        'e4_image_decode_overlay=on',
        'e4_image_decode_default=off',
        'e4_image_decode_policy=sched-rr-11-call-scoped',
        "e4_artifact_volume=$expectedE4ArtifactVolume",
        "e4_source_engine_sha256=$expectedE4SourceEngineSha256",
        "e4_staged_engine_sha256=$expectedE4StagedEngineSha256",
        "e4_build_manifest_sha256=$buildManifestSha256",
        "e4_artifact_gate_sha256=$artifactGateSha256"
    )

$runtimeManifestRelative =
    'lib/build-provenance/runtime-windows-sha256.txt'
$runtimeManifestPath = $candidateFiles[$runtimeManifestRelative].path
$runtimeRows = @(
    Get-Content -LiteralPath $runtimeManifestPath |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
)
$runtimeMap = [Collections.Generic.Dictionary[string, string]]::new(
    [StringComparer]::Ordinal)
foreach ($runtimeRow in $runtimeRows) {
    if ($runtimeRow -cnotmatch '^([0-9a-f]{64})  (.+)$') {
        throw "Malformed E4 runtime hash row: $runtimeRow"
    }
    if ($runtimeMap.ContainsKey($Matches[2])) {
        throw "Duplicate E4 runtime hash path: $($Matches[2])"
    }
    $runtimeMap.Add($Matches[2], $Matches[1])
}
if ($runtimeMap.Count -ne $candidateFiles.Count - 1) {
    throw 'E4 runtime hash manifest has an unexpected row count'
}
foreach ($candidateRelative in $candidateFiles.Keys) {
    if ($candidateRelative -ceq $runtimeManifestRelative) { continue }
    if (-not $runtimeMap.ContainsKey($candidateRelative) -or
            $runtimeMap[$candidateRelative] -cne
                $candidateFiles[$candidateRelative].sha256) {
        throw "E4 runtime hash mismatch: $candidateRelative"
    }
}

. C:\bb10dev\_scripts\bb10-env.ps1
$manifest = & blackberry-nativepackager -listManifest $bar
if ($LASTEXITCODE -ne 0) {
    throw 'E4 BAR manifest audit command failed'
}
$manifestText = $manifest -join "`n"
$manifestUnfolded = $manifestText -replace "`r?`n[ `t]+", ''
if ($manifestUnfolded -match 'LLVM_PROFILE_FILE') {
    throw 'E4 BAR must not contain LLVM_PROFILE_FILE'
}
if ($manifestText -notmatch
        '(?m)^Application-Development-Mode:\s*false\s*$' -or
        $manifestText -notmatch '(?m)^Package-Id:\s*testRel_' -or
        $manifestText -notmatch
            "(?m)^(?:Application|Package)-Version:\s*\d+\.\d+\.\d+\.$ExpectedBuildId\s*$") {
    throw 'E4 BAR identity/build manifest contract failed'
}
$expectedApplicationName = if ($ExpectedFlavor -eq 'Debug') {
    'BB10Browser44 Debug'
} else {
    'BB10Browser44'
}
if ($manifestText -notmatch
        "(?m)^Application-Name:\s*$([regex]::Escape($expectedApplicationName))\s*$") {
    throw 'E4 BAR flavor identity mismatch'
}

$actualAssets = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($match in [regex]::Matches(
        $manifestUnfolded,
        '(?m)^Archive-Asset-Name:\s+(\S+)\r?$')) {
    if (-not $actualAssets.Add($match.Groups[1].Value)) {
        throw "Duplicate E4 BAR asset: $($match.Groups[1].Value)"
    }
}
$expectedAssets = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($candidateRelative in $candidateFiles.Keys) {
    [void]$expectedAssets.Add("native/$candidateRelative")
}
[void]$expectedAssets.Add($descriptorEntry)
if (-not $actualAssets.SetEquals($expectedAssets)) {
    throw (
        'E4 BAR exact asset set differs from staging: ' +
        "actual=$($actualAssets.Count) expected=$($expectedAssets.Count)"
    )
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($bar)
try {
    foreach ($candidateRelative in $candidateFiles.Keys) {
        $entryName = "native/$candidateRelative"
        $entries = @($archive.Entries | Where-Object {
                $_.FullName -ceq $entryName
            })
        if ($entries.Count -ne 1 -or
                [long]$entries[0].Length -ne
                    $candidateFiles[$candidateRelative].bytes) {
            throw "E4 BAR entry identity/length mismatch: $entryName"
        }
        $entryStream = $entries[0].Open()
        $algorithm = [Security.Cryptography.SHA256]::Create()
        try {
            $archiveHashText = [BitConverter]::ToString(
                $algorithm.ComputeHash($entryStream))
            $archiveSha256 =
                $archiveHashText.Replace('-', '').ToLowerInvariant()
        }
        finally {
            $algorithm.Dispose()
            $entryStream.Dispose()
        }
        if ($archiveSha256 -cne
                $candidateFiles[$candidateRelative].sha256) {
            throw "E4 BAR entry hash mismatch: $entryName"
        }
    }
    $descriptorEntries = @($archive.Entries | Where-Object {
            $_.FullName -ceq $descriptorEntry
        })
    if ($descriptorEntries.Count -ne 1 -or
            [long]$descriptorEntries[0].Length -ne
                (Get-Item -LiteralPath $descriptor).Length) {
        throw 'E4 BAR descriptor entry identity/length mismatch'
    }
    $descriptorStream = $descriptorEntries[0].Open()
    $descriptorAlgorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $descriptorHashText = [BitConverter]::ToString(
            $descriptorAlgorithm.ComputeHash($descriptorStream))
        $archiveDescriptorSha256 =
            $descriptorHashText.Replace('-', '').ToLowerInvariant()
    }
    finally {
        $descriptorAlgorithm.Dispose()
        $descriptorStream.Dispose()
    }
    if ($archiveDescriptorSha256 -cne
            (Get-LowerSha256 -Path $descriptor)) {
        throw 'E4 BAR descriptor entry hash mismatch'
    }
}
finally {
    $archive.Dispose()
}

$barSha256 = Get-LowerSha256 -Path $bar
Write-Output (
    'E4_IMAGE_DECODE_BAR_AUDIT_OK ' +
    "flavor=$ExpectedFlavor build_id=$ExpectedBuildId " +
    "files=$($candidateFiles.Count) bar_sha256=$barSha256 " +
    "engine_sha256=$expectedE4StagedEngineSha256"
)
