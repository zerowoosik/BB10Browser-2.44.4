param(
    [string]$BerryRoot = 'C:\bb10dev\berrybrowser-wpe',
    [string]$OutputBar = 'BB10Browser44-WPE2444-Rooted.bar',
    [switch]$DevMode
)

$ErrorActionPreference = 'Stop'
$image = 'bb10browser-clang17-qnx:2444-r1'
$container = 'bb10browser44-runtime-assemble'
$runtimeVolume = 'bb10browser44-runtime-r1'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$staging = Join-Path $root 'staging'
$barPath = Join-Path $root $OutputBar

foreach ($required in @(
    (Join-Path $BerryRoot 'native\launcher'),
    (Join-Path $BerryRoot 'native\berrybrowser-wpe'),
    (Join-Path $BerryRoot 'native\gpu-probe'),
    'C:\bb10dev\BB10Browser_2444\artifacts\bootstrap-20260713-000311\install\lib\libWPEWebKit-2.0.so.1.3.5'
)) {
    if (-not (Test-Path $required)) { throw "Required input not found: $required" }
}

if (-not (docker volume ls --format '{{.Name}}' | Select-String -SimpleMatch $runtimeVolume)) {
    docker volume create $runtimeVolume | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Could not create volume: $runtimeVolume" }
}
if (docker ps -a --format '{{.Names}}' | Select-String -SimpleMatch $container) {
    throw "Unexpected existing container: $container"
}

docker create --name $container `
    --mount type=volume,src=bb10browser-2444-toolchain-r1,dst=/toolchain,readonly `
    --mount type=volume,src=bb10browser-2444-deps-r1,dst=/deps,readonly `
    --mount type=volume,src=bb10browser-2444-artifacts-r1,dst=/artifacts,readonly `
    --mount type=volume,src=$runtimeVolume,dst=/runtime `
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

New-Item -ItemType Directory -Force `
    (Join-Path $staging 'lib\gio\modules'), `
    (Join-Path $staging 'share\berrybrowser'), `
    (Join-Path $staging 'etc\fonts') | Out-Null

Copy-Item (Join-Path $BerryRoot 'native\launcher') $staging
Copy-Item (Join-Path $BerryRoot 'native\berrybrowser-wpe') $staging
Copy-Item (Join-Path $BerryRoot 'native\gpu-probe') $staging
Copy-Item (Join-Path $BerryRoot 'native\lib\libWPEBackend-screen.so.1') (Join-Path $staging 'lib')
Copy-Item (Join-Path $BerryRoot 'native\lib\libWPEBackend-default.so') (Join-Path $staging 'lib')
Copy-Item (Join-Path $BerryRoot 'native\lib\gio\modules\libgioopenssl.so') (Join-Path $staging 'lib\gio\modules')
foreach ($library in @('libssl.so.1.1', 'libcrypto.so.1.1', 'libintl.so.1')) {
    Copy-Item (Join-Path $BerryRoot "native\lib\$library") (Join-Path $staging 'lib')
}
Copy-Item (Join-Path $BerryRoot 'native\cacert.pem') $staging
Copy-Item (Join-Path $root 'resources\homepage.html') (Join-Path $staging 'share\berrybrowser\homepage.html')
Copy-Item (Join-Path $BerryRoot 'native\etc\fonts\fonts.conf') (Join-Path $staging 'etc\fonts\fonts.conf')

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
    $packageArgs = @('-package', $barPath, 'bar-descriptor.xml')
    if ($DevMode) { $packageArgs += '-devMode' }
    & blackberry-nativepackager @packageArgs
    if ($LASTEXITCODE -ne 0) { throw 'BAR packaging failed' }
}
finally {
    Pop-Location
}

$barHash = (Get-FileHash -Algorithm SHA256 $barPath).Hash
"BAR=$barPath"
"SHA256=$barHash"
