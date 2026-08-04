param(
    [Parameter(Mandatory = $true)]
    [string]$BarRel,
    [Parameter(Mandatory = $true)]
    [string]$StagingDir,
    [Parameter(Mandatory = $true)]
    [string]$ProductBaseStagingDir,
    [Parameter(Mandatory = $true)]
    [string]$AppBaseStagingDir,
    [Parameter(Mandatory = $true)]
    [string]$DescriptorPath,
    [ValidateRange(1, 65535)]
    [int]$ExpectedBuildId = 162,
    [Parameter(Mandatory = $true)]
    [ValidateSet('Debug', 'Release')]
    [string]$ExpectedFlavor,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{40}$')]
    [string]$ExpectedAppCommit,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedProductBaseBarSha256,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedAppBaseBarSha256,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedEntrySha256,
    [Parameter(Mandatory = $true)]
    [ValidatePattern('^[0-9a-f]{64}$')]
    [string]$ExpectedSettingsSha256
)

# B161 has two independently audited deltas:
#   B160 product -> B161 current-app E3 base
#   B161 current-app E3 base -> B161 consolidated E5 candidate
# This keeps an old B160 executable from being silently reused when the engine
# is overlaid. The E5 contract below deliberately fails closed until the engine
# build fixes its immutable volume, evidence names, hashes, labels, and markers.

$ErrorActionPreference = 'Stop'
$contractFinalized = $true
$expectedProductBaseEngineSha256 =
    'ec1759fc538eef44d260fe364df6e7dbc7543f28ee676ff21abc3d9493c83ea5'
$expectedProductBaseSettingsSha256 =
    '84d16f8e901edfd2b43253ca00010eaecaf4986286f205846f34f5ccb612db24'
$expectedProductBaseAppCommit =
    '2f2f6a0488092a8f970e5be28d2f7631cbc2e6c2'
$expectedE3ArtifactVolume =
    'bb10browser-2444-artifacts-e3-pgo-use-r4'
$expectedE3DepsVolume =
    'bb10browser-2444-deps-e1-integrated-r3'
$expectedE5ArtifactVolume =
    'bb10browser-2444-artifacts-e5-consolidated-r2'
$expectedE5Profile = 'bb10browser-2444-e5-consolidated-r1'
$expectedE5SourceEngineSha256 =
    '006ad1ea557e2d007a8d98304528ff1c50fbbd95f8c66b32dba17f0c297b4a01'
$expectedE5StagedEngineSha256 =
    'e433ac2bfdb9288610160e756ba196ce7ae8f7a5b4369557e9105267e3f0f10a'
$evidenceRelativeRoot = 'lib/build-provenance/e5-consolidated'
$evidenceNames = @(
    'E5_CONSOLIDATED_ARTIFACT_GATE.txt',
    'E5_CONSOLIDATED_BUILD_GRAPH_CONTRACT.txt',
    'E5_CONSOLIDATED_BUILD_MANIFEST.txt',
    'E5_CONSOLIDATED_CHANGED_TU_CONTRACT.txt',
    'E5_CONSOLIDATED_COMPLETE.sha256',
    'E5_CONSOLIDATED_COMPLETE.txt',
    'E5_CONSOLIDATED_INSTALL_INVENTORY.txt',
    'E5_CONSOLIDATED_SOURCE_DELTA.txt',
    'WORKER_MICROTASK_BUDGET_V2_BUILD_MANIFEST.txt',
    'e5-committed-tools.tar',
    'e5-consolidated-build.log'
)
$requiredEngineMarkers = @(
    'BB10_WPE2444_QNX_FCP_IMAGE_ADMISSION_E5|contract=v1|environment=BB10_WPE_FCP_IMAGE_ADMISSION|enabled=1|default=off|scope=author-loading-lazy-native-near-viewport-only|timeout-ms=1500|pending-cap=24|release-batch=4|fcp-release=enabled|fail-open=enabled|telemetry=sync-image-decode|priority-boost=absent',
    'BB10_WPE_FCP_IMAGE_ADMISSION',
    'BB10_WPE2444_QNX_WORKER_MICROTASK_BUDGET_V2|contract=v1|environment=BB10_WPE_WORKER_MICROTASK_BUDGET|allowed=0,32,64,96,128,256,512|default=0|scope=worker-only|unit=executed-active-microtask-queue-entry|trigger=self-replenishing-chain-only|read-once=per-webprocess|abi=unchanged|headers=unchanged|checkpoint-algorithm=unchanged',
    'sync-image-decode'
)
$requiredBuildManifestRows = @(
    'schema=wpe2444-e5-consolidated-build-v1',
    'profile=bb10browser-2444-e5-consolidated-r1',
    'stage=e5-consolidated',
    'classification=experimental-e3-direct-profile-use-derivative',
    'canonical_pgo_promotion_allowed=false',
    'parent_profile=bb10browser-2444-e3-pgo-use-r4',
    'parent_engine_sha256=0ffddbf729c4ea276ef6ca82892b5025fdf458062d5ff880397e688c0eec9672',
    'engine_sha256=006ad1ea557e2d007a8d98304528ff1c50fbbd95f8c66b32dba17f0c297b4a01',
    'docker_image_id=sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba',
    'tool_git_head=a4a876a55d732063961ae4d876141767adf1e78d',
    'tool_tree=4aa75c7bd9358828ab0ecb918ae7194054f8efcd',
    'tool_bundle_sha256=b8e3eb6b12498e67580fd053c61f144e47c690a037927637fbd6969f29cd63b6',
    'tool_archive_sha256=d22a7e82ed0adeca921d3e5bbf11f10ab98b0bc2de6b53059e62b43bf7941821',
    'invocation=6a3cf3df37f4431dbe44444895506a24',
    'volume_owner=4bce17b2248c4066a573724d403d0a62',
    'source_delta_sha256=1b90e75454560d8b64a708768956e8a867d699ef558248933ac4b274520769ab',
    'changed_tu_contract_sha256=99869cad44b66dfd091ef1391b9d613c42bbdc764190414def1a8df00f12fa62',
    'build_graph_contract_sha256=ac179cfbcf0f41d1699feb8f4a906a6ce311c48708d44dcadfb64ba92725cac2',
    'impacted_tu_count=11',
    'strict_tu_count=6',
    'minimal_stale_pgo_tu_count=5',
    'link_response_input_count=1599',
    'link_response_sha256=13d20472889cc879df62f5c6a1a3bf96365efae27129806b24b04212e954682a',
    'engine_link_execution_count=1',
    'worker_microtask_budget_default=0',
    'fcp_image_admission_default=off',
    'webcore_phase_telemetry_default=off',
    'style_subphase_telemetry_gate=inherited-webcore-phase-telemetry',
    'e4_image_priority_boost=absent',
    'build_log_sha256=fcb31c5d13ddcbe4edd8e66b0f3957b84d0062214b3629eb5a19e4a7ca5df9a3',
    'status=pass'
)
$requiredArtifactGateRows = @(
    'schema=wpe2444-e5-consolidated-artifact-gate-v1',
    'profile=bb10browser-2444-e5-consolidated-r1',
    'candidate_sha256=006ad1ea557e2d007a8d98304528ff1c50fbbd95f8c66b32dba17f0c297b4a01',
    'parent_sha256=0ffddbf729c4ea276ef6ca82892b5025fdf458062d5ff880397e688c0eec9672',
    'install_inventory_count=108',
    'install_inventory_sha256=6514b22e44919aeb5417f048f1751178a328aaca1929ab9cec2fd1eb1d7c4f3d',
    'shipped_elf_count=5',
    'defined_public_abi=match-e3-all-shipped-elf',
    'undefined_dynamic_abi=match-e3-all-shipped-elf',
    'needed_soname=match-e3-all-shipped-elf',
    'selected_elf_header=match-e3-all-shipped-elf',
    'arm_attributes=match-e3-all-shipped-elf',
    'tls_program_header=match-e3-all-shipped-elf',
    'tls_sections=match-e3-all-shipped-elf',
    'tls_relocations=match-e3-all-shipped-elf',
    'runtime_helpers=match-e3-all-shipped-elf',
    'textrel=absent-all-shipped-elf',
    'gnu_stack=exactly-one-rw-nonexec-all-shipped-elf',
    'profile_sections=absent-all-shipped-elf',
    'profile_runtime=absent-all-shipped-elf',
    'build_manifest_sha256=8d7bf5c859a8be57ba35f85091899c1046373f5252acb3d78d1eda6d7bddfd33',
    'elf_gate_tree_sha256=5e46ad2ef17da903cc87a6583dce2889ad6d85819b8a70d295c41c72ed341569',
    'status=pass'
)
$requiredAppMarkers = @(
    'fcp-image-admission',
    'BB10_WPE_FCP_IMAGE_ADMISSION',
    'allowed=0,32,64,96,128,256,512',
    'APP_KEYBOARD_NATIVE feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1 event=arrival',
    'APP_KEYBOARD_NATIVE feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1 event=dispatch'
)
if ($ExpectedBuildId -ge 162) {
    $requiredAppMarkers += 'GATE7_MEM_GUARD_RANGE'
}
if ($ExpectedBuildId -ge 176) {
    $requiredAppMarkers += @(
        'BB10_QNX_MEDIA_BRIDGE_V1',
        'GATE10_MEDIA_BRIDGE registered=%d connected=%d signal_id=%lu backend=qnx-mmrenderer formats=h264-aac-mp4-hls'
    )
}
if ($ExpectedBuildId -ge 177) {
    $requiredAppMarkers +=
        'GATE10_MEDIA_PROBE videos=%d autoplay=%d ready=%s'
}
if ($ExpectedBuildId -ge 178) {
    $requiredAppMarkers += 'data-bb10-media-ready'
}
if ($ExpectedBuildId -ge 179) {
    $requiredAppMarkers += @(
        'OPT_USERAGENT',
        'url_bytes=%zu'
    )
}
if ($ExpectedBuildId -ge 180) {
    $requiredAppMarkers += @(
        'GATE10_MEDIA_SETTINGS enabled=%d source=%s',
        'OPT_CAINFO',
        'BB10_MEDIA_CAINFO',
        '/accounts/1000/shared/misc/BB10Browser44/cacert-',
        '/accounts/1000/shared/misc/BB10Browser44/cacert.pem'
    )
}
if ($ExpectedBuildId -ge 181) {
    $requiredAppMarkers += @(
        'renderer-default',
        'googlevideo-parameters',
        'googlevideo-default-fallback',
        'transport=%s'
    )
}
if ($ExpectedBuildId -ge 182) {
    $requiredAppMarkers += @(
        'BB10_QNX_MEDIA_DOWNLOAD_V1',
        'googlevideo-download-pending',
        'googlevideo-libsoup-local',
        'download_bytes=%llu'
    )
}
if ($ExpectedBuildId -ge 183) {
    $requiredAppMarkers = @($requiredAppMarkers | Where-Object {
        $_ -cne 'BB10_QNX_MEDIA_DOWNLOAD_V1'
    })
    $requiredAppMarkers += @(
        'BB10_QNX_MEDIA_DOWNLOAD_V2',
        'http-status-%s',
        'Sec-Fetch-Dest'
    )
}
if ($ExpectedBuildId -ge 189) {
    $requiredAppMarkers += @(
        'BB10_QNX_MEDIA_ASPECT_CONTAIN_V1',
        'GATE10_MEDIA_ASPECT_CONTAIN slot=%d,%d/%dx%d source=%d,%d buffer=%d,%d output=%d,%d/%dx%d fit=%s rc=%d/%d reason=%s',
        'BB10_WPE_SLOW_SCRIPT_TELEMETRY',
        'BB10_WPE_IMAGE_ASYNC_DECODE_THRESHOLD_KB'
    )
}
if ($ExpectedBuildId -ge 190) {
    $requiredAppMarkers += @(
        'BB10_WPE_JPEG_SUBSAMPLING_MAX_LEVEL',
        'BB10_WPE_IMAGE_DECODE_TELEMETRY'
    )
}
if (-not $contractFinalized) {
    throw (
        'B161 E5 audit contract is not finalized. Pin the immutable E5 ' +
        'artifact volume, profile, evidence files, engine hashes, labels, ' +
        'markers, and manifest rows before use.'
    )
}
if ($ExpectedBuildId -notin @(161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190)) {
    throw 'The consolidated E5 candidate supports BuildId 161 through 190 only.'
}
$candidatePackageProfile = "b$ExpectedBuildId-e5-consolidated-r1"

$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$bar = Join-Path $root $BarRel
$staging = (Resolve-Path -LiteralPath $StagingDir).Path
$productBaseStaging =
    (Resolve-Path -LiteralPath $ProductBaseStagingDir).Path
$appBaseStaging = (Resolve-Path -LiteralPath $AppBaseStagingDir).Path
$descriptor = (Resolve-Path -LiteralPath $DescriptorPath).Path
foreach ($scopedPath in @(
    $bar,
    $staging,
    $productBaseStaging,
    $appBaseStaging,
    $descriptor
)) {
    $fullScopedPath = [IO.Path]::GetFullPath($scopedPath)
    if (-not $fullScopedPath.StartsWith(
            "$root\",
            [StringComparison]::OrdinalIgnoreCase)) {
        throw "B161 E5 audit path escapes the app root: $fullScopedPath"
    }
}
foreach ($requiredPath in @($bar, $descriptor)) {
    if (-not (Test-Path -LiteralPath $requiredPath -PathType Leaf)) {
        throw "B161 E5 audit input is missing: $requiredPath"
    }
}

function Get-LowerSha256 {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash
    return $hash.ToLowerInvariant()
}

function Get-RelativeFileMap {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path
    )
    $prefix = $Path.TrimEnd('\') + '\'
    $map = [Collections.Generic.Dictionary[string, object]]::new(
        [StringComparer]::Ordinal)
    foreach ($file in Get-ChildItem -LiteralPath $Path -Recurse -File) {
        $relative =
            $file.FullName.Substring($prefix.Length).Replace('\', '/')
        if ($map.ContainsKey($relative)) {
            throw "Duplicate staging relative path: $relative"
        }
        $map.Add($relative, [pscustomobject]@{
            path = $file.FullName
            bytes = [long]$file.Length
            sha256 = Get-LowerSha256 -Path $file.FullName
        })
    }
    return $map
}

function Get-ExactManifestValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,
        [Parameter(Mandatory = $true)]
        [string]$Field,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )
    $matches = [regex]::Matches(
        $Text,
        "(?m)^$([regex]::Escape($Field))=([^\r\n]*)\r?$")
    if ($matches.Count -ne 1) {
        throw "$Context field is missing or duplicated: $Field"
    }
    return $matches[0].Groups[1].Value
}

function Assert-ManifestRows {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,
        [Parameter(Mandatory = $true)]
        [string[]]$Rows,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )
    foreach ($row in $Rows) {
        $parts = $row.Split('=', 2)
        if ($parts.Count -ne 2 -or
                [string]::IsNullOrWhiteSpace($parts[0])) {
            throw "$Context expected row is malformed: $row"
        }
        $actual = Get-ExactManifestValue `
            -Text $Text -Field $parts[0] -Context $Context
        if ($actual -cne $parts[1]) {
            throw "$Context row mismatch: $($parts[0])"
        }
    }
}

function Assert-FileContainsAsciiPatternsLowMemory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string[]]$Patterns,
        [switch]$MustBeAbsent
    )
    $pending = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    $maxPatternLength = 0
    foreach ($pattern in $Patterns) {
        if ([string]::IsNullOrEmpty($pattern)) {
            throw 'B161 E5 binary pattern must not be empty'
        }
        [void]$pending.Add($pattern)
        $maxPatternLength = [Math]::Max(
            $maxPatternLength,
            $pattern.Length)
    }
    $stream = [IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] (1024 * 1024)
        $carry = ''
        while ($MustBeAbsent -or $pending.Count -gt 0) {
            $count = $stream.Read($buffer, 0, $buffer.Length)
            if ($count -le 0) { break }
            $chunk = $carry +
                [Text.Encoding]::ASCII.GetString($buffer, 0, $count)
            foreach ($pattern in @($pending)) {
                if ($chunk.IndexOf(
                        $pattern,
                        [StringComparison]::Ordinal) -ge 0) {
                    if ($MustBeAbsent) {
                        throw (
                            'B161 E5 engine contains a forbidden marker: ' +
                            $pattern
                        )
                    }
                    [void]$pending.Remove($pattern)
                }
            }
            $carryLength = [Math]::Min(
                $maxPatternLength - 1,
                $chunk.Length)
            $carry = if ($carryLength -gt 0) {
                $chunk.Substring($chunk.Length - $carryLength)
            } else {
                ''
            }
        }
    }
    finally {
        $stream.Dispose()
    }
    if (-not $MustBeAbsent -and $pending.Count -gt 0) {
        throw (
            'B161 E5 engine marker is missing: ' +
            (@($pending) -join ', ')
        )
    }
}

$productFiles = Get-RelativeFileMap -Path $productBaseStaging
$appBaseFiles = Get-RelativeFileMap -Path $appBaseStaging
$candidateFiles = Get-RelativeFileMap -Path $staging
$engineRelative = 'lib/libWPEWebKit-2.0.so.1'
$entryRelative = 'BB10Browser44'
$settingsRelative = 'data/settings.conf'
$packageInputsRelative = 'lib/build-provenance/PACKAGE_INPUTS.txt'
$containerRuntimeManifestRelative =
    'lib/build-provenance/runtime-sha256.txt'
$runtimeManifestRelative =
    'lib/build-provenance/runtime-windows-sha256.txt'
foreach ($requiredRelative in @(
    $engineRelative,
    $entryRelative,
    $settingsRelative,
    $packageInputsRelative,
    $containerRuntimeManifestRelative,
    $runtimeManifestRelative
)) {
    foreach ($fileSet in @(
        [pscustomobject]@{
            name = 'B160 product'
            map = $productFiles
        },
        [pscustomobject]@{
            name = 'B161 app base'
            map = $appBaseFiles
        },
        [pscustomobject]@{
            name = 'B161 E5 candidate'
            map = $candidateFiles
        }
    )) {
        if (-not $fileSet.map.ContainsKey($requiredRelative)) {
            throw "$($fileSet.name) lacks required file: $requiredRelative"
        }
    }
}

# B160 -> current-app E3 may change the rebuilt entry and package-local
# provenance. B163 additionally carries the audited app-only scroll-settle
# setting; older build IDs keep byte-identical product settings.
$allowedAppDelta = @(
    $entryRelative,
    $packageInputsRelative,
    $containerRuntimeManifestRelative,
    $runtimeManifestRelative
)
if ($ExpectedBuildId -ge 163) {
    $allowedAppDelta += $settingsRelative
}
if ($ExpectedBuildId -ge 170) {
    # The packager rewrites its asset index when the asset set changes.
    $allowedAppDelta += 'assets/.assets.index'
}
if ($ExpectedBuildId -ge 176) {
    # B176 replaces the former YouTube list-only shim with the audited QNX
    # hardware media bridge. No other historical product asset is mutable.
    $allowedAppDelta += 'assets/browser-integration.js'
}
if ($ExpectedBuildId -ge 189) {
    # B189 keeps Release quiet while allowing Debug to route opt-in WebCore
    # phase and slow-script telemetry into a RAM-only WebProcess log. The
    # launcher is installed under both process names from the same audited
    # source; the corresponding .bin engine executables remain immutable.
    $allowedAppDelta += @(
        'libexec/wpe-webkit-2.0/WPEWebProcess',
        'libexec/wpe-webkit-2.0/WPENetworkProcess'
    )
}
# b170 adds the first-party analytics rule set as a new packaged asset, so
# the app base legitimately carries one file the B160 product never had.
# Additions are audited by name below; removals stay forbidden.
$allowedAppAdditions = @()
if ($ExpectedBuildId -ge 170) {
    $allowedAppAdditions +=
        'assets/content-blocker-firstparty.json'
}
foreach ($relative in $appBaseFiles.Keys) {
    if ($productFiles.ContainsKey($relative)) { continue }
    if ($relative -notin $allowedAppAdditions) {
        throw "B161 app-base staging added an unexpected file: $relative"
    }
}
if ($productFiles.Count -ne
        ($appBaseFiles.Count - $allowedAppAdditions.Count)) {
    throw 'B161 app-base staging changed the B160 product file count'
}
foreach ($relative in $productFiles.Keys) {
    if (-not $appBaseFiles.ContainsKey($relative)) {
        throw "B161 app-base staging dropped a B160 file: $relative"
    }
    if ($relative -in $allowedAppDelta) { continue }
    if ($productFiles[$relative].sha256 -cne
            $appBaseFiles[$relative].sha256) {
        throw "B161 app-base changed a forbidden B160 file: $relative"
    }
}
if ($productFiles[$engineRelative].sha256 -cne
        $expectedProductBaseEngineSha256 -or
        $appBaseFiles[$engineRelative].sha256 -cne
            $expectedProductBaseEngineSha256) {
    throw 'B161 current-app base must retain the exact B160 E3 engine'
}
if ($productFiles[$settingsRelative].sha256 -cne
        $expectedProductBaseSettingsSha256 -or
        $appBaseFiles[$settingsRelative].sha256 -cne
            $ExpectedSettingsSha256 -or
        ($ExpectedBuildId -lt 163 -and $ExpectedSettingsSha256 -cne
            $expectedProductBaseSettingsSha256)) {
    throw 'B161-B162 settings must match the product baseline; B163 must match its audited app-only settings'
}
if ($appBaseFiles[$entryRelative].sha256 -cne
        $ExpectedEntrySha256) {
    throw 'B161 current-app base does not contain the pinned rebuilt entry'
}
if ($productFiles[$entryRelative].sha256 -ceq
        $ExpectedEntrySha256) {
    throw 'B161 current-app entry unexpectedly reused the B160 executable'
}

# Current-app E3 -> E5 is a narrow engine/evidence overlay.
$mutableAppBaseFiles = @(
    $engineRelative,
    $packageInputsRelative,
    $runtimeManifestRelative
)
$allowedEvidence = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($evidenceName in $evidenceNames) {
    [void]$allowedEvidence.Add("$evidenceRelativeRoot/$evidenceName")
}
foreach ($relative in $appBaseFiles.Keys) {
    if (-not $candidateFiles.ContainsKey($relative)) {
        throw "B161 E5 staging dropped an app-base file: $relative"
    }
    if ($relative -in $mutableAppBaseFiles) { continue }
    if ($candidateFiles[$relative].sha256 -cne
            $appBaseFiles[$relative].sha256) {
        throw "B161 E5 changed a forbidden app-base file: $relative"
    }
}
foreach ($relative in $candidateFiles.Keys) {
    if ($appBaseFiles.ContainsKey($relative)) { continue }
    if (-not $allowedEvidence.Contains($relative)) {
        throw "B161 E5 staging added an unapproved file: $relative"
    }
}
if ($candidateFiles.Count -ne
        $appBaseFiles.Count + $allowedEvidence.Count) {
    throw 'B161 E5 staging file-count delta is not exact'
}
if ($candidateFiles[$engineRelative].sha256 -cne
        $expectedE5StagedEngineSha256) {
    throw 'B161 E5 staging does not contain the pinned stripped engine'
}
if ($candidateFiles[$entryRelative].sha256 -cne
        $ExpectedEntrySha256 -or
        $candidateFiles[$settingsRelative].sha256 -cne
            $ExpectedSettingsSha256) {
    throw 'B161 E5 changed the audited current-app entry or settings'
}
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $candidateFiles[$entryRelative].path `
    -Patterns $requiredAppMarkers

$enginePath = $candidateFiles[$engineRelative].path
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $enginePath -Patterns $requiredEngineMarkers
Assert-FileContainsAsciiPatternsLowMemory `
    -Path $enginePath -MustBeAbsent -Patterns @(
    '__llvm_prf_data',
    '__llvm_prf_cnts',
    '__llvm_prf_names',
    'BB10_WPE_MIMALLOC_COLLECT',
    'BB10_WPE_IMAGE_DECODER_PRIORITY_BOOST'
)

$settingsText = [IO.File]::ReadAllText(
    $candidateFiles[$settingsRelative].path)
$requiredCommonSettings = @(
    'app-diagnostics=off',
    'diagnostic-trace=off',
    'interaction-metrics=off',
    'keyboard-metrics=off',
    'keyboard-priority=off',
    'image-decoder-priority-boost=off',
    'large-image-async-visible=off',
    'loading-style-frame-coalesce=off',
    'jsc-gc-telemetry=off',
    'webcore-phase-telemetry=off',
    'jsc-jit=baseline',
    'jsc-concurrent-jit=off',
    'jsc-regexp-jit=off',
    'jsc-baseline-threshold=1000',
    'jsc-ram=768',
    'worker-microtask-budget=0',
    'keep-awake=on'
)
foreach ($requiredSetting in $requiredCommonSettings) {
    $pattern =
        "(?m)^$([regex]::Escape($requiredSetting))\r?$"
    if ([regex]::Matches($settingsText, $pattern).Count -ne 1) {
        throw "B161 E5 settings contract is missing: $requiredSetting"
    }
}
if ([regex]::Matches(
        $settingsText,
        '(?m)^fcp-image-admission=').Count -ne 0) {
    throw (
        'B161 packaged settings must leave FCP image admission absent so ' +
        'the compiled default remains off'
    )
}

$evidenceRoot = Join-Path $staging `
    $evidenceRelativeRoot.Replace('/', '\')
foreach ($evidenceName in $evidenceNames) {
    $evidencePath = Join-Path $evidenceRoot $evidenceName
    if (-not (Test-Path -LiteralPath $evidencePath -PathType Leaf) -or
            (Get-Item -LiteralPath $evidencePath).Length -le 0) {
        throw "B161 E5 evidence is missing or empty: $evidenceName"
    }
}
$buildManifest = Join-Path $evidenceRoot `
    'E5_CONSOLIDATED_BUILD_MANIFEST.txt'
$artifactGate = Join-Path $evidenceRoot `
    'E5_CONSOLIDATED_ARTIFACT_GATE.txt'
$buildText = [IO.File]::ReadAllText($buildManifest)
$gateText = [IO.File]::ReadAllText($artifactGate)
Assert-ManifestRows -Text $buildText `
    -Rows $requiredBuildManifestRows -Context 'E5 build manifest'
Assert-ManifestRows -Text $gateText `
    -Rows $requiredArtifactGateRows -Context 'E5 artifact gate'

$buildManifestSha256 = Get-LowerSha256 -Path $buildManifest
$artifactGateSha256 = Get-LowerSha256 -Path $artifactGate
$packageInputsText = [IO.File]::ReadAllText(
    $candidateFiles[$packageInputsRelative].path)
$descriptorName = Split-Path $descriptor -Leaf
$descriptorEntry = "native/$descriptorName"
Assert-ManifestRows -Text $packageInputsText `
    -Context 'B161 E5 PACKAGE_INPUTS' -Rows @(
        "app_commit=$ExpectedAppCommit",
        "build_id_override=$ExpectedBuildId",
        "build_flavor=$ExpectedFlavor",
        "package_profile=$candidatePackageProfile",
        "package_descriptor_name=$descriptorName",
        "package_descriptor_entry=$descriptorEntry",
        "product_base_bar_sha256=$ExpectedProductBaseBarSha256",
        "product_base_app_commit=$expectedProductBaseAppCommit",
        "product_base_engine_sha256=$expectedProductBaseEngineSha256",
        "app_base_bar_sha256=$ExpectedAppBaseBarSha256",
        "app_base_entry_sha256=$ExpectedEntrySha256",
        "app_base_settings_sha256=$ExpectedSettingsSha256",
        "app_base_artifact_volume=$expectedE3ArtifactVolume",
        "app_base_deps_volume=$expectedE3DepsVolume",
        'e5_consolidated_overlay=on',
        'e5_consolidated_default=off',
        'fcp_image_admission_default=off',
        'worker_microtask_budget_v2_default=0',
        'keyboard_native_metrics_default=off',
        "e5_profile=$expectedE5Profile",
        "e5_artifact_volume=$expectedE5ArtifactVolume",
        "e5_source_engine_sha256=$expectedE5SourceEngineSha256",
        "e5_staged_engine_sha256=$expectedE5StagedEngineSha256",
        "e5_build_manifest_sha256=$buildManifestSha256",
        "e5_artifact_gate_sha256=$artifactGateSha256"
    )

$runtimeRows = @(
    Get-Content -LiteralPath `
        $candidateFiles[$runtimeManifestRelative].path |
        Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
)
$runtimeMap = [Collections.Generic.Dictionary[string, string]]::new(
    [StringComparer]::Ordinal)
foreach ($runtimeRow in $runtimeRows) {
    if ($runtimeRow -cnotmatch '^([0-9a-f]{64})  (.+)$') {
        throw "Malformed B161 E5 runtime hash row: $runtimeRow"
    }
    if ($runtimeMap.ContainsKey($Matches[2])) {
        throw "Duplicate B161 E5 runtime hash path: $($Matches[2])"
    }
    $runtimeMap.Add($Matches[2], $Matches[1])
}
if ($runtimeMap.Count -ne $candidateFiles.Count - 1) {
    throw 'B161 E5 runtime hash manifest has an unexpected row count'
}
foreach ($relative in $candidateFiles.Keys) {
    if ($relative -ceq $runtimeManifestRelative) { continue }
    if (-not $runtimeMap.ContainsKey($relative) -or
            $runtimeMap[$relative] -cne
                $candidateFiles[$relative].sha256) {
        throw "B161 E5 runtime hash mismatch: $relative"
    }
}

. C:\bb10dev\_scripts\bb10-env.ps1
$manifest = & blackberry-nativepackager -listManifest $bar
if ($LASTEXITCODE -ne 0) {
    throw 'B161 E5 BAR manifest audit command failed'
}
$manifestText = $manifest -join "`n"
$manifestUnfolded = $manifestText -replace "`r?`n[ `t]+", ''
if ($manifestUnfolded -match 'LLVM_PROFILE_FILE') {
    throw 'B161 E5 BAR must not contain LLVM_PROFILE_FILE'
}
if ($manifestText -notmatch
        '(?m)^Application-Development-Mode:\s*false\s*$' -or
        $manifestText -notmatch '(?m)^Package-Id:\s*testRel_' -or
        $manifestText -notmatch
            "(?m)^(?:Application|Package)-Version:\s*\d+\.\d+\.\d+\.$ExpectedBuildId\s*$") {
    throw 'B161 E5 BAR identity/build manifest contract failed'
}
$expectedApplicationName = if ($ExpectedFlavor -eq 'Debug') {
    'BB10Browser44 Debug'
} else {
    'BB10Browser44'
}
if ($manifestText -notmatch
        "(?m)^Application-Name:\s*$([regex]::Escape($expectedApplicationName))\s*$") {
    throw 'B161 E5 BAR flavor identity mismatch'
}

$actualAssets = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($match in [regex]::Matches(
        $manifestUnfolded,
        '(?m)^Archive-Asset-Name:\s+(\S+)\r?$')) {
    if (-not $actualAssets.Add($match.Groups[1].Value)) {
        throw "Duplicate B161 E5 BAR asset: $($match.Groups[1].Value)"
    }
}
$expectedAssets = [Collections.Generic.HashSet[string]]::new(
    [StringComparer]::Ordinal)
foreach ($relative in $candidateFiles.Keys) {
    [void]$expectedAssets.Add("native/$relative")
}
[void]$expectedAssets.Add($descriptorEntry)
if (-not $actualAssets.SetEquals($expectedAssets)) {
    throw 'B161 E5 BAR exact asset set differs from staging'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$archive = [IO.Compression.ZipFile]::OpenRead($bar)
try {
    foreach ($relative in $candidateFiles.Keys) {
        $entryName = "native/$relative"
        $entries = @($archive.Entries | Where-Object {
                $_.FullName -ceq $entryName
            })
        if ($entries.Count -ne 1 -or
                [long]$entries[0].Length -ne
                    $candidateFiles[$relative].bytes) {
            throw "B161 E5 BAR entry identity/length mismatch: $entryName"
        }
        $entryStream = $entries[0].Open()
        $algorithm = [Security.Cryptography.SHA256]::Create()
        try {
            $archiveHashText = [BitConverter]::ToString(
                $algorithm.ComputeHash($entryStream))
            $archiveHash =
                $archiveHashText.Replace('-', '').ToLowerInvariant()
        }
        finally {
            $algorithm.Dispose()
            $entryStream.Dispose()
        }
        if ($archiveHash -cne $candidateFiles[$relative].sha256) {
            throw "B161 E5 BAR entry hash mismatch: $entryName"
        }
    }
    $descriptorEntries = @($archive.Entries | Where-Object {
            $_.FullName -ceq $descriptorEntry
        })
    if ($descriptorEntries.Count -ne 1 -or
            [long]$descriptorEntries[0].Length -ne
                (Get-Item -LiteralPath $descriptor).Length) {
        throw 'B161 E5 BAR descriptor entry identity/length mismatch'
    }
    $descriptorStream = $descriptorEntries[0].Open()
    $descriptorAlgorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $archiveDescriptorHashText = [BitConverter]::ToString(
            $descriptorAlgorithm.ComputeHash($descriptorStream))
        $archiveDescriptorHash =
            $archiveDescriptorHashText.Replace('-', '').ToLowerInvariant()
    }
    finally {
        $descriptorAlgorithm.Dispose()
        $descriptorStream.Dispose()
    }
    if ($archiveDescriptorHash -cne (Get-LowerSha256 -Path $descriptor)) {
        throw 'B161 E5 BAR descriptor entry hash mismatch'
    }
}
finally {
    $archive.Dispose()
}

$barSha256 = Get-LowerSha256 -Path $bar
Write-Output (
    'E5_CONSOLIDATED_BAR_AUDIT_OK ' +
    "flavor=$ExpectedFlavor build_id=$ExpectedBuildId " +
    "files=$($candidateFiles.Count) bar_sha256=$barSha256 " +
    "entry_sha256=$ExpectedEntrySha256 " +
    "engine_sha256=$expectedE5StagedEngineSha256"
)
