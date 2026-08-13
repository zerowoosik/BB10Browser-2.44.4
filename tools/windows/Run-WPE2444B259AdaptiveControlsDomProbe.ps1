$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$root = 'C:\bb10dev\BB10Browser44-E30'
$parent = Join-Path $root `
    'tools\windows\Run-WPE2444B258NativeControlsDomProbe.ps1'
$expectedParentSha256 =
    '0f4dabe0cd2a26361d27519951af8b204ee55d0f826475bcbef4a4108ed8d185'
$generated = Join-Path $root `
    '.device\Run-WPE2444B259AdaptiveControlsDomProbe.generated.ps1'

if (-not (Test-Path -LiteralPath $parent -PathType Leaf)) {
    throw "Missing B258 DOM probe: $parent"
}
$text = [IO.File]::ReadAllText($parent)
$normalizedBytes = [Text.Encoding]::UTF8.GetBytes(
    $text.Replace("`r`n", "`n"))
$sha256 = [Security.Cryptography.SHA256]::Create()
try {
    $parentSha256 = [BitConverter]::ToString(
        $sha256.ComputeHash($normalizedBytes)).
        Replace('-', '').ToLowerInvariant()
}
finally { $sha256.Dispose() }
if ($parentSha256 -cne $expectedParentSha256) {
    throw "B258 DOM probe fingerprint mismatch: $parentSha256"
}

$upperCount = [Regex]::Matches(
    $text, [Regex]::Escape('B258')).Count
$lowerCount = [Regex]::Matches(
    $text, [Regex]::Escape('b258')).Count
if ($upperCount -ne 27 -or $lowerCount -ne 4) {
    throw "B259 DOM probe transform count mismatch upper=$upperCount lower=$lowerCount"
}
$text = $text.Replace('B258', 'B259').Replace('b258', 'b259')

$nativeControlsAudit = @'
    if (-not [Regex]::IsMatch(
            $mainVideoTag, '\scontrols(?:\s|=|>)',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        throw "B259 YouTube video is missing standard controls: $mainVideoTag"
    }
'@
$youtubeControlsAudit = @'
    if ([Regex]::IsMatch(
            $mainVideoTag, '\scontrols(?:\s|=|>)',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        throw "B259 YouTube-owned player exposes duplicate HTML video controls: $mainVideoTag"
    }
'@
$nativeControlsAuditCount = [Regex]::Matches(
    $text, [Regex]::Escape($nativeControlsAudit)).Count
if ($nativeControlsAuditCount -ne 1) {
    throw "B259 native-controls audit transform mismatch: $nativeControlsAuditCount"
}
$text = $text.Replace($nativeControlsAudit, $youtubeControlsAudit)
$nativeVideoOutputCount = [Regex]::Matches(
    $text, [Regex]::Escape('B259_NATIVE_VIDEO_TAG')).Count
if ($nativeVideoOutputCount -ne 1) {
    throw "B259 video output transform mismatch: $nativeVideoOutputCount"
}
$text = $text.Replace('B259_NATIVE_VIDEO_TAG', 'B259_YOUTUBE_VIDEO_TAG')

$anchor =
    '    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $localDump).'
$ownerAudit = @'
    if ($dumpText.IndexOf(
            'data-bb10-youtube-controls-owner="youtube"',
            [StringComparison]::Ordinal) -lt 0) {
        throw 'B259 visible YouTube control did not retain YouTube ownership'
    }
    if ($dumpText.IndexOf(
            'data-bb10-youtube-control-host="empty"',
            [StringComparison]::Ordinal) -lt 0) {
        throw 'B259 empty YouTube control host was not identified'
    }
    if (-not [Regex]::IsMatch(
            $dumpText, '\bytp-large-play-button\b',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        throw 'B259 full DOM is missing the YouTube large-play control'
    }
    if ($dumpText.IndexOf(
            'html[data-bb10-youtube-control-host="empty"] #player-container-id #player-control-container,',
            [StringComparison]::Ordinal) -lt 0) {
        throw 'B259 full DOM is missing empty-host hit-test passthrough'
    }
    if ($dumpText.IndexOf(
            'BB10_YOUTUBE_FALLBACK_OVERLAY_B259_R4',
            [StringComparison]::Ordinal) -ge 0) {
        throw 'B259 full DOM retains the superseded YouTube button suppression'
    }
    Write-Output 'B259_YOUTUBE_OWN_CONTROLS_SELECTED=1'
    Write-Output 'B259_EMPTY_CONTROL_HOST_PASSTHROUGH=1'
'@
$ownerAudit += [Environment]::NewLine + $anchor
$anchorCount = [Regex]::Matches(
    $text, [Regex]::Escape($anchor)).Count
if ($anchorCount -ne 1) {
    throw "B259 DOM owner audit anchor mismatch: $anchorCount"
}
$text = $text.Replace($anchor, $ownerAudit)

$directory = Split-Path -Parent $generated
if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
    New-Item -ItemType Directory -Path $directory | Out-Null
}
[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B259 DOM probe has $($parseErrors.Count) syntax errors"
}

try {
    & $generated
    if (-not $?) {
        throw 'B259 adaptive-controls DOM probe failed'
    }
}
finally {
    if (Test-Path -LiteralPath $generated -PathType Leaf) {
        Remove-Item -Force -LiteralPath $generated
    }
}
