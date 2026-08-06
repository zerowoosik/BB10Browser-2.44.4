param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor,
    [ValidateRange(1, 65535)]
    [int]$BuildId = 191,
    [string]$BaseBarRel = '',
    [string]$BaseProvenanceRel = '',
    [string]$OutputBar = '',
    [string]$ContainerName = '',
    [string]$E8ArtifactVolume =
        'bb10browser-2444-artifacts-e8-image-subsampling-r3-static-safe'
)

# E8 r3 is a reversible engine-only overlay over an audited E3 app BAR.
# The app executable and product settings remain byte-identical. Runtime A/B
# routes independent JPEG and static-WebP levels through the app. B191 keeps
# both fail-closed; B192 promotes only the measured JPEG winner; B193 retains
# that engine and adds the independently reversible Naver telemetry filter.
# B194 keeps the same engine/settings and quiesces only Naver's placeholder
# animation in the app document-start policy. B195 keeps that payload and
# stages foreground restore/media teardown to harden WebProcess resume. B196
# preserves operator-owned test sessions and hardens signal-driven shutdown.
# B197 bounds Adreno command-queue pressure with the measured fence interval.
# B198 separately bounds queue growth during low-latency direct scrolling.
# B199 also bounds the native UI EGL command set that B198 did not cover.

$ErrorActionPreference = 'Stop'
$expectedImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$expectedBaseAppCommit = if ($BuildId -ge 199) {
    '62c5d5d60747af1bcd0fab07beb22a2e2da2a9e1'
} elseif ($BuildId -ge 198) {
    'ebacf94737a1331b5852ed007110acde61fcb003'
} elseif ($BuildId -ge 197) {
    '2eef7cc478db1a5473d080d14bb0ecc4683e23ab'
} elseif ($BuildId -ge 196) {
    'eb4372756df64553072fecc5cca0f52c866aa5ca'
} elseif ($BuildId -ge 195) {
    '38d4e81c8a7dde6968d1d2170a2d88705e0185f0'
} elseif ($BuildId -ge 194) {
    'da380e5878707f3ae3d0d9b2de24dfb111491265'
} elseif ($BuildId -ge 193) {
    '6d3b8c73bdd38daf754b3c8c440847ec20d528c9'
} elseif ($BuildId -ge 192) {
    'bf6f6d1e7fea94f2e136250d4cd8ff7d513c0ff2'
} else {
    '9afe5b2b91497745d502d8eb71589d539174f328'
}
$expectedBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedE8SourceEngineSha256 =
    '8a036625a4450e73ff79c843713dbdbaa3f23eff72ba4d6683b5b65ae3ba66ee'
$expectedE8StagedEngineSha256 =
    '9e83fd39b3c689ac4d78c851031473aa62025e4030788c522644a25e97a50ed3'
$expectedE8BuildManifestSha256 =
    '48871ee70f1dd702758c4248ccab242d0fda845cc983e234bf4516aa30b0e1e1'
$expectedE8CompleteSha256 =
    'e1f6855219f065c522ea3392148b8302a5965346644a8706eb1e9237b40d722d'
$expectedSettingsSha256 = if ($BuildId -ge 199) {
    'a6dff5df31a76889922c864c242b72cdebd95436581d80dda636d16e61dd3914'
} elseif ($BuildId -ge 198) {
    '31557cb0d334a42ce8ed910bb95a3a663c6c7ffeb47bfd72166373bf17025cb6'
} elseif ($BuildId -ge 197) {
    'a1fc933371d20c58b0f8153dcc42d65e45385796e8e4c6d7d2924fa64c37f832'
} elseif ($BuildId -ge 193) {
    '056b09ee374a69eb707bc830a42c9f1918c05d1c614d7525f4f8c4f1fe46edbf'
} elseif ($BuildId -ge 192) {
    '88a0b3e0e0aae1176991d4b26bbe15d69ff6ff2c3dc167b1a79fd2d1b38d79aa'
} else {
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
}
$expectedE8ArtifactVolume =
    'bb10browser-2444-artifacts-e8-image-subsampling-r3-static-safe'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$evidenceNames = @(
    'E8_IMAGE_SUBSAMPLING_R3_BUILD_MANIFEST.txt',
    'E8_IMAGE_SUBSAMPLING_R3_COMPLETE.sha256'
)

if ($BuildId -notin @(191, 192, 193, 194, 195, 196, 197, 198, 199)) {
    throw 'The E8 r3 image-subsampling overlay supports BuildId 191 through 199 only.'
}
$candidatePackageProfile = "b$BuildId-e8-image-subsampling-r3"
if ($E8ArtifactVolume -cne $expectedE8ArtifactVolume) {
    throw "Unexpected E8 artifact volume: $E8ArtifactVolume"
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ([string]::IsNullOrWhiteSpace($BaseBarRel)) {
    $BaseBarRel =
        "BB10Browser44-WPE2444-B$BuildId-E8R3AppBase-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($BaseProvenanceRel)) {
    $BaseProvenanceRel = "$BaseBarRel.provenance.json"
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar =
        "BB10Browser44-WPE2444-B$BuildId-E8R3ImageSubsampling-$BuildFlavor-Rooted.bar"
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
        "bb10browser44-e8r3-b$BuildId-$($BuildFlavor.ToLowerInvariant())-$stamp"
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
$baseArtifactVolume =
    "$(Get-RequiredProperty $baseProvenance 'artifact_volume')"
$baseDepsVolume =
    "$(Get-RequiredProperty $baseProvenance 'deps_volume')"
$basePackageProfile =
    "$(Get-RequiredProperty $baseProvenance 'package_profile')"
$basePgoStage = "$(Get-RequiredProperty $baseProvenance 'pgo_stage')"
$baseRequiresE3 = [Convert]::ToBoolean(
    (Get-RequiredProperty $baseProvenance 'require_e3_pgo_use'))
foreach ($baseHash in @(
    $baseBarSha256,
    $baseEngineSha256,
    $baseSettingsSha256,
    $baseEntrySha256
)) {
    if ($baseHash -cnotmatch '^[0-9a-f]{64}$') {
        throw "Base B$BuildId/E3 provenance contains a malformed SHA-256 value"
    }
}
if (-not $baseStaging.StartsWith(
        "$root\", [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $baseStaging -PathType Container)) {
    throw "Base B$BuildId/E3 staging is missing or escapes the app root"
}
if ($baseAppCommit -cne $expectedBaseAppCommit -or
        $baseBarSha256 -cne (Get-LowerSha256 $baseBar) -or
        $baseEngineSha256 -cne $expectedBaseEngineSha256 -or
        $baseSettingsSha256 -cne $expectedSettingsSha256 -or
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
        sha256 = $baseEntrySha256
    }
)) {
    if (-not (Test-Path -LiteralPath $baseFile.path -PathType Leaf) -or
            (Get-LowerSha256 $baseFile.path) -cne $baseFile.sha256) {
        throw "Base B$BuildId/E3 staging hash mismatch: $($baseFile.path)"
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
    [pscustomobject]@{ key = 'bb10browser.scope'; value = 'wpe2444-e8-image-subsampling-r3' },
    [pscustomobject]@{ key = 'bb10browser.run'; value = 'e8-image-subsampling-r3-static-safe' },
    [pscustomobject]@{ key = 'bb10browser.role'; value = 'artifacts' },
    [pscustomobject]@{ key = 'bb10browser.parent'; value = 'bb10browser-2444-artifacts-e8-jpeg-subsampling-r2' },
    [pscustomobject]@{ key = 'bb10browser.profile'; value = 'bb10browser-2444-e8-image-subsampling-r3' },
    [pscustomobject]@{ key = 'bb10browser.stage'; value = 'e8-image-subsampling-r3' },
    [pscustomobject]@{ key = 'bb10browser.clone-mode'; value = 'fresh-empty' },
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
            throw "Base B$BuildId/E3 BAR does not contain its exact descriptor"
        }
        $stream = $descriptorEntries[0].Open()
        $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8, $true)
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
grep -Fxq status=pass /artifacts/bootstrap/E8_IMAGE_SUBSAMPLING_R3_BUILD_MANIFEST.txt
(cd /artifacts/bootstrap && sha256sum -c E8_IMAGE_SUBSAMPLING_R3_COMPLETE.sha256)
source_sha=$(sha256sum "$source" | awk '{print $1}')
test "$source_sha" = 8a036625a4450e73ff79c843713dbdbaa3f23eff72ba4d6683b5b65ae3ba66ee
cp "$source" "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-strip --strip-unneeded "$candidate"
candidate_sha=$(sha256sum "$candidate" | awk '{print $1}')
test "$candidate_sha" = 9e83fd39b3c689ac4d78c851031473aa62025e4030788c522644a25e97a50ed3
grep -aFq 'BB10_WPE2444_QNX_JPEG_SUBSAMPLING_E8|contract=v1' "$candidate"
grep -aFq 'BB10_WPE2444_QNX_JPEG_SUBSAMPLING_E8_R2|contract=v2' "$candidate"
grep -aFq 'BB10_WPE2444_QNX_IMAGE_SUBSAMPLING_E8_R3|contract=v3' "$candidate"
grep -aFq BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL "$candidate"
grep -aFq 'event=webp-decode' "$candidate"
grep -aFq BB10_WPE2444_QNX_IMAGE_ASYNC_E7 "$candidate"
grep -aFq BB10_WPE2444_QNX_SLOW_SCRIPT_ATTRIBUTION_E7 "$candidate"
grep -aFq BB10_WPE2444_QNX_WEBAUDIO_V1 "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-readelf -d "$candidate" | grep -F 'libasound.so.2' >/dev/null
echo "E8_R3_OVERLAY_ENGINE_OK source_sha256=$source_sha staged_sha256=$candidate_sha"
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
        'lib\build-provenance\e8-image-subsampling-r3'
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
        [pscustomobject]@{ key = 'base_e3_app_bar_sha256'; value = $baseBarSha256 },
        [pscustomobject]@{ key = 'base_e3_engine_sha256'; value = $expectedBaseEngineSha256 },
        [pscustomobject]@{ key = 'e8_image_subsampling_overlay'; value = 'on' },
        [pscustomobject]@{ key = 'e8_jpeg_levels'; value = '0..3' },
        [pscustomobject]@{ key = 'e8_webp_levels'; value = '0..3' },
        [pscustomobject]@{ key = 'e8_jpeg_default_level'; value = '0' },
        [pscustomobject]@{ key = 'e8_webp_default_level'; value = '0' },
        [pscustomobject]@{ key = 'e8_selector'; value = 'never-upscale-floor-log2' },
        [pscustomobject]@{ key = 'e8_image_decode_telemetry_default'; value = 'off' },
        [pscustomobject]@{ key = 'e8_image_decode_telemetry_limit'; value = '128' },
        [pscustomobject]@{ key = 'e8_selection_telemetry_limit'; value = '128' },
        [pscustomobject]@{ key = 'e8_decode_telemetry_limit'; value = '128' },
        [pscustomobject]@{ key = 'e8_scope'; value = 'html-img+css-background+svg' },
        [pscustomobject]@{ key = 'e8_canvas'; value = 'unchanged' },
        [pscustomobject]@{ key = 'e8_static_webp'; value = 'scaled-decode' },
        [pscustomobject]@{ key = 'e8_animated_webp'; value = 'unchanged' },
        [pscustomobject]@{ key = 'e8_artifact_volume'; value = $E8ArtifactVolume },
        [pscustomobject]@{ key = 'e8_source_engine_sha256'; value = $expectedE8SourceEngineSha256 },
        [pscustomobject]@{ key = 'e8_staged_engine_sha256'; value = $expectedE8StagedEngineSha256 },
        [pscustomobject]@{ key = 'e8_build_manifest_sha256'; value = $expectedE8BuildManifestSha256 },
        [pscustomobject]@{ key = 'e8_complete_sha256'; value = $expectedE8CompleteSha256 }
    )) {
        Add-UniquePackageRow $packageLines $row.key $row.value
    }
    if ($BuildId -ge 192) {
        foreach ($row in @(
            [pscustomobject]@{ key = 'product_fcp_image_admission'; value = 'off' },
            [pscustomobject]@{ key = 'product_image_async_decode_threshold_kb'; value = '256' },
            [pscustomobject]@{ key = 'product_image_decode_telemetry'; value = 'off' },
            [pscustomobject]@{ key = 'product_jpeg_subsampling_level'; value = '1' },
            [pscustomobject]@{ key = 'product_webp_subsampling_level'; value = '0' }
        )) {
            Add-UniquePackageRow $packageLines $row.key $row.value
        }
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

    & (Join-Path $PSScriptRoot 'Audit-WPE2444E8ImageSubsamplingR3Bar.ps1') `
        -BarRel $OutputBar -StagingDir $staging `
        -BaseStagingDir $baseStaging -DescriptorPath $descriptorPath `
        -ExpectedBuildId $BuildId -ExpectedFlavor $BuildFlavor `
        -ExpectedEntrySha256 $baseEntrySha256 `
        -ExpectedToolCommit $toolCommit
    if ($LASTEXITCODE -ne 0) { throw 'E8 BAR audit failed' }

    $barSha256 = Get-LowerSha256 $barPath
    $provenance = [pscustomobject][ordered]@{
        schema = 'wpe2444-e8-image-subsampling-r3-bar-v1'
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
        webp_subsampling_levels = '0..3'
        jpeg_subsampling_default_level = 0
        webp_subsampling_default_level = 0
        product_jpeg_subsampling_level = if ($BuildId -ge 192) { 1 } else { 0 }
        product_webp_subsampling_level = 0
        product_image_async_decode_threshold_kb = if ($BuildId -ge 192) { 256 } else { 500 }
        product_fcp_image_admission = 'off'
        product_image_decode_telemetry = 'off'
        image_selector = 'never-upscale-floor-log2'
        image_decode_telemetry_default = 'off'
        image_decode_telemetry_limit = 128
        image_selection_telemetry_limit = 128
        image_scope = 'html-img+css-background+svg'
        canvas = 'unchanged'
        static_webp = 'scaled-decode'
        animated_webp = 'unchanged'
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
        'E8_IMAGE_SUBSAMPLING_R3_BAR_BUILD_OK ' +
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
