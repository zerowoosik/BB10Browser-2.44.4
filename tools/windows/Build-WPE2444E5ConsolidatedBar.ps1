param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor,
    [ValidateRange(1, 65535)]
    [int]$BuildId = 162,
    [string]$ProductBaseBarRel = '',
    [string]$ProductBaseProvenanceRel = '',
    [string]$AppBaseBarRel = '',
    [string]$OutputBar = '',
    [string]$AppBaseRuntimeVolume = '',
    [string]$ContainerName = '',
    [string]$E5ArtifactVolume =
        'bb10browser-2444-artifacts-e5-consolidated-r2'
)

# Build the app-only successor to B161 in two audited stages. First, the
# standard E3 packager rebuilds
# the current committed app executable and packages current settings/assets.
# Second, this tool overlays only the consolidated E5 engine and its evidence.
# B160 remains the immutable measured-product ancestor for an explicit app
# delta audit; it is never reused as the source of the B161 executable.

$ErrorActionPreference = 'Stop'
$contractFinalized = $true
$expectedImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$expectedProductBaseAppCommit =
    '2f2f6a0488092a8f970e5be28d2f7631cbc2e6c2'
$expectedProductBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedProductBaseSettingsSha256 =
    '84d16f8e901edfd2b43253ca00010eaecaf4986286f205846f34f5ccb612db24'
$expectedAppSettingsSha256 = if ($BuildId -ge 180) {
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
} elseif ($BuildId -ge 175) {
    '70141bfde095ae4429ad07a6c44ebf5f1240502d49bd52c778689e305bb22227'
} elseif ($BuildId -ge 171) {
    '2ef3a37ab25cb15c301c8d0da46a9dca3ea35ebb4c65e90960df34449ab80cd7'
} elseif ($BuildId -ge 170) {
    'eadcf7fe2443e2cc058747e5ff484f187341abbb0d741895507e7561413d450d'
} elseif ($BuildId -ge 164) {
    'd86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f'
} elseif ($BuildId -ge 163) {
    '05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585'
} else {
    $expectedProductBaseSettingsSha256
}
$expectedProductBaseArtifactVolume =
    'bb10browser-2444-artifacts-e3-pgo-use-r4'
$expectedDepsVolume =
    'bb10browser-2444-deps-e1-integrated-r3'
$expectedProductBaseBarSha256 = if ($BuildFlavor -eq 'Debug') {
    'cf1df77c1735f033b820cade04486302be22cbc9f06dee97a07b308688f5a489'
} else {
    '62fef73e7602816bdc76b08a8ad3ca13bd5aa3da2e11a9298ba3a35b458d3b0f'
}
$expectedE5ArtifactVolume =
    'bb10browser-2444-artifacts-e5-consolidated-r2'
$expectedE5Profile = 'bb10browser-2444-e5-consolidated-r1'
$expectedE5SourceEngineSha256 =
    '006ad1ea557e2d007a8d98304528ff1c50fbbd95f8c66b32dba17f0c297b4a01'
$expectedE5StagedEngineSha256 =
    'e433ac2bfdb9288610160e756ba196ce7ae8f7a5b4369557e9105267e3f0f10a'
$expectedE5VolumeLabels = [ordered]@{
    'bb10browser.canonical-promotion-allowed' = 'false'
    'bb10browser.clone-mode' = 'fresh-empty'
    'bb10browser.image-id' = $expectedImageId
    'bb10browser.invocation' = '6a3cf3df37f4431dbe44444895506a24'
    'bb10browser.parent' = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
    'bb10browser.parent-label-sha256' =
        '33a1c2cfa30d4a6f72a4e9924aeae93dc8cdde0a84a174e2b1bf1218a6375859'
    'bb10browser.profile' = $expectedE5Profile
    'bb10browser.role' = 'artifacts'
    'bb10browser.run' = 'e5-consolidated-r2'
    'bb10browser.scope' = 'wpe2444-e5-consolidated'
    'bb10browser.stage' = 'e5-consolidated'
    'bb10browser.tool-archive-sha256' =
        'd22a7e82ed0adeca921d3e5bbf11f10ab98b0bc2de6b53059e62b43bf7941821'
    'bb10browser.tool-bundle-sha256' =
        'b8e3eb6b12498e67580fd053c61f144e47c690a037927637fbd6969f29cd63b6'
    'bb10browser.tool-git-head' =
        'a4a876a55d732063961ae4d876141767adf1e78d'
    'bb10browser.tool-tree' =
        '4aa75c7bd9358828ab0ecb918ae7194054f8efcd'
    'bb10browser.volume-owner' = '4bce17b2248c4066a573724d403d0a62'
    'bb10browser.write-complete' = 'completion-marker-required'
}
$evidenceNames = @(
    'E5_CONSOLIDATED_ARTIFACT_GATE.txt',
    'E5_CONSOLIDATED_BUILD_GRAPH_CONTRACT.txt',
    'E5_CONSOLIDATED_BUILD_MANIFEST.txt',
    'E5_CONSOLIDATED_CHANGED_TU_CONTRACT.txt',
    'E5_CONSOLIDATED_COMPLETE.sha256',
    'E5_CONSOLIDATED_COMPLETE.txt',
    'E5_CONSOLIDATED_INSTALL_INVENTORY.txt',
    'E5_CONSOLIDATED_SOURCE_DELTA.txt',
    'WORKER_MICROTASK_BUDGET_V2_BUILD_MANIFEST.txt',
    'e5-committed-tools.tar',
    'e5-consolidated-build.log'
)
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'

if (-not $contractFinalized) {
    throw (
        'B161 E5 packaging contract is not finalized. Pin the immutable E5 ' +
        'artifact volume, profile, labels, evidence files, and source/staged ' +
        'engine hashes before use.'
    )
}
if ($BuildId -notin @(161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190)) {
    throw 'The consolidated E5 candidate supports BuildId 161 through 190 only.'
}
$candidatePackageProfile = "b$BuildId-e5-consolidated-r1"
if ($E5ArtifactVolume -cne $expectedE5ArtifactVolume) {
    throw "Unexpected E5 artifact volume: $E5ArtifactVolume"
}

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
if ([string]::IsNullOrWhiteSpace($ProductBaseBarRel)) {
    $ProductBaseBarRel =
        "BB10Browser44-WPE2444-B160-E3-StyleDnsAB-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($ProductBaseProvenanceRel)) {
    $ProductBaseProvenanceRel = "$ProductBaseBarRel.provenance.json"
}
if ([string]::IsNullOrWhiteSpace($AppBaseBarRel)) {
    $AppBaseBarRel =
        "BB10Browser44-WPE2444-B$BuildId-E5Consolidated-E3AppBase-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar =
        "BB10Browser44-WPE2444-B$BuildId-E5Consolidated-$BuildFlavor-Rooted.bar"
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
$productBaseBar = Join-Path $root $ProductBaseBarRel
$productBaseProvenancePath =
    Join-Path $root $ProductBaseProvenanceRel
$appBaseBar = Join-Path $root $AppBaseBarRel
$appBaseProvenancePath = "$appBaseBar.provenance.json"
$descriptorName = ".descriptor-$safeOutput-$stamp.xml"
$descriptorPath = Join-Path $root $descriptorName
$descriptorEntry = "native/$descriptorName"
if ([string]::IsNullOrWhiteSpace($AppBaseRuntimeVolume)) {
    $AppBaseRuntimeVolume = (
        "bb10browser44-runtime-b$BuildId-e5-appbase-" +
        "$($BuildFlavor.ToLowerInvariant())-$stamp"
    )
}
if ([string]::IsNullOrWhiteSpace($ContainerName)) {
    $ContainerName = (
        "bb10browser44-e5-b$BuildId-" +
        "$($BuildFlavor.ToLowerInvariant())-$stamp"
    )
}
foreach ($safeDockerName in @($AppBaseRuntimeVolume, $ContainerName)) {
    if ($safeDockerName -cnotmatch
            '^[a-z0-9][a-z0-9_.-]{0,127}$') {
        throw "Unsafe B161 Docker object name: $safeDockerName"
    }
}

foreach ($requiredPath in @(
    $productBaseBar,
    $productBaseProvenancePath,
    $docker
)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "Required B161 packaging input is missing: $requiredPath"
    }
}
foreach ($newPath in @(
    $appBaseBar,
    $appBaseProvenancePath,
    $barPath,
    "$barPath.provenance.json",
    $staging,
    $descriptorPath
)) {
    if (Test-Path -LiteralPath $newPath) {
        throw "B161 packaging output already exists: $newPath"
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
        [string]$Name,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property -or
            [string]::IsNullOrWhiteSpace("$($property.Value)")) {
        throw "$Context provenance field is missing: $Name"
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
        throw "B161 app-base PACKAGE_INPUTS key is missing or duplicated: $Key"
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
            throw "B161 E5 PACKAGE_INPUTS key already exists: $Key"
        }
    }
    $Lines.Add("$Key=$Value")
}

$trackedChanges =
    & git -C $root status --porcelain '--untracked-files=no'
if ($LASTEXITCODE -ne 0 -or $trackedChanges.Count -gt 0) {
    throw 'B161 packaging requires a clean tracked app worktree'
}
$appCommit = (& git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or
        $appCommit -cnotmatch '^[0-9a-f]{40}$') {
    throw 'Could not pin the B161 app commit'
}

$productBaseProvenance =
    Get-Content -Raw -LiteralPath $productBaseProvenancePath |
        ConvertFrom-Json
$productBaseAppCommit = (
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'app_commit' -Context 'B160 product base')"
).ToLowerInvariant()
$productBaseBarSha256 = (
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'bar_sha256' -Context 'B160 product base')"
).ToLowerInvariant()
$productBaseEngineSha256 = (
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'engine_sha256' -Context 'B160 product base')"
).ToLowerInvariant()
$productBaseSettingsSha256 = (
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'settings_sha256' -Context 'B160 product base')"
).ToLowerInvariant()
$productBaseEntrySha256 = (
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'entry_sha256' -Context 'B160 product base')"
).ToLowerInvariant()
$productBaseStaging = [IO.Path]::GetFullPath(
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'staging_dir' -Context 'B160 product base')")
$productBaseDescriptorName =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'package_descriptor_name' -Context 'B160 product base')"
$productBaseDescriptorEntry =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'package_descriptor_entry' -Context 'B160 product base')"
$productBaseBuildId = [int](
    Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'build_id' -Context 'B160 product base')
$productBaseFlavor =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'build_flavor' -Context 'B160 product base')"
$productBaseProfile =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'package_profile' -Context 'B160 product base')"
$productBaseArtifactVolume =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'artifact_volume' -Context 'B160 product base')"
$productBaseDepsVolume =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'deps_volume' -Context 'B160 product base')"
$productBaseImageId =
    "$(Get-RequiredProperty -Object $productBaseProvenance `
        -Name 'container_image_id' -Context 'B160 product base')"
if (-not $productBaseStaging.StartsWith(
        "$root\",
        [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $productBaseStaging `
            -PathType Container)) {
    throw 'B160 product-base staging is missing or escapes the app root'
}
if ($productBaseAppCommit -cne $expectedProductBaseAppCommit -or
        $productBaseBarSha256 -cne $expectedProductBaseBarSha256 -or
        $productBaseBarSha256 -cne
            (Get-LowerSha256 -Path $productBaseBar) -or
        $productBaseEngineSha256 -cne
            $expectedProductBaseEngineSha256 -or
        $productBaseSettingsSha256 -cne
            $expectedProductBaseSettingsSha256 -or
        $productBaseBuildId -ne 160 -or
        $productBaseFlavor -cne $BuildFlavor -or
        $productBaseProfile -cne 'b160-e3-pgo-use-r4' -or
        $productBaseArtifactVolume -cne
            $expectedProductBaseArtifactVolume -or
        $productBaseDepsVolume -cne $expectedDepsVolume -or
        $productBaseImageId -cne $expectedImageId -or
        $productBaseDescriptorEntry -cne
            "native/$productBaseDescriptorName") {
    throw 'B160 product-base provenance does not match the pinned contract'
}
foreach ($productBaseFile in @(
    [pscustomobject]@{
        path = Join-Path $productBaseStaging `
            'lib\libWPEWebKit-2.0.so.1'
        sha256 = $productBaseEngineSha256
    },
    [pscustomobject]@{
        path = Join-Path $productBaseStaging 'data\settings.conf'
        sha256 = $productBaseSettingsSha256
    },
    [pscustomobject]@{
        path = Join-Path $productBaseStaging 'BB10Browser44'
        sha256 = $productBaseEntrySha256
    }
)) {
    if (-not (Test-Path -LiteralPath $productBaseFile.path `
                -PathType Leaf) -or
            (Get-LowerSha256 -Path $productBaseFile.path) -cne
                $productBaseFile.sha256) {
        throw "B160 product-base staging hash mismatch: $($productBaseFile.path)"
    }
}

$productAuditArgs = @{
    'BarRel' = $ProductBaseBarRel
    'StagingDir' = $productBaseStaging
    'ExpectedBuildId' = 160
    'ExpectedFlavor' = $BuildFlavor
    'RequireScrollPriorityV12' = $true
    'RequireQnxInteractiveQoSV13' = $true
    'RequireKineticRecoveryV14' = $true
    'RequireIdleCompositorV15' = $true
    'RequireKineticProgressV16' = $true
    'RequireInputPriorityV17' = $true
    'RequireMotionIsolationV18' = $true
    'RequireScrollQueueV19' = $true
    'RequireInputGateV20' = $true
    'RequireWorkerMicrotaskFairnessV1' = $true
    'RequireQnxMessagePortDispatchV1' = $true
    'RequireQnxShortDigestV1' = $true
    'RequireQnxFlatShmCacheV1' = $true
    'RequireQnxArmJitGateV1' = $true
    'RequireQnxLaunchFailureV1' = $true
    'RequireQnxSoftfpJitAbiV1' = $true
    'RequireE3PgoUse' = $true
}
& (Join-Path $PSScriptRoot 'Audit-WPE2444Bar.ps1') @productAuditArgs
if ($LASTEXITCODE -ne 0) {
    throw 'Pinned B160 product base failed its standard audit'
}

# This full standard build is required: it compiles the current main.c and
# packages the current committed settings/assets. A direct B160 byte overlay
# cannot satisfy that contract.
$appBaseBuildArgs = @{
    'OutputBar' = $AppBaseBarRel
    'ArtifactVolume' = $expectedProductBaseArtifactVolume
    'DepsVolume' = $expectedDepsVolume
    'RuntimeVolume' = $AppBaseRuntimeVolume
    'BuildId' = $BuildId
    'BuildFlavor' = $BuildFlavor
    'RequireE3PgoUse' = $true
}
& (Join-Path $PSScriptRoot 'Build-WPE2444Bar.ps1') @appBaseBuildArgs
if ($LASTEXITCODE -ne 0) {
    throw 'B161 current-app E3 base build failed'
}
if (-not (Test-Path -LiteralPath $appBaseBar -PathType Leaf) -or
        -not (Test-Path -LiteralPath $appBaseProvenancePath `
            -PathType Leaf)) {
    throw 'B161 current-app E3 base did not produce its BAR and provenance'
}

$appBaseProvenance =
    Get-Content -Raw -LiteralPath $appBaseProvenancePath |
        ConvertFrom-Json
$appBaseAppCommit = (
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'app_commit' -Context 'B161 app base')"
).ToLowerInvariant()
$appBaseBarSha256 = (
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'bar_sha256' -Context 'B161 app base')"
).ToLowerInvariant()
$appBaseEngineSha256 = (
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'engine_sha256' -Context 'B161 app base')"
).ToLowerInvariant()
$appBaseSettingsSha256 = (
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'settings_sha256' -Context 'B161 app base')"
).ToLowerInvariant()
$appBaseEntrySha256 = (
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'entry_sha256' -Context 'B161 app base')"
).ToLowerInvariant()
$appBaseStaging = [IO.Path]::GetFullPath(
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'staging_dir' -Context 'B161 app base')")
$appBaseDescriptorName =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'package_descriptor_name' -Context 'B161 app base')"
$appBaseDescriptorEntry =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'package_descriptor_entry' -Context 'B161 app base')"
$appBaseProfile =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'package_profile' -Context 'B161 app base')"
$appBaseBuildId = [int](
    Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'build_id' -Context 'B161 app base')
$appBaseFlavor =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'build_flavor' -Context 'B161 app base')"
$appBaseDiagnosticProfile =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'diagnostic_profile' -Context 'B161 app base')"
$appBaseArtifactVolume =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'artifact_volume' -Context 'B161 app base')"
$appBaseDepsVolume =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'deps_volume' -Context 'B161 app base')"
$appBaseImageId =
    "$(Get-RequiredProperty -Object $appBaseProvenance `
        -Name 'container_image_id' -Context 'B161 app base')"
$expectedDiagnosticProfile = if ($BuildFlavor -eq 'Debug') {
    'debug-opt-in'
} else {
    'release-off'
}
if (-not $appBaseStaging.StartsWith(
        "$root\",
        [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $appBaseStaging `
            -PathType Container)) {
    throw 'B161 app-base staging is missing or escapes the app root'
}
if ($appBaseAppCommit -cne $appCommit -or
        $appBaseBarSha256 -cne (Get-LowerSha256 -Path $appBaseBar) -or
        $appBaseEngineSha256 -cne $expectedProductBaseEngineSha256 -or
        $appBaseSettingsSha256 -cne $expectedAppSettingsSha256 -or
        $appBaseProfile -cne "b$BuildId-e3-pgo-use-r4" -or
        $appBaseBuildId -ne $BuildId -or
        $appBaseFlavor -cne $BuildFlavor -or
        $appBaseDiagnosticProfile -cne $expectedDiagnosticProfile -or
        $appBaseArtifactVolume -cne $expectedProductBaseArtifactVolume -or
        $appBaseDepsVolume -cne $expectedDepsVolume -or
        $appBaseImageId -cne $expectedImageId -or
        $appBaseDescriptorEntry -cne "native/$appBaseDescriptorName") {
    throw 'B161 current-app E3 base provenance is inconsistent'
}
foreach ($appBaseFile in @(
    [pscustomobject]@{
        path = Join-Path $appBaseStaging `
            'lib\libWPEWebKit-2.0.so.1'
        sha256 = $appBaseEngineSha256
    },
    [pscustomobject]@{
        path = Join-Path $appBaseStaging 'data\settings.conf'
        sha256 = $appBaseSettingsSha256
    },
    [pscustomobject]@{
        path = Join-Path $appBaseStaging 'BB10Browser44'
        sha256 = $appBaseEntrySha256
    }
)) {
    if (-not (Test-Path -LiteralPath $appBaseFile.path -PathType Leaf) -or
            (Get-LowerSha256 -Path $appBaseFile.path) -cne
                $appBaseFile.sha256) {
        throw "B161 app-base staging hash mismatch: $($appBaseFile.path)"
    }
}
if ($appBaseEntrySha256 -ceq
        (Get-LowerSha256 -Path (
            Join-Path $productBaseStaging 'BB10Browser44'))) {
    throw 'B161 current-app E3 base reused the old B160 executable'
}

$appBaseAuditArgs = @{
    'BarRel' = $AppBaseBarRel
    'StagingDir' = $appBaseStaging
    'ExpectedBuildId' = $BuildId
    'ExpectedFlavor' = $BuildFlavor
    'RequireScrollPriorityV12' = $true
    'RequireQnxInteractiveQoSV13' = $true
    'RequireKineticRecoveryV14' = $true
    'RequireIdleCompositorV15' = $true
    'RequireKineticProgressV16' = $true
    'RequireInputPriorityV17' = $true
    'RequireMotionIsolationV18' = $true
    'RequireScrollQueueV19' = $true
    'RequireInputGateV20' = $true
    'RequireWorkerMicrotaskFairnessV1' = $true
    'RequireQnxMessagePortDispatchV1' = $true
    'RequireQnxShortDigestV1' = $true
    'RequireQnxFlatShmCacheV1' = $true
    'RequireQnxArmJitGateV1' = $true
    'RequireQnxLaunchFailureV1' = $true
    'RequireQnxSoftfpJitAbiV1' = $true
    'RequireE3PgoUse' = $true
}
& (Join-Path $PSScriptRoot 'Audit-WPE2444Bar.ps1') @appBaseAuditArgs
if ($LASTEXITCODE -ne 0) {
    throw 'B161 current-app E3 base failed its repeated standard audit'
}

$actualImageRows = @(
    & $docker image inspect --format '{{.Id}}' $expectedImageId
)
if ($LASTEXITCODE -ne 0 -or
        $actualImageRows.Count -ne 1 -or
        "$($actualImageRows[0])".Trim() -cne $expectedImageId) {
    throw 'Pinned B161 Docker image is missing or changed'
}
$volumeNames = @(& $docker volume ls --format '{{.Name}}')
foreach ($requiredVolume in @(
    $toolchainVolume,
    $E5ArtifactVolume
)) {
    if ($requiredVolume -notin $volumeNames) {
        throw "Required B161 E5 volume is missing: $requiredVolume"
    }
}
$volumeInspection = @(
    & $docker volume inspect $E5ArtifactVolume | ConvertFrom-Json
)
if ($LASTEXITCODE -ne 0 -or $volumeInspection.Count -ne 1) {
    throw 'Could not inspect the pinned B161 E5 artifact volume'
}
$volumeLabels = $volumeInspection[0].Labels.PSObject.Properties
foreach ($expectedLabel in $expectedE5VolumeLabels.GetEnumerator()) {
    $actualLabel = $volumeLabels[$expectedLabel.Key]
    if ($null -eq $actualLabel -or
            "$($actualLabel.Value)" -cne
                "$($expectedLabel.Value)") {
        throw "B161 E5 artifact volume label mismatch: $($expectedLabel.Key)"
    }
}

$containerId = ''
$packaged = $false
try {
    Copy-Item -LiteralPath $appBaseStaging `
        -Destination $staging -Recurse
    if (-not (Test-Path -LiteralPath $staging -PathType Container)) {
        throw 'Could not clone the audited B161 app-base staging tree'
    }

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $appBaseArchive = [IO.Compression.ZipFile]::OpenRead($appBaseBar)
    try {
        $descriptorEntries = @($appBaseArchive.Entries | Where-Object {
                $_.FullName -ceq $appBaseDescriptorEntry
            })
        if ($descriptorEntries.Count -ne 1) {
            throw 'B161 app-base BAR does not contain its package descriptor'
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
        $appBaseArchive.Dispose()
    }
    $appBaseStagingLeaf = Split-Path $appBaseStaging -Leaf
    if ([regex]::Matches(
            $descriptorText,
            [regex]::Escape($appBaseStagingLeaf)).Count -lt 1) {
        throw 'B161 app-base descriptor does not reference its staging tree'
    }
    $descriptorText = $descriptorText.Replace(
        $appBaseStagingLeaf,
        $stagingLeaf)
    if ($descriptorText.Contains($appBaseStagingLeaf)) {
        throw 'B161 app-base staging reference remains in the E5 descriptor'
    }
    [IO.File]::WriteAllText(
        $descriptorPath,
        $descriptorText,
        [Text.UTF8Encoding]::new($false))

    $requiredEvidenceChecks = @(
        $evidenceNames | ForEach-Object {
            "test -s /artifacts/bootstrap/$_"
        }
    ) -join "`n"
    $overlayProgram = @"
set -euo pipefail
export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64
source=/artifacts/bootstrap/install/lib/libWPEWebKit-2.0.so.1.3.5
candidate=/tmp/libWPEWebKit-2.0.so.1
test -s "`$source"
$requiredEvidenceChecks
source_sha=`$(sha256sum "`$source" | awk '{print `$1}')
test "`$source_sha" = $expectedE5SourceEngineSha256
cp "`$source" "`$candidate"
/toolchain/qnx800/bin/arm-blackberry-qnx8eabi-strip --strip-unneeded "`$candidate"
candidate_sha=`$(sha256sum "`$candidate" | awk '{print `$1}')
test "`$candidate_sha" = $expectedE5StagedEngineSha256
echo "E5_OVERLAY_ENGINE_OK source_sha256=`$source_sha staged_sha256=`$candidate_sha"
"@
    $normalizedProgram =
        $overlayProgram.Replace("`r`n", "`n").Replace("`r", "`n")
    $encodedProgram = [Convert]::ToBase64String(
        [Text.Encoding]::UTF8.GetBytes($normalizedProgram))
    $containerProgram = "echo $encodedProgram|base64 -d|bash"
    $containerId = (
        & $docker create --name $ContainerName --network none `
            --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
            --mount "type=volume,src=$E5ArtifactVolume,dst=/artifacts,readonly" `
            $expectedImageId bash -lc $containerProgram
    ).Trim()
    if ($LASTEXITCODE -ne 0 -or
            $containerId -cnotmatch '^[0-9a-f]{64}$') {
        throw 'Could not create the isolated B161 E5 overlay container'
    }
    $mountTypes = @(
        & $docker inspect --format `
            '{{range .Mounts}}{{println .Type}}{{end}}' $containerId
    )
    if ($LASTEXITCODE -ne 0 -or $mountTypes -contains 'bind') {
        throw 'B161 E5 overlay container has an invalid bind mount'
    }
    & $docker start --attach $containerId
    if ($LASTEXITCODE -ne 0) {
        throw 'B161 E5 overlay engine preparation failed'
    }
    $stagedEngine =
        Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
    & $docker cp `
        "${containerId}:/tmp/libWPEWebKit-2.0.so.1" `
        $stagedEngine
    if ($LASTEXITCODE -ne 0 -or
            (Get-LowerSha256 -Path $stagedEngine) -cne
                $expectedE5StagedEngineSha256) {
        throw 'Could not stage the exact stripped B161 E5 engine'
    }

    $evidenceRoot = Join-Path $staging `
        'lib\build-provenance\e5-consolidated'
    New-Item -ItemType Directory -Path $evidenceRoot | Out-Null
    foreach ($evidenceName in $evidenceNames) {
        & $docker cp `
            "${containerId}:/artifacts/bootstrap/$evidenceName" `
            (Join-Path $evidenceRoot $evidenceName)
        if ($LASTEXITCODE -ne 0 -or
                -not (Test-Path -LiteralPath `
                    (Join-Path $evidenceRoot $evidenceName) `
                    -PathType Leaf)) {
            throw "Could not stage B161 E5 evidence: $evidenceName"
        }
    }

    $buildManifestSha256 = Get-LowerSha256 -Path (
        Join-Path $evidenceRoot 'E5_CONSOLIDATED_BUILD_MANIFEST.txt')
    $artifactGateSha256 = Get-LowerSha256 -Path (
        Join-Path $evidenceRoot 'E5_CONSOLIDATED_ARTIFACT_GATE.txt')
    $packageInputsPath = Join-Path $staging `
        'lib\build-provenance\PACKAGE_INPUTS.txt'
    $packageLines = [Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $packageInputsPath) {
        $packageLines.Add("$line")
    }
    Set-ExactPackageRow -Lines $packageLines `
        -Key 'package_profile' `
        -Value $candidatePackageProfile
    Set-ExactPackageRow -Lines $packageLines `
        -Key 'package_descriptor_name' `
        -Value $descriptorName
    Set-ExactPackageRow -Lines $packageLines `
        -Key 'package_descriptor_entry' `
        -Value $descriptorEntry
    foreach ($overlayRow in @(
        [pscustomobject]@{
            key = 'product_base_bar_sha256'
            value = $productBaseBarSha256
        },
        [pscustomobject]@{
            key = 'product_base_app_commit'
            value = $expectedProductBaseAppCommit
        },
        [pscustomobject]@{
            key = 'product_base_engine_sha256'
            value = $expectedProductBaseEngineSha256
        },
        [pscustomobject]@{
            key = 'app_base_bar_sha256'
            value = $appBaseBarSha256
        },
        [pscustomobject]@{
            key = 'app_base_entry_sha256'
            value = $appBaseEntrySha256
        },
        [pscustomobject]@{
            key = 'app_base_settings_sha256'
            value = $appBaseSettingsSha256
        },
        [pscustomobject]@{
            key = 'app_base_artifact_volume'
            value = $expectedProductBaseArtifactVolume
        },
        [pscustomobject]@{
            key = 'app_base_deps_volume'
            value = $expectedDepsVolume
        },
        [pscustomobject]@{
            key = 'e5_consolidated_overlay'
            value = 'on'
        },
        [pscustomobject]@{
            key = 'e5_consolidated_default'
            value = 'off'
        },
        [pscustomobject]@{
            key = 'fcp_image_admission_default'
            value = 'off'
        },
        [pscustomobject]@{
            key = 'worker_microtask_budget_v2_default'
            value = '0'
        },
        [pscustomobject]@{
            key = 'keyboard_native_metrics_default'
            value = 'off'
        },
        [pscustomobject]@{
            key = 'e5_profile'
            value = $expectedE5Profile
        },
        [pscustomobject]@{
            key = 'e5_artifact_volume'
            value = $E5ArtifactVolume
        },
        [pscustomobject]@{
            key = 'e5_source_engine_sha256'
            value = $expectedE5SourceEngineSha256
        },
        [pscustomobject]@{
            key = 'e5_staged_engine_sha256'
            value = $expectedE5StagedEngineSha256
        },
        [pscustomobject]@{
            key = 'e5_build_manifest_sha256'
            value = $buildManifestSha256
        },
        [pscustomobject]@{
            key = 'e5_artifact_gate_sha256'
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
            throw 'B161 E5 BAR packaging failed'
        }
    }
    finally {
        Pop-Location
    }

    & (Join-Path $PSScriptRoot `
        'Audit-WPE2444E5ConsolidatedBar.ps1') `
        -BarRel $OutputBar `
        -StagingDir $staging `
        -ProductBaseStagingDir $productBaseStaging `
        -AppBaseStagingDir $appBaseStaging `
        -DescriptorPath $descriptorPath `
        -ExpectedBuildId $BuildId `
        -ExpectedFlavor $BuildFlavor `
        -ExpectedAppCommit $appCommit `
        -ExpectedProductBaseBarSha256 $productBaseBarSha256 `
        -ExpectedAppBaseBarSha256 $appBaseBarSha256 `
        -ExpectedEntrySha256 $appBaseEntrySha256 `
        -ExpectedSettingsSha256 $appBaseSettingsSha256
    if ($LASTEXITCODE -ne 0) {
        throw 'B161 E5 BAR audit failed'
    }

    $barSha256 = Get-LowerSha256 -Path $barPath
    $provenance = [pscustomobject][ordered]@{
        schema = 'wpe2444-e5-consolidated-bar-v1'
        status = 'pass'
        app_commit = $appCommit
        overlay_tool_commit = $appCommit
        build_id = $BuildId
        build_flavor = $BuildFlavor
        diagnostic_profile = if ($BuildFlavor -eq 'Debug') {
            'debug-opt-in'
        } else {
            'release-off'
        }
        package_profile = $candidatePackageProfile
        bar_sha256 = $barSha256
        entry_sha256 = $appBaseEntrySha256
        settings_sha256 = $appBaseSettingsSha256
        engine_sha256 = $expectedE5StagedEngineSha256
        e5_source_engine_sha256 = $expectedE5SourceEngineSha256
        e5_artifact_volume = $E5ArtifactVolume
        e5_profile = $expectedE5Profile
        e5_build_manifest_sha256 = $buildManifestSha256
        e5_artifact_gate_sha256 = $artifactGateSha256
        e5_default = 'off'
        product_base_bar = $ProductBaseBarRel
        product_base_bar_sha256 = $productBaseBarSha256
        product_base_app_commit = $expectedProductBaseAppCommit
        product_base_staging_dir = $productBaseStaging
        product_base_engine_sha256 = $expectedProductBaseEngineSha256
        app_base_bar = $AppBaseBarRel
        app_base_bar_sha256 = $appBaseBarSha256
        app_base_staging_dir = $appBaseStaging
        app_base_entry_sha256 = $appBaseEntrySha256
        app_base_settings_sha256 = $appBaseSettingsSha256
        app_base_artifact_volume = $expectedProductBaseArtifactVolume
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
        'E5_CONSOLIDATED_BAR_BUILD_OK ' +
        "flavor=$BuildFlavor build_id=$BuildId " +
        "bar_sha256=$barSha256 " +
        "entry_sha256=$appBaseEntrySha256 " +
        "engine_sha256=$expectedE5StagedEngineSha256"
    )
    Write-Output "BAR=$barPath"
    Write-Output "PROVENANCE=$barPath.provenance.json"
    Write-Output "APP_BASE_BAR=$appBaseBar"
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
            'B161 E5 packaging did not complete; diagnostic staging and ' +
            'the separately audited app-base package were retained.'
        )
    }
}
