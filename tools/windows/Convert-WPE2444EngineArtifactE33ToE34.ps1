param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('WrapperSource', 'GeneratedPackager')]
    [string]$Mode,
    [Parameter(Mandatory = $true)]
    [AllowEmptyString()]
    [string]$Text
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$lineEnding = if ($Text.Contains("`r`n")) { "`r`n" } else { "`n" }
$workingText = $Text

function Convert-LineEndings {
    param([Parameter(Mandatory = $true)][AllowEmptyString()][string]$Value)

    $normalized = $Value.Replace("`r`n", "`n").Replace("`r", "`n")
    if ($script:lineEnding -ceq "`r`n") {
        return $normalized.Replace("`n", "`r`n")
    }
    return $normalized
}

function Replace-Required {
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Old,
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$New,
        [int]$ExpectedCount = 1
    )

    $oldValue = Convert-LineEndings $Old
    $newValue = Convert-LineEndings $New
    $count = [Regex]::Matches(
        $script:workingText, [Regex]::Escape($oldValue)).Count
    if ($count -ne $ExpectedCount) {
        throw (
            "E34 engine-artifact transform count mismatch " +
            "mode=$Mode expected=$ExpectedCount actual=$count anchor=$Old")
    }
    $script:workingText = $script:workingText.Replace($oldValue, $newValue)
}

if ($Mode -ceq 'WrapperSource') {
    $normalizedBytes = [Text.Encoding]::UTF8.GetBytes(
        $Text.Replace("`r`n", "`n").Replace("`r", "`n"))
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $sourceSha256 = ([BitConverter]::ToString(
            $algorithm.ComputeHash($normalizedBytes))).Replace(
                '-', '').ToLowerInvariant()
    }
    finally { $algorithm.Dispose() }
    $expectedSourceSha256 =
        '9494c769f73ecf2ab9630b609fd8088062b81d09678eac7ca952818b2d2be63c'
    if ($sourceSha256 -cne $expectedSourceSha256) {
        throw "B253 wrapper source fingerprint mismatch: $sourceSha256"
    }

    $anchor = '$directory = Split-Path -Parent $generated'
    $converterRow =
        '$text = & (Join-Path $AppRoot ''tools\windows\Convert-WPE2444EngineArtifactE33ToE34.ps1'') -Mode GeneratedPackager -Text $text'
    Replace-Required $anchor ($converterRow + $lineEnding + $anchor)
    Write-Output -NoEnumerate $workingText
    return
}

# The generated B253/B271 package logic is otherwise byte-derived from B270.
# These exact-count edits switch only the immutable engine artifact and its
# audit/provenance labels. The E33 media behavior remains the E34 parent.
Replace-Required `
    'wpe2444-e33-qnx-native-media-intermediate-hole-engine-r1' `
    'wpe2444-e34-clean-release-o2-gc-engine-r1'
Replace-Required 'e33-qnx-native-media-intermediate-hole-bar-r1' `
    'e34-clean-release-o2-gc-bar-r1'
Replace-Required 'e33-qnx-native-media-intermediate-hole-r1' `
    'e34-clean-release-o2-gc-r1' 5
Replace-Required 'E33_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_R1' `
    'E34_CLEAN_RELEASE_O2_GC' 7
Replace-Required 'E33_EXPORT' 'E34_EXPORT' 6
Replace-Required 'e33-export' 'e34-export' 3
Replace-Required 'Export-E33Artifacts' 'Export-E34Artifacts' 2
Replace-Required 'e33-engine-dynamic' 'e34-engine-dynamic' 8
Replace-Required 'e33-unstripped-engine-dynamic' `
    'e34-unstripped-engine-dynamic'
Replace-Required 'e33-staged-engine-dynamic' `
    'e34-staged-engine-dynamic'
Replace-Required 'E33QnxNativeMediaIntermediateHoleR1' `
    'E34CleanReleaseO2GCR1'
Replace-Required 'bb10browser44-e33-' 'bb10browser44-e34-'
Replace-Required 'isolated E33 export container' `
    'isolated E34 export container'
Replace-Required 'E33 artifact' 'E34 artifact' 2
Replace-Required 'E33 binary' 'E34 binary'
Replace-Required 'E33 worktree' 'E34 worktree'
Replace-Required 'E33_QNX_MEDIA_RENDERER_RECREATE_BAR_OK' `
    'E34_CLEAN_RELEASE_O2_GC_BAR_OK'
Replace-Required 'e33_engine_artifact_volume' `
    'e34_engine_artifact_volume'
Replace-Required 'e33_staged_engine_sha256' `
    'e34_staged_engine_sha256'

$oldManifestAudit = @(
    'grep -Fxq schema=wpe2444-e34-clean-release-o2-gc-engine-r1 "$manifest"',
    'grep -Fxq stage=e34-clean-release-o2-gc-r1 "$manifest"',
    'grep -Fxq parent=e32-qnx-native-media-alpha-clear-r1 "$manifest"',
    'grep -Fxq parent_engine_sha256=304a2ae43560bd1cdcc62c0f0a7505e0767fe61a57abd6a4103cf1f220258422 "$manifest"',
    'grep -Fxq geometry_space=root "$manifest"',
    'grep -Fxq intermediate_commit=transparent-clear-then-source-over "$manifest"',
    'grep -Fxq parent_codec_policy=e28-h264-only-retained "$manifest"',
    'grep -Fxq eos_policy=html-media-ended "$manifest"',
    'grep -Fxq loop_policy=deferred-renderer-recreate "$manifest"',
    'grep -Fxq source_transition=renderer-recreate "$manifest"',
    'grep -Fxq parent_crash_fix=e27-deferred-gl-resource-delete-retained "$manifest"',
    'grep -Fxq decoder=qnx-mmrenderer-h264-aac "$manifest"',
    'grep -Fxq capability_policy=canplaytype-mediasource-mediacapabilities-h264-consistent "$manifest"',
    'grep -Fxq youtube_default_path=progressive-h264-aac "$manifest"',
    'grep -Fxq composition=e26-texturemapper-retained "$manifest"',
    'grep -Fxq javascript_playback_bridge=off "$manifest"',
    'grep -Fxq app_overlay=off "$manifest"',
    'grep -Fxq media_source=compiled-on-runtime-and-per-site-setting "$manifest"',
    'grep -Fxq status=pass "$manifest"'
) -join $lineEnding
$newManifestAudit = @(
    'grep -Fxq schema=wpe2444-e34-clean-release-o2-gc-engine-r1 "$manifest"',
    'grep -Fxq stage=e34-clean-release-o2-gc-r1 "$manifest"',
    'grep -Fxq parent=e33-qnx-native-media-intermediate-hole-r1 "$manifest"',
    'grep -Fxq parent_engine_sha256=459a904ae8ce8e519786f97925dc6986b9afaac0e0499c03a0cc860372d60069 "$manifest"',
    'grep -Fxq engine_sha256=0d475aa0c8f45e4aa26e52f66da6f9c8d74a45186c09da6a51705bef93884bcb "$manifest"',
    'grep -Fxq engine_size_bytes=71104456 "$manifest"',
    'grep -Fxq source_code_changes=none "$manifest"',
    'grep -Fxq build_type=Release "$manifest"',
    'grep -Fxq release_flags=O2,DNDEBUG,no-slp-vectorize,function-sections,data-sections "$manifest"',
    'grep -Fxq final_link_flags=gc-sections,noexecstack "$manifest"',
    'grep -Fxq pgo=off "$manifest"',
    'grep -Fxq ccache=off "$manifest"',
    'grep -Fxq jit=on "$manifest"',
    'grep -Fxq dfg_jit=on "$manifest"',
    'grep -Fxq wasm=on-interpreter-only-jits-off "$manifest"',
    'grep -Fxq qnx_media=openmax-video-on-external-holepunch-on "$manifest"',
    'grep -Fxq media_source=on "$manifest"',
    'grep -Fxq compile_total=1660 "$manifest"',
    'grep -Fxq final_link_total=8 "$manifest"',
    'grep -Fxq post_build_plan_steps=524 "$manifest"',
    'grep -Fxq retained_media_contract=source-hash,object-marker,link-graph,live-symbol "$manifest"',
    'grep -Fxq abi_needed_delta=0 "$manifest"',
    'grep -Fxq abi_defined_delta=0 "$manifest"',
    'grep -Fxq arm_attribute_delta=0 "$manifest"',
    'grep -Fxq status=pass "$manifest"'
) -join $lineEnding
Replace-Required $oldManifestAudit $newManifestAudit

foreach ($deadMarker in @(
    'BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1',
    'BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1',
    'BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1',
    'BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1'
)) {
    $deadMarkerRows = @(
        "grep -aFq $deadMarker \",
        '  "$out/binaries/libWPEWebKit-2.0.so.1"'
    ) -join $lineEnding
    Replace-Required $deadMarkerRows ''
}
$codecMarkerRows = @(
    'grep -aFq BB10_WPE_MEDIA_CODEC_POLICY \',
    '  "$out/binaries/libWPEWebKit-2.0.so.1"'
) -join $lineEnding
$liveMarkerRows = @(
    'grep -aFq BB10_WPE_MEDIA_CODEC_POLICY \',
    '  "$out/binaries/libWPEWebKit-2.0.so.1"',
    'grep -aFq BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR \',
    '  "$out/binaries/libWPEWebKit-2.0.so.1"'
) -join $lineEnding
Replace-Required $codecMarkerRows $liveMarkerRows

$oldStagedMarkers = @(
    '    Assert-AsciiMarkers -Path $stagedEngine -Patterns @(',
    "        'BB10_WPE2444_QNX_NATIVE_UNDERLAY_E26_R1',",
    "        'BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1',",
    "        'BB10_WPE2444_QNX_NATIVE_DOWNLOAD_E26_R1',",
    "        'BB10_WPE2444_QNX_NATIVE_UNTYPED_E26_R1',",
    "        'BB10_WPE2444_QNX_NATIVE_UNDERLAY_ALPHA_E26_R1',",
    "        'BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1'",
    '    )'
) -join $lineEnding
$newStagedMarkers = @(
    '    Assert-AsciiMarkers -Path $stagedEngine -Patterns @(',
    "        'BB10_WPE2444_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_E33_R1',",
    "        'BB10_WPE_MEDIA_CODEC_POLICY',",
    "        'BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR'",
    '    )'
) -join $lineEnding
Replace-Required $oldStagedMarkers $newStagedMarkers

$oldParentRows = @(
    '        [pscustomobject]@{',
    "            Key = 'e33_parent_engine'",
    "            Value = 'e32-qnx-native-media-alpha-clear-r1'",
    '        },'
) -join $lineEnding
$newParentRows = @(
    '        [pscustomobject]@{',
    "            Key = 'e34_parent_engine'",
    "            Value = 'e33-qnx-native-media-intermediate-hole-r1'",
    '        },',
    '        [pscustomobject]@{',
    "            Key = 'e34_artifact_engine_sha256'",
    "            Value = '0d475aa0c8f45e4aa26e52f66da6f9c8d74a45186c09da6a51705bef93884bcb'",
    '        },',
    '        [pscustomobject]@{',
    "            Key = 'e34_source_code_changes'",
    "            Value = 'none'",
    '        },',
    '        [pscustomobject]@{',
    "            Key = 'e34_release_flags'",
    "            Value = 'O2,DNDEBUG,no-slp-vectorize,function-sections,data-sections'",
    '        },',
    '        [pscustomobject]@{',
    "            Key = 'e34_final_link_flags'",
    "            Value = 'gc-sections,noexecstack'",
    '        },',
    '        [pscustomobject]@{',
    "            Key = 'e34_pgo'",
    "            Value = 'off'",
    '        },',
    '        [pscustomobject]@{',
    "            Key = 'e34_ccache'",
    "            Value = 'off'",
    '        },'
) -join $lineEnding
Replace-Required $oldParentRows $newParentRows

$oldProvenanceParent =
    "        engine_parent = 'e32-qnx-native-media-alpha-clear-r1'"
$newProvenanceParent = @(
    "        engine_parent = 'e33-qnx-native-media-intermediate-hole-r1'",
    "        engine_source_code_changes = 'none'",
    "        engine_release_flags = 'O2,DNDEBUG,no-slp-vectorize,function-sections,data-sections'",
    "        engine_final_link_flags = 'gc-sections,noexecstack'",
    "        engine_pgo = 'off'",
    "        engine_ccache = 'off'"
) -join $lineEnding
Replace-Required $oldProvenanceParent $newProvenanceParent

Write-Output -NoEnumerate $workingText
