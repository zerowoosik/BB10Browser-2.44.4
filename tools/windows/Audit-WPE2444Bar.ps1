param(
    [string]$BarRel = 'BB10Browser44-WPE2444-Rooted.bar',
    [string]$StagingDir = '',
    [ValidateRange(-1, 65535)]
    [int]$ExpectedBuildId = -1,
    [ValidateSet('', 'Debug', 'Release')]
    [string]$ExpectedFlavor = ''
)

$ErrorActionPreference = 'Stop'

# libWPEWebKit is hundreds of megabytes. Reading it with ReadAllBytes or a
# line-oriented cmdlet can transiently allocate a similarly large string.
# Search all required ASCII gates in one bounded streaming pass instead.
function Assert-FileContainsAsciiPatternsLowMemory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string[]]$Patterns
    )

    $pending = New-Object 'System.Collections.Generic.HashSet[string]' `
        ([System.StringComparer]::Ordinal)
    $maxPatternLength = 0
    foreach ($pattern in $Patterns) {
        if ([string]::IsNullOrEmpty($pattern)) {
            throw 'Binary audit pattern must not be empty'
        }
        [void]$pending.Add($pattern)
        if ($pattern.Length -gt $maxPatternLength) {
            $maxPatternLength = $pattern.Length
        }
    }

    $stream = [IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] (1024 * 1024)
        $carry = ''
        while ($pending.Count -gt 0) {
            $count = $stream.Read($buffer, 0, $buffer.Length)
            if ($count -le 0) { break }
            $chunk = $carry + [Text.Encoding]::ASCII.GetString($buffer, 0, $count)
            foreach ($pattern in @($pending)) {
                if ($chunk.IndexOf($pattern,
                        [StringComparison]::Ordinal) -ge 0) {
                    [void]$pending.Remove($pattern)
                }
            }
            $carryLength = [Math]::Min($maxPatternLength - 1, $chunk.Length)
            $carry = if ($carryLength -gt 0) {
                $chunk.Substring($chunk.Length - $carryLength)
            } else {
                ''
            }
        }
    }
    finally {
        $stream.Dispose()
    }

    if ($pending.Count -gt 0) {
        throw "Binary gate missing from $Path`: $(@($pending) -join ', ')"
    }
}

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
if ($manifestText -notmatch 'native/lib/build-provenance/SCROLL_PRIORITY_V11_BUILD_MANIFEST\.txt' -or
        $manifestText -notmatch 'native/lib/build-provenance/scroll-priority-v11-sha256\.txt' -or
        $manifestText -notmatch 'native/lib/build-provenance/scroll-priority-v11-staged-sha256\.txt') {
    throw 'BAR scroll-priority V11 manifest, source SHA256, or staged SHA256 provenance is missing'
}
if ($manifestText -notmatch 'Application-Development-Mode:\s*false') {
    throw 'BAR must be packaged with development mode disabled'
}
if ($manifestText -notmatch 'Package-Id:\s*testRel_') {
    throw 'BAR must use a release package id, not a devmode package id'
}
if ($ExpectedBuildId -ge 0) {
    $escapedBuildId = [regex]::Escape("$ExpectedBuildId")
    if ($manifestText -notmatch "(?m)^(?:Application|Package)-Version:\s*\d+\.\d+\.\d+\.$escapedBuildId\s*$") {
        throw "BAR manifest build id mismatch: expected=$ExpectedBuildId"
    }
}
if (-not [string]::IsNullOrWhiteSpace($ExpectedFlavor)) {
    $expectedApplicationName = if ($ExpectedFlavor -eq 'Debug') {
        'BB10Browser44 Debug'
    } else {
        'BB10Browser44'
    }
    if ($manifestText -notmatch "(?m)^Application-Name:\s*$([regex]::Escape($expectedApplicationName))\s*$") {
        throw "BAR manifest flavor mismatch: expected=$ExpectedFlavor application=$expectedApplicationName"
    }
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
$packageInputs = Join-Path $staging 'lib\build-provenance\PACKAGE_INPUTS.txt'
if (-not (Test-Path $packageInputs)) {
    throw 'Packaged runtime must include PACKAGE_INPUTS provenance'
}
if ($ExpectedBuildId -ge 0 -and
        -not (Select-String -Path $packageInputs -SimpleMatch `
            "build_id_override=$ExpectedBuildId" -Quiet)) {
    throw "Packaged provenance build id mismatch: expected=$ExpectedBuildId"
}
if (-not [string]::IsNullOrWhiteSpace($ExpectedFlavor)) {
    $expectedDiagnosticProfile = if ($ExpectedFlavor -eq 'Debug') {
        'debug-on'
    } else {
        'release-off'
    }
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            "build_flavor=$ExpectedFlavor" -Quiet) -or
            -not (Select-String -Path $packageInputs -SimpleMatch `
                "diagnostic_profile=$expectedDiagnosticProfile" -Quiet)) {
        throw "Packaged provenance flavor mismatch: expected=$ExpectedFlavor profile=$expectedDiagnosticProfile"
    }
    $expectedDiagnosticBinaryGate = if ($ExpectedFlavor -eq 'Debug') {
        'build-debug-diagnostics'
    } else {
        'build-release-quiet'
    }
    $forbiddenDiagnosticBinaryGate = if ($ExpectedFlavor -eq 'Debug') {
        'build-release-quiet'
    } else {
        'build-debug-diagnostics'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @($expectedDiagnosticBinaryGate)
    $entryContainsForbiddenGate = $true
    try {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @($forbiddenDiagnosticBinaryGate)
    }
    catch {
        $entryContainsForbiddenGate = $false
    }
    if ($entryContainsForbiddenGate) {
        throw "App binary contains the opposite diagnostic compile gate: $forbiddenDiagnosticBinaryGate"
    }
}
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
        'motion_source=eligible-scrolling-thread-overlay-timestamp' -Quiet) -or
        -not (Select-String -Path $scrollV11Manifest -SimpleMatch `
            'texture_budget_range_mb=64..256' -Quiet)) {
    throw 'Packaged scroll-priority V11 manifest is invalid'
}
$scrollV11HashManifest = Join-Path $staging `
    'lib\build-provenance\scroll-priority-v11-sha256.txt'
if (-not (Test-Path $scrollV11HashManifest)) {
    throw 'Packaged runtime must include the scroll-priority V11 SHA256 manifest'
}
$scrollV11HashLines = @(Get-Content -Path $scrollV11HashManifest)
$scrollV11InvalidHashLines = @($scrollV11HashLines | Where-Object {
    $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
})
if ($scrollV11HashLines.Count -lt 7 -or
        $scrollV11InvalidHashLines.Count -gt 0) {
    throw 'Packaged scroll-priority V11 SHA256 manifest is incomplete or malformed'
}
$scrollV11EngineHashLine = @($scrollV11HashLines | Where-Object {
    $_ -match '^[0-9a-fA-F]{64}\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
})
if ($scrollV11EngineHashLine.Count -ne 1) {
    throw 'Packaged scroll-priority V11 SHA256 manifest must identify exactly one source engine DSO'
}
$scrollV11SourceEngineSha256 = `
    ([regex]::Match($scrollV11EngineHashLine[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
$scrollV11ManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 $scrollV11Manifest).Hash.ToLowerInvariant()
$scrollV11HashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 $scrollV11HashManifest).Hash.ToLowerInvariant()
$scrollV11StagedHashManifest = Join-Path $staging `
    'lib\build-provenance\scroll-priority-v11-staged-sha256.txt'
if (-not (Test-Path $scrollV11StagedHashManifest)) {
    throw 'Packaged runtime must include the scroll-priority V11 staged SHA256 manifest'
}
$scrollV11StagedHashLines = @(Get-Content -Path $scrollV11StagedHashManifest)
$scrollV11StagedHashMatch = if ($scrollV11StagedHashLines.Count -eq 1) {
    [regex]::Match($scrollV11StagedHashLines[0],
        '^([0-9a-fA-F]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\s*$')
} else {
    $null
}
if (-not $scrollV11StagedHashMatch -or
        -not $scrollV11StagedHashMatch.Success) {
    throw 'Packaged scroll-priority V11 staged SHA256 manifest is malformed'
}
$recordedStagedWebKitSha256 = `
    $scrollV11StagedHashMatch.Groups[1].Value.ToLowerInvariant()
$stagedWebKit = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
$actualStagedWebKitSha256 = `
    (Get-FileHash -Algorithm SHA256 $stagedWebKit).Hash.ToLowerInvariant()
if ($actualStagedWebKitSha256 -cne $recordedStagedWebKitSha256) {
    throw "Staged WebKit SHA256 mismatch: actual=$actualStagedWebKitSha256 recorded=$recordedStagedWebKitSha256"
}
$scrollV11StagedHashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 `
        $scrollV11StagedHashManifest).Hash.ToLowerInvariant()
foreach ($v11PackageInput in @(
    'texture_budget_range_mb=64..256',
    "scroll_priority_v11_manifest_sha256=$scrollV11ManifestSha256",
    "scroll_priority_v11_hash_manifest_sha256=$scrollV11HashManifestSha256",
    "scroll_priority_v11_source_engine_sha256=$scrollV11SourceEngineSha256",
    "scroll_priority_v11_staged_hash_manifest_sha256=$scrollV11StagedHashManifestSha256",
    "scroll_priority_v11_staged_engine_sha256=$recordedStagedWebKitSha256"
)) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            $v11PackageInput -Quiet)) {
        throw "Packaged PACKAGE_INPUTS lacks V11 evidence: $v11PackageInput"
    }
}
Assert-FileContainsAsciiPatternsLowMemory -Path $stagedWebKit -Patterns @(
    'BB10_WPE_SCROLL_RASTER_FAST_THRESHOLD',
    'BB10_WPE_IDLE_UPLOAD_TILES',
    'staged-range=64..256'
)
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
if ($settingsText -notmatch '(?m)^memory-cache-clear-mb=620\s*$') {
    throw 'Packaged settings must defer routine memory-cache clearing to the resource-heavy 620MB profile'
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
