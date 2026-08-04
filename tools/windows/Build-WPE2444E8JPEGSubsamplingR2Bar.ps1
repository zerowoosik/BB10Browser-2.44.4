param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor,
    [ValidateRange(1, 65535)]
    [int]$BuildId = 190,
    [string]$BaseBarRel = '',
    [string]$BaseProvenanceRel = '',
    [string]$OutputBar = '',
    [string]$ContainerName = '',
    [string]$E8ArtifactVolume =
        'bb10browser-2444-artifacts-e8-jpeg-subsampling-r2'
)

# E8 r2 is a reversible engine-only overlay over an audited B190/E7 package.
# The app executable and production settings remain byte-identical. Runtime
# A/B is controlled by B190 settings routed into the WebProcess environment.
# Level 0 remains fail-closed; r2 separates the libjpeg capability ceiling
# from the old iOS five-megapixel policy and adds capped selector telemetry.

$ErrorActionPreference = 'Stop'
$expectedImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$expectedBaseAppCommit = if ($BuildId -ge 190) {
    '390d2abcee141b4f9b8808fa19e7c17fac6ba903'
} else {
    '44d15a03b6ae7351992149b0eddbe53f83b8168c'
}
$expectedBaseEngineSha256 =
    '8bea1ffd24642be52d533d930c530b8010f58f134d273da6f1b70a2392dfd5d8'
$expectedE8SourceEngineSha256 =
    '8325447b3d085081a50217d64d130c3a765eb90eb092b032b0aba577ef13e76b'
$expectedE8StagedEngineSha256 =
    'a23dadebf604b0823186f8238fb000fde867624a58b23635863bf80335d403fe'
$expectedE8BuildManifestSha256 =
    'd00c83536abb36df0f6348957b3806641019e91422cd23cb0c187c0d88d11360'
$expectedE8CompleteSha256 =
    '091caffa3bbcf7de15354a1eca5c7baa847e71ba803c50d5a5715b2f4ca36662'
$expectedSettingsSha256 =
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
$expectedE8ArtifactVolume =
    'bb10browser-2444-artifacts-e8-jpeg-subsampling-r2'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$evidenceNames = @(
    'E8_JPEG_SUBSAMPLING_R2_BUILD_MANIFEST.txt',
    'E8_JPEG_SUBSAMPLING_R2_COMPLETE.sha256'
)

if ($BuildId -ne 190) {
    throw 'The isolated E8 r2 JPEG experiment overlays BuildId 190 only.'
}
$candidatePackageProfile = "b$BuildId-e8-jpeg-subsampling-r2"
if ($E8ArtifactVolume -cne $expectedE8ArtifactVolume) {
    throw "Unexpected E8 artifact volume: $E8ArtifactVolume"
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ([string]::IsNullOrWhiteSpace($BaseBarRel)) {
    $BaseBarRel =
        "BB10Browser44-WPE2444-B$BuildId-E7ImageAsync-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($BaseProvenanceRel)) {
    $BaseProvenanceRel = "$BaseBarRel.provenance.json"
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar =
        "BB10Browser44-WPE2444-B$BuildId-E8R2JPEGSubsampling-$BuildFlavor-Rooted.bar"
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
        "bb10browser44-e8-b$BuildId-$($BuildFlavor.ToLowerInvariant())-$stamp"
}
if ($ContainerName -cnotmatch '^[a-z0-9][a-z0-9_.-]{0,62}$') {
    throw "Unsafe E8 overlay container name: $ContainerName"
}

foreach ($requiredPath in @($baseBar, $baseProvenancePath, $docker)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Required E8 overlay input is missing: $requiredPath"
    }
}
foreach ($newPath in @(
    $barPath,
    "$barPath.provenance.json",
    $staging,
    $descriptorPath
)) {
    if (Test-Path -LiteralPath $newPath) {
        throw "E8 overlay output already exists: $newPath"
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
        if ($Lines[$index].StartsWith("$Key=", [StringComparison]::Ordinal)) {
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
            throw "E8 PACKAGE_INPUTS key already exists: $Key"
        }
    }
    $Lines.Add("$Key=$Value")
}

$trackedChanges = @(git -C $root status --porcelain --untracked-files=no)
if ($LASTEXITCODE -ne 0 -or $trackedChanges.Count -gt 0) {
    throw 'E8 overlay packaging requires a clean tracked app worktree'
}
$toolCommit = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $toolCommit -cnotmatch '^[0-9a-f]{40}$') {
    throw 'Could not pin the E8 overlay tool commit'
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
$baseExpectedBarSha256 = if ($BuildId -ge 190) {
    $baseBarSha256
} elseif ($BuildFlavor -eq 'Debug') {
    'ac4330222f2c4a3a949c043d341e92926d60254e93710dfff3a462acff5811b1'
} else {
    'ab63c6774571f5eacaf0c15f34d6908f6eb1925caa6d36e2225e53c66aee9f0e'
}
$baseExpectedEntrySha256 = if ($BuildId -ge 190 -and
        $BuildFlavor -eq 'Debug') {
    '0ee3dde0c46ecba9b5ce7d39eaee2fe3846e42e4c494cf9dc04d4b9b55d6252e'
} elseif ($BuildId -ge 190) {
    '5baad69e1fa1e816fc17e6085f66f73a09ce271c1a8e34403ffb90ab391058fa'
} elseif ($BuildFlavor -eq 'Debug') {
    '0ea5989500d3abe67bcdbc3e5a3c2b1960d8ca36944225dce0d56da39795802a'
} else {
    'e97f0ef5667d4fa4b13660191a062737424e2cea298cefaf6bbb5017f3ccb0d7'
}
$expectedB190E5BarSha256 = if ($BuildFlavor -eq 'Debug') {
    '9639ecfef7c6adb5ee194a999d386763d97ba115db75b32f8266027fa6058c3c'
} else {
    '873525d60024833ede5e0670770dc563cb2b1e7f8eaf9d00a592ce1d58bffb26'
}
$baseE5BarSha256 =
    "$(Get-RequiredProperty $baseProvenance 'base_bar_sha256')".ToLowerInvariant()
if (-not $baseStaging.StartsWith(
        "$root\", [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $baseStaging -PathType Container)) {
    throw 'Base E7 staging is missing or escapes the app root'
}
if ($baseAppCommit -cne $expectedBaseAppCommit -or
        $baseBarSha256 -cne $baseExpectedBarSha256 -or
        $baseBarSha256 -cne (Get-LowerSha256 $baseBar) -or
        $baseEngineSha256 -cne $expectedBaseEngineSha256 -or
        $baseSettingsSha256 -cne $expectedSettingsSha256 -or
        $baseEntrySha256 -cne $baseExpectedEntrySha256 -or
        ($BuildId -ge 190 -and
            $baseE5BarSha256 -cne $expectedB190E5BarSha256) -or
        "$(Get-RequiredProperty $baseProvenance 'schema')" -cne
            'wpe2444-e7-image-async-bar-v1' -or
        [int](Get-RequiredProperty $baseProvenance 'build_id') -ne $BuildId -or
        "$(Get-RequiredProperty $baseProvenance 'build_flavor')" -cne
            $BuildFlavor -or
        "$(Get-RequiredProperty $baseProvenance 'package_profile')" -cne
            "b$BuildId-e7-image-async-r1" -or
        $baseDescriptorEntry -cne "native/$baseDescriptorName") {
    throw "Base B$BuildId/E7 provenance does not match the pinned contract"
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
        sha256 = $baseExpectedEntrySha256
    }
)) {
    if (-not (Test-Path -LiteralPath $baseFile.path -PathType Leaf) -or
            (Get-LowerSha256 $baseFile.path) -cne $baseFile.sha256) {
        throw "Base B$BuildId/E7 staging hash mismatch: $($baseFile.path)"
    }
}

$volumeNames = @(& $docker volume ls --format '{{.Name}}')
foreach ($requiredVolume in @($toolchainVolume, $E8ArtifactVolume)) {
    if ($requiredVolume -notin $volumeNames) {
        throw "Required E8 volume is missing: $requiredVolume"
    }
}
$volumeInspection = @(& $docker volume inspect $E8ArtifactVolume |
        ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $volumeInspection.Count -ne 1) {
    throw 'Could not inspect the E8 artifact volume'
}
$labels = $volumeInspection[0].Labels
foreach ($labelContract in @(
    [pscustomobject]@{ key = 'bb10browser.scope'; value = 'wpe2444-e8-jpeg-subsampling-r2' },
    [pscustomobject]@{ key = 'bb10browser.run'; value = 'e8-jpeg-subsampling-r2' },
    [pscustomobject]@{ key = 'bb10browser.role'; value = 'artifacts' },
    [pscustomobject]@{ key = 'bb10browser.parent'; value = 'bb10browser-2444-artifacts-e8-jpeg-subsampling-r1' },
    [pscustomobject]@{ key = 'bb10browser.profile'; value = 'bb10browser-2444-e8-jpeg-subsampling-r2' },
    [pscustomobject]@{ key = 'bb10browser.image-id'; value = $expectedImageId }
)) {
    $property = $labels.PSObject.Properties[$labelContract.key]
    if ($null -eq $property -or
            "$($property.Value)" -cne $labelContract.value) {
        throw "E8 artifact volume label mismatch: $($labelContract.key)"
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
            throw 'Base E7 BAR does not contain its exact descriptor'
        }
        $stream = $descriptorEntries[0].Open()
        $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8, $true)
        try { $descriptorText = $reader.ReadToEnd() }
        finally { $reader.Dispose(); $stream.Dispose() }
    }
    finally { $baseArchive.Dispose() }
    $baseStagingLeaf = Split-Path $baseStaging -Leaf
    if (-not $descriptorText.Contains($baseStagingLeaf)) {
        throw 'Base E7 descriptor does not reference its staging tree'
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
grep -Fxq status=pass /artifacts/bootstrap/E8_JPEG_SUBSAMPLING_R2_BUILD_MANIFEST.txt
(cd /artifacts/bootstrap && sha256sum -c E8_JPEG_SUBSAMPLING_R2_COMPLETE.sha256)
source_sha=$(sha256sum "$source" | awk '{print $1}')
test "$source_sha" = 8325447b3d085081a50217d64d130c3a765eb90eb092b032b0aba577ef13e76b
cp "$source" "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-strip --strip-unneeded "$candidate"
candidate_sha=$(sha256sum "$candidate" | awk '{print $1}')
test "$candidate_sha" = a23dadebf604b0823186f8238fb000fde867624a58b23635863bf80335d403fe
grep -aFq 'BB10_WPE2444_QNX_JPEG_SUBSAMPLING_E8|contract=v1' "$candidate"
grep -aFq 'BB10_WPE2444_QNX_JPEG_SUBSAMPLING_E8_R2|contract=v2' "$candidate"
grep -aFq BB10_WPE2444_QNX_IMAGE_ASYNC_E7 "$candidate"
grep -aFq BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7 "$candidate"
grep -aFq BB10_WPE2444_QNX_WEBAUDIO_V1 "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf -d "$candidate" | grep -F 'libasound.so.2' >/dev/null
echo "E8_OVERLAY_ENGINE_OK source_sha256=$source_sha staged_sha256=$candidate_sha"
'@
    $encodedProgram = [Convert]::ToBase64String(
        [Text.Encoding]::UTF8.GetBytes(
            $overlayProgram.Replace("`r`n", "`n").Replace("`r", "`n")))
    $containerProgram = "echo $encodedProgram|base64 -d|bash"
    $containerId = (& $docker create --name $ContainerName --network none `
        --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
        --mount "type=volume,src=$E8ArtifactVolume,dst=/artifacts,readonly" `
        $expectedImageId bash -lc $containerProgram).Trim()
    if ($LASTEXITCODE -ne 0 -or $containerId -cnotmatch '^[0-9a-f]{64}$') {
        throw 'Could not create the isolated E8 overlay container'
    }
    $mountTypes = @(& $docker inspect --format `
        '{{range .Mounts}}{{println .Type}}{{end}}' $containerId)
    if ($LASTEXITCODE -ne 0 -or $mountTypes -contains 'bind') {
        throw 'E8 overlay container unexpectedly has a bind mount'
    }
    & $docker start --attach $containerId
    if ($LASTEXITCODE -ne 0) { throw 'E8 engine preparation failed' }

    $stagedEngine = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
    & $docker cp "${containerId}:/tmp/libWPEWebKit-2.0.so.1" $stagedEngine
    if ($LASTEXITCODE -ne 0 -or
            (Get-LowerSha256 $stagedEngine) -cne
                $expectedE8StagedEngineSha256) {
        throw 'Could not stage the exact stripped E8 engine'
    }

    $evidenceRoot = Join-Path $staging `
        'lib\build-provenance\e8-jpeg-subsampling-r2'
    New-Item -ItemType Directory -Path $evidenceRoot | Out-Null
    foreach ($evidenceName in $evidenceNames) {
        & $docker cp "${containerId}:/artifacts/bootstrap/$evidenceName" `
            (Join-Path $evidenceRoot $evidenceName)
        if ($LASTEXITCODE -ne 0) {
            throw "Could not stage E8 evidence: $evidenceName"
        }
    }
    if ((Get-LowerSha256 (Join-Path $evidenceRoot $evidenceNames[0])) -cne
            $expectedE8BuildManifestSha256 -or
        (Get-LowerSha256 (Join-Path $evidenceRoot $evidenceNames[1])) -cne
            $expectedE8CompleteSha256) {
        throw 'Staged E8 evidence hashes do not match the completed build'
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
        [pscustomobject]@{ key = 'base_e7_bar_sha256'; value = $baseBarSha256 },
        [pscustomobject]@{ key = 'base_e7_engine_sha256'; value = $expectedBaseEngineSha256 },
        [pscustomobject]@{ key = 'e8_jpeg_subsampling_overlay'; value = 'on' },
        [pscustomobject]@{ key = 'e8_jpeg_levels'; value = '0..3' },
        [pscustomobject]@{ key = 'e8_jpeg_default_level'; value = '0' },
        [pscustomobject]@{ key = 'e8_selector'; value = 'decoder-capability-not-5mp-policy' },
        [pscustomobject]@{ key = 'e8_image_decode_telemetry_default'; value = 'off' },
        [pscustomobject]@{ key = 'e8_image_decode_telemetry_limit'; value = '128' },
        [pscustomobject]@{ key = 'e8_selection_telemetry_limit'; value = '128' },
        [pscustomobject]@{ key = 'e8_decode_telemetry_limit'; value = '128' },
        [pscustomobject]@{ key = 'e8_scope'; value = 'html-img+css-background+svg' },
        [pscustomobject]@{ key = 'e8_canvas'; value = 'unchanged' },
        [pscustomobject]@{ key = 'e8_webp'; value = 'unchanged' },
        [pscustomobject]@{ key = 'e8_artifact_volume'; value = $E8ArtifactVolume },
        [pscustomobject]@{ key = 'e8_source_engine_sha256'; value = $expectedE8SourceEngineSha256 },
        [pscustomobject]@{ key = 'e8_staged_engine_sha256'; value = $expectedE8StagedEngineSha256 },
        [pscustomobject]@{ key = 'e8_build_manifest_sha256'; value = $expectedE8BuildManifestSha256 },
        [pscustomobject]@{ key = 'e8_complete_sha256'; value = $expectedE8CompleteSha256 }
    )) {
        Add-UniquePackageRow $packageLines $row.key $row.value
    }
    [IO.File]::WriteAllLines(
        $packageInputsPath, $packageLines, [Text.Encoding]::ASCII)

    $runtimeManifest = Join-Path $staging `
        'lib\build-provenance\runtime-windows-sha256.txt'
    $runtimeRows = @(Get-ChildItem -LiteralPath $staging -Recurse -File |
        Where-Object { $_.FullName -cne $runtimeManifest } |
        Sort-Object FullName |
        ForEach-Object {
            $hash = Get-LowerSha256 $_.FullName
            $relative = $_.FullName.Substring(
                $staging.Length + 1).Replace('\', '/')
            "$hash  $relative"
        })
    [IO.File]::WriteAllLines(
        $runtimeManifest, $runtimeRows, [Text.Encoding]::ASCII)

    . C:\bb10dev\_scripts\bb10-env.ps1
    Push-Location $root
    try {
        & blackberry-nativepackager -package $barPath $descriptorName
        if ($LASTEXITCODE -ne 0) { throw 'E8 BAR packaging failed' }
    }
    finally { Pop-Location }

    & (Join-Path $PSScriptRoot 'Audit-WPE2444E8JPEGSubsamplingR2Bar.ps1') `
        -BarRel $OutputBar -StagingDir $staging `
        -BaseStagingDir $baseStaging -DescriptorPath $descriptorPath `
        -ExpectedBuildId $BuildId -ExpectedFlavor $BuildFlavor `
        -ExpectedEntrySha256 $baseEntrySha256 `
        -ExpectedToolCommit $toolCommit
    if ($LASTEXITCODE -ne 0) { throw 'E8 BAR audit failed' }

    $barSha256 = Get-LowerSha256 $barPath
    $provenance = [pscustomobject][ordered]@{
        schema = 'wpe2444-e8-jpeg-subsampling-r2-bar-v1'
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
        engine_sha256 = $expectedE8StagedEngineSha256
        e8_source_engine_sha256 = $expectedE8SourceEngineSha256
        e8_artifact_volume = $E8ArtifactVolume
        e8_build_manifest_sha256 = $expectedE8BuildManifestSha256
        e8_complete_sha256 = $expectedE8CompleteSha256
        jpeg_subsampling_levels = '0..3'
        jpeg_subsampling_default_level = 0
        jpeg_selector = 'decoder-capability-not-5mp-policy'
        image_decode_telemetry_default = 'off'
        image_decode_telemetry_limit = 128
        image_selection_telemetry_limit = 128
        image_scope = 'html-img+css-background+svg'
        canvas = 'unchanged'
        webp = 'unchanged'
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
        'E8_JPEG_SUBSAMPLING_R2_BAR_BUILD_OK ' +
        "flavor=$BuildFlavor build_id=$BuildId bar_sha256=$barSha256 " +
        "engine_sha256=$expectedE8StagedEngineSha256")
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
        Write-Warning "E8 overlay failed; retained staging: $staging"
    }
}
