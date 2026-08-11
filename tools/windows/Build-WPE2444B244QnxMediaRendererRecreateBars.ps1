param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$SkipAppBaseBuild,
    [ValidateRange(244, 247)]
    [int]$PackageBuildId = 244,
    [ValidatePattern('^[0-9a-f]{40}$')]
    [string]$PinnedAppCommit =
        'd1e8b2bbc7a91f72ead558e4802bffa2e1ad606d',
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedSettingsSha256 =
        '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c',
    [ValidateRange(1, 1048576)]
    [long]$ExpectedSettingsBytes = 4803,
    [ValidateSet('source-over', 'source-color')]
    [string]$QnxHoleComposition = 'source-over',
    [ValidatePattern('^$|^[0-9a-f]{64}$')]
    [string]$QnxAudioPluginSourceSha256 =
        '12c76d93a4a4d4d74c7db46baf8556187abdc718e94e260e0412f48d6eb63e57',
    [ValidatePattern('^$|^[0-9a-f]{64}$')]
    [string]$QnxAudioPluginSha256 =
        'bad4c5871d10e879fb76a154f88776c6ef4e248a9e4c29aea37488f6d2ba1a97'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$buildId = $PackageBuildId
$expectedAppCommit = $PinnedAppCommit
$buildLabel = "B$buildId"
$buildSlug = "b$buildId"
$settingsSha256 = $ExpectedSettingsSha256
$settingsBytes = $ExpectedSettingsBytes
$artifactVolume =
    'bb10browser-2444-artifacts-e30-qnx-media-renderer-recreate-r1'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'
$qnxAudioDepsVolume = 'bb10browser-2444-deps-e10-gstreamer-dom-r2'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$engineManifestName =
    'E30_QNX_MEDIA_RENDERER_RECREATE_R1_ENGINE_MANIFEST.txt'
$engineCompleteName =
    'E30_QNX_MEDIA_RENDERER_RECREATE_R1_COMPLETE.sha256'
$qnxAudioPluginPath = ''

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

function Export-E30Artifacts {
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
out=/e30-export
engine=$root/install/lib/libWPEWebKit-2.0.so.1.3.5
web=$root/install/libexec/wpe-webkit-2.0/WPEWebProcess
network=$root/install/libexec/wpe-webkit-2.0/WPENetworkProcess
manifest=$root/E30_QNX_MEDIA_RENDERER_RECREATE_R1_ENGINE_MANIFEST.txt
complete=$root/E30_QNX_MEDIA_RENDERER_RECREATE_R1_COMPLETE.sha256
test -s "$engine"
test -s "$web"
test -s "$network"
test -s "$manifest"
test -s "$complete"
grep -Fxq schema=wpe2444-e30-qnx-media-renderer-recreate-engine-r1 "$manifest"
grep -Fxq stage=e30-qnx-media-renderer-recreate-r1 "$manifest"
grep -Fxq parent=e29-qnx-media-eos-lifecycle-r1 "$manifest"
grep -Fxq parent_engine_sha256=e71317b4f3b6d997e7fbbebe3ee52ac4eb96d19cc3f8b9cb9f0f348588670971 "$manifest"
grep -Eq '^patch_cpp_output_sha256=[0-9a-f]{64}$' "$manifest"
grep -Eq '^patch_header_output_sha256=[0-9a-f]{64}$' "$manifest"
grep -Fxq parent_codec_policy=e28-h264-only-retained "$manifest"
grep -Fxq eos_policy=html-media-ended "$manifest"
grep -Fxq loop_policy=deferred-renderer-recreate "$manifest"
grep -Fxq source_transition=renderer-recreate "$manifest"
grep -Fxq parent_crash_fix=e27-deferred-gl-resource-delete-retained "$manifest"
grep -Fxq decoder=qnx-mmrenderer-h264-aac "$manifest"
grep -Fxq capability_policy=canplaytype-mediasource-mediacapabilities-h264-consistent "$manifest"
grep -Fxq youtube_default_path=progressive-h264-aac "$manifest"
grep -Fxq composition=e26-texturemapper-retained "$manifest"
grep -Fxq javascript_playback_bridge=off "$manifest"
grep -Fxq app_overlay=off "$manifest"
grep -Fxq media_source=compiled-on-runtime-and-per-site-setting "$manifest"
grep -Fxq status=pass "$manifest"
(cd "$root" && sha256sum -c E30_QNX_MEDIA_RENDERER_RECREATE_R1_COMPLETE.sha256)
manifest_engine_sha=$(sed -n 's/^engine_sha256=//p' "$manifest")
test -n "$manifest_engine_sha"
test "$(sha256sum "$engine" | awk '{print $1}')" = "$manifest_engine_sha"
$abi-readelf -d "$engine" > /tmp/e30-engine-dynamic.txt
grep -Fq 'Shared library: [libmmrndclient.so.1]' /tmp/e30-engine-dynamic.txt
grep -Fq 'Shared library: [libstrm.so.1]' /tmp/e30-engine-dynamic.txt
grep -Fq 'Shared library: [libasound.so.2]' /tmp/e30-engine-dynamic.txt
grep -Fq 'Shared library: [libsoup-3.0.so.0]' /tmp/e30-engine-dynamic.txt
! grep -Fq 'Shared library: [libOpenMAXAL.so.1]' /tmp/e30-engine-dynamic.txt
! grep -Fq '(TEXTREL)' /tmp/e30-engine-dynamic.txt
mkdir -p "$out/binaries" "$out/evidence"
cp "$engine" "$out/binaries/libWPEWebKit-2.0.so.1"
cp "$web" "$out/binaries/WPEWebProcess.bin"
cp "$network" "$out/binaries/WPENetworkProcess.bin"
$abi-strip --strip-unneeded \
  "$out/binaries/libWPEWebKit-2.0.so.1" \
  "$out/binaries/WPEWebProcess.bin" \
  "$out/binaries/WPENetworkProcess.bin"
cp "$manifest" "$out/evidence/E30_QNX_MEDIA_RENDERER_RECREATE_R1_ENGINE_MANIFEST.txt"
cp "$complete" "$out/evidence/E30_QNX_MEDIA_RENDERER_RECREATE_R1_COMPLETE.sha256"
cp /tmp/e30-engine-dynamic.txt "$out/evidence/e30-unstripped-engine-dynamic.txt"
$abi-readelf -d "$out/binaries/libWPEWebKit-2.0.so.1" \
  > "$out/evidence/e30-staged-engine-dynamic.txt"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE_MEDIA_CODEC_POLICY \
  "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1 \
  "$out/binaries/libWPEWebKit-2.0.so.1"
(cd "$out" && find . -type f ! -name E30_EXPORT_SHA256.txt -print0 |
  sort -z | xargs -0 sha256sum > E30_EXPORT_SHA256.txt)
echo WPE2444_E30_EXPORT_OK=1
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
            throw 'Could not create the isolated E30 export container'
        }
        & $docker start --attach $containerId
        if ($LASTEXITCODE -ne 0) {
            throw 'E30 artifact export failed'
        }
        New-Item -ItemType Directory -Path $ExportRoot | Out-Null
        $copySource = $containerId + ':/e30-export/.'
        & $docker cp $copySource $ExportRoot
        if ($LASTEXITCODE -ne 0) {
            throw 'Could not copy E30 artifacts to the Windows host'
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

function Build-QnxAudioPlugin {
    if ([string]::IsNullOrWhiteSpace($QnxAudioPluginSourceSha256) -and
            [string]::IsNullOrWhiteSpace($QnxAudioPluginSha256)) {
        return ''
    }
    if ([string]::IsNullOrWhiteSpace($QnxAudioPluginSourceSha256) -or
            [string]::IsNullOrWhiteSpace($QnxAudioPluginSha256)) {
        throw 'QNX audio plugin source and binary SHA256 values must be supplied together'
    }

    $sourceRelative = 'tools/media/gst-qnxaudiosink.c'
    $cacheRoot = Join-Path $AppRoot (
        ".bb10-build\$buildLabel-qnxaudio-pcm-serialization-r2")
    $cachePath = Join-Path $cacheRoot 'libgstqnxaudio.so'
    if (Test-Path -LiteralPath $cachePath -PathType Leaf) {
        if ((Get-LowerSha256 $cachePath) -cne $QnxAudioPluginSha256) {
            throw "$buildLabel cached QNX audio plugin fingerprint mismatch"
        }
        Assert-AsciiMarkers -Path $cachePath -Patterns @(
            'BB10_QNX_AUDIO_PCM_SERIALIZATION_R2')
        return $cachePath
    }

    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss-fffffff'
    $workRoot = Join-Path $AppRoot ".qnx-audio-build-$buildSlug-$stamp"
    $archivePath = Join-Path $workRoot 'source.tar'
    $sourceRoot = Join-Path $workRoot 'source'
    $outputRoot = Join-Path $workRoot 'output'
    $sourcePath = Join-Path $sourceRoot $sourceRelative
    $candidatePath = Join-Path $outputRoot 'libgstqnxaudio.so'
    $containerName = "bb10browser44-qnxaudio-$buildSlug-$stamp"
    $containerId = ''
    try {
        New-Item -ItemType Directory -Path $workRoot | Out-Null
        New-Item -ItemType Directory -Path $sourceRoot | Out-Null
        New-Item -ItemType Directory -Path $outputRoot | Out-Null
        & git -c core.autocrlf=false -C $AppRoot archive `
            --format=tar --output=$archivePath `
            $expectedAppCommit $sourceRelative
        if ($LASTEXITCODE -ne 0) {
            throw "$buildLabel could not archive the pinned QNX audio source"
        }
        & tar -xf $archivePath -C $sourceRoot
        if ($LASTEXITCODE -ne 0 -or
                -not (Test-Path -LiteralPath $sourcePath -PathType Leaf)) {
            throw "$buildLabel could not extract the pinned QNX audio source"
        }
        if ((Get-LowerSha256 $sourcePath) -cne
                $QnxAudioPluginSourceSha256) {
            throw "$buildLabel QNX audio source fingerprint mismatch"
        }

        $program = @'
set -Eeuo pipefail
mkdir -p /project
tar -xf /work/source.tar -C /project
toolchain_root=/toolchain/qnx800
abi=arm-blackberry-qnx8eabi
export BB10_QNX_ROOT=$toolchain_root
export QNX_HOST=$toolchain_root/x86_64-linux
export QNX_TARGET=$toolchain_root/$abi
export QNX_PREBUILT=$QNX_HOST/$abi
export QNX_PREBUILT_GCCLIB=$QNX_PREBUILT/lib64/gcc/$abi/9.3.0
export QNX_INC=$toolchain_root/include
export PATH=$toolchain_root/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
export LD_LIBRARY_PATH=$QNX_PREBUILT/lib64
export PKG_CONFIG_PATH=
export PKG_CONFIG_SYSROOT_DIR=
export PKG_CONFIG_LIBDIR=/deps/prefix/lib/pkgconfig:/deps/prefix/share/pkgconfig
source=/project/tools/media/gst-qnxaudiosink.c
output=/work/libgstqnxaudio.so
test "$(sha256sum "$source" | awk '{print $1}')" = \
  "$EXPECTED_QNX_AUDIO_SOURCE_SHA256"
$abi-gcc -O2 -g0 -Wall -Wextra -Werror -fPIC -shared \
  -Wl,--as-needed -Wl,-soname,libgstqnxaudio.so \
  -o "$output" "$source" \
  $(pkg-config --cflags --libs gstreamer-audio-1.0) -lasound
file "$output" | grep -Fq 'ELF 32-bit LSB shared object, ARM'
$abi-readelf -d "$output" > /work/dynamic.txt
sed -n 's/.*Shared library: \[\([^]]*\)\].*/\1/p' \
  /work/dynamic.txt | sort -u > /work/needed.txt
printf '%s\n' \
  libasound.so.2 \
  libc.so.3 \
  libglib-2.0.so.0 \
  libgobject-2.0.so.0 \
  libgstaudio-1.0.so.0 \
  libgstreamer-1.0.so.0 | sort -u > /work/expected-needed.txt
diff -u /work/expected-needed.txt /work/needed.txt
! grep -Fq '(TEXTREL)' /work/dynamic.txt
grep -aFq BB10_QNX_AUDIO_PCM_SERIALIZATION_R2 "$output"
$abi-strip --strip-unneeded "$output"
grep -aFq BB10_QNX_AUDIO_PCM_SERIALIZATION_R2 "$output"
echo WPE2444_QNX_AUDIO_PLUGIN_R2_OK=1
'@
        $programLf = $program.Replace("`r`n", "`n")
        $encoded = [Convert]::ToBase64String(
            [Text.Encoding]::UTF8.GetBytes($programLf))
        $arguments = @(
            'create',
            '--name', $containerName,
            '--network', 'none',
            '--mount',
                "type=volume,src=$qnxAudioDepsVolume,dst=/deps,readonly",
            '--mount',
                "type=volume,src=$toolchainVolume,dst=/toolchain,readonly",
            '--env',
                "EXPECTED_QNX_AUDIO_SOURCE_SHA256=$QnxAudioPluginSourceSha256",
            $image,
            'bash', '-lc',
            "printf %s $encoded|base64 -d|bash"
        )
        $containerId = (& $docker @arguments).Trim()
        if ($LASTEXITCODE -ne 0 -or
                $containerId -cnotmatch '^[0-9a-f]{64}$') {
            throw "$buildLabel could not create the QNX audio build container"
        }
        & $docker cp $archivePath ($containerId + ':/work/source.tar')
        if ($LASTEXITCODE -ne 0) {
            throw "$buildLabel could not copy QNX audio source archive into Docker"
        }
        $pluginBuildOutput = @(& $docker start --attach $containerId)
        $pluginBuildExitCode = $LASTEXITCODE
        if ($pluginBuildExitCode -ne 0) {
            throw "$buildLabel QNX audio plugin compile failed"
        }
        if ($pluginBuildOutput -cnotcontains
                'WPE2444_QNX_AUDIO_PLUGIN_R2_OK=1') {
            throw "$buildLabel QNX audio plugin completion marker is missing"
        }
        & $docker cp ($containerId + ':/work/libgstqnxaudio.so') `
            $candidatePath
        if ($LASTEXITCODE -ne 0 -or
                -not (Test-Path -LiteralPath $candidatePath -PathType Leaf)) {
            throw "$buildLabel could not export the QNX audio plugin"
        }
        if ((Get-LowerSha256 $candidatePath) -cne $QnxAudioPluginSha256) {
            throw "$buildLabel QNX audio plugin fingerprint mismatch"
        }
        Assert-AsciiMarkers -Path $candidatePath -Patterns @(
            'BB10_QNX_AUDIO_PCM_SERIALIZATION_R2')
        New-Item -ItemType Directory -Force -Path $cacheRoot | Out-Null
        Move-Item -LiteralPath $candidatePath -Destination $cachePath
        return $cachePath
    }
    finally {
        if ($containerId) {
            & $docker rm -f $containerId | Out-Null
        }
        if (Test-Path -LiteralPath $workRoot) {
            Remove-Item -Recurse -Force -LiteralPath $workRoot
        }
    }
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
        "BB10Browser44-WPE2444-$buildLabel-E30QnxMediaRendererRecreateR1-$Flavor-Rooted.bar"
    $outputPath = Join-Path $AppRoot $outputRel
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $safeOutput = [IO.Path]::GetFileNameWithoutExtension($outputRel)
    $stagingLeaf = ".staging-$safeOutput-$stamp"
    $staging = Join-Path $AppRoot $stagingLeaf
    $exportRoot = Join-Path $AppRoot ".e30-export-$safeOutput-$stamp"
    $descriptorName = ".descriptor-$safeOutput-$stamp.xml"
    $descriptorPath = Join-Path $AppRoot $descriptorName
    $descriptorEntry = "native/$descriptorName"
    $containerName =
        "bb10browser44-e30-$buildSlug-$($Flavor.ToLowerInvariant())-$stamp"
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
    if ($qnxAudioPluginPath) {
        $stagedQnxAudioPlugin = Join-Path $staging (
            'lib\gstreamer-1.0\libgstqnxaudio.so')
        if (-not (Test-Path -LiteralPath $stagedQnxAudioPlugin -PathType Leaf)) {
            throw "$buildLabel inherited QNX audio plugin path is missing"
        }
        Copy-Item -Force -LiteralPath $qnxAudioPluginPath `
            -Destination $stagedQnxAudioPlugin
        if ((Get-LowerSha256 $stagedQnxAudioPlugin) -cne
                $QnxAudioPluginSha256) {
            throw "$buildLabel staged QNX audio plugin fingerprint mismatch"
        }
        Assert-AsciiMarkers -Path $stagedQnxAudioPlugin -Patterns @(
            'BB10_QNX_AUDIO_PCM_SERIALIZATION_R2')
    }
    Assert-AsciiMarkers -Path (
        Join-Path $staging 'BB10Browser44') -Patterns @(
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_E26_R1',
        'GATE10_MEDIA_CAPABILITIES video=%d webaudio=%d mediasource=%d backend=%s contract=webcore-standard-e26-r1'
    )
    if ($buildId -ge 239) {
        Assert-AsciiMarkers -Path (
            Join-Path $staging 'BB10Browser44') -Patterns @(
            'webkit_settings_set_media_playback_requires_user_gesture',
            'GATE10_MEDIA_AUTOPLAY enabled=%d requires_user_gesture=%d available=%d source=%s contract=webkit-policy-no-js-bridge-r1'
        )
        $settingsText = [IO.File]::ReadAllText(
            (Join-Path $staging 'data\settings.conf'))
        if ([Regex]::Matches(
                $settingsText, '(?m)^media-autoplay=on\r?$').Count -ne 1) {
            throw "$buildLabel must enable WebKit media autoplay exactly once"
        }
    }
    if ($buildId -ge 240) {
        Assert-AsciiMarkers -Path (
            Join-Path $staging 'BB10Browser44') -Patterns @(
            'BB10_WPE_MEDIA_CODEC_POLICY',
            'GATE10_MEDIA_SOURCE_SETTINGS enabled=%d backend_default=%d source=%s backend=%s contract=youtube-progressive-h264-auto-r1'
        )
        if ([Regex]::Matches(
                $settingsText, '(?m)^media-source=auto\r?$').Count -ne 1) {
            throw "$buildLabel must select automatic per-site MediaSource exactly once"
        }
    }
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
            if ($buildId -ge 240) {
                Assert-AsciiMarkers -Path $integrationPath -Patterns @(
                    "youtubeMsePolicy: 'webkit-setting-youtube-progressive-auto'"
                )
                if ($integrationText.IndexOf(
                        "youtubeMsePolicy: 'webkit-setting-disabled'",
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "$buildLabel retains the B239 MediaSource-disabled marker"
                }
            }
            if ($buildId -ge 245) {
                $youtubeGateMarker = if ($buildId -ge 246) {
                    'BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R2'
                } else {
                    'BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R1'
                }
                $youtubeGatePolicy = if ($buildId -ge 246) {
                    'youtube-progressive-document-start-before-gstreamer-gate-r2'
                } else {
                    'youtube-progressive-document-start-capability-gate-r1'
                }
                Assert-AsciiMarkers -Path $integrationPath -Patterns @(
                    $youtubeGateMarker,
                    $youtubeGatePolicy,
                    'youtubeMseDisabled: youtubeMseDisabled'
                )
                if ([Regex]::Matches(
                        $integrationText,
                        'var\s+youtubeMseDisabled\s*=\s*0\s*;').Count -ne 1 -or
                        $integrationText.IndexOf(
                            'var mseDisabled = 0;',
                            [StringComparison]::Ordinal) -ge 0) {
                    throw "$buildLabel YouTube document-start capability gate is duplicated or stale"
                }
                $gateIndex = $integrationText.IndexOf(
                    $youtubeGateMarker,
                    [StringComparison]::Ordinal)
                $webCoreBranchIndex = $integrationText.IndexOf(
                    'if (!messageHandler) {',
                    [StringComparison]::Ordinal)
                if ($gateIndex -lt 0 -or $webCoreBranchIndex -lt 0 -or
                        $gateIndex -ge $webCoreBranchIndex) {
                    throw "$buildLabel must apply the YouTube capability gate before the WebCore branch"
                }
                if ($buildId -ge 246) {
                    $gstreamerReturnIndex = $integrationText.IndexOf(
                        'if (window.__bb10GStreamerDOMMedia === true)',
                        [StringComparison]::Ordinal)
                    if ($gstreamerReturnIndex -lt 0 -or
                            $gateIndex -ge $gstreamerReturnIndex) {
                        throw "$buildLabel must apply the YouTube capability gate before the GStreamer/WebCore fast return"
                    }
                    if ($integrationText.IndexOf(
                            'BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R1',
                            [StringComparison]::Ordinal) -ge 0) {
                        throw "$buildLabel retains the unreachable B245 YouTube gate marker"
                    }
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
    Export-E30Artifacts @exportArguments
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
            throw "E30 binary overlay path is missing: $($row.Source)"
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
        'BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1',
        'BB10_WPE2444_QNX_MEDIA_RECREATE_E30_R1'
    )

    $evidenceDestination = Join-Path $staging (
        'lib\build-provenance\e30-qnx-media-renderer-recreate-r1')
    New-Item -ItemType Directory -Path $evidenceDestination | Out-Null
    $exportEvidence = Join-Path $exportRoot 'evidence'
    $evidenceFiles = @(Get-ChildItem -LiteralPath $exportEvidence -File -Force)
    foreach ($file in $evidenceFiles) {
        Copy-Item -LiteralPath $file.FullName -Destination (
            Join-Path $evidenceDestination $file.Name)
    }
    Copy-Item -LiteralPath (
        Join-Path $exportRoot 'E30_EXPORT_SHA256.txt') -Destination (
        Join-Path $evidenceDestination 'E30_EXPORT_SHA256.txt')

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
        "$buildSlug-e3-pgo-use-e30-qnx-media-renderer-recreate-r1")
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
            Key = 'e30_engine_artifact_volume'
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
            Key = 'e31_hole_composition'
            Value = $QnxHoleComposition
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
            Value = $(if ($buildId -ge 240) {
                'youtube-progressive-h264-auto-other-sites-mse-on'
            } else {
                'off'
            })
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
            Key = 'e30_staged_engine_sha256'
            Value = $stagedEngineSha
        },
        [pscustomobject]@{
            Key = 'e30_parent_engine'
            Value = 'e29-qnx-media-eos-lifecycle-r1'
        },
        [pscustomobject]@{
            Key = 'e30_eos_policy'
            Value = 'html-media-ended'
        },
        [pscustomobject]@{
            Key = 'e30_loop_policy'
            Value = 'deferred-renderer-recreate'
        },
        [pscustomobject]@{
            Key = 'e30_source_transition'
            Value = 'renderer-recreate'
        },
        [pscustomobject]@{
            Key = 'e30_parent_codec_policy'
            Value = 'e28-h264-only-retained'
        }
    )) {
        Add-UniqueManifestRow $packageLines $row.Key $row.Value
    }
    if ($qnxAudioPluginPath) {
        foreach ($row in @(
            [pscustomobject]@{
                Key = 'qnx_audio_lifecycle'
                Value = 'pcm-instance-and-process-open-close-serialized-r2'
            },
            [pscustomobject]@{
                Key = 'qnx_audio_source_sha256'
                Value = $QnxAudioPluginSourceSha256
            },
            [pscustomobject]@{
                Key = 'qnx_audio_plugin_sha256'
                Value = $QnxAudioPluginSha256
            }
        )) {
            Add-UniqueManifestRow $packageLines $row.Key $row.Value
        }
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
    $mediaEnvironment = @"
    <env var="BB10_WPE_GSTREAMER_DOM_MEDIA" value="0"/>
    <env var="BB10_WPE_E26_STANDARD_HTML_VIDEO" value="1"/>
    <env var="BB10_WPE_E26_NATIVE_UNDERLAY" value="1"/>
    <env var="BB10_WPE_QNX_HOLE_COMPOSITION" value="$QnxHoleComposition"/>
"@.TrimEnd()
    if ([Regex]::Matches(
            $descriptorText,
            [Regex]::Escape($libraryAnchor)).Count -ne 1 -or
            $descriptorText.Contains('BB10_WPE_GSTREAMER_DOM_MEDIA') -or
            $descriptorText.Contains('BB10_WPE_QNX_HOLE_COMPOSITION') -or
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
        if ($qnxAudioPluginPath) {
            $essentialEntries += [pscustomobject]@{
                Name = 'native/lib/gstreamer-1.0/libgstqnxaudio.so'
                Path = Join-Path $staging (
                    'lib\gstreamer-1.0\libgstqnxaudio.so')
            }
        }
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
        schema = "wpe2444-$buildSlug-e30-qnx-media-renderer-recreate-bar-r1"
        status = 'pass'
        app_commit = $expectedAppCommit
        build_id = $buildId
        build_flavor = $Flavor
        package_profile =
            "$buildSlug-e3-pgo-use-e30-qnx-media-renderer-recreate-r1"
        media_backend = 'webcore-qnx-mmrenderer-native-underlay'
        html_media_element = 'webcore-standard'
        javascript_playback_bridge = 'off'
        app_overlay = 'off'
        decoder = 'qnx-mmrenderer-hardware'
        codecs = 'h264-aac-mp3'
        composition = 'screen-native-underlay-rgba-site'
        hole_composition = $QnxHoleComposition
        media_source_runtime = $(if ($buildId -ge 246) {
            'youtube-document-start-before-gstreamer-progressive-h264-other-sites-mse-on'
        } elseif ($buildId -ge 245) {
            'youtube-document-start-progressive-h264-other-sites-mse-on'
        } elseif ($buildId -ge 240) {
            'youtube-progressive-h264-auto-other-sites-mse-on'
        } else {
            'off'
        })
        youtube_mse_capability_gate = $(if ($buildId -ge 246) {
            'document-start-before-gstreamer-gate-r2'
        } elseif ($buildId -ge 245) {
            'document-start-top-frame-r1'
        } else {
            'webkit-setting-only'
        })
        target_max_dimensions = '720x720'
        target_fps = '30-60'
        screen_post_diagnostics = $screenPostDiagnostics
        pgo_stage = 'e3-use-retained'
        image_subsampling = 'e8-r3-retained'
        engine_parent = 'e29-qnx-media-eos-lifecycle-r1'
        codec_policy = 'canplaytype-mediasource-mediacapabilities-h264-consistent'
        youtube_default_path = 'progressive-h264-aac'
        eos_policy = 'html-media-ended'
        loop_policy = 'deferred-renderer-recreate'
        source_transition = 'renderer-recreate'
        last_frame = 'retained'
        parent_crash_fix = 'e27-deferred-gl-resource-delete-retained'
        media_autoplay = $(if ($buildId -ge 239) {
            'webkit-user-gesture-not-required'
        } else {
            'inherited'
        })
        qnx_audio_lifecycle = $(if ($qnxAudioPluginPath) {
            'pcm-instance-and-process-open-close-serialized-r2'
        } else {
            'inherited'
        })
        qnx_audio_source_sha256 = $QnxAudioPluginSourceSha256
        qnx_audio_plugin_sha256 = $QnxAudioPluginSha256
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
        "$($buildLabel)_E30_QNX_MEDIA_RENDERER_RECREATE_BAR_OK=1 " +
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
    throw "$buildLabel packaging requires a clean tracked E30 worktree"
}
if ($buildId -ge 239 -and
        ([string]::IsNullOrWhiteSpace($QnxAudioPluginSourceSha256) -or
         [string]::IsNullOrWhiteSpace($QnxAudioPluginSha256))) {
    throw "$buildLabel requires the serialized QNX audio plugin fingerprints"
}
$hasQnxAudioOverride =
    -not [string]::IsNullOrWhiteSpace($QnxAudioPluginSourceSha256) -or
    -not [string]::IsNullOrWhiteSpace($QnxAudioPluginSha256)
$volumeNames = @(& $docker volume ls --format '{{.Name}}')
if ($LASTEXITCODE -ne 0) {
    throw 'Could not list Docker volumes'
}
$requiredVolumes = @(
    $artifactVolume, $appBaseArtifactVolume, $appBaseDepsVolume,
    $toolchainVolume
)
if ($hasQnxAudioOverride) {
    $requiredVolumes += $qnxAudioDepsVolume
}
foreach ($requiredVolume in $requiredVolumes) {
    if ($requiredVolume -notin $volumeNames) {
        throw "Required $buildLabel Docker volume is missing: $requiredVolume"
    }
}
$qnxAudioPluginPath = Build-QnxAudioPlugin

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    $appBase = Build-AppBase -Flavor $flavor
    Build-FinalBar -Flavor $flavor -AppBase $appBase
}
