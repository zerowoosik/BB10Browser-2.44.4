param(
    [string]$TlsRuntimeRoot = 'C:\bb10dev\berrybrowser-wpe\native',
    [string]$OutputBar = '',
    [string]$ArtifactVolume = 'bb10browser-2444-artifacts-p3-network-cache-r1',
    [string]$DepsVolume = 'bb10browser-2444-deps-p3-network-cache-r1',
    [string]$RuntimeVolume = '',
    [string]$ContainerName = '',
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor = 'Debug'
)

$ErrorActionPreference = 'Stop'
$image = 'bb10browser-clang17-qnx:2444-r1'
$flavorKey = $BuildFlavor.ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar = "BB10Browser44-WPE2444-B48-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($RuntimeVolume)) {
    $RuntimeVolume = "bb10browser44-runtime-b48-$flavorKey-r1"
}
if ([string]::IsNullOrWhiteSpace($ContainerName)) {
    $ContainerName = "bb10browser44-runtime-b48-$flavorKey-assemble"
}
$container = $ContainerName
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$staging = Join-Path $root 'staging'
$barPath = Join-Path $root $OutputBar
$packageDescriptor = Join-Path $root 'bar-descriptor.package.xml'

foreach ($required in @(
    (Join-Path $TlsRuntimeRoot 'lib\gio\modules\libgioopenssl.so'),
    (Join-Path $TlsRuntimeRoot 'lib\libssl.so.1.1'),
    (Join-Path $TlsRuntimeRoot 'lib\libcrypto.so.1.1'),
    (Join-Path $TlsRuntimeRoot 'lib\libintl.so.1'),
    (Join-Path $TlsRuntimeRoot 'cacert.pem')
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
if (docker ps -a --format '{{.Names}}' | Select-String -SimpleMatch $container) {
    throw "Unexpected existing container: $container"
}

docker create --name $container `
    --env "BB10_BUILD_FLAVOR=$BuildFlavor" `
    --mount type=volume,src=bb10browser-2444-toolchain-r1,dst=/toolchain,readonly `
    --mount type=volume,src=$DepsVolume,dst=/deps,readonly `
    --mount type=volume,src=$artifactVolume,dst=/artifacts,readonly `
    --mount type=volume,src=$RuntimeVolume,dst=/runtime `
    $image bash -lc "sed -i 's/\r$//' /project/tools/runtime/assemble-runtime.sh && bash /project/tools/runtime/assemble-runtime.sh" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not create runtime assembly container' }

try {
    docker cp "$root\." "${container}:/project"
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
$appCommit = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0) { throw 'Could not resolve app source commit' }
@(
    "app_commit=$appCommit"
    "artifact_volume=$ArtifactVolume"
    "deps_volume=$DepsVolume"
    "runtime_volume=$RuntimeVolume"
    "build_flavor=$BuildFlavor"
) | Set-Content -Encoding ASCII (Join-Path $staging 'lib\build-provenance\PACKAGE_INPUTS.txt')

$manifest = Join-Path $staging 'runtime-windows-sha256.txt'
Get-ChildItem $staging -Recurse -File | Sort-Object FullName | ForEach-Object {
    $hash = (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLowerInvariant()
    $relative = $_.FullName.Substring($staging.Length + 1).Replace('\', '/')
    "$hash  $relative"
} | Set-Content -Encoding ASCII $manifest

. C:\bb10dev\_scripts\bb10-env.ps1
Push-Location $root
try {
    if (Test-Path $barPath) { Remove-Item -Force $barPath }
    $descriptorForPackage = 'bar-descriptor.xml'
    if ($BuildFlavor -eq 'Debug') {
        $descriptorText = [IO.File]::ReadAllText((Join-Path $root 'bar-descriptor.xml'))
        $descriptorText = $descriptorText.Replace(
            '<id>com.example.BB10Browser44</id>',
            '<id>com.example.BB10Browser44Debug</id>')
        $descriptorText = $descriptorText.Replace(
            '<name>BB10Browser44</name>',
            '<name>BB10Browser44 Debug</name>')
        $descriptorText = $descriptorText.Replace(
            '<image>icon-release.png</image>',
            '<image>icon-debug.png</image>')
        [IO.File]::WriteAllText($packageDescriptor, $descriptorText,
            [Text.UTF8Encoding]::new($false))
        $descriptorForPackage = Split-Path $packageDescriptor -Leaf
    }
    $packageArgs = @('-package', $barPath, $descriptorForPackage)
    & blackberry-nativepackager @packageArgs
    if ($LASTEXITCODE -ne 0) { throw 'BAR packaging failed' }
    & (Join-Path $PSScriptRoot 'Audit-WPE2444Bar.ps1') -BarRel $OutputBar
}
finally {
    if (Test-Path $packageDescriptor) { Remove-Item -Force $packageDescriptor }
    Pop-Location
}

$barHash = (Get-FileHash -Algorithm SHA256 $barPath).Hash
$engineFile = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
$settingsFile = Join-Path $staging 'data\settings.conf'
$entryFile = Join-Path $staging 'BB10Browser44'
$provenance = [pscustomobject]@{
    app_commit = $appCommit
    artifact_volume = $ArtifactVolume
    deps_volume = $DepsVolume
    runtime_volume = $RuntimeVolume
    build_flavor = $BuildFlavor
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
