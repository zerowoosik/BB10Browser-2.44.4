param(
    [Parameter(Mandatory = $true)][string]$BarRel,
    [Parameter(Mandatory = $true)][string]$StagingDir,
    [Parameter(Mandatory = $true)][string]$BaseStagingDir,
    [Parameter(Mandatory = $true)][string]$DescriptorPath,
    [ValidateRange(1, 65535)][int]$ExpectedBuildId = 191,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')][string]$ExpectedFlavor,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')][string]$ExpectedEntrySha256,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{40}$')][string]$ExpectedToolCommit
)

# Delta audit for the E8 r3 overlay. The only payload changes allowed over the
# audited E3 app BAR are the engine DSO, two package provenance manifests,
# and two r3 evidence files. The app executable and settings stay identical.

$ErrorActionPreference = 'Stop'
$expectedBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedE8SourceEngineSha256 =
    '8a036625a4450e73ff79c843713dbdbaa3f23eff72ba4d6683b5b65ae3ba66ee'
$expectedE8StagedEngineSha256 =
    '9e83fd39b3c689ac4d78c851031473aa62025e4030788c522644a25e97a50ed3'
$expectedBuildManifestSha256 =
    '48871ee70f1dd702758c4248ccab242d0fda845cc983e234bf4516aa30b0e1e1'
$expectedCompleteSha256 =
    'e1f6855219f065c522ea3392148b8302a5965346644a8706eb1e9237b40d722d'
$expectedSettingsSha256 = if ($ExpectedBuildId -ge 199) {
    'a6dff5df31a76889922c864c242b72cdebd95436581d80dda636d16e61dd3914'
} elseif ($ExpectedBuildId -ge 198) {
    '31557cb0d334a42ce8ed910bb95a3a663c6c7ffeb47bfd72166373bf17025cb6'
} elseif ($ExpectedBuildId -ge 197) {
    'a1fc933371d20c58b0f8153dcc42d65e45385796e8e4c6d7d2924fa64c37f832'
} elseif ($ExpectedBuildId -ge 193) {
    '056b09ee374a69eb707bc830a42c9f1918c05d1c614d7525f4f8c4f1fe46edbf'
} elseif ($ExpectedBuildId -ge 192) {
    '88a0b3e0e0aae1176991d4b26bbe15d69ff6ff2c3dc167b1a79fd2d1b38d79aa'
} else {
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
}
$candidatePackageProfile =
    "b$ExpectedBuildId-e8-image-subsampling-r3"
if ($ExpectedBuildId -notin @(191, 192, 193, 194, 195, 196, 197, 198, 199)) {
    throw 'The E8 r3 image-subsampling audit supports BuildId 191 through 199 only.'
}
$evidenceRelativeRoot = 'lib/build-provenance/e8-image-subsampling-r3'
$evidenceNames = @(
    'E8_IMAGE_SUBSAMPLING_R3_BUILD_MANIFEST.txt',
    'E8_IMAGE_SUBSAMPLING_R3_COMPLETE.sha256'
)
$mutableBaseFiles = @(
    'lib/libWPEWebKit-2.0.so.1',
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)
$exactE8Marker =
    'BB10_WPE2444_QNX_JPEG_SUBSAMPLING_E8|contract=v1' +
    '|environment=BB10_WPE_JPEG_SUBSAMPLING_MAX_LEVEL' +
    '|shared-knob=jpeg-subsampling-max-level.txt' +
    '|levels=0..3|default=0|decoder=libjpeg-scale-denom' +
    '|upgrade=reset-and-redecode' +
    '|telemetry=BB10_WPE_IMAGE_DECODE_TELEMETRY' +
    '|telemetry-shared-knob=image-decode-telemetry.txt' +
    '|telemetry-default=off|telemetry-limit=128' +
    '|scope=html-img+css-background+svg|canvas=unchanged|webp=unchanged'
$exactE8R2Marker =
    'BB10_WPE2444_QNX_JPEG_SUBSAMPLING_E8_R2|contract=v2' +
    '|parent=E8-r1|selector=decoder-capability-not-5mp-policy' +
    '|configured-levels=0..3|default=0' +
    '|selection-telemetry=event=image-subsampling-select' +
    '|selection-telemetry-limit=128|decode-telemetry=retained' +
    '|scope=html-img+css-background+svg' +
    '|canvas=unchanged|webp=unchanged'
$exactE8R3Marker =
    'BB10_WPE2444_QNX_IMAGE_SUBSAMPLING_E8_R3|contract=v3' +
    '|parent=E8-r2|selector=never-upscale-floor-log2' +
    '|jpeg=libjpeg-scale-denom|webp=static-libwebp-scaled-decode' +
    '|webp-environment=BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL' +
    '|webp-shared-knob=webp-subsampling-max-level.txt' +
    '|levels=0..3|default=0|upgrade=reset-and-redecode' +
    '|telemetry=selection+jpeg-decode+webp-decode' +
    '|scope=html-img+css-background+svg' +
    '|animated-webp=unchanged|canvas=unchanged'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$bar = Join-Path $root $BarRel
$staging = (Resolve-Path -LiteralPath $StagingDir).Path
$baseStaging = (Resolve-Path -LiteralPath $BaseStagingDir).Path
$descriptor = (Resolve-Path -LiteralPath $DescriptorPath).Path
foreach ($scopedPath in @($bar, $staging, $baseStaging, $descriptor)) {
    $fullPath = [IO.Path]::GetFullPath($scopedPath)
    if (-not $fullPath.StartsWith(
            "$root\", [StringComparison]::OrdinalIgnoreCase)) {
        throw "E8 audit path escapes the app root: $fullPath"
    }
}
foreach ($requiredPath in @($bar, $descriptor)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "E8 audit input is missing: $requiredPath"
    }
}

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
    return $hash.ToLowerInvariant()
}

function Get-RelativeFileMap {
    param([Parameter(Mandatory = $true)][string]$Path)
    $prefix = $Path.TrimEnd('\') + '\'
    $map = [Collections.Generic.Dictionary[string, object]]::new(
        [StringComparer]::Ordinal)
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -File) {
        $relative = $file.FullName.Substring($prefix.Length).Replace('\', '/')
        if ($map.ContainsKey($relative)) {
            throw "Duplicate staging path: $relative"
        }
        $map.Add($relative, [pscustomobject]@{
            path = $file.FullName
            bytes = [long]$file.Length
            sha256 = Get-LowerSha256 $file.FullName
        })
    }
    return $map
}

function Assert-FileContainsAsciiPatternsLowMemory {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$Patterns,
        [switch]$MustBeAbsent
    )
    $pending = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    $maximumLength = 0
    foreach ($pattern in $Patterns) {
        if ([string]::IsNullOrEmpty($pattern)) {
            throw 'E8 audit pattern must not be empty'
        }
        [void]$pending.Add($pattern)
        $maximumLength = [Math]::Max($maximumLength, $pattern.Length)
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
                        $pattern, [StringComparison]::Ordinal) -ge 0) {
                    if ($MustBeAbsent) {
                        throw "E8 engine contains a forbidden marker: $pattern"
                    }
                    [void]$pending.Remove($pattern)
                }
            }
            $carryLength = [Math]::Min($maximumLength - 1, $chunk.Length)
            $carry = if ($carryLength -gt 0) {
                $chunk.Substring($chunk.Length - $carryLength)
            } else { '' }
        }
    }
    finally { $stream.Dispose() }
    if (-not $MustBeAbsent -and $pending.Count -gt 0) {
        throw "E8 engine marker is missing: $(@($pending) -join ', ')"
    }
}

$baseFiles = Get-RelativeFileMap $baseStaging
$candidateFiles = Get-RelativeFileMap $staging
$allowedEvidence = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($name in $evidenceNames) {
    [void]$allowedEvidence.Add("$evidenceRelativeRoot/$name")
}
foreach ($relative in $baseFiles.Keys) {
    if (-not $candidateFiles.ContainsKey($relative)) {
        throw "E8 staging dropped a base file: $relative"
    }
    if ($relative -in $mutableBaseFiles) { continue }
    if ($candidateFiles[$relative].sha256 -cne $baseFiles[$relative].sha256) {
        throw "E8 staging changed a forbidden base file: $relative"
    }
}
foreach ($relative in $candidateFiles.Keys) {
    if ($baseFiles.ContainsKey($relative)) { continue }
    if (-not $allowedEvidence.Contains($relative)) {
        throw "E8 staging added an unapproved file: $relative"
    }
}
if ($candidateFiles.Count -ne $baseFiles.Count + $allowedEvidence.Count) {
    throw 'E8 staging file-count delta is not exact'
}

$engineRelative = 'lib/libWPEWebKit-2.0.so.1'
$settingsRelative = 'data/settings.conf'
$entryRelative = 'BB10Browser44'
foreach ($relative in @(
    $engineRelative,
    $settingsRelative,
    $entryRelative,
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)) {
    if (-not $candidateFiles.ContainsKey($relative)) {
        throw "E8 staging lacks required file: $relative"
    }
}
if ($baseFiles[$engineRelative].sha256 -cne $expectedBaseEngineSha256 -or
        $candidateFiles[$engineRelative].sha256 -cne
            $expectedE8StagedEngineSha256 -or
        $candidateFiles[$settingsRelative].sha256 -cne
            $expectedSettingsSha256 -or
        $candidateFiles[$entryRelative].sha256 -cne $ExpectedEntrySha256) {
    throw 'E8 engine/app/settings hash contract failed'
}

$enginePath = $candidateFiles[$engineRelative].path
Assert-FileContainsAsciiPatternsLowMemory $enginePath @(
    $exactE8Marker,
    $exactE8R2Marker,
    $exactE8R3Marker,
    'BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL',
    'event=webp-decode',
    'BB10_WPE2444_QNX_IMAGE_ASYNC_E7|contract=v1|environment=BB10_WPE_IMAGE_ASYNC_DECODE_THRESHOLD_KB|shared-knob=image-async-decode-threshold-kb.txt|single-frame-kb=64..4096|default-kb=500|animated-kb=100|subsampling=e8-jpeg-specialized',
    'BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7',
    'BB10_WPE2444_QNX_WEBAUDIO_V1',
    'BB10_WPE2444_QNX_AUDIO_READER_V1',
    'video/mp4'
)
Assert-FileContainsAsciiPatternsLowMemory $enginePath @(
    '__llvm_prf_data',
    '__llvm_prf_cnts',
    '__llvm_prf_names',
    'BB10_WPE_MIMALLOC_COLLECT',
    'subsampling=unsupported-scalable-decoder'
) -MustBeAbsent
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $candidateFiles[$entryRelative].path `
    -Patterns @(
        'webp-subsampling-max-level',
        'BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL',
        'webp_subsampling_max='
    )
$settingsText = [IO.File]::ReadAllText(
    $candidateFiles[$settingsRelative].path)
if ($settingsText -match
        '(?m)^webp-subsampling-max-level=[1-3]\s*$') {
    throw 'E8 r3 product settings enabled WebP subsampling before device A/B'
}

$evidenceRoot = Join-Path $staging $evidenceRelativeRoot.Replace('/', '\')
$buildManifest = Join-Path $evidenceRoot $evidenceNames[0]
$complete = Join-Path $evidenceRoot $evidenceNames[1]
if ((Get-LowerSha256 $buildManifest) -cne $expectedBuildManifestSha256 -or
        (Get-LowerSha256 $complete) -cne $expectedCompleteSha256) {
    throw 'E8 evidence hashes do not match the pinned completed build'
}
$buildText = [IO.File]::ReadAllText($buildManifest)
foreach ($requiredRow in @(
    'schema=wpe2444-e8-image-subsampling-r3-build-v1',
    'stage=e8-image-subsampling-r3',
    'parent=bb10browser-2444-artifacts-e8-jpeg-subsampling-r2',
    'selector=never-upscale-floor-log2',
    'parent_engine_sha256=8325447b3d085081a50217d64d130c3a765eb90eb092b032b0aba577ef13e76b',
    'tool_git_head=8d58b06750841d23be571b6edabbef3133d1b43e',
    'tool_archive_sha256=f9164a89a3bf782d4af9fbe8d5dd287b5fc220bf3cb2045c3a81e16f64ca8bd0',
    'jpeg_levels=0..3',
    'webp_levels=0..3',
    'default_level=0',
    'telemetry_default=off',
    'selection_telemetry_limit=128',
    'decode_telemetry_limit=128',
    'scope=html-img+css-background+svg',
    'canvas=unchanged',
    'webp=static-scaled-decode',
    'animated_webp=unchanged',
    'enable_video=ON',
    'enable_web_audio=ON',
    'enable_media_source=ON',
    'use_qnx_media=ON',
    'use_external_holepunch=ON',
    'use_gstreamer=OFF',
    "engine_sha256=$expectedE8SourceEngineSha256",
    'status=pass'
)) {
    if ([regex]::Matches(
            $buildText, "(?m)^$([regex]::Escape($requiredRow))\r?$").Count -ne 1) {
        throw "E8 build manifest row is missing or duplicated: $requiredRow"
    }
}
$completeLines = @(Get-Content -LiteralPath $complete)
if ($completeLines.Count -ne 2 -or
        $completeLines[0] -cne
            "$expectedBuildManifestSha256  /artifacts/bootstrap/E8_IMAGE_SUBSAMPLING_R3_BUILD_MANIFEST.txt" -or
        $completeLines[1] -cne
            "$expectedE8SourceEngineSha256  /artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5") {
    throw 'E8 completion file does not pin the exact engine and manifest'
}

$packageInputs = [IO.File]::ReadAllText(
    $candidateFiles['lib/build-provenance/PACKAGE_INPUTS.txt'].path)
$descriptorName = Split-Path $descriptor -Leaf
$descriptorEntry = "native/$descriptorName"
foreach ($requiredRow in @(
    "package_profile=$candidatePackageProfile",
    "package_descriptor_name=$descriptorName",
    "package_descriptor_entry=$descriptorEntry",
    "base_e3_engine_sha256=$expectedBaseEngineSha256",
    'e8_image_subsampling_overlay=on',
    'e8_jpeg_levels=0..3',
    'e8_webp_levels=0..3',
    'e8_jpeg_default_level=0',
    'e8_webp_default_level=0',
    'e8_selector=never-upscale-floor-log2',
    'e8_image_decode_telemetry_default=off',
    'e8_image_decode_telemetry_limit=128',
    'e8_selection_telemetry_limit=128',
    'e8_decode_telemetry_limit=128',
    'e8_scope=html-img+css-background+svg',
    'e8_canvas=unchanged',
    'e8_static_webp=scaled-decode',
    'e8_animated_webp=unchanged',
    'e8_artifact_volume=bb10browser-2444-artifacts-e8-image-subsampling-r3-static-safe',
    "e8_source_engine_sha256=$expectedE8SourceEngineSha256",
    "e8_staged_engine_sha256=$expectedE8StagedEngineSha256",
    "e8_build_manifest_sha256=$expectedBuildManifestSha256",
    "e8_complete_sha256=$expectedCompleteSha256"
)) {
    if ([regex]::Matches(
            $packageInputs, "(?m)^$([regex]::Escape($requiredRow))\r?$").Count -ne 1) {
        throw "E8 PACKAGE_INPUTS row is missing or duplicated: $requiredRow"
    }
}
if ($ExpectedBuildId -ge 192) {
    foreach ($requiredWinnerRow in @(
        'product_fcp_image_admission=off',
        'product_image_async_decode_threshold_kb=256',
        'product_image_decode_telemetry=off',
        'product_jpeg_subsampling_level=1',
        'product_webp_subsampling_level=0'
    )) {
        if ([regex]::Matches(
                $packageInputs,
                "(?m)^$([regex]::Escape($requiredWinnerRow))\r?$").Count -ne 1) {
            throw "E8 winner PACKAGE_INPUTS row is missing or duplicated: $requiredWinnerRow"
        }
    }
    $settingsText = [IO.File]::ReadAllText(
        $candidateFiles[$settingsRelative].path)
    foreach ($requiredWinnerSetting in @(
        'fcp-image-admission=off',
        'image-async-decode-threshold-kb=256',
        'image-decode-telemetry=off',
        'jpeg-subsampling-max-level=1',
        'webp-subsampling-max-level=0'
    )) {
        if ([regex]::Matches(
                $settingsText,
                "(?m)^$([regex]::Escape($requiredWinnerSetting))\r?$").Count -ne 1) {
            throw "E8 winner setting is missing or duplicated: $requiredWinnerSetting"
        }
    }
}
if ([regex]::Matches(
        $packageInputs,
        '(?m)^base_e3_app_bar_sha256=[0-9a-f]{64}\r?$').Count -ne 1) {
    throw 'E8 PACKAGE_INPUTS does not pin exactly one base E3 app BAR hash'
}

$runtimeManifestPath =
    $candidateFiles['lib/build-provenance/runtime-windows-sha256.txt'].path
$manifestRows = @(Get-Content -LiteralPath $runtimeManifestPath)
$expectedRuntimeRows = @(Get-ChildItem -LiteralPath $staging -Recurse -File |
    Where-Object { $_.FullName -cne $runtimeManifestPath } |
    Sort-Object FullName |
    ForEach-Object {
        $hash = Get-LowerSha256 $_.FullName
        $relative = $_.FullName.Substring($staging.Length + 1).Replace('\', '/')
        "$hash  $relative"
    })
if ($manifestRows.Count -ne $expectedRuntimeRows.Count) {
    throw 'E8 runtime manifest row count mismatch'
}
for ($index = 0; $index -lt $manifestRows.Count; $index++) {
    if ($manifestRows[$index] -cne $expectedRuntimeRows[$index]) {
        throw "E8 runtime manifest mismatch at row $index"
    }
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($bar)
try {
    $descriptorEntries = @($archive.Entries | Where-Object {
        $_.FullName -ceq $descriptorEntry
    })
    if ($descriptorEntries.Count -ne 1) {
        throw 'E8 BAR does not contain the exact package descriptor'
    }
}
finally { $archive.Dispose() }

$descriptorText = [IO.File]::ReadAllText($descriptor)
$stagingLeaf = Split-Path $staging -Leaf
if (-not $descriptorText.Contains($stagingLeaf)) {
    throw 'E8 descriptor does not reference the audited staging tree'
}

Write-Output (
    'E8_IMAGE_SUBSAMPLING_R3_BAR_AUDIT_OK ' +
    "flavor=$ExpectedFlavor build_id=$ExpectedBuildId " +
    "tool_commit=$ExpectedToolCommit " +
    "engine_sha256=$expectedE8StagedEngineSha256")
