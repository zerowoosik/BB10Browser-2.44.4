param(
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor,
    [ValidateRange(1, 65535)]
    [int]$BuildId = 154,
    [string]$BaseBarRel = '',
    [string]$BaseProvenanceRel = '',
    [string]$OutputBar = '',
    [string]$ContainerName = '',
    [string]$E4ArtifactVolume =
        'bb10browser-2444-artifacts-e4-image-decode-r1'
)

# Build a controlled E4 experiment over an already-audited E3 app package.
# No app/runtime file is rebuilt here. The exact stripped engine is replaced,
# six E4 evidence files are added, and a delta audit proves all other bytes
# are unchanged.

$ErrorActionPreference = 'Stop'
$expectedImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$expectedAppCommit =
    '5eef5deb84cabefe0e4411e0209e274776077944'
$expectedBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedE4SourceEngineSha256 =
    'fd459260b7178ccb188efcb09fa4c6d96d4e82b93be6a53fb62029617904969f'
$expectedE4StagedEngineSha256 =
    'd85c8e2eca7cef73c1f6071b7d84fdb4479a59336085196cbbbc43713e9446f9'
$expectedSettingsSha256 =
    '29b7b3b22387d6742737c1e80a51be3a4ce6c70ac3e222f00c74cb2e47ed55a6'
$expectedBaseArtifactVolume =
    'bb10browser-2444-artifacts-e3-pgo-use-r4'
$expectedDepsVolume =
    'bb10browser-2444-deps-e1-integrated-r3'
$expectedE4ArtifactVolume =
    'bb10browser-2444-artifacts-e4-image-decode-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker =
    'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$evidenceNames = @(
    'E4_IMAGE_DECODE_BUILD_MANIFEST.txt',
    'E4_IMAGE_DECODE_ARTIFACT_GATE.txt',
    'E4_IMAGE_DECODE_COMPLETE.txt',
    'E4_IMAGE_DECODE_PGO_OVERLAY_CONTRACT.txt',
    'e4-image-decode-source-sha256.txt',
    'e4-image-decode-library-sha256.txt'
)

if ($BuildId -ne 154) {
    throw 'The isolated E4 image-decode experiment is pinned to BuildId 154.'
}
if ($E4ArtifactVolume -cne $expectedE4ArtifactVolume) {
    throw "Unexpected E4 artifact volume: $E4ArtifactVolume"
}

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ([string]::IsNullOrWhiteSpace($BaseBarRel)) {
    $BaseBarRel =
        "BB10Browser44-WPE2444-B154-E4Controls-E3-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($BaseProvenanceRel)) {
    $BaseProvenanceRel = "$BaseBarRel.provenance.json"
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar =
        "BB10Browser44-WPE2444-B154-E4ImageDecode-$BuildFlavor-Rooted.bar"
}
$safeOutput = (
    [IO.Path]::GetFileNameWithoutExtension($OutputBar) -replace
        '[^A-Za-z0-9_.-]',
        '_'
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
        "bb10browser44-e4-b154-$($BuildFlavor.ToLowerInvariant())-$stamp"
}
if ($ContainerName -cnotmatch
        '^[a-z0-9][a-z0-9_.-]{0,62}$') {
    throw "Unsafe E4 overlay container name: $ContainerName"
}

foreach ($requiredPath in @(
    $baseBar,
    $baseProvenancePath,
    $docker
)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Required E4 overlay input is missing: $requiredPath"
    }
}
foreach ($newPath in @($barPath, "$barPath.provenance.json",
        $staging, $descriptorPath)) {
    if (Test-Path -LiteralPath $newPath) {
        throw "E4 overlay output already exists: $newPath"
    }
}

function Get-LowerSha256 {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
    return $hash.ToLowerInvariant()
}

function Get-RequiredProperty {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Object,
        [Parameter(Mandatory = $true)]
        [string]$Name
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
        [Parameter(Mandatory = $true)]
        [string]$Key,
        [Parameter(Mandatory = $true)]
        [string]$Value
    )
    $indexes = @()
    for ($index = 0; $index -lt $Lines.Count; $index++) {
        if ($Lines[$index].StartsWith(
                "$Key=",
                [StringComparison]::Ordinal)) {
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
        [Parameter(Mandatory = $true)]
        [string]$Key,
        [Parameter(Mandatory = $true)]
        [string]$Value
    )
    foreach ($line in $Lines) {
        if ($line.StartsWith(
                "$Key=",
                [StringComparison]::Ordinal)) {
            throw "E4 PACKAGE_INPUTS key already exists: $Key"
        }
    }
    $Lines.Add("$Key=$Value")
}

$baseProvenance =
    Get-Content -Raw -LiteralPath $baseProvenancePath |
        ConvertFrom-Json
$baseAppCommit = (
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'app_commit')"
).ToLowerInvariant()
$baseBarSha256 = (
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'bar_sha256')"
).ToLowerInvariant()
$baseEngineSha256 = (
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'engine_sha256')"
).ToLowerInvariant()
$baseSettingsSha256 = (
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'settings_sha256')"
).ToLowerInvariant()
$baseEntrySha256 = (
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'entry_sha256')"
).ToLowerInvariant()
$baseStaging = [IO.Path]::GetFullPath(
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'staging_dir')")
if (-not $baseStaging.StartsWith(
        "$root\",
        [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $baseStaging -PathType Container)) {
    throw "Base staging path is missing or escapes the app root: $baseStaging"
}
$baseDescriptorName =
    "$(Get-RequiredProperty `
        -Object $baseProvenance -Name 'package_descriptor_name')"
$baseDescriptorEntry =
    "$(Get-RequiredProperty `
        -Object $baseProvenance -Name 'package_descriptor_entry')"
$baseBuildId = [int](
    Get-RequiredProperty -Object $baseProvenance -Name 'build_id')
$baseBuildFlavor =
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'build_flavor')"
$basePackageProfile =
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'package_profile')"
$baseArtifactVolume =
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'artifact_volume')"
$baseDepsVolume =
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'deps_volume')"
$baseImageId =
    "$(Get-RequiredProperty -Object $baseProvenance -Name 'container_image_id')"
if ($baseAppCommit -cne $expectedAppCommit -or
        $baseBarSha256 -cne (Get-LowerSha256 -Path $baseBar) -or
        $baseEngineSha256 -cne $expectedBaseEngineSha256 -or
        $baseSettingsSha256 -cne $expectedSettingsSha256 -or
        $baseBuildId -ne $BuildId -or
        $baseBuildFlavor -cne $BuildFlavor -or
        $basePackageProfile -cne 'b154-e3-pgo-use-r4' -or
        $baseArtifactVolume -cne $expectedBaseArtifactVolume -or
        $baseDepsVolume -cne $expectedDepsVolume -or
        $baseImageId -cne $expectedImageId -or
        $baseDescriptorEntry -cne "native/$baseDescriptorName") {
    throw 'Base E3 BAR provenance does not match the pinned B154 contract'
}
foreach ($baseFileContract in @(
    [pscustomobject]@{
        path = Join-Path $baseStaging 'lib\libWPEWebKit-2.0.so.1'
        sha256 = $baseEngineSha256
    },
    [pscustomobject]@{
        path = Join-Path $baseStaging 'data\settings.conf'
        sha256 = $baseSettingsSha256
    },
    [pscustomobject]@{
        path = Join-Path $baseStaging 'BB10Browser44'
        sha256 = $baseEntrySha256
    }
)) {
    if (-not (Test-Path -LiteralPath $baseFileContract.path -PathType Leaf) -or
            (Get-LowerSha256 -Path $baseFileContract.path) -cne
                $baseFileContract.sha256) {
        throw "Base E3 staging hash mismatch: $($baseFileContract.path)"
    }
}

$trackedChanges = @(
    git -C $root status --porcelain --untracked-files=no
)
if ($LASTEXITCODE -ne 0 -or $trackedChanges.Count -gt 0) {
    throw 'E4 overlay packaging requires a clean tracked app worktree'
}
$toolCommit = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or
        $toolCommit -cnotmatch '^[0-9a-f]{40}$') {
    throw 'Could not pin the E4 overlay tool commit'
}

# The sidecar exists only after the standard builder's full E3 audit passes.
# Re-run that audit before creating the narrowly-scoped delta.
& (Join-Path $PSScriptRoot 'Audit-WPE2444Bar.ps1') `
    -BarRel $BaseBarRel -StagingDir $baseStaging `
    -ExpectedBuildId $BuildId -ExpectedFlavor $BuildFlavor `
    -RequireScrollPriorityV12 `
    -RequireQnxInteractiveQoSV13 `
    -RequireKineticRecoveryV14 `
    -RequireIdleCompositorV15 `
    -RequireKineticProgressV16 `
    -RequireInputPriorityV17 `
    -RequireMotionIsolationV18 `
    -RequireScrollQueueV19 `
    -RequireInputGateV20 `
    -RequireWorkerMicrotaskFairnessV1 `
    -RequireQnxMessagePortDispatchV1 `
    -RequireQnxShortDigestV1 `
    -RequireQnxFlatShmCacheV1 `
    -RequireQnxArmJitGateV1 `
    -RequireQnxLaunchFailureV1 `
    -RequireQnxSoftfpJitAbiV1 `
    -RequireE3PgoUse
if ($LASTEXITCODE -ne 0) {
    throw 'Pinned base E3 BAR failed its standard audit'
}

$actualImageRows = @(
    & $docker image inspect --format '{{.Id}}' $expectedImageId
)
if ($LASTEXITCODE -ne 0 -or
        $actualImageRows.Count -ne 1 -or
        "$($actualImageRows[0])".Trim() -cne $expectedImageId) {
    throw 'Pinned E4 Docker image is missing or changed'
}
$volumeNames = @(& $docker volume ls --format '{{.Name}}')
foreach ($requiredVolume in @(
    $toolchainVolume,
    $E4ArtifactVolume
)) {
    if ($requiredVolume -notin $volumeNames) {
        throw "Required E4 volume is missing: $requiredVolume"
    }
}
$volumeInspection = @(
    & $docker volume inspect $E4ArtifactVolume | ConvertFrom-Json
)
if ($LASTEXITCODE -ne 0 -or $volumeInspection.Count -ne 1) {
    throw 'Could not inspect the pinned E4 artifact volume'
}
$volumeLabels = $volumeInspection[0].Labels.PSObject.Properties
$expectedLabels = [ordered]@{
    'bb10browser.scope' = 'wpe2444-e4-image-decode'
    'bb10browser.run' = 'e4-image-decode-r1'
    'bb10browser.role' = 'artifacts'
    'bb10browser.parent' = $expectedBaseArtifactVolume
    'bb10browser.clone-mode' = 'fresh-empty'
    'bb10browser.stage' = 'e4-image-decode'
    'bb10browser.profile' =
        'bb10browser-2444-e4-image-decode-r1'
    'bb10browser.image-id' = $expectedImageId
}
foreach ($expectedLabel in $expectedLabels.GetEnumerator()) {
    $actualLabel = $volumeLabels[$expectedLabel.Key]
    if ($null -eq $actualLabel -or
            "$($actualLabel.Value)" -cne
                "$($expectedLabel.Value)") {
        throw "E4 artifact volume label mismatch: $($expectedLabel.Key)"
    }
}

$containerId = ''
$packaged = $false
try {
    Copy-Item -LiteralPath $baseStaging `
        -Destination $staging -Recurse
    if (-not (Test-Path -LiteralPath $staging -PathType Container)) {
        throw 'Could not clone the audited E3 staging tree'
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $baseArchive = [IO.Compression.ZipFile]::OpenRead($baseBar)
    try {
        $descriptorEntries = @($baseArchive.Entries | Where-Object {
                $_.FullName -ceq $baseDescriptorEntry
            })
        if ($descriptorEntries.Count -ne 1) {
            throw 'Base BAR does not contain its exact package descriptor'
        }
        $descriptorStream = $descriptorEntries[0].Open()
        $descriptorReader = [IO.StreamReader]::new(
            $descriptorStream,
            [Text.Encoding]::UTF8,
            $true)
        try {
            $descriptorText = $descriptorReader.ReadToEnd()
        }
        finally {
            $descriptorReader.Dispose()
            $descriptorStream.Dispose()
        }
    }
    finally {
        $baseArchive.Dispose()
    }
    $baseStagingLeaf = Split-Path $baseStaging -Leaf
    if ([regex]::Matches(
            $descriptorText,
            [regex]::Escape($baseStagingLeaf)).Count -lt 1) {
        throw 'Base descriptor does not reference its pinned staging tree'
    }
    $descriptorText = $descriptorText.Replace(
        $baseStagingLeaf,
        $stagingLeaf)
    if ($descriptorText.Contains($baseStagingLeaf)) {
        throw 'Base staging reference remains in the E4 descriptor'
    }
    [IO.File]::WriteAllText(
        $descriptorPath,
        $descriptorText,
        [Text.UTF8Encoding]::new($false))

    $overlayProgram = @'
set -euo pipefail
export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64
source=/artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5
candidate=/tmp/libWPEWebKit-2.0.so.1
test -s "$source"
grep -Fxq status=pass /artifacts/bootstrap/E4_IMAGE_DECODE_BUILD_MANIFEST.txt
grep -Fxq status=pass /artifacts/bootstrap/E4_IMAGE_DECODE_ARTIFACT_GATE.txt
grep -Fxq status=pass /artifacts/bootstrap/E4_IMAGE_DECODE_COMPLETE.txt
source_sha=$(sha256sum "$source" | awk '{print $1}')
test "$source_sha" = fd459260b7178ccb188efcb09fa4c6d96d4e82b93be6a53fb62029617904969f
cp "$source" "$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-strip \
    --strip-unneeded "$candidate"
candidate_sha=$(sha256sum "$candidate" | awk '{print $1}')
test "$candidate_sha" = d85c8e2eca7cef73c1f6071b7d84fdb4479a59336085196cbbbc43713e9446f9
grep -aFq BB10_WPE_IMAGE_DECODER_PRIORITY_BOOST "$candidate"
grep -aFq sync-image-decode "$candidate"
echo "E4_OVERLAY_ENGINE_OK source_sha256=$source_sha staged_sha256=$candidate_sha"
'@
    $normalizedProgram =
        $overlayProgram.Replace("`r`n", "`n").Replace("`r", "`n")
    $encodedProgram = [Convert]::ToBase64String(
        [Text.Encoding]::UTF8.GetBytes($normalizedProgram))
    $containerProgram =
        "echo $encodedProgram|base64 -d|bash"
    $containerId = (
        & $docker create --name $ContainerName --network none `
            --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
            --mount "type=volume,src=$E4ArtifactVolume,dst=/artifacts,readonly" `
            $expectedImageId bash -lc $containerProgram
    ).Trim()
    if ($LASTEXITCODE -ne 0 -or
            $containerId -cnotmatch '^[0-9a-f]{64}$') {
        throw 'Could not create the isolated E4 overlay container'
    }
    $mountTypes = @(
        & $docker inspect --format `
            '{{range .Mounts}}{{println .Type}}{{end}}' $containerId
    )
    if ($LASTEXITCODE -ne 0 -or
            $mountTypes -contains 'bind') {
        throw 'E4 overlay container has an invalid bind mount'
    }
    & $docker start --attach $containerId
    if ($LASTEXITCODE -ne 0) {
        throw 'E4 overlay engine preparation failed'
    }
    $stagedEngine =
        Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
    & $docker cp `
        "${containerId}:/tmp/libWPEWebKit-2.0.so.1" `
        $stagedEngine
    if ($LASTEXITCODE -ne 0 -or
            (Get-LowerSha256 -Path $stagedEngine) -cne
                $expectedE4StagedEngineSha256) {
        throw 'Could not stage the exact stripped E4 engine'
    }
    $evidenceRoot = Join-Path $staging `
        'lib\build-provenance\e4-image-decode'
    New-Item -ItemType Directory -Path $evidenceRoot | Out-Null
    foreach ($evidenceName in $evidenceNames) {
        & $docker cp `
            "${containerId}:/artifacts/bootstrap/$evidenceName" `
            (Join-Path $evidenceRoot $evidenceName)
        if ($LASTEXITCODE -ne 0 -or
                -not (Test-Path -LiteralPath `
                    (Join-Path $evidenceRoot $evidenceName) `
                    -PathType Leaf)) {
            throw "Could not stage E4 evidence: $evidenceName"
        }
    }

    $buildManifestSha256 = Get-LowerSha256 -Path (
        Join-Path $evidenceRoot `
            'E4_IMAGE_DECODE_BUILD_MANIFEST.txt')
    $artifactGateSha256 = Get-LowerSha256 -Path (
        Join-Path $evidenceRoot `
            'E4_IMAGE_DECODE_ARTIFACT_GATE.txt')
    $packageInputsPath = Join-Path $staging `
        'lib\build-provenance\PACKAGE_INPUTS.txt'
    $packageLines = [Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $packageInputsPath) {
        $packageLines.Add("$line")
    }
    Set-ExactPackageRow -Lines $packageLines `
        -Key 'package_profile' `
        -Value 'b154-e4-image-decode-r1'
    Set-ExactPackageRow -Lines $packageLines `
        -Key 'package_descriptor_name' `
        -Value $descriptorName
    Set-ExactPackageRow -Lines $packageLines `
        -Key 'package_descriptor_entry' `
        -Value $descriptorEntry
    foreach ($overlayRow in @(
        [pscustomobject]@{
            key = 'base_bar_sha256'
            value = $baseBarSha256
        },
        [pscustomobject]@{
            key = 'base_engine_sha256'
            value = $expectedBaseEngineSha256
        },
        [pscustomobject]@{
            key = 'base_artifact_volume'
            value = $expectedBaseArtifactVolume
        },
        [pscustomobject]@{
            key = 'e4_image_decode_overlay'
            value = 'on'
        },
        [pscustomobject]@{
            key = 'e4_image_decode_default'
            value = 'off'
        },
        [pscustomobject]@{
            key = 'e4_image_decode_policy'
            value = 'sched-rr-11-call-scoped'
        },
        [pscustomobject]@{
            key = 'e4_artifact_volume'
            value = $E4ArtifactVolume
        },
        [pscustomobject]@{
            key = 'e4_source_engine_sha256'
            value = $expectedE4SourceEngineSha256
        },
        [pscustomobject]@{
            key = 'e4_staged_engine_sha256'
            value = $expectedE4StagedEngineSha256
        },
        [pscustomobject]@{
            key = 'e4_build_manifest_sha256'
            value = $buildManifestSha256
        },
        [pscustomobject]@{
            key = 'e4_artifact_gate_sha256'
            value = $artifactGateSha256
        }
    )) {
        Add-UniquePackageRow -Lines $packageLines `
            -Key $overlayRow.key -Value $overlayRow.value
    }
    [IO.File]::WriteAllLines(
        $packageInputsPath,
        $packageLines,
        [Text.Encoding]::ASCII)

    $runtimeManifest = Join-Path $staging `
        'lib\build-provenance\runtime-windows-sha256.txt'
    $runtimeRows = @(
        Get-ChildItem -LiteralPath $staging -Recurse -File |
            Where-Object {
                $_.FullName -cne $runtimeManifest
            } |
            Sort-Object FullName |
            ForEach-Object {
                $hash = Get-LowerSha256 -Path $_.FullName
                $relative = $_.FullName.Substring(
                    $staging.Length + 1).Replace('\', '/')
                "$hash  $relative"
            }
    )
    [IO.File]::WriteAllLines(
        $runtimeManifest,
        $runtimeRows,
        [Text.Encoding]::ASCII)

    . C:\bb10dev\_scripts\bb10-env.ps1
    Push-Location $root
    try {
        & blackberry-nativepackager `
            -package $barPath $descriptorName
        if ($LASTEXITCODE -ne 0) {
            throw 'E4 BAR packaging failed'
        }
    }
    finally {
        Pop-Location
    }

    & (Join-Path $PSScriptRoot `
        'Audit-WPE2444E4ImageDecodeBar.ps1') `
        -BarRel $OutputBar `
        -StagingDir $staging `
        -BaseStagingDir $baseStaging `
        -DescriptorPath $descriptorPath `
        -ExpectedBuildId $BuildId `
        -ExpectedFlavor $BuildFlavor `
        -ExpectedAppCommit $expectedAppCommit `
        -ExpectedBaseBarSha256 $baseBarSha256 `
        -ExpectedEntrySha256 $baseEntrySha256
    if ($LASTEXITCODE -ne 0) {
        throw 'E4 BAR delta audit failed'
    }

    $barSha256 = Get-LowerSha256 -Path $barPath
    $provenance = [pscustomobject][ordered]@{
        schema = 'wpe2444-e4-image-decode-bar-v1'
        status = 'pass'
        app_commit = $expectedAppCommit
        overlay_tool_commit = $toolCommit
        build_id = $BuildId
        build_flavor = $BuildFlavor
        diagnostic_profile = if ($BuildFlavor -eq 'Debug') {
            'debug-opt-in'
        } else {
            'release-off'
        }
        package_profile = 'b154-e4-image-decode-r1'
        bar_sha256 = $barSha256
        entry_sha256 = $baseEntrySha256
        settings_sha256 = $expectedSettingsSha256
        engine_sha256 = $expectedE4StagedEngineSha256
        e4_source_engine_sha256 = $expectedE4SourceEngineSha256
        e4_artifact_volume = $E4ArtifactVolume
        e4_build_manifest_sha256 = $buildManifestSha256
        e4_artifact_gate_sha256 = $artifactGateSha256
        e4_default = 'off'
        e4_policy = 'sched-rr-11-call-scoped'
        base_bar = $BaseBarRel
        base_bar_sha256 = $baseBarSha256
        base_staging_dir = $baseStaging
        base_engine_sha256 = $expectedBaseEngineSha256
        base_artifact_volume = $expectedBaseArtifactVolume
        deps_volume = $expectedDepsVolume
        staging_dir = $staging
        package_descriptor_name = $descriptorName
        package_descriptor_entry = $descriptorEntry
        container_image_id = $expectedImageId
    }
    $provenance | ConvertTo-Json -Depth 5 |
        Set-Content -Encoding UTF8 `
            -LiteralPath "$barPath.provenance.json"
    $packaged = $true
    Write-Output (
        'E4_IMAGE_DECODE_BAR_BUILD_OK ' +
        "flavor=$BuildFlavor build_id=$BuildId " +
        "bar_sha256=$barSha256 " +
        "engine_sha256=$expectedE4StagedEngineSha256"
    )
    Write-Output "BAR=$barPath"
    Write-Output "PROVENANCE=$barPath.provenance.json"
    Write-Output "STAGING=$staging"
}
finally {
    if ($containerId) {
        & $docker rm -f $containerId | Out-Null
    }
    if (Test-Path -LiteralPath $descriptorPath -PathType Leaf) {
        Remove-Item -Force -LiteralPath $descriptorPath
    }
    if (-not $packaged) {
        Write-Warning (
            'E4 overlay did not complete; diagnostic staging was retained: ' +
            $staging
        )
    }
}
