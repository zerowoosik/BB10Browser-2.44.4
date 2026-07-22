param(
    [string]$TlsRuntimeRoot = 'C:\bb10dev\BB10Browser44-Inputs\TLS-OpenSSL11-r1',
    [string]$OutputBar = '',
    # No engine defaults on purpose: a forgotten argument used to silently
    # repackage a historical engine. Always name the exact volumes.
    [string]$ArtifactVolume = '',
    [string]$DepsVolume = '',
    [string]$RuntimeVolume = '',
    [string]$ContainerName = '',
    [ValidateRange(0, 65535)]
    [int]$BuildId = 0,
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor = 'Debug',
    [switch]$RequireWebAssembly,
    [switch]$RequireBrotli,
    [switch]$RequireWorkerRuntimeR2
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($ArtifactVolume)) {
    throw 'ArtifactVolume is required (e.g. bb10browser-2444-artifacts-p234-integrated-r1). No default: an omitted argument must never repackage an older engine.'
}
if ([string]::IsNullOrWhiteSpace($DepsVolume)) {
    throw 'DepsVolume is required (e.g. bb10browser-2444-deps-p234-integrated-r1). No default: an omitted argument must never repackage an older dependency set.'
}
$image = 'bb10browser-clang17-qnx:2444-r1'
$buildStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$diagnosticProfile = if ($BuildFlavor -eq 'Debug') {
    'debug-on'
} else {
    'release-off'
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar = "BB10Browser44-WPE2444-$buildStamp-$BuildFlavor-Rooted.bar"
}
$safeOutput = ([IO.Path]::GetFileNameWithoutExtension($OutputBar) -replace '[^A-Za-z0-9_.-]', '_')
$safeVolumeSlug = $safeOutput.ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($RuntimeVolume)) {
    $RuntimeVolume = "bb10browser44-runtime-$safeVolumeSlug"
}
if ([string]::IsNullOrWhiteSpace($ContainerName)) {
    $ContainerName = "bb10browser44-$safeVolumeSlug-assemble"
}
$container = $ContainerName
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$stagingLeaf = ".staging-$safeOutput-$buildStamp"
$staging = Join-Path $root $stagingLeaf
$barPath = Join-Path $root $OutputBar
$packageDescriptor = Join-Path $root ".descriptor-$safeOutput-$buildStamp.xml"
$copyStage = Join-Path $env:TEMP "bb10browser44-$safeVolumeSlug-$buildStamp"
$copyArchive = "$copyStage.tar"

# The executable is built from `git archive HEAD`, while the bundled settings
# are copied from the working tree later. Refuse a mixed-provenance package.
$trackedChanges = @(& git -C $root status --porcelain --untracked-files=no)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect app worktree status' }
if ($trackedChanges.Count -gt 0) {
    throw "Tracked app worktree is dirty; commit all inputs before packaging: $($trackedChanges -join '; ')"
}

if (Test-Path $barPath) {
    throw "Output BAR already exists; use a fresh experiment name: $barPath"
}

foreach ($required in @(
    (Join-Path $TlsRuntimeRoot 'lib\gio\modules\libgioopenssl.so'),
    (Join-Path $TlsRuntimeRoot 'lib\libssl.so.1.1'),
    (Join-Path $TlsRuntimeRoot 'lib\libcrypto.so.1.1'),
    (Join-Path $TlsRuntimeRoot 'lib\libintl.so.1'),
    (Join-Path $TlsRuntimeRoot 'cacert.pem'),
    (Join-Path $TlsRuntimeRoot 'SHA256SUMS.txt')
)) {
    if (-not (Test-Path $required)) { throw "Required input not found: $required" }
}

$volumeNames = @(docker volume ls --format '{{.Name}}')
if ($artifactVolume -notin $volumeNames) {
    throw "Requested WPE artifact volume is missing: $artifactVolume"
}
if ($DepsVolume -notin $volumeNames) {
    throw "Dependency volume is missing: $DepsVolume"
}

if ($RuntimeVolume -notin $volumeNames) {
    docker volume create $RuntimeVolume | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Could not create volume: $RuntimeVolume" }
}
$existingRuntime = docker run --rm `
    --mount type=volume,src=$RuntimeVolume,dst=/runtime,readonly `
    $image find /runtime -mindepth 1 -print -quit
if ($LASTEXITCODE -ne 0) { throw "Could not inspect runtime volume: $RuntimeVolume" }
if ($existingRuntime) { throw "Fresh runtime volume is not empty: $RuntimeVolume" }
if (docker ps -a --format '{{.Names}}' | Select-String -SimpleMatch $container) {
    throw "Unexpected existing container: $container"
}
$requireWebAssemblyValue = if ($RequireWebAssembly) { '1' } else { '0' }
$requireBrotliValue = if ($RequireBrotli) { '1' } else { '0' }
$requireWorkerRuntimeR2Value = if ($RequireWorkerRuntimeR2) { '1' } else { '0' }

docker create --name $container `
    --env "BB10_BUILD_FLAVOR=$BuildFlavor" `
    --env "BB10_REQUIRE_WASM_LLINT=$requireWebAssemblyValue" `
    --env "BB10_REQUIRE_BROTLI=$requireBrotliValue" `
    --env "BB10_REQUIRE_WORKER_RUNTIME_R2=$requireWorkerRuntimeR2Value" `
    --mount type=volume,src=bb10browser-2444-toolchain-r1,dst=/toolchain,readonly `
    --mount type=volume,src=$DepsVolume,dst=/deps,readonly `
    --mount type=volume,src=$artifactVolume,dst=/artifacts,readonly `
    --mount type=volume,src=$RuntimeVolume,dst=/runtime `
    $image bash -lc "sed -i 's/\r$//' /project/tools/runtime/assemble-runtime.sh && bash /project/tools/runtime/assemble-runtime.sh" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not create runtime assembly container' }

try {
    New-Item -ItemType Directory -Force $copyStage | Out-Null
    & git -C $root archive --format=tar --output=$copyArchive HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Could not archive tracked app source' }
    & tar -xf $copyArchive -C $copyStage
    if ($LASTEXITCODE -ne 0) { throw 'Could not expand tracked app source archive' }
    docker cp "$copyStage\." "${container}:/project"
    if ($LASTEXITCODE -ne 0) { throw 'docker cp into runtime assembly container failed' }

    $mountTypes = docker inspect --format '{{range .Mounts}}{{println .Type}}{{end}}' $container
    if ($mountTypes | Select-String -SimpleMatch 'bind') {
        throw 'Bind mount detected; refusing to build'
    }

    docker start --attach $container
    if ($LASTEXITCODE -ne 0) { throw 'Runtime assembly failed' }

    if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
    New-Item -ItemType Directory -Force $staging | Out-Null
    docker cp "${container}:/runtime/." $staging
    if ($LASTEXITCODE -ne 0) { throw 'docker cp from runtime volume failed' }
}
finally {
    docker rm -f $container | Out-Null
    if (Test-Path $copyStage) { Remove-Item -Recurse -Force $copyStage }
    if (Test-Path $copyArchive) { Remove-Item -Force $copyArchive }
}

New-Item -ItemType Directory -Force (Join-Path $staging 'lib\gio\modules') | Out-Null
New-Item -ItemType Directory -Force (Join-Path $staging 'data') | Out-Null
New-Item -ItemType Directory -Force (Join-Path $staging 'lib\build-provenance') | Out-Null

Copy-Item (Join-Path $TlsRuntimeRoot 'lib\gio\modules\libgioopenssl.so') (Join-Path $staging 'lib\gio\modules')
foreach ($library in @('libssl.so.1.1', 'libcrypto.so.1.1', 'libintl.so.1')) {
    Copy-Item (Join-Path $TlsRuntimeRoot "lib\$library") (Join-Path $staging 'lib')
}
Copy-Item (Join-Path $TlsRuntimeRoot 'cacert.pem') (Join-Path $staging 'lib\cacert.pem')
Copy-Item (Join-Path $root 'config\settings.conf') (Join-Path $staging 'data\settings.conf')
$tlsManifestPath = Join-Path $TlsRuntimeRoot 'SHA256SUMS.txt'
$tlsManifestHash = (Get-FileHash -Algorithm SHA256 $tlsManifestPath).Hash.ToLowerInvariant()
Copy-Item $tlsManifestPath (Join-Path $staging 'lib\build-provenance\TLS_INPUT_SHA256SUMS.txt')
$appCommit = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) { throw 'Could not resolve app source commit' }
$scrollV11ManifestFile = Join-Path $staging `
    'lib\build-provenance\SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt'
$scrollV11HashManifestFile = Join-Path $staging `
    'lib\build-provenance\scroll-priority-v11-sha256.txt'
$scrollV11StagedHashManifestFile = Join-Path $staging `
    'lib\build-provenance\scroll-priority-v11-staged-sha256.txt'
foreach ($requiredV11Provenance in @(
    $scrollV11ManifestFile,
    $scrollV11HashManifestFile,
    $scrollV11StagedHashManifestFile
)) {
    if (-not (Test-Path $requiredV11Provenance)) {
        throw "Required V11 package provenance is missing: $requiredV11Provenance"
    }
}
$scrollV11EngineHashLines = @(Get-Content $scrollV11HashManifestFile |
    Where-Object {
        $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
    })
if ($scrollV11EngineHashLines.Count -ne 1) {
    throw 'V11 SHA256 manifest must identify exactly one source engine DSO'
}
$scrollV11SourceEngineSha256 = `
    ([regex]::Match($scrollV11EngineHashLines[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
$scrollV11ManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 $scrollV11ManifestFile).Hash.ToLowerInvariant()
$scrollV11HashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 $scrollV11HashManifestFile).Hash.ToLowerInvariant()
$scrollV11StagedHashLines = @(Get-Content $scrollV11StagedHashManifestFile)
$scrollV11StagedHashMatch = if ($scrollV11StagedHashLines.Count -eq 1) {
    [regex]::Match($scrollV11StagedHashLines[0],
        '^([0-9a-fA-F]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\s*$')
} else {
    $null
}
if (-not $scrollV11StagedHashMatch -or
        -not $scrollV11StagedHashMatch.Success) {
    throw 'V11 staged SHA256 manifest is malformed'
}
$scrollV11StagedEngineSha256 = `
    $scrollV11StagedHashMatch.Groups[1].Value.ToLowerInvariant()
$scrollV11StagedHashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 `
        $scrollV11StagedHashManifestFile).Hash.ToLowerInvariant()
@(
    "app_commit=$appCommit"
    "artifact_volume=$ArtifactVolume"
    "deps_volume=$DepsVolume"
    "runtime_volume=$RuntimeVolume"
    "tls_runtime_root=$TlsRuntimeRoot"
    "tls_manifest_sha256=$tlsManifestHash"
    "build_flavor=$BuildFlavor"
    "diagnostic_profile=$diagnosticProfile"
    "build_id_override=$BuildId"
    "require_webassembly=$requireWebAssemblyValue"
    "require_brotli=$requireBrotliValue"
    "require_worker_runtime_r2=$requireWorkerRuntimeR2Value"
    "runtime_webassembly_default=off"
    "idle_frame_ms_default=16"
    "memory_cache_clear_mb_default=620"
    "memory_soft_suspend_mb_default=560"
    "memory_soft_resume_mb_default=620"
    "foreground_resume_grace_ms_default=30000"
    "telegram_worker_mode_default=main"
    "telegram_legacy_idb_cleanup_default=auto"
    "telegram_cold_idb_retry_default=auto"
    "indexeddb_policy_default=known-sites"
    "slack_ua_default=supported-safari"
    "recaptcha_math_compat_default=off"
    "recaptcha_worker_mode_default=native"
    "recaptcha_handshake_timeout_ms_default=60000"
    "progressive_white_loading_default=on"
    "loading_cover_surface_ack=v4"
    "async_scroll_overlay_default=on"
    "kinetic_scroll_default=native"
    "trackpad_kinetic_idle_ms_default=60"
    "memory_resource_cache_mb_default=96"
    "nicosia_painting_threads_default=2"
    "texture_budget_mb_default=160"
    "texture_budget_range_mb=64..256"
    "scroll_priority_v11_manifest_sha256=$scrollV11ManifestSha256"
    "scroll_priority_v11_hash_manifest_sha256=$scrollV11HashManifestSha256"
    "scroll_priority_v11_source_engine_sha256=$scrollV11SourceEngineSha256"
    "scroll_priority_v11_staged_hash_manifest_sha256=$scrollV11StagedHashManifestSha256"
    "scroll_priority_v11_staged_engine_sha256=$scrollV11StagedEngineSha256"
    "scroll_raster_fast_threshold_default=0.70"
    "scroll_raster_fast_interval_ms_default=32"
    "scroll_raster_slow_interval_ms_default=16"
    "scroll_raster_active_tiles_default=1"
    "scroll_raster_idle_tiles_default=2"
    "idle_upload_tiles_default=2"
    "touch_tap_slop_px_default=2"
    "slack_captcha_probe_default=off"
    "trackpad_scroll_scale_default=135"
    "trackpad_dispatch_ms_default=8"
) | Set-Content -Encoding ASCII (Join-Path $staging 'lib\build-provenance\PACKAGE_INPUTS.txt')

$manifest = Join-Path $staging 'lib\build-provenance\runtime-windows-sha256.txt'
Get-ChildItem $staging -Recurse -File |
    Where-Object FullName -NE $manifest |
    Sort-Object FullName | ForEach-Object {
    $hash = (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLowerInvariant()
    $relative = $_.FullName.Substring($staging.Length + 1).Replace('\', '/')
    "$hash  $relative"
} | Set-Content -Encoding ASCII $manifest

. C:\bb10dev\_scripts\bb10-env.ps1
Push-Location $root
try {
    $descriptorText = [IO.File]::ReadAllText((Join-Path $root 'bar-descriptor.xml'))
    $descriptorText = $descriptorText.Replace(
        'path="staging/',
        "path=`"$stagingLeaf/")
    if ($BuildId -gt 0) {
        if ([Regex]::Matches($descriptorText,
                '<buildId>[0-9]+</buildId>').Count -ne 1) {
            throw 'BAR descriptor must contain exactly one numeric buildId'
        }
        $descriptorText = [Regex]::Replace($descriptorText,
            '<buildId>[0-9]+</buildId>', "<buildId>$BuildId</buildId>")
    }
    $buildIdMatch = [Regex]::Match($descriptorText,
        '<buildId>([0-9]+)</buildId>')
    if (-not $buildIdMatch.Success) {
        throw 'BAR descriptor has no numeric buildId'
    }
    $effectiveBuildId = [int]$buildIdMatch.Groups[1].Value
    if ($BuildFlavor -eq 'Debug') {
        $descriptorText = $descriptorText.Replace(
            '<id>com.example.BB10Browser44</id>',
            '<id>com.example.BB10Browser44Debug</id>')
        $descriptorText = $descriptorText.Replace(
            '<name>BB10Browser44</name>',
            '<name>BB10Browser44 Debug</name>')
        $descriptorText = $descriptorText.Replace(
            '<image>icon-release.png</image>',
            '<image>icon-debug.png</image>')
    }
    [IO.File]::WriteAllText($packageDescriptor, $descriptorText,
        [Text.UTF8Encoding]::new($false))
    $descriptorForPackage = Split-Path $packageDescriptor -Leaf
    $packageArgs = @('-package', $barPath, $descriptorForPackage)
    & blackberry-nativepackager @packageArgs
    if ($LASTEXITCODE -ne 0) { throw 'BAR packaging failed' }
    & (Join-Path $PSScriptRoot 'Audit-WPE2444Bar.ps1') `
        -BarRel $OutputBar -StagingDir $staging `
        -ExpectedBuildId $effectiveBuildId -ExpectedFlavor $BuildFlavor
}
finally {
    Pop-Location
}

$barHash = (Get-FileHash -Algorithm SHA256 $barPath).Hash
$engineFile = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
$settingsFile = Join-Path $staging 'data\settings.conf'
$entryFile = Join-Path $staging 'BB10Browser44'
$provenance = [pscustomobject]@{
    app_commit = $appCommit
    build_id = $effectiveBuildId
    artifact_volume = $ArtifactVolume
    deps_volume = $DepsVolume
    runtime_volume = $RuntimeVolume
    tls_runtime_root = $TlsRuntimeRoot
    tls_manifest_sha256 = $tlsManifestHash
    staging_dir = $staging
    build_flavor = $BuildFlavor
    diagnostic_profile = $diagnosticProfile
    require_webassembly = [bool]$RequireWebAssembly
    require_brotli = [bool]$RequireBrotli
    require_worker_runtime_r2 = [bool]$RequireWorkerRuntimeR2
    idle_frame_ms_default = 16
    memory_cache_clear_mb_default = 620
    memory_soft_suspend_mb_default = 560
    memory_soft_resume_mb_default = 620
    foreground_resume_grace_ms_default = 30000
    telegram_worker_mode_default = 'main'
    telegram_legacy_idb_cleanup_default = 'auto'
    telegram_cold_idb_retry_default = 'auto'
    indexeddb_policy_default = 'known-sites'
    slack_ua_default = 'supported-safari'
    recaptcha_math_compat_default = 'off'
    recaptcha_worker_mode_default = 'native'
    recaptcha_handshake_timeout_ms_default = 60000
    progressive_white_loading_default = 'on'
    loading_cover_surface_ack = 'v4'
    async_scroll_overlay_default = 'on'
    kinetic_scroll_default = 'native'
    trackpad_kinetic_idle_ms_default = 60
    memory_resource_cache_mb_default = 96
    nicosia_painting_threads_default = 2
    texture_budget_mb_default = 160
    texture_budget_range_mb = '64..256'
    scroll_priority_v11_manifest_sha256 = $scrollV11ManifestSha256
    scroll_priority_v11_hash_manifest_sha256 = $scrollV11HashManifestSha256
    scroll_priority_v11_source_engine_sha256 = $scrollV11SourceEngineSha256
    scroll_priority_v11_staged_hash_manifest_sha256 = `
        $scrollV11StagedHashManifestSha256
    scroll_priority_v11_staged_engine_sha256 = $scrollV11StagedEngineSha256
    scroll_raster_fast_threshold_default = 0.70
    scroll_raster_fast_interval_ms_default = 32
    scroll_raster_slow_interval_ms_default = 16
    scroll_raster_active_tiles_default = 1
    scroll_raster_idle_tiles_default = 2
    idle_upload_tiles_default = 2
    touch_tap_slop_px_default = 2
    slack_captcha_probe_default = 'off'
    trackpad_scroll_scale_default = 135
    trackpad_dispatch_ms_default = 8
    bar_file = (Split-Path $barPath -Leaf)
    bar_sha256 = $barHash.ToLowerInvariant()
    engine_sha256 = (Get-FileHash -Algorithm SHA256 $engineFile).Hash.ToLowerInvariant()
    settings_sha256 = (Get-FileHash -Algorithm SHA256 $settingsFile).Hash.ToLowerInvariant()
    entry_sha256 = (Get-FileHash -Algorithm SHA256 $entryFile).Hash.ToLowerInvariant()
}
$provenancePath = "$barPath.provenance.json"
$provenance | ConvertTo-Json | Set-Content -Encoding ASCII $provenancePath
"BAR=$barPath"
"BUILD_FLAVOR=$BuildFlavor"
"SHA256=$barHash"
"PROVENANCE=$provenancePath"
