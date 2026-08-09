param(
    [ValidateSet('Debug', 'Release', 'Both')]
    [string]$BuildFlavor = 'Both',
    [string]$AppRoot = 'C:\bb10dev\BB10Browser44-E10',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23',
    [switch]$GenerateOnly
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$parentGenerator = Join-Path $E23Root `
    'tools\windows\Build-WPE2444B227OpenMaxUntypedBars.ps1'
$parentGeneratedPath = Join-Path $AppRoot `
    'e23-package-b227-openmax-untyped-r4.generated.ps1'
$generatedPath = Join-Path $AppRoot `
    'e23-package-b228-openmax-frame-sync-r5.generated.ps1'
$expectedParentGeneratedSha256 =
    '4b7c7424a53ea43614969946b243ee4c47be04b56e9ed80b2f806d77784da7c5'
$expectedAppCommit = 'bb31f975f52c3371c476abe8301c65e4595a603e'
$expectedBaseAppCommit = 'aedf19307b6c59d73f942c62c7845d3dd751cd65'
$appBaseSettingsSha256 =
    'fc680c9c676fbccc9ccea70d11493f635d17e441a13f44594e0aa0db525b2cab'
$settingsSha256 =
    'f031fc6a5590ad98fa619152b6e91123c9d60cf0de100f6dd5f11efeadf66ea5'
$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-frame-sync-r5'
$parentEngineSha256 =
    'c6f5e1365a319778a6967a5bc5e3d7b2a74573a4fd57be5c775b3c43946987fb'
$engineSha256 =
    'fa9888a6fad8da9c0dc06afd2e5a194e2fbef6ca0e03a44d86a0e1d8cbd50a13'
$buildEngineSha256 =
    '0ede342785235ce63eb15f1a29ab0cf8563ac8ccb16a74e3b5ad7e0704d5fb94'
$patchSha256 =
    '595787e5ab4db62f99f4cdeabadec2ebb91e914674acbb035752f1acc72a115f'
$parentCppSha256 =
    '74ec0a47a8d9202807c5d82f6e2ad166917c194a513984ccf5c775a8c399e5db'
$cppSha256 =
    '831195bbe17bf5e56ba052906ef6f5c04a61b88d0ef19f175bb48327e298138d'
$parentHeaderSha256 =
    '6cc5c66e79168089d8ca0f6d9063c30876267ea0b41ebdaadc11d0319d837937'
$headerSha256 =
    '19fe7b31464c289aaca1da8fbaa68948f564d8c4cbab8e7f63ad53ce85588303'
$manifestSha256 =
    'ae025211e9cb8246ebf3c50f602cb39774da88556d686eec4d48f8b5d334b2d9'
$completeSha256 =
    'f79e42d1fd0ca7f336f21571071229cebf85ba4006d411acf2d96fefba83c31e'
$policySha256 =
    '0ea8f1f83201a5f383a0ee13786c1402505b4304f7dbcfc8ce89825740e42297'
$integrationSha256 =
    'bcc57de2b8caec9181172bd56d8bbdcb6368148701af76763e2b3725cad28c94'
$appBaseArtifactVolume = 'bb10browser-2444-artifacts-e3-pgo-use-r4'
$appBaseDepsVolume = 'bb10browser-2444-deps-e1-integrated-r3'

function Get-LowerSha256 {
    param([Parameter(Mandatory = $true)][string]$Path)
    return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant()
}

function Replace-Exact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne 1) {
        throw "B228 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

function Replace-AllExact {
    param(
        [Parameter(Mandatory = $true)][string]$Old,
        [Parameter(Mandatory = $true)][string]$New,
        [Parameter(Mandatory = $true)][int]$ExpectedCount,
        [Parameter(Mandatory = $true)][string]$Label
    )
    $Old = $Old.Replace("`r`n", "`n").Replace("`r", "`n")
    $New = $New.Replace("`r`n", "`n").Replace("`r", "`n")
    $count = [Regex]::Matches($script:text, [Regex]::Escape($Old)).Count
    if ($count -ne $ExpectedCount) {
        throw "B228 generator anchor mismatch label=$Label count=$count"
    }
    $script:text = $script:text.Replace($Old, $New)
}

if (-not (Test-Path -LiteralPath $parentGenerator -PathType Leaf)) {
    throw "Missing B227 parent generator: $parentGenerator"
}
& $parentGenerator -BuildFlavor Both -AppRoot $AppRoot `
    -E23Root $E23Root -GenerateOnly
if (-not $?) { throw 'B227 parent package generation failed' }
if ((Get-LowerSha256 $parentGeneratedPath) -cne
        $expectedParentGeneratedSha256) {
    throw 'Unexpected B227 generated package template hash'
}
$script:text = [IO.File]::ReadAllText($parentGeneratedPath).
    Replace("`r`n", "`n").Replace("`r", "`n")

$parameterAnchor = @'
    [string]$OutputBar = '',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23'
)
'@
$parameterContract = @'
    [string]$OutputBar = '',
    [string]$E23Root = 'C:\bb10dev\BB10Browser44-E23',
    [string]$AppBaseRoot = 'C:\bb10dev\BB10Browser44-E23',
    [string]$AppBaseBarRel = ''
)
'@
Replace-Exact $parameterAnchor $parameterContract 'app-base parameters'
Replace-Exact '$buildId = 227' '$buildId = 228' 'build ID'
Replace-Exact "`$revision = 'R4'" "`$revision = 'R5'" 'revision'
Replace-Exact `
    "`$expectedAppCommit = '$expectedBaseAppCommit'" `
    ("`$expectedBaseAppCommit = '$expectedBaseAppCommit'`n" +
        "`$expectedAppCommit = '$expectedAppCommit'") `
    'split base and current app commits'
Replace-Exact `
    "`$artifactVolume = 'bb10browser-2444-artifacts-e23-openmax-untyped-r4'" `
    "`$artifactVolume = '$artifactVolume'" 'artifact volume'
Replace-Exact `
    "`$e23SettingsSha256 = '6b20928fb52c81002273b27a1c4af2aa08d84c53f18d897075c40a833d84c515'" `
    "`$e23SettingsSha256 = '$settingsSha256'" 'R5 settings hash'
Replace-Exact `
    '"BB10Browser44-WPE2444-B227-E23OpenMaxUntypedR4-$BuildFlavor-Rooted.bar"' `
    '"BB10Browser44-WPE2444-B228-E23OpenMaxFrameSyncR5-$BuildFlavor-Rooted.bar"' `
    'output BAR'
Replace-Exact `
    '"bb10browser44-e23-b227-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    '"bb10browser44-e23-b228-$($BuildFlavor.ToLowerInvariant())-$stamp"' `
    'container name'
Replace-AllExact 'b227-e3-pgo-use-openmax-untyped-r4' `
    'b228-e3-pgo-use-openmax-frame-sync-r5' 3 'package profile'
Replace-Exact `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '227'" `
    "Set-ExactPackageRow `$packageLines 'build_id_override' '228'" `
    'PACKAGE_INPUTS build ID'
$packageBuildIdAnchor = @'
Set-ExactPackageRow $packageLines 'build_id_override' '228'
'@
$packageBuildIdContract = @'
Set-ExactPackageRow $packageLines 'build_id_override' '228'
Set-ExactPackageRow $packageLines 'app_commit' $expectedAppCommit
'@
Replace-Exact $packageBuildIdAnchor $packageBuildIdContract `
    'PACKAGE_INPUTS current app commit'

$settingsEvidenceAnchor = @'
Set-ExactPackageRow $packageLines 'hot_baseline_settings_sha256' `
    $e23SettingsSha256
'@
$settingsEvidenceContract = @'
Set-ExactPackageRow $packageLines 'hot_baseline_settings_sha256' `
    $e23SettingsSha256
Set-ExactPackageRow $packageLines 'hot_baseline_settings_bytes' '4607'
'@
Replace-Exact $settingsEvidenceAnchor $settingsEvidenceContract `
    'PACKAGE_INPUTS B228 settings evidence'

$outputDefaultAnchor = @'
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar =
        "BB10Browser44-WPE2444-B228-E23OpenMaxFrameSyncR5-$BuildFlavor-Rooted.bar"
}
'@
$outputDefaultContract = @'
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar =
        "BB10Browser44-WPE2444-B228-E23OpenMaxFrameSyncR5-$BuildFlavor-Rooted.bar"
}
if ([string]::IsNullOrWhiteSpace($AppBaseBarRel)) {
    $AppBaseBarRel =
        "BB10Browser44-WPE2444-B228-E23R5AppBase-$BuildFlavor-Rooted.bar"
}
'@
Replace-Exact $outputDefaultAnchor $outputDefaultContract `
    'app-base BAR default'

$basePathAnchor = @'
$baseProvenancePath = "$baseBar.provenance.json"
$outputPath = Join-Path $root $OutputBar
'@
$basePathContract = @'
$baseProvenancePath = "$baseBar.provenance.json"
$appBaseRootPath = (Resolve-Path -LiteralPath $AppBaseRoot).Path
$appBaseBar = Join-Path $appBaseRootPath $AppBaseBarRel
$appBaseProvenancePath = "$appBaseBar.provenance.json"
$outputPath = Join-Path $root $OutputBar
'@
Replace-Exact $basePathAnchor $basePathContract 'app-base paths'
Replace-Exact `
    'foreach ($requiredPath in @($baseBar, $baseProvenancePath, $docker, $e23PolicyPath)) {' `
    'foreach ($requiredPath in @($baseBar, $baseProvenancePath, $appBaseBar, $appBaseProvenancePath, $docker, $e23PolicyPath)) {' `
    'app-base preflight'
Replace-Exact '$baseAppCommit -cne $expectedAppCommit' `
    '$baseAppCommit -cne $expectedBaseAppCommit' 'base app commit check'

$toolIdentityAnchor = @'
$toolCommit = (git -C $root rev-parse HEAD).Trim()
if ($toolCommit -cne $expectedToolCommit) {
    throw "Unexpected E10 app commit: $toolCommit"
}
'@
$toolIdentityContract = @'
$toolCommit = (git -C $root rev-parse HEAD).Trim()
if ($toolCommit -cne $expectedToolCommit) {
    throw "Unexpected E10 app commit: $toolCommit"
}
$e23GeneratorCommit = (git -C $E23Root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or
        $e23GeneratorCommit -cnotmatch '^[0-9a-f]{40}$') {
    throw 'Could not resolve the B228 E23 generator commit'
}
$e23TrackedChanges = @(
    git -C $E23Root status --porcelain --untracked-files=no)
if ($LASTEXITCODE -ne 0 -or $e23TrackedChanges.Count -ne 0) {
    throw 'B228 E23 generator worktree is not clean'
}
$e23GeneratedScriptSha256 = Get-LowerSha256 $PSCommandPath
'@
Replace-Exact $toolIdentityAnchor $toolIdentityContract `
    'B228 E23 generator identity'

$baseProvenanceAnchor = @'
if ((Get-LowerSha256 $baseBar) -cne
        "$(Get-RequiredProperty $baseProvenance 'bar_sha256')".ToLowerInvariant()) {
    throw 'Base B206 app BAR hash does not match its provenance'
}
'@
$baseProvenanceContract = @"
if ((Get-LowerSha256 `$baseBar) -cne
        "`$(Get-RequiredProperty `$baseProvenance 'bar_sha256')".ToLowerInvariant()) {
    throw 'Base B206 app BAR hash does not match its provenance'
}

`$appBaseProvenance = Get-Content -Raw -LiteralPath `$appBaseProvenancePath | ConvertFrom-Json
`$appBaseStaging = [IO.Path]::GetFullPath(
    "`$(Get-RequiredProperty `$appBaseProvenance 'staging_dir')")
`$appBaseBarSha256 = "`$(Get-RequiredProperty `$appBaseProvenance 'bar_sha256')".ToLowerInvariant()
`$appBaseEntrySha256 = "`$(Get-RequiredProperty `$appBaseProvenance 'entry_sha256')".ToLowerInvariant()
`$appBaseSettingsSha256 = "`$(Get-RequiredProperty `$appBaseProvenance 'settings_sha256')".ToLowerInvariant()
if ("`$(Get-RequiredProperty `$appBaseProvenance 'app_commit')".ToLowerInvariant() -cne
        `$expectedAppCommit -or
        [int](Get-RequiredProperty `$appBaseProvenance 'build_id') -ne 228 -or
        "`$(Get-RequiredProperty `$appBaseProvenance 'build_flavor')" -cne `$BuildFlavor -or
        "`$(Get-RequiredProperty `$appBaseProvenance 'package_profile')" -cne
            'b228-e3-pgo-use-r4' -or
        "`$(Get-RequiredProperty `$appBaseProvenance 'artifact_volume')" -cne
            '$appBaseArtifactVolume' -or
        "`$(Get-RequiredProperty `$appBaseProvenance 'deps_volume')" -cne
            '$appBaseDepsVolume' -or
        `$appBaseSettingsSha256 -cne '$appBaseSettingsSha256' -or
        `$appBaseBarSha256 -cne (Get-LowerSha256 `$appBaseBar) -or
        -not `$appBaseStaging.StartsWith(
            "`$appBaseRootPath\", [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath `$appBaseStaging -PathType Container)) {
    throw 'B228 current-app E3 base provenance is inconsistent'
}
foreach (`$appBaseFile in @(
    [pscustomobject]@{ Path = Join-Path `$appBaseStaging 'BB10Browser44'; Sha = `$appBaseEntrySha256 },
    [pscustomobject]@{ Path = Join-Path `$appBaseStaging 'data\settings.conf'; Sha = `$appBaseSettingsSha256 }
)) {
    if (-not (Test-Path -LiteralPath `$appBaseFile.Path -PathType Leaf) -or
            (Get-LowerSha256 `$appBaseFile.Path) -cne `$appBaseFile.Sha) {
        throw "B228 app-base staged file hash mismatch: `$(`$appBaseFile.Path)"
    }
}
"@
Replace-Exact $baseProvenanceAnchor $baseProvenanceContract `
    'app-base provenance contract'

$overlayAnchor = @'
$baseFiles = Get-RelativeFileMap $baseStaging
Copy-Item -LiteralPath $baseStaging -Destination $staging -Recurse
'@
$overlayContract = @"
`$baseFiles = Get-RelativeFileMap `$baseStaging
Copy-Item -LiteralPath `$baseStaging -Destination `$staging -Recurse
Copy-Item -Force -LiteralPath (Join-Path `$appBaseStaging 'BB10Browser44') -Destination (Join-Path `$staging 'BB10Browser44')
Copy-Item -Force -LiteralPath (Join-Path `$appBaseStaging 'data\settings.conf') -Destination (Join-Path `$staging 'data\settings.conf')
`$appBaseAssets = Join-Path `$appBaseStaging 'assets'
foreach (`$asset in Get-ChildItem -LiteralPath `$appBaseAssets -File) {
    Copy-Item -Force -LiteralPath `$asset.FullName -Destination (Join-Path `$staging "assets\`$(`$asset.Name)")
}
if ((Get-LowerSha256 (Join-Path `$staging 'BB10Browser44')) -cne
        `$appBaseEntrySha256 -or
        (Get-LowerSha256 (Join-Path `$staging 'data\settings.conf')) -cne
            `$appBaseSettingsSha256) {
    throw 'B228 current-app overlay verification failed'
}
`$overlaySettingsText = [IO.File]::ReadAllText(
    (Join-Path `$staging 'data\settings.conf'))
foreach (`$requiredSetting in @(
    'media-openmax-frame-sync=finish',
    'media-openmax-player-repaint=on'
)) {
    if ([Regex]::Matches(`$overlaySettingsText,
            '(?m)^' + [Regex]::Escape(`$requiredSetting) + '\r?`$').Count -ne 1) {
        throw "B228 current-app setting missing or duplicated: `$requiredSetting"
    }
}
"@
Replace-Exact $overlayAnchor $overlayContract 'current app overlay'

$engineContractPattern =
    '(?ms)^test -s "\$root/E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST\.txt"\n' +
    '.*?^\(cd "\$parent_root" && sha256sum -c ' +
    'E10_GSTREAMER_DOM_COMPLETE\.sha256\)$'
$engineContractRegex = [Regex]::new($engineContractPattern)
if ($engineContractRegex.Matches($script:text).Count -ne 1) {
    throw 'B228 generator anchor mismatch label=R5 engine contract'
}
$newEngineContract = @"
test -s "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
test "`$(sha256sum "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt" | awk '{print `$1}')" = '$manifestSha256'
grep -Fxq schema=wpe2444-e23-openmax-frame-sync-engine-v5 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq stage=e23-openmax-frame-sync-r5 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq parent=e23-openmax-untyped-r4 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq parent_engine_sha256=$parentEngineSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq engine_sha256=$engineSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq build_engine_sha256=$buildEngineSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq patch_sha256=$patchSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq parent_cpp_sha256=$parentCppSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq cpp_sha256=$cppSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq parent_header_sha256=$parentHeaderSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq header_sha256=$headerSha256 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq target_max_dimensions=720x720 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq target_fps=60 "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq frame_sync_modes=finish,flush,none "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq default_frame_sync=finish "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq player_repaint_modes=on,off "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq default_player_repaint=on "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq metrics=decoded,scheduled,uploaded,late_dropped,coalesced "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq typed_mp4=openmax "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq type_less_mp4=openmax-url-aware "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq non_mp4_fallback=gstreamer "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq media_source=on "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq web_audio=on "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq pgo_stage=e3-use "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
grep -Fxq status=pass "`$root/E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt"
test -s "`$root/E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256"
test "`$(sha256sum "`$root/E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256" | awk '{print `$1}')" = '$completeSha256'
test -s "`$parent_root/E10_GSTREAMER_DOM_COMPLETE.sha256"
(cd "`$root" && sha256sum -c E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256)
(cd "`$parent_root" && sha256sum -c E10_GSTREAMER_DOM_COMPLETE.sha256)
"@
$script:text = $engineContractRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newEngineContract
    }, 1)
Replace-AllExact 'E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt' `
    'E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt' 1 `
    'engine manifest evidence copy'
Replace-AllExact 'E23_OPENMAX_UNTYPED_R4_COMPLETE.sha256' `
    'E23_OPENMAX_FRAME_SYNC_R5_COMPLETE.sha256' 1 `
    'engine completion evidence copy'

$markerAnchor = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$markerContract = @'
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_READY_E23_R3' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4' "$out/binaries/libWPEWebKit-2.0.so.1"
grep -aFq 'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $markerAnchor $markerContract 'R5 binary markers'
$playbackSummaryAnchor = @'
grep -aFq 'stage=playback-summary decoded=%llu presented=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
$playbackSummaryContract = @'
grep -aFq 'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu' "$out/binaries/libWPEWebKit-2.0.so.1"
'@
Replace-Exact $playbackSummaryAnchor $playbackSummaryContract `
    'R5 playback summary marker'

$allowedChangedAnchor = @'
    'lib/libWPEWebKit-2.0.so.1',
'@
$allowedChangedContract = @'
    'BB10Browser44',
    'lib/libWPEWebKit-2.0.so.1',
'@
Replace-Exact $allowedChangedAnchor $allowedChangedContract `
    'current app binary mutation'

$packageRowsPattern =
    "(?ms)^    \[pscustomobject\]@\{ key = 'e23_openmax_texturemapper';.*?" +
    "^    \[pscustomobject\]@\{ key = 'b227_packaging_tool_commit';.*?\},$"
$packageRowsRegex = [Regex]::new($packageRowsPattern)
if ($packageRowsRegex.Matches($script:text).Count -ne 1) {
    throw 'B228 generator anchor mismatch label=PACKAGE_INPUTS R5 rows'
}
$newPackageRows = @"
    [pscustomobject]@{ key = 'e23_openmax_texturemapper'; value = 'standard-html-video-frame-sync-runtime-v5' },
    [pscustomobject]@{ key = 'e23_typed_mp4'; value = 'openmax' },
    [pscustomobject]@{ key = 'e23_type_less_mp4'; value = 'openmax-url-aware' },
    [pscustomobject]@{ key = 'e23_non_mp4_fallback'; value = 'gstreamer' },
    [pscustomobject]@{ key = 'e23_artifact_volume'; value = '$artifactVolume' },
    [pscustomobject]@{ key = 'e23_parent_engine_sha256'; value = '$parentEngineSha256' },
    [pscustomobject]@{ key = 'e23_install_engine_sha256'; value = '$engineSha256' },
    [pscustomobject]@{ key = 'e23_build_engine_sha256'; value = '$buildEngineSha256' },
    [pscustomobject]@{ key = 'e23_patch_sha256'; value = '$patchSha256' },
    [pscustomobject]@{ key = 'e23_parent_cpp_sha256'; value = '$parentCppSha256' },
    [pscustomobject]@{ key = 'e23_cpp_sha256'; value = '$cppSha256' },
    [pscustomobject]@{ key = 'e23_parent_header_sha256'; value = '$parentHeaderSha256' },
    [pscustomobject]@{ key = 'e23_header_sha256'; value = '$headerSha256' },
    [pscustomobject]@{ key = 'e23_manifest_sha256'; value = '$manifestSha256' },
    [pscustomobject]@{ key = 'e23_complete_sha256'; value = '$completeSha256' },
    [pscustomobject]@{ key = 'e23_target_max_dimensions'; value = '720x720' },
    [pscustomobject]@{ key = 'e23_target_fps'; value = '60' },
    [pscustomobject]@{ key = 'e23_frame_sync_modes'; value = 'finish,flush,none' },
    [pscustomobject]@{ key = 'e23_default_frame_sync'; value = 'finish' },
    [pscustomobject]@{ key = 'e23_player_repaint_modes'; value = 'on,off' },
    [pscustomobject]@{ key = 'e23_default_player_repaint'; value = 'on' },
    [pscustomobject]@{ key = 'e23_frame_metrics'; value = 'decoded,scheduled,uploaded,late_dropped,coalesced' },
    [pscustomobject]@{ key = 'e23_decoder'; value = 'openmaxal-h264' },
    [pscustomobject]@{ key = 'e23_audio'; value = 'openmaxal-aac-output-mix' },
    [pscustomobject]@{ key = 'e23_render'; value = 'screen-nv12-eglimage-external-oes-texturemapper' },
    [pscustomobject]@{ key = 'e23_external_screen_overlay'; value = 'off' },
    [pscustomobject]@{ key = 'e23_javascript_playback_bridge'; value = 'off' },
    [pscustomobject]@{ key = 'b228_media_frame_ms'; value = '16' },
    [pscustomobject]@{ key = 'b228_frame_sync_default'; value = 'finish' },
    [pscustomobject]@{ key = 'b228_player_repaint_default'; value = 'on' },
    [pscustomobject]@{ key = 'b228_app_base_bar_sha256'; value = (Get-LowerSha256 `$appBaseBar) },
    [pscustomobject]@{ key = 'b228_app_base_entry_sha256'; value = `$appBaseEntrySha256 },
    [pscustomobject]@{ key = 'b228_app_base_settings_sha256'; value = `$appBaseSettingsSha256 },
    [pscustomobject]@{ key = 'b228_youtube_policy'; value = 'progressive-h264-aac-with-mse-query-control' },
    [pscustomobject]@{ key = 'b228_youtube_policy_sha256'; value = '$policySha256' },
    [pscustomobject]@{ key = 'b228_browser_integration_sha256'; value = '$integrationSha256' },
    [pscustomobject]@{ key = 'b228_parent_packaging_tool_commit'; value = `$expectedToolCommit },
    [pscustomobject]@{ key = 'b228_e23_generator_commit'; value = `$e23GeneratorCommit },
    [pscustomobject]@{ key = 'b228_generated_script_sha256'; value = `$e23GeneratedScriptSha256 },
"@
$script:text = $packageRowsRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newPackageRows.TrimEnd()
    }, 1)

$provenancePattern =
    "(?ms)^    schema = 'wpe2444-e23-openmax-untyped-bar-v4'\n" +
    '.*?^    packaging_tool_commit = \$expectedToolCommit$'
$provenanceRegex = [Regex]::new($provenancePattern)
if ($provenanceRegex.Matches($script:text).Count -ne 1) {
    throw 'B228 generator anchor mismatch label=R5 provenance rows'
}
$newProvenance = @"
    schema = 'wpe2444-e23-openmax-frame-sync-bar-v5'
    media_backend = 'standard-html-video-openmax-frame-sync-runtime-v5'
    e23_parent_engine_sha256 = '$parentEngineSha256'
    e23_install_engine_sha256 = '$engineSha256'
    e23_build_engine_sha256 = '$buildEngineSha256'
    e23_patch_sha256 = '$patchSha256'
    e23_parent_cpp_sha256 = '$parentCppSha256'
    e23_cpp_sha256 = '$cppSha256'
    e23_parent_header_sha256 = '$parentHeaderSha256'
    e23_header_sha256 = '$headerSha256'
    e23_manifest_sha256 = '$manifestSha256'
    e23_complete_sha256 = '$completeSha256'
    e23_target_max_dimensions = '720x720'
    e23_target_fps = 60
    e23_decoder = 'openmaxal-h264'
    e23_audio = 'openmaxal-aac-output-mix'
    e23_render = 'screen-nv12-eglimage-external-oes-texturemapper'
    e23_external_holepunch = 'on-backend-registration-only'
    e23_external_screen_overlay = 'off'
    e23_javascript_playback_bridge = 'off'
    e23_frame_sync_modes = 'finish,flush,none'
    e23_default_frame_sync = 'finish'
    e23_player_repaint_modes = 'on,off'
    e23_default_player_repaint = 'on'
    e23_standard_frame_metrics = 'decoded,scheduled,uploaded,late_dropped,coalesced'
    e23_typed_mp4 = 'openmax'
    e23_type_less_mp4 = 'openmax-url-aware'
    e23_non_mp4_fallback = 'gstreamer'
    youtube_policy = 'progressive-h264-aac-with-mse-query-control'
    youtube_policy_sha256 = '$policySha256'
    browser_integration_sha256 = '$integrationSha256'
    app_base_bar_sha256 = Get-LowerSha256 `$appBaseBar
    app_base_entry_sha256 = `$appBaseEntrySha256
    app_base_settings_sha256 = `$appBaseSettingsSha256
    e23_generator_commit = `$e23GeneratorCommit
    generated_script_sha256 = `$e23GeneratedScriptSha256
    packaging_tool_commit = `$expectedToolCommit
"@
$script:text = $provenanceRegex.Replace(
    $script:text, [Text.RegularExpressions.MatchEvaluator]{
        param($match)
        return $newProvenance.TrimEnd()
    }, 1)

Replace-Exact `
    "    unstripped_install_engine_sha256 = 'c6f5e1365a319778a6967a5bc5e3d7b2a74573a4fd57be5c775b3c43946987fb'" `
    "    unstripped_install_engine_sha256 = '$engineSha256'" `
    'unstripped install engine hash'
Replace-Exact `
    "    unstripped_build_engine_sha256 = 'e5ada2843abfa03c00f31905f39478a5238d8da8c46d750835657d254ffde1a5'" `
    "    unstripped_build_engine_sha256 = '$buildEngineSha256'" `
    'unstripped build engine hash'
Replace-Exact `
    "    'E23_B227_OPENMAX_UNTYPED_R4_BAR_BUILD_OK ' +" `
    "    'E23_B228_OPENMAX_FRAME_SYNC_R5_BAR_BUILD_OK ' +" `
    'success marker'

$script:text = $script:text.Replace("`r`n", "`n")
foreach ($required in @(
    '$baseBuildId = 217',
    '$buildId = 228',
    'wpe2444-e23-openmax-frame-sync-bar-v5',
    'E23_OPENMAX_FRAME_SYNC_R5_ENGINE_MANIFEST.txt',
    'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4',
    'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5',
    'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu',
    'media-openmax-frame-sync=finish',
    'media-openmax-player-repaint=on',
    'media-video-frame-ms=16',
    "Set-ExactPackageRow `$packageLines 'app_commit' `$expectedAppCommit",
    "Set-ExactPackageRow `$packageLines 'hot_baseline_settings_bytes' '4607'",
    'b228_e23_generator_commit',
    'b228_generated_script_sha256',
    'e23_generator_commit = $e23GeneratorCommit',
    'generated_script_sha256 = $e23GeneratedScriptSha256',
    $artifactVolume,
    $engineSha256,
    $patchSha256,
    $cppSha256,
    $settingsSha256,
    $expectedAppCommit,
    'E23_B228_OPENMAX_FRAME_SYNC_R5_BAR_BUILD_OK'
)) {
    if (-not $script:text.Contains($required)) {
        throw "B228 generated package marker missing: $required"
    }
}
foreach ($forbidden in @(
    '$buildId = 227',
    'wpe2444-e23-openmax-untyped-bar-v4',
    'E23_OPENMAX_UNTYPED_R4_ENGINE_MANIFEST.txt',
    'b227-e3-pgo-use-openmax-untyped-r4'
)) {
    if ($script:text.Contains($forbidden)) {
        throw "B228 generated package retained forbidden parent token: $forbidden"
    }
}
[void][ScriptBlock]::Create($script:text)
[IO.File]::WriteAllText(
    $generatedPath, $script:text, [Text.UTF8Encoding]::new($false))
$generatedSha256 = Get-LowerSha256 $generatedPath
if ($GenerateOnly) {
    Write-Output (
        "E23_B228_PACKAGE_GENERATOR_OK=1 generated_sha256=$generatedSha256")
    return
}

$flavors = if ($BuildFlavor -ceq 'Both') {
    @('Debug', 'Release')
} else {
    @($BuildFlavor)
}
foreach ($flavor in $flavors) {
    $appBaseBarRel =
        "BB10Browser44-WPE2444-B228-E23R5AppBase-$flavor-Rooted.bar"
    $appBaseBar = Join-Path $E23Root $appBaseBarRel
    $appBaseProvenance = "$appBaseBar.provenance.json"
    if ((Test-Path -LiteralPath $appBaseBar) -xor
            (Test-Path -LiteralPath $appBaseProvenance)) {
        throw "Partial B228 app-base output exists: $flavor"
    }
    if (-not (Test-Path -LiteralPath $appBaseBar -PathType Leaf)) {
        $runtimeVolume =
            "bb10browser-2444-runtime-b228-e23-r5-app-base-$($flavor.ToLowerInvariant())"
        & (Join-Path $E23Root 'tools\windows\Build-WPE2444Bar.ps1') `
            -OutputBar $appBaseBarRel `
            -ArtifactVolume $appBaseArtifactVolume `
            -DepsVolume $appBaseDepsVolume `
            -RuntimeVolume $runtimeVolume `
            -BuildId 228 -BuildFlavor $flavor -RequireE3PgoUse `
            -PinnedAppCommit $expectedAppCommit -IntermediateE3AppBase
        if (-not $?) { throw "B228 $flavor current-app base build failed" }
    }
    $appBaseBuildProvenance =
        Get-Content -Raw -LiteralPath $appBaseProvenance | ConvertFrom-Json
    $appBaseStaging = "$($appBaseBuildProvenance.staging_dir)"
    if ([string]::IsNullOrWhiteSpace($appBaseStaging) -or
            -not (Test-Path -LiteralPath $appBaseStaging -PathType Container)) {
        throw "B228 $flavor current-app base staging is unavailable"
    }
    $appBaseAuditArgs = @{
        BarRel = $appBaseBarRel
        AppRoot = $E23Root
        StagingDir = $appBaseStaging
        ExpectedBuildId = 228
        ExpectedFlavor = $flavor
        RequireScrollPriorityV12 = $true
        RequireQnxInteractiveQoSV13 = $true
        RequireKineticRecoveryV14 = $true
        RequireIdleCompositorV15 = $true
        RequireKineticProgressV16 = $true
        RequireInputPriorityV17 = $true
        RequireMotionIsolationV18 = $true
        RequireScrollQueueV19 = $true
        RequireInputGateV20 = $true
        RequireWorkerMicrotaskFairnessV1 = $true
        RequireQnxMessagePortDispatchV1 = $true
        RequireQnxShortDigestV1 = $true
        RequireQnxFlatShmCacheV1 = $true
        RequireQnxArmJitGateV1 = $true
        RequireQnxLaunchFailureV1 = $true
        RequireQnxSoftfpJitAbiV1 = $true
        RequireE3PgoUse = $true
        ExpectedHotBaselineSettingsSha256Override = $appBaseSettingsSha256
        ExpectedHotBaselineSettingsBytesOverride = 4607
        IntermediateE3AppBase = $true
    }
    & (Join-Path $E23Root 'tools\windows\Audit-WPE2444Bar.ps1') `
        @appBaseAuditArgs
    if (-not $?) { throw "B228 $flavor current-app base audit failed" }

    & $generatedPath -BuildFlavor $flavor -AppRoot $AppRoot `
        -E23Root $E23Root -AppBaseRoot $E23Root `
        -AppBaseBarRel $appBaseBarRel
    if (-not $?) { throw "B228 $flavor final package failed" }
}
