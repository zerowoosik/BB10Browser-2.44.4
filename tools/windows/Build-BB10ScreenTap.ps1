param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$docker = 'C:\Program Files\Docker\Docker\resources\bin\docker.exe'
$image = 'bb10browser-clang17-qnx:2444-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$outputDirectory = Join-Path $root '.device\tools'
$output = Join-Path $outputDirectory 'bb10-screen-tap'

foreach ($required in @($docker, (Join-Path $root `
        'tools\device\bb10-screen-tap.c'))) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing Screen tap build input: $required"
    }
}
New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null

$oldDockerConfig = $env:DOCKER_CONFIG
$oldPath = $env:PATH
try {
    $env:DOCKER_CONFIG = 'C:\bb10dev\.docker-codex'
    $env:PATH = 'C:\Windows\System32;C:\Windows;' +
        'C:\Windows\System32\Wbem;' +
        'C:\Windows\System32\WindowsPowerShell\v1.0'

    & $docker image inspect $image *> $null
    if ($LASTEXITCODE -ne 0) { throw "Missing Docker image: $image" }
    & $docker volume inspect $toolchainVolume *> $null
    if ($LASTEXITCODE -ne 0) {
        throw "Missing QNX toolchain volume: $toolchainVolume"
    }

    $compile = @'
set -euo pipefail
toolchain=/toolchain/qnx800
qnx_target="$toolchain/arm-blackberry-qnx8eabi"
export QNX_HOST="$toolchain/x86_64-linux"
export QNX_TARGET="$qnx_target"
export QNX_PREBUILT="$QNX_HOST/arm-blackberry-qnx8eabi"
export QNX_PREBUILT_GCCLIB="$QNX_PREBUILT/lib64/gcc/arm-blackberry-qnx8eabi/9.3.0"
export QNX_INC="$toolchain/include"
export LD_LIBRARY_PATH="$QNX_PREBUILT/lib64"
export PATH="$toolchain/bin:$PATH"
arm-blackberry-qnx8eabi-gcc -std=gnu11 -O2 -Wall -Wextra -Werror \
  --sysroot="$qnx_target" -march=armv7-a -mthumb -mfpu=neon \
  -mfloat-abi=softfp -I"$toolchain/include" \
  /project/tools/device/bb10-screen-tap.c \
  -L"$qnx_target/lib" -L"$qnx_target/usr/lib" -Wl,-z,now -lscreen \
  -o /project/.device/tools/bb10-screen-tap
arm-blackberry-qnx8eabi-readelf -h /project/.device/tools/bb10-screen-tap \
  | grep -E 'Class:|Machine:|Type:'
arm-blackberry-qnx8eabi-readelf -d /project/.device/tools/bb10-screen-tap \
  | grep -E 'libscreen|libc'
sha256sum /project/.device/tools/bb10-screen-tap
echo BB10_SCREEN_TAP_BUILD_OK=1
'@
    $compile = $compile.Replace("`r`n", "`n")
    $projectMount = "${root}:/project"
    $toolchainMount = "${toolchainVolume}:/toolchain"
    & $docker run --rm `
        -v $projectMount `
        -v $toolchainMount `
        -w /project `
        $image bash -lc $compile
    if ($LASTEXITCODE -ne 0) { throw 'Screen tap Docker build failed' }
}
finally {
    $env:DOCKER_CONFIG = $oldDockerConfig
    $env:PATH = $oldPath
}

if (-not (Test-Path -LiteralPath $output -PathType Leaf) -or
        (Get-Item -LiteralPath $output).Length -lt 4096) {
    throw "Screen tap output is missing or too small: $output"
}

$sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $output).
    Hash.ToLowerInvariant()
Write-Output "BB10_SCREEN_TAP_ARTIFACT_OK=1 path=$output sha256=$sha256"
