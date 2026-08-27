param(
    [Parameter(Mandatory = $true)]
    [string]$DebugBarRel,
    [string]$ReleaseBarRel = '',
    [ValidatePattern('^[A-Za-z0-9._-]+$')]
    [string]$DName =
        'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b',
    [ValidateSet(
        'jit-off',
        'baseline1000',
        'baseline5000',
        'dfg3000',
        'large-image-on',
        'image-priority-on',
        'prepaint-246',
        'prepaint-3610',
        'cache-192',
        'cache-384',
        'webprocess-prewarm',
        'production-baseline',
        'production-font-preload-full',
        'production-font-preload-head-scan',
        'production-frame-60',
        'production-prepaint-246',
        'production-prepaint-3610',
        'production-jit-off',
        'production-dom-cache',
        'production-large-image',
        'production-fcp-image-admission',
        'production-image-priority',
        'production-image-subsampling-0',
        'production-jpeg-subsampling-1',
        'production-image-subsampling-1',
        'production-cache-384',
        'production-style-cache',
        'production-style-coalesce',
        'production-dns-naver',
        'production-naver-telemetry-filter-off',
        'production-naver-telemetry-filter-on',
        'production-naver-prepaint-246',
        'production-naver-prepaint-3610',
        'production-naver-ua-safari',
        'production-naver-ua-chromium',
        'production-naver-fcp-image-on',
        'production-dns-link',
        'production-preconnect-naver',
        'production-worker-32',
        'production-worker-64',
        'production-worker-96',
        'production-worker-128',
        'production-worker-256',
        'production-worker-512',
        'production-messageport',
        'production-worker-128-messageport',
        'production-worker-256-messageport',
        'production-worker-512-messageport'
    )]
    [string[]]$Profiles = @(
        'baseline1000',
        'webprocess-prewarm'
    ),
    [ValidateRange(0, 10)]
    [int]$NaverRuns = 1,
    [ValidateRange(0, 10)]
    [int]$DaumRuns = 1,
    [ValidateRange(0, 10)]
    [int]$YouTubeRuns = 1,
    [ValidateRange(0, 10)]
    [int]$TelegramRuns = 1,
    [ValidateRange(0, 3)]
    [int]$SlackRuns = 0,
    [ValidateRange(0, 10)]
    [int]$GoogleRuns = 1,
    [ValidateRange(0, 10)]
    [int]$DcInsideRuns = 1,
    [ValidateRange(0, 10)]
    [int]$NamuwikiRuns = 1,
    [ValidateRange(0, 10)]
    [int]$RuliwebRuns = 1,
    [ValidateRange(0, 10)]
    [int]$RedditRuns = 0,
    [ValidateRange(0, 10)]
    [int]$DogdripRuns = 0,
    [string[]]$DogdripUrls = @(),
    [ValidateRange(15, 300)]
    [int]$DogdripPostDwellSeconds = 30,
    [ValidateRange(0, 60)]
    [int]$GpuFence = 2,
    [ValidateRange(0, 30)]
    [int]$GpuDirectScrollFence = 8,
    [ValidateRange(90, 300)]
    [int]$ControllerReadyTimeoutSeconds = 90,
    [switch]$PreserveDeviceArtifacts,
    [switch]$SkipDebugInstall,
    [ValidatePattern('^[0-9A-Fa-f]{64}$')]
    [string]$ExpectedInstalledEngineSha256 = '',
    [string]$OutputRoot = '',
    [string]$DeviceHost = '169.254.0.1',
    [string]$DeviceUser = 'root',
    [string]$PuttyDir = 'C:\bb10dev\bb10ssh\putty',
    [string]$KeyPath = 'C:\bb10dev\bb10ssh\private.ppk'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$installScript = Join-Path $PSScriptRoot 'Install-Rooted.ps1'
$launchScript = Join-Path $PSScriptRoot 'Launch-Rooted.ps1'
$benchmarkScript = Join-Path $PSScriptRoot 'Run-WPE2444LiveBenchmark.ps1'
$plink = Join-Path $PuttyDir 'PLINK.EXE'
$pscp = Join-Path $PuttyDir 'PSCP.EXE'
$target = "$DeviceUser@$DeviceHost"
$remoteSettings =
    '/accounts/1000/shared/misc/BB10Browser44/settings.conf'
$remoteSettingsStaging =
    '/accounts/1000/shared/misc/BB10Browser44/settings.conf.codex-ab.tmp'
$installedEngine =
    "/apps/$DName/native/lib/libWPEWebKit-2.0.so.1"
$contentFilterUser =
    '/accounts/1000/shared/misc/BB10Browser44/content-filter-user.txt'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if ([string]::IsNullOrWhiteSpace($OutputRoot)) {
    $OutputRoot = Join-Path $root `
        "device-results\b151-app-only-ab-$stamp"
}
$resultRoot = [IO.Path]::GetFullPath($OutputRoot)
$stateRoot = Join-Path $resultRoot '_state'

foreach ($required in @(
    $installScript,
    $launchScript,
    $benchmarkScript,
    $plink,
    $pscp,
    $KeyPath,
    (Join-Path $root $DebugBarRel)
)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing required path: $required"
    }
}
$releaseBarPath = if ([string]::IsNullOrWhiteSpace($ReleaseBarRel)) {
    ''
}
else {
    Join-Path $root $ReleaseBarRel
}
if (-not [string]::IsNullOrWhiteSpace($releaseBarPath) -and
        -not (Test-Path -LiteralPath $releaseBarPath -PathType Leaf)) {
    throw "Missing Release BAR: $ReleaseBarRel"
}
if ($SkipDebugInstall -and
        [string]::IsNullOrWhiteSpace($ExpectedInstalledEngineSha256)) {
    throw 'SkipDebugInstall requires ExpectedInstalledEngineSha256'
}
if ($SkipDebugInstall -and
        -not [string]::IsNullOrWhiteSpace($ReleaseBarRel)) {
    throw 'SkipDebugInstall cannot be combined with ReleaseBarRel'
}
New-Item -ItemType Directory -Force -Path $stateRoot | Out-Null

function Assert-SafeDeviceCommand {
    param([Parameter(Mandatory = $true)][string]$Command)

    foreach ($pattern in @(
        ('\b' + 'rm' + 'dir' + '\b'),
        ('\b' + 'sl' + 'ay' + '\b'),
        ('\b' + 'pk' + 'ill' + '\b'),
        ('\bkill\s+-' + '9\b'),
        ('\bSIG' + 'KILL\b')
    )) {
        if ($Command -match $pattern) {
            throw "Unsafe device command rejected: $pattern"
        }
    }
}

function Invoke-Device {
    param(
        [Parameter(Mandatory = $true)][string]$Command,
        [switch]$AllowFailure
    )

    Assert-SafeDeviceCommand -Command $Command
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = @(& $plink -batch -ssh $target -i $KeyPath `
            $Command 2>&1)
        $rc = $LASTEXITCODE
    }
    finally {
        $ErrorActionPreference = $oldPreference
    }
    if (-not $AllowFailure -and $rc -ne 0) {
        throw "Device command failed rc=$rc output=$($output -join ' ')"
    }
    @($output | ForEach-Object { "$_" })
}

function Get-PidinRows {
    @(Invoke-Device -Command 'pidin ar 2>/dev/null' |
        ForEach-Object {
            if ($_ -match '^\s*(\d+)\s+(\S+)') {
                [pscustomobject]@{
                    Pid = [int64]$Matches[1]
                    Image = $Matches[2]
                    Line = "$_"
                }
            }
        })
}

function Get-DNameProcesses {
    $prefix = "/apps/$DName/native/"
    @(Get-PidinRows | Where-Object {
            $_.Image -eq $DName -or
            $_.Image.StartsWith($prefix, [StringComparison]::Ordinal)
        })
}

function Assert-NoSiblingBrowser {
    $targetPrefix = "/apps/$DName/native/"
    $siblings = @(Get-PidinRows | Where-Object {
            ($_.Image -match '^com\.example\.BB10Browser44') -or
            ($_.Image -match '^/apps/com\.example\.BB10Browser44')
        } | Where-Object {
            $_.Image -ne $DName -and
            -not $_.Image.StartsWith(
                $targetPrefix,
                [StringComparison]::Ordinal
            )
        })
    if ($siblings.Count -gt 0) {
        throw "Another BB10Browser44 package is running; refusing a contaminated A/B run: $($siblings.Line -join ' | ')"
    }
}

function Stop-DNameProcesses {
    $processes = @(Get-DNameProcesses)
    if ($processes.Count -eq 0) {
        return
    }

    $entryProcesses = @($processes | Where-Object {
            $_.Image -eq $DName
        })
    if ($entryProcesses.Count -ne 1) {
        throw "Expected exactly one Debug entry process before graceful restart: $($processes.Line -join ' | ')"
    }
    $entryPid = $entryProcesses[0].Pid
    $termOutput = @(Invoke-Device -Command (
            "if kill -TERM $entryPid 2>/dev/null; " +
            "then echo TERM_SENT:$entryPid; " +
            "elif [ ! -d /proc/$entryPid ]; " +
            "then echo TERM_RACED:$entryPid; " +
            "else echo TERM_FAILED:$entryPid; exit 78; fi"
        ))
    if ($termOutput -notcontains "TERM_SENT:$entryPid" -and
            $termOutput -notcontains "TERM_RACED:$entryPid") {
        throw "TERM delivery was not confirmed for Debug PID=$entryPid"
    }

    $watch = [Diagnostics.Stopwatch]::StartNew()
    do {
        Start-Sleep -Milliseconds 250
        $remaining = @(Get-DNameProcesses)
    } while ($remaining.Count -gt 0 -and
        $watch.Elapsed.TotalSeconds -lt 15)
    $watch.Stop()
    if ($remaining.Count -gt 0) {
        throw "Graceful Debug shutdown timed out after 15s; abrupt cleanup is forbidden: $($remaining.Line -join ' | ')"
    }
}

function Start-Debug {
    Assert-NoSiblingBrowser
    & $launchScript -DName $DName -DeviceHost $DeviceHost `
        -DeviceUser $DeviceUser -PuttyDir $PuttyDir -KeyPath $KeyPath
    if ($LASTEXITCODE -ne 0) {
        throw 'Debug launch failed.'
    }
}

function Get-InstalledEngineSha256 {
    $localPath = Join-Path $stateRoot 'installed-engine.bin'
    try {
        & $pscp -batch -scp -i $KeyPath "${target}:$installedEngine" `
            $localPath | Out-Host
        if ($LASTEXITCODE -ne 0) {
            throw 'Installed engine download failed.'
        }
        (Get-FileHash -LiteralPath $localPath `
            -Algorithm SHA256).Hash.ToLowerInvariant()
    }
    finally {
        if (Test-Path -LiteralPath $localPath -PathType Leaf) {
            Remove-Item -Force -LiteralPath $localPath
        }
    }
}

function Set-ConsolidatedSetting {
    param(
        [Parameter(Mandatory = $true)]
        [AllowEmptyCollection()]
        [AllowEmptyString()]
        [string[]]$Lines,
        [Parameter(Mandatory = $true)][string]$Key,
        [Parameter(Mandatory = $true)][string]$Value
    )

    $output = [Collections.Generic.List[string]]::new()
    $matchCount = 0
    foreach ($line in $Lines) {
        if ($line -match "^[ \t]*$([Regex]::Escape($Key))[ \t]*=") {
            $matchCount++
            $output.Add("$Key=$Value")
        }
        else {
            $output.Add($line)
        }
    }
    if ($matchCount -gt 1) {
        throw "Duplicate setting in source profile: $Key count=$matchCount"
    }
    if ($matchCount -eq 0) {
        $output.Add("$Key=$Value")
    }
    [string[]]$output.ToArray()
}

function Get-ProfileSettings {
    param([Parameter(Mandatory = $true)][string]$Profile)

    $values = [ordered]@{
        'live-benchmark-control' = 'on'
        'active-frame-ms' = '16'
        'start-url' = 'https://m.naver.com/'
        'startup-timing' = 'on'
        'app-diagnostics' = 'off'
        'dom-probe' = 'off'
        'cache-model' = 'document-viewer'
        'content-filter' = 'on'
        'diagnostic-trace' = 'off'
        'keep-awake' = 'on'
        # B170 production page-animation cadence. Pin these in every profile
        # so an older shared settings snapshot cannot cap a new run at the
        # former 30/10/15fps values.
        'page-animation-frame-ms' = '16'
        'interaction-page-animation-frame-ms' = '33'
        'settling-page-animation-frame-ms' = '16'
        'idle-frame-ms' = '33'
        'idle-animation-frame-ms' = '100'
        'interaction-metrics' = 'off'
        'jsc-compile-report' = 'off'
        'jsc-concurrent-gc' = 'auto'
        'jsc-concurrent-jit' = 'off'
        'jsc-gc-markers' = 'auto'
        'jsc-gc-telemetry' = 'off'
        'jsc-regexp-jit' = 'off'
        'jsc-jit-scale' = '100'
        'jsc-jit' = 'baseline'
        'jsc-baseline-threshold' = '1000'
        'jsc-dfg-threshold' = 'default'
        'jsc-ram' = '768'
        'keyboard-metrics' = 'off'
        'large-image-async-visible' = 'off'
        'font-preload-head-scan' = 'off'
        'loading-frame-ms' = '16'
        'fcp-image-admission' = 'off'
        'image-decoder-priority-boost' = 'off'
        'image-decode-telemetry' = 'off'
        'jpeg-subsampling-max-level' = '0'
        'webp-subsampling-max-level' = '0'
        'dom-cache-preserve-hits' = 'off'
        'loading-visible-tiles-only' = 'on'
        'memory-resource-cache-mb' = '128'
        'memory-pressure-monitor' = 'off'
        'memory-pressure-trace' = 'off'
        'webcore-phase-telemetry' = 'off'
        'webprocess-prewarm' = 'off'
        'dns-prefetch' = 'naver'
        'idle-prepaint-viewports' = '2'
        'idle-prepaint-viewports-mid' = '4'
        'idle-prepaint-viewports-max' = '6'
        'ram-http-cache-limit-mb' = '192'
        'style-dedup-cache-entries' = '1024'
        'selector-query-cache-entries' = '512'
        'loading-style-frame-coalesce' = 'off'
        'worker-microtask-budget' = '0'
        'messageport-handler-coalescing' = 'off'
        'mimalloc-collect' = 'off'
        'network-trace' = 'off'
        'naver-telemetry-filter' = 'on'
        'nicosia-painting-threads' = '2'
        'page-cache' = 'on'
        'painting-outstanding-cap' = '2'
        'performance-probe' = 'off'
        'preconnect' = 'off'
        'prefault-libs' = 'on'
        'qnx-interactive-fifo' = 'on'
        'qnx-interactive-priority' = '11'
        'qnx-interactive-qos' = 'on'
        'qnx-render-timer-fallback' = 'off'
        'ram-http-cache' = 'on'
        'ram-http-cache-model' = 'web-browser'
        'ram-http-cache-persist' = 'off'
        'scroll-first-raster' = 'on'
        'cull-offscreen-tiles' = 'on'
        'scroll-raster-idle-tiles' = '3'
        'scroll-raster-idle-tiles-max' = '4'
        'idle-upload-tiles' = '3'
        'idle-upload-tiles-max' = '4'
        'slack-captcha-probe' = 'off'
        'slack-ua' = 'supported-safari'
        'telegram-cold-idb-retry' = 'off'
        'telegram-worker-mode' = 'main'
        'test-auto-start-url' = 'off'
        'texture-budget-mb' = '160'
        'gpu-fence' = "$GpuFence"
        'gpu-direct-scroll-fence' = "$GpuDirectScrollFence"
        'ua' = 'safari'
        'webassembly' = 'off'
        'webfont-block' = 'on'
        'webkit-ipc-trace' = 'off'
        'webprocess-allocator' = 'system'
        'youtube-mobile-mode' = 'on'
    }
    switch ($Profile) {
        'jit-off' {
            $values['jsc-jit'] = 'off'
        }
        'baseline1000' {}
        'baseline5000' {
            $values['jsc-baseline-threshold'] = '5000'
        }
        'dfg3000' {
            $values['jsc-jit'] = 'dfg'
            $values['jsc-dfg-threshold'] = '3000'
        }
        'large-image-on' {
            $values['large-image-async-visible'] = 'on'
        }
        'image-priority-on' {
            $values['image-decoder-priority-boost'] = 'on'
        }
        'prepaint-246' {
            $values['idle-prepaint-viewports'] = '2'
            $values['idle-prepaint-viewports-mid'] = '4'
            $values['idle-prepaint-viewports-max'] = '6'
        }
        'prepaint-3610' {}
        'cache-192' {}
        'cache-384' {
            $values['ram-http-cache-limit-mb'] = '384'
        }
        'webprocess-prewarm' {
            $values['webprocess-prewarm'] = 'on'
        }
        'production-baseline' {
            $values['webprocess-prewarm'] = 'on'
        }
        'production-font-preload-full' {
            $values['webprocess-prewarm'] = 'on'
            $values['font-preload-head-scan'] = 'off'
        }
        'production-font-preload-head-scan' {
            $values['webprocess-prewarm'] = 'on'
            $values['font-preload-head-scan'] = 'on'
        }
        'production-image-subsampling-0' {
            $values['webprocess-prewarm'] = 'on'
        }
        'production-jpeg-subsampling-1' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
        }
        'production-image-subsampling-1' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
            $values['webp-subsampling-max-level'] = '1'
        }
        'production-frame-60' {
            $values['webprocess-prewarm'] = 'on'
            $values['interaction-page-animation-frame-ms'] = '16'
            $values['idle-frame-ms'] = '16'
            $values['idle-animation-frame-ms'] = '16'
        }
        'production-prepaint-246' {
            $values['webprocess-prewarm'] = 'on'
            $values['idle-prepaint-viewports'] = '2'
            $values['idle-prepaint-viewports-mid'] = '4'
            $values['idle-prepaint-viewports-max'] = '6'
        }
        'production-prepaint-3610' {
            $values['webprocess-prewarm'] = 'on'
        }
        'production-jit-off' {
            $values['webprocess-prewarm'] = 'on'
            $values['jsc-jit'] = 'off'
        }
        'production-dom-cache' {
            $values['webprocess-prewarm'] = 'on'
            $values['dom-cache-preserve-hits'] = 'on'
        }
        'production-large-image' {
            $values['webprocess-prewarm'] = 'on'
            $values['large-image-async-visible'] = 'on'
        }
        'production-fcp-image-admission' {
            $values['webprocess-prewarm'] = 'on'
            $values['fcp-image-admission'] = 'on'
        }
        'production-image-priority' {
            $values['webprocess-prewarm'] = 'on'
            $values['image-decoder-priority-boost'] = 'on'
        }
        'production-cache-384' {
            $values['webprocess-prewarm'] = 'on'
            $values['ram-http-cache-limit-mb'] = '384'
        }
        'production-style-cache' {
            $values['webprocess-prewarm'] = 'on'
            $values['style-dedup-cache-entries'] = '4096'
            $values['selector-query-cache-entries'] = '2048'
        }
        'production-style-coalesce' {
            $values['webprocess-prewarm'] = 'on'
            $values['loading-style-frame-coalesce'] = 'on'
        }
        'production-dns-naver' {
            $values['webprocess-prewarm'] = 'on'
        }
        'production-naver-telemetry-filter-off' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
            $values['naver-telemetry-filter'] = 'off'
        }
        'production-naver-telemetry-filter-on' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
        }
        'production-naver-prepaint-246' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
            $values['idle-prepaint-viewports'] = '2'
            $values['idle-prepaint-viewports-mid'] = '4'
            $values['idle-prepaint-viewports-max'] = '6'
        }
        'production-naver-prepaint-3610' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
        }
        'production-naver-ua-safari' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
        }
        'production-naver-ua-chromium' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
            $values['ua'] = 'chromium'
        }
        'production-naver-fcp-image-on' {
            $values['webprocess-prewarm'] = 'on'
            $values['jpeg-subsampling-max-level'] = '1'
            $values['fcp-image-admission'] = 'on'
        }
        'production-dns-link' {
            $values['webprocess-prewarm'] = 'on'
            $values['dns-prefetch'] = 'on'
        }
        'production-preconnect-naver' {
            $values['webprocess-prewarm'] = 'on'
            $values['preconnect'] = 'naver'
        }
        'production-worker-32' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '32'
        }
        'production-worker-64' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '64'
        }
        'production-worker-96' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '96'
        }
        'production-worker-128' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '128'
        }
        'production-worker-256' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '256'
        }
        'production-worker-512' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '512'
        }
        'production-messageport' {
            $values['webprocess-prewarm'] = 'on'
            $values['messageport-handler-coalescing'] = 'on'
        }
        'production-worker-128-messageport' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '128'
            $values['messageport-handler-coalescing'] = 'on'
        }
        'production-worker-256-messageport' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '256'
            $values['messageport-handler-coalescing'] = 'on'
        }
        'production-worker-512-messageport' {
            $values['webprocess-prewarm'] = 'on'
            $values['worker-microtask-budget'] = '512'
            $values['messageport-handler-coalescing'] = 'on'
        }
        default {
            throw "Unhandled profile: $Profile"
        }
    }
    $values
}

function Publish-Settings {
    param(
        [Parameter(Mandatory = $true)][string]$LocalPath,
        [Parameter(Mandatory = $true)][string]$ExpectedSha256
    )

    & $pscp -batch -scp -i $KeyPath $LocalPath `
        "${target}:$remoteSettingsStaging"
    if ($LASTEXITCODE -ne 0) {
        throw 'Settings staging copy failed.'
    }
    Invoke-Device -Command (
        "chmod 644 $remoteSettingsStaging; " +
        "mv $remoteSettingsStaging $remoteSettings"
    ) | Out-Null
    $verificationPath = "$LocalPath.published"
    & $pscp -batch -scp -i $KeyPath "${target}:$remoteSettings" `
        $verificationPath
    if ($LASTEXITCODE -ne 0) {
        throw 'Published settings verification download failed.'
    }
    $publishedHash = (Get-FileHash -LiteralPath $verificationPath `
        -Algorithm SHA256).Hash.ToLower()
    if ($publishedHash -cne $ExpectedSha256) {
        throw "Published settings hash mismatch: $publishedHash"
    }
}

$originalPath = Join-Path $stateRoot 'settings-original.conf'
& $pscp -batch -scp -i $KeyPath "${target}:$remoteSettings" $originalPath
if ($LASTEXITCODE -ne 0) {
    throw 'Original settings download failed.'
}
$originalLines = [IO.File]::ReadAllLines($originalPath)
$originalHash =
    (Get-FileHash -LiteralPath $originalPath -Algorithm SHA256).Hash.ToLower()
$filterOverride = @(
    Invoke-Device -Command `
        "if [ -f $contentFilterUser ]; then cat $contentFilterUser; else echo absent; fi"
) -join "`n"
[IO.File]::WriteAllText(
    (Join-Path $stateRoot 'content-filter-user-original.txt'),
    $filterOverride + "`n",
    [Text.UTF8Encoding]::new($false)
)
if ($filterOverride.Trim().ToLowerInvariant() -notin @('absent', 'on', '1',
        'true', 'yes', 'auto')) {
    throw 'The user ad-filter override is off; refusing to falsify A/B results.'
}

$summaries = [Collections.Generic.List[object]]::new()
$executedProfiles = [Collections.Generic.List[object]]::new()
$completed = $false
$installedEngineSha256 = ''
try {
    if ($SkipDebugInstall) {
        $installedEngineSha256 = Get-InstalledEngineSha256
        if ($installedEngineSha256 -cne
                $ExpectedInstalledEngineSha256.ToLowerInvariant()) {
            throw "Installed engine hash mismatch: $installedEngineSha256"
        }
    } else {
        if (-not [string]::IsNullOrWhiteSpace($ReleaseBarRel)) {
            & $installScript -BarRel $ReleaseBarRel -DeviceHost $DeviceHost `
                -DeviceUser $DeviceUser -PuttyDir $PuttyDir -KeyPath $KeyPath
            if ($LASTEXITCODE -ne 0) {
                throw 'Release BAR pre-install failed.'
            }
        }
        & $installScript -BarRel $DebugBarRel -DeviceHost $DeviceHost `
            -DeviceUser $DeviceUser -PuttyDir $PuttyDir -KeyPath $KeyPath
        if ($LASTEXITCODE -ne 0) {
            throw 'Debug BAR one-time install failed.'
        }
        $installedEngineSha256 = Get-InstalledEngineSha256
    }

    $profileOrdinal = 0
    foreach ($profile in $Profiles) {
        $profileOrdinal++
        $lines = [string[]]$originalLines
        $profileSettings = Get-ProfileSettings -Profile $profile
        foreach ($entry in $profileSettings.GetEnumerator()) {
            $lines = Set-ConsolidatedSetting -Lines $lines `
                -Key $entry.Key -Value $entry.Value
        }
        $profilePath = Join-Path $stateRoot "settings-$profile.conf"
        [IO.File]::WriteAllText(
            $profilePath,
            (($lines -join "`n") + "`n"),
            [Text.UTF8Encoding]::new($false)
        )
        $profileHash = (Get-FileHash -LiteralPath $profilePath `
            -Algorithm SHA256).Hash.ToLower()
        Stop-DNameProcesses
        Publish-Settings -LocalPath $profilePath `
            -ExpectedSha256 $profileHash
        Start-Debug

        $profileRunName = '{0:D2}-{1}' -f $profileOrdinal, $profile
        $profileRoot = Join-Path $resultRoot $profileRunName
        $summary = & $benchmarkScript -DName $DName `
            -TestProfile $profile `
            -NaverRuns $NaverRuns -DaumRuns $DaumRuns `
            -YouTubeRuns $YouTubeRuns -TelegramRuns $TelegramRuns `
            -SlackRuns $SlackRuns -GoogleRuns $GoogleRuns `
            -DcInsideRuns $DcInsideRuns -NamuwikiRuns $NamuwikiRuns `
            -RuliwebRuns $RuliwebRuns -RedditRuns $RedditRuns `
            -DogdripRuns $DogdripRuns `
            -DogdripUrls $DogdripUrls `
            -DogdripPostDwellSeconds $DogdripPostDwellSeconds `
            -GpuFence $GpuFence `
            -GpuDirectScrollFence $GpuDirectScrollFence `
            -IdleFrameMilliseconds `
                ([int]$profileSettings['idle-frame-ms']) `
            -IdleAnimationFrameMilliseconds `
                ([int]$profileSettings['idle-animation-frame-ms']) `
            -InteractionPageAnimationFrameMilliseconds `
                ([int]$profileSettings[
                    'interaction-page-animation-frame-ms']) `
            -OutputRoot $profileRoot `
            -ControllerReadyTimeoutSeconds $ControllerReadyTimeoutSeconds `
            -PreserveDeviceArtifacts:$PreserveDeviceArtifacts `
            -DeviceHost $DeviceHost -DeviceUser $DeviceUser `
            -PuttyDir $PuttyDir -KeyPath $KeyPath
        $summaries.Add($summary)
        $executedProfiles.Add([pscustomobject]@{
            ordinal = $profileOrdinal
            profile = $profile
            output_root = $profileRoot
            status = $summary.status
        })
    }
    $completed = $true
}
finally {
    Stop-DNameProcesses
    Publish-Settings -LocalPath $originalPath -ExpectedSha256 $originalHash
    Start-Debug
}

$manifest = [pscustomobject]@{
    schema = 'wpe2444-no-touch-ab-v4'
    completed = $completed
    created_utc = [DateTimeOffset]::UtcNow.ToString('o')
    debug_install_count = if ($SkipDebugInstall) { 0 } else { 1 }
    debug_install_skipped = [bool]$SkipDebugInstall
    installed_engine_sha256 = $installedEngineSha256
    profile_restart_strategy = 'exact-dname-sigterm-navigator'
    profiles = $Profiles
    gpu_fence = $GpuFence
    gpu_direct_scroll_fence = $GpuDirectScrollFence
    dogdrip_article_url_count = $DogdripUrls.Count
    dogdrip_post_dwell_seconds = $DogdripPostDwellSeconds
    executed_profiles = $executedProfiles.ToArray()
    original_settings_sha256 = $originalHash
    preserve_device_artifacts = [bool]$PreserveDeviceArtifacts
    summaries = $summaries.ToArray()
    output_root = $resultRoot
}
[IO.File]::WriteAllText(
    (Join-Path $resultRoot 'manifest.json'),
    ($manifest | ConvertTo-Json -Depth 16),
    [Text.UTF8Encoding]::new($false)
)
$manifest
