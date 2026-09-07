param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44',
    [string]$B233Root = 'C:\bb10dev\BB10Browser44-E10',
    [switch]$ValidateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

# B276 is an engine-only successor to B270. The pinned app commit, settings,
# YouTube/Telegram/Slack assets and all functional audit markers stay at their
# B270 identities; only the finalized E33 engine artifact is replaced by the
# E35 opt-in monomorphic call IC artifact.
$b270Lineage = Join-Path $AppRoot `
    'tools\windows\Build-WPE2444B270NaverStartupCleanupBars.ps1'
$expectedB270LineageSha256 =
    '5511735751f39fe34a016168704bbbdd9401241c4587505171f8ce6f00cb107f'
$converter = Join-Path $AppRoot `
    'tools\windows\Convert-WPE2444EngineArtifactE33ToE35.ps1'
$expectedConverterSha256 =
    'f46ed7b76dac26516d1cc1ffea28b6207802384a7e70869dde6da45fed4b08be'
$generated = Join-Path $AppRoot `
    '.device\Build-WPE2444B276NaverStartupCleanup.generated.ps1'
$innerGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B276YouTubeShortsViewportSwipe.inner.generated.ps1'
$nestedGenerated = Join-Path $AppRoot `
    '.device\Build-WPE2444B276NativeMediaIntermediateHoleBars.generated.ps1'

function Get-NormalizedScriptSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)

    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Missing B276 package input: $Path"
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
        Name = 'E33-to-E35 converter'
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
            "B276 transform count mismatch expected=$ExpectedCount " +
            "actual=$count anchor=$Old")
    }
    $script:text = $script:text.Replace($Old, $New)
}

Replace-Required 'B270' 'B276' 16
Replace-Required '[ValidateRange(270, 270)]' '[ValidateRange(276, 276)]'
Replace-Required '[int]$PackageBuildId = 270,' `
    '[int]$PackageBuildId = 276,'
Replace-Required 'PackageBuildId = 270' 'PackageBuildId = 276'

# Preserve the exact B270 application markers. B276 does not rename or edit
# browser-integration.js; its only functional delta is the engine artifact.
Replace-Required "(`$anchor + '_B276_R1')" "(`$anchor + '_B270_R1')"

$settingsTransformAnchor = "`$settingsIdentityTransform = @'"
$engineArtifactTransform = @'
$engineSourceAnchor = '$text = $parentText'
$engineSourceRows = $engineSourceAnchor + [Environment]::NewLine +
    '$text = & (Join-Path $AppRoot ''tools\windows\Convert-WPE2444EngineArtifactE33ToE35.ps1'') -Mode WrapperSource -Text $text'
Replace-Required $engineSourceAnchor $engineSourceRows
'@
Replace-Required $settingsTransformAnchor (
    $settingsTransformAnchor + [Environment]::NewLine +
    $engineArtifactTransform)

Replace-Required `
    'lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+B266+B267+B268+B269' `
    ('lineage=B253/E33+B259+B260+B261+B262+B263+B264+B265+' +
     'B266+B267+B268+B269+B270 engine=E35-monomorphic-call-ic-r1 ' +
     'app_delta=none')

[IO.Directory]::CreateDirectory((Split-Path -Parent $generated)) | Out-Null
[IO.File]::WriteAllText(
    $generated, $text, [Text.UTF8Encoding]::new($false))
$tokens = $null
$parseErrors = $null
[void][Management.Automation.Language.Parser]::ParseFile(
    $generated, [ref]$tokens, [ref]$parseErrors)
if ($parseErrors.Count -ne 0) {
    throw "Generated B276 wrapper has $($parseErrors.Count) syntax errors"
}

try {
    & $generated -BuildFlavor $BuildFlavor -AppRoot $AppRoot `
        -B233Root $B233Root -ValidateOnly:$ValidateOnly
    if (-not $?) {
        throw 'B276 monomorphic call IC BAR build failed'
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
