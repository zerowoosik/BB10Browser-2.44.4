param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E23',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$SkipAppBaseBuild,
    [ValidateRange(235, 65535)]
    [int]$PackageBuildId = 235,
    [ValidatePattern('^[0-9a-f]{40}$')]
    [string]$PinnedAppCommit =
        '897c2134caaf89bed136cb05de274fc065f452cb'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$buildId = $PackageBuildId
$expectedAppCommit = $PinnedAppCommit
$buildLabel = "B$buildId"
$buildSlug = "b$buildId"
$settingsSha256 =
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
$settingsBytes = [long]4767
$artifactVolume =
    'bb10browser-2444-artifacts-e26-qnx-native-underlay-r1'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$engineManifestName =
    'E26_QNX_NATIVE_UNDERLAY_R1_ENGINE_MANIFEST.txt'
$engineCompleteName =
    'E26_QNX_NATIVE_UNDERLAY_R1_COMPLETE.sha256'

$b233Inputs = @{
    Debug = [pscustomobject]@{
        Bar = 'BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-Debug-Rooted.bar'
        BarSha =
            '443656f8ee9ae1fb222513f3274264ab98c14a92e84b4095af0b2fb555fcd265'
        EntrySha =
            'b63858945edafb5348ac9cc099ebd9eedd16f45758befe026e597b197d42838d'
        StagedEngineSha =
            '84e38e7812ba8858a255b55a2a6d050b6e72e7ea9f87ff813332ca92053069c4'
        BackendSha =
            'a4bfa60263838843c856c2e8a7175f8b31f8106a24c899298c2870ab42b418f8'
    }
    Release = [pscustomobject]@{
        Bar = 'BB10Browser44-WPE2444-B233-E24OpenMaxHeartbeatR9-Release-Rooted.bar'
        BarSha =
            '95ab94c8b5a76ab2aee765b36a793134f714526e171a7e0af037482bd5ce4f3c'
        EntrySha =
            'd039cf32193f8b103e23d63b7e3f333017f1c8d74b03d286a9a87d9eac42f6b2'
        StagedEngineSha =
            '84e38e7812ba8858a255b55a2a6d050b6e72e7ea9f87ff813332ca92053069c4'
        BackendSha =
            'a4bfa60263838843c856c2e8a7175f8b31f8106a24c899298c2870ab42b418f8'
    }
}

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Get-RequiredProperty {
    param(
        [Parameter(Mandatory = $true)][object]$Object,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $property = $Object.PSObject.Properties[$Name]
    if ($null -eq $property -or
            [string]::IsNullOrWhiteSpace([string]$property.Value)) {
        throw "Required provenance field is missing: $Name"
    }
    return $property.Value
}

function Assert-AsciiMarkers {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string[]]$Patterns
    )
    $text = [Text.Encoding]::ASCII.GetString(
        [IO.File]::ReadAllBytes($Path))
    foreach ($pattern in $Patterns) {
        if ($text.IndexOf($pattern,
                [StringComparison]::Ordinal) -lt 0) {
            throw (
                'Required marker is missing from ' + $Path + ': ' + $pattern)
        }
    }
}

function Set-ExactManifestRow {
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
        throw "Manifest row is missing or duplicated: $Key"
    }
    $Lines[$indexes[0]] = "$Key=$Value"
}

function Add-UniqueManifestRow {
    param(
        [Parameter(Mandatory = $true)]
        [Collections.Generic.List[string]]$Lines,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Value
    )
    foreach ($line in $Lines) {
        if ($line.StartsWith("$Key=", [StringComparison]::Ordinal)) {
            throw "Manifest row already exists: $Key"
        }
    }
    $Lines.Add("$Key=$Value")
}

function Get-ZipEntryBytes {
    param(
        [Parameter(Mandatory = $true)]
        [IO.Compression.ZipArchive]$Archive,
        [Parameter(Mandatory = $true)][string]$Name
    )
    $matches = @($Archive.Entries | Where-Object {
        $_.FullName -ceq $Name
    })
    if ($matches.Count -ne 1) {
        throw "BAR entry is missing or duplicated: $Name"
    }
    $stream = $matches[0].Open()
    $memory = [IO.MemoryStream]::new()
    try {
        $stream.CopyTo($memory)
        return ,$memory.ToArray()
    }
    finally {
        $memory.Dispose()
        $stream.Dispose()
    }
}

function Get-BytesSha256 {
    param([Parameter(Mandatory = $true)][byte[]]$Bytes)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString(
            $hasher.ComputeHash($Bytes))).Replace(
                '-', '').ToLowerInvariant()
    }
    finally {
        $hasher.Dispose()
    }
}

function Copy-AppFiles {
    param(
        [Parameter(Mandatory = $true)][string]$AppBaseStaging,
        [Parameter(Mandatory = $true)][string]$Staging
    )
    foreach ($relative in @(
        'BB10Browser44',
        'data\settings.conf',
        'lib\libWPEBackend-bb10.so',
        'icon-debug.png',
        'icon-release.png'
    )) {
        $source = Join-Path $AppBaseStaging $relative
        $destination = Join-Path $Staging $relative
        if (-not (Test-Path -LiteralPath $source -PathType Leaf) -or
                -not (Test-Path -LiteralPath $destination -PathType Leaf)) {
            throw "App overlay path is missing: $relative"
        }
        Copy-Item -Force -LiteralPath $source -Destination $destination
    }
    foreach ($directoryName in @('assets', 'licenses')) {
        $sourceDirectory = Join-Path $AppBaseStaging $directoryName
        $destinationDirectory = Join-Path $Staging $directoryName
        $appFiles = @(Get-ChildItem -LiteralPath $sourceDirectory -File -Force)
        foreach ($file in $appFiles) {
            Copy-Item -Force -LiteralPath $file.FullName -Destination (
                Join-Path $destinationDirectory $file.Name)
        }
    }
}

function Export-E26Artifacts {
    param(
        [Parameter(Mandatory = $true)][string]$ExportRoot,
        [Parameter(Mandatory = $true)][string]$ContainerName
    )
    $program = @'
set -euo pipefail
export LD_LIBRARY_PATH=/toolchain/qnx800/x86_64-linux/arm-blackberry-qnx8eabi/lib64
export PATH=/toolchain/qnx800/bin:$PATH
abi=arm-blackberry-qnx8eabi
root=/artifacts/bootstrap
out=/e26-export
engine=$root/install/lib/libWPEWebKit-2.0.so.1.3.5
web=$root/install/libexec/wpe-webkit-2.0/WPEWebProcess
network=$root/install/libexec/wpe-webkit-2.0/WPENetworkProcess
manifest=$root/E26_QNX_NATIVE_UNDERLAY_R1_ENGINE_MANIFEST.txt
complete=$root/E26_QNX_NATIVE_UNDERLAY_R1_COMPLETE.sha256
test -s "$engine"
test -s "$web"
test -s "$network"
test -s "$manifest"
test -s "$complete"
grep -Fxq schema=wpe2444-e26-qnx-native-underlay-engine-r1 "$manifest"
grep -Fxq stage=e26-qnx-native-underlay-r1 "$manifest"
grep -Fxq parent=e24-openmax-heartbeat-r9 "$manifest"
grep -Fxq decoder=mm-renderer-hardware "$manifest"
grep -Fxq composition=screen-native-underlay-rgba-site "$manifest"
grep -Fxq engine_selection_contract=source-hash-and-marker-verified "$manifest"
grep -Fxq html_media_element=webcore-standard "$manifest"
grep -Fxq javascript_playback_bridge=off "$manifest"
grep -Fxq app_overlay=off "$manifest"
grep -Fxq media_source=compiled-on-runtime-setting-off "$manifest"
grep -Fxq codecs=h264-aac-mp3 "$manifest"
grep -Fxq target_max_dimensions=720x720 "$manifest"
grep -Fxq target_fps=30-60 "$manifest"
grep -Fxq status=pass "$manifest"
(cd "$root" && sha256sum -c E26_QNX_NATIVE_UNDERLAY_R1_COMPLETE.sha256)
manifest_engine_sha=$(sed -n 's/^engine_sha256=//p' "$manifest")
test -n "$manifest_engine_sha"
test "$(sha256sum "$engine" | awk '{print $1}')" = "$manifest_engine_sha"
$abi-readelf -d "$engine" > /tmp/e26-engine-dynamic.txt
grep -Fq 'Shared library: [libmmrndclient.so.1]' /tmp/e26-engine-dynamic.txt
grep -Fq 'Shared library: [libstrm.so.1]' /tmp/e26-engine-dynamic.txt
grep -Fq 'Shared library: [libasound.so.2]' /tmp/e26-engine-dynamic.txt
grep -Fq 'Shared library: [libsoup-3.0.so.0]' /tmp/e26-engine-dynamic.txt
! grep -Fq 'Shared library: [libOpenMAXAL.so.1]' /tmp/e26-engine-dynamic.txt
! grep -Fq '(TEXTREL)' /tmp/e26-engine-dynamic.txt
mkdir -p "$out/binaries" "$out/evidence"
cp "$engine" "$out/binaries/libWPEWebKit-2.0.so.1"
cp "$web" "$out/binaries/WPEWebProcess.bin"
cp "$network" "$out/binaries/WPENetworkProcess.bin"
$abi-strip --strip-unneeded \
  "$out/binaries/libWPEWebKit-2.0.so.1" \
  "$out/binaries/WPEWebProcess.bin" \
  "$out/binaries/WPENetworkProcess.bin"
cp "$manifest" "$out/evidence/E26_QNX_NATIVE_UNDERLAY_R1_ENGINE_MANIFEST.txt"
cp "$complete" "$out/evidence/E26_QNX_NATIVE_UNDERLAY_R1_COMPLETE.sha256"
cp /tmp/e26-engine-dynamic.txt "$out/evidence/e26-unstripped-engine-dynamic.txt"
$abi-readelf -d "$out/binaries/libWPEWebKit-2.0.so.1" \
  > "$out/evidence/e26-staged-engine-dynamic.txt"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
(cd "$out" && find . -type f ! -name E26_EXPORT_SHA256.txt -print0 |
  sort -z | xargs -0 sha256sum > E26_EXPORT_SHA256.txt)
echo WPE2444_E26_EXPORT_OK=1
'@
    # Docker's Linux shell must not receive PowerShell's CRLF here-string
    # endings; otherwise `set -euo pipefail` is parsed as `pipefail\r`.
    $programLf = $program.Replace("`r`n", "`n")
    $encoded = [Convert]::ToBase64String(
        [Text.Encoding]::UTF8.GetBytes($programLf))
    $containerId = ''
    try {
        $arguments = @(
            'create',
            '--name', $ContainerName,
            '--network', 'none',
            '--tmpfs', '/tmp:rw,nosuid,nodev,size=268435456',
            '--mount',
                "type=volume,src=$artifactVolume,dst=/artifacts,readonly",
            '--mount',
                "type=volume,src=$toolchainVolume,dst=/toolchain,readonly",
            $image,
            'bash', '-lc',
            "printf %s $encoded|base64 -d|bash"
        )
        $containerId = (& $docker @arguments).Trim()
        if ($LASTEXITCODE -ne 0 -or
                $containerId -cnotmatch '^[0-9a-f]{64}$') {
            throw 'Could not create the isolated E26 export container'
        }
        & $docker start --attach $containerId
        if ($LASTEXITCODE -ne 0) {
            throw 'E26 artifact export failed'
        }
        New-Item -ItemType Directory -Path $ExportRoot | Out-Null
        $copySource = $containerId + ':/e26-export/.'
        & $docker cp $copySource $ExportRoot
        if ($LASTEXITCODE -ne 0) {
            throw 'Could not copy E26 artifacts to the Windows host'
        }
    }
    finally {
        if ($containerId) {
            $running = (& $docker inspect -f '{{.State.Running}}' $containerId 2>$null)
            if ($LASTEXITCODE -eq 0 -and "$running" -ceq 'false') {
                & $docker rm $containerId | Out-Null
            }
        }
    }
}

function Write-RuntimeHashManifest {
    param([Parameter(Mandatory = $true)][string]$Staging)
    $manifestPath = Join-Path $Staging (
        'lib\build-provenance\runtime-windows-sha256.txt')
    $prefix = $Staging.TrimEnd('\') + '\'
    $rows = [Collections.Generic.List[string]]::new()
    $runtimeFiles = @(Get-ChildItem -LiteralPath $Staging -Recurse -File -Force |
        Sort-Object FullName)
    foreach ($file in $runtimeFiles) {
        if ($file.FullName -ceq $manifestPath) {
            continue
        }
        $relative = $file.FullName.Substring($prefix.Length).Replace('\', '/')
        $rows.Add((Get-LowerSha256 $file.FullName) + '  ' + $relative)
    }
    [IO.File]::WriteAllLines(
        $manifestPath, $rows, [Text.Encoding]::ASCII)
}

function Build-AppBase {
    param([Parameter(Mandatory = $true)][string]$Flavor)
    $barRel =
        "BB10Browser44-WPE2444-$buildLabel-E26AppBase-$Flavor-Rooted.bar"
    $barPath = Join-Path $AppRoot $barRel
    $provenancePath = "$barPath.provenance.json"
    if ((Test-Path -LiteralPath $barPath) -xor
            (Test-Path -LiteralPath $provenancePath)) {
        throw "Partial $buildLabel app-base output exists: $Flavor"
    }
    if (-not (Test-Path -LiteralPath $barPath -PathType Leaf)) {
        if ($SkipAppBaseBuild) {
            throw "$buildLabel app-base is missing while SkipAppBaseBuild is set: $Flavor"
        }
        $runtimeVolume =
            "bb10browser-2444-runtime-$buildSlug-e26-app-base-$($Flavor.ToLowerInvariant())"
        $builder = Join-Path $AppRoot (
            'tools\windows\Build-WPE2444Bar.ps1')
        $arguments = @{
            OutputBar = $barRel
            ArtifactVolume = $appBaseArtifactVolume
            DepsVolume = $appBaseDepsVolume
            RuntimeVolume = $runtimeVolume
            BuildId = $buildId
            BuildFlavor = $Flavor
            RequireE3PgoUse = $true
            PinnedAppCommit = $expectedAppCommit
            IntermediateE3AppBase = $true
        }
        # Keep the nested builder's diagnostics visible without allowing its
        # success-stream records to become part of this function's return.
        & $builder @arguments | Out-Host
        if (-not $?) {
            throw "$buildLabel app-base build failed: $Flavor"
        }
    }
    return [pscustomobject]@{
        Bar = $barPath
        Provenance = $provenancePath
    }
}

function Build-FinalBar {
    param(
        [Parameter(Mandatory = $true)][string]$Flavor,
        [Parameter(Mandatory = $true)][object]$AppBase
    )
    $base = $b233Inputs[$Flavor]
    $baseBar = Join-Path $B233Root $base.Bar
    $baseProvenancePath = "$baseBar.provenance.json"
    foreach ($requiredPath in @(
        $baseBar, $baseProvenancePath, $AppBase.Bar,
        $AppBase.Provenance, $docker
    )) {
        if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
            throw "Required $buildLabel package input is missing: $requiredPath"
        }
    }
    if ((Get-LowerSha256 $baseBar) -cne $base.BarSha) {
        throw "B233 $Flavor BAR fingerprint mismatch"
    }

    $baseProvenance =
        Get-Content -Raw -LiteralPath $baseProvenancePath |
            ConvertFrom-Json
    $baseStaging = [IO.Path]::GetFullPath(
        [string](Get-RequiredProperty $baseProvenance 'staging_dir'))
    $baseBuildId = [int](Get-RequiredProperty $baseProvenance 'build_id')
    $baseFlavor = [string](Get-RequiredProperty $baseProvenance 'build_flavor')
    if ($baseBuildId -ne 233 -or
            $baseFlavor -cne $Flavor -or
            -not (Test-Path -LiteralPath $baseStaging -PathType Container)) {
        throw "B233 $Flavor provenance contract mismatch"
    }
    foreach ($check in @(
        [pscustomobject]@{
            Path = Join-Path $baseStaging 'BB10Browser44'
            Sha = $base.EntrySha
        },
        [pscustomobject]@{
            Path = Join-Path $baseStaging (
                'lib\libWPEWebKit-2.0.so.1')
            Sha = $base.StagedEngineSha
        },
        [pscustomobject]@{
            Path = Join-Path $baseStaging (
                'lib\libWPEBackend-bb10.so')
            Sha = $base.BackendSha
        }
    )) {
        if ((Get-LowerSha256 $check.Path) -cne $check.Sha) {
            throw "B233 $Flavor staging fingerprint mismatch: $($check.Path)"
        }
    }

    $appProvenance =
        Get-Content -Raw -LiteralPath $AppBase.Provenance |
            ConvertFrom-Json
    $appStaging = [IO.Path]::GetFullPath(
        [string](Get-RequiredProperty $appProvenance 'staging_dir'))
    $appDescriptorEntry = [string](Get-RequiredProperty $appProvenance (
        'package_descriptor_entry'))
    $appCommit = [string](Get-RequiredProperty $appProvenance 'app_commit')
    $appBuildId = [int](Get-RequiredProperty $appProvenance 'build_id')
    $appFlavor = [string](Get-RequiredProperty $appProvenance 'build_flavor')
    $appSettingsSha = [string](Get-RequiredProperty $appProvenance (
        'settings_sha256'))
    $appSettingsBytes = [long](Get-RequiredProperty $appProvenance (
        'hot_baseline_settings_bytes'))
    $appBarSha = [string](Get-RequiredProperty $appProvenance 'bar_sha256')
    if ($appCommit -cne $expectedAppCommit -or
            $appBuildId -ne $buildId -or
            $appFlavor -cne $Flavor -or
            $appSettingsSha -cne $settingsSha256 -or
            $appSettingsBytes -ne $settingsBytes -or
            (Get-LowerSha256 $AppBase.Bar) -cne
                $appBarSha -or
            -not (Test-Path -LiteralPath $appStaging -PathType Container)) {
        throw "$buildLabel $Flavor app-base provenance contract mismatch"
    }

    $outputRel =
        "BB10Browser44-WPE2444-$buildLabel-E26QnxNativeUnderlayR1-$Flavor-Rooted.bar"
    $outputPath = Join-Path $AppRoot $outputRel
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $safeOutput = [IO.Path]::GetFileNameWithoutExtension($outputRel)
    $stagingLeaf = ".staging-$safeOutput-$stamp"
    $staging = Join-Path $AppRoot $stagingLeaf
    $exportRoot = Join-Path $AppRoot ".e26-export-$safeOutput-$stamp"
    $descriptorName = ".descriptor-$safeOutput-$stamp.xml"
    $descriptorPath = Join-Path $AppRoot $descriptorName
    $descriptorEntry = "native/$descriptorName"
    $containerName =
        "bb10browser44-e26-$buildSlug-$($Flavor.ToLowerInvariant())-$stamp"
    foreach ($newPath in @(
        $outputPath, "$outputPath.provenance.json", $staging,
        $exportRoot, $descriptorPath
    )) {
        if (Test-Path -LiteralPath $newPath) {
            throw "Refusing to overwrite $buildLabel output: $newPath"
        }
    }

    Copy-Item -LiteralPath $baseStaging -Destination $staging -Recurse
    Copy-AppFiles -AppBaseStaging $appStaging -Staging $staging
    if ((Get-LowerSha256 (
            Join-Path $staging 'data\settings.conf')) -cne
            $settingsSha256) {
        throw "$buildLabel $Flavor settings overlay fingerprint mismatch"
    }
    Assert-AsciiMarkers -Path (
        Join-Path $staging 'BB10Browser44') -Patterns @(
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_E26_R1',
        'GATE10_MEDIA_CAPABILITIES video=%d webaudio=%d mediasource=%d backend=%s contract=webcore-standard-e26-r1'
    )
    if ($buildId -ge 237) {
        Assert-AsciiMarkers -Path (
            Join-Path $staging 'BB10Browser44') -Patterns @(
            'GATE10_WEB_AUDIO_SETTINGS enabled=%d source=%s contract=qnx-no-autoaudiosink-safe-default-r1',
            'GATE10_GSTREAMER_RUNTIME enabled=1 mode=qnx-native-fallback plugins=%s scanner=%s registry=%s source=%s contract=autoaudiosink-to-qnxaudiosink-r1'
        )
        $integrationPath = Join-Path $staging 'assets\browser-integration.js'
        if ($buildId -ge 238) {
            Assert-AsciiMarkers -Path $integrationPath -Patterns @(
                'visible-player-slot-native-underlay-e26-r3-safe-paint',
                '#movie_player.playing-mode .ytp-cued-thumbnail-overlay',
                'background-image:none!important;'
            )
            $integrationText = [IO.File]::ReadAllText($integrationPath)
            foreach ($forbiddenB237Style in @(
                'visible-player-slot-native-underlay-e26-r2-flatten',
                'isolation:auto!important;contain:none!important;',
                'opacity:0!important;visibility:hidden!important;'
            )) {
                if ($integrationText.IndexOf(
                        $forbiddenB237Style,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "$buildLabel retains unsafe B237 YouTube style: $forbiddenB237Style"
                }
            }
        } else {
            Assert-AsciiMarkers -Path $integrationPath -Patterns @(
                'visible-player-slot-native-underlay-e26-r2-flatten',
                '#movie_player.playing-mode .ytp-cued-thumbnail-overlay'
            )
        }
    }
    $screenPostDiagnostics = if ($Flavor -ceq 'Debug') {
        $diagnosticMarker = if ($buildId -ge 236) {
            'BB10_QNX_MEDIA_SCREEN_METRICS_R1'
        } else {
            'contract=actual-screen-post-e26-r1'
        }
        Assert-AsciiMarkers -Path (
            Join-Path $staging 'BB10Browser44') -Patterns @(
            $diagnosticMarker
        )
        if ($buildId -ge 236) {
            'qnx-screen-window-metrics-r1'
        } else {
            'actual-screen-post-e26-r1'
        }
    } else {
        'release-off'
    }
    Assert-AsciiMarkers -Path (
        Join-Path $staging 'lib\libWPEBackend-bb10.so') -Patterns @(
        'BB10_WPE_NATIVE_MEDIA_UNDERLAY_E26_R1'
    )

    $exportArguments = @{
        ExportRoot = $exportRoot
        ContainerName = $containerName
    }
    Export-E26Artifacts @exportArguments
    $binaryRows = @(
        [pscustomobject]@{
            Source = Join-Path $exportRoot (
                'binaries\libWPEWebKit-2.0.so.1')
            Destination = Join-Path $staging (
                'lib\libWPEWebKit-2.0.so.1')
        },
        [pscustomobject]@{
            Source = Join-Path $exportRoot (
                'binaries\WPEWebProcess.bin')
            Destination = Join-Path $staging (
                'libexec\wpe-webkit-2.0\WPEWebProcess.bin')
        },
        [pscustomobject]@{
            Source = Join-Path $exportRoot (
                'binaries\WPENetworkProcess.bin')
            Destination = Join-Path $staging (
                'libexec\wpe-webkit-2.0\WPENetworkProcess.bin')
        }
    )
    foreach ($row in $binaryRows) {
        if (-not (Test-Path -LiteralPath $row.Source -PathType Leaf) -or
                -not (Test-Path -LiteralPath $row.Destination -PathType Leaf)) {
            throw "E26 binary overlay path is missing: $($row.Source)"
        }
        Copy-Item -Force -LiteralPath $row.Source -Destination (
            $row.Destination)
    }

    $stagedEngine = Join-Path $staging (
        'lib\libWPEWebKit-2.0.so.1')
    $stagedEngineSha = Get-LowerSha256 $stagedEngine
    Assert-AsciiMarkers -Path $stagedEngine -Patterns @(
        'BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1',
        'BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1',
        'BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1',
        'BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1'
    )

    $evidenceDestination = Join-Path $staging (
        'lib\build-provenance\e26-native-underlay-r1')
    New-Item -ItemType Directory -Path $evidenceDestination | Out-Null
    $exportEvidence = Join-Path $exportRoot 'evidence'
    $evidenceFiles = @(Get-ChildItem -LiteralPath $exportEvidence -File -Force)
    foreach ($file in $evidenceFiles) {
        Copy-Item -LiteralPath $file.FullName -Destination (
            Join-Path $evidenceDestination $file.Name)
    }
    Copy-Item -LiteralPath (
        Join-Path $exportRoot 'E26_EXPORT_SHA256.txt') -Destination (
        Join-Path $evidenceDestination 'E26_EXPORT_SHA256.txt')

    foreach ($hashManifestRelative in @(
        'lib\build-provenance\scroll-priority-v12-staged-sha256.txt',
        'lib\build-provenance\e3-pgo-use-staged-sha256.txt'
    )) {
        $hashManifest = Join-Path $staging $hashManifestRelative
        if (-not (Test-Path -LiteralPath $hashManifest -PathType Leaf)) {
            throw "Inherited staged engine manifest is missing: $hashManifest"
        }
        [IO.File]::WriteAllLines(
            $hashManifest,
            @("$stagedEngineSha  lib/libWPEWebKit-2.0.so.1"),
            [Text.Encoding]::ASCII)
    }
    $activeScrollManifest = Join-Path $staging (
        'lib\build-provenance\scroll-priority-v12-staged-sha256.txt')
    $pgoStagedManifest = Join-Path $staging (
        'lib\build-provenance\e3-pgo-use-staged-sha256.txt')

    $packageInputs = Join-Path $staging (
        'lib\build-provenance\PACKAGE_INPUTS.txt')
    $packageLines = [Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $packageInputs) {
        $packageLines.Add([string]$line)
    }
    Set-ExactManifestRow $packageLines 'package_profile' (
        "$buildSlug-e3-pgo-use-e26-qnx-native-underlay-r1")
    Set-ExactManifestRow $packageLines 'build_id_override' "$buildId"
    Set-ExactManifestRow $packageLines 'app_commit' $expectedAppCommit
    Set-ExactManifestRow $packageLines 'package_descriptor_name' (
        $descriptorName)
    Set-ExactManifestRow $packageLines 'package_descriptor_entry' (
        $descriptorEntry)
    Set-ExactManifestRow $packageLines 'hot_baseline_settings_sha256' (
        $settingsSha256)
    Set-ExactManifestRow $packageLines 'hot_baseline_settings_bytes' (
        "$settingsBytes")
    Set-ExactManifestRow $packageLines (
        'scroll_priority_active_staged_engine_sha256') $stagedEngineSha
    Set-ExactManifestRow $packageLines (
        'pgo_stage_staged_engine_sha256') $stagedEngineSha
    Set-ExactManifestRow $packageLines (
        'scroll_priority_active_staged_hash_manifest_sha256') (
            Get-LowerSha256 $activeScrollManifest)
    Set-ExactManifestRow $packageLines (
        'pgo_stage_staged_hash_manifest_sha256') (
            Get-LowerSha256 $pgoStagedManifest)
    foreach ($row in @(
        [pscustomobject]@{
            Key = 'e26_engine_artifact_volume'
            Value = $artifactVolume
        },
        [pscustomobject]@{
            Key = 'e26_html_media_element'
            Value = 'webcore-standard'
        },
        [pscustomobject]@{
            Key = 'e26_decoder'
            Value = 'qnx-mmrenderer-hardware'
        },
        [pscustomobject]@{
            Key = 'e26_composition'
            Value = 'screen-native-underlay-rgba-site'
        },
        [pscustomobject]@{
            Key = 'e26_javascript_playback_bridge'
            Value = 'off'
        },
        [pscustomobject]@{
            Key = 'e26_app_overlay'
            Value = 'off'
        },
        [pscustomobject]@{
            Key = 'e26_media_source_runtime'
            Value = 'off'
        },
        [pscustomobject]@{
            Key = 'e26_gstreamer_dom_runtime'
            Value = 'off'
        },
        [pscustomobject]@{
            Key = 'e26_video'
            Value = 'on'
        },
        [pscustomobject]@{
            Key = 'e26_web_audio'
            Value = 'on'
        },
        [pscustomobject]@{
            Key = 'e26_external_holepunch'
            Value = 'on-webcore-owned'
        },
        [pscustomobject]@{
            Key = 'e26_codecs'
            Value = 'h264-aac-mp3'
        },
        [pscustomobject]@{
            Key = 'e26_target_max_dimensions'
            Value = '720x720'
        },
        [pscustomobject]@{
            Key = 'e26_target_fps'
            Value = '30-60'
        },
        [pscustomobject]@{
            Key = 'e26_screen_post_diagnostics'
            Value = $screenPostDiagnostics
        },
        [pscustomobject]@{
            Key = 'e26_staged_engine_sha256'
            Value = $stagedEngineSha
        }
    )) {
        Add-UniqueManifestRow $packageLines $row.Key $row.Value
    }
    [IO.File]::WriteAllLines(
        $packageInputs, $packageLines, [Text.Encoding]::ASCII)

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $appArchive = [IO.Compression.ZipFile]::OpenRead($AppBase.Bar)
    try {
        $zipArguments = @{
            Archive = $appArchive
            Name = $appDescriptorEntry
        }
        $descriptorBytes = Get-ZipEntryBytes @zipArguments
        $descriptorText =
            [Text.Encoding]::UTF8.GetString($descriptorBytes)
    }
    finally {
        $appArchive.Dispose()
    }
    $appStagingLeaf = Split-Path $appStaging -Leaf
    if ([Regex]::Matches(
            $descriptorText,
            [Regex]::Escape($appStagingLeaf)).Count -lt 1) {
        throw "$buildLabel app-base descriptor does not reference its staging tree"
    }
    $descriptorText =
        $descriptorText.Replace($appStagingLeaf, $stagingLeaf)
    $libraryAnchor =
        '<env var="LD_LIBRARY_PATH" value="app/native/lib"/>'
    $mediaEnvironment = @'
    <env var="BB10_WPE_GSTREAMER_DOM_MEDIA" value="0"/>
    <env var="BB10_WPE_E26_STANDARD_HTML_VIDEO" value="1"/>
    <env var="BB10_WPE_E26_NATIVE_UNDERLAY" value="1"/>
'@.TrimEnd()
    if ([Regex]::Matches(
            $descriptorText,
            [Regex]::Escape($libraryAnchor)).Count -ne 1 -or
            $descriptorText.Contains('BB10_WPE_GSTREAMER_DOM_MEDIA') -or
            $descriptorText.Contains('BB10_WPE_E23_OPENMAX_TEXTUREMAPPER') -or
            $descriptorText.Contains('WEBKIT_GST_DISABLE_GL_SINK')) {
        throw "$buildLabel app-base descriptor media environment anchor is invalid"
    }
    $descriptorText = $descriptorText.Replace(
        $libraryAnchor, $libraryAnchor + [Environment]::NewLine +
            $mediaEnvironment)
    if ([Regex]::Matches(
            $descriptorText, "<buildId>$buildId</buildId>").Count -ne 1) {
        throw "$buildLabel descriptor build ID contract failed"
    }
    [IO.File]::WriteAllText(
        $descriptorPath, $descriptorText,
        [Text.UTF8Encoding]::new($false))

    Write-RuntimeHashManifest -Staging $staging

    . C:\bb10dev\_scripts\bb10-env.ps1
    Push-Location $AppRoot
    try {
        & blackberry-nativepackager -package $outputPath $descriptorName
        if ($LASTEXITCODE -ne 0) {
            throw "$buildLabel $Flavor BAR packaging failed"
        }
    }
    finally {
        Pop-Location
    }
    if (-not (Test-Path -LiteralPath $outputPath -PathType Leaf)) {
        throw "$buildLabel $Flavor BAR was not created"
    }

    $archive = [IO.Compression.ZipFile]::OpenRead($outputPath)
    try {
        $packagedDescriptor = [Text.Encoding]::UTF8.GetString(
            (Get-ZipEntryBytes -Archive $archive -Name $descriptorEntry))
        if ($packagedDescriptor -cne $descriptorText) {
            throw 'Packaged descriptor differs from the audited descriptor'
        }
        $essentialEntries = @(
            [pscustomobject]@{
                Name = 'native/BB10Browser44'
                Path = Join-Path $staging 'BB10Browser44'
            },
            [pscustomobject]@{
                Name = 'native/lib/libWPEBackend-bb10.so'
                Path = Join-Path $staging 'lib\libWPEBackend-bb10.so'
            },
            [pscustomobject]@{
                Name = 'native/lib/libWPEWebKit-2.0.so.1'
                Path = $stagedEngine
            },
            [pscustomobject]@{
                Name =
                    'native/libexec/wpe-webkit-2.0/WPEWebProcess.bin'
                Path = Join-Path $staging (
                    'libexec\wpe-webkit-2.0\WPEWebProcess.bin')
            },
            [pscustomobject]@{
                Name =
                    'native/libexec/wpe-webkit-2.0/WPENetworkProcess.bin'
                Path = Join-Path $staging (
                    'libexec\wpe-webkit-2.0\WPENetworkProcess.bin')
            },
            [pscustomobject]@{
                Name = 'native/data/settings.conf'
                Path = Join-Path $staging 'data\settings.conf'
            },
            [pscustomobject]@{
                Name = 'native/assets/browser-integration.js'
                Path = Join-Path $staging (
                    'assets\browser-integration.js')
            }
        )
        foreach ($entry in $essentialEntries) {
            $archiveSha = Get-BytesSha256 (
                Get-ZipEntryBytes -Archive $archive -Name $entry.Name)
            $stagingSha = Get-LowerSha256 $entry.Path
            if ($archiveSha -cne $stagingSha) {
                throw "Packaged essential file mismatch: $($entry.Name)"
            }
        }
    }
    finally {
        $archive.Dispose()
    }

    $provenance = [pscustomobject][ordered]@{
        schema = "wpe2444-$buildSlug-e26-qnx-native-underlay-bar-r1"
        status = 'pass'
        app_commit = $expectedAppCommit
        build_id = $buildId
        build_flavor = $Flavor
        package_profile =
            "$buildSlug-e3-pgo-use-e26-qnx-native-underlay-r1"
        media_backend = 'webcore-qnx-mmrenderer-native-underlay'
        html_media_element = 'webcore-standard'
        javascript_playback_bridge = 'off'
        app_overlay = 'off'
        decoder = 'qnx-mmrenderer-hardware'
        codecs = 'h264-aac-mp3'
        composition = 'screen-native-underlay-rgba-site'
        media_source_runtime = 'off'
        target_max_dimensions = '720x720'
        target_fps = '30-60'
        screen_post_diagnostics = $screenPostDiagnostics
        pgo_stage = 'e3-use-retained'
        image_subsampling = 'e8-r3-retained'
        bar_sha256 = Get-LowerSha256 $outputPath
        entry_sha256 = Get-LowerSha256 (
            Join-Path $staging 'BB10Browser44')
        backend_sha256 = Get-LowerSha256 (
            Join-Path $staging 'lib\libWPEBackend-bb10.so')
        engine_sha256 = $stagedEngineSha
        web_process_sha256 = Get-LowerSha256 (
            Join-Path $staging (
                'libexec\wpe-webkit-2.0\WPEWebProcess.bin'))
        network_process_sha256 = Get-LowerSha256 (
            Join-Path $staging (
                'libexec\wpe-webkit-2.0\WPENetworkProcess.bin'))
        settings_sha256 = $settingsSha256
        settings_bytes = $settingsBytes
        browser_integration_sha256 = Get-LowerSha256 (
            Join-Path $staging 'assets\browser-integration.js')
        engine_artifact_volume = $artifactVolume
        app_base_bar = Split-Path $AppBase.Bar -Leaf
        app_base_bar_sha256 = Get-LowerSha256 $AppBase.Bar
        b233_parent_bar = $base.Bar
        b233_parent_bar_sha256 = $base.BarSha
        b233_parent_staging = $baseStaging
        staging_dir = $staging
        package_descriptor_name = $descriptorName
        package_descriptor_entry = $descriptorEntry
        container_image_id = $image
    }
    $provenance | ConvertTo-Json -Depth 5 |
        Set-Content -Encoding UTF8 -LiteralPath `
            "$outputPath.provenance.json"

    Write-Output (
        "$($buildLabel)_E26_QNX_NATIVE_UNDERLAY_BAR_OK=1 " +
        "flavor=$Flavor bar_sha256=$($provenance.bar_sha256) " +
        "engine_sha256=$stagedEngineSha")
    Write-Output "BAR=$outputPath"
    Write-Output "PROVENANCE=$outputPath.provenance.json"
    Write-Output "STAGING=$staging"
}

foreach ($required in @($docker, $AppRoot, $B233Root)) {
    if (-not (Test-Path -LiteralPath $required)) {
        throw "Required $buildLabel input is missing: $required"
    }
}
$trackedChanges = @(
    git -C $AppRoot status --porcelain --untracked-files=no)
if ($LASTEXITCODE -ne 0 -or $trackedChanges.Count -ne 0) {
    throw "$buildLabel packaging requires a clean tracked E23 worktree"
}
$volumeNames = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) {
    throw 'Could not list Docker volumes'
}
foreach ($requiredVolume in @(
    $artifactVolume, $appBaseArtifactVolume, $appBaseDepsVolume,
    $toolchainVolume
)) {
    if ($requiredVolume -notin $volumeNames) {
        throw "Required $buildLabel Docker volume is missing: $requiredVolume"
    }
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    $appBase = Build-AppBase -Flavor $flavor
    Build-FinalBar -Flavor $flavor -AppBase $appBase
}
