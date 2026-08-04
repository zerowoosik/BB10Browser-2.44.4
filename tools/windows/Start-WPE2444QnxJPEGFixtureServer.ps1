param(
    [ValidateRange(1024, 65535)]
    [int]$Port = 18080,
    [ValidateRange(2, 128)]
    [int]$MaximumRequests = 12,
    [ValidateRange(10, 1800)]
    [int]$IdleSeconds = 300,
    [ValidateRange(1, 2048)]
    [int]$CssWidth = 128,
    [string]$ImageUrl =
        'https://www.gstatic.com/webp/gallery/1.jpg',
    [string]$Name = 'e8-r2-jpeg-fixture',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$image = 'bb10browser-clang17-qnx:2444-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$safeName = $Name -replace '[^A-Za-z0-9_.-]', '_'
$stamp = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$([Guid]::NewGuid().ToString('N').Substring(0,8))"
$work = Join-Path $root ".device\qnx-jpeg-fixture-servers\$stamp-$safeName"
$archive = Join-Path $work 'source.tar'
$binary = Join-Path $work 'qnx-jpeg-fixture-server'
$jpeg = Join-Path $work 'image.jpg'
$resultJson = Join-Path $work 'result.json'
$container = "bb10browser44-qnx-jpeg-compile-$stamp"
$remoteDir =
    "/accounts/1000/shared/misc/BB10Browser44/jpeg-servers/$stamp-$safeName"
$remoteBinary = "/var/tmp/bb10browser44-qnx-jpeg-fixture-$stamp"
$remoteJpeg = "$remoteDir/image.jpg"
$remoteLog = "$remoteDir/server.log"
$remoteReady = "$remoteDir/ready.txt"

if ($safeName -notmatch '^[A-Za-z0-9_.-]{1,80}$') {
    throw 'Fixture server name must contain safe characters and fit 80 characters'
}
$uri = [Uri]$ImageUrl
if ($uri.Scheme -cne 'https' -or
        [string]::IsNullOrWhiteSpace($uri.Host)) {
    throw 'ImageUrl must be an absolute HTTPS URL'
}
foreach ($required in @($plink, $pscp, $KeyPath)) {
    if (-not (Test-Path $required -PathType Leaf)) {
        throw "Required input is missing: $required"
    }
}
if (-not (docker image inspect $image 2>$null)) {
    throw "Required Docker image is missing: $image"
}
if (-not (docker volume inspect $toolchainVolume 2>$null)) {
    throw "Required toolchain volume is missing: $toolchainVolume"
}

function Invoke-Device {
    param([Parameter(Mandatory = $true)][string]$Command)
    if ($Command -match
            '(?i)(^|[;&|]\s*)(?:/[^\s;]+/)?(?:rm|[a-z]*mdir|unlink)(?:\s|$)') {
        throw 'QNX JPEG fixture server rejected a destructive device command'
    }
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $plink -batch -ssh $target -i $KeyPath $Command 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if ($rc -ne 0) {
        throw "Device command failed rc=$rc output=$($output -join ' | ')"
    }
    return @($output | ForEach-Object { "$_" })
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
  -mfloat-abi=softfp \
  /project/tools/device/qnx-jpeg-fixture-server.c \
  -o /tmp/qnx-jpeg-fixture-server -Wl,-z,relro -Wl,-z,now
arm-blackberry-qnx8eabi-readelf -h /tmp/qnx-jpeg-fixture-server \
  | grep -E 'Class:|Machine:|Type:'
sha256sum /tmp/qnx-jpeg-fixture-server
echo QNX_JPEG_FIXTURE_COMPILE_OK
'@
$compileScript = $compileScript.Replace("`r`n", "`n")

New-Item -ItemType Directory -Force $work | Out-Null
$client = [Net.WebClient]::new()
try {
    [Net.ServicePointManager]::SecurityProtocol =
        [Net.SecurityProtocolType]::Tls12
    $client.Headers['User-Agent'] =
        'BB10Browser44-JPEG-Fixture/1.0 (QNX localhost performance test)'
    $client.DownloadFile($uri, $jpeg)
}
finally {
    $client.Dispose()
}
$jpegBytes = [IO.File]::ReadAllBytes($jpeg)
if ($jpegBytes.Length -lt 4 -or
        $jpegBytes[0] -ne 0xFF -or
        $jpegBytes[1] -ne 0xD8 -or
        $jpegBytes[2] -ne 0xFF) {
    throw "Fixture download is not a JPEG: bytes=$($jpegBytes.Length)"
}

try {
    & git -C $root archive --format=tar --output=$archive HEAD
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not archive tracked fixture server source'
    }
    docker create --name $container --network none `
        --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
        $image bash -lc 'while :; do sleep 3600; done' | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not create isolated QNX compile container'
    }
    docker start $container | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not start isolated QNX compile container'
    }
    docker cp $archive "${container}:/project.tar" | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not copy source archive into QNX compile container'
    }
    docker exec $container bash -lc $compileScript
    if ($LASTEXITCODE -ne 0) {
        throw 'QNX JPEG fixture server compilation failed'
    }
    docker cp "${container}:/tmp/qnx-jpeg-fixture-server" $binary | Out-Null
    if ($LASTEXITCODE -ne 0 -or
            -not (Test-Path $binary -PathType Leaf)) {
        throw 'Could not copy compiled fixture server from container'
    }

    Invoke-Device (
        "mkdir -p $remoteDir; " +
        "test ! -e $remoteBinary; test ! -e $remoteJpeg; " +
        "test ! -e $remoteLog; test ! -e $remoteReady") | Out-Null
    foreach ($upload in @(
            [pscustomobject]@{ Local = $binary; Remote = $remoteBinary },
            [pscustomobject]@{ Local = $jpeg; Remote = $remoteJpeg })) {
        & $pscp -batch -scp -i $KeyPath $upload.Local `
            "${target}:$($upload.Remote)" | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Could not upload fixture server input: $($upload.Remote)"
        }
    }

    $launchCommand =
        "chmod 755 $remoteBinary; chmod 644 $remoteJpeg; sync; " +
        "$remoteBinary $remoteJpeg $Port $MaximumRequests $IdleSeconds " +
        "$CssWidth $remoteReady > $remoteLog 2>&1 & " +
        "echo FIXTURE_PID=`$!"
    $launchLines = @(Invoke-Device $launchCommand)
    $fixturePid = 0L
    foreach ($launchLine in $launchLines) {
        if ("$launchLine" -match '^FIXTURE_PID=([0-9]+)$') {
            $fixturePid = [int64]$Matches[1]
        }
    }
    if ($fixturePid -le 0) {
        throw 'QNX JPEG fixture server PID was not reported'
    }

    $readyCommand = (
        'i=0; while [ "$i" -lt 30 ]; do ' +
        'if [ -f {0} ]; then cat {0}; exit 0; fi; ' +
        'sleep 1; i=$(expr "$i" + 1); done; ' +
        'cat {1} 2>/dev/null; exit 1') -f $remoteReady, $remoteLog
    $readyLines = @(Invoke-Device $readyCommand)
    if (@($readyLines | Where-Object {
                "$_" -match '^pid=[0-9]+ port=[0-9]+ jpeg_bytes=[0-9]+$'
            }).Count -ne 1) {
        throw 'QNX JPEG fixture server readiness evidence is malformed'
    }
    $processEvidence = @(Invoke-Device (
        "pidin -p $fixturePid -F %a,%n 2>/dev/null | sed -n '2p'"))
    if (@($processEvidence | Where-Object {
                "$_" -match 'qnx-jpeg-fixture-server'
            }).Count -ne 1) {
        throw 'QNX JPEG fixture server process is not alive after readiness'
    }

    $result = [ordered]@{
        schema = 'wpe2444-qnx-localhost-jpeg-fixture-v1'
        name = $safeName
        start_url = "http://127.0.0.1:$Port/"
        port = $Port
        maximum_requests = $MaximumRequests
        idle_seconds = $IdleSeconds
        css_width = $CssWidth
        fixture_pid = $fixturePid
        jpeg_bytes = $jpegBytes.Length
        jpeg_sha256 =
            (Get-FileHash -Algorithm SHA256 $jpeg).Hash.ToLowerInvariant()
        binary_sha256 =
            (Get-FileHash -Algorithm SHA256 $binary).Hash.ToLowerInvariant()
        remote_directory = $remoteDir
        remote_log = $remoteLog
        remote_ready = $remoteReady
        readiness = @($readyLines)
        process_evidence = @($processEvidence)
        local_directory = "$work"
    }
    $result | ConvertTo-Json -Depth 5 |
        Set-Content -Encoding ASCII $resultJson
    $result | ConvertTo-Json -Depth 5 -Compress | Write-Output
    "WPE2444_QNX_LOCALHOST_JPEG_FIXTURE_OK result=$resultJson"
}
finally {
    if (docker ps -a --filter "name=^/${container}$" -q) {
        docker rm -f $container | Out-Null
    }
}
