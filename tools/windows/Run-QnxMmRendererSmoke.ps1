param(
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^https://[A-Za-z0-9._/-]+$')]
    [string]$MediaUrl,
    [ValidateRange(2, 300)]
    [int]$Seconds = 20,
    [string]$DName =
        'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b',
    [ValidateSet('169.254.0.1')]
    [string]$DeviceHost = '169.254.0.1',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$image = 'bb10browser-clang17-qnx:2444-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "root@$DeviceHost"
$remoteBinary =
    '/accounts/1000/shared/misc/BB10Browser44/qnx-mmrenderer-smoke'
$stamp = Get-Date -Format 'yyyyMMddHHmmss'
$container = "bb10browser44-mmr-smoke-compile-$stamp"
$archive = Join-Path $env:TEMP "bb10browser44-mmr-smoke-$stamp.tar"
$binary = Join-Path $env:TEMP "qnx-mmrenderer-smoke-$stamp"

foreach ($required in @($plink, $pscp, $KeyPath)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Required input is missing: $required"
    }
}
if (-not (docker image inspect $image 2>$null)) {
    throw "Required Docker image is missing: $image"
}
if (-not (docker volume inspect $toolchainVolume 2>$null)) {
    throw "Required toolchain volume is missing: $toolchainVolume"
}

$compileScript = @'
set -euo pipefail
mkdir -p /project
tar -xf /project.tar -C /project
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
  /project/tools/media/qnx-mmrenderer-smoke.c \
  -o /tmp/qnx-mmrenderer-smoke \
  -L"$qnx_target/lib" -L"$qnx_target/usr/lib" -Wl,-z,now \
  -lmmrndclient -lstrm
arm-blackberry-qnx8eabi-readelf -h /tmp/qnx-mmrenderer-smoke \
  | grep -E 'Class:|Machine:|Type:'
arm-blackberry-qnx8eabi-readelf -d /tmp/qnx-mmrenderer-smoke \
  | grep NEEDED
sha256sum /tmp/qnx-mmrenderer-smoke
echo MMR_SMOKE_COMPILE_OK
'@
$compileScript = $compileScript.Replace("`r`n", "`n")

try {
    & git -C $root archive --format=tar --output=$archive HEAD
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not archive the tracked candidate source'
    }

    docker create --name $container --network none `
        --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
        $image bash -lc 'while :; do sleep 3600; done' | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not create the isolated compile container'
    }
    docker start $container | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not start the isolated compile container'
    }
    docker cp $archive "${container}:/project.tar"
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not copy the tracked source archive into the container'
    }
    docker exec $container bash -lc $compileScript
    if ($LASTEXITCODE -ne 0) {
        throw 'QNX mm-renderer probe compilation failed'
    }
    docker cp "${container}:/tmp/qnx-mmrenderer-smoke" $binary
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not copy the compiled probe out of the container'
    }

    & $pscp -batch -scp -i $KeyPath $binary "${target}:$remoteBinary"
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not upload the probe to the rooted USB device'
    }
    $processLines = @(& $plink -batch -ssh $target -i $KeyPath `
        "chmod 755 $remoteBinary; pidin ar | grep '$DName' | grep -v WPE")
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not find the running Debug browser process'
    }
    $windowGroup = ''
    foreach ($line in $processLines) {
        if ($line -match '^\s*(\d+)\s+') {
            $windowGroup = $Matches[1]
            break
        }
    }
    if (-not $windowGroup) {
        throw 'Debug browser PID/Screen window group was not found'
    }

    "MMR_SMOKE_DEVICE_GROUP=$windowGroup" | Write-Output
    $deviceCommand =
        "$remoteBinary $windowGroup $MediaUrl $Seconds"
    & $plink -batch -ssh $target -i $KeyPath $deviceCommand
    if ($LASTEXITCODE -ne 0) {
        throw 'Q20 mm-renderer playback probe failed'
    }
    "QNX_MMRENDERER_SMOKE_OK url=$MediaUrl seconds=$Seconds group=$windowGroup" |
        Write-Output
}
finally {
    if (docker ps -a --filter "name=^/${container}$" -q) {
        docker rm -f $container | Out-Null
    }
    Remove-Item -LiteralPath $archive -Force -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $binary -Force -ErrorAction SilentlyContinue
}
