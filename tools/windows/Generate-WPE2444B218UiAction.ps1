param(
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$templatePath = Join-Path $AppRoot 'e17-gdb-ui-action-b214.ps1'
$outputPath = Join-Path $AppRoot 'e21-gdb-ui-action-b218.generated.ps1'
$expectedTemplateSha256 =
    'a50c882c69b188f92e7d353a97343c468292e68bb2d7e5e7fc996d5587cb6b13'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Text,
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    if ([Regex]::Matches($Text, [Regex]::Escape($Old)).Count -ne 1) {
        throw "B218 UI action anchor mismatch: $Label"
    }
    return $Text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $templatePath -PathType Leaf)) {
    throw "Missing B214 UI action template: $templatePath"
}
$actualTemplateSha256 = Get-LowerSha256 $templatePath
if ($actualTemplateSha256 -cne $expectedTemplateSha256) {
    throw "Unexpected B214 UI action template hash: $actualTemplateSha256"
}

$text = [IO.File]::ReadAllText($templatePath).Replace("`r`n", "`n")
$text = Replace-Exact $text `
    'BB10Browser44-WPE2444-B214-E17LlIntCompileSafeR1-Debug-Rooted.bar.provenance.json' `
    'BB10Browser44-WPE2444-B218-E21MediaLifetimeR1-Debug-Rooted.bar.provenance.json' `
    'provenance path'
$text = Replace-Exact $text `
    'wpe2444-e17-qnx-llint-compile-safe-bar-v1' `
    'wpe2444-e21-media-lifetime-bar-v1' `
    'provenance schema'
$text = Replace-Exact $text `
    '64347f3f3ed15a8f67253cee2aea9d106fe1f2c6' `
    'aedf19307b6c59d73f942c62c7845d3dd751cd65' `
    'app commit'
$text = Replace-Exact $text `
    '[int]$provenance.build_id -ne 214' `
    '[int]$provenance.build_id -ne 218' `
    'build ID'
$text = $text.Replace('B214', 'B218')
$text = $text.Replace('b214', 'b218')
$text = $text.Replace('E17', 'E21')
$text = $text.Replace('e17', 'e21')

$oldContract = @'
        "$($provenance.media_video_frame_pacing)" -cne
            'visible-playing-video-configurable-v2') {
'@
$newContract = @'
        "$($provenance.media_video_frame_pacing)" -cne
            'visible-playing-video-configurable-v2' -or
        "$($provenance.engine_sha256)" -cne
            'e697f649a64eaba0f4ab848481c61cc06e1b39d8b06a4c21367075fecb798580' -or
        "$($provenance.media_lifetime)" -cne
            'weak-compositor-callbacks-plus-shutdown-guards-v1' -or
        "$($provenance.e21_install_engine_sha256)" -cne
            '6b0e907465e5838e521ccd51a97e2640c6a5bcfd987b0c1c0b97567c026e5ccc' -or
        [int]$provenance.e21_weak_compositor_callbacks -ne 2 -or
        "$($provenance.e21_streaming_shutdown_guard)" -cne 'on' -or
        "$($provenance.codec_policy)" -cne 'h264-only') {
'@
$oldContract = $oldContract.Replace("`r`n", "`n")
$newContract = $newContract.Replace("`r`n", "`n")
$text = Replace-Exact $text $oldContract $newContract `
    'E21 media lifetime contract'

$oldJsSizeAnchor =
    '        $jsPlayBytes = [Text.Encoding]::UTF8.GetByteCount($jsPlayScript) + 1'
$newJsSizeAnchor = @'
        if ($Action -ceq 'js-probe') {
            $jsPlayScript = '(function(){var b=document.querySelector(''.ytp-large-play-button,.player-controls-play-pause-icon''),r=b&&b.getBoundingClientRect(),h=document.documentElement;h.setAttribute(''data-e21-button'',r?[r.left,r.top,r.width,r.height].join('',''):''none'');})();'
        }
        elseif ($Action -ceq 'js-play') {
            # Keep the QNX GDB memory write below the remote packet limit.
            $jsPlayScript = '(function(){var d=document,p=d.getElementById(''movie_player''),b=d.querySelector(''.ytp-large-play-button,.player-controls-play-pause-icon,.icon-button.player-control-play-pause-icon''),v=d.querySelector(''video'');try{if(p&&p.playVideo)p.playVideo();}catch(e){}try{if(b)b.click();}catch(e){}if(v){v.muted=true;v.playsInline=true;try{v.play();}catch(e){}}})();'
        }
        $jsPlayBytes = [Text.Encoding]::UTF8.GetByteCount($jsPlayScript) + 1
'@
$newJsSizeAnchor = $newJsSizeAnchor.Replace("`r`n", "`n")
$text = Replace-Exact $text $oldJsSizeAnchor $newJsSizeAnchor `
    'minimal QNX js-play payload'

foreach ($forbidden in @('B214', 'b214', 'E17', 'e17')) {
    if ($text.Contains($forbidden)) {
        throw "Stale B214 UI action marker remains: $forbidden"
    }
}
foreach ($required in @(
    'BB10Browser44-WPE2444-B218-E21MediaLifetimeR1-Debug-Rooted.bar.provenance.json',
    'wpe2444-e21-media-lifetime-bar-v1',
    '[int]$provenance.build_id -ne 218',
    '.device\e21-b218-ui-$Action-',
    'weak-compositor-callbacks-plus-shutdown-guards-v1',
    'e21_weak_compositor_callbacks',
    'Keep the QNX GDB memory write below the remote packet limit.',
    "[ValidateSet('now-smoke', 'tap', 'raw-tap', 'js-play', 'js-probe')]"
)) {
    if (-not $text.Contains($required)) {
        throw "B218 UI action marker missing: $required"
    }
}
[void][ScriptBlock]::Create($text)
[IO.File]::WriteAllText(
    $outputPath, $text, [Text.UTF8Encoding]::new($false))

Write-Output (
    'E21_B218_UI_ACTION_GENERATED=1 ' +
    "sha256=$(Get-LowerSha256 $outputPath)")
