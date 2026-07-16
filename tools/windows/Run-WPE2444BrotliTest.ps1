param(
    # Windows-side USB interface used only to host the temporary HTTP endpoint.
    # This is not a device SSH/PSCP address.
    [string]$HostAddress = '169.254.0.2',
    [ValidateRange(1024, 65535)]
    [int]$Port = 17844,
    # BB10 device SSH/PSCP endpoint. Device operations must always use .1.
    [string]$DeviceHost = '169.254.0.1'
)

$ErrorActionPreference = 'Stop'
$siteRunner = Join-Path $PSScriptRoot 'Run-WPE2444SiteTest.ps1'
if (-not (Test-Path $siteRunner)) { throw "Site runner not found: $siteRunner" }
if ($DeviceHost -ne '169.254.0.1') {
    throw 'BB10 USB device SSH/PSCP operations are restricted to 169.254.0.1'
}

# Brotli quality=5 encoding of:
# <!doctype html><meta charset=utf-8><title>BB10 Brotli OK</title>
# <body>BB10_BROTLI_DECODE_OK</body>
$payloadBase64 = 'G2EAAMTaOa0/LIrNgOEwiPqS/TellBJOOXAoqmUYSEx3vKdshGqob58l7H41Qhe8/X9T2VB5AEYT7nl7Edf5MG5EwD8FnUcrknJkSGIg'
$server = Start-Job -ScriptBlock {
    param($ListenAddress, $ListenPort, $BodyBase64)
    $listener = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Parse($ListenAddress), $ListenPort)
    $listener.Start()
    try {
        "BROTLI_TEST_SERVER_READY address=$ListenAddress port=$ListenPort"
        $deadline = [DateTime]::UtcNow.AddMinutes(3)
        $served = $false
        while (-not $served -and [DateTime]::UtcNow -lt $deadline) {
            if (-not $listener.Pending()) {
                Start-Sleep -Milliseconds 50
                continue
            }
            $client = $listener.AcceptTcpClient()
            try {
                $stream = $client.GetStream()
                $stream.ReadTimeout = 5000
                $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::ASCII, $false, 1024, $true)
                $requestLine = $reader.ReadLine()
                while ($null -ne $requestLine -and $requestLine.Length -gt 0) {
                    $line = $reader.ReadLine()
                    if ($null -eq $line -or $line.Length -eq 0) { break }
                }
                if ($requestLine -notmatch '^GET\s+') { continue }
                $body = [Convert]::FromBase64String($BodyBase64)
                $headerText = "HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nContent-Encoding: br`r`nCache-Control: no-store`r`nContent-Length: $($body.Length)`r`nConnection: close`r`n`r`n"
                $header = [Text.Encoding]::ASCII.GetBytes($headerText)
                $stream.Write($header, 0, $header.Length)
                $stream.Write($body, 0, $body.Length)
                $stream.Flush()
                $served = $true
                "BROTLI_TEST_SERVER_SERVED bytes=$($body.Length) port=$ListenPort"
            }
            catch {
                "BROTLI_TEST_SERVER_CLIENT_ERROR message=$($_.Exception.Message)"
            }
            finally {
                $client.Close()
            }
        }
        if (-not $served) { throw 'Brotli test server timed out without an HTTP request' }
    }
    finally {
        $listener.Stop()
    }
} -ArgumentList $HostAddress, $Port, $payloadBase64

try {
    $ready = $false
    for ($i = 0; $i -lt 50 -and -not $ready; $i++) {
        $readyOutput = @(Receive-Job $server -Keep -ErrorAction SilentlyContinue)
        $ready = $readyOutput -match 'BROTLI_TEST_SERVER_READY'
        if (-not $ready) { Start-Sleep -Milliseconds 100 }
    }
    if (-not $ready) { throw "Brotli test server did not become ready; state=$($server.State)" }
    # A local connect-only preflight proves the listener is bound without
    # consuming its one real HTTP response; the server ignores empty clients.
    $probe = [Net.Sockets.TcpClient]::new()
    try { $probe.Connect($HostAddress, $Port) } finally { $probe.Close() }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $siteRunner `
        -Name 'brotli-local-decode' `
        -StartUrl "http://${HostAddress}:$Port/" `
        -ExpectedHost $HostAddress `
        -RequiredDomText 'BB10_BROTLI_DECODE_OK' `
        -Mode compat-js -Ua safari -WaitSeconds 30 -DeviceHost $DeviceHost
    $siteExit = $LASTEXITCODE
    Wait-Job $server -Timeout 10 | Out-Null
    $serverOutput = @(Receive-Job $server -ErrorAction SilentlyContinue)
    $serverOutput | Write-Output
    if ($siteExit -ne 0) { throw "Brotli WPE site test failed rc=$siteExit" }
    if (-not ($serverOutput -match 'BROTLI_TEST_SERVER_SERVED')) {
        throw 'Brotli test server did not serve a request'
    }
}
finally {
    Stop-Job $server -ErrorAction SilentlyContinue
    Remove-Job $server -Force -ErrorAction SilentlyContinue
}

"WPE2444_BROTLI_DEVICE_TEST_OK url=http://${HostAddress}:$Port/ marker=BB10_BROTLI_DECODE_OK"
