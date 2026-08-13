$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = 'C:\bb10dev\BB10Browser44-E30'
$plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
$pscp = 'C:\bb10dev\bb10ssh\putty\PSCP.EXE'
$key = 'C:\bb10dev\bb10ssh\private.ppk'
$target = 'root@169.254.0.1'
$launcher = Join-Path $root 'tools\windows\Launch-Rooted.ps1'
$dname = 'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b'
$processPrefix = "/apps/$dname/native/"
$token = [Guid]::NewGuid().ToString('N').Substring(0, 12)
$settings = '/accounts/1000/shared/misc/BB10Browser44/settings.conf'
$individualFlag = '/accounts/1000/shared/misc/BB10Browser44/dom-probe.txt'
$remoteCandidate = "/var/tmp/b258-settings-dom-probe-$token.conf"
$remoteBackup = "/var/tmp/b258-settings-original-$token.conf"
$remoteDump = '/accounts/1000/appdata/' +
    'com.example.BB10Browser44Debug.testRel_wser44Debug60981b5b/' +
    'data/logs/dom-dump.html'
$debugLog = '/accounts/1000/shared/misc/BB10Browser44/debug.log'
$scratch = Join-Path $root ".device\b258-settings-probe-$token"
$localOriginal = Join-Path $scratch 'settings.original.conf'
$localCandidate = Join-Path $scratch 'settings.dom-probe-on.conf'
$localActive = Join-Path $scratch 'settings.active-check.conf'
$localRestored = Join-Path $scratch 'settings.restored-check.conf'
$localDump = Join-Path $root ".device\b258-full-dom-$token.html"
$expectedSettingsSha =
    'e9af9d34521afae032f09d7a15149b283feffe111218a9bf8e167cc934404d2b'
$expectedSettingsBytes = 5083
$candidateSha = $null
$candidateUploaded = $false
$backupMayExist = $false
$settingsActive = $false

function Invoke-Device([string]$Command) {
    $oldPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $rows = @(& $plink -batch -ssh $target -i $key $Command 2>&1)
        $rc = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $oldPreference }
    if ($rc -ne 0) {
        throw "Device command failed rc=$rc output=$($rows -join ' | ')"
    }
    return [string[]]@($rows | ForEach-Object { "$_".TrimEnd() })
}
function Copy-FromDevice([string]$Remote, [string]$Local) {
    $oldPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $rows = @(& $pscp -batch -q -scp -i $key `
                ($target + ':' + $Remote) $Local 2>&1)
        $rc = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $oldPreference }
    if ($rc -ne 0) {
        throw "Device download failed rc=$rc remote=$Remote output=$($rows -join ' | ')"
    }
}

function Copy-ToDevice([string]$Local, [string]$Remote) {
    $oldPreference = $ErrorActionPreference
    try {
        $ErrorActionPreference = 'Continue'
        $rows = @(& $pscp -batch -q -scp -i $key `
                $Local ($target + ':' + $Remote) 2>&1)
        $rc = $LASTEXITCODE
    }
    finally { $ErrorActionPreference = $oldPreference }
    if ($rc -ne 0) {
        throw "Device upload failed rc=$rc remote=$Remote output=$($rows -join ' | ')"
    }
}

function Get-SaveCount {
    $rows = @(Invoke-Device (
        "awk '/GATE6_DOM_DUMP_SAVED/{n++} END{print n+0}' $debugLog"))
    if ($rows.Count -ne 1 -or $rows[0] -notmatch '^\d+$') {
        throw "Unexpected DOM save count: $($rows -join ' | ')"
    }
    return [int]$rows[0]
}

function Get-AppProcesses {
    $result = @()
    foreach ($line in @(Invoke-Device 'pidin ar 2>/dev/null')) {
        if ($line -notmatch '^\s*(\d+)\s+(\S+)') { continue }
        $image = $Matches[2]
        if ($image -ceq $dname -or
                $image.StartsWith(
                    $processPrefix, [StringComparison]::Ordinal)) {
            $result += [pscustomobject]@{
                ProcessId = [int]$Matches[1]
                Image = $image
                Line = [string]$line
            }
        }
    }
    return $result
}

function Stop-AppGracefully {
    $processes = @(Get-AppProcesses)
    if ($processes.Count -eq 0) {
        Write-Output 'B258_NATURAL_PROBE_STOP_NOT_NEEDED=1'
        return
    }
    $ui = @($processes | Where-Object Image -CEQ $dname)
    if ($ui.Count -ne 1) {
        throw "Ambiguous B258 process state: $($processes.Line -join ' | ')"
    }
    Write-Output "B258_NATURAL_PROBE_STOP_TARGET=$($ui[0].Line)"
    [void](Invoke-Device (
        "kill -TERM $($ui[0].ProcessId) >/dev/null 2>&1"))
    $deadline = [DateTime]::UtcNow.AddSeconds(20)
    do {
        Start-Sleep -Seconds 2
        $remaining = @(Get-AppProcesses)
    } while ($remaining.Count -gt 0 -and
        [DateTime]::UtcNow -lt $deadline)
    if ($remaining.Count -gt 0) {
        throw "B258 graceful stop timeout; no forced signal used: $($remaining.Line -join ' | ')"
    }
    Write-Output 'B258_NATURAL_PROBE_STOP_OK=1'
}

function Launch-App {
    $rows = @()
    $rc = -1
    try {
        $rows = @(& $launcher -DName $dname -WaitSeconds 12)
        $rc = $LASTEXITCODE
    }
    finally {
        $launchPayload = Join-Path $root '.device\launch.pps'
        if (Test-Path -LiteralPath $launchPayload -PathType Leaf) {
            Remove-Item -Force -LiteralPath $launchPayload
        }
        try {
            [void](Invoke-Device 'rm -f /var/tmp/bb10browser44-launch.pps')
        }
        catch {}
    }
    if ($rc -ne 0) {
        throw "B258 canonical launch failed rc=$rc output=$($rows -join ' | ')"
    }
}

function Wait-AppReady {
    $processes = @()
    $ui = @()
    for ($poll = 1; $poll -le 15; $poll++) {
        Start-Sleep -Seconds 4
        $processes = @(Get-AppProcesses)
        $ui = @($processes | Where-Object Image -CEQ $dname)
        if ($ui.Count -eq 1 -and $processes.Count -ge 3) { break }
    }
    if ($ui.Count -ne 1 -or $processes.Count -lt 3) {
        throw "B258 app did not become ready: $($processes.Line -join ' | ')"
    }
    Write-Output "B258_NATURAL_PROBE_APP_ALIVE=$($ui[0].Line)"
}

foreach ($required in @($plink, $pscp, $key, $launcher)) {
    if (-not (Test-Path -LiteralPath $required -PathType Leaf)) {
        throw "Missing B258 temporary-settings probe input: $required"
    }
}
New-Item -ItemType Directory -Path $scratch | Out-Null

try {
    $preflight = @(Invoke-Device (
        "test -f $settings; test ! -L $settings; " +
        "test ! -e $individualFlag; test ! -e $remoteCandidate; " +
        "test ! -e $remoteBackup; ls -ln $settings"))
    Copy-FromDevice $settings $localOriginal
    $originalItem = Get-Item -LiteralPath $localOriginal
    $originalSha = (Get-FileHash -Algorithm SHA256 -LiteralPath $localOriginal).
        Hash.ToLowerInvariant()
    if ($originalItem.Length -ne $expectedSettingsBytes -or
            $originalSha -cne $expectedSettingsSha) {
        throw "Live settings precondition mismatch bytes=$($originalItem.Length) sha256=$originalSha"
    }

    $originalText = [IO.File]::ReadAllText($localOriginal)
    if ([Regex]::Matches(
            $originalText, '(?m)^dom-probe=off\r?$').Count -ne 1) {
        throw 'Expected exactly one dom-probe=off setting'
    }
    $candidateText = [Regex]::Replace(
        $originalText, '(?m)^dom-probe=off(?=\r?$)', 'dom-probe=on')
    [IO.File]::WriteAllText(
        $localCandidate, $candidateText,
        [Text.UTF8Encoding]::new($false))
    $candidateSha = (Get-FileHash -Algorithm SHA256 `
        -LiteralPath $localCandidate).Hash.ToLowerInvariant()
    if ($candidateSha -ceq $expectedSettingsSha -or
            [Regex]::Matches(
                $candidateText, '(?m)^dom-probe=on\r?$').Count -ne 1 -or
            [Regex]::Matches(
                $candidateText, '(?m)^dom-probe=off\r?$').Count -ne 0) {
        throw 'Temporary settings candidate contract failed'
    }

    Copy-ToDevice $localCandidate $remoteCandidate
    $candidateUploaded = $true
    $backupMayExist = $true
    $activated = @(Invoke-Device (
        "test -f $settings; test ! -L $settings; " +
        "test -f $remoteCandidate; test ! -L $remoteCandidate; " +
        "test ! -e $remoteBackup; cp $settings $remoteBackup; " +
        "cmp $settings $remoteBackup; chmod 644 $remoteCandidate; " +
        "mv $remoteCandidate $settings; " +
        "grep -Fxq 'dom-probe=on' $settings; " +
        "print -- B258_TEMP_SETTINGS_ACTIVE"))
    if ($activated -notcontains 'B258_TEMP_SETTINGS_ACTIVE') {
        throw "Temporary settings activation failed: $($activated -join ' | ')"
    }
    $candidateUploaded = $false
    $settingsActive = $true

    Copy-FromDevice $settings $localActive
    $activeSha = (Get-FileHash -Algorithm SHA256 -LiteralPath $localActive).
        Hash.ToLowerInvariant()
    if ($activeSha -cne $candidateSha) {
        throw "Temporary live settings hash mismatch: $activeSha"
    }

    Stop-AppGracefully
    Launch-App
    Wait-AppReady
    $before = Get-SaveCount
    $deadline = [DateTime]::UtcNow.AddSeconds(120)
    $after = $before
    do {
        Start-Sleep -Seconds 2
        $after = Get-SaveCount
    } while ($after -le $before -and [DateTime]::UtcNow -lt $deadline)
    if ($after -le $before) {
        $domRows = @(Invoke-Device (
            "grep 'GATE6_DOM_' $debugLog 2>/dev/null | tail -n 20"))
        throw "Fresh full DOM dump did not complete: before=$before after=$after logs=$($domRows -join ' | ')"
    }

    Copy-FromDevice $remoteDump $localDump
    $dump = Get-Item -LiteralPath $localDump
    if ($dump.Length -lt 100000 -or $dump.Length -gt 5000000) {
        throw "Full DOM dump byte bound failed: $($dump.Length)"
    }
    $dumpText = [IO.File]::ReadAllText($localDump)
    foreach ($forbiddenMarker in @(
            'id="__bb10_youtube_compat_controls"',
            'id="__bb10_youtube_compat_controls_style"',
            'class="bb10-center-play"',
            'class="bb10-bottom"',
            'class="bb10-progress"',
            'class="bb10-progress-fill"',
            'class="bb10-time"')) {
        if ($dumpText.IndexOf(
                $forbiddenMarker, [StringComparison]::Ordinal) -ge 0) {
            throw "B258 full DOM retains a custom control: $forbiddenMarker"
        }
    }
    $videoTags = @([Regex]::Matches(
        $dumpText, '<video\b[^>]*>', [Text.RegularExpressions.RegexOptions]::IgnoreCase))
    $mainVideoTags = @($videoTags | Where-Object {
        [Regex]::IsMatch($_.Value,
            'class="[^"]*\bhtml5-main-video\b[^"]*"',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    })
    if ($mainVideoTags.Count -lt 1) {
        throw 'B258 full DOM is missing the YouTube html5-main-video element'
    }
    $mainVideoTag = $mainVideoTags[0].Value
    if (-not [Regex]::IsMatch(
            $mainVideoTag, '\scontrols(?:\s|=|>)',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        throw "B258 YouTube video is missing standard controls: $mainVideoTag"
    }
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $localDump).
        Hash.ToLowerInvariant()
    Write-Output 'B258_TEMP_SETTINGS_DOM_PROBE_OK=1'
    Write-Output "B258_FULL_DOM_WINDOWS=$localDump"
    Write-Output "B258_FULL_DOM_BYTES=$($dump.Length)"
    Write-Output "B258_FULL_DOM_SHA256=$hash"
    Write-Output "B258_DOM_SAVE_COUNT_BEFORE=$before"
    Write-Output "B258_DOM_SAVE_COUNT_AFTER=$after"
    Write-Output "B258_NATIVE_VIDEO_TAG=$mainVideoTag"
    Write-Output 'B258_CUSTOM_CONTROLS_ABSENT=1'
}
finally {
    $restoreError = $null
    try {
        if ($backupMayExist) {
            $backupState = @(Invoke-Device (
                "if test -f $remoteBackup -a ! -L $remoteBackup; " +
                "then print -- BACKUP_PRESENT; " +
                "elif test -e $remoteBackup; then print -- BACKUP_UNSAFE; " +
                "else print -- BACKUP_ABSENT; fi"))
            if ($backupState -contains 'BACKUP_UNSAFE') {
                throw 'Temporary settings backup became unsafe'
            }
            if ($backupState -contains 'BACKUP_ABSENT') {
                if ($settingsActive) {
                    throw 'Active temporary settings lost their backup'
                }
                $backupMayExist = $false
            }
        }
        if ($backupMayExist) {
            Copy-FromDevice $settings $localActive
            $liveSha = (Get-FileHash -Algorithm SHA256 `
                -LiteralPath $localActive).Hash.ToLowerInvariant()
            if ($liveSha -ceq $candidateSha) {
                $restored = @(Invoke-Device (
                    "test -f $remoteBackup; test ! -L $remoteBackup; " +
                    "test -f $settings; test ! -L $settings; " +
                    "mv $remoteBackup $settings; print -- B258_SETTINGS_RESTORED"))
                if ($restored -notcontains 'B258_SETTINGS_RESTORED') {
                    throw "Settings restore marker missing: $($restored -join ' | ')"
                }
                $settingsActive = $false
                $backupMayExist = $false
                Copy-FromDevice $settings $localRestored
                $restoredSha = (Get-FileHash -Algorithm SHA256 `
                    -LiteralPath $localRestored).Hash.ToLowerInvariant()
                if ($restoredSha -cne $expectedSettingsSha) {
                    throw "Restored settings hash mismatch: $restoredSha"
                }
                Write-Output "B258_SETTINGS_RESTORE_OK=1 sha256=$restoredSha"
            }
            elseif ($liveSha -ceq $expectedSettingsSha) {
                [void](Invoke-Device (
                    "test -f $remoteBackup; test ! -L $remoteBackup; " +
                    "rm -f $remoteBackup; test ! -e $remoteBackup"))
                $settingsActive = $false
                $backupMayExist = $false
                Write-Output 'B258_SETTINGS_ALREADY_ORIGINAL=1'
            }
            else {
                throw "Refusing settings restore after concurrent change: $liveSha"
            }
        }
    }
    catch { $restoreError = $_ }

    try {
        if ($candidateUploaded) {
            [void](Invoke-Device (
                "if test -L $remoteCandidate; then exit 81; fi; " +
                "rm -f $remoteCandidate; test ! -e $remoteCandidate"))
        }
        if ($backupMayExist -and -not $settingsActive) {
            [void](Invoke-Device (
                "if test -L $remoteBackup; then exit 81; fi; " +
                "rm -f $remoteBackup; test ! -e $remoteBackup"))
        }
    }
    catch {
        if (-not $restoreError) { $restoreError = $_ }
    }
    try {
        if (@(Get-AppProcesses).Count -eq 0) {
            Launch-App
            Wait-AppReady
            Write-Output 'B258_NATURAL_PROBE_FALLBACK_LAUNCH_OK=1'
        }
    }
    catch {
        if (-not $restoreError) { $restoreError = $_ }
    }
    if (Test-Path -LiteralPath $scratch -PathType Container) {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
    if ($restoreError) { throw $restoreError }
}
