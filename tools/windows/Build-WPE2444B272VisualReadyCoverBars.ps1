param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B272 is a conservative successor to the device-proven B270/E33 pair.
# Settings, backend, common/site, YouTube, and Telegram assets stay
# byte-identical to B270. main.c only adds a static native loading skeleton,
# plus a short head-only font-preload observer. The B270 16ms main-loop policy
# and proven generation-matched frame/ACK reveal contract remain unchanged.
$b270Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B270NaverStartupCleanupBars.ps1'
$expectedB270LineageSha256 =
    '89e892fada77335a02732f99f7de19cc6e4f9c45b90ea198de03a790b4618f54'
$pinnedAppCommit = 'a25f096c24554f765d161007a9e8dfd898dc3acd'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B272NaverStartupCleanup.generated.ps1'
$innerGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B272YouTubeShortsViewportSwipe.inner.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B272NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B272 package input: $Path"
    }
    $sourceText = [IO.File]::ReadAllText($Path)
    $sourceBytes = [Text.Encoding]::UTF8.GetBytes(
        $sourceText.Replace("`r`n", "`n").Replace("`r", "`n"))
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        return ([BitConverter]::ToString(
            $algorithm.ComputeHash($sourceBytes))).Replace(
                '-', '').ToLowerInvariant()
    }
    finally { $algorithm.Dispose() }
}

$actualB270LineageSha256 =
    Get-NormalizedScriptSha256 -Path $b270Lineage
if ($actualB270LineageSha256 -cne $expectedB270LineageSha256) {
    throw "B270 lineage packager fingerprint mismatch: $actualB270LineageSha256"
}

$text = [IO.File]::ReadAllText($b270Lineage)
function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [int]$ExpectedCount = 1
    )
    $count = [Regex]::Matches(
        $script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw (
            "B272 transform count mismatch expected=$ExpectedCount " +
            "actual=$count anchor=$Old")
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B270' 'B272' 16
Replace-Required '[ValidateRange(270, 270)]' '[ValidateRange(272, 272)]'
Replace-Required '[int]$PackageBuildId = 270,' `
    '[int]$PackageBuildId = 272,'
Replace-Required 'PackageBuildId = 270' 'PackageBuildId = 272'
Replace-Required `
    "`$pinnedAppCommit = '419dbee6a206b00be367cbc2c78c8ee36575d04e'" `
    "`$pinnedAppCommit = '$pinnedAppCommit'"
Replace-Required `
    'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268+B269' `
    ('lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+' +
     'B266+B267+B268+B269+B270 ' +
     'app_delta=native-skeleton-bounded-font-observer-v8')

[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B272 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B272 visual-ready cover BAR build failed'
    }
}
finally {
    foreach ($temporaryPath in @(
        $generated,
        $innerGenerated,
        $nestedGenerated
    )) {
        if (Test-Path -LiteralPath $temporaryPath -PathType Leaf) {
            Remove-Item -Force -LiteralPath $temporaryPath
        }
    }
}
