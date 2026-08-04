param(
    [ValidateRange(1, 2048)]
    [int]$CssWidth = 128,
    [string]$ImageUrl =
        'https://www.gstatic.com/webp/gallery/1.jpg',
    [string]$Name = 'jpeg-550x368-css128',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$safeName = $Name -replace '[^A-Za-z0-9_.-]', '_'
$stamp = "$(Get-Date -Format 'yyyyMMdd-HHmmss')-$([Guid]::NewGuid().ToString('N').Substring(0,8))"
$localDir = Join-Path $root ".device\jpeg-fixtures\$stamp-$safeName"
$localJpeg = Join-Path $localDir 'image.jpg'
$localHtml = Join-Path $localDir 'index.html'
$resultJson = Join-Path $localDir 'result.json'
$remoteDir =
    "/accounts/1000/shared/misc/BB10Browser44/jpeg-fixtures/$stamp-$safeName"
$remoteJpeg = "$remoteDir/image.jpg"
$remoteHtml = "$remoteDir/index.html"

if ($safeName -notmatch '^[A-Za-z0-9_.-]{1,80}$') {
    throw 'Fixture name must contain at least one safe character and fit 80 characters'
}
$uri = [Uri]$ImageUrl
if ($uri.Scheme -cne 'https' -or
        [string]::IsNullOrWhiteSpace($uri.Host)) {
    throw 'ImageUrl must be an absolute HTTPS URL'
}
foreach ($required in @($plink, $pscp, $KeyPath)) {
    if (-not (Test-Path $required -PathType Leaf)) {
        throw "Required path not found: $required"
    }
}

function Invoke-Device {
    param([Parameter(Mandatory = $true)][string]$Command)
    if ($Command -match
            '(?i)(^|[;&|]\s*)(?:/[^\s;]+/)?(?:rm|[a-z]*mdir|unlink)(?:\s|$)') {
        throw 'JPEG fixture staging rejected a destructive device command'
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
        throw "Device command failed rc=$rc"
    }
    return @($output | ForEach-Object { "$_" })
}

New-Item -ItemType Directory -Force $localDir | Out-Null
[Net.ServicePointManager]::SecurityProtocol =
    [Net.SecurityProtocolType]::Tls12
$client = [Net.WebClient]::new()
try {
    $client.Headers['User-Agent'] =
        'BB10Browser44-JPEG-Fixture/1.0 (device-local performance test)'
    $client.DownloadFile($uri, $localJpeg)
}
finally {
    $client.Dispose()
}
$jpegBytes = [IO.File]::ReadAllBytes($localJpeg)
if ($jpegBytes.Length -lt 4 -or
        $jpegBytes[0] -ne 0xFF -or
        $jpegBytes[1] -ne 0xD8 -or
        $jpegBytes[2] -ne 0xFF) {
    throw "Fixture download is not a JPEG: bytes=$($jpegBytes.Length)"
}
$jpegBase64 = [Convert]::ToBase64String($jpegBytes)

$html = @"
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>jpeg-pending</title>
<style>
html,body { margin: 0; background: #eee; }
img { display: block; width: ${CssWidth}px; height: auto; margin: 16px; }
</style>
</head>
<body>
<p id="status">jpeg-fixture-pending</p>
<img id="fixture" alt="jpeg-fixture">
<script>
(function(){
  var raw=atob('$jpegBase64'), bytes=new Uint8Array(raw.length), n;
  for(n=0;n<raw.length;n++) bytes[n]=raw.charCodeAt(n);
  var image=document.getElementById('fixture');
  var status=document.getElementById('status');
  function done(value){ status.textContent=value; document.title=value; }
  image.onload=function(){done('jpeg-loaded-'+image.naturalWidth+'x'+image.naturalHeight);};
  image.onerror=function(){done('jpeg-error');};
  image.src=URL.createObjectURL(new Blob([bytes],{type:'image/jpeg'}));
})();
</script>
</body>
</html>
"@
[IO.File]::WriteAllText($localHtml, $html, [Text.Encoding]::UTF8)

Invoke-Device (
    "mkdir -p $remoteDir; " +
    "test ! -e $remoteHtml; test ! -e $remoteJpeg") | Out-Null
foreach ($upload in @(
        [pscustomobject]@{ Local = $localJpeg; Remote = $remoteJpeg },
        [pscustomobject]@{ Local = $localHtml; Remote = $remoteHtml })) {
    & $pscp -batch -scp -i $KeyPath $upload.Local `
        "${target}:$($upload.Remote)" | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Could not upload fixture file: $($upload.Remote)"
    }
}
$deviceEvidence = Invoke-Device (
    "chmod 644 $remoteJpeg $remoteHtml; sync; " +
    "wc -c $remoteJpeg $remoteHtml")

$result = [ordered]@{
    schema = 'wpe2444-device-local-jpeg-fixture-v1'
    name = $safeName
    css_width = $CssWidth
    jpeg_bytes = $jpegBytes.Length
    jpeg_embedded_in_html = $true
    jpeg_transport = 'blob-url'
    jpeg_sha256 =
        (Get-FileHash -Algorithm SHA256 $localJpeg).Hash.ToLowerInvariant()
    html_sha256 =
        (Get-FileHash -Algorithm SHA256 $localHtml).Hash.ToLowerInvariant()
    start_url = "file://$remoteHtml"
    remote_directory = $remoteDir
    device_evidence = @($deviceEvidence)
    local_directory = "$localDir"
}
$result | ConvertTo-Json -Depth 4 |
    Set-Content -Encoding ASCII $resultJson
$result | ConvertTo-Json -Depth 4 -Compress | Write-Output
"WPE2444_DEVICE_LOCAL_JPEG_FIXTURE_OK result=$resultJson"
