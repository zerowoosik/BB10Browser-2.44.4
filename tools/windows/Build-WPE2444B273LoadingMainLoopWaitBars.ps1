param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B273 is a single-variable app-runtime successor to the device-proven
# B270/E33 pair. It only shortens the native BPS wait while a page navigation
# is in progress; interaction, scrolling, media, and post-load idle scheduling
# retain the B270 contracts. loading-main-loop-wait-ms=16 is the exact
# same-binary rollback profile used by the A/B controller.
$b270Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B270NaverStartupCleanupBars.ps1'
$expectedB270LineageSha256 =
    '5511735751f39fe34a016168704bbbdd9401241c4587505171f8ce6f00cb107f'
$pinnedAppCommit = 'ee965f614a05b8abbc100a06cef6b81562190aeb'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B273LoadingMainLoopWait.generated.ps1'
$innerGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B273YouTubeShortsViewportSwipe.inner.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B273NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B273 package input: $Path"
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
            "B273 transform count mismatch expected=$ExpectedCount " +
            "actual=$count anchor=$Old")
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B270' 'B273' 16
Replace-Required '[ValidateRange(270, 270)]' '[ValidateRange(273, 273)]'
Replace-Required '[int]$PackageBuildId = 270,' `
    '[int]$PackageBuildId = 273,'
Replace-Required 'PackageBuildId = 270' 'PackageBuildId = 273'
Replace-Required `
    "`$pinnedAppCommit = '419dbee6a206b00be367cbc2c78c8ee36575d04e'" `
    "`$pinnedAppCommit = '$pinnedAppCommit'"
Replace-Required `
    'c5a4ba730f7db71184eb5a072555153139fa1ffe56982d6ecf5b3584cd086886' `
    '31f485afae92c7fb75579162fdad88166ead9631415b5da30acecdf35dc2e320'
Replace-Required 'ExpectedSettingsBytes = 4780' `
    'ExpectedSettingsBytes = 4808'
Replace-Required `
    'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268+B269' `
    ('lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+' +
     'B266+B267+B268+B269+B270+B273 ' +
     'app_delta=loading-main-loop-wait-4')

[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B273 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B273 loading main-loop wait BAR build failed'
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
