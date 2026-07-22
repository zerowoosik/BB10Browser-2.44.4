param(
    [string]$BarRel = 'BB10Browser44-WPE2444-Rooted.bar',
    [string]$StagingDir = ''
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$staging = if ([string]::IsNullOrWhiteSpace($StagingDir)) {
    Join-Path $root 'staging'
} elseif ([IO.Path]::IsPathRooted($StagingDir)) {
    $StagingDir
} else {
    Join-Path $root $StagingDir
}
$bar = Join-Path $root $BarRel
$readelf = (Get-Command ntoarmv7-readelf.exe).Source

foreach ($required in @($staging, $bar, (Join-Path $staging 'BB10Browser44'))) {
    if (-not (Test-Path $required)) { throw "Audit input missing: $required" }
}

$provided = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
Get-ChildItem (Join-Path $staging 'lib') -Recurse -File | ForEach-Object {
    [void]$provided.Add($_.Name)
}

$systemRoots = @(
    'C:\bbndk_api\target_10_3_1_995\qnx6\armle-v7\lib',
    'C:\bbndk_api\target_10_3_1_995\qnx6\armle-v7\usr\lib',
    'C:\bbndk_api\target_10_3_1_995\target-override\armle-v7\lib',
    'C:\bbndk_api\target_10_3_1_995\target-override\armle-v7\usr\lib'
)

$elfFiles = @(
    (Get-Item (Join-Path $staging 'BB10Browser44'))
) + @(
    Get-ChildItem (Join-Path $staging 'lib') -Recurse -File
) + @(
    Get-ChildItem (Join-Path $staging 'libexec') -Recurse -File
)

$missing = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
$neededCount = 0
$elfCount = 0
foreach ($file in $elfFiles) {
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $header = & $readelf -h $file.FullName 2>$null
    $headerExit = $LASTEXITCODE
    $ErrorActionPreference = $oldPreference
    if ($headerExit -ne 0) { continue }

    $elfCount++
    $dynamic = & $readelf -d $file.FullName
    if ($LASTEXITCODE -ne 0) { throw "readelf dynamic audit failed: $($file.FullName)" }
    foreach ($line in $dynamic) {
        if ($line -notmatch 'Shared library: \[([^\]]+)\]') { continue }
        $needed = $Matches[1]
        $neededCount++
        if ($provided.Contains($needed)) { continue }

        $resolvedBySystem = $false
        foreach ($systemRoot in $systemRoots) {
            if (Test-Path (Join-Path $systemRoot $needed)) {
                $resolvedBySystem = $true
                break
            }
        }
        if (-not $resolvedBySystem) { [void]$missing.Add($needed) }
    }
}

if ($missing.Count) {
    $missing | Sort-Object | ForEach-Object { Write-Host "MISSING_NEEDED=$_" }
    throw "Runtime dependency closure failed with $($missing.Count) missing libraries"
}

. C:\bb10dev\_scripts\bb10-env.ps1
$manifest = & blackberry-nativepackager -listManifest $bar
if ($LASTEXITCODE -ne 0) { throw 'BAR manifest audit command failed' }
$manifestText = $manifest -join "`n"
if ($manifestText -notmatch 'native/BB10Browser44') {
    throw 'BAR entry binary is missing from manifest'
}
if ($manifestText -notmatch 'native/assets/browser-integration.js') {
    throw 'BAR browser integration script is missing from manifest'
}
if ($manifestText -notmatch 'native/assets/chrome-view.html') {
    throw 'BAR local Chrome View asset is missing from manifest'
}
if ($manifestText -notmatch 'Application-Development-Mode:\s*false') {
    throw 'BAR must be packaged with development mode disabled'
}
if ($manifestText -notmatch 'Package-Id:\s*testRel_') {
    throw 'BAR must use a release package id, not a devmode package id'
}
foreach ($forbidden in @('native/launcher', 'native/berrybrowser-wpe')) {
    if ($manifestText -match [regex]::Escape($forbidden)) {
        throw "Forbidden Berry shell entry remains in BAR: $forbidden"
    }
}

$hash = (Get-FileHash -Algorithm SHA256 $bar).Hash
$engineHash = (Get-FileHash -Algorithm SHA256 (Join-Path $staging 'lib\libWPEWebKit-2.0.so.1')).Hash
$settingsHash = (Get-FileHash -Algorithm SHA256 (Join-Path $staging 'data\settings.conf')).Hash
$entryHash = (Get-FileHash -Algorithm SHA256 (Join-Path $staging 'BB10Browser44')).Hash
$settingsText = [IO.File]::ReadAllText((Join-Path $staging 'data\settings.conf'))
$backendText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes(
    (Join-Path $staging 'lib\libWPEBackend-bb10.so')))
$integrationText = [IO.File]::ReadAllText(
    (Join-Path $root 'assets\browser-integration.js'))
$chromeText = [IO.File]::ReadAllText(
    (Join-Path $root 'assets\chrome-view.html'))
$scrollV10Manifest = Join-Path $staging `
    'lib\build-provenance\SCROLL_PRIORITY_V10_BUILD_MANIFEST.txt'
if (-not (Test-Path $scrollV10Manifest)) {
    throw 'Packaged runtime must include the scroll-priority V10 provenance manifest'
}
if (-not (Select-String -Path $scrollV10Manifest -SimpleMatch `
        'scroll_commit=position-and-bounds-origin-overlay-only' -Quiet)) {
    throw 'Packaged scroll-priority V10 manifest is invalid'
}
$scrollV11Manifest = Join-Path $staging `
    'lib\build-provenance\SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt'
if (-not (Test-Path $scrollV11Manifest)) {
    throw 'Packaged runtime must include the scroll-priority V11 provenance manifest'
}
if (-not (Select-String -Path $scrollV11Manifest -SimpleMatch `
        'motion_source=scrolling-thread-offset-timestamp' -Quiet)) {
    throw 'Packaged scroll-priority V11 manifest is invalid'
}
if ($backendText -notmatch 'BB10_BACKEND_SURFACE_ACK_V4') {
    throw 'Packaged BB10 WPE backend must acknowledge a presented navigation frame before removing the white cover'
}
if ($backendText -notmatch 'BB10_BACKEND_MULTI_VIEW_CHROME_V2') {
    throw 'Packaged BB10 WPE backend must retain independent Site and Chrome renderer clients'
}
if ($settingsText -notmatch '(?m)^telegram-worker-mode=main\s*$') {
    throw 'Packaged settings must select the proven Telegram main-realm worker fallback'
}
if ($settingsText -notmatch '(?m)^telegram-legacy-idb-cleanup=auto\s*$') {
    throw 'Packaged settings must retain automatic Telegram legacy IndexedDB quarantine'
}
if ($settingsText -notmatch '(?m)^telegram-cold-idb-retry=auto\s*$') {
    throw 'Packaged settings must retain bounded Telegram cold IndexedDB recovery'
}
if ($settingsText -notmatch '(?m)^webassembly=off\s*$') {
    throw 'Packaged settings must keep the unsafe QNX ARM32 WebAssembly runtime disabled'
}
if ($settingsText -notmatch '(?m)^html5-database=known-sites\s*$') {
    throw 'Packaged settings must enable IndexedDB for the strict Telegram and Slack allowlist'
}
if ($settingsText -notmatch '(?m)^slack-ua=supported-safari\s*$') {
    throw 'Packaged settings must select the Slack-supported Safari UA'
}
if ($settingsText -notmatch '(?m)^recaptcha-math-compat=off\s*$') {
    throw 'Packaged settings must use the root-fixed engine instead of the retired Math.max workaround'
}
if ($settingsText -notmatch '(?m)^recaptcha-worker-mode=native\s*$') {
    throw 'Packaged settings must keep native reCAPTCHA Worker support enabled on the root-fixed engine'
}
if ($settingsText -notmatch '(?m)^recaptcha-handshake-timeout-ms=60000\s*$') {
    throw 'Packaged settings must extend only the slow reCAPTCHA MessagePort handshake wait'
}
if ($settingsText -notmatch '(?m)^progressive-white-loading=on\s*$') {
    throw 'Packaged settings must expose committed documents on a white progressive surface'
}
if ($settingsText -notmatch '(?m)^idle-frame-ms=16\s*$') {
    throw 'Packaged settings must keep visible idle pages at the active 60fps interval'
}
if ($settingsText -notmatch '(?m)^async-scroll-overlay=on\s*$') {
    throw 'Packaged settings must enable the generation-safe V10 async scroll overlay'
}
if ($settingsText -notmatch '(?m)^kinetic-scroll=native\s*$' -or
        $settingsText -notmatch '(?m)^trackpad-kinetic-idle-ms=60\s*$') {
    throw 'Packaged settings must use one WebCore-native kinetic pass and the tuned trackpad release delay'
}
if ($settingsText -notmatch '(?m)^memory-resource-cache-mb=96\s*$' -or
        $settingsText -notmatch '(?m)^nicosia-painting-threads=2\s*$' -or
        $settingsText -notmatch '(?m)^texture-budget-mb=160\s*$') {
    throw 'Packaged settings must use the B124 96MB/2-thread/160MB resource profile'
}
if ($settingsText -notmatch '(?m)^scroll-raster-fast-threshold=0\.70\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-fast-interval-ms=32\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-slow-interval-ms=16\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-active-tiles=1\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-idle-tiles=2\s*$' -or
        $settingsText -notmatch '(?m)^idle-upload-tiles=2\s*$') {
    throw 'Packaged settings must include the velocity-tiered V11 raster/upload profile'
}
if ($settingsText -notmatch '(?m)^touch-tap-slop-px=2\s*$') {
    throw 'Packaged settings must use the low-latency two-pixel tap slop'
}
if ($settingsText -notmatch '(?m)^memory-soft-suspend-mb=560\s*$' -or
        $settingsText -notmatch '(?m)^memory-soft-resume-mb=620\s*$') {
    throw 'Packaged settings must use the unlock-safe soft memory governor band'
}
if ($settingsText -notmatch '(?m)^foreground-resume-grace-ms=30000\s*$') {
    throw 'Packaged settings must protect the foreground restore from immediate soft suspension'
}
if ($settingsText -notmatch '(?m)^slack-captcha-probe=off\s*$') {
    throw 'Packaged settings must disable the expensive Slack CAPTCHA diagnostic probe by default'
}
if ($integrationText -notmatch 'function\s+slackCaptchaProbeEnabled\s*\(' -or
        $integrationText -notmatch '__bb10SlackCaptchaProbeEnabled\s*===\s*true' -or
        $integrationText -notmatch '!slackCaptchaProbeEnabled\(\)') {
    throw 'Packaged Slack CAPTCHA JavaScript must be inert unless its native diagnostic gate is explicitly enabled'
}
if ($integrationText -notmatch 'id="loadTrack"' -or
        $integrationText -notmatch 'id="loadDot"' -or
        $integrationText -notmatch 'width:32px' -or
        $integrationText -notmatch 'border:2px solid' -or
        $integrationText -notmatch '__bb10BrowserChrome' -or
        $integrationText -notmatch 'navigationPending' -or
        $integrationText -notmatch 'function ensureSpacer' -or
        $integrationText -notmatch 'showSummary: showSummary' -or
        $integrationText -notmatch 'function openFromTopEdge' -or
        $integrationText -notmatch "addEventListener\('touchstart', openFromTopEdge, true\)") {
    throw 'Packaged Site View chrome must include the 32px progress endpoint, body-independent spacer, immediate top-edge capture, and URL navigation acknowledgement'
}
if ($integrationText -match '!documentRef\.documentElement\s*\|\|\s*!documentRef\.body') {
    throw 'Packaged Site View chrome must not wait for document.body before installing the physical top-edge control'
}
if ($chromeText -notmatch 'width:720px' -or
        $chromeText -notmatch 'height:50px' -or
        $chromeText -notmatch 'id="loadDot"' -or
        $chromeText -notmatch 'width:32px' -or
        $chromeText -notmatch 'height:32px' -or
        $chromeText -notmatch 'border:2px solid' -or
        $chromeText -notmatch 'body\.collapsed #controls\{visibility:hidden\}' -or
        $chromeText -notmatch 'setToolbarVisible' -or
        $chromeText -notmatch 'progress\*7\.2') {
    throw 'Local Chrome View must remain 720x50 with collapsed controls, reveal state, and the 32px bordered progress endpoint centred on the bar value'
}
if ($settingsText -notmatch '(?m)^trackpad-scroll-scale=135\s*$') {
    throw 'Packaged settings must use the tuned Q20 trackpad response scale'
}
if ($settingsText -notmatch '(?m)^trackpad-dispatch-ms=8\s*$') {
    throw 'Packaged settings must use the low-latency Q20 trackpad dispatch interval'
}
if ($settingsText -notmatch '(?m)^chrome-view-smoke=off\s*$') {
    throw 'Packaged settings must disable the failed isolated WPE Chrome View and use Site View chrome fallback'
}
"AUDIT_OK elf_files=$elfCount needed_edges=$neededCount missing=0"
"BAR_SHA256=$hash"
"ENGINE_SHA256=$engineHash"
"SETTINGS_SHA256=$settingsHash"
"ENTRY_SHA256=$entryHash"
