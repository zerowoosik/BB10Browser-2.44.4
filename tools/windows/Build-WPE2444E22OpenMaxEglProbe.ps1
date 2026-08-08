param(
    [string]$FixtureDir = 'C:\bb10dev\E22OpenMaxEglFixtures',
    [string]$DebugBar = 'BB10Browser44-E22-OpenMAX-EGL-Debug.bar',
    [string]$ReleaseBar = 'BB10Browser44-E22-OpenMAX-EGL-Release.bar'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$image = 'bb10browser-clang17-qnx:2444-r1'
$toolchainVolume = 'bb10browser-2444-toolchain-r1'
$stamp = Get-Date -Format 'yyyyMMddHHmmss'
$container = "bb10browser44-e22-openmax-egl-$stamp"
$archive = Join-Path $env:TEMP "bb10browser44-e22-$stamp.tar"
$outputDir = Join-Path $root '.bb10-build\e22-openmax-egl'
$fixtureNames = @(
    'square-720x720-60.mp4',
    'landscape-720x404-60.mp4',
    'portrait-404x720-60.mp4',
    'square-720x720-30.mp4',
    'webkit-test-av-320x240-30.mp4'
)
$bufferQueueFixtureName = 'square-720x720-60.ts'
$allFixtureNames = @($fixtureNames) + @($bufferQueueFixtureName)
$expectedAVFixtureSha256 =
    '90417c4bcffe64860eee7d072867c0618ee9c10d768828f644f52df99663977b'

function Get-LowerSha256([string]$Path) {
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Write-Descriptor(
    [string]$Path,
    [string]$ApplicationId,
    [string]$ApplicationName,
    [string]$ExecutableName) {
    $fixtureAssets = ($allFixtureNames | ForEach-Object {
        "    <asset path=`"staging/fixtures/$_`">fixtures/$_</asset>"
    }) -join "`n"
    $xml = @"
<?xml version="1.0" encoding="utf-8" standalone="no"?>
<qnx xmlns="http://www.qnx.com/schemas/application/1.0">
    <id>$ApplicationId</id>
    <name>$ApplicationName</name>
    <versionNumber>1.0.0</versionNumber>
    <buildId>223</buildId>
    <description>Q20 OpenMAX AL URI audio/video Screen EGLImage 720-class 60fps probe</description>
    <author>BB10Browser44</author>
    <asset path="staging/$ExecutableName" entry="true" type="Qnx/Elf">$ExecutableName</asset>
    <asset path="staging/e22-display-on" type="Qnx/Elf">e22-display-on</asset>
$fixtureAssets
    <asset path="staging/e22-probe-manifest.txt">e22-probe-manifest.txt</asset>
    <initialWindow>
        <autoOrients>false</autoOrients>
        <systemChrome>none</systemChrome>
        <transparent>false</transparent>
    </initialWindow>
    <permission system="true">run_native</permission>
    <permission>access_shared</permission>
    <permission>run_when_backgrounded</permission>
</qnx>
"@
    [IO.File]::WriteAllText($Path, $xml, [Text.UTF8Encoding]::new($false))
}

foreach ($name in $fixtureNames) {
    $path = Join-Path $FixtureDir $name
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Missing E22 H.264 fixture: $path"
    }
    if ((Get-Item -LiteralPath $path).Length -lt 4096) {
        throw "E22 fixture is unexpectedly small: $path"
    }
}
$actualAVFixtureSha256 = Get-LowerSha256 (
    Join-Path $FixtureDir 'webkit-test-av-320x240-30.mp4')
if ($actualAVFixtureSha256 -cne $expectedAVFixtureSha256) {
    throw "Unexpected WebKit H.264/AAC fixture hash: $actualAVFixtureSha256"
}
if (-not (docker image inspect $image 2>$null)) {
    throw "Required Docker image is missing: $image"
}
if (-not (docker volume inspect $toolchainVolume 2>$null)) {
    throw "Required toolchain volume is missing: $toolchainVolume"
}

$compileScript = @'
set -euo pipefail
mkdir -p /project /out
tar -xf /project.tar -C /project
python3 /project/tools/media/extract-h264-annexb.py \
  --format mpegts --frame-rate 60 \
  /fixture-square-720x720-60.mp4 \
  /out/square-720x720-60.ts
test -s /out/square-720x720-60.ts
toolchain=/toolchain/qnx800
qnx_target="$toolchain/arm-blackberry-qnx8eabi"
export QNX_HOST="$toolchain/x86_64-linux"
export QNX_TARGET="$qnx_target"
export QNX_PREBUILT="$QNX_HOST/arm-blackberry-qnx8eabi"
export QNX_PREBUILT_GCCLIB="$QNX_PREBUILT/lib64/gcc/arm-blackberry-qnx8eabi/9.3.0"
export QNX_INC="$toolchain/include"
export LD_LIBRARY_PATH="$QNX_PREBUILT/lib64"
export PATH="$toolchain/bin:$PATH"
common_flags=(
  -std=gnu11 -Wall -Wextra -Werror --sysroot="$qnx_target"
  -march=armv7-a -mthumb -mfpu=neon -mfloat-abi=softfp
  -I"$toolchain/include"
  /project/tools/media/qnx-openmax-egl-probe.c
  -L"$qnx_target/lib" -L"$qnx_target/usr/lib"
  -Wl,-z,now -lOpenMAXAL -lscreen -lEGL -lGLESv2 -lbps
)
arm-blackberry-qnx8eabi-gcc -O0 -g3 -DE22_BUILD_DEBUG=1 \
  "${common_flags[@]}" \
  -o /out/e22-openmax-egl-probe-debug
arm-blackberry-qnx8eabi-gcc -O3 -DNDEBUG \
  "${common_flags[@]}" \
  -o /out/e22-openmax-egl-probe-release
arm-blackberry-qnx8eabi-gcc -std=gnu11 -O2 -Wall -Wextra -Werror \
  --sysroot="$qnx_target" -march=armv7-a -mthumb -mfpu=neon \
  -mfloat-abi=softfp -I"$toolchain/include" \
  /project/tools/device/bb10-display-on.c -o /out/e22-display-on \
  -L"$qnx_target/lib" -L"$qnx_target/usr/lib" -Wl,-z,now -lscreen
for binary in /out/e22-openmax-egl-probe-*; do
  arm-blackberry-qnx8eabi-readelf -h "$binary" \
    | grep -E 'Class:|Machine:|Type:'
  arm-blackberry-qnx8eabi-readelf -d "$binary" \
    | grep -E 'OpenMAXAL|screen|EGL|GLESv2|bps'
  arm-blackberry-qnx8eabi-nm -u "$binary" \
    | grep -E 'xaCreateEngine|screen_attach_pixmap_buffer|eglGetProcAddress'
done
sha256sum /out/e22-openmax-egl-probe-*
sha256sum /out/e22-display-on
echo E22_OPENMAX_EGL_COMPILE_OK
'@
$compileScript = $compileScript.Replace("`r`n", "`n")

New-Item -ItemType Directory -Force $outputDir | Out-Null
try {
    & git -C $root archive --format=tar --output=$archive HEAD
    if ($LASTEXITCODE -ne 0) { throw 'Could not archive E22 tracked source' }

    docker create --name $container --network none `
        --mount "type=volume,src=$toolchainVolume,dst=/toolchain,readonly" `
        $image bash -lc 'while :; do sleep 3600; done' | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not create E22 compile container' }
    docker start $container | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Could not start E22 compile container' }
    docker cp $archive "${container}:/project.tar"
    if ($LASTEXITCODE -ne 0) { throw 'Could not stage E22 source archive' }
    docker cp (Join-Path $FixtureDir 'square-720x720-60.mp4') `
        "${container}:/fixture-square-720x720-60.mp4"
    if ($LASTEXITCODE -ne 0) { throw 'Could not stage E22 Annex-B source fixture' }
    docker exec $container bash -lc $compileScript
    if ($LASTEXITCODE -ne 0) { throw 'E22 OpenMAX/EGL compilation failed' }
    docker cp "${container}:/out/e22-openmax-egl-probe-debug" `
        (Join-Path $outputDir 'e22-openmax-egl-probe-debug')
    if ($LASTEXITCODE -ne 0) { throw 'Could not retrieve E22 Debug binary' }
    docker cp "${container}:/out/e22-openmax-egl-probe-release" `
        (Join-Path $outputDir 'e22-openmax-egl-probe-release')
    if ($LASTEXITCODE -ne 0) { throw 'Could not retrieve E22 Release binary' }
    docker cp "${container}:/out/e22-display-on" `
        (Join-Path $outputDir 'e22-display-on')
    if ($LASTEXITCODE -ne 0) { throw 'Could not retrieve E22 display helper' }
    docker cp "${container}:/out/$bufferQueueFixtureName" `
        (Join-Path $outputDir $bufferQueueFixtureName)
    if ($LASTEXITCODE -ne 0) { throw 'Could not retrieve E22 MPEG-TS fixture' }

    $commit = (& git -C $root rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $commit -notmatch '^[0-9a-f]{40}$') {
        throw 'Could not resolve E22 source commit'
    }
    $flavors = @(
        [pscustomobject]@{
            Name = 'Debug'
            Id = 'com.example.BB10Browser44E22Debug'
            AppName = 'BB10Browser44 E22 Debug'
            Binary = 'e22-openmax-egl-probe-debug'
            Bar = $DebugBar
        },
        [pscustomobject]@{
            Name = 'Release'
            Id = 'com.example.BB10Browser44E22Release'
            AppName = 'BB10Browser44 E22 Release'
            Binary = 'e22-openmax-egl-probe-release'
            Bar = $ReleaseBar
        }
    )

    . C:\bb10dev\_scripts\bb10-env.ps1
    foreach ($flavor in $flavors) {
        $flavorDir = Join-Path $outputDir $flavor.Name.ToLowerInvariant()
        $staging = Join-Path $flavorDir 'staging'
        $fixtures = Join-Path $staging 'fixtures'
        New-Item -ItemType Directory -Force $fixtures | Out-Null
        Copy-Item -LiteralPath (Join-Path $outputDir $flavor.Binary) `
            -Destination (Join-Path $staging $flavor.Binary) -Force
        Copy-Item -LiteralPath (Join-Path $outputDir 'e22-display-on') `
            -Destination (Join-Path $staging 'e22-display-on') -Force
        foreach ($name in $allFixtureNames) {
            $source = if ($name -eq $bufferQueueFixtureName) {
                Join-Path $outputDir $name
            } else {
                Join-Path $FixtureDir $name
            }
            Copy-Item -LiteralPath $source `
                -Destination (Join-Path $fixtures $name) -Force
        }

        $manifestRows = [Collections.Generic.List[string]]::new()
        $manifestRows.Add('schema=e22-openmax-egl-probe-v3')
        $manifestRows.Add('status=pass')
        $manifestRows.Add("source_commit=$commit")
        $manifestRows.Add("build_flavor=$($flavor.Name)")
        $manifestRows.Add('target_max_dimensions=720x720')
        $manifestRows.Add('target_fps=60')
        $manifestRows.Add('input_modes=uri')
        $manifestRows.Add('known_unsupported_input=android-buffer-queue-mpeg2ts-avc')
        $manifestRows.Add('decoder=OpenMAXAL-AVC')
        $manifestRows.Add('audio=OpenMAXAL-output-mix-AAC')
        $manifestRows.Add('timing=OpenMAXAL-buffer-metadata-and-play-position')
        $manifestRows.Add('render=screen-buffer-eglimage-gles2')
        $manifestRows.Add('ownership=glFinish-before-Done')
        $manifestRows.Add("entry_sha256=$(Get-LowerSha256 (Join-Path $staging $flavor.Binary))")
        $manifestRows.Add("display_helper_sha256=$(Get-LowerSha256 (Join-Path $staging 'e22-display-on'))")
        foreach ($name in $allFixtureNames) {
            $manifestRows.Add("fixture.$name.sha256=$(Get-LowerSha256 (Join-Path $fixtures $name))")
        }
        [IO.File]::WriteAllLines((Join-Path $staging 'e22-probe-manifest.txt'),
            $manifestRows, [Text.Encoding]::ASCII)

        $descriptor = Join-Path $flavorDir 'bar-descriptor.xml'
        Write-Descriptor $descriptor $flavor.Id $flavor.AppName $flavor.Binary
        $barPath = Join-Path $root $flavor.Bar
        Push-Location $flavorDir
        try {
            & blackberry-nativepackager -package $barPath 'bar-descriptor.xml'
            if ($LASTEXITCODE -ne 0) {
                throw "E22 $($flavor.Name) BAR packaging failed"
            }
        }
        finally { Pop-Location }
        "E22_BAR_BUILT flavor=$($flavor.Name) path=$barPath sha256=$(Get-LowerSha256 $barPath)" |
            Write-Output
    }

    & (Join-Path $PSScriptRoot 'Audit-WPE2444E22OpenMaxEglProbe.ps1') `
        -DebugBar $DebugBar -ReleaseBar $ReleaseBar
    if ($LASTEXITCODE -ne 0) { throw 'E22 BAR audit failed' }
    'E22_OPENMAX_EGL_BUILD_OK' | Write-Output
}
finally {
    if (docker ps -a --filter "name=^/${container}$" -q) {
        docker rm -f $container | Out-Null
    }
    Remove-Item -LiteralPath $archive -Force -ErrorAction SilentlyContinue
}
