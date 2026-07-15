param(
    [string]$SourceRoot = 'C:\bb10dev\berrybrowser-wpe\native',
    [string]$DestinationRoot = 'C:\bb10dev\BB10Browser44-Inputs\TLS-OpenSSL11-r1'
)

$ErrorActionPreference = 'Stop'
$required = @(
    'lib\gio\modules\libgioopenssl.so',
    'lib\libssl.so.1.1',
    'lib\libcrypto.so.1.1',
    'lib\libintl.so.1',
    'cacert.pem'
)

foreach ($relative in $required) {
    $source = Join-Path $SourceRoot $relative
    if (-not (Test-Path -LiteralPath $source -PathType Leaf)) {
        throw "Required TLS input not found: $source"
    }
}

if (Test-Path -LiteralPath $DestinationRoot) {
    $existing = @(Get-ChildItem -LiteralPath $DestinationRoot -Force)
    if ($existing.Count -gt 0) {
        throw "Isolated TLS destination is not empty: $DestinationRoot"
    }
} else {
    New-Item -ItemType Directory -Force $DestinationRoot | Out-Null
}

foreach ($relative in $required) {
    $source = Join-Path $SourceRoot $relative
    $destination = Join-Path $DestinationRoot $relative
    New-Item -ItemType Directory -Force (Split-Path $destination -Parent) | Out-Null
    Copy-Item -LiteralPath $source -Destination $destination
}

$manifest = foreach ($relative in $required) {
    $path = Join-Path $DestinationRoot $relative
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant()
    "$hash  $($relative.Replace('\', '/'))"
}
$manifestPath = Join-Path $DestinationRoot 'SHA256SUMS.txt'
[IO.File]::WriteAllLines($manifestPath, $manifest, [Text.Encoding]::ASCII)

"WPE2444_TLS_INPUTS_OK source=$SourceRoot destination=$DestinationRoot manifest=$manifestPath files=$($required.Count)"
