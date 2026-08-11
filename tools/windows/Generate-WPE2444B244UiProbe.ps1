param(
    [string]$TemplateRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E30'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $TemplateRoot 'e17-gdb-ui-action-b214.ps1'
$outputPath = Join-Path $AppRoot 'e30-gdb-ui-probe-b244.generated.ps1'
$expectedTemplateSha256 =
    'a50c882c69b188f92e7d353a97343c468292e68bb2d7e5e7fc996d5587cb6b13'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).
        Hash.ToLowerInvariant()
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    if ([Regex]::Matches($Text, [Regex]::Escape($Old)).Count -ne 1) {
        throw "B244 UI probe anchor mismatch: $Label"
    }
    return $Text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B214 UI probe template: $templatePath"
}
$actualTemplateSha256 = Get-LowerSha256 $templatePath
if ($actualTemplateSha256 -cne $expectedTemplateSha256) {
    throw "Unexpected B214 UI probe template hash: $actualTemplateSha256"
}

$text = [IO.File]::ReadAllText($templatePath).Replace("`r`n", "`n")
$oldContract = @'
if ("$($provenance.schema)" -cne
            'wpe2444-e17-qnx-llint-compile-safe-bar-v1' -or
        "$($provenance.status)" -cne 'pass' -or
        "$($provenance.app_commit)" -cne
            '64347f3f3ed15a8f67253cee2aea9d106fe1f2c6' -or
        [int]$provenance.build_id -ne 214 -or
        "$($provenance.build_flavor)" -cne 'Debug' -or
        "$($provenance.media_video_frame_pacing)" -cne
            'visible-playing-video-configurable-v2') {
    throw 'UI action requires the audited B214 Debug provenance'
}
'@
$newContract = @'
if ("$($provenance.schema)" -cne
            'wpe2444-b244-e30-qnx-media-renderer-recreate-bar-r1' -or
        "$($provenance.status)" -cne 'pass' -or
        "$($provenance.app_commit)" -cne
            'd1e8b2bbc7a91f72ead558e4802bffa2e1ad606d' -or
        [int]$provenance.build_id -ne 244 -or
        "$($provenance.build_flavor)" -cne 'Debug' -or
        "$($provenance.package_profile)" -cne
            'b244-e3-pgo-use-e30-qnx-media-renderer-recreate-r1' -or
        "$($provenance.engine_sha256)" -cne
            'bea586e6a1aa5e0933fffa3f5dc1b80e66002cbfbe7211eb72d2ad3e7b769780' -or
        "$($provenance.javascript_playback_bridge)" -cne 'off') {
    throw 'UI probe requires the audited B244 Debug provenance'
}
'@
$oldContract = $oldContract.Replace("`r`n", "`n")
$newContract = $newContract.Replace("`r`n", "`n")
$text = Replace-Exact $text $oldContract $newContract `
    'B244 audited provenance'
$text = Replace-Exact $text `
    "`$root = 'C:\bb10dev\BB10Browser44-E10'" `
    "`$root = 'C:\bb10dev\BB10Browser44-E30'" `
    'E30 root'
$text = Replace-Exact $text `
    'BB10Browser44-WPE2444-B214-E17LlIntCompileSafeR1-Debug-Rooted.bar.provenance.json' `
    'BB10Browser44-WPE2444-B244-E30QnxMediaRendererRecreateR1-Debug-Rooted.bar.provenance.json' `
    'B244 provenance path'
$text = Replace-Exact $text `
    "[ValidateSet('now-smoke', 'tap', 'raw-tap', 'js-play', 'js-probe')]" `
    "[ValidateSet('now-smoke', 'tap', 'raw-tap', 'js-probe')]" `
    'read-only action set'

$oldJsSizeAnchor =
    '        $jsPlayBytes = [Text.Encoding]::UTF8.GetByteCount($jsPlayScript) + 1'
$newJsSizeAnchor = @'
        if ($Action -ceq 'js-probe') {
            # Keep the payload below pdebug's remote packet limit. It only
            # reads standard media state and writes one diagnostic DOM
            # attribute; it never calls play(), click(), or player methods.
            $jsPlayScript = '(function(){var d=document,v=d.querySelector(''video''),h=d.documentElement,e=v&&v.error,s=v&&v.currentSrc||'''',p=d.getElementById(''movie_player''),y=p&&p.getPlayerState?String(p.getPlayerState()):''na'';h.setAttribute(''data-e17-media'',[!!v,v?!!v.paused:''na'',v?v.readyState:''na'',v?v.networkState:''na'',e?e.code:0,v?Math.round(v.currentTime*1000):0,v&&isFinite(v.duration)?Math.round(v.duration*1000):-1,typeof MediaSource,y,s.slice(0,240)].join(''|''));})()'
        }
        $jsPlayBytes = [Text.Encoding]::UTF8.GetByteCount($jsPlayScript) + 1
'@
$newJsSizeAnchor = $newJsSizeAnchor.Replace("`r`n", "`n")
$text = Replace-Exact $text $oldJsSizeAnchor $newJsSizeAnchor `
    'bounded read-only media probe payload'

$text = $text.Replace('B214', 'B244')
$text = $text.Replace('b214', 'b244')
$text = $text.Replace('E17', 'E30')
$text = $text.Replace('e17', 'e30')
$text = $text.Replace('E10', 'E30')
$text = $text.Replace('e10', 'e30')

foreach ($required in @(
    'wpe2444-b244-e30-qnx-media-renderer-recreate-bar-r1',
    '[int]$provenance.build_id -ne 244',
    'javascript_playback_bridge',
    "[ValidateSet('now-smoke', 'tap', 'raw-tap', 'js-probe')]",
    '.device\e30-b244-ui-$Action-'
)) {
    if (-not $text.Contains($required)) {
        throw "B244 UI probe marker missing: $required"
    }
}
[void][ScriptBlock]::Create($text)
[IO.File]::WriteAllText(
    $outputPath, $text, [Text.UTF8Encoding]::new($false))

Write-Output (
    'B244_UI_PROBE_GENERATED=1 ' +
    "path=$outputPath sha256=$(Get-LowerSha256 $outputPath)")
