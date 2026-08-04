param(
    [ValidateRange(1024, 65535)]
    [int]$Port = 18080,
    [ValidateRange(30, 600)]
    [int]$LifetimeSeconds = 180,
    [ValidateRange(1, 2048)]
    [int]$CssWidth = 128,
    [string]$ImageUrl =
        'https://upload.wikimedia.org/wikipedia/commons/thumb/3/3f/Fronalpstock_big.jpg/1024px-Fronalpstock_big.jpg'
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$uri = [Uri]$ImageUrl
if ($uri.Scheme -cne 'https' -or [string]::IsNullOrWhiteSpace($uri.Host)) {
    throw 'ImageUrl must be an absolute HTTPS URL'
}

[Net.ServicePointManager]::SecurityProtocol =
    [Net.SecurityProtocolType]::Tls12
$client = [Net.WebClient]::new()
try {
    $client.Headers['User-Agent'] =
        'BB10Browser44-JPEG-Fixture/1.0 (local performance test)'
    $jpegBytes = $client.DownloadData($uri)
}
finally {
    $client.Dispose()
}
if ($jpegBytes.Length -lt 4 -or
        $jpegBytes[0] -ne 0xFF -or
        $jpegBytes[1] -ne 0xD8 -or
        $jpegBytes[2] -ne 0xFF) {
    throw "Fixture download is not a JPEG: bytes=$($jpegBytes.Length)"
}

$html = @"
<!doctype html>
<html>
<head>
<meta name="viewport" content="width=device-width,initial-scale=1">
<style>
html,body { margin: 0; background: #eee; }
img { display: block; width: ${CssWidth}px; height: auto; margin: 16px; }
</style>
</head>
<body><img src="/image.jpg" alt="jpeg-fixture"></body>
</html>
"@
$htmlBytes = [Text.Encoding]::UTF8.GetBytes($html)
$listener = [Net.Sockets.TcpListener]::new(
    [Net.IPAddress]::Any, $Port)
$listener.Start()
$deadline = [DateTime]::UtcNow.AddSeconds($LifetimeSeconds)
Write-Output (
    'WPE2444_JPEG_FIXTURE_SERVER_READY ' +
    "port=$Port lifetime_seconds=$LifetimeSeconds " +
    "css_width=$CssWidth jpeg_bytes=$($jpegBytes.Length)")

try {
    while ([DateTime]::UtcNow -lt $deadline) {
        if (-not $listener.Pending()) {
            Start-Sleep -Milliseconds 100
            continue
        }

        $socket = $listener.AcceptTcpClient()
        $reader = $null
        $stream = $null
        try {
            $stream = $socket.GetStream()
            $reader = [IO.StreamReader]::new(
                $stream, [Text.Encoding]::ASCII, $false, 1024, $true)
            $requestLine = $reader.ReadLine()
            while ($true) {
                $line = $reader.ReadLine()
                if ($null -eq $line -or $line.Length -eq 0) {
                    break
                }
            }

            if ($requestLine -match '^GET /image[.]jpg(?:[? ]|$)') {
                $payload = $jpegBytes
                $contentType = 'image/jpeg'
            }
            else {
                $payload = $htmlBytes
                $contentType = 'text/html; charset=utf-8'
            }

            $crlf = [string][char]13 + [char]10
            $header = 'HTTP/1.1 200 OK' + $crlf +
                'Content-Type: ' + $contentType + $crlf +
                'Content-Length: ' + $payload.Length + $crlf +
                'Cache-Control: no-store' + $crlf +
                'Connection: close' + $crlf + $crlf
            $headerBytes = [Text.Encoding]::ASCII.GetBytes($header)
            $stream.Write($headerBytes, 0, $headerBytes.Length)
            $stream.Write($payload, 0, $payload.Length)
            $stream.Flush()
        }
        finally {
            if ($null -ne $reader) { $reader.Dispose() }
            if ($null -ne $stream) { $stream.Dispose() }
            $socket.Close()
        }
    }
}
finally {
    $listener.Stop()
}

Write-Output 'WPE2444_JPEG_FIXTURE_SERVER_STOPPED'
