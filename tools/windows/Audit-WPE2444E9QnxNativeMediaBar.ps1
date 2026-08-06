param(
    [Parameter(Mandatory = $true)][string]$BarRel,
    [Parameter(Mandatory = $true)][string]$StagingDir,
    [Parameter(Mandatory = $true)][string]$BaseStagingDir,
    [Parameter(Mandatory = $true)][string]$DescriptorPath,
    [ValidateRange(1, 65535)][int]$ExpectedBuildId = 201,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')][string]$ExpectedFlavor,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')][string]$ExpectedEntrySha256,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{40}$')][string]$ExpectedToolCommit
)

# Delta audit for the B200-B202 E9 engine overlay. The audited E3 app BAR is
# immutable except for the WebKit engine, package manifests, and the two E9
# build-evidence files. This keeps Debug and Release behavior identical while
# proving that page JavaScript no longer owns media playback.

$ErrorActionPreference = 'Stop'
$expectedBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedE9SourceEngineSha256 =
    '00cf2b13b27fb823c3fa07832f3743580b53dab64a4b643938e32f2ae393398a'
$expectedE9StagedEngineSha256 =
    '6a2402389b4f78aa7fef16e44d48e5844a32ae3a0217cfd060ac5948b80d9c84'
$expectedBuildManifestSha256 =
    '9d29dd664396ff53ea991d7e4af1237872084c275a1b9271a4d4991f415d66f6'
$expectedCompleteSha256 =
    'a6368d54c646dc3a92decebe9abe4d74239053447abf9c9a14ffc8dec6909d4f'
$expectedSettingsSha256 =
    'a6dff5df31a76889922c864c242b72cdebd95436581d80dda636d16e61dd3914'
$candidatePackageProfile =
    "b$ExpectedBuildId-e9-qnx-native-media-log2"
$evidenceRelativeRoot = 'lib/build-provenance/e9-qnx-native-media-log2'
$evidenceNames = @(
    'E9_QNX_NATIVE_MEDIA_BUILD_MANIFEST.txt',
    'E9_QNX_NATIVE_MEDIA_COMPLETE.sha256'
)
$mutableBaseFiles = @(
    'lib/libWPEWebKit-2.0.so.1',
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)
$exactE9Marker =
    'BB10_WPE2444_QNX_NATIVE_MEDIA_E9|contract=v1' +
    '|html-media-element=webcore|decoder=mm-renderer' +
    '|geometry=texturemapper-holepunch|transport=/dev/shmem' +
    '|javascript-playback-bridge=off' +
    '|youtube-fallback=libsoup3-shmem|video=on|web-audio=on'
$exactDownloadMarker =
    'BB10_WPE2444_QNX_NATIVE_MEDIA_DOWNLOAD_E9|contract=v1' +
    '|scope=googlevideo-progressive-mp4|transport=libsoup3' +
    '|storage=/dev/shmem|limit-mb=192|decoder=mm-renderer'

if ($ExpectedBuildId -notin @(200, 201, 202)) {
    throw 'The E9 QNX native-media audit supports only BuildId 200, 201, or 202.'
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$bar = Join-Path $root $BarRel
$staging = (Resolve-Path -LiteralPath $StagingDir).Path
$baseStaging = (Resolve-Path -LiteralPath $BaseStagingDir).Path
$descriptor = (Resolve-Path -LiteralPath $DescriptorPath).Path
foreach ($scopedPath in @($bar, $staging, $baseStaging, $descriptor)) {
    $fullPath = [IO.Path]::GetFullPath($scopedPath)
    if (-not $fullPath.StartsWith(
            "$root\", [StringComparison]::OrdinalIgnoreCase)) {
        throw "E9 audit path escapes the app root: $fullPath"
    }
}
foreach ($requiredPath in @($bar, $descriptor)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "E9 audit input is missing: $requiredPath"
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
            throw 'E9 audit pattern must not be empty'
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
                        throw "E9 engine contains a forbidden marker: $pattern"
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
        throw "E9 engine marker is missing: $(@($pending) -join ', ')"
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
        throw "E9 staging dropped a base file: $relative"
    }
    if ($relative -in $mutableBaseFiles) { continue }
    if ($candidateFiles[$relative].sha256 -cne $baseFiles[$relative].sha256) {
        throw "E9 staging changed a forbidden base file: $relative"
    }
}
foreach ($relative in $candidateFiles.Keys) {
    if ($baseFiles.ContainsKey($relative)) { continue }
    if (-not $allowedEvidence.Contains($relative)) {
        throw "E9 staging added an unapproved file: $relative"
    }
}
if ($candidateFiles.Count -ne $baseFiles.Count + $allowedEvidence.Count) {
    throw 'E9 staging file-count delta is not exact'
}

$engineRelative = 'lib/libWPEWebKit-2.0.so.1'
$backendRelative = 'lib/libWPEBackend-bb10.so'
$settingsRelative = 'data/settings.conf'
$entryRelative = 'BB10Browser44'
foreach ($relative in @(
    $engineRelative,
    $backendRelative,
    $settingsRelative,
    $entryRelative,
    'lib/build-provenance/PACKAGE_INPUTS.txt',
    'lib/build-provenance/runtime-windows-sha256.txt'
)) {
    if (-not $candidateFiles.ContainsKey($relative)) {
        throw "E9 staging lacks required file: $relative"
    }
}
if ($baseFiles[$engineRelative].sha256 -cne $expectedBaseEngineSha256 -or
        $candidateFiles[$engineRelative].sha256 -cne
            $expectedE9StagedEngineSha256 -or
        $candidateFiles[$settingsRelative].sha256 -cne
            $expectedSettingsSha256 -or
        $candidateFiles[$entryRelative].sha256 -cne $ExpectedEntrySha256) {
    throw 'E9 engine/app/settings hash contract failed'
}

$enginePath = $candidateFiles[$engineRelative].path
Assert-FileContainsAsciiPatternsLowMemory $enginePath @(
    $exactE9Marker,
    $exactDownloadMarker,
    'BB10_WPE2444_QNX_IMAGE_SUBSAMPLING_E8_R3|contract=v3',
    'BB10_WPE2444_QNX_IMAGE_ASYNC_E7|contract=v1',
    'BB10_WPE2444_QNX_WEBAUDIO_V1',
    'BB10_WPE2444_QNX_AUDIO_READER_V1',
    'video/mp4',
    'audio/mp4',
    'libmmrndclient.so.1',
    'libstrm.so.1',
    'libasound.so.2',
    'libsoup-3.0.so.0'
)
Assert-FileContainsAsciiPatternsLowMemory $enginePath @(
    '__llvm_prf_data',
    '__llvm_prf_cnts',
    '__llvm_prf_names',
    'BB10_WPE_MIMALLOC_COLLECT'
) -MustBeAbsent
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $candidateFiles[$entryRelative].path `
    -Patterns @(
        $(if ($BarRel -match 'B202-E9QnxNativeMediaR6-') {
            'BB10_WEBCORE_NATIVE_MEDIA_HOST_V4|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|composition=below-rgba-source-color-key0|youtube-hidden-geometry-fallback=off|initial-square=defer-1s|javascript-playback-bridge=off'
        } elseif ($BarRel -match 'B202-E9QnxNativeMediaR5-') {
            'BB10_WEBCORE_NATIVE_MEDIA_HOST_V3|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|composition=above-rgbx-native-plane|youtube-hidden-geometry-fallback=off|initial-square=defer-1s|javascript-playback-bridge=off'
        } elseif ($BarRel -match 'B202-E9QnxNativeMediaR4-') {
            'BB10_WEBCORE_NATIVE_MEDIA_HOST_V2|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|composition=below-rgba-holepunch|youtube-hidden-geometry-fallback=off|initial-square=defer-1s|javascript-playback-bridge=off'
        } elseif ($BarRel -match 'B202-E9QnxNativeMediaR3-') {
            'BB10_WEBCORE_NATIVE_MEDIA_HOST_V1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|youtube-hidden-geometry-fallback=app-slot|youtube-chrome-sync=on|javascript-playback-bridge=off'
        } elseif ($BarRel -match 'B202-E9QnxNativeMediaR2-') {
            'BB10_WEBCORE_NATIVE_MEDIA_HOST_V1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|youtube-hidden-geometry-fallback=app-slot|javascript-playback-bridge=off'
        } else {
            'BB10_WEBCORE_NATIVE_MEDIA_HOST_V1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|javascript-playback-bridge=off'
        }),
        'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off formats=h264-aac-mp4-hls'
    )
if ($BarRel -match 'B202-E9QnxNativeMediaR[23]-') {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$entryRelative].path `
        -Patterns @(
            'GATE10_YOUTUBE_GEOMETRY_FALLBACK id=%s slot=%d,%d/%dx%d reason=%s playback_owner=webcore',
            'webcore-youtube-hidden-fallback'
        )
}
if ($BarRel -match 'B202-E9QnxNativeMediaR3-') {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$entryRelative].path `
        -Patterns @(
            'GATE10_YOUTUBE_GEOMETRY_SYNC slot=%d,%d/%dx%d reason=%s',
            'webcore-youtube-chrome-sync'
        )
}
if ($BarRel -match 'B202-E9QnxNativeMediaR4-') {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$entryRelative].path `
        -Patterns @(
            'GATE10_YOUTUBE_GEOMETRY_FALLBACK',
            'GATE10_YOUTUBE_GEOMETRY_SYNC'
        ) -MustBeAbsent
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$backendRelative].path `
        -Patterns @('BB10_WPE_HOLEPUNCH_SITE_ALPHA_V1')
}
if ($BarRel -match 'B202-E9QnxNativeMediaR5-') {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$entryRelative].path `
        -Patterns @(
            'GATE10_YOUTUBE_GEOMETRY_FALLBACK',
            'GATE10_YOUTUBE_GEOMETRY_SYNC'
        ) -MustBeAbsent
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$backendRelative].path `
        -Patterns @('BB10_WPE_NATIVE_MEDIA_ABOVE_SITE_V1')
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$backendRelative].path `
        -Patterns @('BB10_WPE_HOLEPUNCH_SITE_ALPHA_V1') -MustBeAbsent
}
if ($BarRel -match 'B202-E9QnxNativeMediaR6-') {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$entryRelative].path `
        -Patterns @(
            'GATE10_YOUTUBE_GEOMETRY_FALLBACK',
            'GATE10_YOUTUBE_GEOMETRY_SYNC'
        ) -MustBeAbsent
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$backendRelative].path `
        -Patterns @(
            'BB10_WPE_NATIVE_MEDIA_SOURCE_COLOR_HOLE_V1',
            'SCREEN_PROPERTY_REFERENCE_COLOR failed errno=%d %s'
        )
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path $candidateFiles[$backendRelative].path `
        -Patterns @(
            'BB10_WPE_HOLEPUNCH_SITE_ALPHA_V1',
            'BB10_WPE_NATIVE_MEDIA_ABOVE_SITE_V1'
        ) -MustBeAbsent
}

$settingsText = [IO.File]::ReadAllText(
    $candidateFiles[$settingsRelative].path)
foreach ($requiredSetting in @(
    'media-playback=on',
    'fcp-image-admission=off',
    'image-async-decode-threshold-kb=256',
    'image-decode-telemetry=off',
    'jpeg-subsampling-max-level=1',
    'webp-subsampling-max-level=0',
    'naver-telemetry-filter=on'
)) {
    if ([regex]::Matches($settingsText,
            "(?m)^$([regex]::Escape($requiredSetting))\r?$").Count -ne 1) {
        throw "E9 selected product setting is missing or duplicated: $requiredSetting"
    }
}

$evidenceRoot = Join-Path $staging $evidenceRelativeRoot.Replace('/', '\')
$buildManifest = Join-Path $evidenceRoot $evidenceNames[0]
$complete = Join-Path $evidenceRoot $evidenceNames[1]
if ((Get-LowerSha256 $buildManifest) -cne $expectedBuildManifestSha256 -or
        (Get-LowerSha256 $complete) -cne $expectedCompleteSha256) {
    throw 'E9 evidence hashes do not match the pinned completed build'
}
$buildText = [IO.File]::ReadAllText($buildManifest)
foreach ($requiredRow in @(
    'schema=wpe2444-e9-qnx-native-media-build-v1',
    'stage=e9-qnx-native-media-log2',
    'parent=bb10browser-2444-artifacts-e8-image-subsampling-r3-static-safe',
    'parent_engine_sha256=8a036625a4450e73ff79c843713dbdbaa3f23eff72ba4d6683b5b65ae3ba66ee',
    'tool_git_head=f8fccfee4533576107292171f794ba1f6e7c95ad',
    'enable_video=ON',
    'enable_web_audio=ON',
    'enable_media_source=ON',
    'use_qnx_media=ON',
    'use_external_holepunch=ON',
    'use_gstreamer=OFF',
    'decoder=mm-renderer-hardware',
    'html_media_element=webcore-native',
    'geometry=texturemapper-shmem-screen',
    'javascript_playback_bridge=OFF',
    'youtube_fallback=libsoup3-shmem-mmrenderer',
    'qnx_recursive_log2=eliminated-active-paths',
    "engine_sha256=$expectedE9SourceEngineSha256",
    'status=pass'
)) {
    if ([regex]::Matches(
            $buildText, "(?m)^$([regex]::Escape($requiredRow))\r?$").Count -ne 1) {
        throw "E9 build manifest row is missing or duplicated: $requiredRow"
    }
}
$completeLines = @(Get-Content -LiteralPath $complete)
if ($completeLines.Count -ne 2 -or
        $completeLines[0] -cne
            "$expectedBuildManifestSha256  /artifacts/bootstrap/E9_QNX_NATIVE_MEDIA_BUILD_MANIFEST.txt" -or
        $completeLines[1] -cne
            "$expectedE9SourceEngineSha256  /artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5") {
    throw 'E9 completion file does not pin the exact engine and manifest'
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
    'e9_qnx_native_media_overlay=on',
    'e9_enable_video=ON',
    'e9_enable_web_audio=ON',
    'e9_enable_media_source=ON',
    'e9_use_qnx_media=ON',
    'e9_use_external_holepunch=ON',
    'e9_use_gstreamer=OFF',
    'e9_html_media_element=webcore-native',
    'e9_decoder=mm-renderer-hardware',
    'e9_geometry=texturemapper-shmem-screen',
    'e9_javascript_playback_bridge=off',
    'e9_youtube_fallback=libsoup3-shmem-mmrenderer',
    'e9_qnx_recursive_log2=eliminated-active-paths',
    'e9_artifact_volume=bb10browser-2444-artifacts-e9-qnx-native-media-log2-r1',
    "e9_source_engine_sha256=$expectedE9SourceEngineSha256",
    "e9_staged_engine_sha256=$expectedE9StagedEngineSha256",
    "e9_build_manifest_sha256=$expectedBuildManifestSha256",
    "e9_complete_sha256=$expectedCompleteSha256"
)) {
    if ([regex]::Matches(
            $packageInputs, "(?m)^$([regex]::Escape($requiredRow))\r?$").Count -ne 1) {
        throw "E9 PACKAGE_INPUTS row is missing or duplicated: $requiredRow"
    }
}
if ([regex]::Matches($packageInputs,
        '(?m)^base_e3_app_bar_sha256=[0-9a-f]{64}\r?$').Count -ne 1) {
    throw 'E9 PACKAGE_INPUTS does not pin exactly one base E3 app BAR hash'
}

$runtimeManifestPath =
    $candidateFiles['lib/build-provenance/runtime-windows-sha256.txt'].path
$manifestRows = @(Get-Content -LiteralPath $runtimeManifestPath)
$expectedRuntimeRows = @(
    Get-ChildItem -LiteralPath $staging -Recurse -File |
    Where-Object { $_.FullName -cne $runtimeManifestPath } |
    Sort-Object FullName |
    ForEach-Object {
        $hash = Get-LowerSha256 $_.FullName
        $relative = $_.FullName.Substring(
            $staging.Length + 1).Replace('\', '/')
        "$hash  $relative"
    }
)
if ($manifestRows.Count -ne $expectedRuntimeRows.Count) {
    throw 'E9 runtime manifest row count mismatch'
}
for ($index = 0; $index -lt $manifestRows.Count; $index++) {
    if ($manifestRows[$index] -cne $expectedRuntimeRows[$index]) {
        throw "E9 runtime manifest mismatch at row $index"
    }
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($bar)
try {
    $descriptorEntries = @($archive.Entries | Where-Object {
        $_.FullName -ceq $descriptorEntry
    })
    if ($descriptorEntries.Count -ne 1) {
        throw 'E9 BAR does not contain the exact package descriptor'
    }
}
finally { $archive.Dispose() }
$descriptorText = [IO.File]::ReadAllText($descriptor)
$stagingLeaf = Split-Path $staging -Leaf
if (-not $descriptorText.Contains($stagingLeaf)) {
    throw 'E9 descriptor does not reference the audited staging tree'
}

Write-Output (
    'E9_QNX_NATIVE_MEDIA_BAR_AUDIT_OK ' +
    "flavor=$ExpectedFlavor build_id=$ExpectedBuildId " +
    "tool_commit=$ExpectedToolCommit " +
    "engine_sha256=$expectedE9StagedEngineSha256")
