param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor,
    [ValidateRange(1, 65535)]
    [int]$BuildId = 201,
    [string]$BaseBarRel = '',
    [string]$BaseProvenanceRel = '',
    [string]$OutputBar = '',
    [string]$ContainerName = '',
    [string]$E9ArtifactVolume =
        'bb10browser-2444-artifacts-e9-qnx-native-media-log2-r1'
)

# B200-B202 E9 is an engine-only overlay over an audited E3 app BAR. It keeps
# the selected app executable and performance settings byte-identical, replaces
# only libWPEWebKit, and adds the completed E9 build evidence. B201 lets
# WebCore native media own preload/playback; B202 keeps YouTube's real video
# element inside the visible player slot without restoring the JavaScript
# playback bridge. B202 R6 keeps WebCore's measured player geometry and
# initial-square deferral, places the QNX native video plane below the RGBA
# site surface, and uses Screen source-color key 0 for WebCore's transparent
# video hole so the original DOM controls stay visible and interactive.

$ErrorActionPreference = 'Stop'
$expectedImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$expectedBaseAppCommit = switch ($BuildId) {
    202 { 'e7c3be9245e9340c3c452ff99e5ec40ae3657781' }
    201 { 'fe7268a4abf0b839ea99e0db9a507bcf3db3d388' }
    default { 'fc9758e07bb19b00367cebd6e8425c4baa6ad60a' }
}
$expectedBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedE9SourceEngineSha256 =
    '00cf2b13b27fb823c3fa07832f3743580b53dab64a4b643938e32f2ae393398a'
$expectedE9StagedEngineSha256 =
    '6a2402389b4f78aa7fef16e44d48e5844a32ae3a0217cfd060ac5948b80d9c84'
$expectedE9BuildManifestSha256 =
    '9d29dd664396ff53ea991d7e4af1237872084c275a1b9271a4d4991f415d66f6'
$expectedE9CompleteSha256 =
    'a6368d54c646dc3a92decebe9abe4d74239053447abf9c9a14ffc8dec6909d4f'
$expectedSettingsSha256 =
    'a6dff5df31a76889922c864c242b72cdebd95436581d80dda636d16e61dd3914'
$expectedEntrySha256 = if ($BuildId -ge 202 -and
        $BuildFlavor -eq 'Debug') {
    '51932d7549bb15d36eb59bb931f34d8afc7c39e410b70745cedf6cd04cc28889'
} elseif ($BuildId -ge 202) {
    '5518593300e4dc44ed97be0d8a0579753aae0253f8659fd2b21ec27ede222162'
} elseif ($BuildId -ge 201 -and
        $BuildFlavor -eq 'Debug') {
    'd3471a87755bdbbd018020507daaf9764377ffda25e6d804ab78421fe4d3acb3'
} elseif ($BuildId -ge 201) {
    '81ab7b65e8bac0913df3d0e3df70be0a465ec4f785bc3e1968e92763a102a4b0'
} elseif ($BuildFlavor -eq 'Debug') {
    'b25c9521bfa00b90de95af57db1e09d025a810bdf62423508fa731b456caa315'
} else {
    '7c462fc914fe84c4d9b5889c5d9b9470d5922a85243c5c7fa215231a6e9f27f0'
}
$expectedE9ArtifactVolume =
    'bb10browser-2444-artifacts-e9-qnx-native-media-log2-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$evidenceNames = @(
    'E9_QNX_NATIVE_MEDIA_BUILD_MANIFEST.txt',
    'E9_QNX_NATIVE_MEDIA_COMPLETE.sha256'
)
$candidatePackageProfile = "b$BuildId-e9-qnx-native-media-log2"

if ($BuildId -notin @(200, 201, 202)) {
    throw 'The E9 QNX native-media overlay supports only BuildId 200, 201, or 202.'
}
if ($E9ArtifactVolume -cne $expectedE9ArtifactVolume) {
    throw "Unexpected E9 artifact volume: $E9ArtifactVolume"
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ([string]::IsNullOrWhiteSpace($BaseBarRel)) {
    $baseRevision = if ($BuildId -ge 202) {
        'R6'
    } elseif ($BuildId -ge 201) {
        'R1'
    } else {
        'R2'
    }
    $BaseBarRel =
        "BB10Browser44-WPE2444-B$BuildId-E9AppBase$baseRevision-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($BaseProvenanceRel)) {
    $BaseProvenanceRel = "$BaseBarRel.provenance.json"
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $outputRevision = if ($BuildId -ge 202) {
        'R6'
    } elseif ($BuildId -ge 201) {
        'R1'
    } else {
        ''
    }
    $OutputBar =
        "BB10Browser44-WPE2444-B$BuildId-E9QnxNativeMedia$outputRevision-$BuildFlavor-Rooted.bar"
}
$safeOutput = (
    [IO.Path]::GetFileNameWithoutExtension($OutputBar) -replace
        '[^A-Za-z0-9_.-]', '_'
)
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$stagingLeaf = ".staging-$safeOutput-$stamp"
$staging = Join-Path $root $stagingLeaf
$barPath = Join-Path $root $OutputBar
$baseBar = Join-Path $root $BaseBarRel
$baseProvenancePath = Join-Path $root $BaseProvenanceRel
$descriptorName = ".descriptor-$safeOutput-$stamp.xml"
$descriptorPath = Join-Path $root $descriptorName
$descriptorEntry = "native/$descriptorName"
if ([string]::IsNullOrWhiteSpace($ContainerName)) {
    $ContainerName =
        "bb10browser44-e9-b$BuildId-$($BuildFlavor.ToLowerInvariant())-$stamp"
}
if ($ContainerName -cnotmatch '^[a-z0-9][a-z0-9_.-]{0,62}$') {
    throw "Unsafe E9 overlay container name: $ContainerName"
}

foreach ($requiredPath in @($baseBar, $baseProvenancePath, $docker)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Required E9 overlay input is missing: $requiredPath"
    }
}
foreach ($newPath in @(
    $barPath,
    "$barPath.provenance.json",
    $staging,
    $descriptorPath
)) {
    if (Test-Path -LiteralPath $newPath) {
        throw "E9 overlay output already exists: $newPath"
    }
}

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
    return $hash.ToLowerInvariant()
}

function Get-RequiredProperty {
    param(
        [Parameter(Mandatory = $true)][object]$Object,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property -or
            [string]::IsNullOrWhiteSpace("$($property.Value)")) {
        throw "Base provenance field is missing: $Name"
    }
    return $property.Value
}

function Set-ExactPackageRow {
    param(
        [Parameter(Mandatory = $true)]
        [Collections.Generic.List[string]]$Lines,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Value
    )
    $indexes = @()
    for ($index = 0; $index -lt $Lines.Count; $index++) {
        if ($Lines[$index].StartsWith(
                "$Key=", [StringComparison]::Ordinal)) {
            $indexes += $index
        }
    }
    if ($indexes.Count -ne 1) {
        throw "Base PACKAGE_INPUTS key is missing or duplicated: $Key"
    }
    $Lines[$indexes[0]] = "$Key=$Value"
}

function Add-UniquePackageRow {
    param(
        [Parameter(Mandatory = $true)]
        [Collections.Generic.List[string]]$Lines,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Value
    )
    foreach ($line in $Lines) {
        if ($line.StartsWith("$Key=", [StringComparison]::Ordinal)) {
            throw "E9 PACKAGE_INPUTS key already exists: $Key"
        }
    }
    $Lines.Add("$Key=$Value")
}

$trackedChanges = @(git -C $root status --porcelain --untracked-files=no)
if ($LASTEXITCODE -ne 0 -or $trackedChanges.Count -gt 0) {
    throw 'E9 overlay packaging requires a clean tracked app worktree'
}
$toolCommit = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $toolCommit -cnotmatch '^[0-9a-f]{40}$') {
    throw 'Could not pin the E9 overlay tool commit'
}

$baseProvenance =
    Get-Content -Raw -LiteralPath $baseProvenancePath | ConvertFrom-Json
$baseAppCommit =
    "$(Get-RequiredProperty $baseProvenance 'app_commit')".ToLowerInvariant()
$baseBarSha256 =
    "$(Get-RequiredProperty $baseProvenance 'bar_sha256')".ToLowerInvariant()
$baseEngineSha256 =
    "$(Get-RequiredProperty $baseProvenance 'engine_sha256')".ToLowerInvariant()
$baseSettingsSha256 =
    "$(Get-RequiredProperty $baseProvenance 'settings_sha256')".ToLowerInvariant()
$baseEntrySha256 =
    "$(Get-RequiredProperty $baseProvenance 'entry_sha256')".ToLowerInvariant()
$baseStaging = [IO.Path]::GetFullPath(
    "$(Get-RequiredProperty $baseProvenance 'staging_dir')")
$baseDescriptorName =
    "$(Get-RequiredProperty $baseProvenance 'package_descriptor_name')"
$baseDescriptorEntry =
    "$(Get-RequiredProperty $baseProvenance 'package_descriptor_entry')"
$baseArtifactVolume =
    "$(Get-RequiredProperty $baseProvenance 'artifact_volume')"
$baseDepsVolume =
    "$(Get-RequiredProperty $baseProvenance 'deps_volume')"
$basePackageProfile =
    "$(Get-RequiredProperty $baseProvenance 'package_profile')"
$basePgoStage = "$(Get-RequiredProperty $baseProvenance 'pgo_stage')"
$baseRequiresE3 = [Convert]::ToBoolean(
    (Get-RequiredProperty $baseProvenance 'require_e3_pgo_use'))
if (-not $baseStaging.StartsWith(
        "$root\", [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $baseStaging -PathType Container)) {
    throw "Base B$BuildId/E3 staging is missing or escapes the app root"
}
if ($baseAppCommit -cne $expectedBaseAppCommit -or
        $baseBarSha256 -cne (Get-LowerSha256 $baseBar) -or
        $baseEngineSha256 -cne $expectedBaseEngineSha256 -or
        $baseSettingsSha256 -cne $expectedSettingsSha256 -or
        $baseEntrySha256 -cne $expectedEntrySha256 -or
        [int](Get-RequiredProperty $baseProvenance 'build_id') -ne $BuildId -or
        "$(Get-RequiredProperty $baseProvenance 'build_flavor')" -cne
            $BuildFlavor -or
        $basePackageProfile -cne "b$BuildId-e3-pgo-use-r4" -or
        $basePgoStage -cne 'e3-use' -or
        -not $baseRequiresE3 -or
        $baseArtifactVolume -cne
            'bb10browser-2444-artifacts-e3-pgo-use-r4' -or
        $baseDepsVolume -cne
            'bb10browser-2444-deps-e1-integrated-r3' -or
        "$(Get-RequiredProperty $baseProvenance 'container_image_id')" -cne
            $expectedImageId -or
        $baseDescriptorEntry -cne "native/$baseDescriptorName") {
    throw "Base B$BuildId/E3 provenance does not match the pinned contract"
}
foreach ($baseFile in @(
    [pscustomobject]@{
        path = Join-Path $baseStaging 'lib\libWPEWebKit-2.0.so.1'
        sha256 = $expectedBaseEngineSha256
    },
    [pscustomobject]@{
        path = Join-Path $baseStaging 'data\settings.conf'
        sha256 = $expectedSettingsSha256
    },
    [pscustomobject]@{
        path = Join-Path $baseStaging 'BB10Browser44'
        sha256 = $expectedEntrySha256
    }
)) {
    if (-not (Test-Path -LiteralPath $baseFile.path -PathType Leaf) -or
            (Get-LowerSha256 $baseFile.path) -cne $baseFile.sha256) {
        throw "Base B$BuildId/E3 staging hash mismatch: $($baseFile.path)"
    }
}

$volumeNames = @(& $docker volume ls --format '{{.Name}}')
foreach ($requiredVolume in @($toolchainVolume, $E9ArtifactVolume)) {
    if ($requiredVolume -notin $volumeNames) {
        throw "Required E9 volume is missing: $requiredVolume"
    }
}
$volumeInspection = @(& $docker volume inspect $E9ArtifactVolume |
    ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $volumeInspection.Count -ne 1) {
    throw 'Could not inspect the E9 artifact volume'
}
$labels = $volumeInspection[0].Labels
foreach ($labelContract in @(
    [pscustomobject]@{ key = 'bb10browser.scope'; value = 'wpe2444-e9-qnx-native-media-log2' },
    [pscustomobject]@{ key = 'bb10browser.run'; value = 'e9-qnx-native-media-log2-r1' },
    [pscustomobject]@{ key = 'bb10browser.role'; value = 'artifacts' },
    [pscustomobject]@{ key = 'bb10browser.parent'; value = 'bb10browser-2444-artifacts-e8-image-subsampling-r3-static-safe' },
    [pscustomobject]@{ key = 'bb10browser.stage'; value = 'e9-qnx-native-media-log2' },
    [pscustomobject]@{ key = 'bb10browser.clone-mode'; value = 'fresh-empty' },
    [pscustomobject]@{ key = 'bb10browser.image-id'; value = $expectedImageId }
)) {
    $property = $labels.PSObject.Properties[$labelContract.key]
    if ($null -eq $property -or
            "$($property.Value)" -cne $labelContract.value) {
        throw "E9 artifact volume label mismatch: $($labelContract.key)"
    }
}

$containerId = ''
$packaged = $false
try {
    Copy-Item -LiteralPath $baseStaging -Destination $staging -Recurse

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $baseArchive = [IO.Compression.ZipFile]::OpenRead($baseBar)
    try {
        $descriptorEntries = @($baseArchive.Entries | Where-Object {
            $_.FullName -ceq $baseDescriptorEntry
        })
        if ($descriptorEntries.Count -ne 1) {
            throw "Base B$BuildId/E3 BAR does not contain its exact descriptor"
        }
        $stream = $descriptorEntries[0].Open()
        $reader = [IO.StreamReader]::new(
            $stream, [Text.Encoding]::UTF8, $true)
        try { $descriptorText = $reader.ReadToEnd() }
        finally { $reader.Dispose(); $stream.Dispose() }
    }
    finally { $baseArchive.Dispose() }
    $baseStagingLeaf = Split-Path $baseStaging -Leaf
    if (-not $descriptorText.Contains($baseStagingLeaf)) {
        throw "Base B$BuildId/E3 descriptor does not reference its staging tree"
    }
    $descriptorText = $descriptorText.Replace($baseStagingLeaf, $stagingLeaf)
    [IO.File]::WriteAllText(
        $descriptorPath, $descriptorText, [Text.UTF8Encoding]::new($false))

    $overlayProgram = @'
set -euo pipefail
export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64
source=/artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5
candidate=/tmp/libWPEWebKit-2.0.so.1
test -s "$source"
grep -Fxq status=pass /artifacts/bootstrap/E9_QNX_NATIVE_MEDIA_BUILD_MANIFEST.txt
(cd /artifacts/bootstrap && sha256sum -c E9_QNX_NATIVE_MEDIA_COMPLETE.sha256)
source_sha=$(sha256sum "$source" | awk '{print $1}')
test "$source_sha" = 00cf2b13b27fb823c3fa07832f3743580b53dab64a4b643938e32f2ae393398a
cp "$source" "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-strip --strip-unneeded "$candidate"
candidate_sha=$(sha256sum "$candidate" | awk '{print $1}')
test "$candidate_sha" = 6a2402389b4f78aa7fef16e44d48e5844a32ae3a0217cfd060ac5948b80d9c84
grep -aFq 'BB10_WPE2444_QNX_NATIVE_MEDIA_E9|contract=v1' "$candidate"
grep -aFq 'BB10_WPE2444_QNX_NATIVE_MEDIA_DOWNLOAD_E9|contract=v1' "$candidate"
grep -aFq 'BB10_WPE2444_QNX_IMAGE_SUBSAMPLING_E8_R3|contract=v3' "$candidate"
grep -aFq 'BB10_WPE2444_QNX_WEBAUDIO_V1' "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf -d "$candidate" | grep -F 'libmmrndclient.so.1' >/dev/null
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf -d "$candidate" | grep -F 'libstrm.so.1' >/dev/null
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf -d "$candidate" | grep -F 'libasound.so.2' >/dev/null
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf -d "$candidate" | grep -F 'libsoup-3.0.so.0' >/dev/null
echo "E9_OVERLAY_ENGINE_OK source_sha256=$source_sha staged_sha256=$candidate_sha"
'@
    $encodedProgram = [Convert]::ToBase64String(
        [Text.Encoding]::UTF8.GetBytes(
            $overlayProgram.Replace("`r`n", "`n").Replace("`r", "`n")))
    $containerProgram = "echo $encodedProgram|base64 -d|bash"
    $containerId = (& $docker create --name $ContainerName --network none `
        --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
        --mount "type=volume,src=$E9ArtifactVolume,dst=/artifacts,readonly" `
        $expectedImageId bash -lc $containerProgram).Trim()
    if ($LASTEXITCODE -ne 0 -or $containerId -cnotmatch '^[0-9a-f]{64}$') {
        throw 'Could not create the isolated E9 overlay container'
    }
    $mountTypes = @(& $docker inspect --format `
        '{{range .Mounts}}{{println .Type}}{{end}}' $containerId)
    if ($LASTEXITCODE -ne 0 -or $mountTypes -contains 'bind') {
        throw 'E9 overlay container unexpectedly has a bind mount'
    }
    & $docker start --attach $containerId
    if ($LASTEXITCODE -ne 0) { throw 'E9 engine preparation failed' }

    $stagedEngine = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
    & $docker cp "${containerId}:/tmp/libWPEWebKit-2.0.so.1" $stagedEngine
    if ($LASTEXITCODE -ne 0 -or
            (Get-LowerSha256 $stagedEngine) -cne
                $expectedE9StagedEngineSha256) {
        throw 'Could not stage the exact stripped E9 engine'
    }

    $evidenceRoot = Join-Path $staging `
        'lib\build-provenance\e9-qnx-native-media-log2'
    New-Item -ItemType Directory -Path $evidenceRoot | Out-Null
    foreach ($evidenceName in $evidenceNames) {
        & $docker cp "${containerId}:/artifacts/bootstrap/$evidenceName" `
            (Join-Path $evidenceRoot $evidenceName)
        if ($LASTEXITCODE -ne 0) {
            throw "Could not stage E9 evidence: $evidenceName"
        }
    }
    if ((Get-LowerSha256 (Join-Path $evidenceRoot $evidenceNames[0])) -cne
            $expectedE9BuildManifestSha256 -or
        (Get-LowerSha256 (Join-Path $evidenceRoot $evidenceNames[1])) -cne
            $expectedE9CompleteSha256) {
        throw 'Staged E9 evidence hashes do not match the completed build'
    }

    $packageInputsPath = Join-Path $staging `
        'lib\build-provenance\PACKAGE_INPUTS.txt'
    $packageLines = [Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $packageInputsPath) {
        $packageLines.Add("$line")
    }
    Set-ExactPackageRow $packageLines 'package_profile' `
        $candidatePackageProfile
    Set-ExactPackageRow $packageLines 'package_descriptor_name' $descriptorName
    Set-ExactPackageRow $packageLines 'package_descriptor_entry' $descriptorEntry
    foreach ($row in @(
        [pscustomobject]@{ key = 'base_e3_app_bar_sha256'; value = $baseBarSha256 },
        [pscustomobject]@{ key = 'base_e3_engine_sha256'; value = $expectedBaseEngineSha256 },
        [pscustomobject]@{ key = 'e9_qnx_native_media_overlay'; value = 'on' },
        [pscustomobject]@{ key = 'e9_enable_video'; value = 'ON' },
        [pscustomobject]@{ key = 'e9_enable_web_audio'; value = 'ON' },
        [pscustomobject]@{ key = 'e9_enable_media_source'; value = 'ON' },
        [pscustomobject]@{ key = 'e9_use_qnx_media'; value = 'ON' },
        [pscustomobject]@{ key = 'e9_use_external_holepunch'; value = 'ON' },
        [pscustomobject]@{ key = 'e9_use_gstreamer'; value = 'OFF' },
        [pscustomobject]@{ key = 'e9_html_media_element'; value = 'webcore-native' },
        [pscustomobject]@{ key = 'e9_decoder'; value = 'mm-renderer-hardware' },
        [pscustomobject]@{ key = 'e9_geometry'; value = 'texturemapper-shmem-screen' },
        [pscustomobject]@{ key = 'e9_javascript_playback_bridge'; value = 'off' },
        [pscustomobject]@{ key = 'e9_youtube_fallback'; value = 'libsoup3-shmem-mmrenderer' },
        [pscustomobject]@{ key = 'e9_qnx_recursive_log2'; value = 'eliminated-active-paths' },
        [pscustomobject]@{ key = 'e9_artifact_volume'; value = $E9ArtifactVolume },
        [pscustomobject]@{ key = 'e9_source_engine_sha256'; value = $expectedE9SourceEngineSha256 },
        [pscustomobject]@{ key = 'e9_staged_engine_sha256'; value = $expectedE9StagedEngineSha256 },
        [pscustomobject]@{ key = 'e9_build_manifest_sha256'; value = $expectedE9BuildManifestSha256 },
        [pscustomobject]@{ key = 'e9_complete_sha256'; value = $expectedE9CompleteSha256 }
    )) {
        Add-UniquePackageRow $packageLines $row.key $row.value
    }
    [IO.File]::WriteAllLines(
        $packageInputsPath, $packageLines, [Text.Encoding]::ASCII)

    $runtimeManifest = Join-Path $staging `
        'lib\build-provenance\runtime-windows-sha256.txt'
    $runtimeRows = @(
        Get-ChildItem -LiteralPath $staging -Recurse -File |
        Where-Object { $_.FullName -cne $runtimeManifest } |
        Sort-Object FullName |
        ForEach-Object {
            $hash = Get-LowerSha256 $_.FullName
            $relative = $_.FullName.Substring(
                $staging.Length + 1).Replace('\', '/')
            "$hash  $relative"
        }
    )
    [IO.File]::WriteAllLines(
        $runtimeManifest, $runtimeRows, [Text.Encoding]::ASCII)

    . C:\bb10dev\_scripts\bb10-env.ps1
    Push-Location $root
    try {
        & blackberry-nativepackager -package $barPath $descriptorName
        if ($LASTEXITCODE -ne 0) { throw 'E9 BAR packaging failed' }
    }
    finally { Pop-Location }

    & (Join-Path $PSScriptRoot 'Audit-WPE2444E9QnxNativeMediaBar.ps1') `
        -BarRel $OutputBar -StagingDir $staging `
        -BaseStagingDir $baseStaging -DescriptorPath $descriptorPath `
        -ExpectedBuildId $BuildId -ExpectedFlavor $BuildFlavor `
        -ExpectedEntrySha256 $baseEntrySha256 `
        -ExpectedToolCommit $toolCommit
    if ($LASTEXITCODE -ne 0) { throw 'E9 BAR audit failed' }

    $barSha256 = Get-LowerSha256 $barPath
    $provenance = [pscustomobject][ordered]@{
        schema = 'wpe2444-e9-qnx-native-media-bar-v1'
        status = 'pass'
        app_commit = $expectedBaseAppCommit
        overlay_tool_commit = $toolCommit
        build_id = $BuildId
        build_flavor = $BuildFlavor
        diagnostic_profile = if ($BuildFlavor -eq 'Debug') {
            'debug-opt-in'
        } else { 'release-off' }
        package_profile = $candidatePackageProfile
        bar_sha256 = $barSha256
        entry_sha256 = $baseEntrySha256
        settings_sha256 = $expectedSettingsSha256
        engine_sha256 = $expectedE9StagedEngineSha256
        e9_source_engine_sha256 = $expectedE9SourceEngineSha256
        e9_artifact_volume = $E9ArtifactVolume
        e9_build_manifest_sha256 = $expectedE9BuildManifestSha256
        e9_complete_sha256 = $expectedE9CompleteSha256
        enable_video = 'ON'
        enable_web_audio = 'ON'
        enable_media_source = 'ON'
        use_qnx_media = 'ON'
        use_external_holepunch = 'ON'
        use_gstreamer = 'OFF'
        html_media_element = 'webcore-native'
        decoder = 'mm-renderer-hardware'
        geometry = 'texturemapper-shmem-screen'
        youtube_geometry_fallback = if ($BuildId -ge 202) {
            'app-screen-slot-hidden-compositor-only'
        } else {
            'none'
        }
        javascript_playback_bridge = 'off'
        youtube_fallback = 'libsoup3-shmem-mmrenderer'
        qnx_recursive_log2 = 'eliminated-active-paths'
        base_bar = $BaseBarRel
        base_bar_sha256 = $baseBarSha256
        base_staging_dir = $baseStaging
        base_engine_sha256 = $expectedBaseEngineSha256
        staging_dir = $staging
        package_descriptor_name = $descriptorName
        package_descriptor_entry = $descriptorEntry
        container_image_id = $expectedImageId
    }
    $provenance | ConvertTo-Json -Depth 5 |
        Set-Content -Encoding UTF8 -LiteralPath "$barPath.provenance.json"
    $packaged = $true
    Write-Output (
        'E9_QNX_NATIVE_MEDIA_BAR_BUILD_OK ' +
        "flavor=$BuildFlavor build_id=$BuildId bar_sha256=$barSha256 " +
        "engine_sha256=$expectedE9StagedEngineSha256")
    Write-Output "BAR=$barPath"
    Write-Output "PROVENANCE=$barPath.provenance.json"
    Write-Output "STAGING=$staging"
}
finally {
    if ($containerId) { & $docker rm -f $containerId | Out-Null }
    if (Test-Path -LiteralPath $descriptorPath -PathType Leaf) {
        Remove-Item -Force -LiteralPath $descriptorPath
    }
    if (-not $packaged) {
        Write-Warning "E9 overlay failed; retained staging: $staging"
    }
}
