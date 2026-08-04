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
    [int]$ExpectedBuildId = 189,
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

# This audit is intentionally a delta audit over an already-passed E5 BAR.
# The experiment may replace one engine DSO, update two provenance files, and
# add the exact E7 image/telemetry manifest and checksum evidence. Every other
# packaged byte must remain equal.

$ErrorActionPreference = 'Stop'
$contractFinalized = $true
$expectedBaseEngineSha256 =
    'e433ac2bfdb9288610160e756ba196ce7ae8f7a5b4369557e9105267e3f0f10a'
$expectedE7SourceEngineSha256 =
    'f602b972963c5f508f735ced4bef0dfaf3d4103cf0b6a3d7ae530426eeba5a8c'
$expectedE7StagedEngineSha256 =
    '8bea1ffd24642be52d533d930c530b8010f58f134d273da6f1b70a2392dfd5d8'
$expectedE7BuildManifestSha256 =
    '83fe4d05dbae5a66d175c928b0e711b25ee8344f50ee26a4f02faaa7c2cf1f5e'
$expectedE7CompleteSha256 =
    '419dca6bfb5671e6716da10054ee3a0bb61112f7a6292f6c59dafacccdb61b1c'
$expectedSettingsSha256 =
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
$expectedE7ArtifactVolume =
    'bb10browser-2444-artifacts-e7-image-async-r1'
$expectedBaseArtifactVolume =
    'bb10browser-2444-artifacts-e5-consolidated-r2'
$evidenceRelativeRoot = 'lib/build-provenance/e7-image-async'
$evidenceNames = @(
    'E7_IMAGE_ASYNC_BUILD_MANIFEST.txt',
    'E7_IMAGE_ASYNC_COMPLETE.sha256'
)
$mutableBaseFiles = @(
    'lib/libWPEWebKit-2.0.so.1',
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)

if (-not $contractFinalized) {
    throw (
        'E7 audit is not finalized. Pin the exact source and stripped ' +
        'engine SHA-256 values before use.'
    )
}
if ($ExpectedBuildId -notin @(189, 190)) {
    throw 'The E7 image-async audit supports BuildId 189 and 190 only.'
}
$candidatePackageProfile = "b$ExpectedBuildId-e7-image-async-r1"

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
        throw "E7 audit path escapes the app root: $fullScopedPath"
    }
}
if (-not (Test-Path -LiteralPath $bar -PathType Leaf)) {
    throw "E7 BAR is missing: $bar"
}
if (-not (Test-Path -LiteralPath $descriptor -PathType Leaf)) {
    throw "E7 package descriptor is missing: $descriptor"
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
            throw 'E7 binary audit pattern must not be empty'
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
                        throw "E7 engine contains a forbidden marker: $pattern"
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
        throw "E7 engine marker is missing: $(@($pending) -join ', ')"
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
        throw "E7 staging dropped a base file: $baseRelative"
    }
    if ($baseRelative -in $mutableBaseFiles) { continue }
    if ($candidateFiles[$baseRelative].sha256 -cne
            $baseFiles[$baseRelative].sha256) {
        throw "E7 changed a forbidden base file: $baseRelative"
    }
}
foreach ($candidateRelative in $candidateFiles.Keys) {
    if ($baseFiles.ContainsKey($candidateRelative)) { continue }
    if (-not $allowedEvidence.Contains($candidateRelative)) {
        throw "E7 staging added an unapproved file: $candidateRelative"
    }
}
if ($candidateFiles.Count -ne
        $baseFiles.Count + $allowedEvidence.Count) {
    throw (
        'E7 staging file-count delta is not exact: ' +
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
        throw "E7 staging lacks required file: $requiredRelative"
    }
}
if ($baseFiles[$engineRelative].sha256 -cne
        $expectedBaseEngineSha256) {
    throw 'E7 base staging does not contain the pinned E5 engine'
}
if ($candidateFiles[$engineRelative].sha256 -cne
        $expectedE7StagedEngineSha256) {
    throw 'E7 staging does not contain the pinned stripped E7 engine'
}
if ($candidateFiles[$settingsRelative].sha256 -cne
        $expectedSettingsSha256) {
    throw 'E7 staging settings changed from the measured hot baseline'
}
if ($candidateFiles[$entryRelative].sha256 -cne
        $ExpectedEntrySha256) {
    throw 'E7 staging app executable changed from its audited base'
}

$enginePath = $candidateFiles[$engineRelative].path
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $enginePath -Patterns @(
    'BB10_WPE2444_QNX_IMAGE_ASYNC_E7|contract=v1|environment=BB10_WPE_IMAGE_ASYNC_DECODE_THRESHOLD_KB|shared-knob=image-async-decode-threshold-kb.txt|single-frame-kb=64..4096|default-kb=500|animated-kb=100|subsampling=unsupported-scalable-decoder',
    'BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7|contract=v1|environment=BB10_WPE_SLOW_SCRIPT_TELEMETRY|default=off|threshold-ms=100|limit=64|scope=classic-script-evaluate|url=http-host-path-query-fragment-credentials-stripped',
    'BB10_WPE2444_QNX_WEBAUDIO_V1|backend=qsa|format=s16le|rate=44100|channels=2|quantum=128',
    'BB10_WPE2444_QNX_FFT_V1|algorithm=radix2|minimum=4|maximum=32768|dependency=none',
    'BB10_WPE2444_QNX_AUDIO_READER_V1|formats=wav-pcm8-pcm16-pcm24-pcm32-f32|compressed=mmrenderer',
    'video/mp4'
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
    'media-playback=on',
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
        throw "E7 settings contract is missing: $requiredSetting"
    }
}

$evidenceRoot = Join-Path $staging `
    $evidenceRelativeRoot.Replace('/', '\')
$buildManifest = Join-Path $evidenceRoot `
    'E7_IMAGE_ASYNC_BUILD_MANIFEST.txt'
$complete = Join-Path $evidenceRoot `
    'E7_IMAGE_ASYNC_COMPLETE.sha256'
$buildText = [IO.File]::ReadAllText($buildManifest)
Assert-ManifestRows -Text $buildText -Context 'E7 build manifest' `
    -Rows @(
        'schema=wpe2444-e7-image-async-build-v1',
        'stage=e7-image-async',
        'parent=bb10browser-2444-artifacts-e6-qnx-media-r1',
        'tool_git_head=a104e256629a2be361a630dff080b8be9ae6975b',
        'tool_archive_sha256=7f1c94039329e930042867d1ca31996366eea048855c847022b6d09935420c77',
        'changed_source=Source/WebCore/platform/graphics/ImageSource.cpp',
        'supplemental_changed_source=Source/WebCore/bindings/js/ScriptController.cpp',
        'single_frame_default_kb=500',
        'single_frame_range_kb=64..4096',
        'animated_kb=100',
        'subsampling=unsupported-scalable-decoder',
        'slow_script_default=off',
        'slow_script_threshold_ms=100',
        'slow_script_limit=64',
        'slow_script_url=http-host-path-query-fragment-credentials-stripped',
        'toolchain_sha256=e009456948e36fe2a1bc6a16dc71a5d355392eeb11c75a5e87e1c2106ccb8ecf',
        'toolchain_lf_sha256=02880aea1372e29d2ea07902b1dfcc2a66eda2a18878655b0182da750c21ea3b',
        'cmake_regeneration=skipped-identical-toolchain-timestamp',
        'enable_video=ON',
        'enable_web_audio=ON',
        'enable_media_source=ON',
        'use_qnx_media=ON',
        'use_external_holepunch=ON',
        'use_gstreamer=OFF',
        'pgo=E3-profile-retained;out-of-date-ImageSource+ScriptController-functions-nonfatal',
        "engine_sha256=$expectedE7SourceEngineSha256",
        'status=pass'
    )
$buildManifestSha256 = Get-LowerSha256 -Path $buildManifest
$completeSha256 = Get-LowerSha256 -Path $complete
if ($buildManifestSha256 -cne $expectedE7BuildManifestSha256 -or
        $completeSha256 -cne $expectedE7CompleteSha256) {
    throw 'E7 evidence files do not match the pinned completed build'
}
$completeLines = @(Get-Content -LiteralPath $complete)
if ($completeLines.Count -ne 2 -or
        $completeLines[0] -cne
            "$buildManifestSha256  /artifacts/bootstrap/E7_IMAGE_ASYNC_BUILD_MANIFEST.txt" -or
        $completeLines[1] -cne
            "$expectedE7SourceEngineSha256  /artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5") {
    throw 'E7 completion checksums do not pin the exact manifest and source engine'
}

$packageInputsPath =
    $candidateFiles['lib/build-provenance/PACKAGE_INPUTS.txt'].path
$packageInputsText = [IO.File]::ReadAllText($packageInputsPath)
$descriptorName = Split-Path $descriptor -Leaf
$descriptorEntry = "native/$descriptorName"
Assert-ManifestRows -Text $packageInputsText `
    -Context 'E7 PACKAGE_INPUTS' -Rows @(
        "app_commit=$ExpectedAppCommit",
        "build_id_override=$ExpectedBuildId",
        "build_flavor=$ExpectedFlavor",
        "package_profile=$candidatePackageProfile",
        "package_descriptor_name=$descriptorName",
        "package_descriptor_entry=$descriptorEntry",
        "base_bar_sha256=$ExpectedBaseBarSha256",
        "base_engine_sha256=$expectedBaseEngineSha256",
        "base_artifact_volume=$expectedBaseArtifactVolume",
        'e7_image_async_overlay=on',
        'e7_single_frame_default_kb=500',
        'e7_single_frame_range_kb=64..4096',
        'e7_animated_kb=100',
        'e7_slow_script_default=off',
        'e7_slow_script_threshold_ms=100',
        'e7_slow_script_limit=64',
        'e7_video=on',
        'e7_web_audio=on',
        'e7_media_source=on',
        "e7_artifact_volume=$expectedE7ArtifactVolume",
        "e7_source_engine_sha256=$expectedE7SourceEngineSha256",
        "e7_staged_engine_sha256=$expectedE7StagedEngineSha256",
        "e7_build_manifest_sha256=$buildManifestSha256",
        "e7_complete_sha256=$completeSha256"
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
        throw "Malformed E7 runtime hash row: $runtimeRow"
    }
    if ($runtimeMap.ContainsKey($Matches[2])) {
        throw "Duplicate E7 runtime hash path: $($Matches[2])"
    }
    $runtimeMap.Add($Matches[2], $Matches[1])
}
if ($runtimeMap.Count -ne $candidateFiles.Count - 1) {
    throw 'E7 runtime hash manifest has an unexpected row count'
}
foreach ($candidateRelative in $candidateFiles.Keys) {
    if ($candidateRelative -ceq $runtimeManifestRelative) { continue }
    if (-not $runtimeMap.ContainsKey($candidateRelative) -or
            $runtimeMap[$candidateRelative] -cne
                $candidateFiles[$candidateRelative].sha256) {
        throw "E7 runtime hash mismatch: $candidateRelative"
    }
}

. C:\bb10dev\_scripts\bb10-env.ps1
$manifest = & blackberry-nativepackager -listManifest $bar
if ($LASTEXITCODE -ne 0) {
    throw 'E7 BAR manifest audit command failed'
}
$manifestText = $manifest -join "`n"
$manifestUnfolded = $manifestText -replace "`r?`n[ `t]+", ''
if ($manifestUnfolded -match 'LLVM_PROFILE_FILE') {
    throw 'E7 BAR must not contain LLVM_PROFILE_FILE'
}
if ($manifestText -notmatch
        '(?m)^Application-Development-Mode:\s*false\s*$' -or
        $manifestText -notmatch '(?m)^Package-Id:\s*testRel_' -or
        $manifestText -notmatch
            "(?m)^(?:Application|Package)-Version:\s*\d+\.\d+\.\d+\.$ExpectedBuildId\s*$") {
    throw 'E7 BAR identity/build manifest contract failed'
}
$expectedApplicationName = if ($ExpectedFlavor -eq 'Debug') {
    'BB10Browser44 Debug'
} else {
    'BB10Browser44'
}
if ($manifestText -notmatch
        "(?m)^Application-Name:\s*$([regex]::Escape($expectedApplicationName))\s*$") {
    throw 'E7 BAR flavor identity mismatch'
}

$actualAssets = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($match in [regex]::Matches(
        $manifestUnfolded,
        '(?m)^Archive-Asset-Name:\s+(\S+)\r?$')) {
    if (-not $actualAssets.Add($match.Groups[1].Value)) {
        throw "Duplicate E7 BAR asset: $($match.Groups[1].Value)"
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
        'E7 BAR exact asset set differs from staging: ' +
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
            throw "E7 BAR entry identity/length mismatch: $entryName"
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
            throw "E7 BAR entry hash mismatch: $entryName"
        }
    }
    $descriptorEntries = @($archive.Entries | Where-Object {
            $_.FullName -ceq $descriptorEntry
        })
    if ($descriptorEntries.Count -ne 1 -or
            [long]$descriptorEntries[0].Length -ne
                (Get-Item -LiteralPath $descriptor).Length) {
        throw 'E7 BAR descriptor entry identity/length mismatch'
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
        throw 'E7 BAR descriptor entry hash mismatch'
    }
}
finally {
    $archive.Dispose()
}

$barSha256 = Get-LowerSha256 -Path $bar
Write-Output (
    'E7_IMAGE_ASYNC_BAR_AUDIT_OK ' +
    "flavor=$ExpectedFlavor build_id=$ExpectedBuildId " +
    "files=$($candidateFiles.Count) bar_sha256=$barSha256 " +
    "engine_sha256=$expectedE7StagedEngineSha256"
)
