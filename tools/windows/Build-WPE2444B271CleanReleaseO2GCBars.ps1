param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B271 is an engine-only successor to B270. The pinned app commit, settings,
# YouTube/Telegram/Slack assets and all functional audit markers stay at their
# B270 identities; only the finalized E33 engine artifact is replaced by the
# source-identical E34 clean Release O2 + section-GC artifact.
$b270Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B270NaverStartupCleanupBars.ps1'
$expectedB270LineageSha256 =
    '89e892fada77335a02732f99f7de19cc6e4f9c45b90ea198de03a790b4618f54'
$converter = Join-Path $AppRoot `
    'tools\windows\Convert-WPE2444EngineArtifactE33ToE34.ps1'
$expectedConverterSha256 =
    'e2dc43e04da9fa496c0b7faae8bf5a8084e1dcc0638238e0d93d027ed84b1b5e'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B271NaverStartupCleanup.generated.ps1'
$innerGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B271YouTubeShortsViewportSwipe.inner.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B271NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B271 package input: $Path"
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

foreach ($inputRow in @(
    [pscustomobject]@{
        Name = 'B270 lineage'
        Path = $b270Lineage
        Sha256 = $expectedB270LineageSha256
    },
    [pscustomobject]@{
        Name = 'E33-to-E34 converter'
        Path = $converter
        Sha256 = $expectedConverterSha256
    }
)) {
    $actualSha256 = Get-NormalizedScriptSha256 -Path $inputRow.Path
    if ($actualSha256 -cne $inputRow.Sha256) {
        throw "$($inputRow.Name) fingerprint mismatch: $actualSha256"
    }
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
            "B271 transform count mismatch expected=$ExpectedCount " +
            "actual=$count anchor=$Old")
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B270' 'B271' 16
Replace-Required '[ValidateRange(270, 270)]' '[ValidateRange(271, 271)]'
Replace-Required '[int]$PackageBuildId = 270,' `
    '[int]$PackageBuildId = 271,'
Replace-Required 'PackageBuildId = 270' 'PackageBuildId = 271'

# B271 is only the temporary transformation identity. The frozen B269 logic
# still maps these audit anchors back to the exact B266/B267/B269 application
# markers present in B270's pinned browser-integration.js.

$settingsTransformAnchor = "`$settingsIdentityTransform = @'"
$engineArtifactTransform = @'
$engineSourceAnchor = '$text = $parentText'
$engineSourceRows = $engineSourceAnchor + [Environment]::NewLine +
    '$text = & (Join-Path $AppRoot ''tools\windows\Convert-WPE2444EngineArtifactE33ToE34.ps1'') -Mode WrapperSource -Text $text'
Replace-Required $engineSourceAnchor $engineSourceRows
'@
Replace-Required $settingsTransformAnchor (
    $settingsTransformAnchor + [Environment]::NewLine +
    $engineArtifactTransform)

Replace-Required `
    'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268+B269' `
    ('lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+' +
     'B266+B267+B268+B269+B270 engine=E34-clean-release-o2-gc-r1 ' +
     'app_delta=none')

[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B271 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B271 clean Release O2/GC BAR build failed'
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
