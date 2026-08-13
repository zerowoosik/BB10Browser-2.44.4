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

$anchor =
    '    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $localDump).'
$ownerAudit = @'
    if ($dumpText.IndexOf(
            'data-bb10-youtube-controls-owner="html-video"',
            [StringComparison]::Ordinal) -lt 0) {
        throw 'B259 incomplete YouTube controller did not select HTML video controls'
    }
    if (-not [Regex]::IsMatch(
            $dumpText, '\bytp-large-play-button\b',
            [Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
        throw 'B259 full DOM is missing the YouTube large-play control'
    }
    if ($dumpText.IndexOf(
            'html[data-bb10-youtube-controls-owner="html-video"] #movie_player .ytp-large-play-button{',
            [StringComparison]::Ordinal) -lt 0) {
        throw 'B259 full DOM is missing the duplicate YouTube play-overlay suppression rule'
    }
    Write-Output 'B259_YOUTUBE_DECORATIVE_PLAY_HIDDEN=1'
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
