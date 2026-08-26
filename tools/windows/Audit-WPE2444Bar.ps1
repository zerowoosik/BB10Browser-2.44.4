param(
    [string]$BarRel = 'BB10Browser44-WPE2444-Rooted.bar',
    [string]$StagingDir = '',
    [string]$AppRoot = '',
    [ValidateRange(-1, 65535)]
    [int]$ExpectedBuildId = -1,
    [ValidateSet('', 'Debug', 'Release')]
    [string]$ExpectedFlavor = '',
    [switch]$RequireScrollPriorityV12,
    [switch]$RequireQnxInteractiveQoSV13,
    [switch]$RequireKineticRecoveryV14,
    [switch]$RequireIdleCompositorV15,
    [switch]$RequireKineticProgressV16,
    [switch]$RequireInputPriorityV17,
    [switch]$RequireMotionIsolationV18,
    [switch]$RequireScrollQueueV19,
    [switch]$RequireInputGateV20,
    [switch]$RequireWorkerMicrotaskFairnessV1,
    [switch]$RequireQnxMessagePortDispatchV1,
    [switch]$RequireQnxShortDigestV1,
    [switch]$RequireQnxFlatShmCacheV1,
    [switch]$RequireJscO3V1,
    [switch]$RequireQnxArmJitGateV1,
    [switch]$RequireQnxLaunchFailureV1,
    [switch]$RequireQnxSoftfpJitAbiV1,
    [switch]$RequireE1Integrated,
    [switch]$RequireE1AppOnlyHotBaseline,
    [switch]$RequireE2PgoGenerate,
    [switch]$RequireE3PgoUse,
    [string]$PgoSession = '',
    [ValidateSet('shared', 'shmem')]
    [string]$PgoOutputStorage = 'shared',
    [string]$ExpectedHotBaselineSettingsSha256Override = '',
    [long]$ExpectedHotBaselineSettingsBytesOverride = 0,
    [switch]$IntermediateE3AppBase
)

$ErrorActionPreference = 'Stop'
$expectedE2RepairManifestSha256 =
    'a9597b85fa5679e4361868a437559a12bbbf9712689ae4c419172cb401d61503'
$expectedE2RepairArtifactGateSha256 =
    'ff5e3c33873bd2637137a03b7aad513105255454c06acc44696de6da8a2586c6'
$expectedE2RepairCompleteSha256 =
    '6cbfd889b86fa8dcb79750a1cf84c9b0bd24a44f68a4147730c251b01cbb534d'
$expectedE2RepairEngineSha256 =
    '2210d5fd14d480c78f28c48a2b0ce4a8bf0b206a8c7ae97bcbd122f2a65ed161'
$expectedE2RepairStagedEngineSha256 =
    '4d55fa5fd57a1d59ad7d0f3c39682e21d988b7c3ebea34920d4be99927c6e6d9'
$expectedE2RepairWebProcessSha256 =
    '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
$expectedE2RepairNetworkProcessSha256 =
    'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
$expectedE2RepairInjectedBundleSha256 =
    '9a431330597fbbdc58f08e59b91a2fbdb01bccac2fe790fea7a97f48a701bfb3'
$expectedE2RepairSourceTreeSha256 =
    '6c178407d476b0ca307832ff0b09c1fbf6c5a4921069a6c93ff1ddf38a523dcb'
$expectedE2RepairBuildCheckpointSha256 =
    'd82fc9e558f771033feb2811da846fe97731e26fa7c095cefd55cc326ae1e36e'
$expectedE2RepairInstallHashManifestSha256 =
    'd3daadadf301382edcfbfb41a18ad020207111a66ddd5a85a87dee9831feeb1e'
$expectedE2RepairHashesSha256 =
    'acb88a12c285cc10663c3c4100d42b8926491e2f1365f35198213744be0c58bf'
$expectedE2RepairSourceDeltaSha256 =
    'd9cdceb3fde65241889d58bad0f5bc566c88edd3f04fe294875b807a6c6200d4'
$expectedE2RepairRebuiltOutputsSha256 =
    '925b80cdc8120ad5ab27b3b9b87b613c30bf27bbd44991467c218ae1207f1ac1'
$expectedE2RepairAbiGateSha256 =
    '1450df97acb8b6dd9792e8fefeb837546a06424935be05d6cd62775d183a70f1'
$expectedE2RepairParentR3EvidenceSha256 =
    '36b02f0a300bde8f7a727e275b963eb6728db665749b8dfdda35d8b001544c0f'
$expectedE2RepairParentR3ArchiveEntryCount = '211'
$expectedE2RepairParentR3ArchiveTreeSha256 =
    '32bd183d2e4e249be042084e94bca27f5b3fe2f7d1b3ed5c9cd471d8c9b90dff'
$expectedE2RepairVolumeOwner = 'aae9b61aa0c64afb8d1958c620dd3a66'
$expectedE2RepairToolGitHead =
    '2853111089fcd564e82d80f493f89f62212fc5f1'
$expectedE2RepairToolTree =
    'bdbf58d39a3dc910411944d72d4225bfa70c7889'
$expectedE2RepairToolBundleSha256 =
    'd99ad45886a88a45fc119bf08dd86d382d390ee98163dfe561cff34376c9eeb7'
$expectedE2RepairToolArchiveSha256 =
    'f4a4a778f5a0512f9f548c523e3b1a33962171f88ada994fcb1d943b83156e10'
$expectedE2RepairShellSha256 =
    '2e53095ad511c78959bbea6c5ea865b8ce608966c96c7970aa384959dd74cf94'
$expectedE1AppOnlyArtifactVolume =
    'bb10browser-2444-artifacts-e1-integrated-r3'
$expectedE1AppOnlyDepsVolume =
    'bb10browser-2444-deps-e1-integrated-r3'
$expectedE1KeyboardManifestSha256 =
    '42f16526fc2077bae4a9faaa53f7dbd5001ff5b98aac03c0413dc4e44bfa7c62'
$expectedE2ArtifactVolume =
    'bb10browser-2444-artifacts-e2-pgo-generate-r4'
$expectedE2DepsVolume =
    'bb10browser-2444-deps-e1-integrated-r3'
$expectedE3ArtifactVolume =
    'bb10browser-2444-artifacts-e3-pgo-use-r4'
$expectedE3DepsVolume =
    'bb10browser-2444-deps-e1-integrated-r3'
$expectedE3JitPolicy =
    'hot-baseline-threshold-1000-concurrent-off-v1'
$expectedHotBaselineSettingsSha256 = if ($ExpectedBuildId -ge 270) {
    'c5a4ba730f7db71184eb5a072555153139fa1ffe56982d6ecf5b3584cd086886'
} elseif ($ExpectedBuildId -ge 260) {
    'e57144c470b8e6b134b826bc9842dc120ee5290a903a2d67cef8c367b54e0c95'
} elseif ($ExpectedBuildId -ge 242) {
    '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c'
} elseif ($ExpectedBuildId -ge 240) {
    '78a495ab44798b74bcec0c2d8967cbb2db726ab9ac2261f85aa03f5b9051f650'
} elseif ($ExpectedBuildId -ge 239) {
    '826d4dbc66797fc453c614e0b64605654d568c7bb3f911c5e2e2ead5e43c63b9'
} elseif ($ExpectedBuildId -ge 232) {
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
} elseif ($ExpectedBuildId -ge 231) {
    '4a1f8d8b85ea52a0e247debcb295c29b428da23e59bb2a18323a39f47b4a6304'
} elseif ($ExpectedBuildId -ge 230) {
    '1afdf98849bfddf954571d1cca5275ba183476f2571e19f44f2e874455f87827'
} elseif ($ExpectedBuildId -ge 229) {
    'faf77475f72ff9cc8ffe7974adda4725c03fceccbce8118afaaed2c1c5340ae1'
} elseif ($ExpectedBuildId -ge 228) {
    'f031fc6a5590ad98fa619152b6e91123c9d60cf0de100f6dd5f11efeadf66ea5'
} elseif ($ExpectedBuildId -ge 224) {
    '6b20928fb52c81002273b27a1c4af2aa08d84c53f18d897075c40a833d84c515'
} elseif ($ExpectedBuildId -ge 217) {
    'b3bb08b8f83a3a00227d4ccd4ebf9387f4dc2886434da9f1da8e35241bd6a78e'
} elseif ($ExpectedBuildId -ge 213) {
    '81cee01f71263ea4d639913a87b6ae465964ea5255f07533686386855e8e395c'
} elseif ($ExpectedBuildId -ge 211) {
    '57307cfe947cb02806d4d51efd9e2e3e1d95f89adddd52869175e147012f3b6f'
} elseif ($ExpectedBuildId -ge 207) {
    '2913034e1466f3359fb284277e7440df0b1583f07b49669f49ce99c87b26fa11'
} elseif ($ExpectedBuildId -ge 206) {
    'daf594ab1bb62405735893c20b88b49558106a5916e60bfaf77a94d3b06218ec'
} elseif ($ExpectedBuildId -ge 205) {
    '491eda8fea153fc81b67c1868caf912122625df9031686a9b7f40e90f4fbfe86'
} elseif ($ExpectedBuildId -ge 199) {
    'a6dff5df31a76889922c864c242b72cdebd95436581d80dda636d16e61dd3914'
} elseif ($ExpectedBuildId -ge 198) {
    '31557cb0d334a42ce8ed910bb95a3a663c6c7ffeb47bfd72166373bf17025cb6'
} elseif ($ExpectedBuildId -ge 197) {
    'a1fc933371d20c58b0f8153dcc42d65e45385796e8e4c6d7d2924fa64c37f832'
} elseif ($ExpectedBuildId -ge 193) {
    '056b09ee374a69eb707bc830a42c9f1918c05d1c614d7525f4f8c4f1fe46edbf'
} elseif ($ExpectedBuildId -ge 192) {
    '88a0b3e0e0aae1176991d4b26bbe15d69ff6ff2c3dc167b1a79fd2d1b38d79aa'
} elseif ($ExpectedBuildId -ge 180) {
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
} elseif ($ExpectedBuildId -ge 175) {
    '70141bfde095ae4429ad07a6c44ebf5f1240502d49bd52c778689e305bb22227'
} elseif ($ExpectedBuildId -ge 171) {
    '2ef3a37ab25cb15c301c8d0da46a9dca3ea35ebb4c65e90960df34449ab80cd7'
} elseif ($ExpectedBuildId -ge 170) {
    'eadcf7fe2443e2cc058747e5ff484f187341abbb0d741895507e7561413d450d'
} elseif ($ExpectedBuildId -ge 164) {
    'd86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f'
} elseif ($ExpectedBuildId -ge 163) {
    '05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585'
} else {
    '84d16f8e901edfd2b43253ca00010eaecaf4986286f205846f34f5ccb612db24'
}
$expectedHotBaselineSettingsBytes = if ($ExpectedBuildId -ge 270) {
    [long]4780
} elseif ($ExpectedBuildId -ge 260) {
    [long]4802
} elseif ($ExpectedBuildId -ge 242) {
    [long]4803
} elseif ($ExpectedBuildId -ge 240) {
    [long]4801
} elseif ($ExpectedBuildId -ge 239) {
    [long]4785
} elseif ($ExpectedBuildId -ge 232) {
    [long]4767
} elseif ($ExpectedBuildId -ge 231) {
    [long]4768
} elseif ($ExpectedBuildId -ge 230) {
    [long]4765
} elseif ($ExpectedBuildId -ge 229) {
    [long]4644
} elseif ($ExpectedBuildId -ge 228) {
    [long]4607
} elseif ($ExpectedBuildId -ge 224) {
    [long]4543
} elseif ($ExpectedBuildId -ge 217) {
    [long]4543
} elseif ($ExpectedBuildId -ge 213) {
    [long]4508
} elseif ($ExpectedBuildId -ge 211) {
    [long]4490
} elseif ($ExpectedBuildId -ge 207) {
    [long]4489
} elseif ($ExpectedBuildId -ge 206) {
    [long]4402
} elseif ($ExpectedBuildId -ge 205) {
    [long]4374
} elseif ($ExpectedBuildId -ge 199) {
    [long]4349
} elseif ($ExpectedBuildId -ge 198) {
    [long]4295
} elseif ($ExpectedBuildId -ge 197) {
    [long]4269
} elseif ($ExpectedBuildId -ge 193) {
    [long]4269
} elseif ($ExpectedBuildId -ge 192) {
    [long]4243
} elseif ($ExpectedBuildId -ge 180) {
    [long]4098
} elseif ($ExpectedBuildId -ge 175) {
    [long]4243
} elseif ($ExpectedBuildId -ge 170) {
    [long]4214
} elseif ($ExpectedBuildId -ge 164) {
    [long]4215
} else {
    [long]4214
}
if (-not [string]::IsNullOrWhiteSpace(
        $ExpectedHotBaselineSettingsSha256Override)) {
    if ($ExpectedHotBaselineSettingsSha256Override -cnotmatch
            '^[0-9a-f]{64}$' -or
            $ExpectedHotBaselineSettingsBytesOverride -le 0) {
        throw 'Hot-baseline settings override requires a lowercase SHA256 and positive byte count'
    }
    $expectedHotBaselineSettingsSha256 =
        $ExpectedHotBaselineSettingsSha256Override
    $expectedHotBaselineSettingsBytes =
        $ExpectedHotBaselineSettingsBytesOverride
}
elseif ($ExpectedHotBaselineSettingsBytesOverride -ne 0) {
    throw 'Hot-baseline settings byte override requires its SHA256 override'
}
$expectedE3UnattendedContracts = [ordered]@{
    'collection_mode' = 'unattended-load-only'
    'collection_policy' = 'general-web-unattended-load-only-v1'
    'promotion_scope' = 'candidate-unattended-only'
    'canonical_promotion_allowed' = 'false'
    'release_candidate_merge_eligible' = 'true'
    'debug_candidate_merge_eligible' = 'false'
    'explicit_unattended_promotion_authorized' = 'true'
    'promotion_authorization' = 'explicit-cli-switch'
    'interaction_scope' = 'load-residency-only'
    'operator_interaction_requested' = 'false'
    'manual_attestation_required' = 'false'
    'collector_input_injected' = 'false'
    'physical_user_interaction_observed' = 'not-monitored'
    'navigation_completion_verified' = 'false'
    'local_fixture_in_page_synthetic_events' = 'true'
}
$expectedE3UnattendedRows = @(
    $expectedE3UnattendedContracts.GetEnumerator() | ForEach-Object {
        "$($_.Key)=$($_.Value)"
    }
)
$expectedParentR3Owner = '1f04df5fc4cf49b8bc1746c790a722bc'
$expectedParentR3BuildManifestSha256 =
    'bdb25011c393a673b310abca27d96ba54512e4560acca168299e4bd501364479'
$expectedParentR3ArtifactGateSha256 =
    '04578e06f860f7613806d1b15872a61fc5218d90d1d76cbdf40172f4e71cf543'
$expectedParentR3CompleteSha256 =
    '921874505d0ed8fed391c8292336a18e386c9765a77c737dafa0c19c6a7966cf'
$expectedParentR3PostbuildSha256 =
    'ab911d3c0cfa63c8fae7e3657ef86a20e984743d2d884fe1e62eda0e9017c045'
$expectedParentR3LibraryHashSha256 =
    '81829991b3969c84a21f9a68b120e84f2c835939ff61fb55e60372a64463413b'
$expectedParentR3ToolsHashSha256 =
    'd5f1f66aaba2e75af78cde8e0bde9c9cc79fa8ea6048b11884c1dec1198cd1a0'
$expectedParentR3AllocatorSha256 =
    'ecba68f6c800fd3e9c7297d31edc200aba82678a9cab85e6dc0e4b3d9f1cca4c'
$expectedParentR3EngineSha256 =
    'e5bac98a243e7caa27baeda094b8a4091801677a6b74a61b8824c5d413b89d30'
$expectedParentR3WebProcessSha256 =
    '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
$expectedParentR3NetworkProcessSha256 =
    'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
$integratedStageCount = 0
foreach ($integratedStageSwitch in @(
    [bool]$RequireE1Integrated,
    [bool]$RequireE2PgoGenerate,
    [bool]$RequireE3PgoUse
)) {
    if ($integratedStageSwitch) { $integratedStageCount++ }
}
if ($integratedStageCount -gt 1) {
    throw 'RequireE1Integrated, RequireE2PgoGenerate, and RequireE3PgoUse are mutually exclusive.'
}
$requireIntegratedFamily = $integratedStageCount -eq 1
$pgoStage = if ($RequireE1Integrated) {
    'e1-off'
} elseif ($RequireE2PgoGenerate) {
    'e2-generate'
} elseif ($RequireE3PgoUse) {
    'e3-use'
} else {
    'legacy'
}
$pgoMode = if ($RequireE2PgoGenerate) {
    'generate'
} elseif ($RequireE3PgoUse) {
    'use'
} else {
    'off'
}
$pgoProfilePattern = if ($RequireE2PgoGenerate) {
    '%p-%m.profraw'
} else {
    'none'
}
if ($RequireE2PgoGenerate) {
    if ($PgoSession -notmatch
            '^[A-Za-z0-9](?:[A-Za-z0-9_.-]{0,62}[A-Za-z0-9])?$') {
        throw 'E2 PgoSession is required and must be a 1..64 character safe slug.'
    }
    if ([string]::IsNullOrWhiteSpace($ExpectedFlavor)) {
        throw 'E2 BAR audit requires -ExpectedFlavor.'
    }
} elseif (-not [string]::IsNullOrWhiteSpace($PgoSession)) {
    throw 'PgoSession is valid only with -RequireE2PgoGenerate.'
}
if (-not $RequireE2PgoGenerate -and
        $PgoOutputStorage -cne 'shared') {
    throw 'PgoOutputStorage is valid only with -RequireE2PgoGenerate.'
}
$pgoSessionValue = if ($RequireE2PgoGenerate) { $PgoSession } else { 'none' }
$pgoProfileFile = if ($RequireE2PgoGenerate) {
    $pgoFlavor = $ExpectedFlavor.ToLowerInvariant()
    if ($PgoOutputStorage -ceq 'shmem') {
        "/dev/shmem/bb10browser44-pgo-$PgoSession-$pgoFlavor-$pgoProfilePattern"
    }
    else {
        "/accounts/1000/shared/misc/BB10Browser44/pgo/$PgoSession/$pgoFlavor/$pgoProfilePattern"
    }
} else {
    'none'
}
if (($RequireE2PgoGenerate -or $RequireE3PgoUse) -and
        $ExpectedBuildId -le 0) {
    throw 'E2/E3 BAR audit requires a non-zero -ExpectedBuildId for stage provenance.'
}
if (-not $requireIntegratedFamily -and
        $ExpectedBuildId -lt 0) {
    throw 'Legacy BAR audit requires an explicit non-negative -ExpectedBuildId.'
}
if ($RequireE1AppOnlyHotBaseline -and -not $RequireE1Integrated) {
    throw '-RequireE1AppOnlyHotBaseline requires -RequireE1Integrated.'
}
if ($RequireE1Integrated) {
    if ($RequireE1AppOnlyHotBaseline) {
        if ($ExpectedBuildId -lt 147) {
            throw 'E1 app-only hot-baseline BARs require ExpectedBuildId=147 or newer.'
        }
    }
    elseif ($ExpectedBuildId -ne 141) {
        throw 'Historical E1 requires ExpectedBuildId=141; ExpectedBuildId 147 or newer additionally requires -RequireE1AppOnlyHotBaseline.'
    }
}
if ($RequireE2PgoGenerate -and $ExpectedBuildId -ne 142) {
    throw 'The recovered E2 training BAR requires ExpectedBuildId=142.'
}
if ($RequireE3PgoUse -and $ExpectedBuildId -lt 143) {
    throw 'The E3 base BAR starts at ExpectedBuildId=143; app-only revisions must use 143 or newer with the pinned E3 engine.'
}
if ($IntermediateE3AppBase -and
        (-not $RequireE3PgoUse -or $ExpectedBuildId -lt 228 -or
        [string]::IsNullOrWhiteSpace(
            $ExpectedHotBaselineSettingsSha256Override) -or
        $ExpectedHotBaselineSettingsBytesOverride -le 0)) {
    throw 'IntermediateE3AppBase requires E3, build 228 or newer, and an exact settings override.'
}
$expectedAppVersion = if ($RequireE2PgoGenerate) {
    "b$ExpectedBuildId-e2-pgo-generate-r4"
} elseif ($RequireE3PgoUse) {
    if ($IntermediateE3AppBase) {
        "b$ExpectedBuildId-e3-pgo-use-r4"
    } elseif ($ExpectedBuildId -ge 244) {
        "b$ExpectedBuildId-e3-pgo-use-e30-qnx-media-renderer-recreate-r1"
    } elseif ($ExpectedBuildId -ge 243) {
        "b$ExpectedBuildId-e3-pgo-use-e29-qnx-media-eos-lifecycle-r1"
    } elseif ($ExpectedBuildId -ge 231) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-compositor-priority-r8"
    } elseif ($ExpectedBuildId -ge 230) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-pts-clock-r7"
    } elseif ($ExpectedBuildId -ge 229) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-compositor-pump-r6"
    } elseif ($ExpectedBuildId -ge 228) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-frame-sync-r5"
    } elseif ($ExpectedBuildId -ge 227) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-untyped-r4"
    } elseif ($ExpectedBuildId -ge 226) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-ready-r3"
    } elseif ($ExpectedBuildId -ge 225) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-routing-r2"
    } elseif ($ExpectedBuildId -ge 224) {
        "b$ExpectedBuildId-e3-pgo-use-openmax-r1"
    } else {
        "b$ExpectedBuildId-e3-pgo-use-r4"
    }
} elseif ($RequireE1Integrated) {
    if ($RequireE1AppOnlyHotBaseline) {
        "b$ExpectedBuildId-e1-app-only-hot-baseline-r1"
    }
    else {
        'b141-e1-runtime-r1'
    }
} else {
    "b$ExpectedBuildId-legacy-r1"
}
$expectedRuntimeAppVersion = 'b141-e1-runtime-r1'
$expectedForegroundWakeProfile = if ($ExpectedBuildId -ge 195) {
    'lifecycle-staged-coalesced-media-quiesce-r6'
} else {
    'lifecycle-four-pass-idle-activity-only-r5'
}
$expectedSignalShutdownProfile = if ($ExpectedBuildId -ge 196) {
    'sender-evidence+interruptible-memory+signal-fast-quiesce-r1'
} else {
    'legacy-bounded-quiesce-r0'
}
$expectedParentE1ArtifactVolume = $expectedE1AppOnlyArtifactVolume
$expectedParentE1GitHead =
    'e1496090f830ced6f7e86426ffeec6737eac3ba8'
$expectedParentE1WebKitSha256 =
    'db58cc7765160e5c68a8c70eafb024f0a478887aeef9186e9cefd3138d401846'
$expectedParentE1BuildManifestSha256 =
    '995c61903d6ff4bf09ea2548dd6f3f9a580c6ecdb274f4225cc467f939294e06'
$expectedParentE1ArtifactGateSha256 =
    '95865035e010fe3c925130985d1f8ade87fa96dfcb40581f7068762d91a1e83b'
$expectedPgoHistoricalV11EngineSha256 =
    'cb791bfc3551f38a3388dc4798b646d82b81d727d65b6ac7b4d19315ba350572'
$expectedPgoHistoricalV12V20EngineSha256 =
    '61a59e6cdd8bcf9278af648c5ee52126b2cbf83adb06815c00a8a117468dd81e'
$expectedPgoHistoricalWorkerEngineSha256 =
    '465fdde69ae4357ecfd8e61f2ea18787a883fad915428dd4836acde667d16347'
$expectedPgoHistoricalMessagePortEngineSha256 =
    '7da7ba9fb56979c76b6b315b66199ededab3be54df06b0f36d86a1c8da61c592'
$expectedPgoHistoricalShortDigestEngineSha256 =
    '7fc7e055c6bce619f04ea2bd12b1df8134f8c9452a1dd560577589cb3e7e614c'
$expectedPgoHistoricalFlatShmEngineSha256 =
    '47604158ccb717f9d497e349347d9c75a32c8f7c820ded9732979c344442185c'
$pgoParentE1LineageOverlayEvidenceName =
    'PGO_PARENT_E1_LINEAGE_OVERLAY.txt'
if ($RequireQnxInteractiveQoSV13 -and -not $RequireScrollPriorityV12) {
    throw 'QNX interactive QoS V13 requires -RequireScrollPriorityV12.'
}
if ($RequireKineticRecoveryV14 -and -not $RequireQnxInteractiveQoSV13) {
    throw 'Kinetic recovery V14 requires -RequireQnxInteractiveQoSV13.'
}
if ($RequireIdleCompositorV15 -and -not $RequireKineticRecoveryV14) {
    throw 'Idle compositor V15 requires -RequireKineticRecoveryV14.'
}
if ($RequireKineticProgressV16 -and -not $RequireIdleCompositorV15) {
    throw 'Kinetic progress V16 requires -RequireIdleCompositorV15.'
}
if ($RequireInputPriorityV17 -and -not $RequireKineticProgressV16) {
    throw 'Input priority V17 requires -RequireKineticProgressV16.'
}
if ($RequireMotionIsolationV18 -and -not $RequireInputPriorityV17) {
    throw 'Motion isolation V18 requires -RequireInputPriorityV17.'
}
if ($RequireScrollQueueV19 -and -not $RequireMotionIsolationV18) {
    throw 'Scroll queue V19 requires -RequireMotionIsolationV18.'
}
if ($RequireInputGateV20 -and -not $RequireScrollQueueV19) {
    throw 'Input gate V20 requires -RequireScrollQueueV19.'
}
if ($RequireWorkerMicrotaskFairnessV1 -and -not $RequireInputGateV20) {
    throw 'Worker microtask fairness V1 requires -RequireInputGateV20.'
}
if ($RequireQnxMessagePortDispatchV1 -and -not $RequireWorkerMicrotaskFairnessV1) {
    throw 'QNX MessagePort dispatch V1 requires -RequireWorkerMicrotaskFairnessV1.'
}
if ($RequireQnxShortDigestV1 -and -not $RequireQnxMessagePortDispatchV1) {
    throw 'QNX short-digest V1 requires -RequireQnxMessagePortDispatchV1.'
}
if ($RequireQnxFlatShmCacheV1 -and -not $RequireQnxShortDigestV1) {
    throw 'QNX flat-shm cache V1 requires -RequireQnxShortDigestV1.'
}
if ($RequireJscO3V1 -and -not $RequireQnxFlatShmCacheV1) {
    throw 'JSC O3 V1 requires -RequireQnxFlatShmCacheV1.'
}
if ($RequireQnxArmJitGateV1 -and -not $RequireQnxFlatShmCacheV1) {
    throw 'QNX ARM JIT gate V1 requires -RequireQnxFlatShmCacheV1.'
}
if ($RequireQnxSoftfpJitAbiV1 -and -not $RequireQnxArmJitGateV1) {
    throw 'QNX softfp JIT ABI V1 requires -RequireQnxArmJitGateV1.'
}
if ($RequireQnxLaunchFailureV1 -and -not $RequireQnxFlatShmCacheV1) {
    throw 'QNX launch-failure V1 requires -RequireQnxFlatShmCacheV1.'
}
if ($requireIntegratedFamily -and -not $RequireQnxSoftfpJitAbiV1) {
    throw 'The integrated E1/E2/E3 family requires -RequireQnxSoftfpJitAbiV1.'
}
if ($requireIntegratedFamily -and -not $RequireQnxLaunchFailureV1) {
    throw 'The integrated E1/E2/E3 family requires -RequireQnxLaunchFailureV1.'
}

# libWPEWebKit is hundreds of megabytes. Reading it with ReadAllBytes or a
# line-oriented cmdlet can transiently allocate a similarly large string.
# Search all required ASCII gates in one bounded streaming pass instead.
function Assert-FileContainsAsciiPatternsLowMemory {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string[]]$Patterns,
        [switch]$MustBeAbsent
    )

    $pending = New-Object 'System.Collections.Generic.HashSet[string]' `
        ([System.StringComparer]::Ordinal)
    $maxPatternLength = 0
    foreach ($pattern in $Patterns) {
        if ([string]::IsNullOrEmpty($pattern)) {
            throw 'Binary audit pattern must not be empty'
        }
        [void]$pending.Add($pattern)
        if ($pattern.Length -gt $maxPatternLength) {
            $maxPatternLength = $pattern.Length
        }
    }

    $stream = [IO.File]::OpenRead($Path)
    try {
        $buffer = New-Object byte[] (1024 * 1024)
        $carry = ''
        while ($MustBeAbsent -or $pending.Count -gt 0) {
            $count = $stream.Read($buffer, 0, $buffer.Length)
            if ($count -le 0) { break }
            $chunk = $carry + [Text.Encoding]::ASCII.GetString($buffer, 0, $count)
            foreach ($pattern in @($pending)) {
                if ($chunk.IndexOf($pattern,
                        [StringComparison]::Ordinal) -ge 0) {
                    if ($MustBeAbsent) {
                        throw "Forbidden binary gate found in $Path`: $pattern"
                    }
                    else {
                        [void]$pending.Remove($pattern)
                    }
                }
            }
            $carryLength = [Math]::Min($maxPatternLength - 1, $chunk.Length)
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
        throw "Binary gate missing from $Path`: $(@($pending) -join ', ')"
    }
}

$root = if ([string]::IsNullOrWhiteSpace($AppRoot)) {
    Resolve-Path (Join-Path $PSScriptRoot '..\..')
} else {
    Resolve-Path -LiteralPath $AppRoot
}
$staging = if ([string]::IsNullOrWhiteSpace($StagingDir)) {
    Join-Path $root 'staging'
} elseif ([IO.Path]::IsPathRooted($StagingDir)) {
    $StagingDir
} else {
    Join-Path $root $StagingDir
}
$bar = Join-Path $root $BarRel
$readelf = (Get-Command ntoarmv7-readelf.exe).Source

foreach ($required in @($staging, $bar, (Join-Path $staging 'BB10Browser44'))) {
    if (-not (Test-Path $required)) { throw "Audit input missing: $required" }
}

$provided = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
Get-ChildItem (Join-Path $staging 'lib') -Recurse -File | ForEach-Object {
    [void]$provided.Add($_.Name)
}

$systemRoots = @(
    'C:\bbndk_api\target_10_3_1_995\qnx6\armle-v7\lib',
    'C:\bbndk_api\target_10_3_1_995\qnx6\armle-v7\usr\lib',
    'C:\bbndk_api\target_10_3_1_995\target-override\armle-v7\lib',
    'C:\bbndk_api\target_10_3_1_995\target-override\armle-v7\usr\lib'
)

$elfFiles = @(
    (Get-Item (Join-Path $staging 'BB10Browser44'))
) + @(
    Get-ChildItem (Join-Path $staging 'lib') -Recurse -File
) + @(
    Get-ChildItem (Join-Path $staging 'libexec') -Recurse -File
)

$missing = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
$neededCount = 0
$elfCount = 0
foreach ($file in $elfFiles) {
    $oldPreference = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $header = & $readelf -h $file.FullName 2>$null
    $headerExit = $LASTEXITCODE
    $ErrorActionPreference = $oldPreference
    if ($headerExit -ne 0) { continue }

    $elfCount++
    $dynamic = & $readelf -d $file.FullName
    if ($LASTEXITCODE -ne 0) { throw "readelf dynamic audit failed: $($file.FullName)" }
    foreach ($line in $dynamic) {
        if ($line -notmatch 'Shared library: \[([^\]]+)\]') { continue }
        $needed = $Matches[1]
        $neededCount++
        if ($provided.Contains($needed)) { continue }

        $resolvedBySystem = $false
        foreach ($systemRoot in $systemRoots) {
            if (Test-Path (Join-Path $systemRoot $needed)) {
                $resolvedBySystem = $true
                break
            }
        }
        if (-not $resolvedBySystem) { [void]$missing.Add($needed) }
    }
}

if ($missing.Count) {
    $missing | Sort-Object | ForEach-Object { Write-Host "MISSING_NEEDED=$_" }
    throw "Runtime dependency closure failed with $($missing.Count) missing libraries"
}

. C:\bb10dev\_scripts\bb10-env.ps1
$manifest = & blackberry-nativepackager -listManifest $bar
if ($LASTEXITCODE -ne 0) { throw 'BAR manifest audit command failed' }
$manifestText = $manifest -join "`n"
$manifestUnfoldedText = $manifestText -replace "`r?`n[ `t]+", ''
$barArchiveAssets =
    New-Object 'System.Collections.Generic.HashSet[string]' `
        ([StringComparer]::Ordinal)
$archiveAssetMatches = [regex]::Matches(
    $manifestUnfoldedText,
    '(?m)^Archive-Asset-Name:\s+(\S+)\r?$')
if ($archiveAssetMatches.Count -eq 0) {
    throw 'BAR manifest contains no Archive-Asset-Name entries'
}
foreach ($archiveAssetMatch in $archiveAssetMatches) {
    $archiveAssetName = $archiveAssetMatch.Groups[1].Value
    if (-not $barArchiveAssets.Add($archiveAssetName)) {
        throw "BAR manifest contains a duplicate exact archive asset: $archiveAssetName"
    }
}
function Test-BarArchiveAssetExact {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Asset
    )
    return $barArchiveAssets.Contains($Asset)
}
function Assert-BarArchiveAssetExact {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Asset,
        [Parameter(Mandatory = $true)]
        [string]$Label
    )
    if (-not (Test-BarArchiveAssetExact -Asset $Asset)) {
        throw "$Label is absent from the exact BAR asset set: $Asset"
    }
}
function Get-BarArchiveAssetEvidence {
    param(
        [Parameter(Mandatory = $true)]
        [string]$BarPath,
        [Parameter(Mandatory = $true)]
        [string]$ExpectedEntryPath,
        [Parameter(Mandatory = $true)]
        [long]$ExpectedByteLength
    )

    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $archive = [IO.Compression.ZipFile]::OpenRead($BarPath)
    try {
        $entries = @($archive.Entries | Where-Object {
                $_.FullName.Equals(
                    $ExpectedEntryPath,
                    [StringComparison]::OrdinalIgnoreCase)
            })
        if ($entries.Count -ne 1 -or
                $entries[0].FullName -cne $ExpectedEntryPath) {
            $actualEntries = @($entries | ForEach-Object {
                    $_.FullName
                }) -join ','
            throw "BAR archive asset identity mismatch expected=$ExpectedEntryPath found=$($entries.Count) actual=$actualEntries"
        }
        if ([long]$entries[0].Length -ne $ExpectedByteLength) {
            throw "BAR archive asset length mismatch path=$ExpectedEntryPath archive=$($entries[0].Length) staging=$ExpectedByteLength"
        }

        $entryStream = $entries[0].Open()
        $memoryStream = [IO.MemoryStream]::new()
        try {
            $entryStream.CopyTo($memoryStream)
            $entryBytes = $memoryStream.ToArray()
        }
        finally {
            $memoryStream.Dispose()
            $entryStream.Dispose()
        }
        if ([long]$entryBytes.LongLength -ne
                [long]$entries[0].Length) {
            throw "BAR archive asset decompressed length mismatch path=$ExpectedEntryPath read=$($entryBytes.LongLength) metadata=$($entries[0].Length)"
        }

        $algorithm = [Security.Cryptography.SHA256]::Create()
        try {
            $entrySha256 = ([BitConverter]::ToString(
                    $algorithm.ComputeHash($entryBytes))).Replace(
                '-',
                '').ToLowerInvariant()
        }
        finally {
            $algorithm.Dispose()
        }
        return [pscustomobject][ordered]@{
            path = $ExpectedEntryPath
            bytes = [long]$entryBytes.LongLength
            sha256 = $entrySha256
        }
    }
    finally {
        $archive.Dispose()
    }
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

    $fieldPattern = [regex]::Escape($Field)
    $fieldMatches = [regex]::Matches(
        $Text,
        "(?m)^$fieldPattern=([^\r\n]*)\r?$")
    if ($fieldMatches.Count -ne 1) {
        throw "$Context field is missing or duplicated: $Field"
    }
    return $fieldMatches[0].Groups[1].Value
}
function Assert-ExactManifestContracts {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Text,
        [Parameter(Mandatory = $true)]
        [string[]]$Contracts,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )

    foreach ($contract in $Contracts) {
        $parts = $contract.Split('=', 2)
        if ($parts.Count -ne 2 -or
                [string]::IsNullOrEmpty($parts[0])) {
            throw "$Context contains an invalid expected contract: $contract"
        }
        $actual = Get-ExactManifestValue `
            -Text $Text `
            -Field $parts[0] `
            -Context $Context
        if ($actual -cne $parts[1]) {
            throw "$Context contract mismatch: $($parts[0])"
        }
    }
}
$pgoEnvironmentMatches = [regex]::Matches(
    $manifestUnfoldedText,
    'LLVM_PROFILE_FILE')
$entryPointMatches = [regex]::Matches(
    $manifestUnfoldedText,
    '(?m)^Entry-Point:\s+([^\r\n]+)\r?$')
if ($entryPointMatches.Count -ne 1) {
    throw 'BAR manifest must contain exactly one unfolded Entry-Point'
}
$pgoEnvironmentAssignmentMatches = [regex]::Matches(
    $entryPointMatches[0].Groups[1].Value,
    "(?:^|\s)LLVM_PROFILE_FILE=$([regex]::Escape($pgoProfileFile))(?=\s|$)")
if ($RequireE2PgoGenerate) {
    if ($pgoEnvironmentMatches.Count -ne 1 -or
            $pgoEnvironmentAssignmentMatches.Count -ne 1) {
        throw "E2 BAR manifest must contain exactly one launch-time LLVM_PROFILE_FILE=$pgoProfileFile"
    }
    if ($manifestUnfoldedText -notmatch '\baccess_shared\b') {
        throw 'E2 BAR must retain access_shared for the PGO output directory'
    }
} elseif ($pgoEnvironmentMatches.Count -ne 0) {
    throw 'LLVM_PROFILE_FILE must be absent from E1/E3 BAR manifests'
}
if ($manifestUnfoldedText -match
        '(?i)native/[^\s]*(?:\.profraw|\.profdata|clang_rt|profile[^/]*\.(?:a|so))') {
    throw 'BAR must not embed raw/merged profiles or a dynamic profile runtime'
}
foreach ($requiredArchiveAsset in @(
    'native/BB10Browser44',
    'native/assets/browser-integration.js',
    'native/assets/input-bridge.js',
    'native/assets/chrome-view.html',
    'native/assets/pgo-general-core.html',
    'native/lib/build-provenance/ACTIVE_SCROLL_PRIORITY_PROFILE.txt'
)) {
    Assert-BarArchiveAssetExact -Asset $requiredArchiveAsset `
        -Label 'Required BAR asset'
}
if ($ExpectedBuildId -ge 262) {
    foreach ($splitArchiveAsset in @(
        'native/assets/browser-common.js',
        'native/assets/browser-site-compat.js'
    )) {
        Assert-BarArchiveAssetExact -Asset $splitArchiveAsset `
            -Label 'B262 split document-start asset'
    }
}
if ($ExpectedBuildId -ge 193) {
    Assert-BarArchiveAssetExact `
        -Asset 'native/assets/naver-telemetry-blocker.json' `
        -Label 'B193 Naver telemetry filter asset'
}
if ($manifestText -notmatch 'Application-Development-Mode:\s*false') {
    throw 'BAR must be packaged with development mode disabled'
}
if ($manifestText -notmatch 'Package-Id:\s*testRel_') {
    throw 'BAR must use a release package id, not a devmode package id'
}
if ($ExpectedBuildId -ge 0) {
    $escapedBuildId = [regex]::Escape("$ExpectedBuildId")
    if ($manifestText -notmatch "(?m)^(?:Application|Package)-Version:\s*\d+\.\d+\.\d+\.$escapedBuildId\s*$") {
        throw "BAR manifest build id mismatch: expected=$ExpectedBuildId"
    }
}
if (-not [string]::IsNullOrWhiteSpace($ExpectedFlavor)) {
    $expectedApplicationName = if ($ExpectedFlavor -eq 'Debug') {
        'BB10Browser44 Debug'
    } else {
        'BB10Browser44'
    }
    if ($manifestText -notmatch "(?m)^Application-Name:\s*$([regex]::Escape($expectedApplicationName))\s*$") {
        throw "BAR manifest flavor mismatch: expected=$ExpectedFlavor application=$expectedApplicationName"
    }
}
foreach ($forbidden in @('native/launcher', 'native/berrybrowser-wpe')) {
    if ($manifestText -match [regex]::Escape($forbidden)) {
        throw "Forbidden Berry shell entry remains in BAR: $forbidden"
    }
}
if ($manifestText -match 'native/lib/libmimalloc\.so' -or
        (Test-Path (Join-Path $staging 'lib\libmimalloc.so'))) {
    throw 'Unvalidated global mimalloc runtime must not be packaged'
}

$hash = (Get-FileHash -Algorithm SHA256 $bar).Hash
$engineHash = (Get-FileHash -Algorithm SHA256 (Join-Path $staging 'lib\libWPEWebKit-2.0.so.1')).Hash
$settingsHash = (Get-FileHash -Algorithm SHA256 (Join-Path $staging 'data\settings.conf')).Hash
$entryHash = (Get-FileHash -Algorithm SHA256 (Join-Path $staging 'BB10Browser44')).Hash
$packageInputs = Join-Path $staging 'lib\build-provenance\PACKAGE_INPUTS.txt'
if (-not (Test-Path $packageInputs)) {
    throw 'Packaged runtime must include PACKAGE_INPUTS provenance'
}
Assert-BarArchiveAssetExact `
    -Asset 'native/lib/build-provenance/PACKAGE_INPUTS.txt' `
    -Label 'PACKAGE_INPUTS provenance'
if ($ExpectedBuildId -ge 0 -and
        -not (Select-String -Path $packageInputs -SimpleMatch `
            "build_id_override=$ExpectedBuildId" -Quiet)) {
    throw "Packaged provenance build id mismatch: expected=$ExpectedBuildId"
}
if (-not [string]::IsNullOrWhiteSpace($ExpectedFlavor)) {
    $expectedDiagnosticProfile = if ($ExpectedFlavor -eq 'Debug') {
        'debug-opt-in'
    } else {
        'release-off'
    }
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            "build_flavor=$ExpectedFlavor" -Quiet) -or
            -not (Select-String -Path $packageInputs -SimpleMatch `
                "diagnostic_profile=$expectedDiagnosticProfile" -Quiet)) {
        throw "Packaged provenance flavor mismatch: expected=$ExpectedFlavor profile=$expectedDiagnosticProfile"
    }
    if ($ExpectedFlavor -eq 'Release') {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @('build-release-quiet')
    }
    $forbiddenDiagnosticBinaryGates = if ($ExpectedFlavor -eq 'Debug') {
        @('build-release-quiet', 'build-debug-diagnostics')
    } else {
        @('build-debug-diagnostics')
    }
    foreach ($forbiddenDiagnosticBinaryGate in $forbiddenDiagnosticBinaryGates) {
        $entryContainsForbiddenGate = $true
        try {
            Assert-FileContainsAsciiPatternsLowMemory `
                -Path (Join-Path $staging 'BB10Browser44') `
                -Patterns @($forbiddenDiagnosticBinaryGate)
        }
        catch {
            $entryContainsForbiddenGate = $false
        }
        if ($entryContainsForbiddenGate) {
            throw "App binary contains a forbidden diagnostic compile gate: $forbiddenDiagnosticBinaryGate"
        }
    }
}
Assert-FileContainsAsciiPatternsLowMemory `
    -Path (Join-Path $staging 'BB10Browser44') `
    -Patterns @(
        'b141-e1-runtime-r1',
        'app/native/data/settings.conf',
        'GATE5_TEST_AUTOSTART action=load url=%s',
        'GATE9_SCROLL_STATE_PUBLICATION version=v10 mode=fixed-slot bytes=%d',
        'GATE9_AXIS_TIMESTAMP_CLAMP requested=%u effective=%u policy=strict-monotonic-r1',
        'GATE9_TRACKPAD_CATCHUP dropped_ms=%lld steps=%d remaining_ms=%lld horizon_ms=%d',
        'GATE18_TRACKPAD_SCROLL_END idle_ms=%lld handoff_velocity=%.3f residual_y=%.3f residual_delta=%d sample_age_ms=%lld catchup_steps=%d resampler=group96-capture160-nearest-residual-r7',
        'GATE18_PAGE_ANIMATION idle_ms=%ld loading_ms=%ld interaction_ms=%ld settling_ms=%ld input_compositor_ms=16 sources=%s,%s,%s,%s',
        'GATE19_FOREGROUND_INPUT_WAKE reason=%s lifecycle=%d idle_ms=%lld activity=0x%x restore_delay_ms=%d restore_passes=%d',
        'GATE20_RAM_HTTP_CACHE enabled=1 path=%s prefix=%s initial_bytes=%llu limit_mb=%d model=%d/%s data_directory=default-persistent engine=qnx-flat-shm-v1 sources=%s,%s,%s',
        'GATE20_RAM_HTTP_CACHE_ATTACHED requested=%p actual=%p match=%d path=%s',
        'GATE20_RAM_HTTP_CACHE_RESET persist=0 initial_bytes=%llu cleared=%d remaining_bytes=%llu source=fixed-session-scope scope=http+dom-cache scanner=qnx-reopen-per-mutation durable_data=cookies+localStorage+IndexedDB-preserved',
        'GATE5_TELEGRAM_STALL_RECOVERY action=recover reason=%s generation=%u samples=%u fault_checks=%u stall_checks=%u worker_stall_checks=%u',
        'GATE5_TELEGRAM_CACHE_CLEAR action=begin type=0x%x generation=%u timeout_ms=%d scope=ram-http+dom-cache durable_data=cookies+localStorage+IndexedDB-preserved',
        'GATE18_STANDARD_FDS repaired_mask=0x%x stdin=%d stdout=%d stderr=%d',
        'GATE9_MAIN_LOOP_GLIB_BUDGET normal_ms=%d interaction_ms=2 source=%s',
        'GATE9_WEBAPP_LAYOUT_POLICY overlay_chrome=%d scope=telegram,app-slack source=%s',
        'GATE9_WEBAPP_SCROLLBAR_RESET ok=%d reason=%s publication=%u host_policy=internal-scroll',
        'GATE5_CUSTOM_SCHEME_BLOCKED scheme=slack source=%s',
        'GATE9_INPUT_FOCUS_BRIDGE registered=%d connected=%d signal_id=%lu transport=script-message value_api=direct-jsc payload=int',
        'GATE9_INPUT_FOCUS active=%d rich=%d native_ime=%d transport=script-message',
        'GATE5_LOAD_FINISHED title_length=%zu url=%s',
        'GATE9_FILE_CHOOSER_CLOSE reason=%s type=%s selected=%d data_length=%zu',
        'GATE5_SLACK_CDN_WATCHDOG blocked=1 policy=after-load-finished',
        'log_mode=%s max_samples=%d privacy=no-token-no-body-no-email',
        'log_mode=a reason=input-rearm previous_samples=%u',
        'size_preserved=%d size_repaired=%d force=%d reason=%s',
        'GATE9_FORCE_COMPOSITOR_WAKE reason=%s activity=0x%x size=%dx%d flush_rc=%d',
        'GATE21_E1_RUNTIME allocator=%s mimalloc_collect=%d worker_budget=%ld',
        'GATE21_E1_KEYBOARD_STATE_INIT_FAIL expected_bytes=%d actual_bytes=%ld errno=%d %s',
        'GATE21_E1_KEYBOARD_STATE_WRITE_FAIL offset=%d expected_bytes=%d actual_bytes=%ld errno=%d %s policy_cached=1 state_channel=disabled restart_required=1',
        'K1 %u %u %lld %lld %lld %u %d %u',
        'BB10_WPE_WEBPROCESS_ALLOCATOR',
        'BB10_WPE_KEYBOARD_STATE_FILE',
        'BB10_WPE_WEBCORE_PHASE_TELEMETRY')
if ($ExpectedBuildId -ge 195) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_BROWSER_FOREGROUND_STABILITY_R6|restore=visible-after-96ms-single-pass|coalesce=paired-navigator-events|media=stop-background-and-webprocess-death|critical=termination-lifecycle-v1',
            'GATE9_NAVIGATOR_RESTORE pass=%d activity=0x%x size=%dx%d policy=staged-single-pass-r6',
            'APP CRITICAL ')
}
if ($ExpectedBuildId -ge 196) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_BROWSER_SIGNAL_SHUTDOWN_R1|term=sender-evidence|main-loop=multi-check|memory-guard=interruptible|quiesce=signal-fast',
            'APP TERMINATION_SIGNAL signal=',
            ' sender_pid=0x',
            'GATE9_EXIT_QUIESCE done mode=signal-fast signal=%d drain_ms=0',
            'main-loop-before-memory')
}
if ($ExpectedBuildId -ge 198) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_WPE_GPU_DIRECT_SCROLL_FENCE',
            'GATE9_GPU_FENCE interval=%d direct_scroll_interval=%d sources=%s,%s'
        )
}
if ($ExpectedBuildId -ge 199) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_NATIVE_UI_GPU_BATCH_V1',
            'GATE9_NATIVE_UI_GPU command_batch=%d present_fence=%d sources=%s,%s marker=BB10_NATIVE_UI_GPU_BATCH_V1',
            'GATE9_NATIVE_UI_GPU batch_fences=%llu present_fences=%llu marker=BB10_NATIVE_UI_GPU_BATCH_V1'
        )
}
if ($ExpectedBuildId -ge 200) {
    $expectedNativeMediaWindowRegister = if ($ExpectedBuildId -ge 264) {
        'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=%d duplicate=0 visibility_gate=none policy=b264'
    } elseif ($ExpectedBuildId -ge 263) {
        'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=0 fail_closed=b263'
    } else {
        'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d selected=%d'
    }
    $expectedNativeMediaHostContract = if ($ExpectedBuildId -ge 235) {
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_E26_R1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|composition=below-rgba-source-over|mse=webkit-setting-disabled|youtube-hidden-geometry-fallback=off|initial-square=defer-1s|javascript-playback-bridge=off'
    } elseif (
            $ExpectedBuildId -ge 203 -or
            $BarRel -match 'B202-.*R5-') {
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_V3|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|composition=above-rgbx-native-plane|youtube-hidden-geometry-fallback=off|initial-square=defer-1s|javascript-playback-bridge=off'
    } elseif ($BarRel -match 'B202-.*R4-') {
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_V2|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|composition=below-rgba-holepunch|youtube-hidden-geometry-fallback=off|initial-square=defer-1s|javascript-playback-bridge=off'
    } elseif (
            $BarRel -match 'B202-.*R3-') {
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_V1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|youtube-hidden-geometry-fallback=app-slot|youtube-chrome-sync=on|javascript-playback-bridge=off'
    } elseif ($BarRel -match 'B202-.*R2-') {
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_V1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|youtube-hidden-geometry-fallback=app-slot|javascript-playback-bridge=off'
    } else {
        'BB10_WEBCORE_NATIVE_MEDIA_HOST_V1|playback=webcore-mmrenderer|geometry=texturemapper-shmem|geometry-record=140-v1|javascript-playback-bridge=off'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            $expectedNativeMediaHostContract,
            'GATE10_WEBCORE_MEDIA_GEOMETRY ready=%d path=%s bytes=%u contract=%s',
            $expectedNativeMediaWindowRegister,
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off formats=h264-aac-mp4-hls'
        )
    if ($BarRel -match 'B202-.*R[23]-') {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'GATE10_YOUTUBE_GEOMETRY_FALLBACK id=%s slot=%d,%d/%dx%d reason=%s playback_owner=webcore',
                'webcore-youtube-hidden-fallback'
            )
    }
    if ($BarRel -match 'B202-.*R3-') {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'GATE10_YOUTUBE_GEOMETRY_SYNC slot=%d,%d/%dx%d reason=%s',
                'webcore-youtube-chrome-sync'
            )
    }
    if ($BarRel -match 'B202-.*R[45]-') {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                $(if ($BarRel -match 'B202-.*R5-') {
                    'composition=above-rgbx-native-plane'
                } else {
                    'composition=below-rgba-holepunch'
                }),
                'youtube-hidden-geometry-fallback=off',
                'GATE10_MEDIA_PLACEHOLDER_DEFER source=%dx%d probe=%u/10 reason=%s'
            )
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'GATE10_YOUTUBE_GEOMETRY_FALLBACK',
                'GATE10_YOUTUBE_GEOMETRY_SYNC'
            ) -MustBeAbsent
    }
}
if ($ExpectedBuildId -ge 236) {
    $expectedMediaScreenMetricsContract =
        if ($ExpectedBuildId -ge 264) {
            'BB10_QNX_MEDIA_SCREEN_METRICS_R1|source=SCREEN_PROPERTY_METRICS|post=SCREEN_WINDOW_METRIC_POST_COUNT|event-post=child-window-lifetime-first-post|decoded-frame=not-guaranteed|reset=on-read|debug-only=1'
        } else {
            'BB10_QNX_MEDIA_SCREEN_METRICS_R1|source=SCREEN_PROPERTY_METRICS|post=SCREEN_WINDOW_METRIC_POST_COUNT|event-post=child-first-frame-only|reset=on-read|debug-only=1'
        }
    $expectedMediaScreenFirstPostLog =
        if ($ExpectedBuildId -ge 264) {
            'GATE10_MEDIA_SCREEN_FIRST_POST window=%p semantics=child-window-lifetime-first-post decoded_frame=not-guaranteed fps_counter=0 contract=%s'
        } else {
            'GATE10_MEDIA_SCREEN_FIRST_POST window=%p semantics=child-first-frame-only fps_counter=0 contract=%s'
        }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'contract=actual-screen-post-e26-r1'
        ) -MustBeAbsent
    if ($ExpectedFlavor -ceq 'Debug') {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                $expectedMediaScreenMetricsContract,
                'GATE10_MEDIA_SCREEN_METRICS window=%p posts_delta=%lld posts_total=%llu interval_ms=%lld fps_milli=%llu updates_delta=%lld updates_total=%llu visible_ms=%lld visible_total_ms=%llu fully_visible_ms=%lld fully_visible_total_ms=%llu reason=%s contract=%s',
                $expectedMediaScreenFirstPostLog
            )
    } elseif ($ExpectedFlavor -ceq 'Release') {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'BB10_QNX_MEDIA_SCREEN_METRICS_R1',
                'GATE10_MEDIA_SCREEN_METRICS window=',
                'GATE10_MEDIA_SCREEN_FIRST_POST window='
            ) -MustBeAbsent
    }
}
if ($ExpectedBuildId -ge 239) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'webkit_settings_set_media_playback_requires_user_gesture',
            'GATE10_MEDIA_AUTOPLAY enabled=%d requires_user_gesture=%d available=%d source=%s contract=webkit-policy-no-js-bridge-r1'
        )
    if (-not $IntermediateE3AppBase) {
        $qnxAudioPlugin = Join-Path $staging (
            'lib\gstreamer-1.0\libgstqnxaudio.so')
        if (-not (Test-Path -LiteralPath $qnxAudioPlugin -PathType Leaf)) {
            throw 'Packaged B239 QNX audio plugin is missing'
        }
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path $qnxAudioPlugin `
            -Patterns @('BB10_QNX_AUDIO_PCM_SERIALIZATION_R2')
        $qnxAudioPluginHash = (
            Get-FileHash -Algorithm SHA256 -LiteralPath $qnxAudioPlugin
        ).Hash.ToLowerInvariant()
        if ($qnxAudioPluginHash -cne
                'bad4c5871d10e879fb76a154f88776c6ef4e248a9e4c29aea37488f6d2ba1a97') {
            throw 'Packaged B239 QNX audio plugin fingerprint mismatch'
        }
    }
}
if ($ExpectedBuildId -ge 240) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns $(if ($ExpectedBuildId -ge 242) {
            @(
                'BB10_WPE_MEDIA_CODEC_POLICY',
                'GATE10_MEDIA_SOURCE_SETTINGS enabled=%d backend_default=%d source=%s backend=%s contract=youtube-progressive-h264-auto-r1'
            )
        } else {
            @(
                'GATE10_MEDIA_SOURCE_SETTINGS enabled=%d backend_default=%d source=%s backend=%s contract=webkit-mse-hybrid-config-r1'
            )
        })
}
if ($ExpectedBuildId -ge 203) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_GSTREAMER_DOM_MEDIA_APP_V1|playback=html-media-element|video=webkitvideosink-cpu-texturemapper|audio=qnxaudiosink-qsa|overlay=off|javascript-playback-bridge=off',
            'GATE10_GSTREAMER_DOM_DOCUMENT_START installed=%d frames=top media_owner=webcore site_controls=unchanged',
            'GATE10_GSTREAMER_DOM_INTEGRATION legacy_media_removed=%u remaining_bytes=%u page_media=unchanged',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-gstreamer-dom geometry=webkitvideosink-texturemapper javascript_playback_bridge=off formats=h264-aac-mp4-webm-mse',
            'GATE6_FAST_PAGE_POLICY applied reason=%s font=MalgunGothic motion=site-default webfont_preload=remove media=gstreamer-dom-site-owned ads=network-filter single_tab=1'
        )
}
if ($ExpectedBuildId -ge 217) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_GSTREAMER_CODEC_POLICY_APP_V1|default=h264-only|disabled=avdec-vp8,avdec-vp9,avdec-av1|fallback=auto-configurable|playback=html-media-element',
            'GATE10_MEDIA_CODEC_POLICY policy=%s source=%s contract=%s',
            'GATE10_GSTREAMER_DOM enabled=1 plugins=%s scanner=%s registry=%s registry_fork=0 codec_policy=%s feature_rank=%s contract=%s',
            'avdec_vp8:NONE,avdec_vp9:NONE,avdec_av1:NONE',
            'data/media-video-codec-policy.txt'
        )
}
if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'bb10-e2-pgo-dump-ui-profile',
            'GATE22_PGO_UI_PROFILE_DUMP signal=%u rc=%d ok=%d context=%p'
        )
}
$wpeProcessWrapper = Join-Path $staging `
    'libexec\wpe-webkit-2.0\WPEWebProcess'
Assert-FileContainsAsciiPatternsLowMemory -Path $wpeProcessWrapper `
    -Patterns @(
        'BB10_WPE_WEBPROCESS_ALLOCATOR',
        'BB10_WPE_WEBPROCESS_MIMALLOC_COLLECT',
        'BB10_WPE_PROCESS_ALLOCATOR',
        'BB10_WPE_MIMALLOC_COLLECT',
        'LD_PRELOAD',
        'BB10_WPE_WEBCORE_PHASE_TELEMETRY',
        '/dev/shmem',
        '%s/%s.stderr.log')
if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
    Assert-FileContainsAsciiPatternsLowMemory -Path $wpeProcessWrapper `
        -Patterns @(
            'BB10_WPE_PGO_ALLOCATOR_CLEAR_ONLY_V1',
            'allocator=system-clear-only-v1'
        )
    Assert-FileContainsAsciiPatternsLowMemory -Path $wpeProcessWrapper `
        -Patterns @(
            'allocator=%s mimalloc_collect=%s',
            'mimalloc'
        ) -MustBeAbsent
}
else {
    Assert-FileContainsAsciiPatternsLowMemory -Path $wpeProcessWrapper `
        -Patterns @('allocator=%s mimalloc_collect=%s')
    Assert-FileContainsAsciiPatternsLowMemory -Path $wpeProcessWrapper `
        -Patterns @('BB10_WPE_PGO_ALLOCATOR_CLEAR_ONLY_V1') `
        -MustBeAbsent
}
$settingsText = [IO.File]::ReadAllText((Join-Path $staging 'data\settings.conf'))
$localFixturePath =
    Join-Path $staging 'assets\pgo-general-core.html'
if (-not (Test-Path -LiteralPath $localFixturePath -PathType Leaf)) {
    throw 'General-web PGO fixture is missing from BAR staging'
}
$localFixtureBytes = [IO.File]::ReadAllBytes($localFixturePath)
if ($localFixtureBytes.Length -lt 4096 -or
        $localFixtureBytes.Length -gt 262144) {
    throw "General-web PGO fixture size is outside policy bounds bytes=$($localFixtureBytes.Length)"
}
$localFixtureArchiveEvidence = Get-BarArchiveAssetEvidence `
    -BarPath $bar `
    -ExpectedEntryPath 'native/assets/pgo-general-core.html' `
    -ExpectedByteLength ([long]$localFixtureBytes.LongLength)
$localFixtureStagingAlgorithm =
    [Security.Cryptography.SHA256]::Create()
try {
    $localFixtureStagingSha256 = ([BitConverter]::ToString(
            $localFixtureStagingAlgorithm.ComputeHash(
                $localFixtureBytes))).Replace(
        '-',
        '').ToLowerInvariant()
}
finally {
    $localFixtureStagingAlgorithm.Dispose()
}
if ([long]$localFixtureArchiveEvidence.bytes -ne
        [long]$localFixtureBytes.LongLength -or
        "$($localFixtureArchiveEvidence.sha256)" -cne
            $localFixtureStagingSha256) {
    throw "General-web PGO fixture BAR/staging mismatch archive_bytes=$($localFixtureArchiveEvidence.bytes) staging_bytes=$($localFixtureBytes.LongLength) archive_sha256=$($localFixtureArchiveEvidence.sha256) staging_sha256=$localFixtureStagingSha256"
}
if ($localFixtureBytes.Length -ge 3 -and
        $localFixtureBytes[0] -eq 0xef -and
        $localFixtureBytes[1] -eq 0xbb -and
        $localFixtureBytes[2] -eq 0xbf) {
    throw 'General-web PGO fixture must be UTF-8 without BOM'
}
$strictUtf8 = [Text.UTF8Encoding]::new($false, $true)
try {
    $localFixtureText =
        $strictUtf8.GetString($localFixtureBytes)
}
catch {
    throw "General-web PGO fixture is not strict UTF-8: $($_.Exception.Message)"
}
foreach ($uniqueFixtureToken in @(
    'content="general-web-v1"',
    "WORKLOAD_MARKER = 'WPE2444_PGO_GENERAL_CORE_V1';",
    'id="pgo-general-complete"',
    'WPE2444_PGO_GENERAL_CORE_COMPLETE elapsed_ms='
)) {
    $fixtureTokenCount = [regex]::Matches(
        $localFixtureText,
        [regex]::Escape($uniqueFixtureToken)).Count
    if ($fixtureTokenCount -ne 1) {
        throw "General-web PGO fixture token must occur exactly once token=$uniqueFixtureToken count=$fixtureTokenCount"
    }
}
foreach ($requiredFixtureToken in @(
    'new MutationObserver',
    'document.createDocumentFragment',
    'document.createElement',
    'querySelectorAll',
    'getBoundingClientRect',
    'getComputedStyle',
    'contenteditable="true"',
    "addEventListener('input'",
    "addEventListener('keydown'",
    'Promise.resolve',
    'new MessageChannel',
    'requestAnimationFrame',
    'new Worker',
    'new Blob',
    'worker.terminate()',
    '.scrollTop',
    '<canvas',
    "getContext('2d')",
    'var AUTO_DEADLINE_MS = 12000;',
    'var RAF_FRAME_LIMIT = 180;',
    'window.setTimeout(finish, AUTO_DEADLINE_MS);'
)) {
    if ($localFixtureText.IndexOf(
            $requiredFixtureToken,
            [StringComparison]::Ordinal) -lt 0) {
        throw "General-web PGO fixture is missing required bounded coverage token: $requiredFixtureToken"
    }
}
if ($localFixtureText -match
        '(?i)\b(?:https?|wss?|ftp):(?://|\\/\\/)' -or
        $localFixtureText -match
        '(?i)\b(?:fetch|sendBeacon|importScripts)\s*\(' -or
        $localFixtureText -match
        '(?i)\b(?:XMLHttpRequest|WebSocket|EventSource)\b' -or
        $localFixtureText -match
        '(?is)<(?:script|img|iframe|link|audio|video|source)\b[^>]*(?:src|href)\s*=') {
    throw 'General-web PGO fixture must remain deterministic and network-free'
}
if ($localFixtureText -match '(?i)\bsetInterval\s*\(' -or
        $localFixtureText -match '(?i)\beval\s*\(' -or
        $localFixtureText -match '(?i)\bnew\s+Function\s*\(') {
    throw 'General-web PGO fixture contains an unbounded or dynamic-code construct'
}
$backendText = [Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes(
    (Join-Path $staging 'lib\libWPEBackend-bb10.so')))
if (-not $backendText.Contains('GATE6_WEBVIEW_RESIZE_SKIP role=%s target=%p size=%ux%u reason=unchanged')) {
    throw 'BB10 backend must skip unchanged Screen resize transactions'
}
if ($BarRel -match 'B202-.*R4-' -and
        -not $backendText.Contains('BB10_WPE_HOLEPUNCH_SITE_ALPHA_V1')) {
    throw 'B202 R4 backend is missing the RGBA hole-punch composition contract'
}
if ($BarRel -match 'B202-.*R5-') {
    if (-not $backendText.Contains('BB10_WPE_NATIVE_MEDIA_ABOVE_SITE_V1')) {
        throw 'B202 R5 backend is missing the native-plane composition contract'
    }
    if ($backendText.Contains('BB10_WPE_HOLEPUNCH_SITE_ALPHA_V1')) {
        throw 'B202 R5 backend still contains the failed RGBA hole-punch contract'
    }
}
$integrationPath = Join-Path $staging 'assets\browser-integration.js'
$integrationMaxBytes = 262144
$integrationBytes = [IO.File]::ReadAllBytes($integrationPath)
if ($integrationBytes.Length -ge $integrationMaxBytes) {
    throw "Packaged browser integration exceeds the native injection limit: bytes=$($integrationBytes.Length) limit=$integrationMaxBytes"
}
$integrationText = [Text.Encoding]::UTF8.GetString($integrationBytes)
if ($ExpectedBuildId -ge 261) {
    try {
        $integrationText = [Text.UTF8Encoding]::new(
            $false, $true).GetString($integrationBytes)
    } catch {
        throw 'B261 packaged browser integration must be valid UTF-8'
    }
    if ($integrationText.Length -gt 0 -and
            [int]$integrationText[0] -eq 0xfeff) {
        throw 'B261 packaged browser integration must not contain a UTF-8 BOM'
    }
    if ($integrationText.IndexOf(
            "`r", [StringComparison]::Ordinal) -ge 0) {
        throw 'B261 packaged browser integration must use LF-only line endings'
    }
}
$browserCommonText = ''
$browserCommonByteCount = [long]0
$browserSiteCompatText = ''
$browserSiteCompatByteCount = [long]0
if ($ExpectedBuildId -ge 262) {
    $b262DocumentStartAssets = @(
        [pscustomobject]@{
            Name = 'browser-common.js'
            Archive = 'native/assets/browser-common.js'
            MaxBytes = [long]8192
        },
        [pscustomobject]@{
            Name = 'browser-site-compat.js'
            Archive = 'native/assets/browser-site-compat.js'
            MaxBytes = [long]4096
        }
    )
    foreach ($b262DocumentStartAsset in $b262DocumentStartAssets) {
        $b262AssetPath = Join-Path $staging (
            'assets\' + $b262DocumentStartAsset.Name)
        if (-not (Test-Path -LiteralPath $b262AssetPath -PathType Leaf)) {
            throw (
                'B262 staging is missing a split document-start asset: ' +
                $b262DocumentStartAsset.Name
            )
        }
        $b262AssetBytes = [IO.File]::ReadAllBytes($b262AssetPath)
        if ($b262AssetBytes.LongLength -le 0 -or
                $b262AssetBytes.LongLength -gt
                    $b262DocumentStartAsset.MaxBytes) {
            throw (
                'B262 split document-start asset byte budget mismatch: ' +
                "asset=$($b262DocumentStartAsset.Name) " +
                "bytes=$($b262AssetBytes.LongLength) " +
                "max=$($b262DocumentStartAsset.MaxBytes)"
            )
        }
        try {
            $b262AssetText = [Text.UTF8Encoding]::new(
                $false, $true).GetString($b262AssetBytes)
        } catch {
            throw (
                'B262 split document-start asset must be valid UTF-8: ' +
                $b262DocumentStartAsset.Name
            )
        }
        if (($b262AssetText.Length -gt 0 -and
                    [int]$b262AssetText[0] -eq 0xfeff) -or
                $b262AssetText.IndexOf(
                    "`r", [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B262 split document-start asset must be BOM-free and ' +
                "LF-only: $($b262DocumentStartAsset.Name)"
            )
        }
        $b262ArchiveEvidence = Get-BarArchiveAssetEvidence `
            -BarPath $bar `
            -ExpectedEntryPath $b262DocumentStartAsset.Archive `
            -ExpectedByteLength $b262AssetBytes.LongLength
        $b262StagedSha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $b262AssetPath).Hash.ToLowerInvariant()
        if ($b262ArchiveEvidence.sha256 -cne $b262StagedSha256) {
            throw (
                'B262 BAR/staging split-asset identity mismatch: ' +
                $b262DocumentStartAsset.Name
            )
        }
        if ($b262DocumentStartAsset.Name -ceq 'browser-common.js') {
            $browserCommonText = $b262AssetText
            $browserCommonByteCount =
                [long]$b262AssetBytes.LongLength
        } else {
            $browserSiteCompatText = $b262AssetText
            $browserSiteCompatByteCount =
                [long]$b262AssetBytes.LongLength
        }
    }
}
$slackProbeStripBeginMarker =
    '    /* CAPTCHA instrumentation is observation-only.'
$slackProbeStripEndMarker = '    /* Q20 media integration.'
$slackProbeStripBeginMatches = [regex]::Matches(
    $integrationText,
    [regex]::Escape($slackProbeStripBeginMarker))
$slackProbeStripEndMatches = [regex]::Matches(
    $integrationText,
    [regex]::Escape($slackProbeStripEndMarker))
$slackProbeStripBeginIndex = $integrationText.IndexOf(
    $slackProbeStripBeginMarker,
    [StringComparison]::Ordinal)
$slackProbeStripEndIndex = if ($slackProbeStripBeginIndex -ge 0) {
    $integrationText.IndexOf(
        $slackProbeStripEndMarker,
        $slackProbeStripBeginIndex,
        [StringComparison]::Ordinal)
} else {
    -1
}
$slackProbeRemovedBytes = [long]0
if ($slackProbeStripBeginIndex -ge 0 -and
        $slackProbeStripEndIndex -gt $slackProbeStripBeginIndex) {
    $slackProbeRemovedText = $integrationText.Substring(
        $slackProbeStripBeginIndex,
        $slackProbeStripEndIndex - $slackProbeStripBeginIndex)
    $slackProbeRemovedBytes = [long][Text.Encoding]::UTF8.GetByteCount(
        $slackProbeRemovedText)
}
$legacyMediaStripBeginMarker =
    '        var originalCreateElement = documentRef.createElement;'
$legacyMediaStripEndMarker =
    '        /* BB10_BROWSER_INTEGRATION_LEGACY_BB10MEDIA_END_B261_R1 */'
$legacyMediaStripBeginMatches = [regex]::Matches(
    $integrationText,
    [regex]::Escape($legacyMediaStripBeginMarker))
$legacyMediaStripEndMatches = [regex]::Matches(
    $integrationText,
    [regex]::Escape($legacyMediaStripEndMarker))
$legacyMediaStripBeginIndex = $integrationText.IndexOf(
    $legacyMediaStripBeginMarker,
    [StringComparison]::Ordinal)
$legacyMediaStripEndIndex = if ($legacyMediaStripBeginIndex -ge 0) {
    $integrationText.IndexOf(
        $legacyMediaStripEndMarker,
        $legacyMediaStripBeginIndex,
        [StringComparison]::Ordinal)
} else {
    -1
}
$legacyMediaRemovedBytes = [long]0
if ($legacyMediaStripBeginIndex -ge 0 -and
        $legacyMediaStripEndIndex -gt $legacyMediaStripBeginIndex) {
    $legacyMediaRemovedText = $integrationText.Substring(
        $legacyMediaStripBeginIndex,
        $legacyMediaStripEndIndex - $legacyMediaStripBeginIndex)
    $legacyMediaRemovedBytes = [long][Text.Encoding]::UTF8.GetByteCount(
        $legacyMediaRemovedText)
}
if ($ExpectedBuildId -ge 224 -and $ExpectedBuildId -lt 235 -and
        -not $IntermediateE3AppBase) {
    foreach ($expectedE23YouTubePolicyToken in @(
        '__bb10E23YouTubeMediaPolicy',
        "mode: bypass ? 'mse-control' : 'progressive-h264-aac'",
        "htmlMediaElementMethods: 'unchanged'",
        "controls: 'site-owned'",
        "geometry: 'site-owned'",
        'BB10_E23_YOUTUBE_POLICY mode=',
        'bb10_e23_mse=1'
    )) {
        if ($integrationText.IndexOf(
                $expectedE23YouTubePolicyToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw "Packaged B224 integration is missing the E23 YouTube policy token: $expectedE23YouTubePolicyToken"
        }
    }
    foreach ($forbiddenE23YouTubeOverride in @(
        'HTMLMediaElement.prototype.play =',
        'HTMLVideoElement.prototype.requestFullscreen =',
        '__bb10E23VideoGeometryOverride'
    )) {
        if ($integrationText.IndexOf(
                $forbiddenE23YouTubeOverride,
                [StringComparison]::Ordinal) -ge 0) {
            throw "Packaged B224 integration contains a forbidden media override: $forbiddenE23YouTubeOverride"
        }
    }
}
if ($ExpectedBuildId -ge 200) {
    $expectedYouTubeMsePolicy = if ($ExpectedBuildId -ge 242) {
        "youtubeMsePolicy: 'webkit-setting-youtube-progressive-auto'"
    } elseif ($ExpectedBuildId -ge 240) {
        "youtubeMsePolicy: 'webkit-setting-configurable-hybrid'"
    } elseif ($ExpectedBuildId -ge 235) {
        "youtubeMsePolicy: 'webkit-setting-disabled'"
    } else {
        "nativeState.youtubeMsePolicy = 'progressive-native';"
    }
    foreach ($expectedB200NativeMediaToken in @(
        "backend: 'webcore-qnx-mmrenderer'",
        'javascriptPlaybackBridge: false',
        "geometryOwner: 'texturemapper-holepunch'",
        $expectedYouTubeMsePolicy,
        'window.__bb10WebCoreNativeMedia = nativeState;'
    )) {
        if ($integrationText.IndexOf(
                $expectedB200NativeMediaToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw "Packaged B200 integration is missing the WebCore native media token: $expectedB200NativeMediaToken"
        }
    }
}
if ($ExpectedBuildId -ge 245) {
    $expectedYouTubeGateMarker = if ($ExpectedBuildId -ge 246) {
        'BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R2'
    } else {
        'BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R1'
    }
    $expectedYouTubeGatePolicy = if ($ExpectedBuildId -ge 246) {
        'youtube-progressive-document-start-before-gstreamer-gate-r2'
    } else {
        'youtube-progressive-document-start-capability-gate-r1'
    }
    foreach ($expectedB245YouTubeGateToken in @(
        $expectedYouTubeGateMarker,
        $expectedYouTubeGatePolicy,
        'youtubeMseDisabled: youtubeMseDisabled'
    )) {
        if ($integrationText.IndexOf(
                $expectedB245YouTubeGateToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw "Packaged B245 integration is missing the YouTube document-start gate token: $expectedB245YouTubeGateToken"
        }
    }
    if ([Regex]::Matches(
            $integrationText,
            'var\s+youtubeMseDisabled\s*=\s*0\s*;').Count -ne 1 -or
            $integrationText.IndexOf(
                'var mseDisabled = 0;',
                [StringComparison]::Ordinal) -ge 0) {
        throw 'Packaged B245 YouTube document-start gate is duplicated or retains the stale late gate'
    }
    $gateIndex = $integrationText.IndexOf(
        $expectedYouTubeGateMarker,
        [StringComparison]::Ordinal)
    $webCoreBranchIndex = $integrationText.IndexOf(
        'if (!messageHandler) {',
        [StringComparison]::Ordinal)
    if ($gateIndex -lt 0 -or $webCoreBranchIndex -lt 0 -or
            $gateIndex -ge $webCoreBranchIndex) {
        throw 'Packaged B245 must apply the YouTube capability gate before the WebCore branch'
    }
    if ($ExpectedBuildId -ge 246) {
        $gstreamerReturnIndex = $integrationText.IndexOf(
            'if (window.__bb10GStreamerDOMMedia === true)',
            [StringComparison]::Ordinal)
        if ($gstreamerReturnIndex -lt 0 -or
                $gateIndex -ge $gstreamerReturnIndex) {
            throw 'Packaged B246 must apply the YouTube capability gate before the GStreamer/WebCore fast return'
        }
        if ($integrationText.IndexOf(
                'BB10_YOUTUBE_PROGRESSIVE_DOCUMENT_START_R1',
                [StringComparison]::Ordinal) -ge 0) {
            throw 'Packaged B246 retains the unreachable B245 YouTube gate marker'
        }
    }
}
if ($ExpectedBuildId -ge 201) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            '__bb10FastPolicyMedia',
            "wn?'webcore-native':'defer'",
            'media=webcore-native-aware'
        )
}
if ($ExpectedBuildId -ge 260) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'wpe_view_backend_set_fullscreen_handler',
            'GATE10_WPE_FULLSCREEN_HANDLER installed=1',
            'GATE10_ELEMENT_FULLSCREEN_SIGNAL enter_connected=',
            'GATE10_UI_FULLSCREEN_STATE_SYNC registered='
        )
}
if ($ExpectedBuildId -ge 267) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'wpe_view_backend_dispatch_did_exit_fullscreen',
            'BB10_YOUTUBE_WPE_FULLSCREEN_EXIT_COMPLETION_B267_R11',
            'GATE10_WPE_FULLSCREEN_EXIT_COMPLETION_B267 phase=dispatch'
        )
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'wpe_view_backend_dispatch_did_enter_fullscreen'
        ) `
        -MustBeAbsent
}
if ($ExpectedBuildId -ge 202) {
    if ($ExpectedBuildId -ge 263 -and $ExpectedBuildId -le 265) {
        if ($ExpectedBuildId -ne 263 -and
                $ExpectedBuildId -ne 264 -and
                $ExpectedBuildId -ne 265) {
            throw (
                'YouTube playback-surface audit is fail-closed for an ' +
                "unknown build: B$ExpectedBuildId"
            )
        }
        $expectedYouTubeGeometryPolicy = if ($ExpectedBuildId -eq 265) {
            'canonical-outer-route-viewport-native-underlay-b265-r5'
        } else {
            'selected-playback-route-root-viewport-native-underlay-b263'
        }
        $expectedYouTubeControlsPolicy = if ($ExpectedBuildId -eq 265) {
            'youtube-page-controls-only-b265-r5'
        } else {
            'active-route-youtube-ui-or-html-video-controls-b263'
        }
        $expectedYouTubeControlsMarker = if ($ExpectedBuildId -eq 265) {
            'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5'
        } else {
            'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B263_R1'
        }
        $expectedB263YouTubeSurfaceTokens = @(
            '__bb10_youtube_native_media_geometry',
            'BB10_YOUTUBE_HOST_NORMALIZATION_B263_R1',
            'function youtubeDocumentHostName(value) {',
            "return String(value || '').toLowerCase().replace(/\.+$/, '');",
            'BB10_YOUTUBE_PLAYBACK_IDENTITY_B263_R1',
            'function youtubePlaybackVideoId(value) {',
            'return /^[A-Za-z0-9_-]{3,128}$/.test(value)',
            'function youtubePlaybackQueryValue(name) {',
            'function youtubePlaybackIdentity() {',
            "if (currentProtocol !== 'https:')",
            "currentPath === '/watch'",
            "currentPath.match(/^\/shorts\/([^/]+)\/?$/)",
            "currentPath.match(/^\/live\/([^/]+)\/?$/)",
            "currentPath.match(/^\/embed\/([^/]+)\/?$/)",
            "currentHost === 'youtu.be'",
            "currentHost === 'youtube-nocookie.com'",
            "currentHost === 'www.youtube-nocookie.com'",
            'BB10_YOUTUBE_PLAYBACK_SURFACE_B263_R1',
            'exact-playback-route-root-viewport-b263',
            'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1',
            'navigationAwaitingFreshMedia',
            'BB10_YOUTUBE_ROUTE_EXIT_STALE_FAUX_B263_R1',
            'data-bb10-youtube-playback-route',
            'data-bb10-youtube-playback-kind',
            'data-bb10-youtube-playback-id',
            'data-bb10-youtube-player-viewport',
            'data-bb10-youtube-player-fullscreen',
            'data-bb10-youtube-player-surface-b263',
            'data-bb10-youtube-native-video-b263',
            'data-bb10-youtube-flow-surface-b263',
            $expectedYouTubeControlsMarker,
            'BB10_YOUTUBE_SELECTED_SURFACE_CSS_B263_R1',
            $expectedYouTubeGeometryPolicy,
            $expectedYouTubeControlsPolicy,
            'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1',
            'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1',
            'BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1'
        )
        if ($ExpectedBuildId -lt 265) {
            $expectedB263YouTubeSurfaceTokens += 'fallbackGraceMs: 250'
        }
        foreach ($expectedB263YouTubeSurfaceToken in
                $expectedB263YouTubeSurfaceTokens) {
            if ($integrationText.IndexOf(
                    $expectedB263YouTubeSurfaceToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw (
                    'B263 integration is missing a playback-route/surface ' +
                    "token: $expectedB263YouTubeSurfaceToken"
                )
            }
        }

        $forbiddenB263YouTubeSurfaceTokens = @(
            'identity-settle-50ms',
            "querySelectorAll('*')",
            'body[faux-fullscreen=true]{',
            'video{display:block!important',
            'video.html5-main-video{',
            'HTMLMediaElement.prototype.play =',
            'HTMLMediaElement.prototype.pause =',
            'HTMLMediaElement.prototype.currentTime ='
        )
        if ($ExpectedBuildId -lt 265) {
            $forbiddenB263YouTubeSurfaceTokens += @(
                'player.playVideo();',
                'player.pauseVideo();',
                'player.seekTo(',
                'video.play()',
                'video.pause()',
                'video.currentTime =',
                'visibility:visible!important',
                'opacity:1!important'
            )
        } else {
            $forbiddenB263YouTubeSurfaceTokens += @(
                'requestFullscreen(',
                'webkitEnterFullscreen(',
                'webkitRequestFullscreen(',
                'webkitRequestFullScreen('
            )
        }
        foreach ($forbiddenB263YouTubeSurfaceToken in
                $forbiddenB263YouTubeSurfaceTokens) {
            if ($integrationText.IndexOf(
                    $forbiddenB263YouTubeSurfaceToken,
                    [StringComparison]::Ordinal) -ge 0) {
                throw (
                    'B263 integration retains an unscoped video override, ' +
                    'settle timeout, or playback API call: ' +
                    $forbiddenB263YouTubeSurfaceToken
                )
            }
        }

        $b263NativeGeometryStart = $integrationText.IndexOf(
            'var activeSurfaceScope =',
            [StringComparison]::Ordinal)
        $b263NativeGeometryStyleIndex = if (
                $b263NativeGeometryStart -ge 0) {
            $integrationText.IndexOf(
                'nativeGeometryStyle.textContent =',
                $b263NativeGeometryStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        $b263NativeGeometryEnd = if ($b263NativeGeometryStart -ge 0) {
            $integrationText.IndexOf(
                'if (!appendEarly(nativeGeometryStyle))',
                $b263NativeGeometryStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b263NativeGeometryStart -lt 0 -or
                $b263NativeGeometryStyleIndex -le
                    $b263NativeGeometryStart -or
                $b263NativeGeometryEnd -le $b263NativeGeometryStart) {
            throw (
                'B263 native YouTube geometry scope declarations/style ' +
                'block are missing or unordered'
            )
        }
        $b263NativeGeometryText = $integrationText.Substring(
            $b263NativeGeometryStart,
            $b263NativeGeometryEnd - $b263NativeGeometryStart)
        foreach ($b263ScopedStyleToken in @(
            'nativeGeometryStyle.textContent =',
            "'html[data-bb10-youtube-playback-route=`"active`"]' +",
            "'[data-bb10-youtube-player-viewport=`"visible`"] '",
            "'[data-bb10-youtube-player-surface-b263=`"active`"]'",
            "'video[data-bb10-youtube-native-video-b263=`"active`"]'",
            "'[data-bb10-youtube-player-viewport=`"hidden`"]' +",
            "'[data-bb10-youtube-player-fullscreen=`"false`"]' +",
            "'[data-bb10-youtube-flow-surface-b263=`"parked`"]{'"
        )) {
            if ($b263NativeGeometryText.IndexOf(
                    $b263ScopedStyleToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw (
                    'B263 native YouTube geometry style lost an exact ' +
                    "route/viewport/selected-surface scope: $b263ScopedStyleToken"
                )
            }
        }
        if ($ExpectedBuildId -ge 264) {
            $b264FreshMediaStart = $integrationText.IndexOf(
                'function freshMediaCandidateReady(routeKey, video) {',
                [StringComparison]::Ordinal)
            $b264FreshMediaEnd = if ($b264FreshMediaStart -ge 0) {
                $integrationText.IndexOf(
                    'function scheduleFreshMediaRetry() {',
                    $b264FreshMediaStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b264FreshMediaStart -lt 0 -or
                    $b264FreshMediaEnd -le $b264FreshMediaStart) {
                throw 'B264 same-ID fresh-media predicate block is missing'
            }
            $b264FreshMediaText = $integrationText.Substring(
                $b264FreshMediaStart,
                $b264FreshMediaEnd - $b264FreshMediaStart)
            foreach ($b264FreshMediaRequiredToken in @(
                'return !!(!navigationEventPending && video &&',
                '(video !== navigationStartVideo ||',
                'playerVideoMediaEpoch(video) >',
                'navigationStartVideoEpoch));'
            )) {
                if ($b264FreshMediaText.IndexOf(
                        $b264FreshMediaRequiredToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B264 same-ID fresh-media predicate is missing: ' +
                        $b264FreshMediaRequiredToken
                    )
                }
            }
            if ($integrationText.IndexOf(
                    'Same-ID cold hydration follows this evidence.',
                    [StringComparison]::Ordinal) -lt 0 -or
                    $b264FreshMediaText.IndexOf(
                        'routeKey !== navigationStartRouteKey &&',
                        [StringComparison]::Ordinal) -ge 0) {
                throw (
                    'B264 must accept same-ID cold hydration only from ' +
                    'post-start media-element/epoch evidence'
                )
            }
        }
        if ($ExpectedBuildId -eq 265) {
            $b265PlayingRecoveryStart = $integrationText.IndexOf(
                'BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1',
                [StringComparison]::Ordinal)
            $b265PlayingRecoveryEnd = if (
                    $b265PlayingRecoveryStart -ge 0) {
                $integrationText.IndexOf(
                    'function fullscreenContainsNode(node) {',
                    $b265PlayingRecoveryStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265PlayingRecoveryStart -lt 0 -or
                    $b265PlayingRecoveryEnd -le
                        $b265PlayingRecoveryStart) {
                throw 'B265 playing fresh-media recovery block is missing'
            }
            $b265PlayingRecoveryText = $integrationText.Substring(
                $b265PlayingRecoveryStart,
                $b265PlayingRecoveryEnd - $b265PlayingRecoveryStart)
            foreach ($b265PlayingRecoveryToken in @(
                "event.type === 'playing'",
                'identity.key === navigationStartRouteKey',
                'navigationEventPending = false;',
                'state.playingFreshMediaRecoveries++;',
                'syncNavigationPendingState();'
            )) {
                if ($b265PlayingRecoveryText.IndexOf(
                        $b265PlayingRecoveryToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B265 same-route playing recovery is missing: ' +
                        $b265PlayingRecoveryToken
                    )
                }
            }
            foreach ($b265PlayingRecoveryForbidden in @(
                'identity.key === activeRouteKey',
                'setTimeout(',
                'video.play()',
                'video.pause()'
            )) {
                if ($b265PlayingRecoveryText.IndexOf(
                        $b265PlayingRecoveryForbidden,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw (
                        'B265 playing recovery retained a broad or active ' +
                        "media action: $b265PlayingRecoveryForbidden"
                    )
                }
            }
            if ([regex]::Matches(
                    $integrationText,
                    [regex]::Escape(
                        "documentRef.addEventListener('playing',") +
                        '\s*' + [regex]::Escape(
                        'handlePlaybackMediaEpoch, true);')).Count -ne 1) {
                throw 'B265 playing recovery listener count mismatch'
            }

            $b265VideoScoreStart = $integrationText.IndexOf(
                'function videoSelectionScore(video, slot) {',
                [StringComparison]::Ordinal)
            $b265VideoScoreEnd = if ($b265VideoScoreStart -ge 0) {
                $integrationText.IndexOf(
                    'function bestVideoInSlot(slot) {',
                    $b265VideoScoreStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265VideoScoreStart -lt 0 -or
                    $b265VideoScoreEnd -le $b265VideoScoreStart) {
                throw 'B265 selected-video score block is missing'
            }
            $b265VideoScoreText = $integrationText.Substring(
                $b265VideoScoreStart,
                $b265VideoScoreEnd - $b265VideoScoreStart)
            foreach ($b265VideoScoreToken in @(
                'if (!slot.contains(video))',
                'score -= 120;',
                'score -= 80;',
                'if (video.paused === false)',
                'score += 500;'
            )) {
                if ($b265VideoScoreText.IndexOf(
                        $b265VideoScoreToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B265 hidden-playing video selection is missing: ' +
                        $b265VideoScoreToken
                    )
                }
            }
            if ([regex]::Matches(
                    $b265VideoScoreText,
                    [regex]::Escape('score -= 120;')).Count -ne 2 -or
                    $b265VideoScoreText.IndexOf(
                        "if (style && style.display === 'none')`n" +
                        '                    return -1;',
                        [StringComparison]::Ordinal) -ge 0) {
                throw (
                    'B265 must rank the actively playing hidden video ' +
                    'without restoring an unconditional display-none reject'
                )
            }
            if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                    $ExpectedBuildId -ge 269) {
                foreach ($b267ColdHiddenSelectionToken in @(
                    'BB10_YOUTUBE_COLD_HIDDEN_VIDEO_SELECTION_B267_R14',
                    'var videoSelectionIneligibleScore = -1000000;',
                    'return videoSelectionIneligibleScore;'
                )) {
                    if ($integrationText.IndexOf(
                            $b267ColdHiddenSelectionToken,
                            [StringComparison]::Ordinal) -lt 0) {
                        throw (
                            'B267 cold hidden-video selection recovery is ' +
                            "missing: $b267ColdHiddenSelectionToken"
                        )
                    }
                }
                if ([regex]::Matches(
                        $b265VideoScoreText,
                        [regex]::Escape(
                            'return videoSelectionIneligibleScore;')).Count -ne 3) {
                    throw (
                        'B267 video selection must reserve the ineligible ' +
                        'sentinel for all three invalid-node exits'
                    )
                }
                $b267BestVideoStart = $integrationText.IndexOf(
                    'function bestVideoInSlot(slot) {',
                    [StringComparison]::Ordinal)
                $b267BestVideoEnd = if ($b267BestVideoStart -ge 0) {
                    $integrationText.IndexOf(
                        'function playerSlotScore(slot, requireVisibleViewport) {',
                        $b267BestVideoStart,
                        [StringComparison]::Ordinal)
                } else {
                    -1
                }
                if ($b267BestVideoStart -lt 0 -or
                        $b267BestVideoEnd -le $b267BestVideoStart) {
                    throw 'B267 best-video selection block is missing'
                }
                $b267BestVideoText = $integrationText.Substring(
                    $b267BestVideoStart,
                    $b267BestVideoEnd - $b267BestVideoStart)
                if ($b267BestVideoText.IndexOf(
                        'var bestScore = videoSelectionIneligibleScore;',
                        [StringComparison]::Ordinal) -lt 0 -or
                        $b267BestVideoText.IndexOf(
                            'var bestScore = -1;',
                            [StringComparison]::Ordinal) -ge 0) {
                    throw (
                        'B267 best-video selection retains the hidden-video ' +
                        'negative-score rejection floor'
                    )
                }
            }

            $b265VisibilityMarker =
                'BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2'
            $b265VisibilityMarkerIndex =
                $b263NativeGeometryText.IndexOf(
                    $b265VisibilityMarker,
                    [StringComparison]::Ordinal)
            $b265SelectedVideoRuleIndex =
                $b263NativeGeometryText.IndexOf(
                    "layoutSurfaceScope + selectedSurface + ' ' +",
                    [StringComparison]::Ordinal)
            $b265VisibilityDisplayIndex =
                if ($b265VisibilityMarkerIndex -ge 0) {
                    $b263NativeGeometryText.IndexOf(
                        "'display:block!important;' +",
                        $b265VisibilityMarkerIndex,
                        [StringComparison]::Ordinal)
                } else {
                    -1
                }
            $b265VisibilityVisibleIndex =
                if ($b265VisibilityMarkerIndex -ge 0) {
                    $b263NativeGeometryText.IndexOf(
                        "'visibility:visible!important;' +",
                        $b265VisibilityMarkerIndex,
                        [StringComparison]::Ordinal)
                } else {
                    -1
                }
            $b265VisibilityOpacityIndex =
                if ($b265VisibilityMarkerIndex -ge 0) {
                    $b263NativeGeometryText.IndexOf(
                        "'opacity:1!important;' +",
                        $b265VisibilityMarkerIndex,
                        [StringComparison]::Ordinal)
                } else {
                    -1
                }
            $b265VisibilityNextRuleIndex = if (
                    $b265VisibilityMarkerIndex -ge 0) {
                $b263NativeGeometryText.IndexOf(
                    'activeSurfaceScope + selectedSurface +',
                    $b265VisibilityMarkerIndex,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265SelectedVideoRuleIndex -lt 0 -or
                    $b265VisibilityMarkerIndex -le
                        $b265SelectedVideoRuleIndex -or
                    $b265VisibilityDisplayIndex -le
                        $b265VisibilityMarkerIndex -or
                    $b265VisibilityVisibleIndex -le
                        $b265VisibilityDisplayIndex -or
                    $b265VisibilityOpacityIndex -le
                        $b265VisibilityVisibleIndex -or
                    $b265VisibilityNextRuleIndex -le
                        $b265VisibilityOpacityIndex -or
                    [regex]::Matches(
                        $integrationText,
                        [regex]::Escape(
                            'visibility:visible!important')).Count -ne 1 -or
                    [regex]::Matches(
                        $integrationText,
                        [regex]::Escape(
                            'opacity:1!important')).Count -ne 1) {
                throw (
                    'B265 selected-video visibility recovery must occur ' +
                    'exactly once inside the route/viewport/selected-video ' +
                    'style rule'
                )
            }

            $b265CanonicalSurfaceStart = $integrationText.IndexOf(
                'BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3',
                [StringComparison]::Ordinal)
            $b265CanonicalSurfaceEnd = if (
                    $b265CanonicalSurfaceStart -ge 0) {
                $integrationText.IndexOf(
                    'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1',
                    $b265CanonicalSurfaceStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265CanonicalSurfaceStart -lt 0 -or
                    $b265CanonicalSurfaceEnd -le
                        $b265CanonicalSurfaceStart) {
                throw 'B265 canonical outer-player surface block is missing'
            }
            $b265CanonicalSurfaceText = $integrationText.Substring(
                $b265CanonicalSurfaceStart,
                $b265CanonicalSurfaceEnd - $b265CanonicalSurfaceStart)
            foreach ($b265CanonicalSurfaceToken in @(
                'function canonicalPlayerSurface(video) {',
                "if (node.id === 'player-container-id')",
                "if (node.id === 'player-container')",
                "node.id === 'movie_player'",
                'return fallbackContainer || fallbackShell || fallbackPlayer;',
                'function playerSurfaceKind(slot) {'
            )) {
                if ($b265CanonicalSurfaceText.IndexOf(
                        $b265CanonicalSurfaceToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B265 canonical outer-player surface is missing: ' +
                        $b265CanonicalSurfaceToken
                    )
                }
            }

            $b265SelectionStart = $integrationText.IndexOf(
                'function selectPlayerSurface(slot) {',
                [StringComparison]::Ordinal)
            $b265SelectionEnd = if ($b265SelectionStart -ge 0) {
                $integrationText.IndexOf(
                    'function playerSlotAtTopViewport(slot) {',
                    $b265SelectionStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265SelectionStart -lt 0 -or
                    $b265SelectionEnd -le $b265SelectionStart) {
                throw 'B265 selected-player surface block is missing'
            }
            $b265SelectionText = $integrationText.Substring(
                $b265SelectionStart,
                $b265SelectionEnd - $b265SelectionStart)
            foreach ($b265SelectionToken in @(
                'slot = canonicalPlayerSurface(video) || slot;',
                'state.playerSurfaceKind = playerSurfaceKind(slot);',
                "'data-bb10-youtube-player-surface-b265',",
                'state.playerSurfaceKind);'
            )) {
                if ($b265SelectionText.IndexOf(
                        $b265SelectionToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B265 selected-player canonicalization is missing: ' +
                        $b265SelectionToken
                    )
                }
            }
            if ($b265SelectionText.IndexOf(
                    'lastPlaybackVideo = video;',
                    [StringComparison]::Ordinal) -ge 0 -or
                    [regex]::Matches(
                        $integrationText,
                        [regex]::Escape(
                            'lastPlaybackVideo = video;')).Count -ne 1) {
                throw (
                    'B265 must pin lastPlaybackVideo only from the exact ' +
                    'playing event'
                )
            }

            foreach ($b265CanonicalStyleToken in @(
                'BB10_YOUTUBE_CANONICAL_FULLSCREEN_SURFACE_B265_R3',
                "'[data-bb10-youtube-player-surface-b265=`"outer`"]'",
                'normalLayoutSurfaceScope + canonicalOuterSurface',
                'fullscreenSurfaceScope + canonicalOuterSurface',
                "'[data-bb10-youtube-flow-slot-b265=`"parked`"]{'",
                "'height:56.25vw!important;' +",
                "'background:#000!important;}'"
            )) {
                if ($b263NativeGeometryText.IndexOf(
                        $b265CanonicalStyleToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B265 canonical fullscreen/scroll style is missing: ' +
                        $b265CanonicalStyleToken
                    )
                }
            }
            if ($b263NativeGeometryText.IndexOf(
                    'normalLayoutSurfaceScope + selectedSurface +',
                    [StringComparison]::Ordinal) -ge 0) {
                throw (
                    'B265 normal 16:9 height must not follow a movable ' +
                    'nested player surface'
                )
            }

            $b265PageControlsStart = $integrationText.IndexOf(
                'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5',
                [StringComparison]::Ordinal)
            $b265PageControlsEnd = if (
                    $b265PageControlsStart -ge 0) {
                $integrationText.IndexOf(
                    'function scheduleEvaluation(delay) {',
                    $b265PageControlsStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265PageControlsStart -lt 0 -or
                    $b265PageControlsEnd -le $b265PageControlsStart) {
                throw 'B265 page-owned control policy block is missing'
            }
            $b265PageControlsText = $integrationText.Substring(
                $b265PageControlsStart,
                $b265PageControlsEnd - $b265PageControlsStart)
            foreach ($b265PageControlsToken in @(
                'function installYouTubePageOwnedControls() {',
                'window.__bb10YouTubePageOwnedControls',
                "policy: 'youtube-page-controls-only-b265-r5'",
                'controlsCreated: 0,',
                'mediaMethodCalls: 0,',
                'fullscreenMethodCalls: 0,',
                'function suppressStandardWebKitControls(video) {',
                "'data-bb10-youtube-native-video-b263'",
                'video.controls = false;',
                "video.removeAttribute('controls');",
                "'data-bb10-youtube-controls-owner'",
                "'youtube'",
                "'data-bb10-youtube-control-host'",
                "'page-owned'",
                "controlsState.owner = 'youtube';",
                "'selected-video-controls-only'",
                "'eligible-route-discovery-only'"
            )) {
                if ($b265PageControlsText.IndexOf(
                        $b265PageControlsToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw (
                        'B265 page-owned control evidence is missing: ' +
                        $b265PageControlsToken
                    )
                }
            }
            foreach ($b265ForbiddenPageControlAction in @(
                'createElement(',
                'player.pauseVideo();',
                'player.playVideo();',
                'player.seekTo(',
                'video.pause();',
                'video.play();',
                'video.currentTime =',
                'requestFullscreen(',
                'webkitRequestFullscreen(',
                'webkitEnterFullscreen(',
                'webkitExitFullscreen(',
                'preventDefault(',
                'stopPropagation(',
                "addEventListener('click'",
                "addEventListener('touchstart'",
                "addEventListener('touchend'"
            )) {
                if ($b265PageControlsText.IndexOf(
                        $b265ForbiddenPageControlAction,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw (
                        'B265 page-owned control policy performs a forbidden ' +
                        "action: $b265ForbiddenPageControlAction"
                    )
                }
            }
            foreach ($b265RetiredControlToken in @(
                'BB10_YOUTUBE_STABLE_CONTROLS_B265_R4',
                'BB10_YOUTUBE_REVERSIBLE_FULLSCREEN_B265_R4',
                'BB10_YOUTUBE_TAP_GEOMETRY_ISOLATION_B265_R4',
                '__bb10_youtube_controls_b265_r4',
                'data-bb10-youtube-controls-fullscreen',
                'active-route-bb10-dom-controls-b265-r4',
                'function ensureControlOverlay()',
                'function setControlFullscreen(active, reason)',
                "owner = 'bb10';",
                "owner = 'html-video';",
                'video.controls = true;',
                "video.setAttribute('controls', '')",
                'player.pauseVideo();',
                'player.playVideo();',
                'player.seekTo(',
                'video.pause();',
                'video.play();',
                'video.currentTime =',
                'requestFullscreen(',
                'webkitEnterFullscreen(',
                'HTMLMediaElement.prototype.play =',
                'HTMLMediaElement.prototype.pause ='
            )) {
                if ($integrationText.IndexOf(
                        $b265RetiredControlToken,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw (
                        'B265 retains a retired/custom control path: ' +
                        $b265RetiredControlToken
                    )
                }
            }

            $b265ControlHostStyleStart =
                $b263NativeGeometryText.IndexOf(
                    'BB10_YOUTUBE_CONTROL_HOST_SLOT_B259_R2',
                    [StringComparison]::Ordinal)
            $b265ControlHostStyleEnd = if (
                    $b265ControlHostStyleStart -ge 0) {
                $b263NativeGeometryText.IndexOf(
                    "layoutSurfaceScope + selectedSurface + ' #movie_player,'",
                    $b265ControlHostStyleStart,
                    [StringComparison]::Ordinal)
            } else {
                -1
            }
            if ($b265ControlHostStyleStart -lt 0 -or
                    $b265ControlHostStyleEnd -le
                        $b265ControlHostStyleStart) {
                throw 'B265 YouTube control-host geometry block is missing'
            }
            $b265ControlHostStyleText = $b263NativeGeometryText.Substring(
                $b265ControlHostStyleStart,
                $b265ControlHostStyleEnd - $b265ControlHostStyleStart)
            if ($b265ControlHostStyleText.IndexOf(
                    'pointer-events:',
                    [StringComparison]::Ordinal) -ge 0) {
                throw (
                    'B265 must leave YouTube control-host hit testing owned ' +
                    'by the page'
                )
            }
        }
    } elseif ($ExpectedBuildId -eq 266 -or $ExpectedBuildId -eq 267 -or
            $ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
        $b266AuditLabel = "B$ExpectedBuildId"
        $b266RequiredYouTubeTokens = @(
            '__bb10_youtube_native_media_geometry',
            'BB10_YOUTUBE_HOST_NORMALIZATION_B263_R1',
            'BB10_YOUTUBE_PLAYBACK_IDENTITY_B263_R1',
            'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1',
            'BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1',
            'BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2',
            'BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3',
            'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1',
            "policy: 'exact-playback-route-intersection-b266'",
            'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1',
            'function playerSlotIntersectsViewport(slot) {',
            'visibleRight - visibleLeft < 2',
            'visibleBottom - visibleTop < 2',
            'function installYouTubePageOwnedControls() {',
            'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1',
            'video.playsInline = true;',
            "video.setAttribute('playsinline', '');",
            "video.setAttribute('webkit-playsinline', '');",
            "attributeFilter: ['controls', 'playsinline',",
            'video.controls = false;',
            "video.removeAttribute('controls');",
            'controlsCreated: 0',
            'mediaMethodCalls: 0',
            'fullscreenMethodCalls: 0',
            'function installYouTubeFullscreenStateSync() {',
            "youtubePlaybackRouteKind() !== 'inactive' &&",
            'data-bb10-youtube-playback-route',
            'data-bb10-youtube-playback-kind',
            'data-bb10-youtube-playback-id',
            'data-bb10-youtube-player-fullscreen',
            'data-bb10-youtube-native-video-b263',
            'navigationAwaitingFreshMedia',
            'installYouTubePageOwnedControls();'
        )
        if ($ExpectedBuildId -eq 266) {
            $b266RequiredYouTubeTokens += @(
                'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B266_R1',
                'stable-route-intersection-native-underlay-b266-r1',
                'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5',
                "policy: 'youtube-page-controls-only-b265-r5'",
                'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B266_R1',
                'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B266_R1',
                'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1'
            )
        } else {
            $b266RequiredYouTubeTokens += @(
                'BB10_YOUTUBE_PAGE_LAYOUT_OWNERSHIP_B267_R1',
                'BB10_YOUTUBE_FLOW_PRESERVING_LAYER_GEOMETRY_B267_R5',
                'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_VIEWPORT_B267_R6',
                'BB10_YOUTUBE_PAGE_FULLSCREEN_CONTROL_HOST_B267_R6',
                'BB10_YOUTUBE_PAGE_CONTROLS_B267_R1',
                "policy: 'youtube-page-controls-only-b267-r1'",
                'BB10_YOUTUBE_WEBKIT_CONTROLS_EARLY_SUPPRESSION_B267_R1',
                'function suppressAllPlayerVideoControls() {',
                'BB10_YOUTUBE_WEBKIT_SHADOW_CONTROL_CSS_REMOVED_B267_R2',
                'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B267_R1',
                'BB10_YOUTUBE_STALE_FAUX_EXIT_B267_R1',
                'BB10_YOUTUBE_NATIVE_FULLSCREEN_EXIT_SYNC_B267_R8',
                'BB10_YOUTUBE_NATIVE_EXIT_PSEUDO_GUARD_B267_R8',
                'BB10_YOUTUBE_NATIVE_EXIT_INLINE_SLOT_REPAIR_B267_R9',
                'var youtubeNativeExitRepairStyle = null;',
                'youtubeNativeExitRepairStyle.textContent =',
                '__bb10_youtube_native_exit_repair'
            )
            if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
                $b266RequiredYouTubeTokens += @(
                    'BB10_YOUTUBE_SHORTS_PAGE_HEIGHT_OWNERSHIP_B268_R1',
                    $(if ($ExpectedBuildId -ge 269) {
                        'selected-flow-inline-page-fullscreen-shorts-intrinsic-visible-contain-swipe-b269-r2'
                    } else {
                        'selected-flow-inline-page-fullscreen-shorts-owned-b268-r1'
                    })
                )
                if ($ExpectedBuildId -ge 269) {
                    $b266RequiredYouTubeTokens += @(
                        'BB10_YOUTUBE_SHORTS_CAROUSEL_BACKGROUND_CLEAR_B269_R1',
                        'BB10_YOUTUBE_SHORTS_FULL_HOLE_B269_R2',
                        'var shortsCarouselScope ='
                    )
                }
            } else {
                $b266RequiredYouTubeTokens +=
                    'selected-flow-inline-page-fullscreen-owned-b267-r6'
            }
        }
        foreach ($b266RequiredYouTubeToken in $b266RequiredYouTubeTokens) {
            if ($integrationText.IndexOf(
                    $b266RequiredYouTubeToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "$b266AuditLabel integration is missing: $b266RequiredYouTubeToken"
            }
        }

        $b266IntersectionStart = $integrationText.IndexOf(
            'function playerSlotIntersectsViewport(slot) {',
            [StringComparison]::Ordinal)
        $b266IntersectionEnd = if ($b266IntersectionStart -ge 0) {
            $integrationText.IndexOf(
                'function writeRootMarkers(',
                $b266IntersectionStart,
                [StringComparison]::Ordinal)
        } else { -1 }
        if ($b266IntersectionStart -lt 0 -or
                $b266IntersectionEnd -le $b266IntersectionStart) {
            throw "$b266AuditLabel player viewport-intersection block is missing"
        }
        $b266IntersectionText = $integrationText.Substring(
            $b266IntersectionStart,
            $b266IntersectionEnd - $b266IntersectionStart)
        foreach ($b266IntersectionForbidden in @(
            'pageScrollOffset() > 2',
            'pageScrollOffset() <= 2',
            'window.pageYOffset <= 2'
        )) {
            if ($b266IntersectionText.IndexOf(
                    $b266IntersectionForbidden,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "$b266AuditLabel viewport intersection retained a binary top-offset gate: $b266IntersectionForbidden"
            }
        }

        $b266StyleStart = $integrationText.IndexOf(
            'var playbackScope =', [StringComparison]::Ordinal)
        $b266StyleEnd = if ($b266StyleStart -ge 0) {
            $integrationText.IndexOf(
                'if (!appendEarly(nativeGeometryStyle))',
                $b266StyleStart,
                [StringComparison]::Ordinal)
        } else { -1 }
        if ($b266StyleStart -lt 0 -or $b266StyleEnd -le $b266StyleStart) {
            throw "$b266AuditLabel route-scoped geometry block is missing"
        }
        $b266StyleText = $integrationText.Substring(
            $b266StyleStart, $b266StyleEnd - $b266StyleStart)
        $b266StyleRequiredTokens = if ($ExpectedBuildId -eq 266) {
            @(
                'nativeGeometryStyle.textContent =',
                "'#player-container-id{' +",
                "'height:56.25vw!important;' +",
                "body:not([faux-fullscreen=true])",
                "body[faux-fullscreen=true]",
                "'width:100vw!important;height:100vh!important;' +",
                "'#player-container-id #player{' +",
                "'#player-control-container{' +",
                "'video.html5-main-video{' +",
                "object-fit:contain!important;}' +"
            )
        } else {
            @(
                'nativeGeometryStyle.textContent =',
                'var selectedSurfaceScope = playbackScope +',
                'var selectedVideoScope = playbackScope +',
                'var fullscreenRootScope =',
                'var fauxFullscreenBodyScope =',
                'data-bb10-youtube-player-surface-b263="active"',
                'data-bb10-youtube-native-video-b263="active"',
                'BB10_YOUTUBE_FLOW_PRESERVING_LAYER_GEOMETRY_B267_R5',
                "'position:relative!important;' +",
                "'width:100%!important;height:auto!important;' +",
                "selectedSurfaceScope + ' #movie_player,' +",
                "selectedSurfaceScope + ' .html5-video-container{' +",
                "'right:0!important;bottom:0!important;' +",
                "'width:auto!important;height:auto!important;' +",
                'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_VIEWPORT_B267_R6',
                'BB10_YOUTUBE_NATIVE_EXIT_PSEUDO_GUARD_B267_R8',
                "fauxFullscreenBodyScope + ' #player-container-id,' +",
                "fullscreenRootScope + '#player-container-id{' +",
                "'width:100vw!important;height:100vh!important;' +",
                'BB10_YOUTUBE_PAGE_FULLSCREEN_CONTROL_HOST_B267_R6',
                "'#player-container-id #player-control-container{' +",
                "selectedVideoScope + '{' +",
                'BB10_YOUTUBE_WEBKIT_SHADOW_CONTROL_CSS_REMOVED_B267_R2',
                "object-fit:contain!important;}' +"
            )
        }
        if ($ExpectedBuildId -ne 266) {
            if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
                $b266StyleRequiredTokens += @(
                    'var selectedFlowSurfaceScope =',
                    ':not([data-bb10-youtube-playback-kind="shorts"]) ',
                    "selectedFlowSurfaceScope + ' #player{' +",
                    'BB10_YOUTUBE_SHORTS_PAGE_HEIGHT_OWNERSHIP_B268_R1'
                )
                if ($ExpectedBuildId -ge 269) {
                    $b266StyleRequiredTokens += @(
                        'BB10_YOUTUBE_SHORTS_CAROUSEL_BACKGROUND_CLEAR_B269_R1',
                        'BB10_YOUTUBE_SHORTS_FULL_HOLE_B269_R2',
                        'var shortsCarouselScope =',
                        '.ytShortsCarouselCarouselItem.carousel-item',
                        'background-color:transparent!important;',
                        'object-fit:fill!important;'
                    )
                }
            } else {
                $b266StyleRequiredTokens +=
                    "selectedSurfaceScope + ' #player{' +"
            }
        }
        foreach ($b266StyleRequired in $b266StyleRequiredTokens) {
            if ($b266StyleText.IndexOf(
                    $b266StyleRequired,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "$b266AuditLabel geometry style is missing: $b266StyleRequired"
            }
        }
        $b266StyleForbiddenTokens = @(
            'visibleSurfaceScope',
            'data-bb10-youtube-player-viewport="visible"',
            'data-bb10-youtube-flow-slot-b265="parked"',
            'background:#000!important'
        )
        if ($ExpectedBuildId -eq 266) {
            $b266StyleForbiddenTokens += 'selectedSurface +'
        } else {
            $b266StyleForbiddenTokens += @(
                'height:56.25vw!important',
                'fullscreenSurfaceScope',
                'watchScope +',
                "playbackScope + '#player-container-id{' +",
                "selectedSurfaceScope + '{' +",
                'video::-webkit-media-controls',
                'video::-webkit-media-controls-panel'
            )
        }
        foreach ($b266StyleForbidden in $b266StyleForbiddenTokens) {
            if ($b266StyleText.IndexOf(
                    $b266StyleForbidden,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "$b266AuditLabel geometry retains a forbidden layout override: $b266StyleForbidden"
            }
        }

        $b266ControlsStart = $integrationText.IndexOf(
            'function installYouTubePageOwnedControls() {',
            [StringComparison]::Ordinal)
        $b266ControlsEnd = if ($b266ControlsStart -ge 0) {
            $integrationText.IndexOf(
                '        if (!messageHandler) {',
                $b266ControlsStart,
                [StringComparison]::Ordinal)
        } else { -1 }
        if ($b266ControlsStart -lt 0 -or
                $b266ControlsEnd -le $b266ControlsStart) {
            throw "$b266AuditLabel page-controls-only block is missing"
        }
        $b266ControlsText = $integrationText.Substring(
            $b266ControlsStart, $b266ControlsEnd - $b266ControlsStart)
        foreach ($b266ForbiddenControlAction in @(
            'documentRef.createElement(',
            '.play()',
            '.pause()',
            '.requestFullscreen(',
            '.webkitEnterFullscreen(',
            '.webkitRequestFullscreen(',
            'preventDefault(',
            "addEventListener('touch",
            'video.controls = true;',
            "video.setAttribute('controls', '')"
        )) {
            if ($b266ControlsText.IndexOf(
                    $b266ForbiddenControlAction,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "$b266AuditLabel page-controls policy performs a forbidden action: $b266ForbiddenControlAction"
            }
        }

        $b266FullscreenStart = $integrationText.IndexOf(
            'function installYouTubeFullscreenStateSync() {',
            [StringComparison]::Ordinal)
        $b266FullscreenEnd = if ($b266FullscreenStart -ge 0) {
            $integrationText.IndexOf(
                '/* BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1:',
                $b266FullscreenStart,
                [StringComparison]::Ordinal)
        } else { -1 }
        if ($b266FullscreenStart -lt 0 -or
                $b266FullscreenEnd -le $b266FullscreenStart) {
            throw "$b266AuditLabel page-owned fullscreen state block is missing"
        }
        $b266FullscreenText = $integrationText.Substring(
            $b266FullscreenStart,
            $b266FullscreenEnd - $b266FullscreenStart)
        $b266FullscreenForbiddenTokens = @(
            'navigationPending',
            "setAttribute('faux-fullscreen'",
            'requestFullscreen(',
            'webkitEnterFullscreen(',
            '.play()',
            '.pause()'
        )
        if ($ExpectedBuildId -eq 266) {
            $b266FullscreenForbiddenTokens +=
                "removeAttribute('faux-fullscreen')"
        }
        foreach ($b266FullscreenForbidden in $b266FullscreenForbiddenTokens) {
            if ($b266FullscreenText.IndexOf(
                    $b266FullscreenForbidden,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "$b266AuditLabel fullscreen state sync has a forbidden action: $b266FullscreenForbidden"
            }
        }
        if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) {
            foreach ($b267FullscreenRequired in @(
                'var realFullscreenWasActive = false;',
                'var fullscreenTransitionGeneration = 0;',
                'function handleFullscreenChange() {',
                'state.observeNativeTransition = function (active) {',
                'function settleNativeExit(exitGeneration) {',
                'youtubeNativeElementFullscreenState !== false',
                'if (!realFullscreenWasActive) {',
                'fullscreenTransitionGeneration !== exitGeneration',
                "body.removeAttribute('faux-fullscreen');",
                '}, 180);'
            )) {
                if ($b266FullscreenText.IndexOf(
                        $b267FullscreenRequired,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw "B267 guarded fullscreen exit is missing: $b267FullscreenRequired"
                }
            }
            if ([regex]::Matches(
                    $b266FullscreenText,
                    [regex]::Escape(
                        "removeAttribute('faux-fullscreen')")).Count -ne 1) {
                throw 'B267 stale faux-fullscreen cleanup count mismatch'
            }
        }

        foreach ($b266RetiredGlobalToken in @(
            'BB10_YOUTUBE_STABLE_CONTROLS_B265_R4',
            'BB10_YOUTUBE_REVERSIBLE_FULLSCREEN_B265_R4',
            'BB10_YOUTUBE_TAP_GEOMETRY_ISOLATION_B265_R4',
            '__bb10_youtube_controls_b265_r4',
            'function ensureControlOverlay()',
            'function setControlFullscreen(active, reason)',
            "owner = 'bb10';",
            "owner = 'html-video';",
            'HTMLMediaElement.prototype.play =',
            'HTMLMediaElement.prototype.pause =',
            'video{display:block!important'
        )) {
            if ($integrationText.IndexOf(
                    $b266RetiredGlobalToken,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "$b266AuditLabel integration retains a retired/custom controller: $b266RetiredGlobalToken"
            }
        }
    } elseif ($ExpectedBuildId -ge 263) {
        throw (
            'YouTube playback-surface audit is fail-closed for an ' +
            "unknown build: B$ExpectedBuildId"
        )
    } else {
    $expectedB202YouTubeGeometryTokens = @(
        '__bb10_youtube_native_media_geometry',
        'video.html5-main-video{',
        'left:0!important;top:0!important;'
    )
    if ($ExpectedBuildId -ge 238) {
        $expectedB202YouTubeGeometryTokens += @(
            '#movie_player.playing-mode .ytp-cued-thumbnail-overlay',
            'background-image:none!important;',
            'object-fit:contain!important;'
        )
        if ($ExpectedBuildId -ge 255) {
            $expectedB202YouTubeGeometryTokens += @(
                'BB10_YOUTUBE_PLAYER_CONTAINER_HEIGHT_B255_R1',
                "'visible-player-slot-native-underlay-e26-r5-container-height';",
                "'#player-container-id{' +",
                "'height:56.25vw!important;' +",
                "'max-height:calc(100vh - 48px)!important;}' +",
                "'#player-container-id #player{' +",
                "'position:absolute!important;inset:0!important;' +",
                "'width:100%!important;height:100%!important;' +"
            )
            if ($ExpectedBuildId -ge 259) {
                $expectedAdaptiveInspectSignature =
                    if ($ExpectedBuildId -ge 262) {
                        'function inspectControlTree(root, result, visited) {'
                    } else {
                        'function inspectControlTree(root, result, visited, playerRect) {'
                    }
                $expectedAdaptiveOverlapSignature =
                    if ($ExpectedBuildId -ge 262) {
                        'function overlapsPlayer(node, playerRect) {'
                    } else {
                        'function overlapsPlayer(node, playerRect, seekSurface) {'
                    }
                $expectedB202YouTubeGeometryTokens += @(
                    "'padding-bottom:0!important;transform:none!important;' +",
                    "'z-index:0!important;}' +",
                    'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B259_R5',
                    'function installYouTubeAdaptiveVideoControls() {',
                    "policy: 'youtube-ui-or-html-video-controls-b259'",
                    'function youtubeOwnControlsReady() {',
                    $expectedAdaptiveInspectSignature,
                    $expectedAdaptiveOverlapSignature,
                    'function youtubeLargePlayButtonVisible(playerRect) {',
                    "'#movie_player .ytp-large-play-button');",
                    'youtubeLargePlayVisible: false',
                    "youtubeControlHostState: 'pending'",
                    'return youtubeLargePlayVisible ||',
                    "var controlHostState =",
                    'result.interactive >= 4;',
                    "var owner = youtubeOwnsControls ? 'youtube' : 'html-video';",
                    "'data-bb10-youtube-controls-owner', owner",
                    "'data-bb10-youtube-control-host', controlHostState",
                    'BB10_YOUTUBE_CONTROL_HOST_SLOT_B259_R2',
                    "'#player-container-id #player-control-container{' +",
                    "'margin:0!important;overflow:hidden!important;' +",
                    "'z-index:2!important;transform:none!important;}' +",
                    "'ytm-custom-control,' +",
                    "'ytm-watch-player-controls{' +",
                    'video.controls = false;',
                    "video.removeAttribute('controls');",
                    'video.controls = true;',
                    "video.setAttribute('controls', '');",
                    "attributeFilter: ['controls', 'class', 'hidden',",
                    "'aria-hidden']",
                    'BB10_YOUTUBE_EMPTY_CONTROL_HOST_PASSTHROUGH_B259_R5',
                    "'html[data-bb10-youtube-control-host=`"empty`"] ' +",
                    "'#player-container-id #player-control-container>' +",
                    "'ytm-custom-control,' +",
                    "'ytm-watch-player-controls{' +",
                    "'pointer-events:none!important;}' +",
                    "'youtube-ui-or-html-video-controls-b259';",
                    'installYouTubeAdaptiveVideoControls();'
                )
                if ($ExpectedBuildId -ge 262) {
                    $expectedB202YouTubeGeometryTokens += @(
                        'var controlsDiscoveryObserver = null;',
                        'var controlsObservationRoot = null;',
                        'var controlsMutationObserverConstructor = null;',
                        'function findControlObservationRoot() {',
                        'function bindControlObservationRoot() {',
                        'evaluationTimer = setTimeout(evaluateControlOwner, 50);',
                        "'player-root-local-plus-child-discovery';"
                    )
                    foreach ($forbiddenB262AdaptiveControlsToken in @(
                        'youtubeInteractiveInPlayer',
                        'youtubeSeekInPlayer',
                        'function overlapsPlayer(node, playerRect, seekSurface)',
                        'function inspectControlTree(root, result, visited, playerRect)'
                    )) {
                        if ($integrationText.IndexOf(
                                $forbiddenB262AdaptiveControlsToken,
                                [StringComparison]::Ordinal) -ge 0) {
                            throw (
                                'B262 YouTube controls retain a dead global ' +
                                'geometry token: ' +
                                $forbiddenB262AdaptiveControlsToken
                            )
                        }
                    }
                    $b262DiscoveryObserverPattern =
                        '(?s)controlsDiscoveryObserver\.observe\(\s*' +
                        'documentRef\.documentElement\s*,\s*\{\s*' +
                        'childList\s*:\s*true\s*,\s*' +
                        'subtree\s*:\s*true\s*\}\s*\)\s*;'
                    $b262PlayerObserverPattern =
                        '(?s)controlsObserver\.observe\(\s*nextRoot\s*,\s*' +
                        '\{\s*childList\s*:\s*true\s*,\s*' +
                        'subtree\s*:\s*true\s*,\s*attributes\s*:\s*true\s*,'
                    if ([Regex]::Matches(
                            $integrationText,
                            $b262DiscoveryObserverPattern).Count -ne 1 -or
                            [Regex]::Matches(
                                $integrationText,
                                $b262PlayerObserverPattern).Count -ne 1) {
                        throw (
                            'B262 YouTube controls must use one structural ' +
                            'document discovery observer and one local ' +
                            'attribute observer'
                        )
                    }
                }
                if ($ExpectedBuildId -ge 260) {
                    $expectedB202YouTubeGeometryTokens += @(
                        'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1',
                        'function installYouTubeFullscreenStateSync() {',
                        'window.webkit.messageHandlers.bb10FullscreenState',
                        "body && body.getAttribute('faux-fullscreen') === 'true'",
                        'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1',
                        "'body[faux-fullscreen=true]{overflow:hidden!important;}' +",
                        "'#player-container-id:-webkit-full-screen,' +",
                        "'#player-container-id:fullscreen,' +"
                    )
                    if ($ExpectedBuildId -ge 261) {
                        $expectedB202YouTubeGeometryTokens += @(
                            'BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1',
                            'var realFullscreenWasActive = false;',
                            'var fullscreenTransitionGeneration = 0;',
                            'function realFullscreenElement() {',
                            'function handleFullscreenChange() {',
                            'var exitGeneration = ++fullscreenTransitionGeneration;',
                            "body.removeAttribute('faux-fullscreen');"
                        )

                        $b261RealFullscreenElementPattern =
                            '(?s)function\s+realFullscreenElement\(\)\s*\{\s*' +
                            'return\s+documentRef\.fullscreenElement\s*\|\|\s*' +
                            'documentRef\.webkitFullscreenElement\s*\|\|\s*' +
                            'documentRef\.webkitCurrentFullScreenElement\s*' +
                            '\|\|\s*null\s*;\s*\}'
                        $b261FullscreenExitPattern =
                            '(?s)function\s+handleFullscreenChange\(\)\s*\{\s*' +
                            'var\s+fullscreenElement\s*=\s*' +
                            'realFullscreenElement\(\)\s*;\s*' +
                            'if\s*\(fullscreenElement\)\s*\{\s*' +
                            'fullscreenTransitionGeneration\s*\+=\s*1\s*;\s*' +
                            'realFullscreenWasActive\s*=\s*true\s*;\s*' +
                            'publish\(\)\s*;\s*return\s*;\s*\}\s*' +
                            'if\s*\(realFullscreenWasActive\)\s*\{\s*' +
                            'realFullscreenWasActive\s*=\s*false\s*;\s*' +
                            'var\s+exitGeneration\s*=\s*' +
                            '\+\+fullscreenTransitionGeneration\s*;\s*' +
                            'window\.setTimeout\s*\(\s*function\s*\(\)\s*\{\s*' +
                            'if\s*\(fullscreenTransitionGeneration\s*!==\s*' +
                            'exitGeneration\s*\|\|\s*' +
                            'realFullscreenElement\(\)\)\s*\{\s*' +
                            'publish\(\)\s*;\s*return\s*;\s*\}\s*' +
                            'var\s+body\s*=\s*documentRef\.body\s*;\s*' +
                            'if\s*\(body\s*&&\s*' +
                            'body\.getAttribute\(''faux-fullscreen''\)\s*' +
                            '===\s*''true''\)\s*' +
                            'body\.removeAttribute\(''faux-fullscreen''\)\s*;\s*' +
                            'publish\(\)\s*;\s*\}\s*,\s*0\s*\)\s*;\s*' +
                            '\}\s*publish\(\)\s*;\s*\}'
                        $b261FullscreenWiringPattern =
                            '(?s)realFullscreenWasActive\s*=\s*' +
                            '!!realFullscreenElement\(\)\s*;\s*' +
                            'documentRef\.addEventListener\(\s*' +
                            '''fullscreenchange''\s*,\s*' +
                            'handleFullscreenChange\s*,\s*false\s*\)\s*;\s*' +
                            'documentRef\.addEventListener\(\s*' +
                            '''webkitfullscreenchange''\s*,\s*' +
                            'handleFullscreenChange\s*,\s*false\s*\)\s*;'
                        $b261FullscreenInstallerPattern =
                            '(?m)^\s*installYouTubeFullscreenStateSync\(\);\s*$'
                        $b261ForbiddenDirectPublishListenerPattern =
                            '(?s)documentRef\.addEventListener\(\s*' +
                            '''(?:webkit)?fullscreenchange''\s*,\s*publish\b'
                        if ([regex]::Matches(
                                $integrationText,
                                $b261RealFullscreenElementPattern).Count -ne 1 -or
                                [regex]::Matches(
                                    $integrationText,
                                    $b261FullscreenExitPattern).Count -ne 1 -or
                                [regex]::Matches(
                                    $integrationText,
                                    $b261FullscreenWiringPattern).Count -ne 1 -or
                                [regex]::Matches(
                                    $integrationText,
                                    $b261FullscreenInstallerPattern).Count -ne 1 -or
                                [regex]::Matches(
                                    $integrationText,
                                    $b261ForbiddenDirectPublishListenerPattern).Count -ne 0) {
                            throw (
                                'B261 YouTube fullscreen state sync must keep ' +
                                'the exact real-element getter, deferred guarded ' +
                                'exit cleanup, handler wiring, and one installer'
                            )
                        }
                    }
                }
            } elseif ($ExpectedBuildId -ge 258) {
                $expectedB202YouTubeGeometryTokens += @(
                    "'padding-bottom:0!important;transform:none!important;}' +",
                    'BB10_YOUTUBE_NATIVE_VIDEO_CONTROLS_B258_R1',
                    'function installYouTubeNativeVideoControls() {',
                    "policy: 'webcore-html-video-native-controls-b258'",
                    'function ensureNativeControls(video) {',
                    'video.controls = true;',
                    "video.setAttribute('controls', '');",
                    "attributeFilter: ['controls']",
                    "'webcore-html-video-native-controls-b258';",
                    'installYouTubeNativeVideoControls();'
                )
            } elseif ($ExpectedBuildId -ge 257) {
                $expectedB202YouTubeGeometryTokens += @(
                    "'padding-bottom:0!important;transform:none!important;}' +",
                    'BB10_YOUTUBE_PLAYER_API_CONTROLS_B257_R1',
                    'function installYouTubeCompatibilityControls() {',
                    "policy: 'youtube-player-api-dom-controls-b257'",
                    'function playerApi() {',
                    "typeof player.playVideo === 'function'",
                    'player.playVideo();',
                    'player.pauseVideo();',
                    'player.seekTo(ratio * duration, true);',
                    "root.id = '__bb10_youtube_compat_controls';",
                    "bottom.className = 'bb10-bottom';",
                    "progress.className = 'bb10-progress';",
                    'bindControlTap(centerButton, togglePlayback, false);',
                    "'youtube-player-api-dom-controls-b257';",
                    'installYouTubeCompatibilityControls();'
                )
            } elseif ($ExpectedBuildId -ge 256) {
                $expectedB202YouTubeGeometryTokens += @(
                    "'padding-bottom:0!important;transform:none!important;}' +",
                    'BB10_YOUTUBE_COMPAT_CONTROLS_B256_R1',
                    'function installYouTubeCompatibilityControls() {',
                    "policy: 'native-video-dom-controls-b256'",
                    "root.id = '__bb10_youtube_compat_controls';",
                    "bottom.className = 'bb10-bottom';",
                    "progress.className = 'bb10-progress';",
                    'bindControlTap(centerButton, togglePlayback, false);',
                    'try { video.currentTime = ratio * duration; }',
                    "'native-video-dom-controls-b256';",
                    'installYouTubeCompatibilityControls();'
                )
            } else {
                $expectedB202YouTubeGeometryTokens +=
                    "'padding-bottom:0!important;transform:none!important;}' +"
            }
        } elseif ($ExpectedBuildId -ge 254) {
            $expectedB202YouTubeGeometryTokens += @(
                'BB10_YOUTUBE_PLAYER_FLOW_HEIGHT_B254_R1',
                "'visible-player-slot-native-underlay-e26-r4-player-flow';",
                "'#player-container-id #player{' +",
                "'position:relative!important;inset:auto!important;' +",
                "'width:100%!important;height:auto!important;' +"
            )
        } else {
            $expectedB202YouTubeGeometryTokens += @(
                "'visible-player-slot-native-underlay-e26-r3-safe-paint';"
            )
        }
        foreach ($forbiddenB237Style in @(
            'visible-player-slot-native-underlay-e26-r2-flatten',
            'isolation:auto!important;contain:none!important;',
            'opacity:0!important;visibility:hidden!important;'
        )) {
            if ($integrationText.IndexOf(
                    $forbiddenB237Style,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "Packaged B238 integration retains unsafe B237 YouTube style: $forbiddenB237Style"
            }
        }
        if ($ExpectedBuildId -ge 254 -and
                $integrationText.IndexOf(
                    'visible-player-slot-native-underlay-e26-r3-safe-paint',
                    [StringComparison]::Ordinal) -ge 0) {
            throw 'Packaged B254+ retains the zero-height B253 YouTube player policy'
        }
        if ($ExpectedBuildId -ge 255 -and
                $integrationText.IndexOf(
                    'visible-player-slot-native-underlay-e26-r4-player-flow',
                    [StringComparison]::Ordinal) -ge 0) {
            throw 'Packaged B255 retains the misplaced B254 YouTube player-flow policy'
        }
        if ($ExpectedBuildId -ge 256) {
            foreach ($forbiddenB256MediaOverride in @(
                'HTMLMediaElement.prototype.play =',
                'HTMLMediaElement.prototype.pause =',
                'HTMLMediaElement.prototype.currentTime ='
            )) {
                if ($integrationText.IndexOf(
                        $forbiddenB256MediaOverride,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "Packaged B256 controls replace an HTMLMediaElement API: $forbiddenB256MediaOverride"
                }
            }
        }
        if ($ExpectedBuildId -ge 259) {
            foreach ($forbiddenB259ControlToken in @(
                'BB10_YOUTUBE_COMPAT_CONTROLS_B256_R1',
                'BB10_YOUTUBE_PLAYER_API_CONTROLS_B257_R1',
                'BB10_YOUTUBE_NATIVE_VIDEO_CONTROLS_B258_R1',
                "'native-video-dom-controls-b256'",
                "'youtube-player-api-dom-controls-b257'",
                "'webcore-html-video-native-controls-b258'",
                '__bb10_youtube_compat_controls',
                '__bb10YouTubeNativeVideoControls',
                'installYouTubeCompatibilityControls()',
                'installYouTubeNativeVideoControls()',
                'BB10_YOUTUBE_FALLBACK_OVERLAY_B259_R4',
                "'display:none!important;visibility:hidden!important;' +",
                'player.playVideo();',
                'player.pauseVideo();',
                'player.seekTo(',
                'video.play()',
                'video.pause()',
                'video.currentTime =')) {
                if ($integrationText.IndexOf(
                        $forbiddenB259ControlToken,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "Packaged B259 retains a superseded control implementation or playback API call: $forbiddenB259ControlToken"
                }
            }
        } elseif ($ExpectedBuildId -ge 258) {
            foreach ($forbiddenB258CustomControlsToken in @(
                'BB10_YOUTUBE_COMPAT_CONTROLS_B256_R1',
                'BB10_YOUTUBE_PLAYER_API_CONTROLS_B257_R1',
                "'native-video-dom-controls-b256'",
                "'youtube-player-api-dom-controls-b257'",
                '__bb10_youtube_compat_controls',
                'installYouTubeCompatibilityControls()',
                'player.playVideo();',
                'player.pauseVideo();',
                'player.seekTo(',
                'video.play()',
                'video.pause()',
                'video.currentTime =')) {
                if ($integrationText.IndexOf(
                        $forbiddenB258CustomControlsToken,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "Packaged B258 retains a custom playback control or API call: $forbiddenB258CustomControlsToken"
                }
            }
        } elseif ($ExpectedBuildId -ge 257) {
            foreach ($staleB256ControlsToken in @(
                'BB10_YOUTUBE_COMPAT_CONTROLS_B256_R1',
                "'native-video-dom-controls-b256'")) {
                if ($integrationText.IndexOf(
                        $staleB256ControlsToken,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "Packaged B257 retains stale B256 controls: $staleB256ControlsToken"
                }
            }
        }
    } elseif ($ExpectedBuildId -ge 237) {
        $expectedB202YouTubeGeometryTokens += @(
            "'visible-player-slot-native-underlay-e26-r2-flatten';",
            '#movie_player.playing-mode .ytp-cued-thumbnail-overlay',
            'object-fit:contain!important;'
        )
    } elseif ($ExpectedBuildId -ge 235) {
        $expectedB202YouTubeGeometryTokens += @(
            "'visible-player-slot-native-underlay-e26-r1';",
            'object-fit:contain!important;'
        )
    } elseif ($ExpectedBuildId -ge 203 -or
            $BarRel -match 'B202-.*R5-') {
        $expectedB202YouTubeGeometryTokens += @(
            "'visible-player-slot-native-plane-v3';",
            'object-fit:contain!important;'
        )
    } elseif ($BarRel -match 'B202-.*R4-') {
        $expectedB202YouTubeGeometryTokens += @(
            "'visible-player-slot-holepunch-v2';",
            'object-fit:contain!important;'
        )
    } else {
        $expectedB202YouTubeGeometryTokens +=
            "nativeState.youtubeGeometryPolicy = 'visible-player-slot';"
    }
    foreach ($expectedB202YouTubeGeometryToken in
            $expectedB202YouTubeGeometryTokens) {
        if ($integrationText.IndexOf(
                $expectedB202YouTubeGeometryToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw "Packaged B202 integration is missing the YouTube native-media geometry token: $expectedB202YouTubeGeometryToken"
        }
    }
    }
}
if ($ExpectedBuildId -ge 203) {
    foreach ($expectedE10IntegrationToken in @(
        'if (window.__bb10GStreamerDOMMedia === true)',
        'Do not disable MSE, rewrite video geometry, replace media methods,',
        'or add controls: the page and WebCore retain full ownership.'
    )) {
        if ($integrationText.IndexOf(
                $expectedE10IntegrationToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw "Packaged B203 integration is missing the E10 pass-through token: $expectedE10IntegrationToken"
        }
    }
}
$inputBridgeText = [IO.File]::ReadAllText(
    (Join-Path $staging 'assets\input-bridge.js'))
$chromeText = [IO.File]::ReadAllText(
    (Join-Path $staging 'assets\chrome-view.html'))
$scrollV10Manifest = Join-Path $staging `
    'lib\build-provenance\SCROLL_PRIORITY_V10_BUILD_MANIFEST.txt'
if (-not (Test-Path $scrollV10Manifest)) {
    throw 'Packaged runtime must include the scroll-priority V10 provenance manifest'
}
if (-not (Select-String -Path $scrollV10Manifest -SimpleMatch `
        'scroll_commit=position-and-bounds-origin-overlay-only' -Quiet)) {
    throw 'Packaged scroll-priority V10 manifest is invalid'
}
$activeScrollPointer = Join-Path $staging `
    'lib\build-provenance\ACTIVE_SCROLL_PRIORITY_PROFILE.txt'
if (-not (Test-Path $activeScrollPointer)) {
    throw 'Packaged runtime must include the active scroll-priority pointer'
}
$activeScrollPointerLines = @(Get-Content $activeScrollPointer)
if ($activeScrollPointerLines.Count -ne 5) {
    throw 'Active scroll-priority pointer must contain exactly five fields'
}
function Get-ActiveScrollPointerValue {
    param([string]$Key)
    $pointerMatches = @($activeScrollPointerLines | Where-Object {
        $_ -match "^$([regex]::Escape($Key))=(\S+)\s*$"
    })
    if ($pointerMatches.Count -ne 1) {
        throw "Active scroll-priority pointer must define $Key exactly once"
    }
    return ([regex]::Match($pointerMatches[0],
        '^[^=]+=(\S+)\s*$')).Groups[1].Value
}
$activeScrollVersion = Get-ActiveScrollPointerValue 'version'
$activeScrollProfile = Get-ActiveScrollPointerValue 'profile'
$activeScrollManifestName = Get-ActiveScrollPointerValue 'manifest'
$activeScrollSourceHashManifestName = `
    Get-ActiveScrollPointerValue 'source_hash_manifest'
$activeScrollStagedHashManifestName = `
    Get-ActiveScrollPointerValue 'staged_hash_manifest'
if ($activeScrollVersion -notin @('11', '12')) {
    throw "Unsupported active scroll-priority version: $activeScrollVersion"
}
$activeScrollExpectedProfile = if ($activeScrollVersion -eq '12') {
    'bb10browser-2444-scroll-priority-v12'
} else {
    'bb10browser-2444-scroll-priority-v11'
}
$activeScrollExpectedManifestName =
    "SCROLL_PRIORITY_V$($activeScrollVersion)_BUILD_MANIFEST.txt"
$activeScrollExpectedSourceHashManifestName =
    "scroll-priority-v$($activeScrollVersion)-sha256.txt"
$activeScrollExpectedStagedHashManifestName =
    "scroll-priority-v$($activeScrollVersion)-staged-sha256.txt"
if ($activeScrollProfile -cne $activeScrollExpectedProfile -or
        $activeScrollManifestName -cne $activeScrollExpectedManifestName -or
        $activeScrollSourceHashManifestName -cne
            $activeScrollExpectedSourceHashManifestName -or
        $activeScrollStagedHashManifestName -cne
            $activeScrollExpectedStagedHashManifestName) {
    throw 'Active scroll-priority pointer is internally inconsistent'
}
if ($RequireScrollPriorityV12 -and $activeScrollVersion -ne '12') {
    throw 'Required scroll-priority V12 package selected a different profile'
}
if (-not $RequireScrollPriorityV12 -and $activeScrollVersion -eq '12') {
    throw 'V12 package requires the explicit -RequireScrollPriorityV12 switch'
}
$activeScrollManifest = Join-Path $staging `
    "lib\build-provenance\$activeScrollManifestName"
$activeScrollSourceHashManifest = Join-Path $staging `
    "lib\build-provenance\$activeScrollSourceHashManifestName"
$activeScrollStagedHashManifest = Join-Path $staging `
    "lib\build-provenance\$activeScrollStagedHashManifestName"
foreach ($activeScrollEvidence in @(
    'ACTIVE_SCROLL_PRIORITY_PROFILE.txt',
    $activeScrollManifestName,
    $activeScrollSourceHashManifestName,
    $activeScrollStagedHashManifestName
)) {
    if ($manifestText -notmatch
            "native/lib/build-provenance/$([regex]::Escape($activeScrollEvidence))") {
        throw "BAR active scroll-priority evidence is missing: $activeScrollEvidence"
    }
}
foreach ($requiredActiveProvenance in @(
    $activeScrollManifest,
    $activeScrollSourceHashManifest,
    $activeScrollStagedHashManifest
)) {
    if (-not (Test-Path $requiredActiveProvenance)) {
        throw "Required active scroll-priority provenance is missing: $requiredActiveProvenance"
    }
}
$activeScrollManifestText = [IO.File]::ReadAllText($activeScrollManifest)
if ($activeScrollManifestText -notmatch
        "(?m)^profile=$([regex]::Escape($activeScrollProfile))\s*$") {
    throw 'Active scroll-priority build manifest profile is invalid'
}
$activeScrollHashLines = @(Get-Content $activeScrollSourceHashManifest)
$activeScrollInvalidHashLines = @($activeScrollHashLines | Where-Object {
    $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
})
if ($activeScrollInvalidHashLines.Count -gt 0) {
    throw 'Active scroll-priority SHA256 manifest is malformed'
}
if ($activeScrollVersion -eq '11') {
    if ($activeScrollHashLines.Count -lt 7 -or
            $activeScrollManifestText -notmatch
                '(?m)^motion_source=eligible-scrolling-thread-overlay-timestamp\s*$' -or
            $activeScrollManifestText -notmatch
                '(?m)^texture_budget_range_mb=64\.\.256\s*$') {
        throw 'Active V11 scroll-priority provenance is incomplete'
    }
} else {
    foreach ($v12ManifestGate in @(
        'parent=bb10browser-2444-scroll-priority-v11-r2',
        'source_marker_count=14',
        'direct_raster=hard-zero',
        'native_kinetic_state=explicit-atomic-v1',
        'native_kinetic_tuning=runtime-capture-gain-friction-clamp',
        'kinetic_raster=visible-only-1-tile-slow32-fast64',
        'painting_outstanding=bounded-default-worker-count',
        'idle_raster=default-2-configurable-2..4',
        'idle_upload=default-2-configurable-2..4',
        'idle_prepaint=load-ready-6-10-20',
        'offscreen_tile_creation=one-per-store-per-50ms',
        'paint_rejection_retry_ms=50',
        'prepaint_tiers_ms=2000-6000',
        'unrendered_pixels=white',
        'undefined_atomic=forbidden',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($activeScrollManifestText -notmatch
                "(?m)^$([regex]::Escape($v12ManifestGate))\s*$") {
            throw "Active V12 manifest gate is missing: $v12ManifestGate"
        }
    }
    $sourceMarkerCountMatches = [regex]::Matches($activeScrollManifestText,
        '(?m)^source_marker_count=([1-9][0-9]*)\s*$')
    if ($sourceMarkerCountMatches.Count -ne 1) {
        throw 'Active V12 manifest must define one valid source_marker_count'
    }
    $sourceMarkerCount = [int]$sourceMarkerCountMatches[0].Groups[1].Value
    if ($activeScrollHashLines.Count -ne ($sourceMarkerCount + 1)) {
        throw 'Active V12 source hash count does not match source_marker_count plus the engine DSO'
    }
    foreach ($v11LineageName in @(
        'SCROLL_PRIORITY_V11_BUILD_MANIFEST.txt',
        'scroll-priority-v11-sha256.txt'
    )) {
        $v11LineagePath = Join-Path $staging `
            "lib\build-provenance\$v11LineageName"
        if (-not (Test-Path $v11LineagePath) -or
                $manifestText -notmatch
                    "native/lib/build-provenance/$([regex]::Escape($v11LineageName))") {
            throw "V12 package is missing inherited V11 lineage: $v11LineageName"
        }
    }
    $v11StagedLineage = Join-Path $staging `
        'lib\build-provenance\scroll-priority-v11-staged-sha256.txt'
    if ((Test-Path $v11StagedLineage) -or
            $manifestText -match
                'native/lib/build-provenance/scroll-priority-v11-staged-sha256\.txt') {
        throw 'V12 package must not create or inherit a V11 staged DSO hash'
    }
}
$activeScrollEngineHashLine = @($activeScrollHashLines | Where-Object {
    $_ -match '^[0-9a-fA-F]{64}\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
})
if ($activeScrollEngineHashLine.Count -ne 1) {
    throw 'Active scroll-priority SHA256 manifest must identify exactly one source engine DSO'
}
$activeScrollSourceEngineSha256 = `
    ([regex]::Match($activeScrollEngineHashLine[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
$activeScrollManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 $activeScrollManifest).Hash.ToLowerInvariant()
$activeScrollSourceHashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 `
        $activeScrollSourceHashManifest).Hash.ToLowerInvariant()
$activeScrollStagedHashLines = @(Get-Content $activeScrollStagedHashManifest)
$activeScrollStagedHashMatch = if ($activeScrollStagedHashLines.Count -eq 1) {
    [regex]::Match($activeScrollStagedHashLines[0],
        '^([0-9a-fA-F]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\s*$')
} else {
    $null
}
if (-not $activeScrollStagedHashMatch -or
        -not $activeScrollStagedHashMatch.Success) {
    throw 'Active scroll-priority staged SHA256 manifest is malformed'
}
$recordedStagedWebKitSha256 = `
    $activeScrollStagedHashMatch.Groups[1].Value.ToLowerInvariant()
$stagedWebKit = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
$actualStagedWebKitSha256 = `
    (Get-FileHash -Algorithm SHA256 $stagedWebKit).Hash.ToLowerInvariant()
if ($actualStagedWebKitSha256 -cne $recordedStagedWebKitSha256) {
    throw "Staged WebKit SHA256 mismatch: actual=$actualStagedWebKitSha256 recorded=$recordedStagedWebKitSha256"
}
$activeScrollStagedHashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 `
        $activeScrollStagedHashManifest).Hash.ToLowerInvariant()
$qnxInteractiveV13ManifestName = 'SCROLL_PRIORITY_V13_BUILD_MANIFEST.txt'
$qnxInteractiveV13HashName = 'scroll-priority-v13-sha256.txt'
$qnxInteractiveV13Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxInteractiveV13ManifestName"
$qnxInteractiveV13Hash = Join-Path $staging `
    "lib\build-provenance\$qnxInteractiveV13HashName"
if ($RequireQnxInteractiveQoSV13) {
    foreach ($requiredV13Evidence in @(
        $qnxInteractiveV13Manifest,
        $qnxInteractiveV13Hash
    )) {
        if (-not (Test-Path $requiredV13Evidence)) {
            throw "Required QNX interactive QoS V13 evidence is missing: $requiredV13Evidence"
        }
    }
    $qnxInteractiveV13ManifestText = `
        [IO.File]::ReadAllText($qnxInteractiveV13Manifest)
    foreach ($v13Gate in @(
        'profile=bb10browser-2444-scroll-priority-v13',
        'parent=bb10browser-2444-scroll-priority-v12-r3',
        'source_marker_count=2',
        'qnx_userinteractive=priority-11-fifo-default',
        'event_dispatcher=userinteractive',
        'scrolling_thread=userinteractive',
        'threaded_compositor=userinteractive-qnx',
        'painting_threads=normal-priority',
        'failure_mode=nonfatal-inherited-policy',
        'runtime_rollback=BB10_WPE_QNX_INTERACTIVE_QOS-0'
    )) {
        if ($qnxInteractiveV13ManifestText -notmatch
                "(?m)^$([regex]::Escape($v13Gate))\s*$") {
            throw "Required QNX interactive QoS V13 gate is missing: $v13Gate"
        }
    }
    $qnxInteractiveV13HashLines = @(Get-Content $qnxInteractiveV13Hash)
    if ($qnxInteractiveV13HashLines.Count -ne 3 -or
            @($qnxInteractiveV13HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX interactive QoS V13 source SHA256 manifest is malformed'
    }
    $qnxInteractiveV13EngineRows = @($qnxInteractiveV13HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxInteractiveV13EngineRows.Count -ne 1) {
        throw 'QNX interactive QoS V13 SHA256 manifest must identify one engine DSO'
    }
    $qnxInteractiveV13EngineSha256 = ([regex]::Match(
        $qnxInteractiveV13EngineRows[0], '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($qnxInteractiveV13EngineSha256 -cne $activeScrollSourceEngineSha256) {
        throw 'QNX interactive QoS V13 and active V12 provenance identify different engine DSOs'
    }
    $qnxInteractiveV13ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $qnxInteractiveV13Manifest).Hash.ToLowerInvariant()
    $qnxInteractiveV13HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $qnxInteractiveV13Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxInteractiveV13Manifest) -or
            (Test-Path $qnxInteractiveV13Hash)) {
        throw 'QNX interactive QoS V13 evidence requires the explicit audit switch'
    }
    $qnxInteractiveV13EngineSha256 = ''
    $qnxInteractiveV13ManifestSha256 = ''
    $qnxInteractiveV13HashSha256 = ''
}
$kineticRecoveryV14ManifestName = 'SCROLL_PRIORITY_V14_BUILD_MANIFEST.txt'
$kineticRecoveryV14HashName = 'scroll-priority-v14-sha256.txt'
$kineticRecoveryV14Manifest = Join-Path $staging `
    "lib\build-provenance\$kineticRecoveryV14ManifestName"
$kineticRecoveryV14Hash = Join-Path $staging `
    "lib\build-provenance\$kineticRecoveryV14HashName"
if ($RequireKineticRecoveryV14) {
    foreach ($requiredV14Evidence in @(
        $kineticRecoveryV14Manifest,
        $kineticRecoveryV14Hash
    )) {
        if (-not (Test-Path $requiredV14Evidence)) {
            throw "Required kinetic recovery V14 evidence is missing: $requiredV14Evidence"
        }
    }
    $kineticRecoveryV14ManifestText = `
        [IO.File]::ReadAllText($kineticRecoveryV14Manifest)
    foreach ($v14Gate in @(
        'profile=bb10browser-2444-scroll-priority-v14',
        'parent=bb10browser-2444-scroll-priority-v13-r1',
        'source_marker_count=3',
        'native_kinetic_watchdog=default-4000ms-runtime-2000..12000',
        'native_kinetic_lease=default-5000ms-runtime-2500..15000',
        'qnx_display_refresh=active-animation-single-display-fallback',
        'normal_kinetic_curve=unchanged',
        'undefined_atomic=forbidden-32bit-only',
        'public_abi=must-match-parent'
    )) {
        if ($kineticRecoveryV14ManifestText -notmatch
                "(?m)^$([regex]::Escape($v14Gate))\s*$") {
            throw "Required kinetic recovery V14 gate is missing: $v14Gate"
        }
    }
    $kineticRecoveryV14HashLines = @(Get-Content $kineticRecoveryV14Hash)
    if ($kineticRecoveryV14HashLines.Count -ne 4 -or
            @($kineticRecoveryV14HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Kinetic recovery V14 source SHA256 manifest is malformed'
    }
    $kineticRecoveryV14EngineRows = @($kineticRecoveryV14HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($kineticRecoveryV14EngineRows.Count -ne 1) {
        throw 'Kinetic recovery V14 SHA256 manifest must identify one engine DSO'
    }
    $kineticRecoveryV14EngineSha256 = ([regex]::Match(
        $kineticRecoveryV14EngineRows[0], '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($kineticRecoveryV14EngineSha256 -cne $activeScrollSourceEngineSha256 -or
            $kineticRecoveryV14EngineSha256 -cne $qnxInteractiveV13EngineSha256) {
        throw 'V14, V13 and active V12 provenance identify different engine DSOs'
    }
    $kineticRecoveryV14ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $kineticRecoveryV14Manifest).Hash.ToLowerInvariant()
    $kineticRecoveryV14HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $kineticRecoveryV14Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $kineticRecoveryV14Manifest) -or
            (Test-Path $kineticRecoveryV14Hash)) {
        throw 'Kinetic recovery V14 evidence requires the explicit audit switch'
    }
    $kineticRecoveryV14EngineSha256 = ''
    $kineticRecoveryV14ManifestSha256 = ''
    $kineticRecoveryV14HashSha256 = ''
}
$idleCompositorV15ManifestName = 'SCROLL_PRIORITY_V15_BUILD_MANIFEST.txt'
$idleCompositorV15HashName = 'scroll-priority-v15-sha256.txt'
$idleCompositorV15Manifest = Join-Path $staging `
    "lib\build-provenance\$idleCompositorV15ManifestName"
$idleCompositorV15Hash = Join-Path $staging `
    "lib\build-provenance\$idleCompositorV15HashName"
if ($RequireIdleCompositorV15) {
    foreach ($requiredV15Evidence in @(
        $idleCompositorV15Manifest,
        $idleCompositorV15Hash
    )) {
        if (-not (Test-Path $requiredV15Evidence)) {
            throw "Required idle compositor V15 evidence is missing: $requiredV15Evidence"
        }
        $requiredV15EvidenceName = Split-Path $requiredV15Evidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredV15EvidenceName))") {
            throw "BAR idle compositor V15 evidence is missing: $requiredV15EvidenceName"
        }
    }
    $idleCompositorV15ManifestText = `
        [IO.File]::ReadAllText($idleCompositorV15Manifest)
    foreach ($v15Gate in @(
        'profile=bb10browser-2444-scroll-priority-v15',
        'parent=bb10browser-2444-scroll-priority-v14-r1',
        'source_marker_count=6',
        'pending_upload_progress=immediate-next-pass',
        'pending_upload_completion=queue-front-buffer-to-compositor-schedule-v3',
        'pending_upload_watchdog=single-1000ms-per-stall-epoch',
        'idle_animation=default-33ms-runtime-0-or-16..100',
        'loading_direct_kinetic=unthrottled-16ms-path',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($idleCompositorV15ManifestText -notmatch
                "(?m)^$([regex]::Escape($v15Gate))\s*$") {
            throw "Required idle compositor V15 gate is missing: $v15Gate"
        }
    }
    $idleCompositorV15HashLines = @(Get-Content $idleCompositorV15Hash)
    if ($idleCompositorV15HashLines.Count -ne 7 -or
            @($idleCompositorV15HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Idle compositor V15 source SHA256 manifest is malformed'
    }
    $idleCompositorV15EngineRows = @($idleCompositorV15HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($idleCompositorV15EngineRows.Count -ne 1) {
        throw 'Idle compositor V15 SHA256 manifest must identify one engine DSO'
    }
    $idleCompositorV15EngineSha256 = ([regex]::Match(
        $idleCompositorV15EngineRows[0], '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($idleCompositorV15EngineSha256 -cne $activeScrollSourceEngineSha256 -or
            $idleCompositorV15EngineSha256 -cne $kineticRecoveryV14EngineSha256) {
        throw 'V15, V14 and active V12 provenance identify different source engine DSOs'
    }
    $idleCompositorV15ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $idleCompositorV15Manifest).Hash.ToLowerInvariant()
    $idleCompositorV15HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $idleCompositorV15Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $idleCompositorV15Manifest) -or
            (Test-Path $idleCompositorV15Hash)) {
        throw 'Idle compositor V15 evidence requires the explicit audit switch'
    }
    $idleCompositorV15EngineSha256 = ''
    $idleCompositorV15ManifestSha256 = ''
    $idleCompositorV15HashSha256 = ''
}
$kineticProgressV16ManifestName = 'SCROLL_PRIORITY_V16_BUILD_MANIFEST.txt'
$kineticProgressV16HashName = 'scroll-priority-v16-sha256.txt'
$kineticProgressV16Manifest = Join-Path $staging `
    "lib\build-provenance\$kineticProgressV16ManifestName"
$kineticProgressV16Hash = Join-Path $staging `
    "lib\build-provenance\$kineticProgressV16HashName"
if ($RequireKineticProgressV16) {
    foreach ($requiredV16Evidence in @(
        $kineticProgressV16Manifest,
        $kineticProgressV16Hash
    )) {
        if (-not (Test-Path $requiredV16Evidence)) {
            throw "Required kinetic progress V16 evidence is missing: $requiredV16Evidence"
        }
        $requiredV16EvidenceName = Split-Path $requiredV16Evidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredV16EvidenceName))") {
            throw "BAR kinetic progress V16 evidence is missing: $requiredV16EvidenceName"
        }
    }
    $kineticProgressV16ManifestText = `
        [IO.File]::ReadAllText($kineticProgressV16Manifest)
    foreach ($v16Gate in @(
        'profile=bb10browser-2444-scroll-priority-v16',
        'parent=bb10browser-2444-scroll-priority-v15-r2',
        'source_marker_count=3',
        'scroll_animation_fallback=qnx-scrolling-thread-16ms',
        'normal_refresh_guard=12ms',
        'fallback_lifetime=active-animation-only',
        'kinetic_history=reject-nonmonotonic-before-division',
        'normal_kinetic_curve=unchanged',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($kineticProgressV16ManifestText -notmatch
                "(?m)^$([regex]::Escape($v16Gate))\s*$") {
            throw "Required kinetic progress V16 gate is missing: $v16Gate"
        }
    }
    $kineticProgressV16HashLines = @(Get-Content $kineticProgressV16Hash)
    if ($kineticProgressV16HashLines.Count -ne 4 -or
            @($kineticProgressV16HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Kinetic progress V16 source SHA256 manifest is malformed'
    }
    $kineticProgressV16EngineRows = @($kineticProgressV16HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($kineticProgressV16EngineRows.Count -ne 1) {
        throw 'Kinetic progress V16 SHA256 manifest must identify one engine DSO'
    }
    $kineticProgressV16EngineSha256 = ([regex]::Match(
        $kineticProgressV16EngineRows[0], '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($kineticProgressV16EngineSha256 -cne $activeScrollSourceEngineSha256 -or
            $kineticProgressV16EngineSha256 -cne $idleCompositorV15EngineSha256) {
        throw 'V16, V15 and active V12 provenance identify different source engine DSOs'
    }
    $kineticProgressV16ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $kineticProgressV16Manifest).Hash.ToLowerInvariant()
    $kineticProgressV16HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $kineticProgressV16Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $kineticProgressV16Manifest) -or
            (Test-Path $kineticProgressV16Hash)) {
        throw 'Kinetic progress V16 evidence requires the explicit audit switch'
    }
    $kineticProgressV16EngineSha256 = ''
    $kineticProgressV16ManifestSha256 = ''
    $kineticProgressV16HashSha256 = ''
}
$inputPriorityV17ManifestName = 'SCROLL_PRIORITY_V17_BUILD_MANIFEST.txt'
$inputPriorityV17HashName = 'scroll-priority-v17-sha256.txt'
$inputPriorityV17Manifest = Join-Path $staging `
    "lib\build-provenance\$inputPriorityV17ManifestName"
$inputPriorityV17Hash = Join-Path $staging `
    "lib\build-provenance\$inputPriorityV17HashName"
if ($RequireInputPriorityV17) {
    foreach ($requiredV17Evidence in @(
        $inputPriorityV17Manifest,
        $inputPriorityV17Hash
    )) {
        if (-not (Test-Path $requiredV17Evidence)) {
            throw "Required input priority V17 evidence is missing: $requiredV17Evidence"
        }
        $requiredV17EvidenceName = Split-Path $requiredV17Evidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredV17EvidenceName))") {
            throw "BAR input priority V17 evidence is missing: $requiredV17EvidenceName"
        }
    }
    $inputPriorityV17ManifestText = `
        [IO.File]::ReadAllText($inputPriorityV17Manifest)
    foreach ($v17Gate in @(
        'profile=bb10browser-2444-scroll-priority-v17',
        'parent=bb10browser-2444-kinetic-progress-v16-r1',
        'source_marker_count=2',
        'page_animation=default-33ms-runtime-0-or-16..100',
        'input_scroll_compositor=unchanged-16ms-independent',
        'loading_direct_kinetic_page_animation=timer-paced',
        'kinetic_duplicate_tick=no-progress-stop-min-8ms',
        'synchronous_scrolling_reasons=unchanged',
        'surface_geometry=unchanged-720x720',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($inputPriorityV17ManifestText -notmatch
                "(?m)^$([regex]::Escape($v17Gate))\s*$") {
            throw "Required input priority V17 gate is missing: $v17Gate"
        }
    }
    $inputPriorityV17HashLines = @(Get-Content $inputPriorityV17Hash)
    if ($inputPriorityV17HashLines.Count -ne 3 -or
            @($inputPriorityV17HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Input priority V17 source SHA256 manifest is malformed'
    }
    $inputPriorityV17EngineRows = @($inputPriorityV17HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($inputPriorityV17EngineRows.Count -ne 1) {
        throw 'Input priority V17 SHA256 manifest must identify one engine DSO'
    }
    $inputPriorityV17EngineSha256 = ([regex]::Match(
        $inputPriorityV17EngineRows[0], '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($inputPriorityV17EngineSha256 -cne $activeScrollSourceEngineSha256 -or
            $inputPriorityV17EngineSha256 -cne
                $kineticProgressV16EngineSha256) {
        throw 'V17, V16 and active V12 provenance identify different source engine DSOs'
    }
    $inputPriorityV17ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputPriorityV17Manifest).Hash.ToLowerInvariant()
    $inputPriorityV17HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputPriorityV17Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $inputPriorityV17Manifest) -or
            (Test-Path $inputPriorityV17Hash)) {
        throw 'Input priority V17 evidence requires the explicit audit switch'
    }
    $inputPriorityV17EngineSha256 = ''
    $inputPriorityV17ManifestSha256 = ''
    $inputPriorityV17HashSha256 = ''
}
$motionIsolationV18ManifestName = 'SCROLL_PRIORITY_V18_BUILD_MANIFEST.txt'
$motionIsolationV18HashName = 'scroll-priority-v18-sha256.txt'
$motionIsolationV18Manifest = Join-Path $staging `
    "lib\build-provenance\$motionIsolationV18ManifestName"
$motionIsolationV18Hash = Join-Path $staging `
    "lib\build-provenance\$motionIsolationV18HashName"
if ($RequireMotionIsolationV18) {
    foreach ($requiredV18Evidence in @(
        $motionIsolationV18Manifest,
        $motionIsolationV18Hash
    )) {
        if (-not (Test-Path $requiredV18Evidence)) {
            throw "Required motion isolation V18 evidence is missing: $requiredV18Evidence"
        }
        $requiredV18EvidenceName = Split-Path $requiredV18Evidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredV18EvidenceName))") {
            throw "BAR motion isolation V18 evidence is missing: $requiredV18EvidenceName"
        }
    }
    $motionIsolationV18ManifestText = `
        [IO.File]::ReadAllText($motionIsolationV18Manifest)
    foreach ($v18Gate in @(
        'profile=bb10browser-2444-scroll-priority-v18',
        'parent=bb10browser-2444-input-priority-v17-r1',
        'source_marker_count=2',
        'direct_raster=zero-retained-frame-only',
        'kinetic_raster=zero-retained-frame-only',
        'direct_upload=zero',
        'kinetic_upload=zero',
        'interaction_page_animation=default-100ms-runtime-0-or-16..100',
        'settling_page_animation=default-66ms-runtime-0-or-16..100',
        'loading_page_animation=inherit-v17-default-33ms',
        'input_scroll_compositor=unchanged-16ms-independent',
        'unrendered_motion_surface=retained-or-white',
        'synchronous_scrolling_reasons=unchanged',
        'surface_geometry=unchanged-720x720',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($motionIsolationV18ManifestText -notmatch
                "(?m)^$([regex]::Escape($v18Gate))\s*$") {
            throw "Required motion isolation V18 gate is missing: $v18Gate"
        }
    }
    $motionIsolationV18HashLines = @(Get-Content $motionIsolationV18Hash)
    if ($motionIsolationV18HashLines.Count -ne 3 -or
            @($motionIsolationV18HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Motion isolation V18 source SHA256 manifest is malformed'
    }
    $motionIsolationV18EngineRows = @($motionIsolationV18HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($motionIsolationV18EngineRows.Count -ne 1) {
        throw 'Motion isolation V18 SHA256 manifest must identify one engine DSO'
    }
    $motionIsolationV18EngineSha256 = ([regex]::Match(
        $motionIsolationV18EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($motionIsolationV18EngineSha256 -cne
            $activeScrollSourceEngineSha256 -or
            $motionIsolationV18EngineSha256 -cne
                $inputPriorityV17EngineSha256) {
        throw 'V18, V17 and active V12 provenance identify different source engine DSOs'
    }
    $motionIsolationV18ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $motionIsolationV18Manifest).Hash.ToLowerInvariant()
    $motionIsolationV18HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $motionIsolationV18Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $motionIsolationV18Manifest) -or
            (Test-Path $motionIsolationV18Hash)) {
        throw 'Motion isolation V18 evidence requires the explicit audit switch'
    }
    $motionIsolationV18EngineSha256 = ''
    $motionIsolationV18ManifestSha256 = ''
    $motionIsolationV18HashSha256 = ''
}
$scrollQueueV19ManifestName = 'SCROLL_QUEUE_V19_BUILD_MANIFEST.txt'
$scrollQueueV19HashName = 'scroll-queue-v19-sha256.txt'
$scrollQueueV19Manifest = Join-Path $staging `
    "lib\build-provenance\$scrollQueueV19ManifestName"
$scrollQueueV19Hash = Join-Path $staging `
    "lib\build-provenance\$scrollQueueV19HashName"
if ($RequireScrollQueueV19) {
    foreach ($requiredV19Evidence in @(
        $scrollQueueV19Manifest,
        $scrollQueueV19Hash
    )) {
        if (-not (Test-Path $requiredV19Evidence)) {
            throw "Required scroll queue V19 evidence is missing: $requiredV19Evidence"
        }
        $requiredV19EvidenceName = Split-Path $requiredV19Evidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredV19EvidenceName))") {
            throw "BAR scroll queue V19 evidence is missing: $requiredV19EvidenceName"
        }
    }
    $scrollQueueV19ManifestText = `
        [IO.File]::ReadAllText($scrollQueueV19Manifest)
    foreach ($v19Gate in @(
        'profile=bb10browser-2444-scroll-queue-v19',
        'parent=bb10browser-2444-scroll-priority-v18-r1',
        'source_marker_count=3',
        'display_refresh_queue=single-pending-latest-frame',
        'obsolete_display_refresh=coalesced',
        'event_dispatcher_map_lock=lookup-copy-only',
        'input_thread_qos=inherit-v13-userinteractive',
        'scroll_animation_fallback=inherit-v16-independent-16ms',
        'direct_raster_upload=inherit-v18-zero',
        'synchronous_scrolling_reasons=unchanged',
        'surface_geometry=unchanged-720x720',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($scrollQueueV19ManifestText -notmatch
                "(?m)^$([regex]::Escape($v19Gate))\s*$") {
            throw "Required scroll queue V19 gate is missing: $v19Gate"
        }
    }
    $scrollQueueV19HashLines = @(Get-Content $scrollQueueV19Hash)
    if ($scrollQueueV19HashLines.Count -ne 4 -or
            @($scrollQueueV19HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Scroll queue V19 source SHA256 manifest is malformed'
    }
    $scrollQueueV19EngineRows = @($scrollQueueV19HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($scrollQueueV19EngineRows.Count -ne 1) {
        throw 'Scroll queue V19 SHA256 manifest must identify one engine DSO'
    }
    $scrollQueueV19EngineSha256 = ([regex]::Match(
        $scrollQueueV19EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($scrollQueueV19EngineSha256 -cne
            $activeScrollSourceEngineSha256 -or
            $scrollQueueV19EngineSha256 -cne
                $motionIsolationV18EngineSha256) {
        throw 'V19, V18 and active V12 provenance identify different source engine DSOs'
    }
    $scrollQueueV19ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $scrollQueueV19Manifest).Hash.ToLowerInvariant()
    $scrollQueueV19HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $scrollQueueV19Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $scrollQueueV19Manifest) -or
            (Test-Path $scrollQueueV19Hash)) {
        throw 'Scroll queue V19 evidence requires the explicit audit switch'
    }
    $scrollQueueV19EngineSha256 = ''
    $scrollQueueV19ManifestSha256 = ''
    $scrollQueueV19HashSha256 = ''
}
$inputGateV20ManifestName = 'INPUT_GATE_V20_BUILD_MANIFEST.txt'
$inputGateV20HashName = 'input-gate-v20-sha256.txt'
$inputGateV20Manifest = Join-Path $staging `
    "lib\build-provenance\$inputGateV20ManifestName"
$inputGateV20Hash = Join-Path $staging `
    "lib\build-provenance\$inputGateV20HashName"
if ($RequireInputGateV20) {
    foreach ($requiredV20Evidence in @(
        $inputGateV20Manifest,
        $inputGateV20Hash
    )) {
        if (-not (Test-Path $requiredV20Evidence)) {
            throw "Required input gate V20 evidence is missing: $requiredV20Evidence"
        }
        $requiredV20EvidenceName = Split-Path $requiredV20Evidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredV20EvidenceName))") {
            throw "BAR input gate V20 evidence is missing: $requiredV20EvidenceName"
        }
    }
    $inputGateV20ManifestText = [IO.File]::ReadAllText(
        $inputGateV20Manifest)
    foreach ($v20Gate in @(
        'profile=bb10browser-2444-input-gate-v20',
        'parent=bb10browser-2444-scroll-queue-v19-r2',
        'source_marker_count=3',
        'physical_wheel_pending=atomic-count-before-fifo-dispatch',
        'queued_display_refresh=skip-while-physical-wheel-pending',
        'fallback_animation_tick=skip-while-physical-wheel-pending',
        'synchronous_scrolling_reasons=unchanged',
        'surface_geometry=unchanged-720x720',
        'needed_contract=must-match-parent',
        'public_abi=must-match-parent'
    )) {
        if ($inputGateV20ManifestText -notmatch
                "(?m)^$([regex]::Escape($v20Gate))\s*$") {
            throw "Required input gate V20 gate is missing: $v20Gate"
        }
    }
    $inputGateV20HashLines = @(Get-Content $inputGateV20Hash)
    if ($inputGateV20HashLines.Count -ne 4 -or
            @($inputGateV20HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Input gate V20 source SHA256 manifest is malformed'
    }
    $inputGateV20EngineRows = @($inputGateV20HashLines |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($inputGateV20EngineRows.Count -ne 1) {
        throw 'Input gate V20 SHA256 manifest must identify one engine DSO'
    }
    $inputGateV20EngineSha256 = ([regex]::Match(
        $inputGateV20EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($inputGateV20EngineSha256 -cne
            $activeScrollSourceEngineSha256 -or
            $inputGateV20EngineSha256 -cne
                $scrollQueueV19EngineSha256) {
        throw 'V20, V19 and active V12 provenance identify different engine DSOs'
    }
    $inputGateV20ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputGateV20Manifest).Hash.ToLowerInvariant()
    $inputGateV20HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputGateV20Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $inputGateV20Manifest) -or
            (Test-Path $inputGateV20Hash)) {
        throw 'Input gate V20 evidence requires the explicit audit switch'
    }
    $inputGateV20EngineSha256 = ''
    $inputGateV20ManifestSha256 = ''
    $inputGateV20HashSha256 = ''
}
$workerMicrotaskFairnessV1ManifestName = 'QNX_WORKER_MICROTASK_FAIRNESS_V1_BUILD_MANIFEST.txt'
$workerMicrotaskFairnessV1HashName = 'qnx-worker-microtask-fairness-v1-sha256.txt'
$workerMicrotaskFairnessV1Manifest = Join-Path $staging `
    "lib\build-provenance\$workerMicrotaskFairnessV1ManifestName"
$workerMicrotaskFairnessV1Hash = Join-Path $staging `
    "lib\build-provenance\$workerMicrotaskFairnessV1HashName"
if ($RequireWorkerMicrotaskFairnessV1) {
    foreach ($requiredWorkerFairnessEvidence in @(
        $workerMicrotaskFairnessV1Manifest,
        $workerMicrotaskFairnessV1Hash
    )) {
        if (-not (Test-Path $requiredWorkerFairnessEvidence)) {
            throw "Required Worker microtask fairness V1 evidence is missing: $requiredWorkerFairnessEvidence"
        }
        $requiredWorkerFairnessEvidenceName = Split-Path `
            $requiredWorkerFairnessEvidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredWorkerFairnessEvidenceName))") {
            throw "BAR Worker microtask fairness V1 evidence is missing: $requiredWorkerFairnessEvidenceName"
        }
    }
    $workerMicrotaskFairnessV1ManifestText = [IO.File]::ReadAllText(
        $workerMicrotaskFairnessV1Manifest)
    foreach ($workerFairnessGate in @(
        'profile=bb10browser-2444-qnx-worker-microtask-fairness-v1',
        'parent=bb10browser-2444-input-gate-v20-r1',
        'scope=WebCore.WorkerMicrotaskQueue',
        'worker_only=1',
        'microtasks_per_turn=512',
        'continuation=explicit-active-group-microtask-wakeup-v1',
        'document_microtasks=unchanged',
        'public_abi=must-match-parent'
    )) {
        if ($workerMicrotaskFairnessV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($workerFairnessGate))\s*$") {
            throw "Required Worker microtask fairness V1 gate is missing: $workerFairnessGate"
        }
    }
    $workerMicrotaskFairnessV1HashLines = @(Get-Content $workerMicrotaskFairnessV1Hash)
    if ($workerMicrotaskFairnessV1HashLines.Count -ne 2 -or
            @($workerMicrotaskFairnessV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'Worker microtask fairness V1 SHA256 manifest is malformed'
    }
    $workerMicrotaskFairnessV1EngineRows = @(
        $workerMicrotaskFairnessV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($workerMicrotaskFairnessV1EngineRows.Count -ne 1) {
        throw 'Worker microtask fairness V1 SHA256 manifest must identify one engine DSO'
    }
    $workerMicrotaskFairnessV1EngineSha256 = ([regex]::Match(
        $workerMicrotaskFairnessV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    # This row identifies the unstripped artifact checked during assembly.
    # The packaged DSO is stripped; its runtime hash and mode-appropriate
    # Worker witness provide the independent BAR-side identity checks.
    $workerMicrotaskFairnessV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $workerMicrotaskFairnessV1Manifest
    ).Hash.ToLowerInvariant()
    $workerMicrotaskFairnessV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $workerMicrotaskFairnessV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $workerMicrotaskFairnessV1Manifest) -or
            (Test-Path $workerMicrotaskFairnessV1Hash)) {
        throw 'Worker microtask fairness V1 evidence requires the explicit audit switch'
    }
    $workerMicrotaskFairnessV1EngineSha256 = ''
    $workerMicrotaskFairnessV1ManifestSha256 = ''
    $workerMicrotaskFairnessV1HashSha256 = ''
}
$qnxMessagePortDispatchV1ManifestName = 'QNX_MESSAGEPORT_DISPATCH_V1_BUILD_MANIFEST.txt'
$qnxMessagePortDispatchV1HashName = 'qnx-messageport-dispatch-v1-sha256.txt'
$qnxMessagePortDispatchV1Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxMessagePortDispatchV1ManifestName"
$qnxMessagePortDispatchV1Hash = Join-Path $staging `
    "lib\build-provenance\$qnxMessagePortDispatchV1HashName"
if ($RequireQnxMessagePortDispatchV1) {
    foreach ($requiredMessagePortEvidence in @(
        $qnxMessagePortDispatchV1Manifest,
        $qnxMessagePortDispatchV1Hash
    )) {
        if (-not (Test-Path $requiredMessagePortEvidence)) {
            throw "Required QNX MessagePort dispatch V1 evidence is missing: $requiredMessagePortEvidence"
        }
        $requiredMessagePortEvidenceName = Split-Path `
            $requiredMessagePortEvidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredMessagePortEvidenceName))") {
            throw "BAR QNX MessagePort dispatch V1 evidence is missing: $requiredMessagePortEvidenceName"
        }
    }
    $qnxMessagePortDispatchV1ManifestText = [IO.File]::ReadAllText(
        $qnxMessagePortDispatchV1Manifest)
    foreach ($messagePortGate in @(
        'profile=bb10browser-2444-qnx-messageport-dispatch-v1',
        'parent=bb10browser-2444-qnx-worker-microtask-v1-r3',
        'scope=WebCore.MessagePort+ScriptExecutionContext',
        'dispatch=available-port-identifiers-only',
        'resume_dispatch=all-started-ports',
        'qnx_recovery_wakeup=every-post-coalesced',
        'public_abi=must-match-parent'
    )) {
        if ($qnxMessagePortDispatchV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($messagePortGate))\s*$") {
            throw "Required QNX MessagePort dispatch V1 gate is missing: $messagePortGate"
        }
    }
    $qnxMessagePortDispatchV1HashLines = @(Get-Content $qnxMessagePortDispatchV1Hash)
    if ($qnxMessagePortDispatchV1HashLines.Count -ne 5 -or
            @($qnxMessagePortDispatchV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX MessagePort dispatch V1 SHA256 manifest is malformed'
    }
    $qnxMessagePortDispatchV1EngineRows = @(
        $qnxMessagePortDispatchV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxMessagePortDispatchV1EngineRows.Count -ne 1) {
        throw 'QNX MessagePort dispatch V1 SHA256 manifest must identify one engine DSO'
    }
    $qnxMessagePortDispatchV1EngineSha256 = ([regex]::Match(
        $qnxMessagePortDispatchV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    $qnxMessagePortDispatchV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxMessagePortDispatchV1Manifest
    ).Hash.ToLowerInvariant()
    $qnxMessagePortDispatchV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxMessagePortDispatchV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxMessagePortDispatchV1Manifest) -or
            (Test-Path $qnxMessagePortDispatchV1Hash)) {
        throw 'QNX MessagePort dispatch V1 evidence requires the explicit audit switch'
    }
    $qnxMessagePortDispatchV1EngineSha256 = ''
    $qnxMessagePortDispatchV1ManifestSha256 = ''
    $qnxMessagePortDispatchV1HashSha256 = ''
}
$qnxShortDigestV1ManifestName = 'QNX_SHORT_DIGEST_V1_BUILD_MANIFEST.txt'
$qnxShortDigestV1HashName = 'qnx-short-digest-v1-sha256.txt'
$qnxShortDigestV1Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxShortDigestV1ManifestName"
$qnxShortDigestV1Hash = Join-Path $staging `
    "lib\build-provenance\$qnxShortDigestV1HashName"
if ($RequireQnxShortDigestV1) {
    foreach ($requiredShortDigestEvidence in @(
        $qnxShortDigestV1Manifest,
        $qnxShortDigestV1Hash
    )) {
        if (-not (Test-Path $requiredShortDigestEvidence)) {
            throw "Required QNX short-digest V1 evidence is missing: $requiredShortDigestEvidence"
        }
        $requiredShortDigestEvidenceName = Split-Path `
            $requiredShortDigestEvidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredShortDigestEvidenceName))") {
            throw "BAR QNX short-digest V1 evidence is missing: $requiredShortDigestEvidenceName"
        }
    }
    $qnxShortDigestV1ManifestText = [IO.File]::ReadAllText(
        $qnxShortDigestV1Manifest)
    foreach ($shortDigestGate in @(
        'profile=bb10browser-2444-qnx-short-digest-v1',
        'parent=bb10browser-2444-qnx-messageport-v1-r1',
        'scope=WebCore.WebCrypto.SHA1+SHA256',
        'qnx_inline_limit_bytes=65536',
        'large_digest_path=existing-serial-crypto-workqueue',
        'promise_reactions=existing-microtask-semantics',
        'public_abi=must-match-parent'
    )) {
        if ($qnxShortDigestV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($shortDigestGate))\s*$") {
            throw "Required QNX short-digest V1 gate is missing: $shortDigestGate"
        }
    }
    $qnxShortDigestV1HashLines = @(Get-Content $qnxShortDigestV1Hash)
    if ($qnxShortDigestV1HashLines.Count -ne 4 -or
            @($qnxShortDigestV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX short-digest V1 SHA256 manifest is malformed'
    }
    $qnxShortDigestV1EngineRows = @(
        $qnxShortDigestV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxShortDigestV1EngineRows.Count -ne 1) {
        throw 'QNX short-digest V1 SHA256 manifest must identify one engine DSO'
    }
    $qnxShortDigestV1EngineSha256 = ([regex]::Match(
        $qnxShortDigestV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    $qnxShortDigestV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxShortDigestV1Manifest
    ).Hash.ToLowerInvariant()
    $qnxShortDigestV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxShortDigestV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxShortDigestV1Manifest) -or
            (Test-Path $qnxShortDigestV1Hash)) {
        throw 'QNX short-digest V1 evidence requires the explicit audit switch'
    }
    $qnxShortDigestV1EngineSha256 = ''
    $qnxShortDigestV1ManifestSha256 = ''
    $qnxShortDigestV1HashSha256 = ''
}
$qnxFlatShmCacheV1ManifestName = 'QNX_FLAT_SHM_CACHE_V1_BUILD_MANIFEST.txt'
$qnxFlatShmCacheV1HashName = 'qnx-flat-shm-cache-v1-sha256.txt'
$qnxFlatShmCacheV1Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxFlatShmCacheV1ManifestName"
$qnxFlatShmCacheV1Hash = Join-Path $staging `
    "lib\build-provenance\$qnxFlatShmCacheV1HashName"
if ($RequireQnxFlatShmCacheV1) {
    foreach ($requiredFlatShmCacheEvidence in @(
        $qnxFlatShmCacheV1Manifest,
        $qnxFlatShmCacheV1Hash
    )) {
        if (-not (Test-Path $requiredFlatShmCacheEvidence)) {
            throw "Required QNX flat-shm cache V1 evidence is missing: $requiredFlatShmCacheEvidence"
        }
        $requiredFlatShmCacheEvidenceName = Split-Path `
            $requiredFlatShmCacheEvidence -Leaf
        if ($manifestText -notmatch
                "native/lib/build-provenance/$([regex]::Escape($requiredFlatShmCacheEvidenceName))") {
            throw "BAR QNX flat-shm cache V1 evidence is missing: $requiredFlatShmCacheEvidenceName"
        }
    }
    $qnxFlatShmCacheV1ManifestText = [IO.File]::ReadAllText(
        $qnxFlatShmCacheV1Manifest)
    foreach ($flatShmCacheGate in @(
        'profile=bb10browser-2444-qnx-flat-shm-cache-v1',
        'parent=bb10browser-2444-qnx-short-digest-v1-r1',
        'scope=NetworkProcess.NetworkCache.QNX-flat-shm',
        'namespace=/dev/shmem/bb10browser44-http-cache-*',
        'capacity_env=BB10_WPE_RAM_HTTP_CACHE_MB',
        'default_capacity_mb=192',
        'bodies=inline-no-blob-subdirectories',
        'normal_filesystem_paths=unchanged',
        'public_abi=must-match-parent'
    )) {
        if ($qnxFlatShmCacheV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($flatShmCacheGate))\s*$") {
            throw "Required QNX flat-shm cache V1 gate is missing: $flatShmCacheGate"
        }
    }
    $qnxFlatShmCacheV1HashLines = @(Get-Content $qnxFlatShmCacheV1Hash)
    if ($qnxFlatShmCacheV1HashLines.Count -ne 4 -or
            @($qnxFlatShmCacheV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX flat-shm cache V1 SHA256 manifest is malformed'
    }
    $qnxFlatShmCacheV1EngineRows = @(
        $qnxFlatShmCacheV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxFlatShmCacheV1EngineRows.Count -ne 1) {
        throw 'QNX flat-shm cache V1 SHA256 manifest must identify one engine DSO'
    }
    $qnxFlatShmCacheV1EngineSha256 = ([regex]::Match(
        $qnxFlatShmCacheV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    $qnxFlatShmCacheV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxFlatShmCacheV1Manifest
    ).Hash.ToLowerInvariant()
    $qnxFlatShmCacheV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxFlatShmCacheV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxFlatShmCacheV1Manifest) -or
            (Test-Path $qnxFlatShmCacheV1Hash)) {
        throw 'QNX flat-shm cache V1 evidence requires the explicit audit switch'
    }
    $qnxFlatShmCacheV1EngineSha256 = ''
    $qnxFlatShmCacheV1ManifestSha256 = ''
    $qnxFlatShmCacheV1HashSha256 = ''
}
$pgoImmediateLineagePrefix = if ($RequireE2PgoGenerate) {
    'parent-r3/'
} else {
    ''
}
if ($RequireE2PgoGenerate) {
    foreach ($forbiddenFlatImmediateLineageName in @(
        'JSC_O3_V1_BUILD_MANIFEST.txt',
        'jsc-o3-v1-sha256.txt',
        'QNX_SOFTFP_JIT_ABI_V1_BUILD_MANIFEST.txt',
        'qnx-softfp-jit-abi-v1-sha256.txt',
        'QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt',
        'qnx-arm-jit-gate-v1-sha256.txt',
        'QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt',
        'qnx-launch-failure-v1-sha256.txt'
    )) {
        $forbiddenFlatImmediateLineage = Join-Path $staging `
            "lib\build-provenance\$forbiddenFlatImmediateLineageName"
        if ((Test-Path $forbiddenFlatImmediateLineage) -or
                (Test-BarArchiveAssetExact -Asset `
                    "native/lib/build-provenance/$forbiddenFlatImmediateLineageName")) {
            throw (
                'E2 r3 immediate lineage must remain nested under ' +
                "parent-r3: $forbiddenFlatImmediateLineageName"
            )
        }
    }
}
$jscO3V1ManifestName =
    $pgoImmediateLineagePrefix + 'JSC_O3_V1_BUILD_MANIFEST.txt'
$jscO3V1HashName =
    $pgoImmediateLineagePrefix + 'jsc-o3-v1-sha256.txt'
$jscO3V1Manifest = Join-Path $staging `
    "lib\build-provenance\$jscO3V1ManifestName"
$jscO3V1Hash = Join-Path $staging `
    "lib\build-provenance\$jscO3V1HashName"
if ($RequireJscO3V1) {
    foreach ($requiredJscO3Evidence in @($jscO3V1Manifest, $jscO3V1Hash)) {
        if (-not (Test-Path $requiredJscO3Evidence)) {
            throw "Required JSC O3 V1 evidence is missing: $requiredJscO3Evidence"
        }
    }
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$jscO3V1ManifestName" `
        -Label 'JSC O3 V1 manifest'
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$jscO3V1HashName" `
        -Label 'JSC O3 V1 SHA256'
    $jscO3V1ManifestText = [IO.File]::ReadAllText($jscO3V1Manifest)
    foreach ($jscO3Gate in @(
        'profile=bb10browser-2444-jsc-o3-v1',
        'parent=bb10browser-2444-qnx-flat-shm-cache-v1-r1',
        'scope=JavaScriptCore+LowLevelInterpreterLib-only',
        'jsc_optimization=-O3',
        'vectorization=-fno-vectorize,-fno-slp-vectorize',
        'webcore_optimization=unchanged-O2',
        'public_abi=must-match-parent'
    )) {
        if ($jscO3V1ManifestText -notmatch
                "(?m)^$([regex]::Escape($jscO3Gate))\s*$") {
            throw "Required JSC O3 V1 gate is missing: $jscO3Gate"
        }
    }
    $jscO3V1HashLines = @(Get-Content $jscO3V1Hash)
    if ($jscO3V1HashLines.Count -ne 2 -or
            @($jscO3V1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'JSC O3 V1 SHA256 manifest is malformed'
    }
    $jscO3V1EngineRows = @($jscO3V1HashLines | Where-Object {
        $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
    })
    if ($jscO3V1EngineRows.Count -ne 1) {
        throw 'JSC O3 V1 SHA256 manifest must identify one engine DSO'
    }
    $jscO3V1EngineSha256 = ([regex]::Match(
        $jscO3V1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($RequireE2PgoGenerate -and
            $jscO3V1EngineSha256 -cne $expectedParentR3EngineSha256) {
        throw 'Nested E2 JSC O3 V1 lineage does not identify the parent-r3 engine'
    }
    $jscO3V1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $jscO3V1Manifest
    ).Hash.ToLowerInvariant()
    $jscO3V1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $jscO3V1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $jscO3V1Manifest) -or (Test-Path $jscO3V1Hash)) {
        throw 'JSC O3 V1 evidence requires the explicit audit switch'
    }
    $jscO3V1EngineSha256 = ''
    $jscO3V1ManifestSha256 = ''
    $jscO3V1HashSha256 = ''
}
$qnxSoftfpJitV1ManifestName =
    $pgoImmediateLineagePrefix +
        'QNX_SOFTFP_JIT_ABI_V1_BUILD_MANIFEST.txt'
$qnxSoftfpJitV1HashName =
    $pgoImmediateLineagePrefix + 'qnx-softfp-jit-abi-v1-sha256.txt'
$qnxSoftfpJitV1Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxSoftfpJitV1ManifestName"
$qnxSoftfpJitV1Hash = Join-Path $staging `
    "lib\build-provenance\$qnxSoftfpJitV1HashName"
if ($RequireQnxSoftfpJitAbiV1) {
    foreach ($requiredSoftfpEvidence in @(
        $qnxSoftfpJitV1Manifest,
        $qnxSoftfpJitV1Hash
    )) {
        if (-not (Test-Path $requiredSoftfpEvidence)) {
            throw "Required QNX softfp JIT ABI V1 evidence is missing: $requiredSoftfpEvidence"
        }
    }
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$qnxSoftfpJitV1ManifestName" `
        -Label 'QNX softfp JIT ABI V1 manifest'
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$qnxSoftfpJitV1HashName" `
        -Label 'QNX softfp JIT ABI V1 SHA256'
    $qnxSoftfpJitV1ManifestText = [IO.File]::ReadAllText($qnxSoftfpJitV1Manifest)
    foreach ($softfpGate in @(
        'profile=bb10browser-2444-qnx-softfp-jit-v1',
        'parent=bb10browser-2444-qnx-arm-jit-v1-r1',
        'scope=JavaScriptCore.CCallHelpers+DFGSpeculativeJIT',
        'double_arguments=even-aligned-gpr-pairs',
        'double_returns=r0r1-republished-to-returnValueFPR',
        'emitter=setupSoftfpCrossArgs-moveDoubleToInts',
        'float_abi=softfp',
        'hardfp_path=preserved-under-else',
        'public_abi=must-match-parent'
    )) {
        if ($qnxSoftfpJitV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($softfpGate))\s*$") {
            throw "Required QNX softfp JIT ABI V1 gate is missing: $softfpGate"
        }
    }
    if ($qnxSoftfpJitV1ManifestText -notmatch '(?m)^measured_jsc_dfg_symbols=[1-9][0-9]*\s*$') {
        throw 'QNX softfp JIT ABI V1 manifest lacks a measured DFG symbol count'
    }
    $qnxSoftfpJitV1HashLines = @(Get-Content $qnxSoftfpJitV1Hash)
    if ($qnxSoftfpJitV1HashLines.Count -ne 3 -or
            @($qnxSoftfpJitV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX softfp JIT ABI V1 SHA256 manifest is malformed'
    }
    $qnxSoftfpJitV1EngineRows = @(
        $qnxSoftfpJitV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxSoftfpJitV1EngineRows.Count -ne 1) {
        throw 'QNX softfp JIT ABI V1 SHA256 manifest must identify one engine DSO'
    }
    $qnxSoftfpJitV1EngineSha256 = ([regex]::Match(
        $qnxSoftfpJitV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($RequireE2PgoGenerate -and
            $qnxSoftfpJitV1EngineSha256 -cne
                $expectedParentR3EngineSha256) {
        throw 'Nested E2 softfp JIT ABI V1 lineage does not identify the parent-r3 engine'
    }
    $qnxSoftfpJitV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxSoftfpJitV1Manifest
    ).Hash.ToLowerInvariant()
    $qnxSoftfpJitV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxSoftfpJitV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxSoftfpJitV1Manifest) -or
            (Test-Path $qnxSoftfpJitV1Hash)) {
        throw 'QNX softfp JIT ABI V1 evidence requires the explicit audit switch'
    }
    $qnxSoftfpJitV1EngineSha256 = ''
    $qnxSoftfpJitV1ManifestSha256 = ''
    $qnxSoftfpJitV1HashSha256 = ''
}
$qnxArmJitGateV1ManifestName =
    $pgoImmediateLineagePrefix +
        'QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt'
$qnxArmJitGateV1HashName =
    $pgoImmediateLineagePrefix + 'qnx-arm-jit-gate-v1-sha256.txt'
$qnxArmJitGateV1Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxArmJitGateV1ManifestName"
$qnxArmJitGateV1Hash = Join-Path $staging `
    "lib\build-provenance\$qnxArmJitGateV1HashName"
if ($RequireQnxArmJitGateV1) {
    foreach ($requiredArmJitEvidence in @(
        $qnxArmJitGateV1Manifest,
        $qnxArmJitGateV1Hash
    )) {
        if (-not (Test-Path $requiredArmJitEvidence)) {
            throw "Required QNX ARM JIT gate V1 evidence is missing: $requiredArmJitEvidence"
        }
    }
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$qnxArmJitGateV1ManifestName" `
        -Label 'QNX ARM JIT gate V1 manifest'
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$qnxArmJitGateV1HashName" `
        -Label 'QNX ARM JIT gate V1 SHA256'
    $qnxArmJitGateV1ManifestText = [IO.File]::ReadAllText(
        $qnxArmJitGateV1Manifest)
    foreach ($armJitGate in @(
        'profile=bb10browser-2444-qnx-arm-jit-v1',
        'parent=bb10browser-2444-qnx-flat-shm-cache-v1-r1',
        'scope=WTF.PlatformEnable.32bit-jit-gate',
        'jit_tiers=llint+baseline+dfg',
        'ftl=off',
        'cloop=off',
        'float_abi=softfp',
        'qnx_icache_flush=msync_invalid_icache',
        'public_abi=must-match-parent'
    )) {
        if ($qnxArmJitGateV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($armJitGate))\s*$") {
            throw "Required QNX ARM JIT gate V1 gate is missing: $armJitGate"
        }
    }
    foreach ($armJitMeasuredGate in @(
        'measured_jsc_jit_symbols=[1-9][0-9]*',
        'measured_jsc_dfg_symbols=[1-9][0-9]*',
        'measured_llint_entry_symbols=[1-9][0-9]*'
    )) {
        if ($qnxArmJitGateV1ManifestText -notmatch
                "(?m)^$armJitMeasuredGate\s*$") {
            throw "Required QNX ARM JIT gate V1 measured symbol row is missing: $armJitMeasuredGate"
        }
    }
    $qnxArmJitGateV1HashLines = @(Get-Content $qnxArmJitGateV1Hash)
    if ($qnxArmJitGateV1HashLines.Count -ne 2 -or
            @($qnxArmJitGateV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX ARM JIT gate V1 SHA256 manifest is malformed'
    }
    $qnxArmJitGateV1EngineRows = @(
        $qnxArmJitGateV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxArmJitGateV1EngineRows.Count -ne 1) {
        throw 'QNX ARM JIT gate V1 SHA256 manifest must identify one engine DSO'
    }
    $qnxArmJitGateV1EngineSha256 = ([regex]::Match(
        $qnxArmJitGateV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($RequireE2PgoGenerate -and
            $qnxArmJitGateV1EngineSha256 -cne
                $expectedParentR3EngineSha256) {
        throw 'Nested E2 ARM JIT gate V1 lineage does not identify the parent-r3 engine'
    }
    $qnxArmJitGateV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxArmJitGateV1Manifest
    ).Hash.ToLowerInvariant()
    $qnxArmJitGateV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxArmJitGateV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxArmJitGateV1Manifest) -or
            (Test-Path $qnxArmJitGateV1Hash)) {
        throw 'QNX ARM JIT gate V1 evidence requires the explicit audit switch'
    }
    $qnxArmJitGateV1EngineSha256 = ''
    $qnxArmJitGateV1ManifestSha256 = ''
    $qnxArmJitGateV1HashSha256 = ''
}
$qnxLaunchFailureV1ManifestName =
    $pgoImmediateLineagePrefix +
        'QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt'
$qnxLaunchFailureV1HashName =
    $pgoImmediateLineagePrefix + 'qnx-launch-failure-v1-sha256.txt'
$qnxLaunchFailureV1Manifest = Join-Path $staging `
    "lib\build-provenance\$qnxLaunchFailureV1ManifestName"
$qnxLaunchFailureV1Hash = Join-Path $staging `
    "lib\build-provenance\$qnxLaunchFailureV1HashName"
if ($RequireQnxLaunchFailureV1) {
    foreach ($requiredLaunchFailureEvidence in @(
        $qnxLaunchFailureV1Manifest,
        $qnxLaunchFailureV1Hash
    )) {
        if (-not (Test-Path $requiredLaunchFailureEvidence)) {
            throw "Required QNX launch-failure V1 evidence is missing: $requiredLaunchFailureEvidence"
        }
    }
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$qnxLaunchFailureV1ManifestName" `
        -Label 'QNX launch-failure V1 manifest'
    Assert-BarArchiveAssetExact `
        -Asset "native/lib/build-provenance/$qnxLaunchFailureV1HashName" `
        -Label 'QNX launch-failure V1 SHA256'
    $qnxLaunchFailureV1ManifestText = [IO.File]::ReadAllText(
        $qnxLaunchFailureV1Manifest)
    foreach ($launchFailureGate in @(
        'profile=bb10browser-2444-qnx-arm-jit-v1',
        'scope=WebKit.UIProcess.Launcher.glib',
        'fatal_g_error_paths=3-converted-to-failed-launch',
        'recovery=WebProcessProxy.processDidTerminateOrFailedToLaunch+NetworkProcessProxy.networkProcessDidTerminate'
    )) {
        if ($qnxLaunchFailureV1ManifestText -notmatch
                "(?m)^$([regex]::Escape($launchFailureGate))\s*$") {
            throw "Required QNX launch-failure V1 gate is missing: $launchFailureGate"
        }
    }
    $qnxLaunchFailureV1HashLines = @(Get-Content $qnxLaunchFailureV1Hash)
    if ($qnxLaunchFailureV1HashLines.Count -ne 2 -or
            @($qnxLaunchFailureV1HashLines | Where-Object {
                $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
            }).Count -gt 0) {
        throw 'QNX launch-failure V1 SHA256 manifest is malformed'
    }
    $qnxLaunchFailureV1EngineRows = @(
        $qnxLaunchFailureV1HashLines | Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($qnxLaunchFailureV1EngineRows.Count -ne 1) {
        throw 'QNX launch-failure V1 SHA256 manifest must identify one engine DSO'
    }
    $qnxLaunchFailureV1EngineSha256 = ([regex]::Match(
        $qnxLaunchFailureV1EngineRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($RequireE2PgoGenerate -and
            $qnxLaunchFailureV1EngineSha256 -cne
                $expectedParentR3EngineSha256) {
        throw 'Nested E2 launch-failure V1 lineage does not identify the parent-r3 engine'
    }
    $qnxLaunchFailureV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxLaunchFailureV1Manifest
    ).Hash.ToLowerInvariant()
    $qnxLaunchFailureV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $qnxLaunchFailureV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $qnxLaunchFailureV1Manifest) -or
            (Test-Path $qnxLaunchFailureV1Hash)) {
        throw 'QNX launch-failure V1 evidence requires the explicit audit switch'
    }
    $qnxLaunchFailureV1EngineSha256 = ''
    $qnxLaunchFailureV1ManifestSha256 = ''
    $qnxLaunchFailureV1HashSha256 = ''
}
$e1ManifestName = 'E1_INTEGRATED_BUILD_MANIFEST.txt'
$e1ArtifactGateName = 'E1_INTEGRATED_ARTIFACT_GATE.txt'
$e1LibraryHashName = 'e1-integrated-library-sha256.txt'
$e1Manifest = Join-Path $staging "lib\build-provenance\$e1ManifestName"
$e1ArtifactGate = Join-Path $staging `
    "lib\build-provenance\$e1ArtifactGateName"
$e1LibraryHash = Join-Path $staging `
    "lib\build-provenance\$e1LibraryHashName"
$e1ComponentManifestNames = @(
    'QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt',
    'QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt',
    'KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt',
    'WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt',
    'QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt'
)
$e1ComponentHashNames = @(
    'qnx-worker-scheduling-e1-sha256.txt',
    'qnx-dom-loading-fastpath-e1-sha256.txt',
    'keyboard-priority-e1-sha256.txt',
    'webcore-phase-telemetry-v1-sha256.txt',
    'qnx-release-hotpath-pruning-e1-sha256.txt'
)
$e1AllocatorEvidenceNames = @(
    'WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt',
    'webprocess-mimalloc-e1-sha256.txt'
)
$pgoAllocatorEvidenceName = 'PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
$e1TopEvidenceNames = @(
    $e1ManifestName,
    $e1ArtifactGateName,
    $e1LibraryHashName,
    'e1-integrated-tools-sha256.txt'
)
$e1ComponentEvidenceNames = @(
    $e1ComponentManifestNames + $e1ComponentHashNames
)
$e1EvidenceNames = @(
    $e1TopEvidenceNames + $e1ComponentEvidenceNames +
        $e1AllocatorEvidenceNames
)
if ($RequireE1Integrated) {
    foreach ($e1EvidenceName in $e1EvidenceNames) {
        $e1EvidencePath = Join-Path $staging `
            "lib\build-provenance\$e1EvidenceName"
        if (-not (Test-Path $e1EvidencePath) -or
                (Get-Item $e1EvidencePath).Length -le 0) {
            throw "Required E1 integrated evidence is missing: $e1EvidenceName"
        }
        Assert-BarArchiveAssetExact `
            -Asset "native/lib/build-provenance/$e1EvidenceName" `
            -Label 'E1 integrated evidence'
    }
    $unexpectedPgoAllocatorEvidence = Join-Path $staging `
        "lib\build-provenance\$pgoAllocatorEvidenceName"
    if ((Test-Path $unexpectedPgoAllocatorEvidence) -or
            (Test-BarArchiveAssetExact -Asset `
                "native/lib/build-provenance/$pgoAllocatorEvidenceName")) {
        throw 'PGO system allocator evidence must be absent from historical E1'
    }

    $e1ManifestText = [IO.File]::ReadAllText($e1Manifest)
    foreach ($e1ManifestGate in @(
        'profile=bb10browser-2444-e1-integrated-r1',
        'parent=bb10browser-2444-qnx-softfp-jit-v1-r1',
        'patch_order=worker-dom-mimalloc-keyboard-telemetry-release-hotpath',
        'engine_jit=compiled-softfp-baseline-dfg',
        'application_jit_policy=default-off-separate-app-setting',
        'pgo_mode=off',
        'pgo=off-e1-baseline',
        'runtime_knob_ab=process-restart-required',
        'release_hotpath_ab=fixed-safe-cleanup-not-runtime-switch',
        'performance_priority=js-dom-loading-then-typing-then-webapps',
        'mimalloc_scope=webprocess-wtf-fastmalloc-opt-in',
        'mimalloc_initialization=explicit-lazy',
        'mimalloc_generic_constructor=absent',
        'mimalloc_guarded_destructor=present',
        'mimalloc_device_probe=rooted-unsigned-pass'
    )) {
        if ($e1ManifestText -notmatch
                "(?m)^$([regex]::Escape($e1ManifestGate))\s*$") {
            throw "Required E1 integrated manifest gate is missing: $e1ManifestGate"
        }
        $e1ManifestField = $e1ManifestGate.Split('=', 2)[0]
        if ([regex]::Matches(
                $e1ManifestText,
                "(?m)^$([regex]::Escape($e1ManifestField))=[^\r\n]*\r?$"
            ).Count -ne 1) {
            throw "E1 manifest field is not unique: $e1ManifestField"
        }
    }

    $e1ArtifactGateText = [IO.File]::ReadAllText($e1ArtifactGate)
    foreach ($e1ExternalGate in @(
        'profile=bb10browser-2444-e1-integrated-r1',
        'public_abi=match',
        'public_dynsym_version_visibility=match',
        'needed_soname=match',
        'selected_elf_header=match',
        'version_requirements=match',
        'new_allocator_definitions=none',
        'new_tls_atomic_helpers=none',
        'textrel=absent',
        'executable_stack_request=not-detected',
        'pgo=absent',
        'status=pass'
    )) {
        if ($e1ArtifactGateText -notmatch
                "(?m)^$([regex]::Escape($e1ExternalGate))\s*$") {
            throw "Required E1 external artifact gate is missing: $e1ExternalGate"
        }
        $e1ArtifactField = $e1ExternalGate.Split('=', 2)[0]
        if ([regex]::Matches(
                $e1ArtifactGateText,
                "(?m)^$([regex]::Escape($e1ArtifactField))=[^\r\n]*\r?$"
            ).Count -ne 1) {
            throw "E1 artifact gate field is not unique: $e1ArtifactField"
        }
    }
    $e1CandidateMatches = [regex]::Matches(
        $e1ArtifactGateText, '(?m)^candidate_sha256=([0-9a-fA-F]{64})\s*$')
    if ($e1CandidateMatches.Count -ne 1) {
        throw 'E1 external artifact gate must identify one candidate SHA256'
    }
    $e1CandidateSha256 = `
        $e1CandidateMatches[0].Groups[1].Value.ToLowerInvariant()
    $e1LibraryRows = @(Get-Content $e1LibraryHash | Where-Object {
        $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
    })
    if ($e1LibraryRows.Count -ne 1) {
        throw 'E1 integrated library SHA256 must identify one engine DSO'
    }
    $e1LibraryEngineSha256 = ([regex]::Match(
        $e1LibraryRows[0], '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($e1LibraryEngineSha256 -cne $e1CandidateSha256) {
        throw 'E1 integrated library SHA256 does not match the external candidate'
    }
    foreach ($e1ComponentHashName in $e1ComponentHashNames) {
        $e1ComponentHashPath = Join-Path $staging `
            "lib\build-provenance\$e1ComponentHashName"
        $e1ComponentEngineRows = @(Get-Content $e1ComponentHashPath |
            Where-Object {
                $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
            })
        if ($e1ComponentEngineRows.Count -ne 1) {
            throw "E1 component SHA256 must identify one engine DSO: $e1ComponentHashName"
        }
        $e1ComponentEngineSha256 = ([regex]::Match(
            $e1ComponentEngineRows[0],
            '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
        if ($e1ComponentEngineSha256 -cne $e1CandidateSha256) {
            throw "E1 component SHA256 does not match the external candidate: $e1ComponentHashName"
        }
    }
    $e1AllocatorHashPath = Join-Path $staging `
        'lib\build-provenance\webprocess-mimalloc-e1-sha256.txt'
    $e1AllocatorEngineRows = @(Get-Content $e1AllocatorHashPath |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
        })
    if ($e1AllocatorEngineRows.Count -ne 1 -or
            ([regex]::Match(
                $e1AllocatorEngineRows[0],
                '^[0-9a-fA-F]{64}').Value).ToLowerInvariant() -cne
                $e1CandidateSha256) {
        throw 'E1 allocator SHA256 does not identify the external candidate'
    }
    foreach ($e1ComponentContract in @(
        @('QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt',
            'source_prerequisites=qnx-worker-microtask-v1+qnx-messageport-v1',
            'worker_microtask_budget=self-replenishing-chain-env-0-128-256-512-default-0',
            'messageport_handler_coalescing=default-off-env-1-opt-in'),
        @('QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt',
            'runtime_default=all-performance-policies-off',
            'style_cache_entries=default-1024-range-1024..4096',
            'selector_cache_entries=default-512-range-512..2048'),
        @('KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt',
            'runtime_default=off',
            'state_header_forwarding=wtf-public-headers-verified',
            'forwarding_header_sync=content-verified-copy-if-different-before-build',
            'wtf_state_header_forwarding=match-source',
            'nicosia_scene_private_header_forwarding=match-source',
            'forwarding_header_timestamp_dependency=not-trusted',
            'state_contract=separate-fixed-384-byte-k1-kc1-ka1',
            'state_slots=input-offset-0-commit-offset-128-ack-offset-256-128-bytes-each',
            'event_attribution=newest-only-wall-age-to-monotonic-default-32ms-match'),
        @('WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt',
            'runtime_default=off',
            'payload=url-dom-text-script-source-none'),
        @('WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt',
            'runtime_default=system',
            'initialization_mode=explicit-lazy',
            'interposition=none',
            'ld_preload=forbidden'),
        @('QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt',
            'parent=e1-worker-dom-keyboard-telemetry-mimalloc-integrated',
            'runtime_default=diagnostics-off',
            'error_and_crash_reporting=retained')
    )) {
        $e1ComponentContractText = [IO.File]::ReadAllText(
            (Join-Path $staging `
                "lib\build-provenance\$($e1ComponentContract[0])"))
        for ($e1GateIndex = 1;
                $e1GateIndex -lt $e1ComponentContract.Count;
                $e1GateIndex++) {
            $e1ComponentContractGate = `
                $e1ComponentContract[$e1GateIndex]
            if ($e1ComponentContractText -notmatch
                    "(?m)^$([regex]::Escape($e1ComponentContractGate))\s*$") {
                throw "Required E1 component contract is missing: $e1ComponentContractGate"
            }
        }
    }
    $e1KeyboardManifestPath = Join-Path $staging `
        'lib\build-provenance\KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt'
    $e1KeyboardManifestSha256 = (
        Get-FileHash -Algorithm SHA256 -LiteralPath $e1KeyboardManifestPath
    ).Hash.ToLowerInvariant()
    if ($e1KeyboardManifestSha256 -cne
            $expectedE1KeyboardManifestSha256) {
        throw (
            'Historical E1 keyboard manifest SHA256 mismatch: ' +
            "actual=$e1KeyboardManifestSha256 " +
            "expected=$expectedE1KeyboardManifestSha256")
    }
    $e1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $e1Manifest
    ).Hash.ToLowerInvariant()
    $e1ArtifactGateSha256 = (
        Get-FileHash -Algorithm SHA256 $e1ArtifactGate
    ).Hash.ToLowerInvariant()
    $e1LibraryHashSha256 = (
        Get-FileHash -Algorithm SHA256 $e1LibraryHash
    ).Hash.ToLowerInvariant()
} else {
    $unexpectedE1EvidenceNames = if ($RequireE2PgoGenerate -or
            $RequireE3PgoUse) {
        @($e1TopEvidenceNames + $e1AllocatorEvidenceNames)
    } else {
        $e1EvidenceNames
    }
    foreach ($e1EvidenceName in $unexpectedE1EvidenceNames) {
        $unexpectedE1EvidencePath = Join-Path $staging `
            "lib\build-provenance\$e1EvidenceName"
        if ((Test-Path $unexpectedE1EvidencePath) -or
                (Test-BarArchiveAssetExact -Asset `
                    "native/lib/build-provenance/$e1EvidenceName")) {
            throw 'E1 integrated evidence requires the explicit audit switch'
        }
    }
    if (-not ($RequireE2PgoGenerate -or $RequireE3PgoUse)) {
        $unexpectedPgoAllocatorEvidence = Join-Path $staging `
            "lib\build-provenance\$pgoAllocatorEvidenceName"
        if ((Test-Path $unexpectedPgoAllocatorEvidence) -or
                (Test-BarArchiveAssetExact -Asset `
                    "native/lib/build-provenance/$pgoAllocatorEvidenceName")) {
            throw 'PGO system allocator evidence requires an explicit PGO audit'
        }
    }
    $e1CandidateSha256 = ''
    $e1ManifestSha256 = ''
    $e1ArtifactGateSha256 = ''
    $e1LibraryHashSha256 = ''
}

$pgoStageManifestName = 'none'
$pgoStageArtifactGateName = 'none'
$pgoStageLibraryHashName = 'none'
$pgoStageStagedHashName = 'none'
$pgoStageToolsHashName = 'none'
$pgoStageCompleteName = 'none'
$pgoStageRebuildStateName = 'none'
$pgoStageManifestSha256 = 'none'
$pgoStageArtifactGateSha256 = 'none'
$pgoStageLibraryHashSha256 = 'none'
$pgoStageStagedHashSha256 = 'none'
$pgoStageToolsHashSha256 = 'none'
$pgoStageCompleteSha256 = 'none'
$pgoStageRebuildStateSha256 = 'none'
$pgoStageCompleteStatus = 'none'
$pgoStageCompleteHashChain = 'none'
$pgoToolBundleSha256 = 'none'
$pgoCompiledToolGitHead = 'none'
$pgoCompiledToolTree = 'none'
$pgoCompiledToolBundleSha256 = 'none'
$pgoCompiledToolArchiveSha256 = 'none'
$pgoValidatorToolGitHead = 'none'
$pgoValidatorToolTree = 'none'
$pgoValidatorToolBundleSha256 = 'none'
$pgoValidatorToolArchiveSha256 = 'none'
$pgoEngineRecompiledDuringFinalization = 'none'
$e2PostbuildFinalizationEvidenceName =
    'E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt'
$e2PostbuildFinalizationManifestName = 'none'
$e2PostbuildFinalizationManifestSha256 = 'none'
$e2PostbuildFinalizationManifest = Join-Path $staging `
    "lib\build-provenance\$e2PostbuildFinalizationEvidenceName"
$e2RepairBuildCheckpointEvidenceName =
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_BUILD_CHECKPOINT.txt'
$e2RepairManifestEvidenceName =
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_MANIFEST.txt'
$e2RepairArtifactGateEvidenceName =
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_GATE.txt'
$e2RepairCompleteEvidenceName =
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_COMPLETE.txt'
$e2RepairInstallHashEvidenceName =
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_INSTALL_SHA256.txt'
$e2RepairParentR3EvidenceIndexName =
    'parent-r3/PARENT_R3_EVIDENCE_SHA256.txt'
$e2RepairBuildCheckpointSha256 = 'none'
$e2RepairCompleteName = 'none'
$e2RepairCompleteSha256 = 'none'
$e2RepairProfile = 'none'
$e2RepairSourceTreeSha256 = 'none'
$e2RepairActiveEngineSha256 = 'none'
$e2RepairActiveWebProcessSha256 = 'none'
$e2RepairActiveNetworkProcessSha256 = 'none'
$e2RepairActiveInjectedBundleSha256 = 'none'
$e2RepairParentR3EvidenceIndex = 'none'
$e2RepairParentR3EvidenceIndexSha256 = 'none'
$e2RepairParentR3ArchiveEntryCount = 'none'
$e2RepairParentR3ArchiveTreeSha256 = 'none'
$e2RepairToolGitHead = 'none'
$e2RepairToolTree = 'none'
$e2RepairToolBundleSha256 = 'none'
$e2RepairToolArchiveSha256 = 'none'
$e2RepairVolumeOwner = 'none'
$e2ParentR3VolumeOwner = 'none'
$e2RepairShellSha256 = 'none'
$e2RepairEngineRecompiled = 'none'
$e2RepairEngineRelinked = 'none'
$e2RepairExplicitProfileDump = 'none'
$pgoActiveAuthority = 'none'
$e2ParentR3EvidenceRole = 'none'
$e2ParentR3Profile = 'none'
$e2ParentR3EngineSha256 = 'none'
$e2ParentR3WebProcessSha256 = 'none'
$e2ParentR3NetworkProcessSha256 = 'none'
$e2ParentR3BuildManifestName = 'none'
$e2ParentR3BuildManifestSha256 = 'none'
$e2ParentR3ArtifactGateName = 'none'
$e2ParentR3ArtifactGateSha256 = 'none'
$e2ParentR3CompleteName = 'none'
$e2ParentR3CompleteSha256 = 'none'
$e2ParentR3PostbuildName = 'none'
$e2ParentR3PostbuildSha256 = 'none'
$e2ParentR3LibraryHashName = 'none'
$e2ParentR3LibraryHashSha256 = 'none'
$e2ParentR3ToolsHashName = 'none'
$e2ParentR3ToolsHashSha256 = 'none'
$e2ParentR3ComponentHashPolicy = 'none'
$pgoAllocatorEvidenceRole = 'none'
$pgoShippedElfCount = 'none'
$pgoValidatedElfCount = 'none'
$pgoSourceEngineSha256 = 'none'
$pgoStagedEngineSha256 = 'none'
$pgoAllocatorPolicy = 'none'
$pgoAllocatorEvidenceRecordedName = 'none'
$pgoAllocatorEvidenceSha256 = 'none'
$parentE1GitHead = 'none'
$parentE1WebKitSha256 = 'none'
$parentE1BuildManifestSha256 = 'none'
$parentE1ArtifactGateSha256 = 'none'
$pgoParentE1ArtifactVolumeRecorded = 'none'
$pgoParentE1LineageOverlayName = 'none'
$pgoParentE1LineageOverlaySha256 = 'none'
$parentE2WebKitSha256 = 'none'
$parentE2StagedWebKitSha256 = 'none'
$parentE2BuildManifestSha256 = 'none'
$parentE2ArtifactGateSha256 = 'none'
$parentE2AllocatorEvidenceSha256 = 'none'
$pgoProfileRuntimeSha256 = 'none'
$profdataSha256 = 'none'
$e3PgoProfileInputEvidenceName = 'E3_PGO_PROFILE_INPUT_MANIFEST.txt'
$e3PgoProfileInputManifestName = 'none'
$e3PgoProfileInputManifestSha256 = 'none'
$e3PgoProfileInputManifest = Join-Path $staging `
    "lib\build-provenance\$e3PgoProfileInputEvidenceName"
$pgoProfilePromotionSchema = 'none'
$pgoCollectionMode = 'none'
$pgoCollectionPolicy = 'none'
$pgoPromotionScope = 'none'
$pgoCanonicalPromotionAllowed = 'none'
$pgoReleaseCandidateMergeEligible = 'none'
$pgoDebugCandidateMergeEligible = 'none'
$pgoExplicitUnattendedPromotionAuthorized = 'none'
$pgoPromotionAuthorization = 'none'
$pgoInteractionScope = 'none'
$pgoOperatorInteractionRequested = 'none'
$pgoManualAttestationRequired = 'none'
$pgoCollectorInputInjected = 'none'
$pgoPhysicalUserInteractionObserved = 'none'
$pgoNavigationCompletionVerified = 'none'
$pgoLocalFixtureInPageSyntheticEvents = 'none'
$pgoJitTrainingPolicy = 'none'
$pgoJitTier = 'none'
$pgoJitBaselineThreshold = 'none'
$pgoJitDfg = 'none'
$pgoJitConcurrent = 'none'
$pgoJitRegexp = 'none'
$pgoJscRamMb = 'none'
$pgoRamHttpCacheLimitMb = 'none'
$pgoMemoryResourceCacheMb = 'none'
$pgoPageCache = 'none'
$integratedTopEvidenceNames = @(
    'E1_INTEGRATED_BUILD_MANIFEST.txt',
    'E1_INTEGRATED_ARTIFACT_GATE.txt',
    'e1-integrated-library-sha256.txt',
    'E2_PGO_GENERATE_BUILD_MANIFEST.txt',
    'E2_PGO_GENERATE_ARTIFACT_GATE.txt',
    'E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt',
    'e2-pgo-generate-library-sha256.txt',
    'e2-pgo-generate-tools-sha256.txt',
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_BUILD_CHECKPOINT.txt',
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_MANIFEST.txt',
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_GATE.txt',
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_COMPLETE.txt',
    'E2_PGO_NETWORK_DUMP_V2_REPAIR_INSTALL_SHA256.txt',
    'E3_PGO_USE_BUILD_MANIFEST.txt',
    'E3_PGO_USE_ARTIFACT_GATE.txt',
    'E3_PGO_USE_COMPLETE.txt',
    'PGO_STAGE_REBUILD_STATE.txt',
    'e3-pgo-use-library-sha256.txt',
    'e3-pgo-use-tools-sha256.txt'
)
if ((Test-Path $e2PostbuildFinalizationManifest) -or
        (Test-BarArchiveAssetExact -Asset `
            "native/lib/build-provenance/$e2PostbuildFinalizationEvidenceName")) {
    throw 'Flat E2 r3 postbuild evidence is forbidden; r4 keeps it under parent-r3 as lineage only'
}
$integratedStagedHashNames = @(
    'e1-integrated-staged-sha256.txt',
    'e2-pgo-generate-staged-sha256.txt',
    'e3-pgo-use-staged-sha256.txt'
)
if ($requireIntegratedFamily) {
    switch ($pgoStage) {
        'e1-off' {
            $pgoStageManifestName = $e1ManifestName
            $pgoStageArtifactGateName = $e1ArtifactGateName
            $pgoStageLibraryHashName = $e1LibraryHashName
            $pgoStageStagedHashName = 'e1-integrated-staged-sha256.txt'
            $pgoSourceEngineSha256 = $e1CandidateSha256
            $pgoStageManifestSha256 = $e1ManifestSha256
            $pgoStageArtifactGateSha256 = $e1ArtifactGateSha256
            $pgoStageLibraryHashSha256 = $e1LibraryHashSha256
        }
        'e2-generate' {
            $pgoStageManifestName = $e2RepairManifestEvidenceName
            $pgoStageArtifactGateName = $e2RepairArtifactGateEvidenceName
            $pgoStageLibraryHashName = $e2RepairInstallHashEvidenceName
            $pgoStageStagedHashName = 'e2-pgo-generate-staged-sha256.txt'
            $pgoStageToolsHashName = 'none'
            $pgoExpectedProfile = 'bb10browser-2444-e2-pgo-generate-r4'
            $pgoManifestGates = @(
                'stage=e2-generate',
                'pgo_mode=generate',
                'pgo=generate-instrumented',
                'training_only=1',
                'profile_filename_pattern=%p-%m.profraw',
                'explicit_profile_dump=ui-web-finalize-network-usr2-main-context-v2',
                'engine_recompiled=1',
                'engine_relinked=1',
                'allocator_policy=system',
                'mimalloc_compile_time=off',
                'canonical_parent_r3_evidence=byte-exact-preserved',
                'canonical_parent_r3_location=parent-r3',
                'canonical_parent_r3_component_hashes=lineage-only',
                'active_repair_is_old_e2_canonical=0',
                'authoritative_repair_output=artifact-install',
                'status=pass'
            )
            $pgoStageArtifactGates = @(
                'binary_validation_scope=all-shipped-elf',
                'shipped_elf_set=match-e1-and-parent-r3',
                'install_path_set=match-parent-r3',
                'install_content_change_allowlist=engine,web-process,network-process,injected-bundle',
                'public_abi=match-e1',
                'needed_soname=match-e1',
                'tls_contract=match-e1',
                'profile_sections=present',
                'profile_runtime=static-present',
                'allocator_policy=system',
                'mimalloc_compile_time=off',
                'canonical_parent_r3_evidence=byte-exact-preserved',
                'canonical_parent_r3_location=parent-r3',
                'canonical_parent_r3_component_hashes=lineage-only',
                'active_repair_is_old_e2_canonical=0',
                'authoritative_repair_output=artifact-install',
                'status=pass'
            )
        }
        'e3-use' {
            $pgoStageManifestName = 'E3_PGO_USE_BUILD_MANIFEST.txt'
            $pgoStageArtifactGateName = 'E3_PGO_USE_ARTIFACT_GATE.txt'
            $pgoStageCompleteName = 'E3_PGO_USE_COMPLETE.txt'
            $pgoStageRebuildStateName = 'PGO_STAGE_REBUILD_STATE.txt'
            $pgoStageLibraryHashName = 'e3-pgo-use-library-sha256.txt'
            $pgoStageStagedHashName = 'e3-pgo-use-staged-sha256.txt'
            $pgoStageToolsHashName = 'e3-pgo-use-tools-sha256.txt'
            $pgoExpectedProfile = 'bb10browser-2444-e3-pgo-use-r4'
            $pgoManifestGates = @(
                'stage=e3-use',
                'pgo_mode=use',
                'pgo=use-optimized'
            )
            $pgoStageArtifactGates = @(
                'pgo=use-optimized',
                'profile_sections=absent',
                'profile_runtime=absent',
                'source_and_normalized_config=match-e2'
            )
        }
        default {
            throw "Unsupported integrated PGO stage: $pgoStage"
        }
    }
    if ($RequireE3PgoUse) {
        $pgoManifestGates += @(
            'allocator_policy=system',
            'mimalloc_compile_time=off',
                'explicit_profile_dump=ui-web-finalize-network-usr2-main-context-v2',
            'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1'
        )
        $pgoManifestGates += $expectedE3UnattendedRows
        $pgoStageArtifactGates += $expectedE3UnattendedRows
        $pgoAllocatorPolicy = 'system'
        $pgoAllocatorEvidenceRecordedName =
            $pgoAllocatorEvidenceName
    } elseif ($RequireE2PgoGenerate) {
        $pgoAllocatorPolicy = 'system'
        $pgoAllocatorEvidenceRecordedName =
            'parent-r3/PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
        $pgoAllocatorEvidenceRole = 'parent-r3-lineage-only'
    }

    $pgoStageManifest = Join-Path $staging `
        "lib\build-provenance\$pgoStageManifestName"
    $pgoStageArtifactGate = Join-Path $staging `
        "lib\build-provenance\$pgoStageArtifactGateName"
    $pgoStageLibraryHash = Join-Path $staging `
        "lib\build-provenance\$pgoStageLibraryHashName"
    $pgoStageStagedHash = Join-Path $staging `
        "lib\build-provenance\$pgoStageStagedHashName"
    if ($pgoStageToolsHashName -cne 'none') {
        $pgoStageToolsHash = Join-Path $staging `
            "lib\build-provenance\$pgoStageToolsHashName"
    }
    if ($RequireE3PgoUse) {
        $pgoStageComplete = Join-Path $staging `
            "lib\build-provenance\$pgoStageCompleteName"
        $pgoStageRebuildState = Join-Path $staging `
            "lib\build-provenance\$pgoStageRebuildStateName"
    }
    $requiredIntegratedEvidenceNames = @(
        $pgoStageManifestName,
        $pgoStageArtifactGateName,
        $pgoStageLibraryHashName,
        $pgoStageStagedHashName
    )
    if ($RequireE2PgoGenerate) {
        $pgoActiveAuthority = 'e2-network-dump-v2-repair-v2'
        $e2RepairProfile = $pgoExpectedProfile
        $e2ParentR3EvidenceRole = 'lineage-only'
        $e2ParentR3Profile =
            'bb10browser-2444-e2-pgo-generate-r3'
        $e2ParentR3ComponentHashPolicy =
            'match-parent-engine'
        $e2RepairVolumeOwner = $expectedE2RepairVolumeOwner
        $e2ParentR3VolumeOwner = $expectedParentR3Owner
        $e2RepairShellSha256 = $expectedE2RepairShellSha256
        $e2ParentR3BuildManifestName =
            'parent-r3/E2_PGO_GENERATE_BUILD_MANIFEST.txt'
        $e2ParentR3ArtifactGateName =
            'parent-r3/E2_PGO_GENERATE_ARTIFACT_GATE.txt'
        $e2ParentR3CompleteName =
            'parent-r3/E2_PGO_GENERATE_COMPLETE.txt'
        $e2ParentR3PostbuildName =
            'parent-r3/E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt'
        $e2ParentR3LibraryHashName =
            'parent-r3/e2-pgo-generate-library-sha256.txt'
        $e2ParentR3ToolsHashName =
            'parent-r3/e2-pgo-generate-tools-sha256.txt'
        $e2RepairCompleteName = $e2RepairCompleteEvidenceName
        $e2RepairParentR3EvidenceIndex =
            $e2RepairParentR3EvidenceIndexName
        $requiredIntegratedEvidenceNames += @(
            $e2RepairBuildCheckpointEvidenceName,
            $e2RepairCompleteEvidenceName,
            $e2RepairParentR3EvidenceIndexName,
            $e2ParentR3BuildManifestName,
            $e2ParentR3ArtifactGateName,
            $e2ParentR3CompleteName,
            $e2ParentR3PostbuildName,
            $e2ParentR3LibraryHashName,
            $e2ParentR3ToolsHashName,
            'parent-r3/PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
        )
        $requiredIntegratedEvidenceNames += @(
            $e1ComponentEvidenceNames | ForEach-Object {
                "parent-r3/$_"
            }
        )
    } else {
        $requiredIntegratedEvidenceNames += $e1ComponentEvidenceNames
    }
    if ($pgoStageToolsHashName -cne 'none') {
        $requiredIntegratedEvidenceNames +=
            $pgoStageToolsHashName
    }
    if ($RequireE3PgoUse) {
        $requiredIntegratedEvidenceNames += @(
            $pgoStageCompleteName,
            $pgoStageRebuildStateName
        )
    }
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
        if ($RequireE2PgoGenerate) {
            $pgoAllocatorEvidence = Join-Path $staging `
                'lib\build-provenance\parent-r3\PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
        } else {
            $requiredIntegratedEvidenceNames +=
                $pgoAllocatorEvidenceName
            $pgoAllocatorEvidence = Join-Path $staging `
                "lib\build-provenance\$pgoAllocatorEvidenceName"
        }
        $pgoParentE1ArtifactVolumeRecorded =
            $expectedParentE1ArtifactVolume
        $pgoParentE1LineageOverlayName =
            $pgoParentE1LineageOverlayEvidenceName
        $pgoParentE1LineageOverlay = Join-Path $staging `
            "lib\build-provenance\$pgoParentE1LineageOverlayName"
        $requiredIntegratedEvidenceNames +=
            $pgoParentE1LineageOverlayName
    }
    foreach ($requiredIntegratedEvidenceName in
            $requiredIntegratedEvidenceNames) {
        $requiredIntegratedEvidence = Join-Path $staging `
            "lib\build-provenance\$requiredIntegratedEvidenceName"
        if (-not (Test-Path $requiredIntegratedEvidence) -or
                (Get-Item $requiredIntegratedEvidence).Length -le 0) {
            throw "Required integrated stage evidence is missing: $requiredIntegratedEvidenceName"
        }
        Assert-BarArchiveAssetExact `
            -Asset "native/lib/build-provenance/$requiredIntegratedEvidenceName" `
            -Label 'Integrated stage evidence'
    }
    $selectedIntegratedTopEvidenceNames = @(
        $pgoStageManifestName,
        $pgoStageArtifactGateName,
        $pgoStageLibraryHashName
    )
    if ($pgoStageToolsHashName -cne 'none') {
        $selectedIntegratedTopEvidenceNames +=
            $pgoStageToolsHashName
    }
    if ($RequireE3PgoUse) {
        $selectedIntegratedTopEvidenceNames += @(
            $pgoStageCompleteName,
            $pgoStageRebuildStateName
        )
    }
    if ($RequireE2PgoGenerate) {
        $selectedIntegratedTopEvidenceNames +=
            @(
                $e2RepairBuildCheckpointEvidenceName,
                $e2RepairCompleteEvidenceName
            )
    }
    foreach ($integratedTopEvidenceName in $integratedTopEvidenceNames) {
        if ($integratedTopEvidenceName -notin
                $selectedIntegratedTopEvidenceNames) {
            $unexpectedIntegratedTopEvidence = Join-Path $staging `
                "lib\build-provenance\$integratedTopEvidenceName"
            if ((Test-Path $unexpectedIntegratedTopEvidence) -or
                    (Test-BarArchiveAssetExact -Asset `
                        "native/lib/build-provenance/$integratedTopEvidenceName")) {
                throw "Non-selected integrated top evidence is present: $integratedTopEvidenceName"
            }
        }
    }
    foreach ($integratedStagedHashName in $integratedStagedHashNames) {
        if ($integratedStagedHashName -cne $pgoStageStagedHashName) {
            $unexpectedIntegratedStagedHash = Join-Path $staging `
                "lib\build-provenance\$integratedStagedHashName"
            if ((Test-Path $unexpectedIntegratedStagedHash) -or
                    (Test-BarArchiveAssetExact -Asset `
                        "native/lib/build-provenance/$integratedStagedHashName")) {
                throw "Non-selected integrated staged hash is present: $integratedStagedHashName"
            }
        }
    }

    if ($RequireE3PgoUse) {
        if (-not (Test-Path $e3PgoProfileInputManifest) -or
                (Get-Item $e3PgoProfileInputManifest).Length -le 0) {
            throw 'Required E3 PGO profile input manifest is missing'
        }
        Assert-BarArchiveAssetExact `
            -Asset "native/lib/build-provenance/$e3PgoProfileInputEvidenceName" `
            -Label 'E3 PGO profile input manifest'
        $e3PgoProfileInputManifestName =
            $e3PgoProfileInputEvidenceName
    } elseif ((Test-Path $e3PgoProfileInputManifest) -or
            (Test-BarArchiveAssetExact -Asset `
                "native/lib/build-provenance/$e3PgoProfileInputEvidenceName")) {
        throw 'E3 PGO profile input manifest is present outside E3'
    }

    if ($RequireE2PgoGenerate) {
        $e2ProvenanceRoot = Join-Path $staging `
            'lib\build-provenance'
        $e2RepairComplete = Join-Path $e2ProvenanceRoot `
            $e2RepairCompleteName
        $e2RepairBuildCheckpoint = Join-Path $e2ProvenanceRoot `
            $e2RepairBuildCheckpointEvidenceName
        $e2RepairParentR3EvidenceIndexPath =
            Join-Path $e2ProvenanceRoot `
                $e2RepairParentR3EvidenceIndex
        $pgoStageManifestText =
            [IO.File]::ReadAllText($pgoStageManifest)
        $pgoStageArtifactGateText =
            [IO.File]::ReadAllText($pgoStageArtifactGate)
        $e2RepairCompleteText =
            [IO.File]::ReadAllText($e2RepairComplete)
        Assert-ExactManifestContracts `
            -Text $pgoStageManifestText `
            -Contracts (@(
                'schema=wpe2444-e2-network-dump-v2-repair-manifest-v2',
                "profile=$e2RepairProfile"
            ) + $pgoManifestGates) `
            -Context 'E2 r4 repair manifest'
        Assert-ExactManifestContracts `
            -Text $pgoStageArtifactGateText `
            -Contracts (@(
                'schema=wpe2444-e2-network-dump-v2-repair-artifact-gate-v2',
                "profile=$e2RepairProfile",
                'stage=e2-generate'
            ) + $pgoStageArtifactGates) `
            -Context 'E2 r4 repair artifact gate'
        Assert-ExactManifestContracts `
            -Text $e2RepairCompleteText `
            -Contracts @(
                'schema=wpe2444-e2-network-dump-v2-repair-complete-v2',
                "profile=$e2RepairProfile",
                'stage=e2-generate',
                'canonical_parent_r3_evidence=byte-exact-preserved',
                'canonical_parent_r3_location=parent-r3',
                'canonical_parent_r3_component_hashes=lineage-only',
                'active_repair_is_old_e2_canonical=0',
                'authoritative_repair_output=artifact-install',
                'status=pass'
            ) `
            -Context 'E2 r4 repair complete'
        if ([regex]::Matches(
                $pgoStageArtifactGateText,
                '(?m)^canonical_parent_r3_complete_is_provenance-only\r?$'
            ).Count -ne 1 -or
                [regex]::Matches(
                    $e2RepairCompleteText,
                    '(?m)^canonical_parent_r3_complete_is_provenance-only\r?$'
                ).Count -ne 1) {
            throw 'E2 r4 repair provenance-only parent marker is missing or duplicated'
        }

        $pgoStageManifestSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageManifest
        ).Hash.ToLowerInvariant()
        $pgoStageArtifactGateSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageArtifactGate
        ).Hash.ToLowerInvariant()
        $e2RepairCompleteSha256 = (
            Get-FileHash -Algorithm SHA256 $e2RepairComplete
        ).Hash.ToLowerInvariant()
        $e2RepairBuildCheckpointSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2RepairBuildCheckpoint
        ).Hash.ToLowerInvariant()
        $pgoStageLibraryHashSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageLibraryHash
        ).Hash.ToLowerInvariant()
        $e2RepairParentR3EvidenceIndexSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2RepairParentR3EvidenceIndexPath
        ).Hash.ToLowerInvariant()
        if ($pgoStageManifestSha256 -cne
                    $expectedE2RepairManifestSha256 -or
                $pgoStageArtifactGateSha256 -cne
                    $expectedE2RepairArtifactGateSha256 -or
                $e2RepairCompleteSha256 -cne
                    $expectedE2RepairCompleteSha256 -or
                $e2RepairBuildCheckpointSha256 -cne
                    $expectedE2RepairBuildCheckpointSha256 -or
                $pgoStageLibraryHashSha256 -cne
                    $expectedE2RepairInstallHashManifestSha256 -or
                $e2RepairParentR3EvidenceIndexSha256 -cne
                    $expectedE2RepairParentR3EvidenceSha256) {
            throw 'B142 requires the exact finalized E2 r4 repair evidence set'
        }
        if ((Get-ExactManifestValue `
                    -Text $pgoStageArtifactGateText `
                    -Field 'repair_manifest_sha256' `
                    -Context 'E2 r4 repair artifact gate') -cne
                $pgoStageManifestSha256 -or
                (Get-ExactManifestValue `
                    -Text $e2RepairCompleteText `
                    -Field 'repair_manifest_sha256' `
                    -Context 'E2 r4 repair complete') -cne
                $pgoStageManifestSha256 -or
                (Get-ExactManifestValue `
                    -Text $e2RepairCompleteText `
                    -Field 'repair_gate_sha256' `
                    -Context 'E2 r4 repair complete') -cne
                $pgoStageArtifactGateSha256) {
            throw 'E2 r4 repair manifest/gate/complete hash chain is inconsistent'
        }

        $e2RepairCrossEvidence = @(
            $pgoStageManifestText,
            $pgoStageArtifactGateText,
            $e2RepairCompleteText
        )
        $e2RepairExpectedCrossFields = [ordered]@{
            'profile' = $e2RepairProfile
            'stage' = 'e2-generate'
            'active_engine_sha256' =
                $expectedE2RepairEngineSha256
            'active_web_process_sha256' =
                $expectedE2RepairWebProcessSha256
            'active_network_process_sha256' =
                $expectedE2RepairNetworkProcessSha256
            'active_injected_bundle_sha256' =
                $expectedE2RepairInjectedBundleSha256
            'engine_sha256' = $expectedE2RepairEngineSha256
            'web_process_sha256' =
                $expectedE2RepairWebProcessSha256
            'network_process_sha256' =
                $expectedE2RepairNetworkProcessSha256
            'injected_bundle_sha256' =
                $expectedE2RepairInjectedBundleSha256
            'source_tree_sha256' =
                $expectedE2RepairSourceTreeSha256
            'build_checkpoint_sha256' =
                $expectedE2RepairBuildCheckpointSha256
            'install_hash_manifest_sha256' =
                $expectedE2RepairInstallHashManifestSha256
            'repair_hashes_sha256' =
                $expectedE2RepairHashesSha256
            'repair_source_delta_sha256' =
                $expectedE2RepairSourceDeltaSha256
            'repair_rebuilt_outputs_sha256' =
                $expectedE2RepairRebuiltOutputsSha256
            'repair_abi_gate_sha256' =
                $expectedE2RepairAbiGateSha256
            'parent_r3_evidence_sha256' =
                $expectedE2RepairParentR3EvidenceSha256
            'parent_r3_archive_entry_count' =
                $expectedE2RepairParentR3ArchiveEntryCount
            'parent_r3_archive_tree_sha256' =
                $expectedE2RepairParentR3ArchiveTreeSha256
            'parent_profile' =
                'bb10browser-2444-e2-pgo-generate-r3'
            'parent_e1_git_head' = $expectedParentE1GitHead
            'parent_e1_webkit_sha256' =
                $expectedParentE1WebKitSha256
            'parent_e1_build_manifest_sha256' =
                $expectedParentE1BuildManifestSha256
            'parent_e1_artifact_gate_sha256' =
                $expectedParentE1ArtifactGateSha256
            'parent_engine_sha256' =
                $expectedParentR3EngineSha256
            'parent_web_process_sha256' =
                $expectedParentR3WebProcessSha256
            'parent_network_process_sha256' =
                $expectedParentR3NetworkProcessSha256
            'parent_build_manifest_sha256' =
                $expectedParentR3BuildManifestSha256
            'parent_artifact_gate_sha256' =
                $expectedParentR3ArtifactGateSha256
            'parent_complete_sha256' =
                $expectedParentR3CompleteSha256
        }
        foreach ($e2RepairExpectedCrossField in
                $e2RepairExpectedCrossFields.GetEnumerator()) {
            foreach ($e2RepairEvidenceText in
                    $e2RepairCrossEvidence) {
                if ((Get-ExactManifestValue `
                            -Text $e2RepairEvidenceText `
                            -Field $e2RepairExpectedCrossField.Key `
                            -Context 'E2 r4 repair cross-evidence') -cne
                        "$($e2RepairExpectedCrossField.Value)") {
                    throw (
                        'E2 r4 repair cross-evidence mismatch: ' +
                        $e2RepairExpectedCrossField.Key
                    )
                }
            }
        }
        if ((Get-ExactManifestValue `
                    -Text $pgoStageArtifactGateText `
                    -Field 'candidate_sha256' `
                    -Context 'E2 r4 repair artifact gate') -cne
                $expectedE2RepairEngineSha256) {
            throw 'E2 r4 repair gate candidate is not the active repaired engine'
        }

        $e2RepairToolGitHead = Get-ExactManifestValue `
            -Text $pgoStageManifestText `
            -Field 'repair_tool_git_head' `
            -Context 'E2 r4 repair manifest'
        $e2RepairToolTree = Get-ExactManifestValue `
            -Text $pgoStageManifestText `
            -Field 'repair_tool_tree' `
            -Context 'E2 r4 repair manifest'
        $e2RepairToolBundleSha256 = Get-ExactManifestValue `
            -Text $pgoStageManifestText `
            -Field 'repair_tool_bundle_sha256' `
            -Context 'E2 r4 repair manifest'
        $e2RepairToolArchiveSha256 = Get-ExactManifestValue `
            -Text $pgoStageManifestText `
            -Field 'repair_tool_archive_sha256' `
            -Context 'E2 r4 repair manifest'
        if ($e2RepairToolGitHead -cne
                    $expectedE2RepairToolGitHead -or
                $e2RepairToolTree -cne
                    $expectedE2RepairToolTree -or
                $e2RepairToolBundleSha256 -cne
                    $expectedE2RepairToolBundleSha256 -or
                $e2RepairToolArchiveSha256 -cne
                    $expectedE2RepairToolArchiveSha256) {
            throw 'E2 r4 repair tool identity does not match the pinned producer'
        }
        $e2RepairSourceTreeSha256 =
            $expectedE2RepairSourceTreeSha256
        $e2RepairActiveEngineSha256 =
            $expectedE2RepairEngineSha256
        $e2RepairActiveWebProcessSha256 =
            $expectedE2RepairWebProcessSha256
        $e2RepairActiveNetworkProcessSha256 =
            $expectedE2RepairNetworkProcessSha256
        $e2RepairActiveInjectedBundleSha256 =
            $expectedE2RepairInjectedBundleSha256
        $e2RepairEngineRecompiled = '1'
        $e2RepairEngineRelinked = '1'
        $e2RepairExplicitProfileDump =
            'ui-web-finalize-network-usr2-main-context-v2'
        $pgoSourceEngineSha256 =
            $e2RepairActiveEngineSha256
        $pgoProfileRuntimeSha256 = Get-ExactManifestValue `
            -Text $pgoStageManifestText `
            -Field 'profile_runtime_sha256' `
            -Context 'E2 r4 repair manifest'
        if ($pgoProfileRuntimeSha256 -cnotmatch
                '^[0-9a-f]{64}$') {
            throw 'E2 r4 profile runtime SHA256 is malformed'
        }

        $e2InstallHashLines = @(Get-Content $pgoStageLibraryHash)
        if (@($e2InstallHashLines | Where-Object {
                    $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
                }).Count -gt 0) {
            throw 'E2 r4 repair install SHA256 manifest is malformed'
        }
        $e2InstallArtifacts = @(
            [pscustomobject]@{
                Name = 'engine'
                Pattern =
                    'lib/libWPEWebKit-2\.0\.so\.1\.3\.5$'
                Expected = $e2RepairActiveEngineSha256
                Staged = $null
                Archive = $null
            },
            [pscustomobject]@{
                Name = 'web process'
                Pattern =
                    'libexec/wpe-webkit-2\.0/WPEWebProcess$'
                Expected = $e2RepairActiveWebProcessSha256
                Staged = Join-Path $staging `
                    'libexec\wpe-webkit-2.0\WPEWebProcess.bin'
                Archive =
                    'native/libexec/wpe-webkit-2.0/WPEWebProcess.bin'
            },
            [pscustomobject]@{
                Name = 'network process'
                Pattern =
                    'libexec/wpe-webkit-2\.0/WPENetworkProcess$'
                Expected =
                    $e2RepairActiveNetworkProcessSha256
                Staged = Join-Path $staging `
                    'libexec\wpe-webkit-2.0\WPENetworkProcess.bin'
                Archive =
                    'native/libexec/wpe-webkit-2.0/WPENetworkProcess.bin'
            },
            [pscustomobject]@{
                Name = 'injected bundle'
                Pattern =
                    'lib/wpe-webkit-2\.0/injected-bundle/libWPEInjectedBundle\.so$'
                Expected =
                    $e2RepairActiveInjectedBundleSha256
                Staged = Join-Path $staging `
                    'lib\wpe-webkit-2.0\injected-bundle\libWPEInjectedBundle.so'
                Archive =
                    'native/lib/wpe-webkit-2.0/injected-bundle/libWPEInjectedBundle.so'
            }
        )
        foreach ($e2InstallArtifact in $e2InstallArtifacts) {
            $e2InstallArtifactRows = @(
                $e2InstallHashLines | Where-Object {
                    $_ -match (
                        '^([0-9a-fA-F]{64})\s+\S*' +
                        $e2InstallArtifact.Pattern + '\s*$'
                    )
                })
            if ($e2InstallArtifactRows.Count -ne 1) {
                throw (
                    'E2 r4 repair install manifest must identify ' +
                    "one $($e2InstallArtifact.Name)"
                )
            }
            $e2InstallArtifactSha256 = ([regex]::Match(
                $e2InstallArtifactRows[0],
                '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
            if ($e2InstallArtifactSha256 -cne
                    $e2InstallArtifact.Expected) {
                throw (
                    'E2 r4 repair install hash mismatch: ' +
                    $e2InstallArtifact.Name
                )
            }
            if ($null -ne $e2InstallArtifact.Staged) {
                if (-not (Test-Path -LiteralPath `
                            $e2InstallArtifact.Staged -PathType Leaf)) {
                    throw (
                        'E2 r4 staged active repair artifact is missing: ' +
                        $e2InstallArtifact.Name
                    )
                }
                Assert-BarArchiveAssetExact `
                    -Asset $e2InstallArtifact.Archive `
                    -Label 'E2 r4 active repair artifact'
                $e2ActualStagedArtifactSha256 = (
                    Get-FileHash -Algorithm SHA256 `
                        $e2InstallArtifact.Staged
                ).Hash.ToLowerInvariant()
                if ($e2ActualStagedArtifactSha256 -cne
                        $e2InstallArtifact.Expected) {
                    throw (
                        'E2 r4 staged artifact does not match ' +
                        "active repair: $($e2InstallArtifact.Name)"
                    )
                }
            }
        }

        foreach ($forbiddenFlatParentR3Evidence in @(
            'E2_PGO_GENERATE_BUILD_MANIFEST.txt',
            'E2_PGO_GENERATE_ARTIFACT_GATE.txt',
            'E2_PGO_GENERATE_COMPLETE.txt',
            'E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt',
            'PGO_STAGE_REBUILD_STATE.txt',
            'e2-pgo-generate-library-sha256.txt',
            'install-sha256.txt',
            'e2-pgo-generate-build-graph-audit.txt',
            'PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt',
            'E2_PGO_COMDAT_OBJECT_CENSUS.txt',
            'e2-generate-stack-link-preflight.txt',
            'e2-pgo-generate-gnu-stack-evidence.txt',
            'QNX_PGO_EXPLICIT_DUMP_V1_SOURCE_MANIFEST.txt',
            'e2-pgo-generate-ninja-commands.txt',
            'e2-pgo-generate-eligible-compile-commands.txt',
            'e2-pgo-generate-tools-sha256.txt'
        ) + $e1ComponentEvidenceNames) {
            $forbiddenFlatParentR3Path =
                Join-Path $e2ProvenanceRoot `
                    $forbiddenFlatParentR3Evidence
            if ((Test-Path -LiteralPath `
                        $forbiddenFlatParentR3Path) -or
                    (Test-BarArchiveAssetExact -Asset (
                        'native/lib/build-provenance/' +
                        $forbiddenFlatParentR3Evidence
                    ))) {
                throw (
                    'E2 r3 lineage evidence must be nested under ' +
                    "parent-r3: $forbiddenFlatParentR3Evidence"
                )
            }
        }

        $e2ParentR3Root = Join-Path $e2ProvenanceRoot `
            'parent-r3'
        $e2ParentR3BuildManifest =
            Join-Path $e2ProvenanceRoot `
                $e2ParentR3BuildManifestName
        $e2ParentR3ArtifactGate =
            Join-Path $e2ProvenanceRoot `
                $e2ParentR3ArtifactGateName
        $e2ParentR3Complete =
            Join-Path $e2ProvenanceRoot `
                $e2ParentR3CompleteName
        $e2ParentR3Postbuild =
            Join-Path $e2ProvenanceRoot `
                $e2ParentR3PostbuildName
        $e2ParentR3LibraryHash =
            Join-Path $e2ProvenanceRoot `
                $e2ParentR3LibraryHashName
        $e2ParentR3ToolsHash =
            Join-Path $e2ProvenanceRoot `
                $e2ParentR3ToolsHashName
        $e2ParentR3AllocatorEvidence =
            Join-Path $e2ParentR3Root `
                $pgoAllocatorEvidenceName
        $e2ParentR3RequiredEvidence = @(
            $e2ParentR3BuildManifest,
            $e2ParentR3ArtifactGate,
            $e2ParentR3Complete,
            $e2ParentR3Postbuild,
            $e2ParentR3LibraryHash,
            $e2ParentR3ToolsHash,
            $e2ParentR3AllocatorEvidence
        )
        $e2ParentR3RequiredEvidence += @(
            $e1ComponentEvidenceNames | ForEach-Object {
                Join-Path $e2ParentR3Root $_
            }
        )
        foreach ($e2ParentR3Evidence in
                $e2ParentR3RequiredEvidence) {
            if (-not (Test-Path -LiteralPath `
                        $e2ParentR3Evidence -PathType Leaf) -or
                    (Get-Item -LiteralPath `
                        $e2ParentR3Evidence).Length -le 0) {
                throw (
                    'Required parent-r3 lineage evidence is missing: ' +
                    $e2ParentR3Evidence
                )
            }
        }

        $e2ParentR3ArchiveEntries = @(
            Get-ChildItem -LiteralPath $e2ParentR3Root `
                -Recurse -Force | Where-Object {
                    $_.FullName -cne
                        $e2RepairParentR3EvidenceIndexPath
                })
        if ("$($e2ParentR3ArchiveEntries.Count)" -cne
                $expectedE2RepairParentR3ArchiveEntryCount) {
            throw (
                'Nested parent-r3 archive entry count mismatch: ' +
                "expected=$expectedE2RepairParentR3ArchiveEntryCount " +
                "actual=$($e2ParentR3ArchiveEntries.Count)"
            )
        }
        foreach ($e2ParentR3ArchiveFile in @(
                Get-ChildItem -LiteralPath $e2ParentR3Root `
                    -Recurse -Force -File)) {
            $e2ParentR3ArchiveRelative =
                $e2ParentR3ArchiveFile.FullName.Substring(
                    $e2ProvenanceRoot.Length
                ).TrimStart([char[]]@('\', '/')).Replace('\', '/')
            Assert-BarArchiveAssetExact `
                -Asset (
                    'native/lib/build-provenance/' +
                    $e2ParentR3ArchiveRelative
                ) `
                -Label 'Nested parent-r3 archive evidence'
        }

        $e2ParentR3BuildManifestSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3BuildManifest
        ).Hash.ToLowerInvariant()
        $e2ParentR3ArtifactGateSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3ArtifactGate
        ).Hash.ToLowerInvariant()
        $e2ParentR3CompleteSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3Complete
        ).Hash.ToLowerInvariant()
        $e2ParentR3PostbuildSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3Postbuild
        ).Hash.ToLowerInvariant()
        $e2ParentR3LibraryHashSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3LibraryHash
        ).Hash.ToLowerInvariant()
        $e2ParentR3ToolsHashSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3ToolsHash
        ).Hash.ToLowerInvariant()
        $pgoAllocatorEvidenceSha256 = (
            Get-FileHash -Algorithm SHA256 `
                $e2ParentR3AllocatorEvidence
        ).Hash.ToLowerInvariant()
        if ($e2ParentR3BuildManifestSha256 -cne
                    $expectedParentR3BuildManifestSha256 -or
                $e2ParentR3ArtifactGateSha256 -cne
                    $expectedParentR3ArtifactGateSha256 -or
                $e2ParentR3CompleteSha256 -cne
                    $expectedParentR3CompleteSha256 -or
                $e2ParentR3PostbuildSha256 -cne
                    $expectedParentR3PostbuildSha256 -or
                $e2ParentR3LibraryHashSha256 -cne
                    $expectedParentR3LibraryHashSha256 -or
                $e2ParentR3ToolsHashSha256 -cne
                    $expectedParentR3ToolsHashSha256 -or
                $pgoAllocatorEvidenceSha256 -cne
                    $expectedParentR3AllocatorSha256) {
            throw (
                'Nested parent-r3 lineage does not match the ' +
                'exact E2 r3 parent'
            )
        }
        foreach ($e2ParentProfileEvidence in @(
            $e2ParentR3BuildManifest,
            $e2ParentR3ArtifactGate,
            $e2ParentR3Complete,
            $e2ParentR3Postbuild
        )) {
            $e2ParentProfileEvidenceText =
                [IO.File]::ReadAllText(
                    $e2ParentProfileEvidence)
            if ((Get-ExactManifestValue `
                        -Text $e2ParentProfileEvidenceText `
                        -Field 'profile' `
                        -Context 'parent-r3 lineage') -cne
                    $e2ParentR3Profile) {
                throw (
                    'Nested parent-r3 evidence identifies a ' +
                    'different profile'
                )
            }
        }
        $e2ParentR3PostbuildText =
            [IO.File]::ReadAllText($e2ParentR3Postbuild)
        Assert-ExactManifestContracts `
            -Text $e2ParentR3PostbuildText `
            -Contracts @(
                'schema=wpe2444-e2-postbuild-finalization-v1',
                'engine_recompiled=0',
                'engine_relinked=0',
                'install_invoked=0',
                'status=pass'
            ) `
            -Context 'parent-r3 postbuild lineage'

        $e2ParentR3IndexText =
            [IO.File]::ReadAllText(
                $e2RepairParentR3EvidenceIndexPath)
        $e2ParentR3IndexContracts = [ordered]@{
            'schema' =
                'wpe2444-e2-network-dump-v2-parent-r3-evidence-index-v1'
            'profile' = $e2ParentR3Profile
            'owner_nonce' = $expectedParentR3Owner
            'engine_sha256' = $expectedParentR3EngineSha256
            'build_manifest_sha256' =
                $expectedParentR3BuildManifestSha256
            'artifact_gate_sha256' =
                $expectedParentR3ArtifactGateSha256
            'complete_sha256' =
                $expectedParentR3CompleteSha256
            'postbuild_sha256' =
                $expectedParentR3PostbuildSha256
            'library_hash_sha256' =
                $expectedParentR3LibraryHashSha256
            'allocator_sha256' =
                $expectedParentR3AllocatorSha256
            'archive_entry_count' =
                $expectedE2RepairParentR3ArchiveEntryCount
            'archive_tree_sha256' =
                $expectedE2RepairParentR3ArchiveTreeSha256
            'archive_tree_contract' =
                'relative-path,type,mode,size,content-sha256'
            'canonical_files' =
                'byte-exact-readonly-parent'
            'status' = 'pass'
        }
        foreach ($e2ParentR3IndexContract in
                $e2ParentR3IndexContracts.GetEnumerator()) {
            if ((Get-ExactManifestValue `
                        -Text $e2ParentR3IndexText `
                        -Field $e2ParentR3IndexContract.Key `
                        -Context 'parent-r3 evidence index') -cne
                    "$($e2ParentR3IndexContract.Value)") {
                throw (
                    'Nested parent-r3 evidence index mismatch: ' +
                    $e2ParentR3IndexContract.Key
                )
            }
        }
        $e2RepairParentR3ArchiveEntryCount =
            $expectedE2RepairParentR3ArchiveEntryCount
        $e2RepairParentR3ArchiveTreeSha256 =
            $expectedE2RepairParentR3ArchiveTreeSha256
        $e2ParentR3EngineSha256 =
            $expectedParentR3EngineSha256
        $e2ParentR3WebProcessSha256 =
            $expectedParentR3WebProcessSha256
        $e2ParentR3NetworkProcessSha256 =
            $expectedParentR3NetworkProcessSha256
        foreach ($e2ParentComponentHashName in
                $e1ComponentHashNames) {
            $e2ParentComponentHashPath =
                Join-Path $e2ParentR3Root `
                    $e2ParentComponentHashName
            $e2ParentComponentEngineRows = @(
                Get-Content $e2ParentComponentHashPath |
                    Where-Object {
                        $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
                    })
            if ($e2ParentComponentEngineRows.Count -ne 1 -or
                    ([regex]::Match(
                        $e2ParentComponentEngineRows[0],
                        '^[0-9a-fA-F]{64}').Value
                    ).ToLowerInvariant() -cne
                        $e2ParentR3EngineSha256) {
                throw (
                    'Nested parent-r3 component hash is not ' +
                    "lineage-only: $e2ParentComponentHashName"
                )
            }
        }

        $parentE1GitHead = $expectedParentE1GitHead
        $parentE1WebKitSha256 =
            $expectedParentE1WebKitSha256
        $parentE1BuildManifestSha256 =
            $expectedParentE1BuildManifestSha256
        $parentE1ArtifactGateSha256 =
            $expectedParentE1ArtifactGateSha256
        $pgoParentE1ArtifactVolumeRecorded =
            $expectedParentE1ArtifactVolume
        $pgoParentE1LineageOverlayText =
            [IO.File]::ReadAllText(
                $pgoParentE1LineageOverlay)
        Assert-ExactManifestContracts `
            -Text $pgoParentE1LineageOverlayText `
            -Contracts @(
                'schema=bb10browser44-pgo-parent-e1-r3-lineage-overlay-v2',
                'stage=e2-generate',
                'policy=pgo-stage-current-engine-authority+exact-e1-historical-lineage+parent-r3-lineage-only',
                "parent_e1_artifact_volume=$expectedParentE1ArtifactVolume",
                "parent_e1_git_head=$parentE1GitHead",
                "parent_e1_webkit_sha256=$parentE1WebKitSha256",
                "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256",
                "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256",
                "historical_v11_engine_sha256=$expectedPgoHistoricalV11EngineSha256",
                "historical_v12_v20_engine_sha256=$expectedPgoHistoricalV12V20EngineSha256",
                "historical_worker_engine_sha256=$expectedPgoHistoricalWorkerEngineSha256",
                "historical_messageport_engine_sha256=$expectedPgoHistoricalMessagePortEngineSha256",
                "historical_short_digest_engine_sha256=$expectedPgoHistoricalShortDigestEngineSha256",
                "historical_flat_shm_engine_sha256=$expectedPgoHistoricalFlatShmEngineSha256",
                'historical_lineage_file_count=29',
                "current_engine_sha256=$pgoSourceEngineSha256",
                "current_engine_authority=$pgoStageManifestName+$pgoStageArtifactGateName+$e2RepairCompleteName+$pgoStageLibraryHashName",
                'parent_r3_directory=parent-r3',
                'parent_r3_role=lineage-only',
                "parent_r3_evidence_sha256=$expectedE2RepairParentR3EvidenceSha256",
                "parent_r3_archive_entry_count=$expectedE2RepairParentR3ArchiveEntryCount",
                "parent_r3_archive_tree_sha256=$expectedE2RepairParentR3ArchiveTreeSha256",
                'current_engine_marker_scope=v12-v20+worker-messageport+short-digest+flat-shm',
                'status=pass'
            ) `
            -Context 'E2 r4 parent E1/r3 lineage overlay'
        $pgoParentE1LineageOverlaySha256 = (
            Get-FileHash -Algorithm SHA256 `
                $pgoParentE1LineageOverlay
        ).Hash.ToLowerInvariant()
    }

    if ($RequireE3PgoUse) {
        $pgoStageManifestText = [IO.File]::ReadAllText($pgoStageManifest)
        foreach ($pgoManifestGate in @(
            "profile=$pgoExpectedProfile"
        ) + $pgoManifestGates) {
            if ($pgoStageManifestText -notmatch
                    "(?m)^$([regex]::Escape($pgoManifestGate))\s*$") {
                throw "Required integrated stage manifest gate is missing: $pgoManifestGate"
            }
            $pgoManifestField = $pgoManifestGate.Split('=', 2)[0]
            if ([regex]::Matches(
                    $pgoStageManifestText,
                    "(?m)^$([regex]::Escape($pgoManifestField))=[^\r\n]*\r?$"
                ).Count -ne 1) {
                throw "Integrated manifest field is not unique: $pgoManifestField"
            }
        }
        foreach ($pgoHashField in @(
            'parent_e1_git_head',
            'parent_e1_webkit_sha256',
            'parent_e1_build_manifest_sha256',
            'parent_e1_artifact_gate_sha256'
        )) {
            $pgoHashMatches = [regex]::Matches(
                $pgoStageManifestText,
                "(?m)^$pgoHashField=([0-9a-f]{40,64})\s*$")
            $expectedLength = if ($pgoHashField -eq
                    'parent_e1_git_head') { 40 } else { 64 }
            if ($pgoHashMatches.Count -ne 1 -or
                    $pgoHashMatches[0].Groups[1].Value.Length -ne
                        $expectedLength) {
                throw "Integrated stage manifest has an invalid $pgoHashField"
            }
            switch ($pgoHashField) {
                'parent_e1_git_head' {
                    $parentE1GitHead =
                        $pgoHashMatches[0].Groups[1].Value
                }
                'parent_e1_webkit_sha256' {
                    $parentE1WebKitSha256 =
                        $pgoHashMatches[0].Groups[1].Value
                }
                'parent_e1_build_manifest_sha256' {
                    $parentE1BuildManifestSha256 =
                        $pgoHashMatches[0].Groups[1].Value
                }
                'parent_e1_artifact_gate_sha256' {
                    $parentE1ArtifactGateSha256 =
                        $pgoHashMatches[0].Groups[1].Value
                }
            }
        }
        if ($parentE1GitHead -cne $expectedParentE1GitHead -or
                $parentE1WebKitSha256 -cne
                    $expectedParentE1WebKitSha256 -or
                $parentE1BuildManifestSha256 -cne
                    $expectedParentE1BuildManifestSha256 -or
                $parentE1ArtifactGateSha256 -cne
                    $expectedParentE1ArtifactGateSha256) {
            throw 'Integrated PGO stage does not identify the exact E1 parent chain'
        }
        $pgoStageToolsHashSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageToolsHash
        ).Hash.ToLowerInvariant()
        $pgoToolBundleMatches = [regex]::Matches(
            $pgoStageManifestText,
            '(?m)^tool_bundle_sha256=([0-9a-f]{64})\s*$')
        if ($pgoToolBundleMatches.Count -ne 1) {
            throw 'PGO stage manifest must identify one tool bundle SHA256'
        }
        $pgoToolBundleSha256 =
            $pgoToolBundleMatches[0].Groups[1].Value
        if ($pgoToolBundleSha256 -cne
                $pgoStageToolsHashSha256) {
            throw "PGO tool manifest SHA mismatch recorded=$pgoToolBundleSha256 actual=$pgoStageToolsHashSha256"
        }
        if ($RequireE2PgoGenerate) {
            $pgoRuntimeMatches = [regex]::Matches(
                $pgoStageManifestText,
                '(?m)^profile_runtime_sha256=([0-9a-f]{64})\s*$')
            if ($pgoRuntimeMatches.Count -ne 1) {
                throw 'E2 manifest must identify one profile runtime SHA256'
            }
            $pgoProfileRuntimeSha256 =
                $pgoRuntimeMatches[0].Groups[1].Value
            $pgoStageArtifactGates +=
                "profile_runtime_sha256=$pgoProfileRuntimeSha256"
        } else {
            $profdataMatches = [regex]::Matches(
                $pgoStageManifestText,
                '(?m)^profdata_sha256=([0-9a-f]{64})\s*$')
            if ($profdataMatches.Count -ne 1) {
                throw 'E3 manifest must identify one profdata SHA256'
            }
            $profdataSha256 =
                $profdataMatches[0].Groups[1].Value
            $e3PgoProfileInputManifestText =
                [IO.File]::ReadAllText($e3PgoProfileInputManifest)
            $e3PromotionSchema = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'schema' `
                -Context 'E3 PGO profile input manifest'
            if ($e3PromotionSchema -cne
                    'wpe2444-pgo-profile-promotion-v5') {
                throw "E3 PGO profile input schema is not promotion v5: $e3PromotionSchema"
            }
            $pgoProfilePromotionSchema = $e3PromotionSchema
            $e3PromotionContracts = [ordered]@{
                'profile' = 'bb10browser-2444-e2-pgo-profile-r4'
                'stage' = 'e2-profile-merge'
                'profile_volume' =
                    'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
                'active_e2_authority' =
                    'e2-network-dump-v2-repair-v2'
                'active_e2_profile' =
                    'bb10browser-2444-e2-pgo-generate-r4'
                'active_e2_webkit_sha256' =
                    $expectedE2RepairEngineSha256
                'active_e2_web_process_sha256' =
                    $expectedE2RepairWebProcessSha256
                'active_e2_network_process_sha256' =
                    $expectedE2RepairNetworkProcessSha256
                'active_e2_injected_bundle_sha256' =
                    $expectedE2RepairInjectedBundleSha256
                'active_e2_source_tree_sha256' =
                    $expectedE2RepairSourceTreeSha256
                'active_e2_repair_manifest_sha256' =
                    $expectedE2RepairManifestSha256
                'active_e2_repair_artifact_gate_sha256' =
                    $expectedE2RepairArtifactGateSha256
                'active_e2_repair_complete_sha256' =
                    $expectedE2RepairCompleteSha256
                'active_e2_repair_checkpoint_sha256' =
                    $expectedE2RepairBuildCheckpointSha256
                'active_e2_install_hash_manifest_sha256' =
                    $expectedE2RepairInstallHashManifestSha256
                'active_e2_tool_git_head' =
                    $expectedE2RepairToolGitHead
                'active_e2_tool_tree' = $expectedE2RepairToolTree
                'active_e2_tool_bundle_sha256' =
                    $expectedE2RepairToolBundleSha256
                'active_e2_tool_archive_sha256' =
                    $expectedE2RepairToolArchiveSha256
                'active_e2_repair_shell_sha256' =
                    $expectedE2RepairShellSha256
                'active_e2_parent_r3_evidence_index_sha256' =
                    $expectedE2RepairParentR3EvidenceSha256
                'active_e2_parent_r3_archive_entry_count' =
                    $expectedE2RepairParentR3ArchiveEntryCount
                'active_e2_parent_r3_archive_tree_sha256' =
                    $expectedE2RepairParentR3ArchiveTreeSha256
                'active_e2_engine_recompiled' = '1'
                'active_e2_engine_relinked' = '1'
                'active_e2_explicit_profile_dump' =
                    'ui-web-finalize-network-usr2-main-context-v2'
                'parent_e2_webkit_sha256' =
                    $expectedE2RepairEngineSha256
                'parent_e2_staged_webkit_sha256' =
                    $expectedE2RepairStagedEngineSha256
                'parent_e2_source_tree_sha256' =
                    $expectedE2RepairSourceTreeSha256
                'parent_e2_build_manifest_sha256' =
                    $expectedE2RepairManifestSha256
                'parent_e2_artifact_gate_sha256' =
                    $expectedE2RepairArtifactGateSha256
                'parent_e2_complete_manifest_sha256' =
                    $expectedE2RepairCompleteSha256
                'lineage_parent_r3_role' = 'lineage-only'
                'lineage_parent_r3_profile' =
                    'bb10browser-2444-e2-pgo-generate-r3'
                'lineage_parent_r3_allocator_evidence_sha256' =
                    $expectedParentR3AllocatorSha256
            }
            foreach ($e3PromotionContract in
                    $e3PromotionContracts.GetEnumerator()) {
                if ((Get-ExactManifestValue `
                            -Text $e3PgoProfileInputManifestText `
                            -Field $e3PromotionContract.Key `
                            -Context 'E3 PGO promotion-v5 manifest') -cne
                        "$($e3PromotionContract.Value)") {
                    throw (
                        'E3 PGO promotion-v5 contract mismatch: ' +
                        $e3PromotionContract.Key
                    )
                }
            }
            foreach ($e3UnattendedContract in
                    $expectedE3UnattendedContracts.GetEnumerator()) {
                if ((Get-ExactManifestValue `
                            -Text $e3PgoProfileInputManifestText `
                            -Field $e3UnattendedContract.Key `
                            -Context 'E3 unattended promotion-v5 manifest') -cne
                        "$($e3UnattendedContract.Value)") {
                    throw (
                        'E3 unattended promotion-v5 contract mismatch: ' +
                        $e3UnattendedContract.Key
                    )
                }
            }
            $pgoCollectionMode =
                $expectedE3UnattendedContracts['collection_mode']
            $pgoCollectionPolicy =
                $expectedE3UnattendedContracts['collection_policy']
            $pgoPromotionScope =
                $expectedE3UnattendedContracts['promotion_scope']
            $pgoCanonicalPromotionAllowed =
                $expectedE3UnattendedContracts[
                    'canonical_promotion_allowed'
                ]
            $pgoReleaseCandidateMergeEligible =
                $expectedE3UnattendedContracts[
                    'release_candidate_merge_eligible'
                ]
            $pgoDebugCandidateMergeEligible =
                $expectedE3UnattendedContracts[
                    'debug_candidate_merge_eligible'
                ]
            $pgoExplicitUnattendedPromotionAuthorized =
                $expectedE3UnattendedContracts[
                    'explicit_unattended_promotion_authorized'
                ]
            $pgoPromotionAuthorization =
                $expectedE3UnattendedContracts[
                    'promotion_authorization'
                ]
            $pgoInteractionScope =
                $expectedE3UnattendedContracts['interaction_scope']
            $pgoOperatorInteractionRequested =
                $expectedE3UnattendedContracts[
                    'operator_interaction_requested'
                ]
            $pgoManualAttestationRequired =
                $expectedE3UnattendedContracts[
                    'manual_attestation_required'
                ]
            $pgoCollectorInputInjected =
                $expectedE3UnattendedContracts[
                    'collector_input_injected'
                ]
            $pgoPhysicalUserInteractionObserved =
                $expectedE3UnattendedContracts[
                    'physical_user_interaction_observed'
                ]
            $pgoNavigationCompletionVerified =
                $expectedE3UnattendedContracts[
                    'navigation_completion_verified'
                ]
            $pgoLocalFixtureInPageSyntheticEvents =
                $expectedE3UnattendedContracts[
                    'local_fixture_in_page_synthetic_events'
                ]
            $e3ActiveStagedHashManifestSha256 =
                Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'active_e2_staged_hash_manifest_sha256' `
                    -Context 'E3 PGO promotion-v5 manifest'
            $e3ParentStagedHashManifestSha256 =
                Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'parent_e2_staged_hash_manifest_sha256' `
                    -Context 'E3 PGO promotion-v5 manifest'
            if ($e3ActiveStagedHashManifestSha256 -cnotmatch
                    '^[0-9a-f]{64}$' -or
                    $e3ParentStagedHashManifestSha256 -cne
                        $e3ActiveStagedHashManifestSha256) {
                throw 'E3 promotion-v5 active/parent staged hash manifests differ'
            }
            $pgoJitTrainingPolicy = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jit_training_policy' `
                -Context 'E3 PGO profile input manifest'
            $pgoJitTier = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jit_tier' `
                -Context 'E3 PGO profile input manifest'
            $pgoJitBaselineThreshold = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jit_baseline_threshold' `
                -Context 'E3 PGO profile input manifest'
            $pgoJitDfg = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jit_dfg' `
                -Context 'E3 PGO profile input manifest'
            $pgoJitConcurrent = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jit_concurrent' `
                -Context 'E3 PGO profile input manifest'
            $pgoJitRegexp = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jit_regexp' `
                -Context 'E3 PGO profile input manifest'
            $pgoJscRamMb = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'jsc_ram_mb' `
                -Context 'E3 PGO profile input manifest'
            $pgoRamHttpCacheLimitMb = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'ram_http_cache_limit_mb' `
                -Context 'E3 PGO profile input manifest'
            $pgoMemoryResourceCacheMb = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'memory_resource_cache_mb' `
                -Context 'E3 PGO profile input manifest'
            $pgoPageCache = Get-ExactManifestValue `
                -Text $e3PgoProfileInputManifestText `
                -Field 'page_cache' `
                -Context 'E3 PGO profile input manifest'
            if ($pgoJitBaselineThreshold -cne '1000' -or
                    $pgoJitTrainingPolicy -cne $expectedE3JitPolicy -or
                    $pgoJitTier -cne 'baseline' -or
                    $pgoJitDfg -cne 'off' -or
                    $pgoJitConcurrent -cne 'off' -or
                    $pgoJitRegexp -cne 'off' -or
                    $pgoJscRamMb -cne '768' -or
                    $pgoRamHttpCacheLimitMb -cne '192' -or
                    $pgoMemoryResourceCacheMb -cne '128' -or
                    $pgoPageCache -cne 'on') {
                throw 'E3 PGO promotion JIT/RAM/cache contract is invalid'
            }
            $e3InputStatusMatches = [regex]::Matches(
                $e3PgoProfileInputManifestText,
                '(?m)^status=pass\r?$')
            $e3InputStatusFieldMatches = [regex]::Matches(
                $e3PgoProfileInputManifestText,
                '(?m)^status=[^\r\n]*\r?$')
            if ($e3InputStatusMatches.Count -ne 1 -or
                    $e3InputStatusFieldMatches.Count -ne 1) {
                throw 'E3 PGO profile input manifest status is invalid'
            }
            $e3InputProfdataMatches = [regex]::Matches(
                $e3PgoProfileInputManifestText,
                '(?m)^profdata_sha256=([0-9a-f]{64})\s*$')
            if ($e3InputProfdataMatches.Count -ne 1 -or
                    $e3InputProfdataMatches[0].Groups[1].Value -cne
                        $profdataSha256) {
                throw 'E3 build/profile-input profdata SHA256 mismatch'
            }
            $pgoStageArtifactGates +=
                "profdata_sha256=$profdataSha256"
            $e3PgoProfileInputManifestSha256 = (
                Get-FileHash -Algorithm SHA256 $e3PgoProfileInputManifest
            ).Hash.ToLowerInvariant()
            $e3InputManifestHashMatches = [regex]::Matches(
                $pgoStageManifestText,
                '(?m)^profile_input_manifest_sha256=([0-9a-f]{64})\s*$')
            if ($e3InputManifestHashMatches.Count -ne 1 -or
                    $e3InputManifestHashMatches[0].Groups[1].Value -cne
                        $e3PgoProfileInputManifestSha256) {
                throw 'E3 stage/profile-input manifest SHA256 mismatch'
            }
        }

        $pgoStageArtifactGateText =
            [IO.File]::ReadAllText($pgoStageArtifactGate)
        $pgoBaselineArtifactGates = @(
            'public_abi=match-e1',
            'needed_soname=match-e1',
            'arm_attributes=match-e1',
            'selected_elf_header=match-e1',
            'tls_program_header=match-e1',
            'tls_sections=match-e1',
            'tls_relocations=match-e1',
            'runtime_helpers=match-e1',
            'binary_validation_scope=all-shipped-elf',
            'shipped_elf_set=match-e1',
            'textrel=absent',
            'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1',
            'stack_metadata=explicit-rw-all-shipped-elf-monotonic-from-e1',
            'unresolved_profile_symbols=absent',
            'dynamic_profile_runtime_needed=absent',
            'allocator_policy=system',
            'mimalloc_compile_time=off'
        )
        $pgoArtifactIdentityGates = @(
            "profile=$pgoExpectedProfile",
            "stage=$pgoStage",
            "parent_e1_git_head=$parentE1GitHead",
            "parent_e1_webkit_sha256=$parentE1WebKitSha256",
            "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256",
            "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256",
            "tool_bundle_sha256=$pgoToolBundleSha256",
            'status=pass'
        )
        $requiredPgoArtifactGates = @(
            $pgoArtifactIdentityGates +
            $pgoBaselineArtifactGates +
            $pgoStageArtifactGates
        )
        foreach ($pgoArtifactGate in $requiredPgoArtifactGates) {
            if ($pgoStageArtifactGateText -notmatch
                    "(?m)^$([regex]::Escape($pgoArtifactGate))\s*$") {
                throw "Required integrated artifact gate is missing: $pgoArtifactGate"
            }
            $pgoArtifactField = $pgoArtifactGate.Split('=', 2)[0]
            if ([regex]::Matches(
                    $pgoStageArtifactGateText,
                    "(?m)^$([regex]::Escape($pgoArtifactField))=[^\r\n]*\r?$"
                ).Count -ne 1) {
                throw "Integrated artifact gate field is not unique: $pgoArtifactField"
            }
        }
        $pgoAllocatorEvidenceText =
            [IO.File]::ReadAllText($pgoAllocatorEvidence)
        foreach ($allocatorKey in @(
            'schema',
            'stage',
            'allocator_policy',
            'webkit_use_system_malloc',
            'mimalloc_compile_time',
            'mimalloc_source_patch',
            'mimalloc_env',
            'mimalloc_mounts',
            'mimalloc_link_inputs',
            'mimalloc_symbols',
            'mimalloc_dynamic_dependency',
            'mimalloc_archive_artifacts',
            'validated_elf_count',
            'build_graph_audit_sha256',
            'status'
        )) {
            if ([regex]::Matches(
                    $pgoAllocatorEvidenceText,
                    "(?m)^$([regex]::Escape($allocatorKey))=[^\r\n]*\r?$"
                ).Count -ne 1) {
                throw "PGO system allocator evidence key is missing or duplicated: $allocatorKey"
            }
        }
        foreach ($allocatorContract in @(
            'schema=wpe2444-pgo-system-allocator-v1',
            "stage=$pgoStage",
            'allocator_policy=system',
            'webkit_use_system_malloc=on',
            'mimalloc_compile_time=off',
            'mimalloc_source_patch=inherited-dormant',
            'mimalloc_env=absent',
            'mimalloc_mounts=absent',
            'mimalloc_link_inputs=absent-all-commands-response-files',
            'mimalloc_symbols=absent-all-shipped-elf',
            'mimalloc_dynamic_dependency=absent',
            'mimalloc_archive_artifacts=absent',
            'status=pass'
        )) {
            if ([regex]::Matches(
                    $pgoAllocatorEvidenceText,
                    "(?m)^$([regex]::Escape($allocatorContract))\s*$"
                ).Count -ne 1) {
                throw "PGO system allocator contract is missing or duplicated: $allocatorContract"
            }
        }
        $allocatorValidatedElfCountMatches = [regex]::Matches(
            $pgoAllocatorEvidenceText,
            '(?m)^validated_elf_count=([1-9][0-9]*)\s*$')
        $allocatorBuildGraphMatches = [regex]::Matches(
            $pgoAllocatorEvidenceText,
            '(?m)^build_graph_audit_sha256=([0-9a-f]{64})\s*$')
        if ($allocatorValidatedElfCountMatches.Count -ne 1 -or
                $allocatorBuildGraphMatches.Count -ne 1) {
            throw 'PGO system allocator dynamic evidence is malformed'
        }
        $allocatorValidatedElfCount =
            $allocatorValidatedElfCountMatches[0].Groups[1].Value
        $allocatorBuildGraphSha256 =
            $allocatorBuildGraphMatches[0].Groups[1].Value
        foreach ($allocatorGraphText in @(
            $pgoStageManifestText,
            $pgoStageArtifactGateText
        )) {
            $allocatorGraphMatches = [regex]::Matches(
                $allocatorGraphText,
                '(?m)^build_graph_audit_sha256=([0-9a-f]{64})\s*$')
            if ($allocatorGraphMatches.Count -ne 1 -or
                    $allocatorGraphMatches[0].Groups[1].Value -cne
                        $allocatorBuildGraphSha256) {
                throw 'PGO allocator build-graph SHA256 is inconsistent'
            }
        }
        $pgoAllocatorEvidenceSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoAllocatorEvidence
        ).Hash.ToLowerInvariant()
        foreach ($allocatorEvidenceText in @(
            $pgoStageManifestText,
            $pgoStageArtifactGateText
        )) {
            $allocatorEvidenceMatches = [regex]::Matches(
                $allocatorEvidenceText,
                '(?m)^system_allocator_evidence_sha256=([0-9a-f]{64})\s*$')
            if ($allocatorEvidenceMatches.Count -ne 1 -or
                    $allocatorEvidenceMatches[0].Groups[1].Value -cne
                        $pgoAllocatorEvidenceSha256) {
                throw 'PGO system allocator evidence SHA256 is inconsistent'
            }
        }
        if ($RequireE3PgoUse) {
            foreach ($trainingAppKey in @(
                'training_runtime_app_version',
                'training_package_profile'
            )) {
                if ([regex]::Matches(
                        $e3PgoProfileInputManifestText,
                        "(?m)^$([regex]::Escape($trainingAppKey))=[^\r\n]*\r?$"
                    ).Count -ne 1) {
                    throw "E3 training app lineage key is missing or duplicated: $trainingAppKey"
                }
            }
            foreach ($trainingAppContract in @(
                'training_runtime_app_version=b141-e1-runtime-r1',
                'training_package_profile=b142-e2-pgo-generate-r4'
            )) {
                if ([regex]::Matches(
                        $e3PgoProfileInputManifestText,
                        "(?m)^$([regex]::Escape($trainingAppContract))\s*$"
                    ).Count -ne 1) {
                    throw "E3 training app lineage is missing or duplicated: $trainingAppContract"
                }
            }
            foreach ($e3AllocatorKey in @(
                'allocator_policy',
                'mimalloc_compile_time',
                'allocator_evidence_role',
                'stack_link_policy',
                'profile_data_dynsym'
            )) {
                if ([regex]::Matches(
                        $e3PgoProfileInputManifestText,
                        "(?m)^$([regex]::Escape($e3AllocatorKey))=[^\r\n]*\r?$"
                    ).Count -ne 1) {
                    throw "E3 profile input allocator key is missing or duplicated: $e3AllocatorKey"
                }
            }
            foreach ($e3AllocatorContract in @(
                'allocator_policy=system',
                'mimalloc_compile_time=off',
                'allocator_evidence_role=parent-r3-lineage-only',
                'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1',
                'profile_data_dynsym=absent-all-shipped-elf'
            )) {
                if ([regex]::Matches(
                        $e3PgoProfileInputManifestText,
                        "(?m)^$([regex]::Escape($e3AllocatorContract))\s*$"
                    ).Count -ne 1) {
                    throw "E3 profile input allocator contract is missing or duplicated: $e3AllocatorContract"
                }
            }
            $parentE2AllocatorEvidenceMatches = [regex]::Matches(
                $e3PgoProfileInputManifestText,
                '(?m)^lineage_parent_r3_allocator_evidence_sha256=([0-9a-f]{64})\s*$')
            if ($parentE2AllocatorEvidenceMatches.Count -ne 1 -or
                    $parentE2AllocatorEvidenceMatches[0].Groups[1].Value -cne
                        $expectedParentR3AllocatorSha256) {
                throw 'E3 profile input parent-r3 allocator lineage SHA256 is missing or inconsistent'
            }
            $parentE2AllocatorEvidenceSha256 =
                $parentE2AllocatorEvidenceMatches[0].Groups[1].Value
        }
        $countValues = @{}
        foreach ($countField in @(
            'shipped_elf_count',
            'validated_elf_count'
        )) {
            $manifestCountMatches = [regex]::Matches(
                $pgoStageManifestText,
                "(?m)^$countField=([1-9][0-9]*)\s*$")
            $gateCountMatches = [regex]::Matches(
                $pgoStageArtifactGateText,
                "(?m)^$countField=([1-9][0-9]*)\s*$")
            if ($manifestCountMatches.Count -ne 1 -or
                    $gateCountMatches.Count -ne 1 -or
                    $manifestCountMatches[0].Groups[1].Value -cne
                        $gateCountMatches[0].Groups[1].Value) {
                throw "PGO manifest/artifact-gate count is missing, non-positive, duplicated, or inconsistent: $countField"
            }
            $countValues[$countField] =
                $gateCountMatches[0].Groups[1].Value
        }
        if ([int64]$countValues['shipped_elf_count'] -ne
                [int64]$countValues['validated_elf_count'] -or
                [int64]$allocatorValidatedElfCount -ne
                    [int64]$countValues['validated_elf_count']) {
            throw "PGO shipped/validated ELF counts differ shipped=$($countValues['shipped_elf_count']) validated=$($countValues['validated_elf_count'])"
        }
        $pgoShippedElfCount =
            $countValues['shipped_elf_count']
        $pgoValidatedElfCount =
            $countValues['validated_elf_count']
        if ($RequireE3PgoUse) {
            foreach ($parentE2Field in @(
                'parent_e2_webkit_sha256',
                'parent_e2_staged_webkit_sha256',
                'parent_e2_build_manifest_sha256',
                'parent_e2_artifact_gate_sha256'
            )) {
                $lineageValues = @()
                foreach ($lineageText in @(
                    $pgoStageManifestText,
                    $pgoStageArtifactGateText,
                    $e3PgoProfileInputManifestText
                )) {
                    $lineageMatches = [regex]::Matches(
                        $lineageText,
                        "(?m)^$parentE2Field=([0-9a-f]{64})\s*$")
                    if ($lineageMatches.Count -ne 1) {
                        throw "E3 lineage field is missing, malformed, or duplicated: $parentE2Field"
                    }
                    $lineageValues +=
                        $lineageMatches[0].Groups[1].Value
                }
                if ($lineageValues[0] -cne
                        $lineageValues[1] -or
                        $lineageValues[0] -cne
                            $lineageValues[2]) {
                    throw "E3 lineage differs across manifest, artifact gate, and profile input: $parentE2Field"
                }
                switch ($parentE2Field) {
                    'parent_e2_webkit_sha256' {
                        $parentE2WebKitSha256 =
                            $lineageValues[0]
                    }
                    'parent_e2_staged_webkit_sha256' {
                        $parentE2StagedWebKitSha256 =
                            $lineageValues[0]
                    }
                    'parent_e2_build_manifest_sha256' {
                        $parentE2BuildManifestSha256 =
                            $lineageValues[0]
                    }
                    'parent_e2_artifact_gate_sha256' {
                        $parentE2ArtifactGateSha256 =
                            $lineageValues[0]
                    }
                }
            }
            if ($parentE2WebKitSha256 -cne
                    $expectedE2RepairEngineSha256 -or
                    $parentE2StagedWebKitSha256 -cne
                        $expectedE2RepairStagedEngineSha256 -or
                    $parentE2BuildManifestSha256 -cne
                        $expectedE2RepairManifestSha256 -or
                    $parentE2ArtifactGateSha256 -cne
                        $expectedE2RepairArtifactGateSha256) {
                throw 'E3 lineage does not identify the exact E2 r4 source/staged chain'
            }
        }
        $pgoCandidateMatches = [regex]::Matches(
            $pgoStageArtifactGateText,
            '(?m)^candidate_sha256=([0-9a-fA-F]{64})\s*$')
        if ($pgoCandidateMatches.Count -ne 1) {
            throw 'Integrated artifact gate must identify one candidate SHA256'
        }
        $pgoSourceEngineSha256 =
            $pgoCandidateMatches[0].Groups[1].Value.ToLowerInvariant()
        $pgoLibraryRows = @(Get-Content $pgoStageLibraryHash |
            Where-Object {
                $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
            })
        if ($pgoLibraryRows.Count -ne 1) {
            throw 'Integrated library SHA256 must identify one unstripped engine DSO'
        }
        $pgoLibraryEngineSha256 = ([regex]::Match(
            $pgoLibraryRows[0],
            '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
        if ($pgoLibraryEngineSha256 -cne $pgoSourceEngineSha256) {
            throw 'Integrated library SHA256 does not match the artifact candidate'
        }
        if ($RequireE3PgoUse) {
            $pgoStageManifestSha256 = (
                Get-FileHash -Algorithm SHA256 $pgoStageManifest
            ).Hash.ToLowerInvariant()
            $pgoStageArtifactGateSha256 = (
                Get-FileHash -Algorithm SHA256 $pgoStageArtifactGate
            ).Hash.ToLowerInvariant()
            $pgoStageRebuildStateSha256 = (
                Get-FileHash -Algorithm SHA256 $pgoStageRebuildState
            ).Hash.ToLowerInvariant()
            $pgoStageCompleteSha256 = (
                Get-FileHash -Algorithm SHA256 $pgoStageComplete
            ).Hash.ToLowerInvariant()
            $pgoStageCompleteText =
                [IO.File]::ReadAllText($pgoStageComplete)
            $e3CompleteContracts = [ordered]@{
                'schema' = 'wpe2444-pgo-engine-complete-v1'
                'profile' = 'bb10browser-2444-e3-pgo-use-r4'
                'stage' = 'e3-use'
                'engine_sha256' = $pgoSourceEngineSha256
                'build_manifest_sha256' = $pgoStageManifestSha256
                'artifact_gate_sha256' = $pgoStageArtifactGateSha256
                'rebuild_state_sha256' =
                    $pgoStageRebuildStateSha256
                'system_allocator_evidence_sha256' =
                    $pgoAllocatorEvidenceSha256
                'profile_policy' = 'general-web-v1'
                'jit_training_policy' = $expectedE3JitPolicy
                'jit_tier' = 'baseline'
                'jit_baseline_threshold' = '1000'
                'jit_dfg' = 'off'
                'jit_concurrent' = 'off'
                'jit_regexp' = 'off'
                'jsc_ram_mb' = '768'
                'ram_http_cache_limit_mb' = '192'
                'memory_resource_cache_mb' = '128'
                'page_cache' = 'on'
                'parent_e2_webkit_sha256' =
                    $expectedE2RepairEngineSha256
                'parent_e2_staged_webkit_sha256' =
                    $expectedE2RepairStagedEngineSha256
                'profdata_sha256' = $profdataSha256
                'promotion_manifest_sha256' =
                    $e3PgoProfileInputManifestSha256
                'e3_tool_bundle_sha256' =
                    $pgoStageToolsHashSha256
                'next_app_build_id' = 'B143'
                'next_app_purpose' = 'final-debug-release-bars'
                'status' = 'pass'
            }
            foreach ($e3CompleteContract in
                    $e3CompleteContracts.GetEnumerator()) {
                if ((Get-ExactManifestValue `
                            -Text $pgoStageCompleteText `
                            -Field $e3CompleteContract.Key `
                            -Context 'E3 completion evidence') -cne
                        "$($e3CompleteContract.Value)") {
                    throw (
                        'E3 completion evidence mismatch: ' +
                        $e3CompleteContract.Key
                    )
                }
            }
            foreach ($e3UnattendedCompleteContract in
                    $expectedE3UnattendedContracts.GetEnumerator()) {
                if ((Get-ExactManifestValue `
                            -Text $pgoStageCompleteText `
                            -Field $e3UnattendedCompleteContract.Key `
                            -Context 'E3 unattended completion evidence') -cne
                        "$($e3UnattendedCompleteContract.Value)") {
                    throw (
                        'E3 unattended completion evidence mismatch: ' +
                        $e3UnattendedCompleteContract.Key
                    )
                }
            }
            $e3CompleteManifestFields = [ordered]@{
                'unified_profile_use_preflight_sha256' =
                    'parent_e2_unified_preflight_sha256'
                'unified_profile_use_profdata_sha256' =
                    'parent_e2_unified_profdata_sha256'
                'e3_tool_git_head' = 'e3_tool_git_head'
                'e3_tool_tree' = 'e3_tool_tree'
                'unprofiled_warning_count' = 'unprofiled_warning_count'
                'missing_warning_count' = 'missing_warning_count'
                'unprofiled_warning_log_sha256' =
                    'unprofiled_warning_log_sha256'
                'missing_warning_log_sha256' =
                    'missing_warning_log_sha256'
            }
            foreach ($e3CompleteManifestField in
                    $e3CompleteManifestFields.GetEnumerator()) {
                if ((Get-ExactManifestValue `
                            -Text $pgoStageCompleteText `
                            -Field $e3CompleteManifestField.Key `
                            -Context 'E3 completion evidence') -cne
                        (Get-ExactManifestValue `
                            -Text $pgoStageManifestText `
                            -Field $e3CompleteManifestField.Value `
                            -Context 'E3 build manifest')) {
                    throw (
                        'E3 COMPLETE/build-manifest chain mismatch: ' +
                        $e3CompleteManifestField.Key
                    )
                }
            }
            $pgoStageCompleteStatus = 'pass'
            $pgoStageCompleteHashChain =
                'engine+manifest+gate+rebuild+allocator+profile-input-v1'
        }
        if ($RequireE2PgoGenerate) {
            $e2RecoveryContext =
                'E2 postbuild finalization manifest'
            $e2RecoveryText = [IO.File]::ReadAllText(
                $e2PostbuildFinalizationManifest)
            foreach ($recoveryContract in @(
                'schema=wpe2444-e2-postbuild-finalization-v1',
                'profile=bb10browser-2444-e2-pgo-generate-r3',
                'stage=e2-generate',
                'checkpoint=post-link-install-5771-of-5771',
                'recovery_reason=p4-tune-probe-missing-e2-stage-macro',
                'recovery_scope=postbuild-validation-only',
                'toolchain_mount=readonly',
                'source_mount=readonly',
                'deps_mount=readonly',
                'build_mount=readonly',
                'ccache_mount=readonly',
                'e1_artifacts_mount=readonly',
                'profile_runtime_mount=readonly',
                'profile_runtime_artifacts_mount=readonly',
                'compiled_project_root=readonly',
                'validator_project_root=readonly',
                'artifact_mount=writable-only-output',
                'network=none',
                'ninja_tool_mode=commands-only',
                'cmake_configure_invocations=0',
                'cmake_build_invocations=0',
                'cmake_install_invocations=0',
                'ninja_build_invocations=0',
                'ccache_invocations=1',
                'ccache_mode=disabled-passthrough',
                'ccache_cache_mutations=0',
                'engine_recompiled=0',
                'engine_relinked=0',
                'install_invoked=0',
                'status=pass'
            )) {
                $recoveryContractParts =
                    $recoveryContract.Split('=', 2)
                $actualRecoveryValue =
                    Get-ExactManifestValue `
                        -Text $e2RecoveryText `
                        -Field $recoveryContractParts[0] `
                        -Context $e2RecoveryContext
                if ($actualRecoveryValue -cne
                        $recoveryContractParts[1]) {
                    throw "E2 recovery contract mismatch: $($recoveryContractParts[0])"
                }
            }
            $compiledToolGitHead = Get-ExactManifestValue `
                -Text $e2RecoveryText `
                -Field 'compiled_tool_git_head' `
                -Context $e2RecoveryContext
            $compiledToolTree = Get-ExactManifestValue `
                -Text $e2RecoveryText `
                -Field 'compiled_tool_tree' `
                -Context $e2RecoveryContext
            $compiledToolBundleSha256 = Get-ExactManifestValue `
                -Text $e2RecoveryText `
                -Field 'compiled_tool_bundle_sha256' `
                -Context $e2RecoveryContext
            $pgoCompiledToolGitHead = $compiledToolGitHead
            $pgoCompiledToolTree = $compiledToolTree
            $pgoCompiledToolBundleSha256 =
                $compiledToolBundleSha256
            $pgoCompiledToolArchiveSha256 =
                Get-ExactManifestValue `
                    -Text $e2RecoveryText `
                    -Field 'compiled_tool_archive_sha256' `
                    -Context $e2RecoveryContext
            $pgoValidatorToolGitHead = Get-ExactManifestValue `
                -Text $e2RecoveryText `
                -Field 'validator_tool_git_head' `
                -Context $e2RecoveryContext
            $pgoValidatorToolTree = Get-ExactManifestValue `
                -Text $e2RecoveryText `
                -Field 'validator_tool_tree' `
                -Context $e2RecoveryContext
            $pgoValidatorToolBundleSha256 =
                Get-ExactManifestValue `
                    -Text $e2RecoveryText `
                    -Field 'validator_tool_bundle_sha256' `
                    -Context $e2RecoveryContext
            $pgoValidatorToolArchiveSha256 =
                Get-ExactManifestValue `
                    -Text $e2RecoveryText `
                    -Field 'validator_tool_archive_sha256' `
                    -Context $e2RecoveryContext
            foreach ($gitIdentity in @(
                $compiledToolGitHead,
                $compiledToolTree,
                $pgoValidatorToolGitHead,
                $pgoValidatorToolTree
            )) {
                if ($gitIdentity -cnotmatch '^[0-9a-f]{40}$') {
                    throw 'E2 recovery compiled/validator git identity is malformed'
                }
            }
            foreach ($shaIdentity in @(
                $compiledToolBundleSha256,
                $pgoCompiledToolArchiveSha256,
                $pgoValidatorToolBundleSha256,
                $pgoValidatorToolArchiveSha256
            )) {
                if ($shaIdentity -cnotmatch '^[0-9a-f]{64}$') {
                    throw 'E2 recovery compiled/validator SHA256 identity is malformed'
                }
            }
            if ($compiledToolGitHead -cne (
                        Get-ExactManifestValue `
                            -Text $pgoStageManifestText `
                            -Field 'tool_git_head' `
                            -Context 'E2 build manifest') -or
                    $compiledToolTree -cne (
                        Get-ExactManifestValue `
                            -Text $pgoStageManifestText `
                            -Field 'tool_tree' `
                            -Context 'E2 build manifest') -or
                    $compiledToolBundleSha256 -cne
                        $pgoToolBundleSha256 -or
                    $compiledToolBundleSha256 -cne (
                        Get-ExactManifestValue `
                            -Text $pgoStageArtifactGateText `
                            -Field 'tool_bundle_sha256' `
                            -Context 'E2 artifact gate')) {
                throw 'E2 compiled nine-tool identity changed during finalization'
            }
            foreach ($compiledEvidenceText in @(
                $pgoStageManifestText,
                $pgoStageArtifactGateText
            )) {
                if ($pgoCompiledToolArchiveSha256 -cne (
                        Get-ExactManifestValue `
                            -Text $compiledEvidenceText `
                            -Field 'compiled_tool_archive_sha256' `
                            -Context 'E2 compiled tool evidence')) {
                    throw 'E2 compiled tool archive identity is inconsistent'
                }
            }
            foreach ($validatorField in @(
                'validator_tool_git_head',
                'validator_tool_tree',
                'validator_tool_bundle_sha256',
                'validator_tool_archive_sha256'
            )) {
                $recoveryValidatorValue =
                    Get-ExactManifestValue `
                        -Text $e2RecoveryText `
                        -Field $validatorField `
                        -Context $e2RecoveryContext
                foreach ($validatorEvidenceText in @(
                    $pgoStageManifestText,
                    $pgoStageArtifactGateText
                )) {
                    if ($recoveryValidatorValue -cne (
                            Get-ExactManifestValue `
                                -Text $validatorEvidenceText `
                                -Field $validatorField `
                                -Context 'E2 validator evidence')) {
                        throw "E2 validator identity is inconsistent: $validatorField"
                    }
                }
            }
            $e2PostbuildFinalizationManifestSha256 = (
                Get-FileHash -Algorithm SHA256 `
                    $e2PostbuildFinalizationManifest
            ).Hash.ToLowerInvariant()
            foreach ($recoveryEvidenceText in @(
                $pgoStageManifestText,
                $pgoStageArtifactGateText
            )) {
                if ($e2PostbuildFinalizationManifestSha256 -cne (
                        Get-ExactManifestValue `
                            -Text $recoveryEvidenceText `
                            -Field 'postbuild_finalization_manifest_sha256' `
                            -Context 'E2 recovery evidence') -or
                        (Get-ExactManifestValue `
                            -Text $recoveryEvidenceText `
                            -Field 'engine_recompiled_during_finalization' `
                            -Context 'E2 recovery evidence') -cne '0') {
                    throw 'E2 postbuild finalization provenance is inconsistent'
                }
            }
            $pgoEngineRecompiledDuringFinalization = '0'
            $stagedWebProcess = Join-Path $staging `
                'libexec\wpe-webkit-2.0\WPEWebProcess.bin'
            $stagedNetworkProcess = Join-Path $staging `
                'libexec\wpe-webkit-2.0\WPENetworkProcess.bin'
            $stagedWebProcessSha256 = (
                Get-FileHash -Algorithm SHA256 $stagedWebProcess
            ).Hash.ToLowerInvariant()
            $stagedNetworkProcessSha256 = (
                Get-FileHash -Algorithm SHA256 $stagedNetworkProcess
            ).Hash.ToLowerInvariant()
            if ((Get-ExactManifestValue `
                        -Text $e2RecoveryText `
                        -Field 'engine_sha256' `
                        -Context $e2RecoveryContext) -cne
                    $pgoSourceEngineSha256 -or
                    (Get-ExactManifestValue `
                        -Text $e2RecoveryText `
                        -Field 'web_process_sha256' `
                        -Context $e2RecoveryContext) -cne
                    $stagedWebProcessSha256 -or
                    (Get-ExactManifestValue `
                        -Text $e2RecoveryText `
                        -Field 'network_process_sha256' `
                        -Context $e2RecoveryContext) -cne
                    $stagedNetworkProcessSha256) {
                throw 'E2 recovery engine/process hashes do not match staged inputs'
            }
        }
        $pgoParentE1LineageOverlayText =
            [IO.File]::ReadAllText($pgoParentE1LineageOverlay)
        $pgoCurrentEngineAuthority =
            "$pgoStageManifestName+$pgoStageArtifactGateName+" +
            "$pgoStageLibraryHashName"
        $pgoParentOverlayGates = @(
            'schema=bb10browser44-pgo-parent-e1-lineage-overlay-v1',
            "stage=$pgoStage",
            'policy=pgo-stage-current-engine-authority+exact-e1-historical-lineage-only',
            "parent_e1_artifact_volume=$expectedParentE1ArtifactVolume",
            "parent_e1_git_head=$parentE1GitHead",
            "parent_e1_webkit_sha256=$parentE1WebKitSha256",
            "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256",
            "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256",
            "historical_v11_engine_sha256=$expectedPgoHistoricalV11EngineSha256",
            "historical_v12_v20_engine_sha256=$expectedPgoHistoricalV12V20EngineSha256",
            "historical_worker_engine_sha256=$expectedPgoHistoricalWorkerEngineSha256",
            "historical_messageport_engine_sha256=$expectedPgoHistoricalMessagePortEngineSha256",
            "historical_short_digest_engine_sha256=$expectedPgoHistoricalShortDigestEngineSha256",
            "historical_flat_shm_engine_sha256=$expectedPgoHistoricalFlatShmEngineSha256",
            'historical_lineage_file_count=29',
            "current_engine_sha256=$pgoSourceEngineSha256",
            'current_engine_marker_scope=v12-v20+worker-messageport+short-digest+flat-shm',
            'status=pass'
        )
        if ($RequireE3PgoUse) {
            $pgoCurrentEngineAuthority =
                "$pgoStageManifestName+$pgoStageArtifactGateName+" +
                "$pgoStageCompleteName+$pgoStageRebuildStateName+" +
                "$pgoStageLibraryHashName"
            $pgoParentOverlayGates += @(
                "e3_complete=$pgoStageCompleteName",
                "e3_complete_sha256=$pgoStageCompleteSha256",
                "e3_rebuild_state=$pgoStageRebuildStateName",
                "e3_rebuild_state_sha256=$pgoStageRebuildStateSha256"
            )
        }
        $pgoParentOverlayGates +=
            "current_engine_authority=$pgoCurrentEngineAuthority"
        foreach ($pgoParentOverlayGate in $pgoParentOverlayGates) {
            if ($pgoParentE1LineageOverlayText -notmatch
                    "(?m)^$([regex]::Escape($pgoParentOverlayGate))\s*$") {
                throw "PGO parent E1 lineage overlay gate is missing: $pgoParentOverlayGate"
            }
            $pgoParentOverlayField =
                $pgoParentOverlayGate.Split('=', 2)[0]
            if ([regex]::Matches(
                    $pgoParentE1LineageOverlayText,
                    "(?m)^$([regex]::Escape($pgoParentOverlayField))=[^\r\n]*\r?$"
                ).Count -ne 1) {
                throw "PGO parent E1 lineage overlay field is not unique: $pgoParentOverlayField"
            }
        }
        $pgoParentE1LineageOverlaySha256 = (
            Get-FileHash -Algorithm SHA256 `
                $pgoParentE1LineageOverlay
        ).Hash.ToLowerInvariant()
        foreach ($e1ComponentHashName in $e1ComponentHashNames) {
            $e1ComponentHashPath = Join-Path $staging `
                "lib\build-provenance\$e1ComponentHashName"
            $e1ComponentEngineRows = @(Get-Content $e1ComponentHashPath |
                Where-Object {
                    $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
                })
            if ($e1ComponentEngineRows.Count -ne 1) {
                throw "Integrated component SHA256 must identify one engine DSO: $e1ComponentHashName"
            }
            $e1ComponentEngineSha256 = ([regex]::Match(
                $e1ComponentEngineRows[0],
                '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
            if ($e1ComponentEngineSha256 -cne
                    $pgoSourceEngineSha256) {
                throw "Integrated component SHA256 does not match the active candidate: $e1ComponentHashName"
            }
        }
        foreach ($integratedComponentContract in @(
            @('QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt',
                'source_prerequisites=qnx-worker-microtask-v1+qnx-messageport-v1',
                'worker_microtask_budget=self-replenishing-chain-env-0-128-256-512-default-0',
                'messageport_handler_coalescing=default-off-env-1-opt-in'),
            @('QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt',
                'runtime_default=all-performance-policies-off',
                'style_cache_entries=default-1024-range-1024..4096',
                'selector_cache_entries=default-512-range-512..2048'),
            @('KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt',
                'runtime_default=off',
                'state_header_forwarding=wtf-public-headers-verified',
                'forwarding_header_sync=content-verified-copy-if-different-before-build',
                'wtf_state_header_forwarding=match-source',
                'nicosia_scene_private_header_forwarding=match-source',
                'forwarding_header_timestamp_dependency=not-trusted',
                'observation_gate=metrics-or-priority',
                'functional_policy_gate=priority-only',
                'state_contract=separate-fixed-384-byte-k1-kc1-ka1',
                'state_slots=input-offset-0-commit-offset-128-ack-offset-256-128-bytes-each',
                'event_attribution=newest-only-wall-age-to-monotonic-default-32ms-match'),
            @('WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt',
                'runtime_default=off',
                'payload=url-dom-text-script-source-none'),
            @('QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt',
                'parent=e1-worker-dom-keyboard-telemetry-integrated-source-lineage',
                'runtime_default=diagnostics-off',
                'error_and_crash_reporting=retained')
        )) {
            $integratedComponentContractText = [IO.File]::ReadAllText(
                (Join-Path $staging `
                    "lib\build-provenance\$($integratedComponentContract[0])"))
            for ($integratedGateIndex = 1;
                    $integratedGateIndex -lt
                        $integratedComponentContract.Count;
                    $integratedGateIndex++) {
                $integratedComponentGate =
                    $integratedComponentContract[$integratedGateIndex]
                if ($integratedComponentContractText -notmatch
                        "(?m)^$([regex]::Escape($integratedComponentGate))\s*$") {
                    throw "Required integrated component contract is missing: $integratedComponentGate"
                }
            }
        }
        $pgoStageManifestSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageManifest
        ).Hash.ToLowerInvariant()
        $pgoStageArtifactGateSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageArtifactGate
        ).Hash.ToLowerInvariant()
        $pgoStageLibraryHashSha256 = (
            Get-FileHash -Algorithm SHA256 $pgoStageLibraryHash
        ).Hash.ToLowerInvariant()
    }

    $pgoStagedRows = @(Get-Content $pgoStageStagedHash |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\s*$'
        })
    if ($pgoStagedRows.Count -ne 1) {
        throw 'Integrated staged SHA256 must identify one packaged engine DSO'
    }
    $pgoStagedEngineSha256 = ([regex]::Match(
        $pgoStagedRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    if ($pgoStagedEngineSha256 -cne
            $actualStagedWebKitSha256) {
        throw 'Integrated staged SHA256 does not match the packaged engine'
    }
    if ($RequireE2PgoGenerate -and
            $pgoStagedEngineSha256 -cne
                $expectedE2RepairStagedEngineSha256) {
        throw 'E2 r4 packaged engine is not the deterministic strip of the pinned repair engine'
    }
    $pgoStageStagedHashSha256 = (
        Get-FileHash -Algorithm SHA256 $pgoStageStagedHash
    ).Hash.ToLowerInvariant()

    function Assert-IntegratedProfileElf {
        param(
            [Parameter(Mandatory = $true)]
            [string]$Path,
            [Parameter(Mandatory = $true)]
            [string]$Label,
            [switch]$RequireStaticProfileRuntime
        )

        $pgoSections = (& $readelf -SW $Path) -join "`n"
        if ($LASTEXITCODE -ne 0) {
            throw "Integrated ELF section audit failed: $Label"
        }
        $pgoSymbols = (& $readelf -Ws $Path) -join "`n"
        if ($LASTEXITCODE -ne 0) {
            throw "Integrated ELF symbol audit failed: $Label"
        }
        $pgoDynamic = (& $readelf -d $Path) -join "`n"
        if ($LASTEXITCODE -ne 0) {
            throw "Integrated ELF dynamic dependency audit failed: $Label"
        }
        if ($pgoSymbols -match
                '(?im)^.*\bUND\b.*\b__llvm_profile[A-Za-z0-9_]*\b') {
            throw "Integrated ELF has an unresolved LLVM profile symbol: $Label"
        }
        if ($pgoDynamic -match
                '(?im)\(NEEDED\).*Shared library: \[[^\]]*(?:clang_rt|profile)[^\]]*\]') {
            throw "Integrated ELF dynamically depends on a profile runtime: $Label"
        }
        if ($RequireE2PgoGenerate) {
            foreach ($pgoRequiredSection in @(
                '__llvm_prf_cnts',
                '__llvm_prf_data',
                '__llvm_prf_names'
            )) {
                if ($pgoSections -notmatch
                        [regex]::Escape($pgoRequiredSection)) {
                    throw "E2 ELF is missing profile section $pgoRequiredSection`: $Label"
                }
            }
            if ($RequireStaticProfileRuntime -and $pgoSymbols -notmatch
                    '(?im)^\s*\d+:\s+[0-9a-f]+\s+\d+\s+\S+\s+\S+\s+\S+\s+(?!UND\b)\S+\s+__llvm_profile_runtime(?:@.*)?\s*$') {
                throw "E2 ELF is missing its static profile runtime definition: $Label"
            }
        } elseif ($pgoSections -match
                '(?i)__llvm_(?:prf|cov)' -or
                $pgoSymbols -match '(?i)__llvm_profile') {
            throw "E1/E3 ELF contains profile-generation sections or runtime symbols: $Label"
        }
    }

    Assert-BarArchiveAssetExact `
        -Asset 'native/lib/libWPEWebKit-2.0.so.1' `
        -Label 'Integrated WebKit ELF'
    Assert-IntegratedProfileElf -Path $stagedWebKit `
        -Label 'lib/libWPEWebKit-2.0.so.1'
    foreach ($pgoProcessBinaryName in @(
        'WPEWebProcess.bin',
        'WPENetworkProcess.bin'
    )) {
        $pgoProcessBinary = Join-Path $staging `
            "libexec\wpe-webkit-2.0\$pgoProcessBinaryName"
        if (-not (Test-Path $pgoProcessBinary)) {
            throw "Integrated process ELF is missing: $pgoProcessBinaryName"
        }
        Assert-BarArchiveAssetExact `
            -Asset "native/libexec/wpe-webkit-2.0/$pgoProcessBinaryName" `
            -Label 'Integrated process ELF'
        Assert-IntegratedProfileElf -Path $pgoProcessBinary `
            -Label "libexec/wpe-webkit-2.0/$pgoProcessBinaryName" `
            -RequireStaticProfileRuntime:$RequireE2PgoGenerate
    }
} else {
    $unexpectedIntegratedEvidenceNames = @(
        $integratedTopEvidenceNames +
        $integratedStagedHashNames +
        @($e3PgoProfileInputEvidenceName)
    )
    foreach ($unexpectedIntegratedEvidenceName in
            $unexpectedIntegratedEvidenceNames) {
        $unexpectedIntegratedEvidence = Join-Path $staging `
            "lib\build-provenance\$unexpectedIntegratedEvidenceName"
        if ((Test-Path $unexpectedIntegratedEvidence) -or
                (Test-BarArchiveAssetExact -Asset `
                    "native/lib/build-provenance/$unexpectedIntegratedEvidenceName")) {
            throw "Integrated evidence is present without an integrated stage: $unexpectedIntegratedEvidenceName"
        }
    }
}
$requiredScrollPriorityValue = if ($RequireScrollPriorityV12) { '1' } else { '0' }
$requiredQnxInteractiveV13Value = if ($RequireQnxInteractiveQoSV13) { '1' } else { '0' }
$requiredKineticRecoveryV14Value = if ($RequireKineticRecoveryV14) { '1' } else { '0' }
$requiredIdleCompositorV15Value = if ($RequireIdleCompositorV15) { '1' } else { '0' }
$requiredKineticProgressV16Value = if ($RequireKineticProgressV16) { '1' } else { '0' }
$requiredInputPriorityV17Value = if ($RequireInputPriorityV17) { '1' } else { '0' }
$requiredMotionIsolationV18Value = if ($RequireMotionIsolationV18) { '1' } else { '0' }
$requiredScrollQueueV19Value = if ($RequireScrollQueueV19) { '1' } else { '0' }
$requiredInputGateV20Value = if ($RequireInputGateV20) { '1' } else { '0' }
$requiredWorkerMicrotaskFairnessV1Value = if ($RequireWorkerMicrotaskFairnessV1) { '1' } else { '0' }
$requiredQnxMessagePortDispatchV1Value = if ($RequireQnxMessagePortDispatchV1) { '1' } else { '0' }
$requiredQnxShortDigestV1Value = if ($RequireQnxShortDigestV1) { '1' } else { '0' }
$requiredQnxFlatShmCacheV1Value = if ($RequireQnxFlatShmCacheV1) { '1' } else { '0' }
$requiredJscO3V1Value = if ($RequireJscO3V1) { '1' } else { '0' }
$requiredQnxArmJitGateV1Value = if ($RequireQnxArmJitGateV1) { '1' } else { '0' }
$requiredQnxLaunchFailureV1Value = if ($RequireQnxLaunchFailureV1) { '1' } else { '0' }
$requiredQnxSoftfpJitAbiV1Value = if ($RequireQnxSoftfpJitAbiV1) { '1' } else { '0' }
$requiredE1IntegratedValue = if ($RequireE1Integrated) { '1' } else { '0' }
$requiredE2PgoGenerateValue = if ($RequireE2PgoGenerate) { '1' } else { '0' }
$requiredE3PgoUseValue = if ($RequireE3PgoUse) { '1' } else { '0' }
$expectedE3ArtifactLabelContract = if ($RequireE3PgoUse) {
    'e3-r4-producer-required-labels-v2'
} else {
    'none'
}
$expectedE3RuntimeJitOverlay = if ($RequireE3PgoUse) {
    'e3-final-hot-baseline-v1'
} else {
    'none'
}
$expectedE3RuntimeJitPolicy = if ($RequireE3PgoUse) {
    $expectedE3JitPolicy
} else {
    'none'
}
$expectedE3RuntimeJscJit =
    $(if ($RequireE3PgoUse) { 'baseline' } else { 'none' })
$expectedE3RuntimeJscConcurrentJit =
    $(if ($RequireE3PgoUse) { 'off' } else { 'none' })
$expectedE3RuntimeJscRegexpJit =
    $(if ($RequireE3PgoUse) { 'off' } else { 'none' })
$expectedE3RuntimeJscBaselineThreshold =
    $(if ($RequireE3PgoUse) { '1000' } else { 'none' })
$expectedE3RuntimeJscJitScale =
    $(if ($RequireE3PgoUse) { '100' } else { 'none' })
$expectedE3RuntimeJscRam =
    $(if ($RequireE3PgoUse) { '768' } else { 'none' })
$requiredPgoPackageInputs = @(
    'container_image=bb10browser-clang17-qnx:2444-r1',
    'container_image_id=sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba',
    "require_e1_integrated=$requiredE1IntegratedValue",
    "require_e2_pgo_generate=$requiredE2PgoGenerateValue",
    "require_e3_pgo_use=$requiredE3PgoUseValue",
    "pgo_stage=$pgoStage",
    "pgo_mode=$pgoMode",
    "pgo_profile_pattern=$pgoProfilePattern",
    "pgo_session=$pgoSessionValue",
    "pgo_profile_file=$pgoProfileFile",
    "profile_runtime_sha256=$pgoProfileRuntimeSha256",
    "profdata_sha256=$profdataSha256",
    "e3_pgo_profile_input_manifest=$e3PgoProfileInputManifestName",
    "e3_pgo_profile_input_manifest_sha256=$e3PgoProfileInputManifestSha256",
    "parent_e1_git_head=$parentE1GitHead",
    "parent_e1_webkit_sha256=$parentE1WebKitSha256",
    "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256",
    "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256",
    "pgo_parent_e1_artifact_volume=$pgoParentE1ArtifactVolumeRecorded",
    "pgo_parent_e1_lineage_overlay=$pgoParentE1LineageOverlayName",
    "pgo_parent_e1_lineage_overlay_sha256=$pgoParentE1LineageOverlaySha256",
    "parent_e2_webkit_sha256=$parentE2WebKitSha256",
    "parent_e2_staged_webkit_sha256=$parentE2StagedWebKitSha256",
    "parent_e2_build_manifest_sha256=$parentE2BuildManifestSha256",
    "parent_e2_artifact_gate_sha256=$parentE2ArtifactGateSha256",
    "parent_e2_allocator_evidence_sha256=$parentE2AllocatorEvidenceSha256",
    "pgo_stage_manifest=$pgoStageManifestName",
    "pgo_stage_manifest_sha256=$pgoStageManifestSha256",
    "pgo_stage_artifact_gate=$pgoStageArtifactGateName",
    "pgo_stage_artifact_gate_sha256=$pgoStageArtifactGateSha256",
    "pgo_stage_complete=$pgoStageCompleteName",
    "pgo_stage_complete_sha256=$pgoStageCompleteSha256",
    "pgo_stage_complete_status=$pgoStageCompleteStatus",
    "pgo_stage_complete_hash_chain=$pgoStageCompleteHashChain",
    "pgo_stage_rebuild_state=$pgoStageRebuildStateName",
    "pgo_stage_rebuild_state_sha256=$pgoStageRebuildStateSha256",
    "pgo_stage_library_hash_manifest=$pgoStageLibraryHashName",
    "pgo_stage_library_hash_manifest_sha256=$pgoStageLibraryHashSha256",
    "pgo_stage_source_engine_sha256=$pgoSourceEngineSha256",
    "pgo_stage_staged_hash_manifest=$pgoStageStagedHashName",
    "pgo_stage_staged_hash_manifest_sha256=$pgoStageStagedHashSha256",
    "pgo_stage_staged_engine_sha256=$pgoStagedEngineSha256",
    "pgo_stage_tools_hash_manifest=$pgoStageToolsHashName",
    "pgo_stage_tools_hash_manifest_sha256=$pgoStageToolsHashSha256",
    "pgo_tool_bundle_sha256=$pgoToolBundleSha256",
    "pgo_active_authority=$pgoActiveAuthority",
    "e2_repair_complete=$e2RepairCompleteName",
    "e2_repair_complete_sha256=$e2RepairCompleteSha256",
    "e2_repair_profile=$e2RepairProfile",
    "e2_repair_source_tree_sha256=$e2RepairSourceTreeSha256",
    "e2_repair_build_checkpoint_sha256=$e2RepairBuildCheckpointSha256",
    "e2_repair_active_engine_sha256=$e2RepairActiveEngineSha256",
    "e2_repair_active_web_process_sha256=$e2RepairActiveWebProcessSha256",
    "e2_repair_active_network_process_sha256=$e2RepairActiveNetworkProcessSha256",
    "e2_repair_active_injected_bundle_sha256=$e2RepairActiveInjectedBundleSha256",
    "e2_repair_parent_r3_evidence_index=$e2RepairParentR3EvidenceIndex",
    "e2_repair_parent_r3_evidence_index_sha256=$e2RepairParentR3EvidenceIndexSha256",
    "e2_repair_parent_r3_archive_entry_count=$e2RepairParentR3ArchiveEntryCount",
    "e2_repair_parent_r3_archive_tree_sha256=$e2RepairParentR3ArchiveTreeSha256",
    "e2_repair_tool_git_head=$e2RepairToolGitHead",
    "e2_repair_tool_tree=$e2RepairToolTree",
    "e2_repair_tool_bundle_sha256=$e2RepairToolBundleSha256",
    "e2_repair_tool_archive_sha256=$e2RepairToolArchiveSha256",
    "e2_repair_volume_owner=$e2RepairVolumeOwner",
    "e2_parent_r3_volume_owner=$e2ParentR3VolumeOwner",
    "e2_repair_shell_sha256=$e2RepairShellSha256",
    "e2_repair_engine_recompiled=$e2RepairEngineRecompiled",
    "e2_repair_engine_relinked=$e2RepairEngineRelinked",
    "e2_repair_explicit_profile_dump=$e2RepairExplicitProfileDump",
    "e2_parent_r3_evidence_role=$e2ParentR3EvidenceRole",
    "e2_parent_r3_profile=$e2ParentR3Profile",
    "e2_parent_r3_engine_sha256=$e2ParentR3EngineSha256",
    "e2_parent_r3_web_process_sha256=$e2ParentR3WebProcessSha256",
    "e2_parent_r3_network_process_sha256=$e2ParentR3NetworkProcessSha256",
    "e2_parent_r3_build_manifest=$e2ParentR3BuildManifestName",
    "e2_parent_r3_build_manifest_sha256=$e2ParentR3BuildManifestSha256",
    "e2_parent_r3_artifact_gate=$e2ParentR3ArtifactGateName",
    "e2_parent_r3_artifact_gate_sha256=$e2ParentR3ArtifactGateSha256",
    "e2_parent_r3_complete=$e2ParentR3CompleteName",
    "e2_parent_r3_complete_sha256=$e2ParentR3CompleteSha256",
    "e2_parent_r3_postbuild=$e2ParentR3PostbuildName",
    "e2_parent_r3_postbuild_sha256=$e2ParentR3PostbuildSha256",
    "e2_parent_r3_library_hash_manifest=$e2ParentR3LibraryHashName",
    "e2_parent_r3_library_hash_manifest_sha256=$e2ParentR3LibraryHashSha256",
    "e2_parent_r3_tools_hash_manifest=$e2ParentR3ToolsHashName",
    "e2_parent_r3_tools_hash_manifest_sha256=$e2ParentR3ToolsHashSha256",
    "e2_parent_r3_component_hash_policy=$e2ParentR3ComponentHashPolicy",
    "pgo_compiled_tool_git_head=$pgoCompiledToolGitHead",
    "pgo_compiled_tool_tree=$pgoCompiledToolTree",
    "pgo_compiled_tool_bundle_sha256=$pgoCompiledToolBundleSha256",
    "pgo_compiled_tool_archive_sha256=$pgoCompiledToolArchiveSha256",
    "pgo_validator_tool_git_head=$pgoValidatorToolGitHead",
    "pgo_validator_tool_tree=$pgoValidatorToolTree",
    "pgo_validator_tool_bundle_sha256=$pgoValidatorToolBundleSha256",
    "pgo_validator_tool_archive_sha256=$pgoValidatorToolArchiveSha256",
    "pgo_engine_recompiled_during_finalization=$pgoEngineRecompiledDuringFinalization",
    "e2_postbuild_finalization_manifest=$e2PostbuildFinalizationManifestName",
    "e2_postbuild_finalization_manifest_sha256=$e2PostbuildFinalizationManifestSha256",
    "pgo_profile_promotion_schema=$pgoProfilePromotionSchema",
    "collection_mode=$pgoCollectionMode",
    "collection_policy=$pgoCollectionPolicy",
    "promotion_scope=$pgoPromotionScope",
    "canonical_promotion_allowed=$pgoCanonicalPromotionAllowed",
    "release_candidate_merge_eligible=$pgoReleaseCandidateMergeEligible",
    "debug_candidate_merge_eligible=$pgoDebugCandidateMergeEligible",
    "explicit_unattended_promotion_authorized=$pgoExplicitUnattendedPromotionAuthorized",
    "promotion_authorization=$pgoPromotionAuthorization",
    "interaction_scope=$pgoInteractionScope",
    "operator_interaction_requested=$pgoOperatorInteractionRequested",
    "manual_attestation_required=$pgoManualAttestationRequired",
    "collector_input_injected=$pgoCollectorInputInjected",
    "physical_user_interaction_observed=$pgoPhysicalUserInteractionObserved",
    "navigation_completion_verified=$pgoNavigationCompletionVerified",
    "local_fixture_in_page_synthetic_events=$pgoLocalFixtureInPageSyntheticEvents",
    "jit_training_policy=$pgoJitTrainingPolicy",
    "jit_tier=$pgoJitTier",
    "jit_baseline_threshold=$pgoJitBaselineThreshold",
    "jit_dfg=$pgoJitDfg",
    "jit_concurrent=$pgoJitConcurrent",
    "jit_regexp=$pgoJitRegexp",
    "e3_artifact_label_contract=$expectedE3ArtifactLabelContract",
    "e3_runtime_jit_overlay=$expectedE3RuntimeJitOverlay",
    "e3_runtime_jit_policy=$expectedE3RuntimeJitPolicy",
    "e3_runtime_jsc_jit=$expectedE3RuntimeJscJit",
    "e3_runtime_jsc_concurrent_jit=$expectedE3RuntimeJscConcurrentJit",
    "e3_runtime_jsc_regexp_jit=$expectedE3RuntimeJscRegexpJit",
    "e3_runtime_jsc_baseline_threshold=$expectedE3RuntimeJscBaselineThreshold",
    "e3_runtime_jsc_jit_scale=$expectedE3RuntimeJscJitScale",
    "e3_runtime_jsc_ram=$expectedE3RuntimeJscRam",
    "jsc_ram_mb=$pgoJscRamMb",
    "ram_http_cache_limit_mb=$pgoRamHttpCacheLimitMb",
    "memory_resource_cache_mb=$pgoMemoryResourceCacheMb",
    "page_cache=$pgoPageCache",
    "pgo_shipped_elf_count=$pgoShippedElfCount",
    "pgo_validated_elf_count=$pgoValidatedElfCount",
    "pgo_allocator_policy=$pgoAllocatorPolicy",
    "pgo_allocator_evidence=$pgoAllocatorEvidenceRecordedName",
    "pgo_allocator_evidence_sha256=$pgoAllocatorEvidenceSha256",
    "pgo_allocator_evidence_role=$pgoAllocatorEvidenceRole"
)
if ($RequireE1AppOnlyHotBaseline) {
    $requiredPgoPackageInputs += @(
        'require_e1_app_only_hot_baseline=1',
        'e1_app_only_runtime_jit_overlay=e1-app-only-hot-baseline-v1',
        "e1_app_only_runtime_jit_policy=$expectedE3JitPolicy",
        'e1_app_only_runtime_jsc_jit=baseline',
        'e1_app_only_runtime_jsc_concurrent_jit=off',
        'e1_app_only_runtime_jsc_regexp_jit=off',
        'e1_app_only_runtime_jsc_baseline_threshold=1000',
        'e1_app_only_runtime_jsc_jit_scale=100',
        'e1_app_only_runtime_jsc_ram=768',
        "artifact_volume=$expectedE1AppOnlyArtifactVolume",
        "deps_volume=$expectedE1AppOnlyDepsVolume"
    )
}
elseif ($RequireE2PgoGenerate) {
    $requiredPgoPackageInputs += @(
        "artifact_volume=$expectedE2ArtifactVolume",
        "deps_volume=$expectedE2DepsVolume"
    )
}
elseif ($RequireE3PgoUse) {
    $requiredPgoPackageInputs += @(
        "artifact_volume=$expectedE3ArtifactVolume",
        "deps_volume=$expectedE3DepsVolume"
    )
}
if (-not $RequireE3PgoUse) {
    $requiredPgoPackageInputs += @(
        'e3_artifact_volume_owner=none',
        'e3_artifact_tool_archive_sha256=none'
    )
}
$packageInputRows = @(Get-Content $packageInputs)
$disabledE1AppOnlyPackageInputs = @(
    'require_e1_app_only_hot_baseline=0',
    'e1_app_only_runtime_jit_overlay=none',
    'e1_app_only_runtime_jit_policy=none',
    'e1_app_only_runtime_jsc_jit=none',
    'e1_app_only_runtime_jsc_concurrent_jit=none',
    'e1_app_only_runtime_jsc_regexp_jit=none',
    'e1_app_only_runtime_jsc_baseline_threshold=none',
    'e1_app_only_runtime_jsc_jit_scale=none',
    'e1_app_only_runtime_jsc_ram=none'
)
$e1AppOnlyPackageInputKeys = @(
    $disabledE1AppOnlyPackageInputs | ForEach-Object {
        $_.Split('=', 2)[0]
    }
)
$presentE1AppOnlyPackageInputRows = @(
    $packageInputRows | Where-Object {
        $e1AppOnlyPackageInputKeys -ccontains $_.Split('=', 2)[0]
    }
)
if (-not $RequireE1AppOnlyHotBaseline -and
        ($ExpectedBuildId -ge 147 -or
            $presentE1AppOnlyPackageInputRows.Count -gt 0)) {
    $requiredPgoPackageInputs += $disabledE1AppOnlyPackageInputs
}
$hotBaselineEnabled =
    $RequireE1AppOnlyHotBaseline -or $RequireE3PgoUse
$expectedHotBaselinePackageInputs = if ($hotBaselineEnabled) {
    @(
        "hot_baseline_settings_sha256=$expectedHotBaselineSettingsSha256",
        "hot_baseline_settings_bytes=$expectedHotBaselineSettingsBytes"
    )
}
else {
    @(
        'hot_baseline_settings_sha256=none',
        'hot_baseline_settings_bytes=none'
    )
}
$hotBaselinePackageInputKeys = @(
    $expectedHotBaselinePackageInputs | ForEach-Object {
        $_.Split('=', 2)[0]
    }
)
$presentHotBaselinePackageInputRows = @(
    $packageInputRows | Where-Object {
        $hotBaselinePackageInputKeys -ccontains $_.Split('=', 2)[0]
    }
)
if ($ExpectedBuildId -ge 147 -or
        $RequireE1AppOnlyHotBaseline -or
        $presentHotBaselinePackageInputRows.Count -gt 0) {
    $requiredPgoPackageInputs += $expectedHotBaselinePackageInputs
}
if ($hotBaselineEnabled -and
        ($ExpectedBuildId -ge 147 -or
            $RequireE1AppOnlyHotBaseline -or
            $presentHotBaselinePackageInputRows.Count -gt 0)) {
    $actualHotBaselineSettingsSha256 =
        $settingsHash.ToLowerInvariant()
    $actualHotBaselineSettingsBytes = (
        Get-Item -LiteralPath (Join-Path $staging 'data\settings.conf')
    ).Length
    if ($actualHotBaselineSettingsSha256 -cne
            $expectedHotBaselineSettingsSha256 -or
            $actualHotBaselineSettingsBytes -ne
                $expectedHotBaselineSettingsBytes) {
        throw (
            'Packaged hot-baseline settings identity mismatch: ' +
            "expected_sha256=$expectedHotBaselineSettingsSha256 " +
            "actual_sha256=$actualHotBaselineSettingsSha256 " +
            "expected_bytes=$expectedHotBaselineSettingsBytes " +
            "actual_bytes=$actualHotBaselineSettingsBytes"
        )
    }
}
if ($RequireE3PgoUse) {
    $e3ArtifactVolumeOwnerRows = @($packageInputRows | Where-Object {
        $_ -cmatch '^e3_artifact_volume_owner='
    })
    $e3ArtifactToolArchiveRows = @($packageInputRows | Where-Object {
        $_ -cmatch '^e3_artifact_tool_archive_sha256='
    })
    if ($e3ArtifactVolumeOwnerRows.Count -ne 1 -or
            $e3ArtifactVolumeOwnerRows[0] -cnotmatch
                '^e3_artifact_volume_owner=[0-9a-f]{32}$' -or
            $e3ArtifactToolArchiveRows.Count -ne 1 -or
            $e3ArtifactToolArchiveRows[0] -cnotmatch
                '^e3_artifact_tool_archive_sha256=[0-9a-f]{64}$') {
        throw 'Packaged E3 artifact producer owner/tool-archive provenance is malformed'
    }
}
$appCommitRows = @($packageInputRows | Where-Object {
    $_ -cmatch '^app_commit='
})
$appCommitMatch = if ($appCommitRows.Count -eq 1) {
    [regex]::Match(
        $appCommitRows[0],
        '^app_commit=([0-9a-f]{40})$')
}
else {
    $null
}
if ($null -eq $appCommitMatch -or
        -not $appCommitMatch.Success) {
    throw 'Packaged PACKAGE_INPUTS must identify exactly one canonical pinned app commit'
}
$claimedAppCommit = $appCommitMatch.Groups[1].Value
$claimedAppCommitSpec = $claimedAppCommit + '^{commit}'
& git -C $root cat-file -e $claimedAppCommitSpec
if ($LASTEXITCODE -ne 0) {
    throw "Packaged pinned app commit is not present in the app repository: $claimedAppCommit"
}
function Get-PinnedAppSourceBytes {
    param(
        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[A-Za-z0-9._/-]+$')]
        [string]$GitPath
    )

    # Native-command stdout is decoded through the Windows PowerShell 5.1
    # console code page. That path is unsuitable for a cryptographic blob
    # identity because a UTF-8 comment can be replaced before hashing. Read
    # git cat-file's stdout stream directly so every committed byte survives.
    $blobSpec = "${claimedAppCommit}:$GitPath"
    $startInfo = [Diagnostics.ProcessStartInfo]::new()
    $startInfo.FileName = 'git.exe'
    $startInfo.Arguments = "cat-file blob $blobSpec"
    $startInfo.WorkingDirectory = $root
    $startInfo.UseShellExecute = $false
    $startInfo.CreateNoWindow = $true
    $startInfo.RedirectStandardOutput = $true
    $startInfo.RedirectStandardError = $true
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $startInfo
    $memoryStream = [IO.MemoryStream]::new()
    try {
        if (-not $process.Start()) {
            throw "Could not start git cat-file for pinned blob: $blobSpec"
        }
        $standardErrorTask = $process.StandardError.ReadToEndAsync()
        $process.StandardOutput.BaseStream.CopyTo($memoryStream)
        $process.WaitForExit()
        $standardError = $standardErrorTask.Result
        if ($process.ExitCode -ne 0) {
            throw (
                "Could not read raw pinned app source blob: $blobSpec " +
                "exit=$($process.ExitCode) stderr=$($standardError.Trim())"
            )
        }
        $blobBytes = $memoryStream.ToArray()
    }
    finally {
        $memoryStream.Dispose()
        $process.Dispose()
    }
    return ,$blobBytes
}
function Get-PinnedAppSourceText {
    param(
        [Parameter(Mandatory = $true)]
        [ValidatePattern('^[A-Za-z0-9._/-]+$')]
        [string]$GitPath
    )

    $blobSpec = "${claimedAppCommit}:$GitPath"
    $sourceRows = @(& git -C $root show $blobSpec)
    if ($LASTEXITCODE -ne 0) {
        throw "Could not read pinned app source blob: $blobSpec"
    }
    return ($sourceRows -join "`n")
}
$packageDescriptorNameRows = @($packageInputRows | Where-Object {
    $_ -cmatch '^package_descriptor_name='
})
if ($packageDescriptorNameRows.Count -ne 1) {
    throw 'Packaged PACKAGE_INPUTS must identify exactly one package descriptor'
}
$packageDescriptorName = $packageDescriptorNameRows[0].Substring(
    'package_descriptor_name='.Length)
if ($packageDescriptorName -notmatch
        '^\.descriptor-[A-Za-z0-9_.-]+\.xml$') {
    throw "Packaged PACKAGE_INPUTS descriptor name is unsafe: $packageDescriptorName"
}
$packageDescriptorEntry = "native/$packageDescriptorName"
$packageDescriptorEntryRows = @($packageInputRows | Where-Object {
    $_ -cmatch '^package_descriptor_entry='
})
if ($packageDescriptorEntryRows.Count -ne 1 -or
        $packageDescriptorEntryRows[0] -cne
            "package_descriptor_entry=$packageDescriptorEntry") {
    throw 'Packaged PACKAGE_INPUTS descriptor entry does not match its descriptor name'
}
$descriptorArchiveAssets = @($barArchiveAssets | Where-Object {
        $_ -match '^native/\.descriptor-[A-Za-z0-9_.-]+\.xml$'
    })
if ($descriptorArchiveAssets.Count -ne 1 -or
        $descriptorArchiveAssets[0] -cne
            $packageDescriptorEntry) {
    throw "BAR manifest descriptor identity mismatch expected=$packageDescriptorEntry found=$($descriptorArchiveAssets.Count)"
}
$runtimeAppVersionRows = @($packageInputRows | Where-Object {
    $_ -match '^runtime_app_version='
})
if ($runtimeAppVersionRows.Count -ne 1 -or
        $runtimeAppVersionRows[0] -cne
            "runtime_app_version=$expectedRuntimeAppVersion") {
    throw "Packaged PACKAGE_INPUTS runtime_app_version is not the compiled runtime version: $expectedRuntimeAppVersion"
}
$packageProfileRows = @($packageInputRows | Where-Object {
    $_ -match '^package_profile='
})
if ($packageProfileRows.Count -ne 1 -or
        $packageProfileRows[0] -cne
            "package_profile=$expectedAppVersion") {
    throw "Packaged PACKAGE_INPUTS package_profile is not the exact selected stage profile: $expectedAppVersion"
}
foreach ($requiredPgoPackageInput in $requiredPgoPackageInputs) {
    $requiredPgoPackageInputKey =
        $requiredPgoPackageInput.Split('=', 2)[0]
    $matchingPgoPackageInputRows = @($packageInputRows |
        Where-Object {
            $_ -cmatch "^$([regex]::Escape($requiredPgoPackageInputKey))="
        })
    if ($matchingPgoPackageInputRows.Count -ne 1 -or
            $matchingPgoPackageInputRows[0] -cne
                $requiredPgoPackageInput) {
        throw "Packaged PACKAGE_INPUTS lacks exact PGO evidence: $requiredPgoPackageInput"
    }
}
foreach ($activePackageInput in @(
    "require_scroll_priority_v12=$requiredScrollPriorityValue",
    "scroll_priority_active_version=$activeScrollVersion",
    "scroll_priority_active_profile=$activeScrollProfile",
    "scroll_priority_active_manifest=$activeScrollManifestName",
    "scroll_priority_active_manifest_sha256=$activeScrollManifestSha256",
    "scroll_priority_active_source_hash_manifest=$activeScrollSourceHashManifestName",
    "scroll_priority_active_source_hash_manifest_sha256=$activeScrollSourceHashManifestSha256",
    "scroll_priority_active_source_engine_sha256=$activeScrollSourceEngineSha256",
    "scroll_priority_active_staged_hash_manifest=$activeScrollStagedHashManifestName",
    "scroll_priority_active_staged_hash_manifest_sha256=$activeScrollStagedHashManifestSha256",
    "scroll_priority_active_staged_engine_sha256=$recordedStagedWebKitSha256"
    "require_qnx_interactive_qos_v13=$requiredQnxInteractiveV13Value"
    "qnx_interactive_v13_manifest=$qnxInteractiveV13ManifestName"
    "qnx_interactive_v13_manifest_sha256=$qnxInteractiveV13ManifestSha256"
    "qnx_interactive_v13_source_hash_manifest=$qnxInteractiveV13HashName"
    "qnx_interactive_v13_source_hash_manifest_sha256=$qnxInteractiveV13HashSha256"
    "qnx_interactive_v13_source_engine_sha256=$qnxInteractiveV13EngineSha256"
    "require_kinetic_recovery_v14=$requiredKineticRecoveryV14Value"
    "kinetic_recovery_v14_manifest=$kineticRecoveryV14ManifestName"
    "kinetic_recovery_v14_manifest_sha256=$kineticRecoveryV14ManifestSha256"
    "kinetic_recovery_v14_source_hash_manifest=$kineticRecoveryV14HashName"
    "kinetic_recovery_v14_source_hash_manifest_sha256=$kineticRecoveryV14HashSha256"
    "kinetic_recovery_v14_source_engine_sha256=$kineticRecoveryV14EngineSha256"
    "require_idle_compositor_v15=$requiredIdleCompositorV15Value"
    "idle_compositor_v15_manifest=$idleCompositorV15ManifestName"
    "idle_compositor_v15_manifest_sha256=$idleCompositorV15ManifestSha256"
    "idle_compositor_v15_source_hash_manifest=$idleCompositorV15HashName"
    "idle_compositor_v15_source_hash_manifest_sha256=$idleCompositorV15HashSha256"
    "idle_compositor_v15_source_engine_sha256=$idleCompositorV15EngineSha256"
    "require_kinetic_progress_v16=$requiredKineticProgressV16Value"
    "kinetic_progress_v16_manifest=$kineticProgressV16ManifestName"
    "kinetic_progress_v16_manifest_sha256=$kineticProgressV16ManifestSha256"
    "kinetic_progress_v16_source_hash_manifest=$kineticProgressV16HashName"
    "kinetic_progress_v16_source_hash_manifest_sha256=$kineticProgressV16HashSha256"
    "kinetic_progress_v16_source_engine_sha256=$kineticProgressV16EngineSha256"
    "require_input_priority_v17=$requiredInputPriorityV17Value"
    "input_priority_v17_manifest=$inputPriorityV17ManifestName"
    "input_priority_v17_manifest_sha256=$inputPriorityV17ManifestSha256"
    "input_priority_v17_source_hash_manifest=$inputPriorityV17HashName"
    "input_priority_v17_source_hash_manifest_sha256=$inputPriorityV17HashSha256"
    "input_priority_v17_source_engine_sha256=$inputPriorityV17EngineSha256"
    "require_motion_isolation_v18=$requiredMotionIsolationV18Value"
    "motion_isolation_v18_manifest=$motionIsolationV18ManifestName"
    "motion_isolation_v18_manifest_sha256=$motionIsolationV18ManifestSha256"
    "motion_isolation_v18_source_hash_manifest=$motionIsolationV18HashName"
    "motion_isolation_v18_source_hash_manifest_sha256=$motionIsolationV18HashSha256"
    "motion_isolation_v18_source_engine_sha256=$motionIsolationV18EngineSha256"
    "require_scroll_queue_v19=$requiredScrollQueueV19Value"
    "scroll_queue_v19_manifest=$scrollQueueV19ManifestName"
    "scroll_queue_v19_manifest_sha256=$scrollQueueV19ManifestSha256"
    "scroll_queue_v19_source_hash_manifest=$scrollQueueV19HashName"
    "scroll_queue_v19_source_hash_manifest_sha256=$scrollQueueV19HashSha256"
    "scroll_queue_v19_source_engine_sha256=$scrollQueueV19EngineSha256"
    "require_input_gate_v20=$requiredInputGateV20Value"
    "input_gate_v20_manifest=$inputGateV20ManifestName"
    "input_gate_v20_manifest_sha256=$inputGateV20ManifestSha256"
    "input_gate_v20_source_hash_manifest=$inputGateV20HashName"
    "input_gate_v20_source_hash_manifest_sha256=$inputGateV20HashSha256"
    "input_gate_v20_source_engine_sha256=$inputGateV20EngineSha256"
    "require_worker_microtask_fairness_v1=$requiredWorkerMicrotaskFairnessV1Value"
    "worker_microtask_fairness_v1_manifest=$workerMicrotaskFairnessV1ManifestName"
    "worker_microtask_fairness_v1_manifest_sha256=$workerMicrotaskFairnessV1ManifestSha256"
    "worker_microtask_fairness_v1_source_hash_manifest=$workerMicrotaskFairnessV1HashName"
    "worker_microtask_fairness_v1_source_hash_manifest_sha256=$workerMicrotaskFairnessV1HashSha256"
    "worker_microtask_fairness_v1_source_engine_sha256=$workerMicrotaskFairnessV1EngineSha256"
    "require_qnx_messageport_dispatch_v1=$requiredQnxMessagePortDispatchV1Value"
    "qnx_messageport_dispatch_v1_manifest=$qnxMessagePortDispatchV1ManifestName"
    "qnx_messageport_dispatch_v1_manifest_sha256=$qnxMessagePortDispatchV1ManifestSha256"
    "qnx_messageport_dispatch_v1_source_hash_manifest=$qnxMessagePortDispatchV1HashName"
    "qnx_messageport_dispatch_v1_source_hash_manifest_sha256=$qnxMessagePortDispatchV1HashSha256"
    "qnx_messageport_dispatch_v1_source_engine_sha256=$qnxMessagePortDispatchV1EngineSha256"
    "require_qnx_short_digest_v1=$requiredQnxShortDigestV1Value"
    "qnx_short_digest_v1_manifest=$qnxShortDigestV1ManifestName"
    "qnx_short_digest_v1_manifest_sha256=$qnxShortDigestV1ManifestSha256"
    "qnx_short_digest_v1_source_hash_manifest=$qnxShortDigestV1HashName"
    "qnx_short_digest_v1_source_hash_manifest_sha256=$qnxShortDigestV1HashSha256"
    "qnx_short_digest_v1_source_engine_sha256=$qnxShortDigestV1EngineSha256"
    "require_qnx_flat_shm_cache_v1=$requiredQnxFlatShmCacheV1Value"
    "qnx_flat_shm_cache_v1_manifest=$qnxFlatShmCacheV1ManifestName"
    "qnx_flat_shm_cache_v1_manifest_sha256=$qnxFlatShmCacheV1ManifestSha256"
    "qnx_flat_shm_cache_v1_source_hash_manifest=$qnxFlatShmCacheV1HashName"
    "qnx_flat_shm_cache_v1_source_hash_manifest_sha256=$qnxFlatShmCacheV1HashSha256"
    "qnx_flat_shm_cache_v1_source_engine_sha256=$qnxFlatShmCacheV1EngineSha256"
    "require_jsc_o3_v1=$requiredJscO3V1Value"
    "jsc_o3_v1_manifest=$jscO3V1ManifestName"
    "jsc_o3_v1_manifest_sha256=$jscO3V1ManifestSha256"
    "jsc_o3_v1_source_hash_manifest=$jscO3V1HashName"
    "jsc_o3_v1_source_hash_manifest_sha256=$jscO3V1HashSha256"
    "jsc_o3_v1_source_engine_sha256=$jscO3V1EngineSha256"
    "require_qnx_arm_jit_gate_v1=$requiredQnxArmJitGateV1Value"
    "qnx_arm_jit_gate_v1_manifest=$qnxArmJitGateV1ManifestName"
    "qnx_arm_jit_gate_v1_manifest_sha256=$qnxArmJitGateV1ManifestSha256"
    "qnx_arm_jit_gate_v1_source_hash_manifest=$qnxArmJitGateV1HashName"
    "qnx_arm_jit_gate_v1_source_hash_manifest_sha256=$qnxArmJitGateV1HashSha256"
    "qnx_arm_jit_gate_v1_source_engine_sha256=$qnxArmJitGateV1EngineSha256"
    "require_qnx_launch_failure_v1=$requiredQnxLaunchFailureV1Value"
    "require_qnx_softfp_jit_abi_v1=$requiredQnxSoftfpJitAbiV1Value"
    "qnx_softfp_jit_abi_v1_manifest=$qnxSoftfpJitV1ManifestName"
    "qnx_softfp_jit_abi_v1_manifest_sha256=$qnxSoftfpJitV1ManifestSha256"
    "qnx_softfp_jit_abi_v1_source_hash_manifest=$qnxSoftfpJitV1HashName"
    "qnx_softfp_jit_abi_v1_source_hash_manifest_sha256=$qnxSoftfpJitV1HashSha256"
    "qnx_softfp_jit_abi_v1_source_engine_sha256=$qnxSoftfpJitV1EngineSha256"
    "qnx_launch_failure_v1_manifest=$qnxLaunchFailureV1ManifestName"
    "qnx_launch_failure_v1_manifest_sha256=$qnxLaunchFailureV1ManifestSha256"
    "qnx_launch_failure_v1_source_hash_manifest=$qnxLaunchFailureV1HashName"
    "qnx_launch_failure_v1_source_hash_manifest_sha256=$qnxLaunchFailureV1HashSha256"
    "qnx_launch_failure_v1_source_engine_sha256=$qnxLaunchFailureV1EngineSha256"
    "e1_integrated_manifest=$e1ManifestName"
    "e1_integrated_manifest_sha256=$e1ManifestSha256"
    "e1_integrated_artifact_gate=$e1ArtifactGateName"
    "e1_integrated_artifact_gate_sha256=$e1ArtifactGateSha256"
    "e1_integrated_library_hash_manifest=$e1LibraryHashName"
    "e1_integrated_library_hash_manifest_sha256=$e1LibraryHashSha256"
    "e1_integrated_source_engine_sha256=$e1CandidateSha256"
    'ram_http_cache_default=on'
    'ram_http_cache_model_default=web-browser'
    'ram_http_cache_limit_mb_default=192'
    'ram_cache_policy=session-only+qnx-reopen-scan+clear-http-dom-on-telegram-stall-r2'
    'scroll_animation_fallback=qnx-scrolling-thread-16ms-guard12'
)) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            $activePackageInput -Quiet)) {
        throw "Packaged PACKAGE_INPUTS lacks active scroll evidence: $activePackageInput"
    }
}
foreach ($v12PackageSetting in @(
    'scroll_state_publication=fixed-slot-223-v10',
    'axis_timestamp=strict-monotonic-r1',
    'trackpad_resampler=group96-capture160-nearest-residual-webcore-handoff-r7',
    'input_scheduler=bounded-glib-main-loop-r1',
    'compact_chrome_geometry=translate-crop-native-r2+internal-webapp-overlay-r1',
    "foreground_wake=$expectedForegroundWakeProfile",
    "signal_shutdown=$expectedSignalShutdownProfile",
    'standard_fd_guard=navigator-stdio-ebadf-r1',
    'telegram_stall_watchdog=ui8+bootstrap3x30s+worker2x60s+probe20s-r2',
    'ram_cache_policy=session-only+qnx-reopen-scan+clear-http-dom-on-telegram-stall-r2',
    'jsc_jit_default=off',
    'jsc_regexp_jit_default=off',
    'telegram_worker_mode_default=main',
    'telegram_legacy_idb_cleanup_default=auto',
    'telegram_cold_idb_retry_default=off',
    'rich_ascii_input_default=site',
    'keyboard_interaction_default=on',
    'keyboard_interaction_ms_default=250',
    'e1_runtime_defaults=baseline-opt-in-process-restart',
    'webprocess_allocator_default=system',
    'mimalloc_collect_default=off',
    'worker_microtask_budget_default=0',
    'messageport_handler_coalescing_default=off',
    'style_dedup_cache_entries_default=1024',
    'selector_query_cache_entries_default=512',
    'dom_cache_preserve_hits_default=off',
    'large_image_async_visible_default=off',
    'loading_visible_tiles_only_default=on',
    'loading_style_frame_coalesce_default=off',
    'qnx_render_timer_fallback_default=off',
    'keyboard_priority_default=off',
    'keyboard_state_contract=384-bytes+3x128+offsets-0-128-256',
    'keyboard_attribution=newest-only-32ms-match-no-input-serialization',
    'keyboard_coverage=native-web-key-events-only-ime-and-js-bridge-excluded',
    'keyboard_bridge_policy=no-k1-prepublish-to-avoid-next-event-misattribution',
    'keyboard_state_failure=retry-3-publisher-disabled-engine-policy-cached-restart-required',
    'keyboard_event_match_ms_default=32',
    'keyboard_present_max_age_ms_default=1500',
    'keyboard_visible_paint_default=off',
    'keyboard_force_render_default=off',
    'keyboard_metrics_default=off',
    'keyboard_visible_tile_budget_default=2',
    'keyboard_page_animation_frame_ms_default=16',
    'webcore_phase_telemetry_default=off',
    'webcore_phase_report_ms_default=5000',
    'webcore_phase_output=webprocess-stderr-ram-opt-in',
    'idle_frame_ms_default=33',
    'idle_animation_frame_ms_default=100',
    'page_animation_frame_ms_default=33',
    'interaction_page_animation_frame_ms_default=100',
    'settling_page_animation_frame_ms_default=66',
    'qnx_interactive_qos_default=on',
    'qnx_interactive_priority_default=11',
    'qnx_interactive_fifo_default=on',
    'kinetic_capture_ms_default=160',
    "kinetic_velocity_gain_default=$(if ($ExpectedBuildId -ge 171) { '1.55' } else { '1.75' })",
    "kinetic_friction_default=$(if ($ExpectedBuildId -ge 171) { '2.65' } else { '2.40' })",
    "kinetic_max_velocity_default=$(if ($ExpectedBuildId -ge 171) { '3400' } else { '4200' })",
    'kinetic_max_duration_ms_default=4000',
    'kinetic_stale_timeout_ms_default=5000',
    'trackpad_kinetic_idle_ms_default=96',
    'trackpad_capture_horizon_ms_default=160',
    'trackpad_resample_decay_default=0.65',
    'nicosia_painting_threads_default=2',
    'painting_outstanding_cap_default=2',
    'scroll_raster_fast_interval_ms_default=64',
    'scroll_raster_slow_interval_ms_default=32',
    'scroll_direct_tiles=0',
    'scroll_kinetic_visible_tiles=1',
    'scroll_raster_idle_tiles_default=3',
    'scroll_raster_idle_tiles_max=4',
    'scroll_raster_recovery_interval_ms_default=16',
    'idle_upload_tiles_default=3',
    'idle_upload_tiles_max=4',
    "idle_prepaint_viewports_default=$(if ($ExpectedBuildId -ge 260) { 2 } elseif ($ExpectedBuildId -ge 164) { 3 } else { 2 })",
    "idle_prepaint_viewports_mid=$(if ($ExpectedBuildId -ge 260) { 4 } elseif ($ExpectedBuildId -ge 164) { 6 } else { 4 })",
    "idle_prepaint_viewports_max=$(if ($ExpectedBuildId -ge 260) { 6 } elseif ($ExpectedBuildId -ge 164) { 10 } else { 6 })",
    'touch_click_slop_px=8',
    'youtube_mobile_mode_default=on',
    'webapp_overlay_chrome_default=on',
    'internal_webapp_scrollbar=hidden'
)) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            $v12PackageSetting -Quiet)) {
        throw "Packaged PACKAGE_INPUTS lacks V12 setting evidence: $v12PackageSetting"
    }
}
if ($ExpectedBuildId -ge 205) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            'touch_tap_mode_default=wpe-touch' -Quiet)) {
        throw 'Packaged B205 PACKAGE_INPUTS lacks the standard WPE touch-tap contract'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'GATE10_TOUCH_TAP_MODE mode=%s source=%s fallback=pointer contract=standard-wpe-touch-v1',
            'GATE9_TOUCH_TAP_CLICK web=%d,%d method=%s forgiving=%d movement=%d,%d click_slop_px=%d',
            'data/touch-tap-mode.txt'
        )
}
$mediaFrameCoalescingDefault =
    if ($ExpectedBuildId -ge 211) { 'off' } else { 'on' }
$mediaFrameMsDefault = if ($IntermediateE3AppBase) {
    '25'
} elseif ($ExpectedBuildId -ge 224) {
    '16'
} else {
    '25'
}
if ($ExpectedBuildId -ge 207) {
    foreach ($mediaPackageSetting in @(
        'media_video_frame_pacing_default=on',
        "media_video_frame_ms_default=$mediaFrameMsDefault",
        "media_video_frame_coalescing_default=$mediaFrameCoalescingDefault",
        'media_video_max_lateness_ms_default=50'
    )) {
        if (-not (Select-String -Path $packageInputs -SimpleMatch `
                $mediaPackageSetting -Quiet)) {
            throw "Packaged B207 PACKAGE_INPUTS lacks media frame evidence: $mediaPackageSetting"
        }
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_GSTREAMER_DOM_MEDIA_PACING_APP_V2',
            'GATE10_MEDIA_FRAME_PACING enabled=%d source=%s active_ms=%d active_source=%s coalescing=%d coalescing_source=%s max_lateness_ms=%d lateness_source=%s heartbeat_ms=%d lease_ms=%d inactive_policy=existing-idle',
            'GATE10_MEDIA_FRAME_PACING_SCRIPT installed=%d frames=all events=standard-video heartbeat_ms=%d visibility=viewport',
            'GATE10_MEDIA_FRAME_PACING_BRIDGE registered=%d connected=%d signal_id=%lu payload=int lease_ms=%d contract=%s',
            'BB10_WPE_GSTREAMER_FALLBACK_FRAME_COALESCE',
            'BB10_WPE_GSTREAMER_MAX_LATENESS_MS',
            'data/media-video-frame-pacing.txt',
            'data/media-video-frame-ms.txt',
            'data/media-video-frame-coalescing.txt',
            'data/media-video-max-lateness-ms.txt',
            'media-active'
        )
} elseif ($ExpectedBuildId -ge 206) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            'media_video_frame_pacing_default=on' -Quiet)) {
        throw 'Packaged B206 PACKAGE_INPUTS lacks media-active frame pacing'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_GSTREAMER_DOM_MEDIA_PACING_APP_V1',
            'GATE10_MEDIA_FRAME_PACING enabled=%d source=%s active_ms=16 heartbeat_ms=%d lease_ms=%d inactive_policy=existing-idle',
            'GATE10_MEDIA_FRAME_PACING_SCRIPT installed=%d frames=all events=standard-video heartbeat_ms=%d visibility=viewport',
            'GATE10_MEDIA_FRAME_PACING_BRIDGE registered=%d connected=%d signal_id=%lu payload=int lease_ms=%d contract=%s',
            'data/media-video-frame-pacing.txt',
            'media-active'
        )
}
if ($ExpectedBuildId -ge 217) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            'media_video_codec_policy_default=h264-only' -Quiet)) {
        throw 'Packaged B217 PACKAGE_INPUTS lacks the native H.264 codec policy default'
    }
}
$activeEnginePatterns = @(
    'BB10_WPE_SCROLL_RASTER_FAST_THRESHOLD',
    'BB10_WPE_IDLE_UPLOAD_TILES',
    'staged-range=64..256'
)
if ($activeScrollVersion -eq '12') {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V12',
        'BB10_WPE_KINETIC_CAPTURE_MS',
        'BB10_WPE_KINETIC_VELOCITY_GAIN',
        'BB10_WPE_KINETIC_FRICTION',
        'BB10_WPE_KINETIC_MAX_VELOCITY',
        'BB10_WPE_SCROLL_RASTER_FAST_INTERVAL_MS',
        'BB10_WPE_SCROLL_RASTER_SLOW_INTERVAL_MS',
        'BB10_WPE_SCROLL_RASTER_IDLE_TILES_MAX',
        'BB10_WPE_SCROLL_RASTER_RECOVERY_INTERVAL_MS',
        'BB10_WPE_IDLE_UPLOAD_TILES_MAX',
        'BB10_WPE_IDLE_PREPAINT_VIEWPORTS_MID',
        'BB10_WPE_IDLE_PREPAINT_VIEWPORTS_MAX',
        'BB10_WPE_PAINTING_OUTSTANDING_CAP'
    )
}
if ($RequireInputPriorityV17) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V17',
        'BB10_WPE_PAGE_ANIMATION_FRAME_MS',
        'duplicate-kinetic-tick=suppressed-subframe-v1'
    )
}
if ($RequireMotionIsolationV18) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V18',
        'BB10_WPE_INTERACTION_PAGE_ANIMATION_FRAME_MS',
        'BB10_WPE_SETTLING_PAGE_ANIMATION_FRAME_MS'
    )
}
if ($RequireScrollQueueV19) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_QUEUE_V19',
        'display-refresh=single-pending-v1'
    )
}
if ($RequireInputGateV20) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_INPUT_GATE_V20',
        'physical-wheel=preempts-refresh-v1'
    )
}
if ($RequireWorkerMicrotaskFairnessV1 -and -not $requireIntegratedFamily) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_WORKER_MICROTASK_FAIRNESS_V1',
        'BB10_WPE2444_QNX_WORKER_MICROTASK_WAKEUP_V1'
    )
}
if ($RequireQnxMessagePortDispatchV1 -and -not $requireIntegratedFamily) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_MESSAGEPORT_DISPATCH_V1'
    )
}
if ($RequireQnxShortDigestV1) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_SHORT_DIGEST_V1'
    )
}
if ($RequireQnxFlatShmCacheV1) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_FLAT_SHM_CACHE_V1',
        'BB10_WPE_RAM_HTTP_CACHE_MB'
    )
}
if ($RequireQnxInteractiveQoSV13) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V13',
        'BB10_WPE_QNX_INTERACTIVE_QOS',
        'BB10_WPE_QNX_INTERACTIVE_PRIORITY',
        'BB10_WPE_QNX_INTERACTIVE_FIFO'
    )
}
if ($RequireKineticRecoveryV14) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V14',
        'BB10_WPE_KINETIC_MAX_DURATION_MS',
        'BB10_WPE_KINETIC_STALE_TIMEOUT_MS'
    )
}
if ($RequireIdleCompositorV15) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V15',
        'BB10_WPE_IDLE_ANIMATION_FRAME_MS',
        'pending-upload=await-completion-direct-v3',
        'pending-upload=completion-watchdog-fired-v3',
        'idle-animation=throttled-v1'
    )
}
if ($RequireKineticProgressV16) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_SCROLL_PRIORITY_V16',
        'fallback-tick=scrolling-thread-v1',
        'native-kinetic-history=reset-nonmonotonic-v1'
    )
}
if ($requireIntegratedFamily) {
    $activeEnginePatterns += @(
        'BB10_WPE_WORKER_MICROTASK_BUDGET',
        'BB10_WPE_MESSAGEPORT_HANDLER_COALESCING',
        'BB10_WPE_DOM_CACHE_PRESERVE_HITS',
        'BB10_WPE_STYLE_DEDUP_CACHE_ENTRIES',
        'BB10_WPE_SELECTOR_QUERY_CACHE_ENTRIES',
        'BB10_WPE_LARGE_IMAGE_ASYNC_VISIBLE',
        'BB10_WPE_LOADING_VISIBLE_TILES_ONLY',
        'BB10_WPE_LOADING_STYLE_FRAME_COALESCE',
        'BB10_WPE_QNX_RENDER_TIMER_FALLBACK',
        'WPE_KEY_PRESENT_PROXY feature=BB10_WPE2444_KEYBOARD_PRIORITY_E1',
        'BB10_WPE_WEBCORE_PHASE_TELEMETRY'
    )
    if ($RequireE1Integrated) {
        $activeEnginePatterns += 'BB10_WPE_PROCESS_ALLOCATOR'
    }
}
Assert-FileContainsAsciiPatternsLowMemory -Path $stagedWebKit `
    -Patterns $activeEnginePatterns
if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
    Assert-FileContainsAsciiPatternsLowMemory -Path $stagedWebKit `
        -Patterns @('bb10-e2-pgo-dump-ui-profile')
}
if ($RequireE2PgoGenerate) {
    Assert-FileContainsAsciiPatternsLowMemory -Path $stagedWebKit `
        -Patterns @(
            'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=web-process rc=%d',
            'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=network-process rc=%d'
        )
}
elseif ($RequireE3PgoUse) {
    Assert-FileContainsAsciiPatternsLowMemory -Path $stagedWebKit `
        -Patterns @(
            'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=web-process rc=%d',
            'BB10_WPE2444_E2_PROFILE_DUMP_FAILED role=network-process rc=%d'
        ) -MustBeAbsent
}
if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
    Assert-FileContainsAsciiPatternsLowMemory -Path $stagedWebKit `
        -Patterns @(
            'BB10_WPE_PROCESS_ALLOCATOR',
            'BB10_WPE_MIMALLOC_COLLECT'
        ) -MustBeAbsent
}
if ($backendText -notmatch 'BB10_BACKEND_SURFACE_ACK_V4') {
    throw 'Packaged BB10 WPE backend must acknowledge a presented navigation frame before removing the white cover'
}
if ($ExpectedBuildId -ge 272) {
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_NATIVE_LOADING_SKELETON_B272_R1',
            'BB10_FONT_PRELOAD_HEAD_OBSERVER_B272_R1'
        )
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_LOADING_COVER_PAINT_PROBE_B272_R3',
            'BB10_LOADING_COVER_SAME_SIZE_FRAME_WAKE_B272_R1',
            'BB10_LOADING_COVER_COMPLETED_FRAME_REUSE_B272_R2'
        ) -MustBeAbsent
    if ($backendText -match 'BB10_BACKEND_SURFACE_EVIDENCE_V5' -or
            $backendText -match 'BB10_BACKEND_VISUAL_READY_PAINT_V6' -or
            $backendText -match 'BB10_BACKEND_ALPHA_GATED_RENDER_V7' -or
            $backendText -match 'BB10_BACKEND_ALPHA_READY_PAINT_V8' -or
            $browserCommonText -match
                'BB10_BROWSER_COMMON_READY_PAINT_B272') {
        throw 'Packaged B272 must omit rejected early renderer exposure paths'
    }
}
if ($ExpectedBuildId -ge 198 -and
        $backendText -notmatch 'BB10_BACKEND_DIRECT_SCROLL_FENCE_V5') {
    throw 'Packaged B198 backend must bound direct-scroll GPU queue depth'
}
if ($ExpectedBuildId -ge 198 -and
        $backendText -notmatch 'bounded_fence_waits=%llu') {
    throw 'Packaged B198 backend must expose direct-scroll fence telemetry'
}
if ($backendText -notmatch 'BB10_BACKEND_MULTI_VIEW_CHROME_V2') {
    throw 'Packaged BB10 WPE backend must retain independent Site and Chrome renderer clients'
}
if ($settingsText -notmatch '(?m)^telegram-worker-mode=main\s*$') {
    throw 'Packaged settings must select the proven Telegram main-thread compatibility path'
}
if ($settingsText -notmatch '(?m)^telegram-legacy-idb-cleanup=auto\s*$') {
    throw 'Packaged settings must retain automatic Telegram legacy IndexedDB quarantine'
}
if ($settingsText -notmatch '(?m)^telegram-cold-idb-retry=off\s*$') {
    throw 'Packaged settings must keep Telegram cold IndexedDB retry disabled for the clean baseline'
}
if ($RequireE3PgoUse -or $RequireE1AppOnlyHotBaseline) {
    $expectedJscSettings = [ordered]@{
        'jsc-jit' = 'baseline'
        'jsc-concurrent-jit' = 'off'
        'jsc-regexp-jit' = 'off'
        'jsc-baseline-threshold' = '1000'
        'jsc-jit-scale' = '100'
        'jsc-ram' = '768'
    }
} else {
    $expectedJscSettings = [ordered]@{
        'jsc-jit' = 'off'
        'jsc-regexp-jit' = 'off'
    }
}
if ($ExpectedBuildId -ge 213) {
    $expectedJscSettings['jsc-llint-ics'] = 'off'
}
foreach ($expectedJscSetting in $expectedJscSettings.GetEnumerator()) {
    $jscSettingKeyPattern = [regex]::Escape($expectedJscSetting.Key)
    $jscSettingValuePattern = [regex]::Escape(
        "$($expectedJscSetting.Value)")
    if ([regex]::Matches(
            $settingsText,
            "(?m)^$jscSettingKeyPattern=[^\r\n]*\r?$"
        ).Count -ne 1 -or
            [regex]::Matches(
                $settingsText,
                "(?m)^$jscSettingKeyPattern=$jscSettingValuePattern\r?$"
            ).Count -ne 1) {
        throw (
            'Packaged settings JSC policy mismatch: ' +
            "$($expectedJscSetting.Key)=$($expectedJscSetting.Value)"
        )
    }
}
if ($ExpectedBuildId -ge 213) {
    if (-not (Select-String -Path $packageInputs -SimpleMatch `
            'jsc_llint_ics_default=off' -Quiet)) {
        throw 'Packaged B213 PACKAGE_INPUTS lacks the LLInt IC safety default'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'JSC_useLLIntICs',
            'GATE8_JSC_LLINT_ICS enabled=%d source=%s contract=qnx-arm-stale-structureid-guard-v1',
            'data/jsc-llint-ics.txt'
        )
}
if ($ExpectedBuildId -ge 231 -and -not $IntermediateE3AppBase) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23',
        'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23',
        'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5',
        'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6',
        'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7',
        'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PRIORITY_E23_R8',
        'BB10_QNX_OPENMAX_E23_R7 stage=play status=begin',
        'stage=first-frame status=pass elapsed_us=%llu pts_us=%lld size=%dx%d',
        'stage=queue-eos status=pass decoded=%llu polls=%llu',
        'queue_gets=%llu queue_null=%llu queue_us=%llu',
        'queue_wait_us=%llu queue_wait_max_us=%llu queue_wait_samples=%llu'
    )
}
elseif ($ExpectedBuildId -ge 230 -and -not $IntermediateE3AppBase) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23',
        'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23',
        'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5',
        'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6',
        'BB10_WPE2444_QNX_OPENMAX_PTS_CLOCK_E23_R7',
        'BB10_QNX_OPENMAX_E23_R7 stage=play status=begin',
        'stage=first-frame status=pass elapsed_us=%llu pts_us=%lld size=%dx%d',
        'stage=queue-eos status=pass decoded=%llu polls=%llu',
        'queue_gets=%llu queue_null=%llu queue_us=%llu'
    )
}
elseif ($ExpectedBuildId -ge 229 -and -not $IntermediateE3AppBase) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23',
        'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23',
        'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5',
        'BB10_WPE2444_QNX_OPENMAX_COMPOSITOR_PUMP_E23_R6',
        'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu',
        'pump=%s posts=%llu callbacks=%llu callback_us=%llu'
    )
}
elseif ($ExpectedBuildId -ge 228 -and -not $IntermediateE3AppBase) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23',
        'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23',
        'BB10_WPE2444_QNX_OPENMAX_FRAME_SYNC_E23_R5',
        'stage=playback-summary decoded=%llu scheduled=%llu uploaded=%llu'
    )
}
elseif ($ExpectedBuildId -ge 224 -and -not $IntermediateE3AppBase) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_OPENMAX_TEXTUREMAPPER_E23',
        'BB10_WPE2444_QNX_OPENMAX_DOWNLOAD_E23',
        'stage=playback-summary decoded=%llu presented=%llu'
    )
}
if ($ExpectedBuildId -ge 232 -and -not $IntermediateE3AppBase) {
    foreach ($openMaxSetting in @(
        'media-openmax-frame-sync=none',
        'media-openmax-player-repaint=off',
        'media-openmax-compositor-pump=guarded',
        'media-openmax-clock-mode=pts',
        'media-openmax-poll-ms=4',
        'media-openmax-position-period-ms=0',
        'media-openmax-window-mode=grouped'
    )) {
        if ([Regex]::Matches(
                $settingsText,
                '(?m)^' + [Regex]::Escape($openMaxSetting) + '\r?$'
            ).Count -ne 1) {
            throw "Packaged B232 OpenMAX setting is missing or duplicated: $openMaxSetting"
        }
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_WPE_E23_COMPOSITOR_PUMP',
            'BB10_WPE_E23_CLOCK_MODE',
            'BB10_WPE_E23_POLL_MS',
            'BB10_WPE_E23_POSITION_PERIOD_MS',
            'BB10_WPE_E23_WINDOW_MODE',
            'GATE10_OPENMAX_COMPOSITOR frame_sync=%s source=%s player_repaint=%d repaint_source=%s pump=%s pump_source=%s clock=%s clock_source=%s poll_ms=%d poll_source=%s position_period_ms=%d position_period_source=%s max_lateness_ms=%d window=%s window_source=%s contract=runtime-ab-v3'
        )
}
elseif ($ExpectedBuildId -ge 231 -and -not $IntermediateE3AppBase) {
    foreach ($openMaxSetting in @(
        'media-openmax-frame-sync=flush',
        'media-openmax-player-repaint=off',
        'media-openmax-compositor-pump=guarded',
        'media-openmax-clock-mode=pts',
        'media-openmax-poll-ms=4',
        'media-openmax-position-period-ms=0',
        'media-openmax-window-mode=grouped'
    )) {
        if ([Regex]::Matches(
                $settingsText,
                '(?m)^' + [Regex]::Escape($openMaxSetting) + '\r?$'
            ).Count -ne 1) {
            throw "Packaged B231 OpenMAX setting is missing or duplicated: $openMaxSetting"
        }
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_WPE_E23_COMPOSITOR_PUMP',
            'BB10_WPE_E23_CLOCK_MODE',
            'BB10_WPE_E23_POLL_MS',
            'BB10_WPE_E23_POSITION_PERIOD_MS',
            'BB10_WPE_E23_WINDOW_MODE',
            'GATE10_OPENMAX_COMPOSITOR frame_sync=%s source=%s player_repaint=%d repaint_source=%s pump=%s pump_source=%s clock=%s clock_source=%s poll_ms=%d poll_source=%s position_period_ms=%d position_period_source=%s max_lateness_ms=%d window=%s window_source=%s contract=runtime-ab-v3'
        )
}
elseif ($ExpectedBuildId -ge 230 -and -not $IntermediateE3AppBase) {
    foreach ($openMaxSetting in @(
        'media-openmax-frame-sync=flush',
        'media-openmax-player-repaint=on',
        'media-openmax-compositor-pump=legacy',
        'media-openmax-clock-mode=pts',
        'media-openmax-poll-ms=4',
        'media-openmax-position-period-ms=0',
        'media-openmax-window-mode=grouped'
    )) {
        if ([Regex]::Matches(
                $settingsText,
                '(?m)^' + [Regex]::Escape($openMaxSetting) + '\r?$'
            ).Count -ne 1) {
            throw "Packaged B230 OpenMAX setting is missing or duplicated: $openMaxSetting"
        }
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_WPE_E23_COMPOSITOR_PUMP',
            'BB10_WPE_E23_CLOCK_MODE',
            'BB10_WPE_E23_POLL_MS',
            'BB10_WPE_E23_POSITION_PERIOD_MS',
            'BB10_WPE_E23_WINDOW_MODE',
            'GATE10_OPENMAX_COMPOSITOR frame_sync=%s source=%s player_repaint=%d repaint_source=%s pump=%s pump_source=%s clock=%s clock_source=%s poll_ms=%d poll_source=%s position_period_ms=%d position_period_source=%s max_lateness_ms=%d window=%s window_source=%s contract=runtime-ab-v3'
        )
}
elseif ($ExpectedBuildId -ge 229 -and -not $IntermediateE3AppBase) {
    foreach ($openMaxSetting in @(
        'media-openmax-frame-sync=flush',
        'media-openmax-player-repaint=on',
        'media-openmax-compositor-pump=guarded'
    )) {
        if ([Regex]::Matches(
                $settingsText,
                '(?m)^' + [Regex]::Escape($openMaxSetting) + '\r?$'
            ).Count -ne 1) {
            throw "Packaged B229 OpenMAX setting is missing or duplicated: $openMaxSetting"
        }
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_WPE_E23_COMPOSITOR_PUMP',
            'GATE10_OPENMAX_COMPOSITOR frame_sync=%s source=%s player_repaint=%d repaint_source=%s pump=%s pump_source=%s contract=runtime-ab-v2'
        )
}
if ($ExpectedBuildId -ge 227 -and -not $IntermediateE3AppBase) {
    $activeEnginePatterns += @(
        'BB10_WPE2444_QNX_OPENMAX_UNTYPED_E23_R4'
    )
}
if ($settingsText -notmatch '(?m)^jsc-ram=768\s*$' -or
        $settingsText -notmatch '(?m)^page-cache=on\s*$' -or
        $settingsText -notmatch '(?m)^keep-awake=on\s*$') {
    throw 'Packaged settings must retain the 768MB JSC budget, page cache, and keep-awake policy'
}
foreach ($e1DefaultSetting in @(
    'webprocess-allocator=system',
    'mimalloc-collect=off',
    'worker-microtask-budget=0',
    'messageport-handler-coalescing=off',
    'style-dedup-cache-entries=1024',
    'selector-query-cache-entries=512',
    'dom-cache-preserve-hits=off',
    'large-image-async-visible=off',
    'image-decoder-priority-boost=off',
    'loading-visible-tiles-only=on',
    'loading-style-frame-coalesce=off',
    'qnx-render-timer-fallback=off',
    'keyboard-priority=off',
    'keyboard-event-match-ms=32',
    'keyboard-present-max-age-ms=1500',
    'keyboard-visible-paint=off',
    'keyboard-force-render=off',
    'keyboard-metrics=off',
    'keyboard-visible-tile-budget=2',
    'keyboard-page-animation-frame-ms=16',
    'live-benchmark-control=off',
    'jsc-gc-telemetry=off',
    'webcore-phase-telemetry=off',
    'webcore-phase-report-ms=5000',
    'webprocess-prewarm=on'
)) {
    $e1DefaultPattern =
        "(?m)^$([regex]::Escape($e1DefaultSetting))\r?$"
    if ([regex]::Matches($settingsText, $e1DefaultPattern).Count -ne 1) {
        throw "Packaged E1 baseline setting is missing: $e1DefaultSetting"
    }
}
if ($ExpectedBuildId -ge 270) {
    if ($settingsText -match '(?m)^sampling-profiler=') {
        throw 'Packaged B270+ settings must omit the retired sampling profiler switch'
    }
} elseif ([regex]::Matches(
        $settingsText, '(?m)^sampling-profiler=off\r?$').Count -ne 1) {
    throw 'Packaged pre-B270 settings must retain the historical sampling profiler default'
}
$b263MainSourceBytes = $null
$b264MainSourceBytes = $null
if ($ExpectedBuildId -eq 263 -or $ExpectedBuildId -eq 264 -or
        $ExpectedBuildId -eq 265 -or $ExpectedBuildId -eq 266 -or
        $ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
        $ExpectedBuildId -ge 269) {
    $pinnedSplitMainSourceBytes =
        Get-PinnedAppSourceBytes -GitPath 'main.c'
    if ($ExpectedBuildId -eq 263) {
        $b263MainSourceBytes = $pinnedSplitMainSourceBytes
    } else {
        $b264MainSourceBytes = $pinnedSplitMainSourceBytes
    }
    try {
        $mainSourceText = [Text.UTF8Encoding]::new(
            $false, $true).GetString($pinnedSplitMainSourceBytes)
    }
    catch {
        throw "B$ExpectedBuildId pinned main.c blob must be valid UTF-8"
    }
}
else {
    $mainSourceText = Get-PinnedAppSourceText -GitPath 'main.c'
}
if ($ExpectedBuildId -eq 261) {
    if ($slackProbeStripBeginMatches.Count -ne 1 -or
            $slackProbeStripEndMatches.Count -ne 1 -or
            $slackProbeStripEndIndex -le $slackProbeStripBeginIndex -or
            $slackProbeRemovedBytes -le 0) {
        throw (
            'B261 browser integration must contain exactly one ordered ' +
            'Slack diagnostic strip range with stripped_probe > 0: ' +
            "begin=$($slackProbeStripBeginMatches.Count) " +
            "end=$($slackProbeStripEndMatches.Count) " +
            "stripped_probe=$slackProbeRemovedBytes"
        )
    }
    if ($legacyMediaStripBeginMatches.Count -ne 1 -or
            $legacyMediaStripEndMatches.Count -ne 1 -or
            $legacyMediaStripEndIndex -le $legacyMediaStripBeginIndex -or
            $legacyMediaRemovedBytes -ne 51389) {
        throw (
            'B261 browser integration must contain exactly one ordered ' +
            'legacy bb10Media strip range of 51389 bytes: ' +
            "begin=$($legacyMediaStripBeginMatches.Count) " +
            "end=$($legacyMediaStripEndMatches.Count) " +
            "stripped_legacy_media=$legacyMediaRemovedBytes"
        )
    }
    $slackDiagnosticTokens = @(
        'function installSlackTopProbe() {',
        'function installFrameInventory() {',
        'function installCaptchaFrameProbe() {',
        'installSlackTopProbe();',
        'installFrameInventory();',
        'installCaptchaFrameProbe();'
    )
    foreach ($slackDiagnosticToken in $slackDiagnosticTokens) {
        if ($integrationText.IndexOf(
                $slackDiagnosticToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw (
                'B261 packaged Debug source is missing a Slack diagnostic ' +
                "token: $slackDiagnosticToken"
            )
        }
    }
    $legacyMediaRollbackTokens = @(
        '        var originalCreateElement = documentRef.createElement;',
        'var CONTROL_HEIGHT = 44;',
        'var bridge = {',
        'window.__bb10NativeMediaBridge = bridge;',
        'function post(parts) {',
        'data-bb10-native-src',
        '__bb10_native_media_style',
        'function installConstructorSurfaces()',
        'function youtubeDirectUrl()',
        'bridge.nativeEvent = function',
        'bridge.scan = function'
    )
    foreach ($legacyMediaRollbackToken in $legacyMediaRollbackTokens) {
        if ($integrationText.IndexOf(
                $legacyMediaRollbackToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw (
                'B261 packaged rollback source is missing a legacy ' +
                "bb10Media token: $legacyMediaRollbackToken"
            )
        }
    }

    $simulatedProductionIntegrationText = $integrationText.Remove(
        $slackProbeStripBeginIndex,
        $slackProbeStripEndIndex - $slackProbeStripBeginIndex)
    $simulatedLegacyBeginMatches = [regex]::Matches(
        $simulatedProductionIntegrationText,
        [regex]::Escape($legacyMediaStripBeginMarker))
    $simulatedLegacyEndMatches = [regex]::Matches(
        $simulatedProductionIntegrationText,
        [regex]::Escape($legacyMediaStripEndMarker))
    $simulatedLegacyBeginIndex =
        $simulatedProductionIntegrationText.IndexOf(
            $legacyMediaStripBeginMarker,
            [StringComparison]::Ordinal)
    $simulatedLegacyEndIndex = if ($simulatedLegacyBeginIndex -ge 0) {
        $simulatedProductionIntegrationText.IndexOf(
            $legacyMediaStripEndMarker,
            $simulatedLegacyBeginIndex,
            [StringComparison]::Ordinal)
    } else {
        -1
    }
    $simulatedLegacyRemovedBytes = [long]0
    if ($simulatedLegacyBeginIndex -ge 0 -and
            $simulatedLegacyEndIndex -gt $simulatedLegacyBeginIndex) {
        $simulatedLegacyRemovedBytes =
            [long][Text.Encoding]::UTF8.GetByteCount(
                $simulatedProductionIntegrationText.Substring(
                    $simulatedLegacyBeginIndex,
                    $simulatedLegacyEndIndex -
                        $simulatedLegacyBeginIndex))
    }
    if ($simulatedLegacyBeginMatches.Count -ne 1 -or
            $simulatedLegacyEndMatches.Count -ne 1 -or
            $simulatedLegacyEndIndex -le $simulatedLegacyBeginIndex -or
            $simulatedLegacyRemovedBytes -ne 51389) {
        throw (
            'B261 Slack-first production simulation did not retain exactly ' +
            'one ordered 51389-byte legacy bb10Media strip range: ' +
            "begin=$($simulatedLegacyBeginMatches.Count) " +
            "end=$($simulatedLegacyEndMatches.Count) " +
            "stripped_legacy_media=$simulatedLegacyRemovedBytes"
        )
    }
    $simulatedProductionIntegrationText =
        $simulatedProductionIntegrationText.Remove(
            $simulatedLegacyBeginIndex,
            $simulatedLegacyEndIndex - $simulatedLegacyBeginIndex)
    foreach ($removedSlackDiagnosticToken in $slackDiagnosticTokens) {
        if ($simulatedProductionIntegrationText.IndexOf(
                $removedSlackDiagnosticToken,
                [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B261 simulated production integration retained a Slack ' +
                "diagnostic token: $removedSlackDiagnosticToken"
            )
        }
    }
    foreach ($removedLegacyMediaToken in $legacyMediaRollbackTokens) {
        if ($simulatedProductionIntegrationText.IndexOf(
                $removedLegacyMediaToken,
                [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B261 simulated production integration retained a legacy ' +
                "bb10Media token: $removedLegacyMediaToken"
            )
        }
    }
    foreach ($preservedIntegrationToken in @(
        'function installInternalScrollAppPolicy() {',
        'function installSlackInteractionPolicy() {',
        'installSlackInteractionPolicy();',
        '/* Q20 media integration.',
        'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B259_R5',
        'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1',
        'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1',
        'BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1',
        'function installYouTubeFullscreenStateSync() {',
        'function installYouTubeAdaptiveVideoControls() {',
        'installYouTubeAdaptiveVideoControls();',
        'function handleFullscreenChange() {',
        'if (!messageHandler) {',
        'var nativeState = {',
        "backend: 'webcore-qnx-mmrenderer'",
        'javascriptPlaybackBridge: false',
        'window.__bb10WebCoreNativeMedia = nativeState;',
        'window.__bb10NativeMediaBridge = nativeState;',
        '/* BB10_BROWSER_INTEGRATION_LEGACY_BB10MEDIA_END_B261_R1 */',
        'installNativeMediaBridge();'
    )) {
        if ($simulatedProductionIntegrationText.IndexOf(
                $preservedIntegrationToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw (
                'B261 simulated production integration removed a required ' +
                "policy/media token: $preservedIntegrationToken"
            )
        }
    }

    $nativeAddressStripBeginMarker =
        '    /* This is deliberately inside the already-visible Site View.'
    $nativeAddressStripEndMarker =
        '    /* Telegram Web K scrolls chat lists and conversations inside nested,'
    $simulatedAddressBeginMatches = [regex]::Matches(
        $simulatedProductionIntegrationText,
        [regex]::Escape($nativeAddressStripBeginMarker))
    $simulatedAddressEndMatches = [regex]::Matches(
        $simulatedProductionIntegrationText,
        [regex]::Escape($nativeAddressStripEndMarker))
    $simulatedAddressBeginIndex =
        $simulatedProductionIntegrationText.IndexOf(
            $nativeAddressStripBeginMarker,
            [StringComparison]::Ordinal)
    $simulatedAddressEndIndex = if ($simulatedAddressBeginIndex -ge 0) {
        $simulatedProductionIntegrationText.IndexOf(
            $nativeAddressStripEndMarker,
            $simulatedAddressBeginIndex,
            [StringComparison]::Ordinal)
    } else {
        -1
    }
    $simulatedAddressRemovedBytes = [long]0
    if ($simulatedAddressBeginIndex -ge 0 -and
            $simulatedAddressEndIndex -gt $simulatedAddressBeginIndex) {
        $simulatedAddressRemovedBytes =
            [long][Text.Encoding]::UTF8.GetByteCount(
                $simulatedProductionIntegrationText.Substring(
                    $simulatedAddressBeginIndex,
                    $simulatedAddressEndIndex -
                        $simulatedAddressBeginIndex))
    }
    if ($simulatedAddressBeginMatches.Count -ne 1 -or
            $simulatedAddressEndMatches.Count -ne 1 -or
            $simulatedAddressEndIndex -le $simulatedAddressBeginIndex -or
            $simulatedAddressRemovedBytes -ne 21316) {
        throw (
            'B261 Slack-and-legacy-stripped simulation must retain exactly ' +
            'one ordered 21316-byte native address strip range: ' +
            "begin=$($simulatedAddressBeginMatches.Count) " +
            "end=$($simulatedAddressEndMatches.Count) " +
            "stripped_address=$simulatedAddressRemovedBytes"
        )
    }
    $simulatedNativeChromeIntegrationText =
        $simulatedProductionIntegrationText.Remove(
            $simulatedAddressBeginIndex,
            $simulatedAddressEndIndex - $simulatedAddressBeginIndex)
    $simulatedNativeChromeIntegrationBytes =
        [Text.Encoding]::UTF8.GetBytes(
            $simulatedNativeChromeIntegrationText)
    $simulatedNativeChromeIntegrationByteCount =
        [long]$simulatedNativeChromeIntegrationBytes.LongLength
    $simulatedNativeChromeIntegrationAlgorithm =
        [Security.Cryptography.SHA256]::Create()
    try {
        $simulatedNativeChromeIntegrationSha256 =
            ([BitConverter]::ToString(
                $simulatedNativeChromeIntegrationAlgorithm.ComputeHash(
                    $simulatedNativeChromeIntegrationBytes))).Replace(
                '-',
                '').ToLowerInvariant()
    }
    finally {
        $simulatedNativeChromeIntegrationAlgorithm.Dispose()
    }
    if ($simulatedNativeChromeIntegrationByteCount -ne 43032 -or
            $simulatedNativeChromeIntegrationSha256 -cne
                '8fc311e104c986dbf7801e2aaecb2566190dd7daafe0fb4d99b075068c826dc0') {
        throw (
            'B261 final simulated native-chrome integration identity ' +
            'mismatch: ' +
            "bytes=$simulatedNativeChromeIntegrationByteCount " +
            "sha256=$simulatedNativeChromeIntegrationSha256"
        )
    }

    $slackProbeStripBeginLiteral =
        '"' + $slackProbeStripBeginMarker + '"'
    $slackProbeStripEndLiteral =
        '"' + $slackProbeStripEndMarker + '"'
    $slackProbeStripCallPattern =
        '(?s)if\s*\(!g_slack_captcha_probe_enabled\)\s*\{\s*' +
        '.*?BB10_BROWSER_INTEGRATION_SLACK_PROBE_STRIP_R1' +
        '.*?probe_removed\s*=\s*strip_script_section\s*\(\s*' +
        'integration_script\s*,\s*' +
        [regex]::Escape($slackProbeStripBeginLiteral) + '\s*,\s*' +
        [regex]::Escape($slackProbeStripEndLiteral) +
        '\s*\)\s*;\s*\}'
    $slackProbeDiagnosticFramesPattern =
        'int\s+injected_frames\s*=\s*' +
        'g_slack_captcha_probe_enabled\s*\?\s*0\s*:\s*1\s*;'
    $nativeAddressStripBeginLiteral =
        '"' + $nativeAddressStripBeginMarker + '"'
    $nativeAddressStripEndLiteral =
        '"' + $nativeAddressStripEndMarker + '"'
    $nativeAddressStripCallPattern =
        '(?m)^ {8}if \(!g_web_address_bar_enabled\) \{\r?\n' +
        ' {12}address_removed = strip_script_section\(' +
        'integration_script,\r?\n' +
        ' {20}' + [regex]::Escape($nativeAddressStripBeginLiteral) +
        ',\r?\n {20}' +
        [regex]::Escape($nativeAddressStripEndLiteral) +
        '\);\r?\n {8}\}\r?$'
    $nativeAddressBarDefaultPattern =
        '(?m)^static bool g_web_address_bar_enabled = false;\r?$'
    $legacyMediaStripBeginLiteral =
        '"' + $legacyMediaStripBeginMarker + '"'
    $legacyMediaStripEndLiteral =
        '"' + $legacyMediaStripEndMarker + '"'
    $legacyMediaStripCallPattern =
        '(?m)^ {8}/\* ' +
        'BB10_BROWSER_INTEGRATION_LEGACY_BB10MEDIA_STRIP_B261_R1:' +
        '\r?\n(?: {9}\*[^\r\n]*\r?\n)+' +
        ' {8}legacy_media_removed = strip_script_section\(' +
        'integration_script,\r?\n' +
        ' {16}' + [regex]::Escape($legacyMediaStripBeginLiteral) +
        ',\r?\n {16}' +
        [regex]::Escape($legacyMediaStripEndLiteral) +
        '\);\r?\n {8}integration_script_length = ' +
        'strlen\(integration_script\);\r?$'
    $conditionalLegacyMediaStripPattern =
        '(?s)if\s*\(\s*g_gstreamer_dom_media_enabled\s*\)\s*\{\s*' +
        '(?:/\*.*?\*/\s*)?legacy_media_removed\s*=\s*' +
        'strip_script_section\s*\('
    $mediaMessageHandlerRegistrationPattern =
        'register_script_message_handler_fn\s*\(\s*manager\s*,\s*' +
        'MEDIA_MESSAGE_HANDLER'
    $mediaMessageHandlerSignalPattern =
        '"script-message-received::"\s*MEDIA_MESSAGE_HANDLER'
    $mediaMessageHandlerWordCount = [regex]::Matches(
        $mainSourceText,
        '\bMEDIA_MESSAGE_HANDLER\b').Count
    $quotedBb10MediaCount = [regex]::Matches(
        $mainSourceText,
        [regex]::Escape('"bb10Media"')).Count
    $browserMediaMessageCallbackCount = [regex]::Matches(
        $mainSourceText,
        '\bbrowser_media_message_cb\b').Count
    $browserMediaMessageCallbackWitnessCount = [regex]::Matches(
        $mainSourceText,
        '(?m)^ {8}\(void\)browser_media_message_cb;\r?$').Count
    $registerScriptMessageHandlerCallCount = [regex]::Matches(
        $mainSourceText,
        '\bg_webkit_user_content_manager_' +
        'register_script_message_handler_fn\s*\(').Count
    $specificMediaMessageHandlerRegistrationCount = [regex]::Matches(
        $mainSourceText,
        $mediaMessageHandlerRegistrationPattern).Count
    $specificMediaMessageHandlerSignalCount = [regex]::Matches(
        $mainSourceText,
        $mediaMessageHandlerSignalPattern).Count
    if ($mediaMessageHandlerWordCount -ne 1 -or
            $quotedBb10MediaCount -ne 1 -or
            $browserMediaMessageCallbackCount -ne 2 -or
            $browserMediaMessageCallbackWitnessCount -ne 1 -or
            $registerScriptMessageHandlerCallCount -ne 4 -or
            $specificMediaMessageHandlerRegistrationCount -ne 0 -or
            $specificMediaMessageHandlerSignalCount -ne 0) {
        throw (
            'B261 page-visible media handler must remain fail-closed: ' +
            "MEDIA_MESSAGE_HANDLER=$mediaMessageHandlerWordCount " +
            "quoted_bb10Media=$quotedBb10MediaCount " +
            "browser_media_message_cb=$browserMediaMessageCallbackCount " +
            "callback_witness=$browserMediaMessageCallbackWitnessCount " +
            'register_script_message_handler_fn_calls=' +
            "$registerScriptMessageHandlerCallCount " +
            'specific_registration=' +
            "$specificMediaMessageHandlerRegistrationCount " +
            "specific_signal=$specificMediaMessageHandlerSignalCount"
        )
    }
    $nativeMediaHandlerOffLog =
        'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off formats=h264-aac-mp4-hls'
    $b261IntegrationGateLog =
        'GATE5_BROWSER_INTEGRATION installed=%d frames=%s bytes=%u raw_bytes=%u max_bytes=%u stripped_address=%u stripped_probe=%u stripped_legacy_media=%u path=%s features=progressive-white,%s,%s,qnx-native-media'
    $stripScriptSectionSourceTokens = @(
        'static size_t strip_script_section(char *script, const char *begin_marker,',
        'begin = strstr(script, begin_marker);',
        'end = strstr(begin, end_marker);',
        'removed = (size_t)(end - begin);',
        'memmove(begin, end, strlen(end) + 1);',
        'return removed;',
        'integration_script_length = strlen(integration_script);'
    )
    $stripScriptSectionSourceComplete = $true
    foreach ($stripScriptSectionSourceToken in
            $stripScriptSectionSourceTokens) {
        if ($mainSourceText.IndexOf(
                $stripScriptSectionSourceToken,
                [StringComparison]::Ordinal) -lt 0) {
            $stripScriptSectionSourceComplete = $false
            break
        }
    }
    if ([regex]::Matches(
            $mainSourceText,
            $slackProbeStripCallPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $slackProbeDiagnosticFramesPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $nativeAddressStripCallPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $nativeAddressBarDefaultPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $legacyMediaStripCallPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $conditionalLegacyMediaStripPattern).Count -ne 0 -or
            [regex]::Matches(
                $mainSourceText,
                $mediaMessageHandlerRegistrationPattern).Count -ne 0 -or
            [regex]::Matches(
                $mainSourceText,
                $mediaMessageHandlerSignalPattern).Count -ne 0 -or
            $mainSourceText.IndexOf(
                $nativeMediaHandlerOffLog,
                [StringComparison]::Ordinal) -lt 0 -or
            $mainSourceText.IndexOf(
                $b261IntegrationGateLog,
                [StringComparison]::Ordinal) -lt 0 -or
            $mainSourceText.IndexOf(
                'The port intentionally has video playback disabled.',
                [StringComparison]::Ordinal) -ge 0 -or
            [regex]::Matches(
                $settingsText,
                '(?m)^slack-captcha-probe=off\r?$').Count -ne 1 -or
            -not $stripScriptSectionSourceComplete) {
        throw 'B261 app must preserve Debug probe behavior, strip native address and unreachable legacy media payloads, keep the nativeState path, and leave the page-visible media message handler disconnected'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            $b261IntegrationGateLog,
            $nativeMediaHandlerOffLog
        )
}
if ($ExpectedBuildId -ge 262) {
    $splitBuildLabel = "B$ExpectedBuildId"
    $splitCommonExpectedBytes = [long]7722
    $splitCommonExpectedSha256 =
        '47c54bb72a32026b31e5dd476d3a7bff9f9d6093357a2e41ac8ae0d2985dcdc6'
    if ($ExpectedBuildId -eq 262) {
        $splitIntegrationExpectedBytes = [long]164561
        $splitIntegrationExpectedSha256 =
            'bf63518ab825aa31c6da1d9cf2695d5bc2bf568254bf5a3e3facd59ed8d98c97'
        $splitLegacyMediaExpectedRemovedBytes = [long]51389
        $splitYouTubeOnlyExpectedBytes = [long]35050
        $splitYouTubeOnlyExpectedSha256 =
            'db0e795060c958d036b2f6b800b5ee4683bdd3d8af95935e4b421da1df5461b9'
        $splitYouTubeInjectedExpectedBytes = [long]42772
    } elseif ($ExpectedBuildId -eq 263) {
        $splitIntegrationExpectedBytes = [long]213358
        $splitIntegrationExpectedSha256 =
            'b2d7e29bdb6c4ae30a3265fdf2c568c725b21fc528025ed239ae3da7e6c1c825'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]84694
        $splitYouTubeOnlyExpectedSha256 =
            '2ce04d1768928c97203f6106227e69533e00555cf8d78d7daf631a18d6b137bd'
        $splitYouTubeInjectedExpectedBytes = [long]92416
    } elseif ($ExpectedBuildId -eq 264) {
        $splitIntegrationExpectedBytes = [long]213370
        $splitIntegrationExpectedSha256 =
            '4e1fcc47d6dc09932cee875998cdcd83b9af2b8a160a04fa10a197321e1ff8d4'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]84706
        $splitYouTubeOnlyExpectedSha256 =
            '0c3f4c8d0b4d3e6c70564d704b9c3e7e2bd6709073a81eda4ccbf2c87b10956b'
        $splitYouTubeInjectedExpectedBytes = [long]92428
    } elseif ($ExpectedBuildId -eq 265) {
        $splitIntegrationExpectedBytes = [long]204535
        $splitIntegrationExpectedSha256 =
            'e84bc0bd869e9667cab582219dcf1de56d78c2383b1b54dd1d7316e80c71d545'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]75871
        $splitYouTubeOnlyExpectedSha256 =
            '4dd2a6626176ece00866b0bd4108bea46806999c7c7d557ee90fd378bd447e09'
        $splitYouTubeInjectedExpectedBytes = [long]83593
    } elseif ($ExpectedBuildId -eq 266) {
        $splitIntegrationExpectedBytes = [long]201237
        $splitIntegrationExpectedSha256 =
            '1726f9ff5c814e7ededc2fb2b23ac8e9cc8cc966a86ed093bdc8327374521f84'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]72573
        $splitYouTubeOnlyExpectedSha256 =
            'dc1cde2b9ce339a86daa52808e9d522f0dfb5d96719a63bc98134b11db25acb5'
        $splitYouTubeInjectedExpectedBytes = [long]80295
    } elseif ($ExpectedBuildId -eq 267) {
        $splitIntegrationExpectedBytes = [long]213705
        $splitIntegrationExpectedSha256 =
            '9dff37eb44e196c41cac9fd981932bdf3dfb1c8ee973a01a96ef9cac3a315788'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]85041
        $splitYouTubeOnlyExpectedSha256 =
            '3626c4d727a510797fdae2e35ebadd0bb7dc6fe3dd0646e49962891e36a73655'
        $splitYouTubeInjectedExpectedBytes = [long]92763
    } elseif ($ExpectedBuildId -eq 268) {
        $splitIntegrationExpectedBytes = [long]214431
        $splitIntegrationExpectedSha256 =
            'a80e24ef62377fccc6ecdc6403c0e2e0f8f32ccb23150f33d40141ad123d5498'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]85767
        $splitYouTubeOnlyExpectedSha256 =
            '8572d76bb9e1d62a21b0375bbab8d56202d8f5c6effbce7616632382f35f01c9'
        $splitYouTubeInjectedExpectedBytes = [long]93489
    } elseif ($ExpectedBuildId -ge 269) {
        $splitIntegrationExpectedBytes = [long]228872
        $splitIntegrationExpectedSha256 =
            '7a43c079d061459e3025883d67f978803d872f5a9fd8e4833ad225413d53b210'
        $splitLegacyMediaExpectedRemovedBytes = [long]50542
        $splitYouTubeOnlyExpectedBytes = [long]100208
        $splitYouTubeOnlyExpectedSha256 =
            'a337a4c0a51d32f2c4aeeb4de0c21b9830f55cf7622e5e1f73d243053dcc549c'
        $splitYouTubeInjectedExpectedBytes =
            $splitCommonExpectedBytes + [long]100208
    } else {
        throw (
            'Split production audit is fail-closed for an unknown build: ' +
            $splitBuildLabel
        )
    }
    $b262ExpectedAssetIdentities = @(
        [pscustomobject]@{
            Name = 'browser-common.js'
            Path = Join-Path $staging 'assets\browser-common.js'
            Bytes = $splitCommonExpectedBytes
            Sha256 = $splitCommonExpectedSha256
        },
        [pscustomobject]@{
            Name = 'browser-site-compat.js'
            Path = Join-Path $staging 'assets\browser-site-compat.js'
            Bytes = [long]2289
            Sha256 =
                'a260241b0fb2b0b99ec40dcd0ed1b979d4238163ebd88b0c684312bac1c36b49'
        },
        [pscustomobject]@{
            Name = 'browser-integration.js'
            Path = $integrationPath
            Bytes = $splitIntegrationExpectedBytes
            Sha256 = $splitIntegrationExpectedSha256
        }
    )
    foreach ($b262ExpectedAssetIdentity in
            $b262ExpectedAssetIdentities) {
        $b262IdentityBytes = [IO.File]::ReadAllBytes(
            $b262ExpectedAssetIdentity.Path)
        $b262IdentitySha256 = (Get-FileHash -Algorithm SHA256 `
            -LiteralPath $b262ExpectedAssetIdentity.Path
        ).Hash.ToLowerInvariant()
        if ($b262IdentityBytes.LongLength -ne
                $b262ExpectedAssetIdentity.Bytes -or
                $b262IdentitySha256 -cne
                    $b262ExpectedAssetIdentity.Sha256) {
            throw (
                "$splitBuildLabel document-start asset identity mismatch: " +
                "asset=$($b262ExpectedAssetIdentity.Name) " +
                "bytes=$($b262IdentityBytes.LongLength) " +
                "sha256=$b262IdentitySha256"
            )
        }
    }
    if ($browserCommonByteCount -ne $splitCommonExpectedBytes -or
            $browserSiteCompatByteCount -ne 2289) {
        throw (
            "$splitBuildLabel split document-start decoded byte counts mismatch: " +
            "common=$browserCommonByteCount " +
            "site_compat=$browserSiteCompatByteCount"
        )
    }
    $b262IntegrationArchiveEvidence = Get-BarArchiveAssetEvidence `
        -BarPath $bar `
        -ExpectedEntryPath 'native/assets/browser-integration.js' `
        -ExpectedByteLength $integrationBytes.LongLength
    if ($b262IntegrationArchiveEvidence.sha256 -cne
            $b262ExpectedAssetIdentities[2].Sha256) {
        throw "$splitBuildLabel BAR/staging browser integration identity mismatch"
    }

    $b262CommonRequiredTokens = @(
        'BB10_BROWSER_COMMON_PROGRESSIVE_WHITE_B262_R1',
        'bb10LoadingReady',
        'bb10-loading-ready-v1',
        'window.__bb10BindLoadingReady = function (',
        'BB10_BROWSER_COMMON_NATIVE_STATE_B262_R1',
        'javascriptPlaybackBridge: false',
        'new MutationObserver(observeAdded)',
        'window.__bb10WebCoreNativeMedia = nativeState;',
        'window.__bb10NativeMediaBridge = nativeState;'
    )
    foreach ($b262CommonRequiredToken in $b262CommonRequiredTokens) {
        $b262CommonRequiredTokenCount = [regex]::Matches(
            $browserCommonText,
            [regex]::Escape($b262CommonRequiredToken)).Count
        if ($b262CommonRequiredTokenCount -ne 1) {
            throw (
                'B262 common script token must occur exactly once: ' +
                "count=$b262CommonRequiredTokenCount " +
                "token=$b262CommonRequiredToken"
            )
        }
    }
    $b262SiteRequiredTokens = @(
        'BB10_BROWSER_SITE_COMPAT_B262_R1',
        'function installInternalScrollAppPolicy() {',
        "hostName !== 'web.telegram.org'",
        'function isSlackHost(value) {',
        "value === 'slack.com' || /(^|\.)slack\.com$/.test(value)",
        'function installSlackInteractionPolicy() {',
        'installSlackInteractionPolicy();'
    )
    foreach ($b262SiteRequiredToken in $b262SiteRequiredTokens) {
        $b262SiteRequiredTokenCount = [regex]::Matches(
            $browserSiteCompatText,
            [regex]::Escape($b262SiteRequiredToken)).Count
        if ($b262SiteRequiredTokenCount -ne 1) {
            throw (
                'B262 site-compat token must occur exactly once: ' +
                "count=$b262SiteRequiredTokenCount " +
                "token=$b262SiteRequiredToken"
            )
        }
    }
    foreach ($b262SplitForbiddenToken in @(
        'captchaProviderKind',
        'captchaResponseSelector',
        'slackCaptchaProbeEnabled',
        'youtubeInteractiveInPlayer',
        'youtubeSeekInPlayer',
        'console.',
        'debugger;',
        'new Function(',
        'eval('
    )) {
        if ($browserCommonText.IndexOf(
                $b262SplitForbiddenToken,
                [StringComparison]::Ordinal) -ge 0 -or
                $browserSiteCompatText.IndexOf(
                    $b262SplitForbiddenToken,
                    [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B262 split document-start asset retained a forbidden ' +
                "debug/dynamic token: $b262SplitForbiddenToken"
            )
        }
    }
    foreach ($b262CommonPartitionToken in @(
        'BB10_BROWSER_SITE_COMPAT_B262_R1',
        'installInternalScrollAppPolicy',
        'installSlackInteractionPolicy',
        'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B259_R5'
    )) {
        if ($browserCommonText.IndexOf(
                $b262CommonPartitionToken,
                [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B262 common script retained site/YouTube policy: ' +
                $b262CommonPartitionToken
            )
        }
    }
    foreach ($b262SitePartitionToken in @(
        'BB10_BROWSER_COMMON_PROGRESSIVE_WHITE_B262_R1',
        'BB10_BROWSER_COMMON_NATIVE_STATE_B262_R1',
        'bb10LoadingReady',
        'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B259_R5'
    )) {
        if ($browserSiteCompatText.IndexOf(
                $b262SitePartitionToken,
                [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B262 site-compat script retained common/YouTube policy: ' +
                $b262SitePartitionToken
            )
        }
    }

    function Remove-B262RequiredScriptSection {
        param(
            [Parameter(Mandatory = $true)][string]$Text,
            [Parameter(Mandatory = $true)][string]$BeginMarker,
            [Parameter(Mandatory = $true)][string]$EndMarker,
            [Parameter(Mandatory = $true)][long]$ExpectedRemovedBytes,
            [Parameter(Mandatory = $true)][string]$Label
        )

        $beginMatches = [regex]::Matches(
            $Text, [regex]::Escape($BeginMarker))
        $endMatches = [regex]::Matches(
            $Text, [regex]::Escape($EndMarker))
        $beginIndex = $Text.IndexOf(
            $BeginMarker, [StringComparison]::Ordinal)
        $endIndex = if ($beginIndex -ge 0) {
            $Text.IndexOf(
                $EndMarker,
                $beginIndex,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        $removedBytes = [long]0
        if ($beginIndex -ge 0 -and $endIndex -gt $beginIndex) {
            $removedBytes = [long][Text.Encoding]::UTF8.GetByteCount(
                $Text.Substring($beginIndex, $endIndex - $beginIndex))
        }
        if ($beginMatches.Count -ne 1 -or
                $endMatches.Count -ne 1 -or
                $endIndex -le $beginIndex -or
                $removedBytes -ne $ExpectedRemovedBytes) {
            throw (
                "B262 $Label strip contract mismatch: " +
                "begin=$($beginMatches.Count) end=$($endMatches.Count) " +
                "removed=$removedBytes expected=$ExpectedRemovedBytes"
            )
        }
        return [pscustomobject]@{
            Text = $Text.Remove(
                $beginIndex, $endIndex - $beginIndex)
            RemovedBytes = $removedBytes
        }
    }

    $b262ProgressiveStrip = Remove-B262RequiredScriptSection `
        -Text $integrationText `
        -BeginMarker (
            '    /* A committed WPE frame can still be the ' +
            "compositor's uninitialised black") `
        -EndMarker (
            '    /* This is deliberately inside the already-visible ' +
            'Site View.') `
        -ExpectedRemovedBytes 6215 `
        -Label 'progressive-white'
    $b262AddressStrip = Remove-B262RequiredScriptSection `
        -Text $b262ProgressiveStrip.Text `
        -BeginMarker (
            '    /* This is deliberately inside the already-visible ' +
            'Site View.') `
        -EndMarker (
            '    /* Telegram Web K scrolls chat lists and conversations ' +
            'inside nested,') `
        -ExpectedRemovedBytes 21316 `
        -Label 'native-address'
    $b262SiteCompatStrip = Remove-B262RequiredScriptSection `
        -Text $b262AddressStrip.Text `
        -BeginMarker (
            '    /* Telegram Web K scrolls chat lists and conversations ' +
            'inside nested,') `
        -EndMarker '    /* Q20 media integration.' `
        -ExpectedRemovedBytes 50591 `
        -Label 'site-compat'
    $b262LegacyMediaStrip = Remove-B262RequiredScriptSection `
        -Text $b262SiteCompatStrip.Text `
        -BeginMarker (
            '        var originalCreateElement = ' +
            'documentRef.createElement;') `
        -EndMarker (
            '        /* BB10_BROWSER_INTEGRATION_' +
            'LEGACY_BB10MEDIA_END_B261_R1 */') `
        -ExpectedRemovedBytes $splitLegacyMediaExpectedRemovedBytes `
        -Label 'legacy-bb10Media'
    $b262ProgressiveRemovedBytes =
        [long]$b262ProgressiveStrip.RemovedBytes
    $b262AddressRemovedBytes = [long]$b262AddressStrip.RemovedBytes
    $b262SiteCompatRemovedBytes =
        [long]$b262SiteCompatStrip.RemovedBytes
    $b262LegacyMediaRemovedBytes =
        [long]$b262LegacyMediaStrip.RemovedBytes
    $b262YouTubeOnlyText = [string]$b262LegacyMediaStrip.Text
    $b262YouTubeOnlyBytes = [Text.Encoding]::UTF8.GetBytes(
        $b262YouTubeOnlyText)
    $b262YouTubeOnlyByteCount =
        [long]$b262YouTubeOnlyBytes.LongLength
    $b262YouTubeOnlyAlgorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $b262YouTubeOnlySha256 =
            ([BitConverter]::ToString(
                $b262YouTubeOnlyAlgorithm.ComputeHash(
                    $b262YouTubeOnlyBytes))).Replace(
                '-', '').ToLowerInvariant()
    }
    finally {
        $b262YouTubeOnlyAlgorithm.Dispose()
    }
    if ($b262YouTubeOnlyByteCount -ne
            $splitYouTubeOnlyExpectedBytes -or
            $b262YouTubeOnlySha256 -cne
                $splitYouTubeOnlyExpectedSha256) {
        throw (
            "$splitBuildLabel YouTube-only production integration " +
            'identity mismatch: ' +
            "bytes=$b262YouTubeOnlyByteCount " +
            "sha256=$b262YouTubeOnlySha256"
        )
    }
    $splitYouTubeRequiredTokens = if ($ExpectedBuildId -eq 262) {
        @(
            'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B259_R5',
            'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1',
            'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1',
            'BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1',
            'function installYouTubeAdaptiveVideoControls() {',
            'function installYouTubeFullscreenStateSync() {',
            "hostName === 'youtube-nocookie.com'",
            "hostName === 'www.youtube-nocookie.com'",
            "pathName.indexOf('/embed/') === 0",
            "controlsState.observer = 'player-root-discovery';",
            'installNativeMediaBridge();',
            'javascriptPlaybackBridge: false'
        )
    } elseif ($ExpectedBuildId -eq 266 -or $ExpectedBuildId -eq 267 -or
            $ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
        @(
            'BB10_YOUTUBE_HOST_NORMALIZATION_B263_R1',
            'BB10_YOUTUBE_PLAYBACK_IDENTITY_B263_R1',
            'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1',
            'data-bb10-youtube-playback-route',
            'data-bb10-youtube-playback-kind',
            'data-bb10-youtube-playback-id',
            'data-bb10-youtube-player-fullscreen',
            'data-bb10-youtube-native-video-b263',
            'navigationAwaitingFreshMedia',
            'function installYouTubeFullscreenStateSync() {',
            "youtubeHostName === 'youtube-nocookie.com'",
            "youtubeHostName === 'www.youtube-nocookie.com'",
            "pathName.indexOf('/embed/') === 0",
            'installNativeMediaBridge();',
            'javascriptPlaybackBridge: false'
        )
    } else {
        @(
            'BB10_YOUTUBE_HOST_NORMALIZATION_B263_R1',
            'BB10_YOUTUBE_PLAYBACK_IDENTITY_B263_R1',
            'BB10_YOUTUBE_PLAYBACK_SURFACE_B263_R1',
            'BB10_YOUTUBE_SPA_FRESH_MEDIA_GATE_B263_R1',
            'BB10_YOUTUBE_ROUTE_EXIT_STALE_FAUX_B263_R1',
            'BB10_YOUTUBE_SELECTED_SURFACE_CSS_B263_R1',
            'data-bb10-youtube-playback-route',
            'data-bb10-youtube-playback-kind',
            'data-bb10-youtube-playback-id',
            'data-bb10-youtube-player-viewport',
            'data-bb10-youtube-player-fullscreen',
            'data-bb10-youtube-player-surface-b263',
            'data-bb10-youtube-native-video-b263',
            'data-bb10-youtube-flow-surface-b263',
            'navigationAwaitingFreshMedia',
            'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B260_R1',
            'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1',
            'BB10_YOUTUBE_FULLSCREEN_EXIT_STALE_FAUX_B261_R1',
            'function installYouTubeFullscreenStateSync() {',
            "youtubeHostName === 'youtube-nocookie.com'",
            "youtubeHostName === 'www.youtube-nocookie.com'",
            "pathName.indexOf('/embed/') === 0",
            'installNativeMediaBridge();',
            'javascriptPlaybackBridge: false'
        )
    }
    if ($ExpectedBuildId -eq 263 -or $ExpectedBuildId -eq 264) {
        $splitYouTubeRequiredTokens += @(
            'BB10_YOUTUBE_ADAPTIVE_VIDEO_CONTROLS_B263_R1',
            'fallbackGraceMs: 250',
            'function installYouTubeAdaptiveVideoControls() {'
        )
    } elseif ($ExpectedBuildId -eq 265) {
        $splitYouTubeRequiredTokens += @(
            'BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1',
            'BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2',
            'BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3',
            'BB10_YOUTUBE_CANONICAL_FULLSCREEN_SURFACE_B265_R3',
            'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5',
            'data-bb10-youtube-player-surface-b265',
            'data-bb10-youtube-flow-slot-b265',
            'data-bb10-youtube-controls-owner',
            'data-bb10-youtube-control-host',
            'canonical-outer-route-viewport-native-underlay-b265-r5',
            'youtube-page-controls-only-b265-r5',
            'function installYouTubePageOwnedControls() {',
            'installYouTubePageOwnedControls();',
            'video.controls = false;',
            "video.removeAttribute('controls');",
            'visibility:visible!important',
            'opacity:1!important'
        )
    } elseif ($ExpectedBuildId -eq 266) {
        $splitYouTubeRequiredTokens += @(
            'BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1',
            'BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2',
            'BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3',
            'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1',
            'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1',
            'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B266_R1',
            'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1',
            'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B266_R1',
            'BB10_YOUTUBE_FULLSCREEN_VIEWPORT_B260_R1',
            'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B266_R1',
            'BB10_YOUTUBE_PAGE_CONTROLS_B265_R5',
            'data-bb10-youtube-controls-owner',
            'data-bb10-youtube-control-host',
            'stable-route-intersection-native-underlay-b266-r1',
            'youtube-page-controls-only-b265-r5',
            'function playerSlotIntersectsViewport(slot) {',
            'function installYouTubePageOwnedControls() {',
            'installYouTubePageOwnedControls();',
            'video.playsInline = true;',
            "video.setAttribute('playsinline', '');",
            "video.setAttribute('webkit-playsinline', '');",
            'video.controls = false;',
            "video.removeAttribute('controls');",
            'visibility:visible!important',
            'opacity:1!important'
        )
    } elseif ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
            $ExpectedBuildId -ge 269) {
        $splitYouTubeRequiredTokens += @(
            'BB10_YOUTUBE_PLAYING_FRESH_MEDIA_RECOVERY_B265_R1',
            'BB10_YOUTUBE_SELECTED_VIDEO_VISIBILITY_RECOVERY_B265_R2',
            'BB10_YOUTUBE_COLD_HIDDEN_VIDEO_SELECTION_B267_R14',
            'BB10_YOUTUBE_CANONICAL_OUTER_SURFACE_B265_R3',
            'BB10_YOUTUBE_PLAYBACK_SURFACE_B266_R1',
            'BB10_YOUTUBE_PARTIAL_VIEWPORT_B266_R1',
            'BB10_YOUTUBE_INLINE_PLAYBACK_B266_R1',
            'BB10_YOUTUBE_FULLSCREEN_STATE_SYNC_B267_R1',
            'BB10_YOUTUBE_STALE_FAUX_EXIT_B267_R1',
            'BB10_YOUTUBE_PAGE_CONTROLS_B267_R1',
            'BB10_YOUTUBE_WEBKIT_CONTROLS_EARLY_SUPPRESSION_B267_R1',
            'BB10_YOUTUBE_PAGE_LAYOUT_OWNERSHIP_B267_R1',
            'BB10_YOUTUBE_FLOW_PRESERVING_LAYER_GEOMETRY_B267_R5',
            'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_VIEWPORT_B267_R6',
                'BB10_YOUTUBE_PAGE_FULLSCREEN_CONTROL_HOST_B267_R6',
                'BB10_YOUTUBE_WEBKIT_SHADOW_CONTROL_CSS_REMOVED_B267_R2',
                'BB10_YOUTUBE_NATIVE_FULLSCREEN_EXIT_SYNC_B267_R8',
                'BB10_YOUTUBE_NATIVE_EXIT_PSEUDO_GUARD_B267_R8',
            'BB10_YOUTUBE_NATIVE_EXIT_INLINE_SLOT_REPAIR_B267_R9',
            'data-bb10-youtube-controls-owner',
            'data-bb10-youtube-control-host',
            'youtube-page-controls-only-b267-r1',
            'function playerSlotIntersectsViewport(slot) {',
            'function installYouTubePageOwnedControls() {',
            'function suppressAllPlayerVideoControls() {',
            'installYouTubePageOwnedControls();',
            'video.playsInline = true;',
            "video.setAttribute('playsinline', '');",
            "video.setAttribute('webkit-playsinline', '');",
            'video.controls = false;',
            "video.removeAttribute('controls');",
            'BB10_YOUTUBE_WEBKIT_SHADOW_CONTROL_CSS_REMOVED_B267_R2',
            'visibility:visible!important',
            'opacity:1!important'
        )
        if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
            $splitYouTubeRequiredTokens += @(
                'BB10_YOUTUBE_SHORTS_PAGE_HEIGHT_OWNERSHIP_B268_R1',
                'var selectedFlowSurfaceScope =',
                ':not([data-bb10-youtube-playback-kind="shorts"]) '
            )
            if ($ExpectedBuildId -ge 269) {
                $splitYouTubeRequiredTokens += @(
                    'BB10_YOUTUBE_SHORTS_CAROUSEL_BACKGROUND_CLEAR_B269_R1',
                    'BB10_YOUTUBE_SHORTS_FULL_HOLE_B269_R2',
                    'BB10_YOUTUBE_SHORTS_PAGE_NAV_GESTURE_B269_R4',
                    'selected-flow-inline-page-fullscreen-shorts-intrinsic-visible-contain-swipe-b269-r2',
                    'var shortsCarouselScope =',
                    '.ytShortsCarouselCarouselItem.carousel-item',
                    'function installYouTubeShortsPageNavigationFallback() {',
                    'clear-vertical-swipe-youtube-a11y-nav-command',
                    '.ytShortsCarouselShortsA11yNavButton',
                    'var CLAIM_VERTICAL_DISTANCE = 12;',
                    'function stopIncompatiblePageGesture(event) {',
                    'event.stopImmediatePropagation();',
                    'identity.videoId !== originalVideoId',
                    'data-bb10-youtube-shorts-swipe-owner',
                    'installYouTubeShortsPageNavigationFallback();',
                    'button.click();'
                )
            } else {
                $splitYouTubeRequiredTokens +=
                    'selected-flow-inline-page-fullscreen-shorts-owned-b268-r1'
            }
        } else {
            $splitYouTubeRequiredTokens +=
                'selected-flow-inline-page-fullscreen-owned-b267-r6'
        }
    }
    foreach ($b262YouTubeRequiredToken in
            $splitYouTubeRequiredTokens) {
        if ($b262YouTubeOnlyText.IndexOf(
                $b262YouTubeRequiredToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw (
                "$splitBuildLabel YouTube-only production payload lost a " +
                'required ' +
                "lineage token: $b262YouTubeRequiredToken"
            )
        }
    }
    $splitYouTubeForbiddenTokens = @(
        'captchaProviderKind',
        'captchaResponseSelector',
        'slackCaptchaProbeEnabled',
        'youtubeInteractiveInPlayer',
        'youtubeSeekInPlayer',
        'installInternalScrollAppPolicy',
        'installSlackInteractionPolicy',
        'BB10_BROWSER_COMMON_PROGRESSIVE_WHITE_B262_R1',
        'BB10_BROWSER_COMMON_NATIVE_STATE_B262_R1',
        'BB10_BROWSER_SITE_COMPAT_B262_R1'
    )
    if ($ExpectedBuildId -ge 263) {
        $splitYouTubeForbiddenTokens += @(
            'identity-settle-50ms',
            "querySelectorAll('*')",
            'body[faux-fullscreen=true]{',
            'video{display:block!important'
        )
        if ($ExpectedBuildId -lt 266) {
            $splitYouTubeForbiddenTokens += 'video.html5-main-video{'
        }
        if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) {
            $splitYouTubeForbiddenTokens += @(
                '__bb10_media_controls',
                'toggleFullscreen(state)',
                "Object.defineProperty(video, 'play'",
                "Object.defineProperty(video, 'pause'",
                'height:56.25vw!important',
                'BB10_YOUTUBE_STABLE_PAGE_GEOMETRY_B266_R1',
                'BB10_YOUTUBE_PAGE_OWNED_FULLSCREEN_B266_R1',
                'video::-webkit-media-controls',
                'video::-webkit-media-controls-panel'
            )
        }
        if ($ExpectedBuildId -lt 265) {
            $splitYouTubeForbiddenTokens += @(
                'visibility:visible!important',
                'opacity:1!important'
            )
        } else {
            $splitYouTubeForbiddenTokens += @(
                'BB10_YOUTUBE_STABLE_CONTROLS_B265_R4',
                'BB10_YOUTUBE_REVERSIBLE_FULLSCREEN_B265_R4',
                'BB10_YOUTUBE_TAP_GEOMETRY_ISOLATION_B265_R4',
                '__bb10_youtube_controls_b265_r4',
                'data-bb10-youtube-controls-fullscreen',
                'active-route-bb10-dom-controls-b265-r4',
                'function ensureControlOverlay()',
                'function setControlFullscreen(active, reason)',
                "owner = 'html-video';",
                "owner = 'bb10';",
                'video.controls = true;',
                "video.setAttribute('controls', '')",
                'player.playVideo();',
                'player.pauseVideo();',
                'player.seekTo(',
                'video.play();',
                'video.pause();',
                'video.currentTime =',
                'requestFullscreen(',
                'webkitEnterFullscreen('
            )
        }
    }
    foreach ($b262YouTubeForbiddenToken in
            $splitYouTubeForbiddenTokens) {
        if ($b262YouTubeOnlyText.IndexOf(
                $b262YouTubeForbiddenToken,
                [StringComparison]::Ordinal) -ge 0) {
            throw (
                "$splitBuildLabel YouTube-only production payload retained " +
                'a removed ' +
                "debug/site/common token: $b262YouTubeForbiddenToken"
            )
        }
    }

    $b262GeneralInjectedBytes = $browserCommonByteCount
    $b262SiteInjectedBytes =
        $browserCommonByteCount + $browserSiteCompatByteCount
    $b262YouTubeInjectedBytes =
        $browserCommonByteCount + $b262YouTubeOnlyByteCount
    $b261NativeChromeInjectedBytes = [long]43032
    if ($b262GeneralInjectedBytes -ne $splitCommonExpectedBytes -or
            $b262SiteInjectedBytes -ne
                ($splitCommonExpectedBytes + [long]2289) -or
            $b262YouTubeInjectedBytes -ne
                $splitYouTubeInjectedExpectedBytes -or
            $b262GeneralInjectedBytes -ge $b261NativeChromeInjectedBytes -or
            $b262SiteInjectedBytes -ge $b261NativeChromeInjectedBytes -or
            ($ExpectedBuildId -eq 262 -and
             $b262YouTubeInjectedBytes -ge
                $b261NativeChromeInjectedBytes) -or
            ($ExpectedBuildId -ge 263 -and
             $b262YouTubeOnlyByteCount -ge
                $splitIntegrationExpectedBytes)) {
        throw (
            "$splitBuildLabel production injection budget/regression " +
            'mismatch: ' +
            "general=$b262GeneralInjectedBytes " +
            "site=$b262SiteInjectedBytes " +
            "youtube=$b262YouTubeInjectedBytes " +
            "b261=$b261NativeChromeInjectedBytes"
        )
    }

    function Assert-B262UrlAllowListExact {
        param(
            [Parameter(Mandatory = $true)][string]$Text,
            [Parameter(Mandatory = $true)][string]$Name,
            [Parameter(Mandatory = $true)][string[]]$ExpectedUrls
        )

        $declarationPattern =
            '(?s)static\s+const\s+char\s+\*const\s+' +
            [regex]::Escape($Name) +
            '\[\]\s*=\s*\{(?<body>.*?)\};'
        $declarationMatches = [regex]::Matches(
            $Text, $declarationPattern)
        if ($declarationMatches.Count -ne 1) {
            throw (
                'B262 URL allowlist declaration count mismatch: ' +
                "name=$Name count=$($declarationMatches.Count)"
            )
        }
        $expectedEntryPatterns = @()
        foreach ($expectedUrl in $ExpectedUrls) {
            $expectedEntryPatterns += [regex]::Escape(
                '"' + $expectedUrl + '"')
        }
        $bodyPattern = '^\s*' +
            ($expectedEntryPatterns -join '\s*,\s*') +
            '\s*,\s*NULL\s*$'
        if (-not [regex]::IsMatch(
                $declarationMatches[0].Groups['body'].Value,
                $bodyPattern,
                [Text.RegularExpressions.RegexOptions]::Singleline)) {
            throw "B262 URL allowlist entries/order mismatch: $Name"
        }
    }
    Assert-B262UrlAllowListExact `
        -Text $mainSourceText `
        -Name 'telegram_url_allow_list' `
        -ExpectedUrls @('https://web.telegram.org/*')
    Assert-B262UrlAllowListExact `
        -Text $mainSourceText `
        -Name 'site_compat_url_allow_list' `
        -ExpectedUrls @(
            'https://web.telegram.org/*',
            'https://slack.com/*',
            'https://*.slack.com/*'
        )
    Assert-B262UrlAllowListExact `
        -Text $mainSourceText `
        -Name 'youtube_url_allow_list' `
        -ExpectedUrls @(
            'https://youtube.com/*',
            'https://www.youtube.com/*',
            'https://m.youtube.com/*',
            'https://music.youtube.com/*',
            'https://youtu.be/*',
            'https://youtube-nocookie.com/embed/*',
            'https://www.youtube-nocookie.com/embed/*'
        )

    $b262MainRequiredTokens = @(
        '#define BROWSER_COMMON_SCRIPT_FILE "assets/browser-common.js"',
        '#define BROWSER_COMMON_SCRIPT_MAX_BYTES 32768',
        '#define BROWSER_SITE_COMPAT_SCRIPT_FILE "assets/browser-site-compat.js"',
        '#define BROWSER_SITE_COMPAT_SCRIPT_MAX_BYTES 16384',
        'BB10_BROWSER_SCRIPT_SPLIT_B262_R1',
        'BB10_BROWSER_INTEGRATION_YOUTUBE_ALLOWLIST_B262_R1',
        'youtube-top-document-native-url-plus-host-path',
        'youtube-top-document-start',
        'rejected=non-youtube-media-document',
        'BB10_LOADING_READY_PUSH_B262_R1',
        'BB10_NATIVE_OVERLAY_DAMAGE_SPLIT_B262_R1',
        '#define LOADING_READY_MESSAGE_HANDLER "bb10LoadingReady"',
        '#define LOADING_READY_FALLBACK_POLL_MS 2000',
        '#define LOADING_READY_FALLBACK_GRACE_MS 2000',
        'static unsigned long long browser_next_loading_ready_token(void)',
        'static void browser_bind_loading_ready_push(app_state_t *state)',
        'static bool browser_parse_loading_ready_payload(const char *text,',
        'static void webkit_loading_ready_message_cb(void *manager,',
        '"{\"schema\":\"bb10-loading-ready-v1\","',
        'strcmp(text, canonical) != 0',
        'g_loading_ready_push_received = true;',
        'navigation_generation == g_browser_navigation_generation',
        'g_loading_ready_navigation_generation',
        'cover_generation == g_loading_cover_generation',
        'g_loading_ready_cover_generation',
        'token == g_loading_ready_token',
        '"document-visual-ready-push", 1);',
        'if (fallback_interval_ms < LOADING_READY_FALLBACK_POLL_MS)',
        'browser_bind_loading_ready_push(&g_state);',
        'g_native_parent_surface_dirty',
        'g_native_chrome_dirty',
        'static void browser_mark_native_parent_surface_dirty(void)',
        'static void browser_mark_native_chrome_dirty(void)',
        '#define NATIVE_CHROME_RENDER_MAX_BACKOFF_MS 2000',
        'static bool render_native_chrome_overlay_or_rearm(',
        'g_native_chrome_render_retry_due_ms = now_ms() + retry_delay_ms;',
        'retry_delay_ms = 50;',
        'retry_delay_ms = 200;',
        'retry_delay_ms = 750;',
        'retry_delay_ms = NATIVE_CHROME_RENDER_MAX_BACKOFF_MS;',
        'static bool present_native_overlay(app_state_t *state, bool force)',
        'bool parent_dirty = force || g_native_parent_surface_dirty;',
        'bool chrome_dirty = force || g_native_chrome_dirty;',
        'bool chrome_deferred = !force && sibling_available && chrome_dirty &&',
        'if (!parent_dirty && (!chrome_dirty || chrome_deferred)) {',
        'g_native_parent_surface_dirty = false;',
        'g_native_chrome_dirty = chrome_deferred;'
    )
    foreach ($b262MainRequiredToken in $b262MainRequiredTokens) {
        if ($mainSourceText.IndexOf(
                $b262MainRequiredToken,
                [StringComparison]::Ordinal) -lt 0) {
            throw "B262 main source is missing: $b262MainRequiredToken"
        }
    }
    if ([regex]::Matches(
            $mainSourceText,
            '\bg_native_overlay_dirty\b').Count -ne 0) {
        throw 'B262 main source retained the monolithic overlay dirty flag'
    }

    if ($ExpectedBuildId -eq 263) {
        # Hash the exact committed blob captured from BaseStream above. Never
        # derive an identity from PowerShell's decoded native-command text.
        $b263MainSourceAlgorithm =
            [Security.Cryptography.SHA256]::Create()
        try {
            $b263MainSourceSha256 =
                ([BitConverter]::ToString(
                    $b263MainSourceAlgorithm.ComputeHash(
                        $b263MainSourceBytes))).Replace(
                    '-', '').ToLowerInvariant()
        }
        finally {
            $b263MainSourceAlgorithm.Dispose()
        }
        if ($b263MainSourceBytes.LongLength -ne 1252832 -or
                $b263MainSourceSha256 -cne
                    '9f74b0f58518b4bb71a122edcb5da9209e5b7e5d6c7ddb7bfb0afbc6ed954bf1') {
            throw (
                'B263 pinned main.c identity mismatch: ' +
                "bytes=$($b263MainSourceBytes.LongLength) " +
                "sha256=$b263MainSourceSha256"
            )
        }

        $b263MainRequiredTokens = @(
            'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B263_R1',
            'youtube-route=watch-v,shorts,embed,live,youtu.be-video|',
            'video-id=[A-Za-z0-9_-]{3,128}|identity=kind+video-id|',
            'id-route-trailing-slash=single-optional|',
            'scroll=physical+compositor-v8-offset+post-epoch-publication|',
            'resume=slot-generation+window-sequence+monotonic-order|',
            'non-youtube-transition=fresh-replay-fence|first-post=required|',
            'fullscreen=element+geometry',
            "while (host_end > host_start && host_end[-1] == '.')",
            'static bool browser_youtube_video_id_copy(',
            'if (!start || length < 3 || length > 128 || !output ||',
            'static bool browser_youtube_path_video_id(',
            "if (end > identifier && end[-1] == '/')",
            'static bool browser_youtube_watch_query_video_id(',
            'static bool browser_url_youtube_playback_identity(',
            '!browser_uri_scheme_is(url, "https")',
            'path_length == 6 && strncmp(path, "/watch", 6) == 0',
            'browser_youtube_path_video_id(path, "/shorts/",',
            'browser_youtube_path_video_id(path, "/embed/",',
            'browser_youtube_path_video_id(path, "/live/",',
            'browser_url_host_matches_domain(url, "youtu.be", false)',
            'browser_url_host_matches_domain(',
            'url, "youtube-nocookie.com", false)',
            'url, "www.youtube-nocookie.com", false)',
            '#define MEDIA_SCROLLBAR_TOKEN_COUNT 15',
            '#define MEDIA_SCROLLBAR_RECORD_MAX 320',
            'static bool browser_media_parse_decimal_unsigned_token(',
            'value > (limit - digit) / 10ULL',
            'static bool browser_media_parse_decimal_float_token(',
            'errno == ERANGE || !end || *end || !isfinite(value)',
            'static bool browser_media_tokenize_scrollbar_record(',
            'length = strnlen(buffer, MEDIA_SCROLLBAR_RECORD_MAX);',
            'return count == MEDIA_SCROLLBAR_TOKEN_COUNT;',
            'char buffer[MEDIA_SCROLLBAR_RECORD_MAX + 1] = { 0 };',
            'char verify[MEDIA_SCROLLBAR_RECORD_MAX + 1] = { 0 };',
            'MEDIA_SCROLLBAR_RECORD_MAX, 0);',
            'count <= 0 || count >= MEDIA_SCROLLBAR_RECORD_MAX ||',
            'memcmp(buffer, verify, (size_t)count) != 0',
            "memchr(buffer, '\0', (size_t)count) != NULL",
            'g_media_geometry_slot_generation',
            'g_media_native_geometry_slot_generation_floor',
            'g_media_geometry_observed_sequence',
            'g_media_geometry_observed_window_id',
            'g_media_geometry_observed_monotonic_ns',
            'g_media_native_non_youtube_wait_fresh_geometry',
            'static uint64_t browser_media_webcore_window_slot_generation(',
            'static bool browser_media_native_geometry_record_fresh(',
            'selected_generation !=',
            'record->monotonicNanoseconds > g_media_native_fresh_after_ns',
            'g_media_native_last_accepted_geometry_ns',
            'static void browser_media_native_route_transition(',
            'static void browser_media_native_require_fresh_scrollbar(',
            'static void browser_media_screen_post_observe(',
            'g_webcore_media_windows[index].first_post_seen = true;',
            'browser_media_screen_post_observe(event_window);',
            'if (g_element_fullscreen_active != mapped_fullscreen)',
            'if (youtube_document && !youtube_playback) {',
            '"youtube-non-player-geometry"',
            'if (new_youtube_document && !new_valid)',
            '"youtube-non-player-route"',
            '"scrollbar-v8-regressive-order"',
            '"scrollbar-v8-ambiguous-order"',
            'state=regressive-hidden',
            'state=ambiguous-hidden',
            'GATE10_MEDIA_FAIL_CLOSED_B263_NON_YOUTUBE_FRESH',
            'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=0 fail_closed=b263',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off'
        )
        foreach ($b263MainRequiredToken in $b263MainRequiredTokens) {
            if ($mainSourceText.IndexOf(
                    $b263MainRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B263 main source is missing: $b263MainRequiredToken"
            }
        }
        if ([regex]::Matches(
                $mainSourceText,
                [regex]::Escape(
                    'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B263_R1')).Count -ne 2) {
            throw 'B263 main source fail-closed marker count mismatch'
        }

        $b263ScrollbarParserStart = $mainSourceText.IndexOf(
            'static bool browser_media_parse_scrollbar_sample(',
            [StringComparison]::Ordinal)
        $b263ScrollbarParserEnd = if ($b263ScrollbarParserStart -ge 0) {
            $mainSourceText.IndexOf(
                'static void browser_media_poll_scrollbar_gate(void)',
                $b263ScrollbarParserStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b263ScrollbarParserStart -lt 0 -or
                $b263ScrollbarParserEnd -le $b263ScrollbarParserStart) {
            throw 'B263 bounded V8 scrollbar parser/read block is missing'
        }
        $b263ScrollbarParserText = $mainSourceText.Substring(
            $b263ScrollbarParserStart,
            $b263ScrollbarParserEnd - $b263ScrollbarParserStart)
        if ($b263ScrollbarParserText.IndexOf(
                'sscanf', [StringComparison]::Ordinal) -ge 0) {
            throw 'B263 V8 scrollbar parser/read path retains sscanf'
        }

        $b263PhysicalScrollBeginPattern =
            'browser_media_native_scroll_begin\(\s*"'
        if ([regex]::Matches(
                $mainSourceText,
                $b263PhysicalScrollBeginPattern).Count -ne 3) {
            throw 'B263 physical scroll suppression must have exactly three publishers'
        }
        foreach ($b263PhysicalScrollReason in @(
            'browser_media_native_scroll_begin("vertical-axis-dispatch")',
            'browser_media_native_scroll_begin("kinetic-vertical-dispatch")',
            'browser_media_native_scroll_begin("trackpad-scroll-packet")'
        )) {
            if ([regex]::Matches(
                    $mainSourceText,
                    [regex]::Escape($b263PhysicalScrollReason)).Count -ne 1) {
                throw (
                    'B263 physical scroll suppression publisher mismatch: ' +
                    $b263PhysicalScrollReason
                )
            }
        }

        $b263GeometryPollStart = $mainSourceText.IndexOf(
            'static void browser_media_poll_webcore_geometry(void)',
            [StringComparison]::Ordinal)
        $b263SelectedIndex = $mainSourceText.IndexOf(
            'selected = browser_media_find_webcore_window(record.windowId);',
            $b263GeometryPollStart,
            [StringComparison]::Ordinal)
        $b263UnknownSelectedIndex = $mainSourceText.IndexOf(
            'if ((youtube_playback ||',
            $b263SelectedIndex,
            [StringComparison]::Ordinal)
        $b263ObservedDedupIndex = $mainSourceText.IndexOf(
            'if (record.sequence == g_media_geometry_observed_sequence &&',
            $b263UnknownSelectedIndex,
            [StringComparison]::Ordinal)
        $b263NonPlayerHideIndex = $mainSourceText.IndexOf(
            'if (youtube_document && !youtube_playback) {',
            $b263ObservedDedupIndex,
            [StringComparison]::Ordinal)
        if ($b263GeometryPollStart -lt 0 -or
                $b263SelectedIndex -le $b263GeometryPollStart -or
                $b263UnknownSelectedIndex -le $b263SelectedIndex -or
                $b263ObservedDedupIndex -le $b263UnknownSelectedIndex -or
                $b263NonPlayerHideIndex -le $b263ObservedDedupIndex) {
            throw (
                'B263 geometry poll must reject an unknown selected window ' +
                'before observed dedup and hide denied YouTube routes'
            )
        }
        $b263YouTubePlaybackBranchIndex = $mainSourceText.IndexOf(
            'if (youtube_playback) {',
            $b263NonPlayerHideIndex,
            [StringComparison]::Ordinal)
        $b263HiddenCurrentStart = $mainSourceText.IndexOf(
            'if (!mapped_visible) {',
            $b263YouTubePlaybackBranchIndex,
            [StringComparison]::Ordinal)
        $b263VisibleParityStart = if ($b263HiddenCurrentStart -ge 0) {
            $mainSourceText.IndexOf(
                '} else if (!browser_media_native_geometry_allowed(&record,',
                $b263HiddenCurrentStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b263YouTubePlaybackBranchIndex -le $b263NonPlayerHideIndex -or
                $b263HiddenCurrentStart -le $b263YouTubePlaybackBranchIndex -or
                $b263VisibleParityStart -le $b263HiddenCurrentStart) {
            throw 'B263 current-owner hidden tombstone branch is missing'
        }
        $b263HiddenCurrentText = $mainSourceText.Substring(
            $b263HiddenCurrentStart,
            $b263VisibleParityStart - $b263HiddenCurrentStart)
        foreach ($b263HiddenCurrentRequiredToken in @(
            'if (selected != g_media_screen_window)',
            'browser_media_native_geometry_record_fresh(&record,',
            'browser_media_native_accept_geometry_record(&record, false,'
        )) {
            if ($b263HiddenCurrentText.IndexOf(
                    $b263HiddenCurrentRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw (
                    'B263 current-owner hidden tombstone lost its fresh ' +
                    "owner gate: $b263HiddenCurrentRequiredToken"
                )
            }
        }
        if ($b263HiddenCurrentText.IndexOf(
                'g_element_fullscreen_active',
                [StringComparison]::Ordinal) -ge 0) {
            throw 'B263 hidden current-owner tombstone incorrectly requires fullscreen parity'
        }

        $b263PostObserverStart = $mainSourceText.IndexOf(
            'static void browser_media_screen_post_observe(',
            $b263GeometryPollStart,
            [StringComparison]::Ordinal)
        $b263PostStateIndex = $mainSourceText.IndexOf(
            'g_webcore_media_windows[index].first_post_seen = true;',
            $b263PostObserverStart,
            [StringComparison]::Ordinal)
        $b263PostDiagnosticsIndex = $mainSourceText.IndexOf(
            '#if BB10_BUILD_DIAGNOSTICS',
            $b263PostObserverStart,
            [StringComparison]::Ordinal)
        $b263PostDiagnosticsEnd = $mainSourceText.IndexOf(
            '#endif',
            $b263PostDiagnosticsIndex,
            [StringComparison]::Ordinal)
        $b263FirstPostLogIndex = $mainSourceText.IndexOf(
            'GATE10_MEDIA_FAIL_CLOSED_B263_FIRST_POST',
            $b263PostObserverStart,
            [StringComparison]::Ordinal)
        if ($b263PostObserverStart -lt 0 -or
                $b263PostStateIndex -le $b263PostObserverStart -or
                $b263PostDiagnosticsIndex -le $b263PostStateIndex -or
                $b263PostDiagnosticsEnd -le $b263PostDiagnosticsIndex -or
                $b263FirstPostLogIndex -le $b263PostDiagnosticsIndex -or
                $b263FirstPostLogIndex -ge $b263PostDiagnosticsEnd) {
            throw (
                'B263 first-POST state must update in Release while its ' +
                'verbose observation log remains diagnostics-only'
            )
        }

        foreach ($b263MainForbiddenToken in @(
            'resume=window-sequence+monotonic-order|',
            'register_script_message_handler_fn(manager, MEDIA_MESSAGE_HANDLER'
        )) {
            if ($mainSourceText.IndexOf(
                    $b263MainForbiddenToken,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "B263 main source retains a forbidden media gate token: $b263MainForbiddenToken"
            }
        }

        $b263ReleaseGateLogs = @(
            'GATE10_MEDIA_FAIL_CLOSED_B263 enabled=%d contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_RESET reason=%s youtube=%d route_allowed=%d sequence_floor=%u first_posts_reset=%d contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_IDENTITY changed=1 old_kind=%d new_kind=%d reason=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_HIDE reason=%s contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLL state=hidden reason=%s sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLL state=await-fresh reason=%s sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLLBAR state=invalid-hidden sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLLBAR state=regressive-hidden publication=%u published_ms=%lld previous_ms=%lld sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLLBAR state=ambiguous-hidden publication=%u published_ms=%lld sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLLBAR state=hidden publication=%u offset_y=%.3f sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_SCROLLBAR state=await-fresh publication=%u offset_y=%.3f sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_FRESH accepted=1 sequence=%u floor=%u timestamp_ns=%llu fullscreen=%d',
            'GATE10_MEDIA_FAIL_CLOSED_B263_NON_YOUTUBE_FRESH accepted=1 sequence=%u timestamp_ns=%llu',
            'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=0 fail_closed=b263',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off'
        )
        foreach ($b263ReleaseGateLog in $b263ReleaseGateLogs) {
            if ($mainSourceText.IndexOf(
                    $b263ReleaseGateLog,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B263 main source is missing a Release gate log: $b263ReleaseGateLog"
            }
        }
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns $b263ReleaseGateLogs
    } elseif ($ExpectedBuildId -eq 264 -or
            $ExpectedBuildId -eq 265) {
        # Hash the exact committed blob captured from git cat-file's raw
        # stdout BaseStream. PowerShell's native-command text decoding is not
        # an identity boundary on a Windows Korean locale.
        $b264MainSourceAlgorithm =
            [Security.Cryptography.SHA256]::Create()
        try {
            $b264MainSourceSha256 =
                ([BitConverter]::ToString(
                    $b264MainSourceAlgorithm.ComputeHash(
                        $b264MainSourceBytes))).Replace(
                    '-', '').ToLowerInvariant()
        }
        finally {
            $b264MainSourceAlgorithm.Dispose()
        }
        if ($b264MainSourceBytes.LongLength -ne 1257951 -or
                $b264MainSourceSha256 -cne
                    'ef56bd69d05b7db92706f2486cb76d747313e86398a020d88fd5c02e73df5c17') {
            throw (
                'B264 pinned main.c identity mismatch: ' +
                "bytes=$($b264MainSourceBytes.LongLength) " +
                "sha256=$b264MainSourceSha256"
            )
        }

        $b264MainRequiredTokens = @(
            'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B264_R1',
            'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B264_R1|lineage=B263|',
            'youtube-route=watch-v,shorts,embed,live,youtu.be-video|',
            'video-id=[A-Za-z0-9_-]{3,128}|identity=kind+video-id|',
            'id-route-trailing-slash=single-optional|',
            'scroll=v8-unseen-open,trusted,wait-fresh+',
            'physical-hide-preserve-v8+idle-recheck-begin-epoch|',
            'resume=slot-generation+window-sequence+monotonic-order|',
            'non-youtube-transition=fresh-replay-fence|',
            'first-post=diagnostic-slot-lifetime,visibility-gate=none|',
            'fullscreen=element-active-requires-fullrect,inline-fullrect-allowed',
            'MEDIA_NATIVE_SCROLLBAR_UNSEEN = 0,',
            'MEDIA_NATIVE_SCROLLBAR_TRUSTED,',
            'MEDIA_NATIVE_SCROLLBAR_WAIT_FRESH',
            'static void browser_media_native_begin_unseen_scrollbar(',
            'static void browser_media_native_require_fresh_scrollbar(',
            '#define MEDIA_SCROLLBAR_TOKEN_COUNT 15',
            '#define MEDIA_SCROLLBAR_RECORD_MAX 320',
            'static bool browser_media_parse_decimal_unsigned_token(',
            'static bool browser_media_parse_decimal_float_token(',
            'static bool browser_media_tokenize_scrollbar_record(',
            'char buffer[MEDIA_SCROLLBAR_RECORD_MAX + 1] = { 0 };',
            'char verify[MEDIA_SCROLLBAR_RECORD_MAX + 1] = { 0 };',
            'count <= 0 || count >= MEDIA_SCROLLBAR_RECORD_MAX ||',
            "memchr(buffer, '\0', (size_t)count) != NULL",
            'g_media_native_geometry_slot_generation_floor',
            'g_media_geometry_observed_monotonic_ns',
            'g_media_native_non_youtube_wait_fresh_geometry',
            'static bool browser_url_youtube_playback_identity(',
            'static bool browser_media_native_geometry_record_fresh(',
            'static void browser_media_native_route_transition(',
            'GATE10_MEDIA_FAIL_CLOSED_B263_NON_YOUTUBE_FRESH',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off'
        )
        foreach ($b264MainRequiredToken in $b264MainRequiredTokens) {
            if ($mainSourceText.IndexOf(
                    $b264MainRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 main source is missing: $b264MainRequiredToken"
            }
        }
        if ([regex]::Matches(
                $mainSourceText,
                [regex]::Escape(
                    'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B264_R1')).Count -ne 2) {
            throw 'B264 main source fail-closed marker count mismatch'
        }

        $b264ScrollbarParserStart = $mainSourceText.IndexOf(
            'static bool browser_media_parse_scrollbar_sample(',
            [StringComparison]::Ordinal)
        $b264ScrollbarParserEnd = if (
                $b264ScrollbarParserStart -ge 0) {
            $mainSourceText.IndexOf(
                'static void browser_media_poll_scrollbar_gate(void)',
                $b264ScrollbarParserStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264ScrollbarParserStart -lt 0 -or
                $b264ScrollbarParserEnd -le $b264ScrollbarParserStart) {
            throw 'B264 bounded V8 scrollbar parser/read block is missing'
        }
        $b264ScrollbarParserText = $mainSourceText.Substring(
            $b264ScrollbarParserStart,
            $b264ScrollbarParserEnd - $b264ScrollbarParserStart)
        if ($b264ScrollbarParserText.IndexOf(
                'sscanf', [StringComparison]::Ordinal) -ge 0) {
            throw 'B264 V8 scrollbar parser/read path retains sscanf'
        }

        $b264ScrollStateStart = $mainSourceText.IndexOf(
            'static void browser_media_native_require_fresh_scrollbar(',
            [StringComparison]::Ordinal)
        $b264ScrollStateEnd = if ($b264ScrollStateStart -ge 0) {
            $mainSourceText.IndexOf(
                'static void browser_media_native_gate_reset(',
                $b264ScrollStateStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264ScrollStateStart -lt 0 -or
                $b264ScrollStateEnd -le $b264ScrollStateStart) {
            throw 'B264 V8 UNSEEN/TRUSTED/WAIT_FRESH transition block is missing'
        }
        $b264ScrollStateText = $mainSourceText.Substring(
            $b264ScrollStateStart,
            $b264ScrollStateEnd - $b264ScrollStateStart)
        foreach ($b264ScrollStateToken in @(
            'g_media_native_scrollbar_state = MEDIA_NATIVE_SCROLLBAR_WAIT_FRESH;',
            'g_media_native_scrollbar_suppressed = true;',
            'g_media_native_scrollbar_state = MEDIA_NATIVE_SCROLLBAR_UNSEEN;',
            'g_media_native_scrollbar_suppressed = false;'
        )) {
            if ($b264ScrollStateText.IndexOf(
                    $b264ScrollStateToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 scrollbar tri-state transition is missing: $b264ScrollStateToken"
            }
        }

        $b264PhysicalBeginStart = $mainSourceText.IndexOf(
            "static void browser_media_native_scroll_begin(const char *reason)`n{",
            [StringComparison]::Ordinal)
        $b264PhysicalEndStart = if ($b264PhysicalBeginStart -ge 0) {
            $mainSourceText.IndexOf(
                "static void browser_media_native_scroll_end(const char *reason)`n{",
                $b264PhysicalBeginStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        $b264PhysicalEnd = if ($b264PhysicalEndStart -ge 0) {
            $mainSourceText.IndexOf(
                'static bool browser_media_parse_scrollbar_sample(',
                $b264PhysicalEndStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264PhysicalBeginStart -lt 0 -or
                $b264PhysicalEndStart -le $b264PhysicalBeginStart -or
                $b264PhysicalEnd -le $b264PhysicalEndStart) {
            throw 'B264 physical scroll begin/end blocks are missing'
        }
        $b264PhysicalBeginText = $mainSourceText.Substring(
            $b264PhysicalBeginStart,
            $b264PhysicalEndStart - $b264PhysicalBeginStart)
        $b264PhysicalEndText = $mainSourceText.Substring(
            $b264PhysicalEndStart,
            $b264PhysicalEnd - $b264PhysicalEndStart)
        foreach ($b264PhysicalBeginToken in @(
            'g_media_native_physical_scroll_suppressed = true;',
            'g_media_native_scrollbar_poll_due_ms = 0;',
            'browser_media_native_require_fresh_geometry(reason,',
            'state=physical-hidden'
        )) {
            if ($b264PhysicalBeginText.IndexOf(
                    $b264PhysicalBeginToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 physical begin lost preserve-V8 behavior: $b264PhysicalBeginToken"
            }
        }
        if ($b264PhysicalBeginText.IndexOf(
                'browser_media_native_require_fresh_scrollbar',
                [StringComparison]::Ordinal) -ge 0) {
            throw 'B264 physical begin must preserve the V8 scrollbar state'
        }
        foreach ($b264PhysicalEndToken in @(
            'g_media_native_physical_scroll_suppressed = false;',
            'g_media_geometry_observed_sequence = 0;',
            "g_media_geometry_observed_window_id[0] = '\0';",
            'g_media_geometry_observed_monotonic_ns = 0;',
            'g_media_native_scrollbar_poll_due_ms = 0;',
            'state=idle-recheck-begin-epoch'
        )) {
            if ($b264PhysicalEndText.IndexOf(
                    $b264PhysicalEndToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 physical end lost begin-epoch replay: $b264PhysicalEndToken"
            }
        }
        foreach ($b264PhysicalEndForbiddenToken in @(
            'browser_media_native_require_fresh_geometry',
            'browser_media_native_require_fresh_scrollbar'
        )) {
            if ($b264PhysicalEndText.IndexOf(
                    $b264PhysicalEndForbiddenToken,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "B264 physical end incorrectly moves an epoch: $b264PhysicalEndForbiddenToken"
            }
        }
        if ([regex]::Matches(
                $mainSourceText,
                'browser_media_native_scroll_begin\(\s*"').Count -ne 3) {
            throw 'B264 physical scroll suppression must have exactly three publishers'
        }

        $b264ScrollbarPollStart = $mainSourceText.IndexOf(
            'static void browser_media_poll_scrollbar_gate(void)',
            [StringComparison]::Ordinal)
        $b264ScrollbarPollEnd = if ($b264ScrollbarPollStart -ge 0) {
            $mainSourceText.IndexOf(
                'static bool browser_media_native_geometry_record_fresh(',
                $b264ScrollbarPollStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264ScrollbarPollStart -lt 0 -or
                $b264ScrollbarPollEnd -le $b264ScrollbarPollStart) {
            throw 'B264 scrollbar fail-closed polling block is missing'
        }
        $b264ScrollbarPollText = $mainSourceText.Substring(
            $b264ScrollbarPollStart,
            $b264ScrollbarPollEnd - $b264ScrollbarPollStart)
        foreach ($b264ScrollbarPollToken in @(
            'MEDIA_NATIVE_SCROLLBAR_UNSEEN',
            'g_media_native_scrollbar_suppressed = false;',
            'MEDIA_NATIVE_SCROLLBAR_TRUSTED',
            'browser_media_native_require_fresh_scrollbar(now);',
            'MEDIA_NATIVE_SCROLLBAR_WAIT_FRESH',
            'state=invalid-after-trust-hidden',
            'state=regressive-after-trust-hidden',
            'state=ambiguous-after-trust-hidden',
            'state=trusted-first-sample',
            'state=top-await-fresh-geometry'
        )) {
            if ($b264ScrollbarPollText.IndexOf(
                    $b264ScrollbarPollToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 scrollbar poll lost fail-closed tri-state behavior: $b264ScrollbarPollToken"
            }
        }

        $b264GeometryAllowedStart = $mainSourceText.IndexOf(
            'static bool browser_media_native_geometry_allowed(',
            [StringComparison]::Ordinal)
        $b264GeometryAllowedEnd = if ($b264GeometryAllowedStart -ge 0) {
            $mainSourceText.IndexOf(
                'static bool browser_media_geometry_record_valid(',
                $b264GeometryAllowedStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264GeometryAllowedStart -lt 0 -or
                $b264GeometryAllowedEnd -le $b264GeometryAllowedStart) {
            throw 'B264 native geometry eligibility block is missing'
        }
        $b264GeometryAllowedText = $mainSourceText.Substring(
            $b264GeometryAllowedStart,
            $b264GeometryAllowedEnd - $b264GeometryAllowedStart)
        foreach ($b264GeometryAllowedToken in @(
            'if (g_element_fullscreen_active && !mapped_fullscreen)',
            'fullscreen_exempt = g_element_fullscreen_active && mapped_fullscreen;',
            'if (!fullscreen_exempt &&'
        )) {
            if ($b264GeometryAllowedText.IndexOf(
                    $b264GeometryAllowedToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 active-fullscreen-only parity is missing: $b264GeometryAllowedToken"
            }
        }
        if ($b264GeometryAllowedText.IndexOf(
                'g_element_fullscreen_active != mapped_fullscreen',
                [StringComparison]::Ordinal) -ge 0) {
            throw 'B264 must allow a legitimate inline full-rectangle video'
        }

        $b264GateResetStart = $mainSourceText.IndexOf(
            "static void browser_media_native_gate_reset(const char *reason)`n{",
            [StringComparison]::Ordinal)
        $b264GateResetEnd = if ($b264GateResetStart -ge 0) {
            $mainSourceText.IndexOf(
                'static void browser_media_native_route_transition(',
                $b264GateResetStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        $b264PostObserverStart = $mainSourceText.IndexOf(
            'static void browser_media_screen_post_observe(',
            [StringComparison]::Ordinal)
        $b264PostObserverEnd = if ($b264PostObserverStart -ge 0) {
            $mainSourceText.IndexOf(
                'static bool browser_media_register_screen_window(',
                $b264PostObserverStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264GateResetStart -lt 0 -or
                $b264GateResetEnd -le $b264GateResetStart -or
                $b264PostObserverStart -lt 0 -or
                $b264PostObserverEnd -le $b264PostObserverStart) {
            throw 'B264 reset/first-POST diagnostic blocks are missing'
        }
        $b264GateResetText = $mainSourceText.Substring(
            $b264GateResetStart,
            $b264GateResetEnd - $b264GateResetStart)
        $b264PostObserverText = $mainSourceText.Substring(
            $b264PostObserverStart,
            $b264PostObserverEnd - $b264PostObserverStart)
        $b264PostStateIndex = $b264PostObserverText.IndexOf(
            'g_webcore_media_windows[index].first_post_seen = true;',
            [StringComparison]::Ordinal)
        $b264PostDiagnosticsIndex = $b264PostObserverText.IndexOf(
            '#if BB10_BUILD_DIAGNOSTICS',
            [StringComparison]::Ordinal)
        $b264PostLogIndex = $b264PostObserverText.IndexOf(
            'GATE10_MEDIA_FIRST_POST_B264',
            [StringComparison]::Ordinal)
        $b264PostDiagnosticsEnd = $b264PostObserverText.IndexOf(
            '#endif',
            [StringComparison]::Ordinal)
        if ($b264PostStateIndex -lt 0 -or
                $b264PostDiagnosticsIndex -le $b264PostStateIndex -or
                $b264PostLogIndex -le $b264PostDiagnosticsIndex -or
                $b264PostDiagnosticsEnd -le $b264PostLogIndex -or
                $b264GateResetText.IndexOf(
                    'first_post_seen',
                    [StringComparison]::Ordinal) -ge 0 -or
                $b264PostObserverText.IndexOf(
                    'g_media_screen_visible',
                    [StringComparison]::Ordinal) -ge 0 -or
                $b264PostObserverText.IndexOf(
                    'browser_media_apply_screen_window(',
                    [StringComparison]::Ordinal) -ge 0) {
            throw (
                'B264 first POST must be slot-lifetime diagnostics only, ' +
                'with no visibility gate or route-reset dependency'
            )
        }

        foreach ($b264MainForbiddenToken in @(
            'static bool g_media_native_scrollbar_wait_fresh',
            'browser_media_webcore_window_first_post_seen',
            'reset_first_posts',
            'first-post=required|',
            'if (g_element_fullscreen_active != mapped_fullscreen)',
            'register_script_message_handler_fn(manager, MEDIA_MESSAGE_HANDLER'
        )) {
            if ($mainSourceText.IndexOf(
                    $b264MainForbiddenToken,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "B264 main source retains a forbidden recovery token: $b264MainForbiddenToken"
            }
        }

        function ConvertFrom-B264CStringLiteral {
            param([Parameter(Mandatory = $true)][string]$Literal)

            if ($Literal.Length -lt 2 -or
                    $Literal[0] -ne [char]34 -or
                    $Literal[$Literal.Length - 1] -ne [char]34) {
                throw 'B264 reCAPTCHA format contains an invalid C literal'
            }
            $builder = New-Object Text.StringBuilder
            for ($index = 1; $index -lt $Literal.Length - 1; $index++) {
                $character = $Literal[$index]
                if ($character -ne [char]92) {
                    [void]$builder.Append($character)
                    continue
                }
                $index++
                if ($index -ge $Literal.Length - 1) {
                    throw 'B264 reCAPTCHA format contains a truncated C escape'
                }
                $escape = [int]$Literal[$index]
                switch ($escape) {
                    34 { [void]$builder.Append([char]34); break }
                    92 { [void]$builder.Append([char]92); break }
                    110 { [void]$builder.Append([char]10); break }
                    114 { [void]$builder.Append([char]13); break }
                    116 { [void]$builder.Append([char]9); break }
                    default {
                        throw "B264 reCAPTCHA format has an unsupported C escape: $escape"
                    }
                }
            }
            return $builder.ToString()
        }

        $b264RecaptchaBufferMatches = [regex]::Matches(
            $mainSourceText,
            'char\s+recaptcha_handshake_timeout_script\[5200\];')
        $b264RecaptchaSourceStart = $mainSourceText.IndexOf(
            'snprintf(recaptcha_handshake_timeout_script,',
            [StringComparison]::Ordinal)
        $b264RecaptchaSourceEnd = if ($b264RecaptchaSourceStart -ge 0) {
            $mainSourceText.IndexOf(
                'recaptcha_handshake_timeout_ms);',
                $b264RecaptchaSourceStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264RecaptchaBufferMatches.Count -ne 1 -or
                $b264RecaptchaSourceStart -lt 0 -or
                $b264RecaptchaSourceEnd -le $b264RecaptchaSourceStart) {
            throw 'B264 reCAPTCHA handshake script buffer/format is missing'
        }
        $b264RecaptchaSourceEnd +=
            'recaptcha_handshake_timeout_ms);'.Length
        $b264RecaptchaSourceText = $mainSourceText.Substring(
            $b264RecaptchaSourceStart,
            $b264RecaptchaSourceEnd - $b264RecaptchaSourceStart)
        $b264RecaptchaLiteralMatches = [regex]::Matches(
            $b264RecaptchaSourceText,
            '"(?:\\.|[^"\\])*"',
            [Text.RegularExpressions.RegexOptions]::Singleline)
        if ($b264RecaptchaLiteralMatches.Count -ne 30) {
            throw (
                'B264 reCAPTCHA format literal count mismatch: ' +
                $b264RecaptchaLiteralMatches.Count
            )
        }
        $b264RecaptchaFormatBuilder = New-Object Text.StringBuilder
        foreach ($b264RecaptchaLiteralMatch in
                $b264RecaptchaLiteralMatches) {
            [void]$b264RecaptchaFormatBuilder.Append(
                (ConvertFrom-B264CStringLiteral `
                    -Literal $b264RecaptchaLiteralMatch.Value))
        }
        $b264RecaptchaFormatText =
            $b264RecaptchaFormatBuilder.ToString()
        if ([regex]::Matches(
                $b264RecaptchaFormatText,
                [regex]::Escape('%d')).Count -ne 1) {
            throw 'B264 reCAPTCHA format must contain exactly one timeout slot'
        }
        $b264RecaptchaScriptText =
            $b264RecaptchaFormatText.Replace('%d', '60000')
        $b264RecaptchaGeneratedBytes =
            [Text.Encoding]::UTF8.GetByteCount($b264RecaptchaScriptText)
        $b264RecaptchaBufferBytes = 5200
        $b264RecaptchaHeadroomBytes =
            $b264RecaptchaBufferBytes - $b264RecaptchaGeneratedBytes - 1
        if ($b264RecaptchaGeneratedBytes -ne 2748 -or
                $b264RecaptchaHeadroomBytes -ne 2451 -or
                $b264RecaptchaHeadroomBytes -lt 2048) {
            throw (
                'B264 reCAPTCHA generated script size/headroom mismatch: ' +
                "generated=$b264RecaptchaGeneratedBytes " +
                "buffer=$b264RecaptchaBufferBytes " +
                "headroom=$b264RecaptchaHeadroomBytes"
            )
        }
        foreach ($b264RecaptchaRequiredToken in @(
            "cr='XOqlk8PL_yVx6IdpLbpXdiLy',lr='A7KpaEASfhDcK0nXxgQEyyYv'",
            'if(typeof f!==''function''||v!==15000||v>=t||!scope())return n.apply(this,arguments);',
            'x=!u&&/(?:^|[^\w$])(?:new\s+)?Error\s*\(\s*(["''])reCAPTCHA Timeout\1\s*\)/.test(s);',
            'else if(!m.fallbackUsed){if(u)m.sourceUnavailable++;',
            'if(line(k,cr,''ko'',380)){c=2;r=''current-ko-380'';}else if(line(k,cr,''en'',382)){c=3;r=''current-en-382'';}',
            'else if(line(k,lr,''ko'',657)){c=4;r=''legacy-ko-657'';}else if(line(k,lr,''en'',660)){c=5;r=''legacy-en-660'';}',
            'if(c)m.fallbackUsed=1;',
            'if(!c)return n.apply(this,arguments);'
        )) {
            if ($b264RecaptchaScriptText.IndexOf(
                    $b264RecaptchaRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 reCAPTCHA exact-source/fallback contract is missing: $b264RecaptchaRequiredToken"
            }
        }
        if ([regex]::Matches(
                $b264RecaptchaScriptText,
                [regex]::Escape('reCAPTCHA Timeout')).Count -ne 1 -or
                $b264RecaptchaScriptText.IndexOf(
                    "indexOf('reCAPTCHA Timeout')",
                    [StringComparison]::Ordinal) -ge 0 -or
                $b264RecaptchaScriptText.IndexOf(
                    "includes('reCAPTCHA Timeout')",
                    [StringComparison]::Ordinal) -ge 0) {
            throw 'B264 reCAPTCHA hook may match an unrelated RPC timeout'
        }
        $b264WitnessStart = $b264RecaptchaScriptText.IndexOf(
            'function witness(v,c,r){',
            [StringComparison]::Ordinal)
        $b264WitnessEnd = if ($b264WitnessStart -ge 0) {
            $b264RecaptchaScriptText.IndexOf(
                'window.setTimeout=function',
                $b264WitnessStart,
                [StringComparison]::Ordinal)
        } else {
            -1
        }
        if ($b264WitnessStart -lt 0 -or
                $b264WitnessEnd -le $b264WitnessStart) {
            throw 'B264 reCAPTCHA witness block is missing'
        }
        $b264WitnessText = $b264RecaptchaScriptText.Substring(
            $b264WitnessStart,
            $b264WitnessEnd - $b264WitnessStart)
        foreach ($b264WitnessRequiredToken in @(
            'responsePresent:false',
            'responseLength:0',
            'matchCode:c',
            'matchSignature:r',
            'atMs:0'
        )) {
            if ($b264WitnessText.IndexOf(
                    $b264WitnessRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 reCAPTCHA privacy witness is missing: $b264WitnessRequiredToken"
            }
        }
        foreach ($b264WitnessForbiddenToken in @(
            'response:',
            'token:',
            'source:',
            'stack:',
            'href:',
            'url:',
            'callback:'
        )) {
            if ($b264WitnessText.IndexOf(
                    $b264WitnessForbiddenToken,
                    [StringComparison]::OrdinalIgnoreCase) -ge 0) {
                throw "B264 reCAPTCHA witness leaks page data: $b264WitnessForbiddenToken"
            }
        }

        $b264SettingsPath = Join-Path $staging 'data\settings.conf'
        $b264SettingsBytes = [IO.File]::ReadAllBytes($b264SettingsPath)
        if ($b264SettingsBytes.LongLength -ne 4802 -or
                $settingsHash.ToLowerInvariant() -cne
                    'e57144c470b8e6b134b826bc9842dc120ee5290a903a2d67cef8c367b54e0c95' -or
                [regex]::Matches(
                    $settingsText,
                    '(?m)^worker-microtask-budget=0\r?$').Count -ne 1 -or
                [regex]::Matches(
                    $settingsText,
                    '(?m)^recaptcha-handshake-timeout-ms=60000\r?$').Count -ne 1) {
            throw (
                'B264 settings identity/worker/reCAPTCHA contract mismatch: ' +
                "bytes=$($b264SettingsBytes.LongLength) " +
                "sha256=$($settingsHash.ToLowerInvariant())"
            )
        }

        $b264ReleaseGateLogs = @(
            'GATE10_MEDIA_FAIL_CLOSED_B263 enabled=%d contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B264_RESET reason=%s youtube=%d route_allowed=%d sequence_floor=%u scrollbar=%s first_posts=diagnostic-slot-lifetime contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_IDENTITY changed=1 old_kind=%d new_kind=%d reason=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_HIDE reason=%s contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLL state=physical-hidden reason=%s sequence_floor=%u v8_state=%d',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLL state=idle-recheck-begin-epoch reason=%s sequence_floor=%u v8_state=%d scrollbar_suppressed=%d',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=invalid-after-trust-hidden sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=regressive-after-trust-hidden publication=%u published_ms=%lld previous_ms=%lld sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=ambiguous-after-trust-hidden publication=%u published_ms=%lld sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=trusted-first-sample publication=%u published_ms=%lld offset_y=%.3f',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=hidden publication=%u offset_y=%.3f sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=top-await-fresh-geometry publication=%u offset_y=%.3f sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B263_FRESH accepted=1 sequence=%u floor=%u timestamp_ns=%llu fullscreen=%d',
            'GATE10_MEDIA_FAIL_CLOSED_B263_NON_YOUTUBE_FRESH accepted=1 sequence=%u timestamp_ns=%llu',
            'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=%d duplicate=1 visibility_gate=none policy=b264',
            'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=%d duplicate=0 visibility_gate=none policy=b264',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off'
        )
        foreach ($b264ReleaseGateLog in $b264ReleaseGateLogs) {
            if ($mainSourceText.IndexOf(
                    $b264ReleaseGateLog,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B264 main source is missing a Release gate log: $b264ReleaseGateLog"
            }
        }
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns $b264ReleaseGateLogs
        $b264FirstPostDiagnosticLog =
            'GATE10_MEDIA_FIRST_POST_B264 window=%p slot=%d action=diagnostic-slot-lifetime visibility_gate=none'
        if ($ExpectedFlavor -eq 'Debug') {
            Assert-FileContainsAsciiPatternsLowMemory `
                -Path (Join-Path $staging 'BB10Browser44') `
                -Patterns @($b264FirstPostDiagnosticLog)
        } elseif ($ExpectedFlavor -eq 'Release') {
            Assert-FileContainsAsciiPatternsLowMemory `
                -Path (Join-Path $staging 'BB10Browser44') `
                -Patterns @($b264FirstPostDiagnosticLog) `
                -MustBeAbsent
        }
    } elseif ($ExpectedBuildId -eq 266 -or $ExpectedBuildId -eq 267 -or
            $ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
        $b266MainSourceAlgorithm =
            [Security.Cryptography.SHA256]::Create()
        try {
            $b266MainSourceSha256 =
                ([BitConverter]::ToString(
                    $b266MainSourceAlgorithm.ComputeHash(
                        $b264MainSourceBytes))).Replace(
                    '-', '').ToLowerInvariant()
        }
        finally {
            $b266MainSourceAlgorithm.Dispose()
        }
        $b264MainSourceSha256 = $b266MainSourceSha256
        $b264RecaptchaGeneratedBytes = 2748
        $b264RecaptchaBufferBytes = 5200
        $b264RecaptchaHeadroomBytes = 2451
        $b266ExpectedMainSourceBytes = if ($ExpectedBuildId -ge 272) {
            [long]1335019
        } elseif ($ExpectedBuildId -ge 270) {
            [long]1332004
        } elseif ($ExpectedBuildId -ge 269) {
            [long]1333468
        } elseif ($ExpectedBuildId -eq 268) {
            [long]1309282
        } elseif ($ExpectedBuildId -eq 267) {
            [long]1297413
        } else {
            [long]1268938
        }
        $b266ExpectedMainSourceSha256 = if ($ExpectedBuildId -ge 272) {
            'a350fade737c26d1c6443af2ddb68d4ab81e26b0ef777a6fef10cc4a93b71b73'
        } elseif ($ExpectedBuildId -ge 270) {
            'e8193ec84a83899d3243ea8aa39379ef22982a1ddb1b7e0cef42e9cd38d5c735'
        } elseif ($ExpectedBuildId -ge 269) {
            '4ddf576b61118e6bbe458f5f91f1c7f8a68ed898bfa9d23c47f14a53f83bf949'
        } elseif ($ExpectedBuildId -eq 268) {
            '84acc1260b2c6419972cace5dd694774982dbb1caee0e52ed455ffa63385b218'
        } elseif ($ExpectedBuildId -eq 267) {
            '61acb629e8668f376094014db7505a73f3ea2fa2f6b5bc7a185feab46d2808af'
        } else {
            'bf0178524d72872ec36ec1717426d7a9965949e21dbef1b95dd6856a875f71fc'
        }
        if ($b264MainSourceBytes.LongLength -ne
                $b266ExpectedMainSourceBytes -or
                $b266MainSourceSha256 -cne
                    $b266ExpectedMainSourceSha256) {
            throw (
                'B266 pinned main.c identity mismatch: ' +
                "bytes=$($b264MainSourceBytes.LongLength) " +
                "sha256=$b266MainSourceSha256"
            )
        }

        $b266MainRequiredTokens = @(
            'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B266_R1',
            'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B266_R1|lineage=B264+B265|',
            'scroll=v8-unseen-open,trusted-offset-clipped,wait-fresh-invalid-regressive+',
            'resume=slot-generation+window-sequence+monotonic-order|',
            'non-youtube-transition=fresh-replay-fence|',
            'MEDIA_NATIVE_SCROLLBAR_UNSEEN = 0,',
            'MEDIA_NATIVE_SCROLLBAR_TRUSTED,',
            'MEDIA_NATIVE_SCROLLBAR_WAIT_FRESH',
            'BB10_YOUTUBE_PARTIAL_SCROLL_GEOMETRY_B266_R1',
            'GATE10_MEDIA_SCROLLBAR_B266 state=trusted-offset',
            'static bool browser_media_parse_decimal_unsigned_token(',
            'static bool browser_media_parse_decimal_float_token(',
            'static bool browser_media_tokenize_scrollbar_record(',
            '#define MEDIA_SCROLLBAR_TOKEN_COUNT 15',
            '#define MEDIA_SCROLLBAR_RECORD_MAX 320',
            'static bool browser_media_native_geometry_record_fresh(',
            'static void browser_media_native_route_transition(',
            'BB10_YOUTUBE_ACCEPTANCE_DRIVER_B266_R1',
            "['touch','scroll-small','scroll-return','fullscreen','fullscreen-exit']",
            'window.__bb10YouTubeAcceptance=s;',
            'youtubeAcceptance:window.__bb10YouTubeAcceptance||null',
            'cr=''XOqlk8PL_yVx6IdpLbpXdiLy'',lr=''A7KpaEASfhDcK0nXxgQEyyYv''',
            'if(typeof f!==''function''||v!==15000||v>=t||!scope())return n.apply(this,arguments);',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off'
        )
        if ($ExpectedBuildId -ge 269) {
            $b266MainRequiredTokens += @(
                'first-post=diagnostic-general+shorts-id-change-rebind|',
                'physical-follow-preserve-v8+fresh-geometry-watchdog-180ms+',
                'idle-recheck-begin-epoch|',
                'event=YOUTUBE_ACCEPTANCE_DRIVER_B269 installed=%d frames=top activation=exact-query routes=watch+shorts controls=page-owned watch-scroll=wpe-axis shorts-swipe=wpe-touch release=absent'
            )
        } elseif ($ExpectedBuildId -eq 268) {
            $b266MainRequiredTokens += @(
                'first-post=diagnostic-slot-lifetime,visibility-gate=none|',
                'physical-follow-preserve-v8+fresh-geometry-watchdog-180ms+',
                'idle-recheck-begin-epoch|',
                'event=YOUTUBE_ACCEPTANCE_DRIVER_B268 installed=%d frames=top activation=exact-query routes=watch+shorts controls=page-owned scroll=wpe-axis release=absent'
            )
        } else {
            $b266MainRequiredTokens += @(
                'first-post=diagnostic-slot-lifetime,visibility-gate=none|',
                'physical-hide-preserve-v8+idle-recheck-begin-epoch|',
                'event=YOUTUBE_ACCEPTANCE_DRIVER_B266 installed=%d frames=top activation=exact-query controls=page-owned release=absent'
            )
        }
        if ($ExpectedBuildId -ge 272) {
            $b266MainRequiredTokens += @(
                'BB10_NATIVE_LOADING_SKELETON_B272_R1',
                'BB10_FONT_PRELOAD_HEAD_OBSERVER_B272_R1',
                'window.__bb10FontPreloadHeadV1=1;'
            )
            if ($mainSourceText.IndexOf(
                    'BB10_LOADING_BPS_WAIT_B272_R1',
                    [StringComparison]::Ordinal) -ge 0 -or
                    $mainSourceText.IndexOf(
                    'g_state.browser_load_in_progress ? 4 : 16',
                    [StringComparison]::Ordinal) -ge 0) {
                throw 'B272 main source must omit the rejected 4ms loading poll'
            }
        }
        if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) {
            $b266MainRequiredTokens += @(
                'BB10_YOUTUBE_ELEMENT_FULLSCREEN_NATIVE_HANDOFF_B267_R1',
                'fullscreen=trusted-slot-snapshot-promote+same-slot-restore+',
                'fullrect-refresh-allowed+fallback-fresh',
                'static bool browser_media_native_promote_element_fullscreen(',
                'static bool browser_media_native_restore_element_inline(',
                'GATE10_MEDIA_FULLSCREEN_HANDOFF_B267 action=promote applied=%d',
                'GATE10_MEDIA_FULLSCREEN_HANDOFF_B267 action=restore valid=%d applied=%d',
                'BB10_YOUTUBE_ACCEPTANCE_PLAY_RETRY_B267_R1',
                'BB10_YOUTUBE_ACCEPTANCE_DOM_EVIDENCE_B267_R1',
                'BB10_YOUTUBE_ACCEPTANCE_TRUSTED_PAGE_TAP_B267_R1',
                'BB10_YOUTUBE_ACCEPTANCE_NORMALIZED_PAGE_TAP_B267_R2',
                'BB10_YOUTUBE_ACCEPTANCE_SEMANTIC_BUTTON_TARGET_B267_R3',
                'BB10_YOUTUBE_ACCEPTANCE_TRUSTED_REVEAL_RETRY_B267_R4',
                'BB10_YOUTUBE_ACCEPTANCE_FULLSCREEN_STATE_WAIT_B267_R5',
                'BB10_YOUTUBE_ACCEPTANCE_TRUSTED_PLAY_READY_B267_R6',
                'BB10_YOUTUBE_ACCEPTANCE_FULLSCREEN_RETRY_B267_R7',
                'BB10_YOUTUBE_ACCEPTANCE_NATIVE_EXIT_WITNESS_B267_R8',
                'BB10_YOUTUBE_ACCEPTANCE_ACTION_PLAY_READY_B267_R9',
                'BB10_YOUTUBE_ACCEPTANCE_NATIVE_PLAY_TARGET_B267_R11',
                'BB10_YOUTUBE_ACCEPTANCE_DIRECT_NATIVE_PLAY_TARGET_B267_R12',
                'BB10_YOUTUBE_ACCEPTANCE_COARSE_CLOCK_READY_B267_R13',
                'BB10_YOUTUBE_ACCEPTANCE_NATIVE_SURFACE_READY_B267_R15',
                'BB10_YOUTUBE_ACCEPTANCE_SCROLL_PLAY_SCOPE_B267_R16',
                'static bool browser_youtube_acceptance_query_equals(',
                'browser_youtube_acceptance_query_equals(url, "scroll-small")',
                'browser_youtube_acceptance_query_equals(url, "scroll-return")',
                'BB10_YOUTUBE_NATIVE_FULLSCREEN_EXIT_SYNC_B267_R8',
                'BB10_YOUTUBE_WPE_FULLSCREEN_EXIT_COMPLETION_B267_R11',
                'static void browser_notify_youtube_native_fullscreen_transition(',
                'static gboolean bb10_wpe_fullscreen_exit_completion_cb(',
                'wpe_view_backend_dispatch_did_exit_fullscreen',
                'g_timeout_add(0,',
                'ack-no-resize+legacy-enter-no-client-dispatch',
                'ack-no-resize+deferred-exit-client-completion',
                'GATE10_WPE_FULLSCREEN_EXIT_COMPLETION_B267 phase=dispatch enable=0 applied=1 backend=%p marker=BB10_YOUTUBE_WPE_FULLSCREEN_EXIT_COMPLETION_B267_R11',
                'GATE10_YOUTUBE_FULLSCREEN_NATIVE_SYNC_B267 active=%d dispatched=%d route_allowed=%d reason=%s action=state-witness-only',
                '#define YOUTUBE_ACCEPTANCE_TAP_MESSAGE_HANDLER "bb10YouTubeAcceptanceTap"',
                'GATE10_YOUTUBE_ACCEPTANCE_TAP dispatched=%d kind=%s normalized=%d,%d web=%d,%d view=%dx%d control=page-owned marker=BB10_YOUTUBE_ACCEPTANCE_NORMALIZED_PAGE_TAP_B267_R2',
                'playRevealClicked:false,playRetryClicked:false',
                'trustedTapRect:null,trustedTapPoint:null',
                'trustedRevealRequested:false,trustedTapCount:0,controlAttempts:0',
                'postTouchResumeClicked:false',
                'layerRects:null,videoComputed:null,beforeAction:null',
                'legacyDisplayingFullscreen:false',
                'midAction:null',
                'function computed(n)',
                'function label(n)',
                'function isAutoplay(z)',
                'function directPlay(p)',
                'function publish()',
                'function trustedFullscreenClick(kind)',
                'function trustedPlay()',
                'function trustedTapNode(n,code)',
                'function trustedReveal()',
                'function fullscreenAttempt(kind,n,done)',
                'function waitFullscreenWindow(expected,n,done)',
                'function activateFullscreen(kind,n,done)',
                'function ensurePlaying(n,last,stable,done)',
                "v=p.querySelector('video[data-bb10-youtube-native-video-b263=active]');if(v)return v;",
                'if(n[i].paused===false)return n[i];',
                'if(s.currentMs>last&&s.currentMs>0)s.playAdvanced=true;stable++;',
                'playReadyWithoutClock:false',
                'stable>=6',
                "if(typeof x.click==='function'&&(name==='button'||role==='button'))return x;",
                "s.controlClicked=tap?trustedReveal():reveal()",
                '(kind != 1 && kind != 2 && kind != 3 && kind != 4)',
                'browser_youtube_acceptance_query_equals(url, "touch")',
                'function requestPlay()',
                'function remember(){sample();s.beforeAction=snapshot();publish();}',
                'button.ytp-large-play-button',
                "z.indexOf('autoplay')>=0",
                "z.indexOf('autonav')>=0",
                'try{if(fn(n[i]))return n[i];}catch(e){}'
            )
            if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
                $b266MainRequiredTokens += @(
                    'BB10_YOUTUBE_PHYSICAL_SCROLL_NATIVE_FOLLOW_B268_R1',
                    '#define MEDIA_NATIVE_SCROLL_FOLLOW_GRACE_MS 180',
                    'static void browser_media_native_begin_fresh_geometry_epoch(',
                    'static void browser_media_native_check_scroll_follow_watchdog(void)',
                    'g_media_native_physical_scroll_active',
                    'state=boundary-noop-preserved',
                    'state=watchdog-hidden',
                    'BB10_YOUTUBE_ACCEPTANCE_NATIVE_AXIS_SCROLL_B268_R1',
                    'BB10_YOUTUBE_ACCEPTANCE_SHORTS_PLAYBACK_B268_R1',
                    '#define YOUTUBE_ACCEPTANCE_SCROLL_MESSAGE_HANDLER "bb10YouTubeAcceptanceScroll"',
                    'function nativeScrollBurst(delta,n,done)',
                    '(scroll_play_only || shorts_play_only) && kind != 4',
                    'trustedTapAvailable:!!tap,nativeScrollAvailable:!!scroll,nativeScrollRequests:0,trustedTapRequested:false,trustedTapKind:0'
                )
                if ($ExpectedBuildId -ge 269) {
                    $b266MainRequiredTokens += @(
                        'BB10_YOUTUBE_SHORTS_INTRINSIC_VISIBLE_CONTAIN_B269_R2',
                        'bb10_media_visible_slot_height(',
                        'record.visible && !g_element_fullscreen_active',
                        'mapped_fullscreen = false;',
                        'BB10_YOUTUBE_SHORTS_RAW_VERTICAL_SWIPE_B269_R1',
                        'BB10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269_R1',
                        'BB10_YOUTUBE_ACCEPTANCE_SHORTS_SWIPE_CYCLE_B269_R1',
                        'BB10_YOUTUBE_ACCEPTANCE_TIMED_SHORTS_SWIPE_B269_R2',
                        'youtube_identity.kind == YOUTUBE_PLAYBACK_SHORTS',
                        'shorts_raw_vertical',
                        "if(route==='shorts'&&['shorts-play','shorts-swipe-cycle'].indexOf(a)<0)return;",
                        'function waitShortsId(original,returning,n,done)',
                        'browser_youtube_acceptance_dispatch_shorts_swipe(int delta_y)',
                        'browser_youtube_acceptance_shorts_swipe_tick(void *data)',
                        '#define YOUTUBE_ACCEPTANCE_SHORTS_SWIPE_CADENCE_MS 24',
                        'browser_media_native_rebind_shorts_first_post(',
                        'g_media_native_shorts_rebind_pending',
                        'generation <= g_media_native_geometry_slot_generation_floor',
                        'youtube-shorts-first-post-rebind',
                        "stage('shorts-next-playing-hold');setTimeout(function(){stage('shorts-previous-requested');",
                        'now_ms() + 30000'
                    )
                } else {
                    $b266MainRequiredTokens +=
                        "if(route==='shorts'&&a!=='shorts-play')return;"
                }
            } else {
                $b266MainRequiredTokens += @(
                    'scroll_play_only && kind != 4',
                    'trustedTapAvailable:!!tap,trustedTapRequested:false,trustedTapKind:0'
                )
            }
        } else {
            $b266MainRequiredTokens += @(
                'fullscreen=element-active-requires-fullrect,inline-fullrect-allowed'
            )
        }
        foreach ($b266MainRequiredToken in $b266MainRequiredTokens) {
            if ($mainSourceText.IndexOf(
                    $b266MainRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B266 main source is missing: $b266MainRequiredToken"
            }
        }
        if ($ExpectedBuildId -ge 269) {
            $b269GeometrySourceText = Get-PinnedAppSourceText `
                -GitPath 'media_geometry.h'
            $b269GeometryTestText = Get-PinnedAppSourceText `
                -GitPath 'tools/media/test-media-geometry.c'
            foreach ($b269VisibleSlotToken in @(
                'static inline int bb10_media_visible_slot_height(',
                'slot_bottom = (long long)slot_y + slot_height;',
                'return screen_height - slot_y;',
                'bb10_media_visible_slot_height(36, 720, 720) == 684',
                'bb10_media_visible_slot_height(0, 720, 720) == 720',
                'bb10_media_visible_slot_height(36, 720, 768) == 720'
            )) {
                if ($b269GeometrySourceText.IndexOf(
                        $b269VisibleSlotToken,
                        [StringComparison]::Ordinal) -lt 0 -and
                        $b269GeometryTestText.IndexOf(
                        $b269VisibleSlotToken,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw "B269 visible intrinsic slot contract is missing: $b269VisibleSlotToken"
                }
            }
            foreach ($b269VisibleSlotForbidden in @(
                'record.visible && !mapped_fullscreen &&',
                'BB10_YOUTUBE_SHORTS_VIEWPORT_CONTAIN_B269_R1',
                'viewport_slot=%lld,%lld/%lldx%lld source_aspect=decoder-owned'
            )) {
                if ($mainSourceText.IndexOf(
                        $b269VisibleSlotForbidden,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "B269 source retains the clipped/full-viewport sizing bug: $b269VisibleSlotForbidden"
                }
            }
        }
        if (($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) -and
                $mainSourceText.IndexOf(
                    'wpe_view_backend_dispatch_did_enter_fullscreen',
                    [StringComparison]::Ordinal) -ge 0) {
            throw 'B267 source retains the playback-resetting WPE did-enter dispatch'
        }
        if (($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) -and
                $mainSourceText.IndexOf(
                    'else stable=0;',
                    [StringComparison]::Ordinal) -ge 0) {
            throw 'B267 acceptance retains the coarse-clock consecutive-sample reset'
        }
        if ([regex]::Matches(
                $mainSourceText,
                [regex]::Escape(
                    'BB10_WEBCORE_MEDIA_FAIL_CLOSED_B266_R1')).Count -ne 2) {
            throw 'B266 main source fail-closed marker count mismatch'
        }

        $b266ScrollbarPollStart = $mainSourceText.IndexOf(
            'static void browser_media_poll_scrollbar_gate(void)',
            [StringComparison]::Ordinal)
        $b266ScrollbarPollEnd = if ($b266ScrollbarPollStart -ge 0) {
            $mainSourceText.IndexOf(
                'static bool browser_media_native_geometry_record_fresh(',
                $b266ScrollbarPollStart,
                [StringComparison]::Ordinal)
        } else { -1 }
        if ($b266ScrollbarPollStart -lt 0 -or
                $b266ScrollbarPollEnd -le $b266ScrollbarPollStart) {
            throw 'B266 trusted-offset scrollbar block is missing'
        }
        $b266ScrollbarPollText = $mainSourceText.Substring(
            $b266ScrollbarPollStart,
            $b266ScrollbarPollEnd - $b266ScrollbarPollStart)
        foreach ($b266ScrollbarRequiredToken in @(
            'state=invalid-after-trust-hidden',
            'state=regressive-after-trust-hidden',
            'state=ambiguous-after-trust-hidden',
            'state=trusted-first-sample',
            'g_media_native_scrollbar_suppressed = false;',
            'GATE10_MEDIA_SCROLLBAR_B266 state=trusted-offset'
        )) {
            if ($b266ScrollbarPollText.IndexOf(
                    $b266ScrollbarRequiredToken,
                    [StringComparison]::Ordinal) -lt 0) {
                throw "B266 scrollbar state is missing: $b266ScrollbarRequiredToken"
            }
        }
        foreach ($b266ScrollbarForbiddenToken in @(
            'MEDIA_NATIVE_SCROLL_OFFSET_EPSILON',
            'scrollbar-v8-away-from-top',
            'state=hidden publication=',
            'state=top-await-fresh-geometry'
        )) {
            if ($b266ScrollbarPollText.IndexOf(
                    $b266ScrollbarForbiddenToken,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "B266 scrollbar path retains a top-offset visibility gate: $b266ScrollbarForbiddenToken"
            }
        }

        $b266AcceptanceStart = $mainSourceText.IndexOf(
            'static const char *youtube_acceptance_driver_script =',
            [StringComparison]::Ordinal)
        $b266AcceptanceEnd = if ($b266AcceptanceStart -ge 0) {
            $mainSourceText.IndexOf(
                '#endif', $b266AcceptanceStart,
                [StringComparison]::Ordinal)
        } else { -1 }
        if ($b266AcceptanceStart -lt 0 -or
                $b266AcceptanceEnd -le $b266AcceptanceStart) {
            throw 'B266 Debug-only YouTube acceptance driver is missing'
        }
        $b266AcceptanceText = $mainSourceText.Substring(
            $b266AcceptanceStart,
            $b266AcceptanceEnd - $b266AcceptanceStart)
        foreach ($b266AcceptanceForbidden in @(
            '.play()',
            '.pause()',
            '.requestFullscreen(',
            '.webkitEnterFullscreen(',
            'createElement(',
            'dispatchEvent(',
            'TouchEvent(',
            'MouseEvent(',
            "return typeof n.click==='function'?n:null;"
        )) {
            if ($b266AcceptanceText.IndexOf(
                    $b266AcceptanceForbidden,
                    [StringComparison]::Ordinal) -ge 0) {
                throw "B266 acceptance driver performs a forbidden synthetic/media action: $b266AcceptanceForbidden"
            }
        }
        if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
            foreach ($b268AcceptanceForbidden in @(
                'window.scrollTo(0,48)',
                'window.scrollTo(0,0)'
            )) {
                if ($b266AcceptanceText.IndexOf(
                        $b268AcceptanceForbidden,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "B268 acceptance retained JS-only scroll: $b268AcceptanceForbidden"
                }
            }

            $b268ScrollBeginStart = $mainSourceText.IndexOf(
                "static void browser_media_native_scroll_begin(const char *reason)`n{",
                [StringComparison]::Ordinal)
            $b268ScrollEndStart = if ($b268ScrollBeginStart -ge 0) {
                $mainSourceText.IndexOf(
                    "static void browser_media_native_scroll_end(const char *reason)`n{",
                    $b268ScrollBeginStart,
                    [StringComparison]::Ordinal)
            } else { -1 }
            $b268ScrollBeginText = if ($b268ScrollBeginStart -ge 0 -and
                    $b268ScrollEndStart -gt $b268ScrollBeginStart) {
                $mainSourceText.Substring(
                    $b268ScrollBeginStart,
                    $b268ScrollEndStart - $b268ScrollBeginStart)
            } else { '' }
            if (!$b268ScrollBeginText) {
                throw 'B268 physical scroll begin block is missing'
            }
            foreach ($b268ScrollBeginRequired in @(
                'g_media_native_physical_scroll_active = true;',
                'browser_media_native_begin_fresh_geometry_epoch(',
                'g_media_native_scroll_follow_deadline_ms = now +',
                'MEDIA_NATIVE_SCROLL_FOLLOW_GRACE_MS',
                'state=physical-follow'
            )) {
                if ($b268ScrollBeginText.IndexOf(
                        $b268ScrollBeginRequired,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw "B268 physical-follow begin is missing: $b268ScrollBeginRequired"
                }
            }
            foreach ($b268ScrollBeginForbidden in @(
                'browser_media_native_require_fresh_geometry(',
                'browser_media_hide_all_webcore_windows(',
                'state=physical-hidden'
            )) {
                if ($b268ScrollBeginText.IndexOf(
                        $b268ScrollBeginForbidden,
                        [StringComparison]::Ordinal) -ge 0) {
                    throw "B268 physical-follow begin hides the healthy plane: $b268ScrollBeginForbidden"
                }
            }

            $b268GeometryAllowedStart = $mainSourceText.IndexOf(
                'static bool browser_media_native_geometry_allowed(',
                [StringComparison]::Ordinal)
            $b268GeometryAllowedEnd = if ($b268GeometryAllowedStart -ge 0) {
                $mainSourceText.IndexOf(
                    'static bool browser_media_geometry_record_valid(',
                    $b268GeometryAllowedStart,
                    [StringComparison]::Ordinal)
            } else { -1 }
            $b268GeometryAllowedText = if (
                    $b268GeometryAllowedStart -ge 0 -and
                    $b268GeometryAllowedEnd -gt $b268GeometryAllowedStart) {
                $mainSourceText.Substring(
                    $b268GeometryAllowedStart,
                    $b268GeometryAllowedEnd - $b268GeometryAllowedStart)
            } else { '' }
            if (!$b268GeometryAllowedText -or
                    $b268GeometryAllowedText.IndexOf(
                        'g_media_native_physical_scroll_active',
                        [StringComparison]::Ordinal) -ge 0 -or
                    $b268GeometryAllowedText.IndexOf(
                        'if (!fullscreen_exempt && g_media_native_scrollbar_suppressed)',
                        [StringComparison]::Ordinal) -lt 0) {
                throw 'B268 geometry gate does not admit fresh records during physical scroll'
            }
            foreach ($b268WatchdogRequired in @(
                'static void browser_media_native_check_scroll_follow_watchdog(void)',
                'browser_media_hide_all_webcore_windows(',
                'physical-scroll-geometry-timeout',
                'state=boundary-noop-preserved',
                'browser_media_native_check_scroll_follow_watchdog();'
            )) {
                if ($mainSourceText.IndexOf(
                        $b268WatchdogRequired,
                        [StringComparison]::Ordinal) -lt 0) {
                    throw "B268 bounded scroll-follow watchdog is missing: $b268WatchdogRequired"
                }
            }
        }

        $b266ReleaseGateLogs = @(
            'GATE10_MEDIA_FAIL_CLOSED_B263 enabled=%d contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_IDENTITY changed=1 old_kind=%d new_kind=%d reason=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B263_HIDE reason=%s contract=%s',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=invalid-after-trust-hidden sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=regressive-after-trust-hidden publication=%u published_ms=%lld previous_ms=%lld sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=ambiguous-after-trust-hidden publication=%u published_ms=%lld sequence_floor=%u',
            'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLLBAR state=trusted-first-sample publication=%u published_ms=%lld offset_y=%.3f',
            'GATE10_MEDIA_SCROLLBAR_B266 state=trusted-offset publication=%u offset_y=%.3f previous_y=%.3f geometry=clip-record',
            'GATE10_MEDIA_FAIL_CLOSED_B263_FRESH accepted=1 sequence=%u floor=%u timestamp_ns=%llu fullscreen=%d',
            'GATE10_MEDIA_FAIL_CLOSED_B263_NON_YOUTUBE_FRESH accepted=1 sequence=%u timestamp_ns=%llu',
            'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=%d duplicate=1 visibility_gate=none policy=b264',
            'GATE10_WEBCORE_MEDIA_WINDOW_REGISTER window=%p id=%s slot=%d generation=%llu selected=%d first_post=%d duplicate=0 visibility_gate=none policy=b264',
            'GATE10_MEDIA_BRIDGE registered=0 connected=0 backend=webcore-qnx-mmrenderer geometry=texturemapper-shmem javascript_playback_bridge=off'
        )
        if ($ExpectedBuildId -ge 269) {
            $b266ReleaseGateLogs +=
                'GATE10_MEDIA_FAIL_CLOSED_B264_RESET reason=%s youtube=%d route_allowed=%d sequence_floor=%u scrollbar=%s first_posts=diagnostic-general+shorts-id-change-rebind contract=%s'
        } else {
            $b266ReleaseGateLogs +=
                'GATE10_MEDIA_FAIL_CLOSED_B264_RESET reason=%s youtube=%d route_allowed=%d sequence_floor=%u scrollbar=%s first_posts=diagnostic-slot-lifetime contract=%s'
        }
        if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
            $b266ReleaseGateLogs += @(
                'GATE10_MEDIA_SCROLL_FOLLOW_B268 state=physical-follow reason=%s sequence_floor=%u v8_state=%d grace_ms=%d marker=BB10_YOUTUBE_PHYSICAL_SCROLL_NATIVE_FOLLOW_B268_R1',
                'GATE10_MEDIA_SCROLL_FOLLOW_B268 state=idle-recheck-begin-epoch reason=%s sequence_floor=%u v8_state=%d scrollbar_suppressed=%d watchdog_armed=%d marker=BB10_YOUTUBE_PHYSICAL_SCROLL_NATIVE_FOLLOW_B268_R1',
                'GATE10_MEDIA_SCROLL_FOLLOW_B268 state=fresh geometry_ns=%llu floor_ns=%llu marker=BB10_YOUTUBE_PHYSICAL_SCROLL_NATIVE_FOLLOW_B268_R1',
                'GATE10_MEDIA_SCROLL_FOLLOW_B268 state=boundary-noop-preserved offset_y=%.3f floor_y=%.3f marker=BB10_YOUTUBE_PHYSICAL_SCROLL_NATIVE_FOLLOW_B268_R1',
                'GATE10_MEDIA_SCROLL_FOLLOW_B268 state=watchdog-hidden grace_ms=%d geometry_ns=%llu floor_ns=%llu marker=BB10_YOUTUBE_PHYSICAL_SCROLL_NATIVE_FOLLOW_B268_R1'
            )
            if ($ExpectedBuildId -ge 269) {
                $b266ReleaseGateLogs += @(
                    'GATE10_YOUTUBE_SHORTS_VIEWPORT_B269 compositor_slot=%d,%d/%dx%d visible_slot=%lld,%lld/%lldx%lld source_aspect=decoder-owned record_full_viewport=%d screen_height=%d marker=BB10_YOUTUBE_SHORTS_INTRINSIC_VISIBLE_CONTAIN_B269_R2',
                    'GATE9_YOUTUBE_SHORTS_TOUCH_BEGIN id=%d origin=%d,%d axis=vertical transport=wpe-touch marker=BB10_YOUTUBE_SHORTS_RAW_VERTICAL_SWIPE_B269_R1',
                    'GATE9_YOUTUBE_SHORTS_TOUCH_END id=%d web=%d,%d axis=vertical moves_dispatched=%u moves_coalesced=%u interval_ms=%d marker=BB10_YOUTUBE_SHORTS_RAW_VERTICAL_SWIPE_B269_R1',
                    'GATE10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269 state=expired marker=BB10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269_R1',
                    'GATE10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269 state=apply-failed window=%p id=%s generation=%llu marker=BB10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269_R1',
                    'GATE10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269 state=accepted applied=%d window=%p id=%s generation=%llu floor=%llu slot=%d,%d/%dx%d aspect_resolved=%d marker=BB10_YOUTUBE_SHORTS_FIRST_POST_REBIND_B269_R1'
                )
            }
        } else {
            $b266ReleaseGateLogs += @(
                'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLL state=physical-hidden reason=%s sequence_floor=%u v8_state=%d',
                'GATE10_MEDIA_FAIL_CLOSED_B264_SCROLL state=idle-recheck-begin-epoch reason=%s sequence_floor=%u v8_state=%d scrollbar_suppressed=%d'
            )
        }
        if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) {
            $b266ReleaseGateLogs += @(
                'GATE10_YOUTUBE_FULLSCREEN_NATIVE_SYNC_B267 active=%d dispatched=%d route_allowed=%d reason=%s action=state-witness-only',
                'GATE10_WPE_FULLSCREEN_EXIT_COMPLETION_B267 phase=dispatch enable=0 applied=1 backend=%p marker=BB10_YOUTUBE_WPE_FULLSCREEN_EXIT_COMPLETION_B267_R11'
            )
        }
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns $b266ReleaseGateLogs

        $b266AcceptanceBinaryTokens = @(
            'BB10_YOUTUBE_ACCEPTANCE_DRIVER_B266_R1'
        )
        if ($ExpectedBuildId -ge 269) {
            $b266AcceptanceBinaryTokens += @(
                'event=YOUTUBE_ACCEPTANCE_DRIVER_B269 installed=%d frames=top activation=exact-query routes=watch+shorts controls=page-owned watch-scroll=wpe-axis shorts-swipe=wpe-touch release=absent',
                'BB10_YOUTUBE_ACCEPTANCE_TIMED_SHORTS_SWIPE_B269_R2'
            )
        } elseif ($ExpectedBuildId -eq 268) {
            $b266AcceptanceBinaryTokens +=
                'event=YOUTUBE_ACCEPTANCE_DRIVER_B268 installed=%d frames=top activation=exact-query routes=watch+shorts controls=page-owned scroll=wpe-axis release=absent'
        } else {
            $b266AcceptanceBinaryTokens +=
                'event=YOUTUBE_ACCEPTANCE_DRIVER_B266 installed=%d frames=top activation=exact-query controls=page-owned release=absent'
        }
        if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) {
            $b266AcceptanceBinaryTokens += @(
                'BB10_YOUTUBE_ACCEPTANCE_PLAY_RETRY_B267_R1',
                'BB10_YOUTUBE_ACCEPTANCE_DOM_EVIDENCE_B267_R1',
                'BB10_YOUTUBE_ACCEPTANCE_TRUSTED_PAGE_TAP_B267_R1',
                'BB10_YOUTUBE_ACCEPTANCE_NORMALIZED_PAGE_TAP_B267_R2',
                'BB10_YOUTUBE_ACCEPTANCE_SEMANTIC_BUTTON_TARGET_B267_R3',
                'BB10_YOUTUBE_ACCEPTANCE_TRUSTED_REVEAL_RETRY_B267_R4',
                'BB10_YOUTUBE_ACCEPTANCE_FULLSCREEN_STATE_WAIT_B267_R5',
                'BB10_YOUTUBE_ACCEPTANCE_TRUSTED_PLAY_READY_B267_R6',
                'BB10_YOUTUBE_ACCEPTANCE_FULLSCREEN_RETRY_B267_R7',
                'BB10_YOUTUBE_ACCEPTANCE_NATIVE_EXIT_WITNESS_B267_R8',
                'BB10_YOUTUBE_ACCEPTANCE_ACTION_PLAY_READY_B267_R9',
                'BB10_YOUTUBE_ACCEPTANCE_NATIVE_PLAY_TARGET_B267_R11',
                'BB10_YOUTUBE_ACCEPTANCE_DIRECT_NATIVE_PLAY_TARGET_B267_R12',
                'BB10_YOUTUBE_ACCEPTANCE_COARSE_CLOCK_READY_B267_R13',
                'BB10_YOUTUBE_ACCEPTANCE_NATIVE_SURFACE_READY_B267_R15',
                'BB10_YOUTUBE_ACCEPTANCE_SCROLL_PLAY_SCOPE_B267_R16',
                'bb10YouTubeAcceptanceTap',
                'GATE10_YOUTUBE_ACCEPTANCE_TAP dispatched=%d kind=%s normalized=%d,%d web=%d,%d view=%dx%d control=page-owned marker=BB10_YOUTUBE_ACCEPTANCE_NORMALIZED_PAGE_TAP_B267_R2'
            )
            if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
                $b266AcceptanceBinaryTokens += @(
                    'BB10_YOUTUBE_ACCEPTANCE_NATIVE_AXIS_SCROLL_B268_R1',
                    'BB10_YOUTUBE_ACCEPTANCE_SHORTS_PLAYBACK_B268_R1',
                    'bb10YouTubeAcceptanceScroll',
                    'GATE10_YOUTUBE_ACCEPTANCE_SCROLL_B268 phase=motion dispatched=%d delta_y=%d web=%d,%d transport=wpe-axis marker=BB10_YOUTUBE_ACCEPTANCE_NATIVE_AXIS_SCROLL_B268_R1',
                    'GATE10_YOUTUBE_ACCEPTANCE_SCROLL_B268 phase=settle transport=wpe-axis marker=BB10_YOUTUBE_ACCEPTANCE_NATIVE_AXIS_SCROLL_B268_R1'
                )
                if ($ExpectedBuildId -ge 269) {
                    $b266AcceptanceBinaryTokens += @(
                        'BB10_YOUTUBE_ACCEPTANCE_SHORTS_SWIPE_CYCLE_B269_R1',
                        'shorts-next-playing-hold',
                        'GATE10_YOUTUBE_ACCEPTANCE_SHORTS_SWIPE_B269 phase=begin direction=%s delta_y=%d start=%d,%d end=%d,%d steps=%d cadence_ms=%d transport=wpe-touch marker=BB10_YOUTUBE_ACCEPTANCE_TIMED_SHORTS_SWIPE_B269_R2',
                        'GATE10_YOUTUBE_ACCEPTANCE_SHORTS_SWIPE_B269 phase=end direction=%s delta_y=%d start=%d,%d end=%d,%d steps=%d cadence_ms=%d elapsed_ms=%lld transport=wpe-touch marker=BB10_YOUTUBE_ACCEPTANCE_TIMED_SHORTS_SWIPE_B269_R2',
                        'GATE10_YOUTUBE_ACCEPTANCE_SCROLL_B269 phase=shorts-swipe dispatched=%d delta_y=%d session=%d transport=wpe-touch marker=BB10_YOUTUBE_ACCEPTANCE_SHORTS_SWIPE_CYCLE_B269_R1'
                    )
                }
            }
        }
        if ($ExpectedFlavor -eq 'Debug') {
            Assert-FileContainsAsciiPatternsLowMemory `
                -Path (Join-Path $staging 'BB10Browser44') `
                -Patterns $b266AcceptanceBinaryTokens
        } elseif ($ExpectedFlavor -eq 'Release') {
            Assert-FileContainsAsciiPatternsLowMemory `
                -Path (Join-Path $staging 'BB10Browser44') `
                -Patterns $b266AcceptanceBinaryTokens `
                -MustBeAbsent
        }
    }

    $b262CommonInstallPattern =
        '(?s)g_webkit_user_script_new_fn\(\s*common_script\s*,\s*' +
        '1\s*,\s*0\s*,\s*NULL\s*,\s*NULL\s*\)'
    $b262SiteInstallPattern =
        '(?s)g_webkit_user_script_new_fn\(\s*site_compat_script\s*,\s*' +
        '1\s*,\s*0\s*,\s*site_compat_url_allow_list\s*,\s*NULL\s*\)'
    $b262TelegramStartupInstallPattern =
        '(?s)g_webkit_user_script_new_fn\(\s*' +
        'telegram_startup_raf_script\s*,\s*1\s*,\s*0\s*,\s*' +
        'telegram_url_allow_list\s*,\s*NULL\s*\)'
    $b262TelegramMediaInstallPattern =
        '(?s)g_webkit_user_script_new_fn\(\s*' +
        'telegram_media_compat_script\s*,\s*1\s*,\s*0\s*,\s*' +
        'telegram_url_allow_list\s*,\s*NULL\s*\)'
    $b262SplitProductionPattern =
        '(?s)bool\s+split_production\s*=\s*' +
        'common_script_installed\s*&&\s*site_compat_script_installed\s*' +
        '&&\s*!g_web_address_bar_enabled\s*&&\s*' +
        '!g_slack_captcha_probe_enabled\s*;'
    $b262IntegrationAllowListPattern =
        '(?s)const\s+char\s+\*const\s+\*integration_allow_list\s*=\s*' +
        'split_production\s*\?\s*youtube_url_allow_list\s*:\s*NULL\s*;'
    $b262IntegrationInstallPattern =
        '(?s)g_webkit_user_script_new_fn\(\s*integration_script\s*,\s*' +
        'injected_frames\s*,\s*0\s*,\s*integration_allow_list\s*,\s*' +
        'NULL\s*\)'
    foreach ($b262InstallPattern in @(
        $b262CommonInstallPattern,
        $b262SiteInstallPattern,
        $b262TelegramStartupInstallPattern,
        $b262TelegramMediaInstallPattern,
        $b262SplitProductionPattern,
        $b262IntegrationAllowListPattern,
        $b262IntegrationInstallPattern
    )) {
        if ([regex]::Matches(
                $mainSourceText, $b262InstallPattern).Count -ne 1) {
            throw 'B262 split installation/allowlist wiring mismatch'
        }
    }

    $b262ProgressiveStripPattern =
        '(?s)if\s*\(split_production\)\s*\{\s*' +
        'progressive_removed\s*=\s*strip_script_section\(\s*' +
        'integration_script\s*,\s*' +
        [regex]::Escape(
            '"' +
            ('    /* A committed WPE frame can still be the ' +
                "compositor's uninitialised black") +
            '"') + '\s*,\s*' +
        [regex]::Escape(
            '"    /* This is deliberately inside the already-visible ' +
            'Site View."') + '\s*\)\s*;\s*\}'
    $b262AddressStripPattern =
        '(?s)if\s*\(!g_web_address_bar_enabled\)\s*\{\s*' +
        'address_removed\s*=\s*strip_script_section\(\s*' +
        'integration_script\s*,\s*' +
        [regex]::Escape(
            '"    /* This is deliberately inside the already-visible ' +
            'Site View."') + '\s*,\s*' +
        [regex]::Escape(
            '"    /* Telegram Web K scrolls chat lists and ' +
            'conversations inside nested,"') + '\s*\)\s*;\s*\}'
    $b262SiteStripPattern =
        '(?s)if\s*\(split_production\)\s*\{\s*' +
        'site_compat_removed\s*=\s*strip_script_section\(\s*' +
        'integration_script\s*,\s*' +
        [regex]::Escape(
            '"    /* Telegram Web K scrolls chat lists and ' +
            'conversations inside nested,"') + '\s*,\s*' +
        [regex]::Escape('"    /* Q20 media integration."') +
        '\s*\)\s*;\s*\}\s*else\s+if\s*' +
        '\(!g_slack_captcha_probe_enabled\)'
    $b262LegacyStripPattern =
        '(?s)legacy_media_removed\s*=\s*strip_script_section\(\s*' +
        'integration_script\s*,\s*' +
        [regex]::Escape(
            '"        var originalCreateElement = ' +
            'documentRef.createElement;"') + '\s*,\s*' +
        [regex]::Escape(
            '"        /* BB10_BROWSER_INTEGRATION_' +
            'LEGACY_BB10MEDIA_END_B261_R1 */"') + '\s*\)\s*;'
    foreach ($b262StripPattern in @(
        $b262ProgressiveStripPattern,
        $b262AddressStripPattern,
        $b262SiteStripPattern,
        $b262LegacyStripPattern
    )) {
        if ([regex]::Matches(
                $mainSourceText, $b262StripPattern).Count -ne 1) {
            throw 'B262 native production strip wiring mismatch'
        }
    }

    $mediaMessageHandlerRegistrationPattern =
        'register_script_message_handler_fn\s*\(\s*manager\s*,\s*' +
        'MEDIA_MESSAGE_HANDLER'
    $mediaMessageHandlerSignalPattern =
        '"script-message-received::"\s*MEDIA_MESSAGE_HANDLER'
    $loadingReadyRegistrationPattern =
        'register_script_message_handler_fn\s*\(\s*manager\s*,\s*' +
        'LOADING_READY_MESSAGE_HANDLER'
    $loadingReadySignalPattern =
        '"script-message-received::"\s*' +
        'LOADING_READY_MESSAGE_HANDLER'
    $youtubeAcceptanceTapRegistrationPattern =
        'register_script_message_handler_fn\s*\(\s*manager\s*,\s*' +
        'YOUTUBE_ACCEPTANCE_TAP_MESSAGE_HANDLER'
    $youtubeAcceptanceTapSignalPattern =
        '"script-message-received::"\s*' +
        'YOUTUBE_ACCEPTANCE_TAP_MESSAGE_HANDLER'
    $youtubeAcceptanceScrollRegistrationPattern =
        'register_script_message_handler_fn\s*\(\s*manager\s*,\s*' +
        'YOUTUBE_ACCEPTANCE_SCROLL_MESSAGE_HANDLER'
    $youtubeAcceptanceScrollSignalPattern =
        '"script-message-received::"\s*' +
        'YOUTUBE_ACCEPTANCE_SCROLL_MESSAGE_HANDLER'
    $registerScriptMessageHandlerCallCount = [regex]::Matches(
        $mainSourceText,
        '\bg_webkit_user_content_manager_' +
        'register_script_message_handler_fn\s*\(').Count
    $expectedRegisterScriptMessageHandlerCallCount =
        if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) { 7 }
        elseif ($ExpectedBuildId -eq 267) { 6 }
        else { 5 }
    $expectedYoutubeAcceptanceTapCount =
        if ($ExpectedBuildId -eq 267 -or $ExpectedBuildId -eq 268 -or
                $ExpectedBuildId -ge 269) {
            1
        } else { 0 }
    $expectedYoutubeAcceptanceScrollCount =
        if ($ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
            1
        } else { 0 }
    if ($registerScriptMessageHandlerCallCount -ne
            $expectedRegisterScriptMessageHandlerCallCount -or
            [regex]::Matches(
                $mainSourceText,
                $mediaMessageHandlerRegistrationPattern).Count -ne 0 -or
            [regex]::Matches(
                $mainSourceText,
                $mediaMessageHandlerSignalPattern).Count -ne 0 -or
            [regex]::Matches(
                $mainSourceText,
                $loadingReadyRegistrationPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $loadingReadySignalPattern).Count -ne 1 -or
            [regex]::Matches(
                $mainSourceText,
                $youtubeAcceptanceTapRegistrationPattern).Count -ne
                    $expectedYoutubeAcceptanceTapCount -or
            [regex]::Matches(
                $mainSourceText,
                $youtubeAcceptanceTapSignalPattern).Count -ne
                    $expectedYoutubeAcceptanceTapCount -or
            [regex]::Matches(
                $mainSourceText,
                $youtubeAcceptanceScrollRegistrationPattern).Count -ne
                    $expectedYoutubeAcceptanceScrollCount -or
            [regex]::Matches(
                $mainSourceText,
                $youtubeAcceptanceScrollSignalPattern).Count -ne
                    $expectedYoutubeAcceptanceScrollCount) {
        throw (
            'B262 message-handler contract mismatch: ' +
            "registrations=$registerScriptMessageHandlerCallCount"
        )
    }

    $b262CommonGateLog =
        'GATE5_BROWSER_COMMON installed=%d frames=top time=document-start bytes=%u max_bytes=%u path=%s features=progressive-white,loading-ready-push,qnx-native-state'
    $b262SiteGateLog =
        'GATE5_BROWSER_SITE_COMPAT installed=%d frames=top time=document-start bytes=%u max_bytes=%u path=%s allowlist=telegram,slack runtime_hostname_guard=1'
    $b262IntegrationGateLog =
        'GATE5_BROWSER_INTEGRATION installed=%d frames=%s bytes=%u raw_bytes=%u max_bytes=%u split_production=%d allowlist=%s stripped_progressive=%u stripped_address=%u stripped_probe=%u stripped_site_compat=%u stripped_legacy_media=%u path=%s features=%s,%s,%s,qnx-native-media'
    $b262LoadingBridgeLog =
        'GATE0_LOADING_READY_BRIDGE registered=%d connected=%d signal_id=%lu payload=bb10-loading-ready-v1'
    $b262LoadingBindLog =
        'GATE0_LOADING_READY_BIND navigation_generation=%u cover_generation=%u token=%llu fallback_ms=%d marker=BB10_LOADING_READY_PUSH_B262_R1'
    $b262LoadingPushLog =
        'GATE0_LOADING_READY_PUSH accepted=1 navigation_generation=%u cover_generation=%u token=%llu'
    $b262OverlayLog =
        'GATE9_NATIVE_OVERLAY loops=%llu swaps=%llu skipped=%llu parent_dirty=%d chrome_dirty=%d marker=BB10_NATIVE_OVERLAY_DAMAGE_SPLIT_B262_R1'
    foreach ($b262SourceLog in @(
        $b262CommonGateLog,
        $b262SiteGateLog,
        $b262IntegrationGateLog,
        $b262LoadingBridgeLog,
        $b262LoadingBindLog,
        $b262LoadingPushLog,
        $b262OverlayLog
    )) {
        if ($mainSourceText.IndexOf(
                $b262SourceLog,
                [StringComparison]::Ordinal) -lt 0) {
            throw "B262 main source is missing a gate log: $b262SourceLog"
        }
    }
    if ([regex]::Matches(
            $settingsText,
            '(?m)^slack-captcha-probe=off\r?$').Count -ne 1) {
        throw 'B262 production settings must disable the Slack probe'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            $b262CommonGateLog,
            $b262SiteGateLog,
            $b262IntegrationGateLog,
            $b262LoadingBridgeLog,
            $b262LoadingBindLog,
            $b262LoadingPushLog,
            $b262OverlayLog
        )
}
foreach ($noTouchSourceContract in @(
    '"clean-e3-no-touch-ab-v7"',
    '"dom-cache-preserve-hits", boolean_values',
    '"dns-prefetch", dns_prefetch_values',
    '"loading-style-frame-coalesce", boolean_values',
    '"messageport-handler-coalescing", boolean_values',
    '"selector-query-cache-entries", selector_cache_values',
    '"style-dedup-cache-entries", style_cache_values',
    '"worker-microtask-budget", worker_microtask_budget_values',
    '#define LIVE_SCROLL_PROBE_MESSAGE_HANDLER "bb10LiveScrollProbe"',
    "schema:'bb10-scroll-v1'",
    'event=LIVE_SCROLL_PROBE generation=%u data=%s',
    'GATE5_WEBPROCESS_PREWARM enabled=1 started=1 workload=dom-minimal calls=0',
    'distance_viewports=3 steps=36 touch_input=0',
    'g_webkit_user_content_manager_remove_filter_by_id_fn(',
    'GATE6_CONTENT_FILTER_CYCLE level=0 action=reload',
    'GATE6_CONTENT_FILTER_CYCLE level=1 action=load'
)) {
    $contract = $noTouchSourceContract
    if ($ExpectedBuildId -lt 170 -and $contract -like 'GATE6_CONTENT_FILTER_CYCLE*') {
        # Pre-170 packages carry the two-state toggle instead of the
        # three-level cycle introduced with the strong filter.
        $contract = $contract -replace
            'GATE6_CONTENT_FILTER_CYCLE level=0 action=reload',
            'GATE6_CONTENT_FILTER_TOGGLE requested=off active=0 action=reload'
        $contract = $contract -replace
            'GATE6_CONTENT_FILTER_CYCLE level=1 action=load',
            'GATE6_CONTENT_FILTER_TOGGLE requested=on active=0 action=load'
    }
    if (-not $mainSourceText.Contains($contract)) {
        throw "No-touch A/B or ad-filter source contract is missing: $contract"
    }
}
if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
    foreach ($pgoShutdownSourceContract in @(
        '"bb10-e2-pgo-dump-ui-profile"',
        'profile_dump_signal_id = g_signal_lookup(',
        'g_signal_emit(context, profile_dump_signal_id, 0,',
        'profile_dump_ok = profile_dump_result == 0;',
        $(if ($ExpectedBuildId -ge 173) {
            'if (!getenv("LLVM_PROFILE_FILE"))'
        } else {
            'return pgo_shutdown_ok ? EXIT_SUCCESS : EXIT_FAILURE;'
        }),
        'browser_cancel_content_filter_installs_for_shutdown();'
    )) {
        if (-not $mainSourceText.Contains(
                $pgoShutdownSourceContract)) {
            throw "App cooperative PGO shutdown source contract is missing: $pgoShutdownSourceContract"
        }
    }
}
foreach ($keyboardSourceContract in @(
    '#define WPE_KEYBOARD_SLOT_SIZE 128',
    '#define WPE_KEYBOARD_STATE_RECORD_SIZE 384',
    '#define WPE_KEYBOARD_INPUT_OFFSET 0',
    '#define WPE_KEYBOARD_COMMIT_OFFSET 128',
    '#define WPE_KEYBOARD_ACK_OFFSET 256',
    '"K1 %u %u %lld %lld %lld %u %d %u\n"'
)) {
    if (-not $mainSourceText.Contains($keyboardSourceContract)) {
        throw "App keyboard state source contract is missing: $keyboardSourceContract"
    }
}
if ($mainSourceText -notmatch
        'e1_pwrite_fixed_slot\(g_wpe_keyboard_state_fd,\s*buffer,\s*sizeof\(buffer\),\s*WPE_KEYBOARD_INPUT_OFFSET\)' -or
        $mainSourceText -notmatch
        'for\s*\(attempt\s*=\s*0;\s*attempt\s*<\s*3;\s*\+\+attempt\)') {
    throw 'App keyboard K1 publication must write one complete 128-byte slot'
}
$keyboardPublisherReferences = [regex]::Matches(
    $mainSourceText, '\bbrowser_publish_e1_keyboard_input\s*\(').Count
if ($keyboardPublisherReferences -ne 2) {
    throw 'K1 must be defined once and called only by native WebKeyboardEvent dispatch'
}
$wrapperSourceText = Get-PinnedAppSourceText `
    -GitPath 'tools/runtime/wpe-process-env-wrapper.c'
foreach ($wrapperSourceContract in @(
    'configure_process_private_environment(base);',
    'strcmp(base, "WPEWebProcess") == 0',
    'unsetenv("LD_PRELOAD");',
    'unsetenv("BB10_WPE_PROCESS_ALLOCATOR");',
    'unsetenv("BB10_WPE_MIMALLOC_COLLECT");',
    'environment_is_enabled("BB10_WPE_WEBCORE_PHASE_TELEMETRY")'
)) {
    if (-not $wrapperSourceText.Contains($wrapperSourceContract)) {
        throw "WebProcess-private wrapper source contract is missing: $wrapperSourceContract"
    }
}
if ($wrapperSourceText -notmatch
        'phase_telemetry\s*=\s*strcmp\(base,\s*"WPEWebProcess"\)\s*==\s*0\s*&&\s*environment_is_enabled\("BB10_WPE_WEBCORE_PHASE_TELEMETRY"\)') {
    throw 'WebCore phase telemetry stderr must be WebProcess-only'
}
if ($ExpectedBuildId -ge 189) {
    if ($wrapperSourceText -notmatch
            'log_dir\s*=\s*\(phase_telemetry\s*\|\|\s*slow_script_telemetry\)\s*&&\s*!general_trace\s*\?\s*"/dev/shmem"\s*:\s*getenv\("BB10_WPE_CHILD_LOG_DIR"\)') {
        throw 'B189 WebCore phase and slow-script telemetry must stay RAM-backed'
    }
} elseif ($wrapperSourceText -notmatch
        'log_dir\s*=\s*phase_telemetry\s*&&\s*!general_trace\s*\?\s*"/dev/shmem"\s*:\s*getenv\("BB10_WPE_CHILD_LOG_DIR"\)') {
    throw 'WebCore phase-only telemetry must stay RAM-backed'
}
if ($settingsText -notmatch '(?m)^rich-ascii-input=site\s*$' -or
        $settingsText -notmatch '(?m)^keyboard-interaction=on\s*$' -or
        $settingsText -notmatch '(?m)^keyboard-interaction-ms=250\s*$') {
    throw 'Packaged settings must retain the site-aware low-latency keyboard policy'
}
if ($settingsText -notmatch '(?m)^webassembly=off\s*$') {
    throw 'Packaged settings must keep the unsafe QNX ARM32 WebAssembly runtime disabled'
}
if ($settingsText -notmatch '(?m)^html5-database=known-sites\s*$') {
    throw 'Packaged settings must enable IndexedDB for the strict Telegram and Slack allowlist'
}
if ($settingsText -notmatch '(?m)^slack-ua=supported-safari\s*$') {
    throw 'Packaged settings must select the Slack-supported Safari UA'
}
if ($settingsText -notmatch '(?m)^slack-cdn-fallback=block-after-load-finished\s*$') {
    throw 'Packaged settings must block only late Slack CDN watchdog reloads after load-finished'
}
if ($settingsText -notmatch '(?m)^recaptcha-math-compat=off\s*$') {
    throw 'Packaged settings must use the root-fixed engine instead of the retired Math.max workaround'
}
if ($settingsText -notmatch '(?m)^recaptcha-worker-mode=native\s*$') {
    throw 'Packaged settings must keep native reCAPTCHA Worker support enabled on the root-fixed engine'
}
if ($settingsText -notmatch '(?m)^recaptcha-handshake-timeout-ms=60000\s*$') {
    throw 'Packaged settings must extend only the slow reCAPTCHA MessagePort handshake wait'
}
if ($settingsText -notmatch '(?m)^progressive-white-loading=on\s*$') {
    throw 'Packaged settings must expose committed documents on a white progressive surface'
}
if ($ExpectedBuildId -ge 175 -and
        $settingsText -notmatch '(?m)^naver-static-decorations=on\s*$') {
    throw 'B175+ settings must quiesce Naver decorative animations without disabling interactive transitions'
}
if ($settingsText -notmatch '(?m)^qnx-interactive-qos=on\s*$' -or
        $settingsText -notmatch '(?m)^qnx-interactive-priority=11\s*$' -or
        $settingsText -notmatch '(?m)^qnx-interactive-fifo=on\s*$') {
    throw 'Packaged settings must enable the stock-style QNX interactive QoS profile'
}
if ($settingsText -notmatch '(?m)^idle-frame-ms=33\s*$') {
    throw 'Packaged settings must pace input-idle visible pages at 33ms'
}
# b170: page animation ceilings were raised to the 60fps budget. Older BARs
# keep the pre-170 values so their re-audits still pass.
$expectedPageAnimationPattern = if ($ExpectedBuildId -ge 170) {
    '(?m)^page-animation-frame-ms=16\s*$'
} else {
    '(?m)^page-animation-frame-ms=33\s*$'
}
$expectedInteractionAnimationPattern = if ($ExpectedBuildId -ge 170) {
    '(?m)^interaction-page-animation-frame-ms=33\s*$'
} else {
    '(?m)^interaction-page-animation-frame-ms=100\s*$'
}
$expectedSettlingAnimationPattern = if ($ExpectedBuildId -ge 170) {
    '(?m)^settling-page-animation-frame-ms=16\s*$'
} else {
    '(?m)^settling-page-animation-frame-ms=66\s*$'
}
if ($settingsText -notmatch '(?m)^idle-animation-frame-ms=100\s*$' -or
        $settingsText -notmatch $expectedPageAnimationPattern -or
        $settingsText -notmatch $expectedInteractionAnimationPattern -or
        $settingsText -notmatch $expectedSettlingAnimationPattern) {
    throw 'Packaged settings must pace page animation by idle/loading/interaction/settling state while input compositor remains 16ms'
}
if ($settingsText -notmatch '(?m)^async-scroll-overlay=on\s*$') {
    throw 'Packaged settings must enable the generation-safe V10 async scroll overlay'
}
if ($settingsText -notmatch '(?m)^kinetic-scroll=native\s*$' -or
        $settingsText -notmatch '(?m)^trackpad-kinetic-idle-ms=96\s*$' -or
        $settingsText -notmatch '(?m)^trackpad-capture-horizon-ms=160\s*$' -or
        $settingsText -notmatch '(?m)^trackpad-resample-decay=0\.65\s*$') {
    throw 'Packaged settings must end sparse Q20 packet groups inside the bounded WebCore kinetic capture window'
}
if ($settingsText -notmatch '(?m)^interaction-scheduling=on\s*$' -or
        $settingsText -notmatch '(?m)^main-loop-glib-budget-ms=6\s*$') {
    throw 'Packaged settings must bound GLib batches while preserving immediate backlog service'
}
if ($ExpectedBuildId -ge 163 -and
        $settingsText -notmatch '(?m)^scroll-settle-ms=200\s*$') {
    throw 'B163+ settings must start post-scroll tile recovery after 200ms'
}
if ($settingsText -notmatch '(?m)^test-auto-start-url=off\s*$') {
    throw 'Packaged product settings must keep diagnostic URL autostart disabled'
}
if ($settingsText -notmatch '(?m)^jsc-concurrent-gc=auto\s*$' -or
        $settingsText -notmatch '(?m)^jsc-gc-markers=auto\s*$' -or
        $settingsText -notmatch '(?m)^jsc-gc-telemetry=off\s*$') {
    throw 'Packaged settings must preserve JSC platform GC defaults'
}
# b171 softens the kinetic profile; older BARs keep the original values.
$expectedKineticGainPattern = if ($ExpectedBuildId -ge 171) {
    '(?m)^kinetic-velocity-gain=1\.55\s*$'
} else {
    '(?m)^kinetic-velocity-gain=1\.75\s*$'
}
$expectedKineticFrictionPattern = if ($ExpectedBuildId -ge 171) {
    '(?m)^kinetic-friction=2\.65\s*$'
} else {
    '(?m)^kinetic-friction=2\.40\s*$'
}
$expectedKineticMaxPattern = if ($ExpectedBuildId -ge 171) {
    '(?m)^kinetic-max-velocity=3400\s*$'
} else {
    '(?m)^kinetic-max-velocity=4200\s*$'
}
if ($settingsText -notmatch '(?m)^kinetic-capture-ms=160\s*$' -or
        $settingsText -notmatch $expectedKineticGainPattern -or
        $settingsText -notmatch $expectedKineticFrictionPattern -or
        $settingsText -notmatch $expectedKineticMaxPattern -or
        $settingsText -notmatch '(?m)^kinetic-max-duration-ms=4000\s*$' -or
        $settingsText -notmatch '(?m)^kinetic-stale-timeout-ms=5000\s*$') {
    throw 'Packaged settings must include the bounded single-owner native kinetic profile'
}
if ($settingsText -notmatch '(?m)^memory-resource-cache-mb=128\s*$' -or
        $settingsText -notmatch '(?m)^nicosia-painting-threads=2\s*$' -or
        $settingsText -notmatch '(?m)^painting-outstanding-cap=2\s*$' -or
        $settingsText -notmatch '(?m)^texture-budget-mb=160\s*$') {
    throw 'Packaged settings must use the B124 InputR8 engine-max-128MB/2-thread/cap-2/160MB resource profile'
}
if ($ExpectedBuildId -ge 198) {
    foreach ($expectedB198GpuSetting in @(
        'gpu-fence=2',
        'gpu-direct-scroll-fence=8'
    )) {
        $expectedB198GpuPattern =
            '(?m)^' + [regex]::Escape($expectedB198GpuSetting) + '\r?$'
        if ([regex]::Matches(
                $settingsText, $expectedB198GpuPattern).Count -ne 1) {
            throw "Packaged B198 must contain the selected GPU queue bound exactly once: $expectedB198GpuSetting"
        }
    }
}
if ($ExpectedBuildId -ge 199) {
    foreach ($expectedB199NativeGpuSetting in @(
        'native-ui-command-batch=16',
        'native-ui-present-fence=on'
    )) {
        $expectedB199NativeGpuPattern =
            '(?m)^' + [regex]::Escape($expectedB199NativeGpuSetting) + '\r?$'
        if ([regex]::Matches(
                $settingsText, $expectedB199NativeGpuPattern).Count -ne 1) {
            throw "Packaged B199 must contain the native UI GPU bound exactly once: $expectedB199NativeGpuSetting"
        }
    }
}
if ($settingsText -notmatch '(?m)^scroll-raster-fast-threshold=0\.70\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-fast-interval-ms=64\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-slow-interval-ms=32\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-active-tiles=1\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-idle-tiles=3\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-idle-tiles-max=4\s*$' -or
        $settingsText -notmatch '(?m)^scroll-raster-recovery-interval-ms=16\s*$' -or
        $settingsText -notmatch '(?m)^idle-upload-tiles=3\s*$' -or
        $settingsText -notmatch '(?m)^idle-upload-tiles-max=4\s*$') {
    throw 'Packaged settings must include the bounded V12 raster/recovery/upload profile'
}
if ($ExpectedBuildId -ge 260) {
    if ($settingsText -notmatch '(?m)^idle-prepaint-viewports=2\s*$' -or
            $settingsText -notmatch '(?m)^idle-prepaint-viewports-mid=4\s*$' -or
            $settingsText -notmatch '(?m)^idle-prepaint-viewports-max=6\s*$') {
        throw 'Packaged B260+ settings must include the interaction-first prepaint tiers 2/4/6'
    }
} elseif ($ExpectedBuildId -ge 164) {
    if ($settingsText -notmatch '(?m)^idle-prepaint-viewports=3\s*$' -or
            $settingsText -notmatch '(?m)^idle-prepaint-viewports-mid=6\s*$' -or
            $settingsText -notmatch '(?m)^idle-prepaint-viewports-max=10\s*$') {
        throw 'Packaged B164-B259 settings must include the promoted idle prepaint tiers 3/6/10'
    }
} elseif ($settingsText -notmatch '(?m)^idle-prepaint-viewports=2\s*$' -or
        $settingsText -notmatch '(?m)^idle-prepaint-viewports-mid=4\s*$' -or
        $settingsText -notmatch '(?m)^idle-prepaint-viewports-max=6\s*$') {
    throw 'Packaged settings must include the interaction-first prepaint tiers 2/4/6'
}
if ($settingsText -notmatch '(?m)^touch-tap-slop-px=2\s*$') {
    throw 'Packaged settings must use the low-latency two-pixel tap slop'
}
if ($ExpectedBuildId -ge 205 -and
        $settingsText -notmatch '(?m)^touch-tap-mode=wpe-touch\s*$') {
    throw 'Packaged B205 settings must deliver content taps as standard WPE TouchEvents'
}
$mediaSettingsFrameMs = if ($ExpectedBuildId -ge 235) {
    # B235 compiles its app against the intermediate E3 engine but packages
    # the promoted product settings before the E26 engine overlay.
    '16'
} else {
    $mediaFrameMsDefault
}
$mediaSettingsMaxLatenessMs =
    if ($ExpectedBuildId -ge 235 -or
            ($ExpectedBuildId -ge 231 -and -not $IntermediateE3AppBase)) {
        '250'
    } else {
        '50'
    }
if ($ExpectedBuildId -ge 207) {
    if ($settingsText -notmatch '(?m)^media-video-frame-pacing=on\s*$' -or
            $settingsText -notmatch
                "(?m)^media-video-frame-ms=$mediaSettingsFrameMs\s*`$" -or
            $settingsText -notmatch
                "(?m)^media-video-frame-coalescing=$mediaFrameCoalescingDefault\s*`$" -or
            $settingsText -notmatch
                "(?m)^media-video-max-lateness-ms=$mediaSettingsMaxLatenessMs\s*`$") {
        throw "Packaged media settings must use $($mediaSettingsFrameMs)ms/$($mediaSettingsMaxLatenessMs)ms visible HTML video pacing with frame coalescing $mediaFrameCoalescingDefault"
    }
} elseif ($ExpectedBuildId -ge 206 -and
        $settingsText -notmatch '(?m)^media-video-frame-pacing=on\s*$') {
    throw 'Packaged B206 settings must keep visible HTML video on 16ms pacing while playing'
}
if ($ExpectedBuildId -ge 217 -and
        $settingsText -notmatch '(?m)^media-video-codec-policy=h264-only\s*$') {
    throw 'Packaged B217 settings must prefer the native H.264 media path'
}
if ($settingsText -notmatch '(?m)^youtube-mobile-mode=on\s*$') {
    throw 'Packaged settings must keep YouTube on the reduced mobile shell'
}
if ($settingsText -notmatch '(?m)^cache-model=document-viewer\s*$' -or
        $settingsText -notmatch '(?m)^ram-http-cache=on\s*$' -or
        $settingsText -notmatch '(?m)^ram-http-cache-model=web-browser\s*$' -or
        $settingsText -notmatch '(?m)^ram-http-cache-limit-mb=192\s*$' -or
        $settingsText -notmatch '(?m)^ram-http-cache-persist=off\s*$') {
    throw 'Packaged settings must keep flash caching off and use a bounded session-only RAM HTTP/DOM cache'
}
if ($settingsText -notmatch '(?m)^webapp-overlay-chrome=on\s*$') {
    throw 'Packaged settings must overlay compact chrome on internal-scroll web apps'
}
if ($settingsText -notmatch '(?m)^touch-axis-min-px=3\s*$') {
    throw 'Packaged settings must use the low-latency three-pixel vertical axis gate'
}
if ($settingsText -notmatch '(?m)^memory-cache-clear-mb=620\s*$') {
    throw 'Packaged settings must defer routine memory-cache clearing to the resource-heavy 620MB profile'
}
if ($settingsText -notmatch '(?m)^memory-soft-suspend-mb=560\s*$' -or
        $settingsText -notmatch '(?m)^memory-soft-resume-mb=620\s*$') {
    throw 'Packaged settings must use the unlock-safe soft memory governor band'
}
if ($settingsText -notmatch '(?m)^foreground-resume-grace-ms=30000\s*$') {
    throw 'Packaged settings must protect the foreground restore from immediate soft suspension'
}
if ($settingsText -notmatch '(?m)^slack-captcha-probe=off\s*$') {
    throw 'Packaged settings must disable the expensive Slack CAPTCHA diagnostic probe by default'
}
if ($ExpectedBuildId -ge 200) {
    if ($settingsText -notmatch '(?m)^media-playback=on\s*$') {
        throw 'Packaged B200 settings must enable WebCore-owned QNX media playback'
    }
    if ($ExpectedBuildId -ge 239 -and
            [regex]::Matches(
                $settingsText, '(?m)^media-autoplay=on\r?$').Count -ne 1) {
        throw 'Packaged B239 settings must enable WebKit autoplay exactly once'
    }
    if ($ExpectedBuildId -ge 242 -and
            [regex]::Matches(
                $settingsText, '(?m)^media-source=auto\r?$').Count -ne 1) {
        throw 'Packaged B242 settings must select automatic per-site MediaSource exactly once'
    }
    if ($ExpectedBuildId -ge 240 -and $ExpectedBuildId -lt 242 -and
            [regex]::Matches(
                $settingsText, '(?m)^media-source=on\r?$').Count -ne 1) {
        throw 'Packaged B240 settings must enable WebKit MediaSource exactly once'
    }
    foreach ($expectedB200ImageSetting in @(
        'fcp-image-admission=off',
        'image-async-decode-threshold-kb=256',
        'image-decode-telemetry=off',
        'jpeg-subsampling-max-level=1',
        'webp-subsampling-max-level=0'
    )) {
        $expectedB200ImagePattern =
            '(?m)^' + [regex]::Escape($expectedB200ImageSetting) + '\r?$'
        if ([regex]::Matches(
                $settingsText, $expectedB200ImagePattern).Count -ne 1) {
            throw "Packaged B200 must preserve the selected image winner exactly once: $expectedB200ImageSetting"
        }
    }
    if ([regex]::Matches($settingsText,
            '(?m)^naver-telemetry-filter=on\r?$').Count -ne 1) {
        throw 'Packaged B200 must preserve the narrow Naver telemetry filter'
    }
} elseif ($ExpectedBuildId -ge 176) {
    if ($integrationText -notmatch 'function\s+installNativeMediaBridge\s*\(' -or
            $integrationText -notmatch "backend:\s*messageHandler\s*\?\s*'qnx-mmrenderer'" -or
            $integrationText -notmatch 'function\s+youtubeDirectUrl\s*\(' -or
            $integrationText -notmatch "codecPolicy:\s*'h264-aac-mp4-hls'" -or
            $integrationText -notmatch 'data-bb10-media-fullscreen') {
        throw 'Packaged media bridge must provide QNX H.264/AAC inline, fullscreen, and YouTube direct-format support'
    }
    Assert-FileContainsAsciiPatternsLowMemory `
        -Path (Join-Path $staging 'BB10Browser44') `
        -Patterns @(
            'BB10_QNX_MEDIA_BRIDGE_V1',
            'GATE10_MEDIA_BRIDGE registered=%d connected=%d signal_id=%lu backend=qnx-mmrenderer formats=h264-aac-mp4-hls',
            $(if ($ExpectedBuildId -ge 182) {
                'GATE10_MEDIA_PLAY loaded=%d played=%d pending=%d visible=%d fullscreen=%d rect=%d,%d/%dx%d transport=%s download_bytes=%llu url=%s url_bytes=%zu error=%s'
            } elseif ($ExpectedBuildId -ge 181) {
                'GATE10_MEDIA_PLAY loaded=%d played=%d visible=%d fullscreen=%d rect=%d,%d/%dx%d transport=%s url=%s url_bytes=%zu error=%s'
            } elseif ($ExpectedBuildId -ge 179) {
                'GATE10_MEDIA_PLAY loaded=%d played=%d visible=%d fullscreen=%d rect=%d,%d/%dx%d url=%s url_bytes=%zu error=%s'
            } else {
                'GATE10_MEDIA_PLAY loaded=%d played=%d visible=%d fullscreen=%d rect=%d,%d/%dx%d url=%s error=%s'
            })
        )
    if ($ExpectedBuildId -ge 177) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'GATE10_MEDIA_PROBE videos=%d autoplay=%d ready=%s',
                $(if ($ExpectedBuildId -ge 188) {
                    'GATE5_BROWSER_INTEGRATION installed=%d frames=%s bytes=%u raw_bytes=%u max_bytes=%u stripped_address=%u stripped_probe=%u path=%s features=progressive-white,%s,%s,qnx-native-media'
                } else {
                    'GATE5_BROWSER_INTEGRATION installed=%d frames=%s bytes=%u raw_bytes=%u stripped_address=%u stripped_probe=%u path=%s features=progressive-white,%s,%s,qnx-native-media'
                })
            )
    }
    if ($ExpectedBuildId -ge 178 -and
            ($integrationText -notmatch 'min-height:180px' -or
             $integrationText -notmatch 'scrollIntoView\(true\)' -or
             $integrationText -notmatch 'autoplayPass\s*<\s*160')) {
        throw 'Packaged media bridge must size, reveal, and defer the native video smoke target'
    }
    if ($ExpectedBuildId -ge 179 -and
            ($integrationText -notmatch 'function\s+compactGoogleVideoUrl\s*\(' -or
             $integrationText -notmatch "signedLists\s*=\s*\['sparams',\s*'lsparams'\]")) {
        throw 'Packaged YouTube bridge must retain signed parameters while compacting oversized Googlevideo URLs'
    }
    if ($ExpectedBuildId -ge 180) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'GATE10_MEDIA_SETTINGS enabled=%d source=%s',
                'OPT_CAINFO',
                'BB10_MEDIA_CAINFO',
                '/accounts/1000/shared/misc/BB10Browser44/cacert-',
                '/accounts/1000/shared/misc/BB10Browser44/cacert.pem'
            )
        if ($settingsText -notmatch '(?m)^media-playback=on\s*$') {
            throw 'Packaged B180 settings must enable the audited QNX media runtime'
        }
    }
    if ($ExpectedBuildId -ge 181) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'renderer-default',
                'googlevideo-parameters',
                'googlevideo-default-fallback'
            )
    }
    if ($ExpectedBuildId -ge 182) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                $(if ($ExpectedBuildId -ge 183) {
                    'BB10_QNX_MEDIA_DOWNLOAD_V2'
                } else {
                    'BB10_QNX_MEDIA_DOWNLOAD_V1'
                }),
                'googlevideo-download-pending',
                'googlevideo-libsoup-local',
                'download_bytes=%llu'
            )
    }
    if ($ExpectedBuildId -ge 183) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'BB10_QNX_MEDIA_DOWNLOAD_V2',
                'http-status-%s',
                'Sec-Fetch-Dest'
            )
    }
    if ($ExpectedBuildId -ge 184 -and
            ($integrationText -notmatch 'function\s+youtubeObservedDirectUrl\s*\(' -or
             $integrationText -notmatch 'function\s+prepareObservedGoogleVideoUrl\s*\(' -or
             $integrationText -notmatch "youtubeUrlSource\s*=\s*'observed-resource'" -or
             $integrationText -notmatch "transient\s*=\s*\['range',\s*'rn',\s*'rbuf'\]")) {
        throw 'Packaged YouTube bridge must use a successfully observed combined MP4 resource URL'
    }
    if ($ExpectedBuildId -ge 185 -and
            ($integrationText -notmatch "mseNames\s*=\s*\['MediaSource',\s*'WebKitMediaSource'" -or
             $integrationText -notmatch "youtubeMsePolicy\s*=\s*'progressive-native'" -or
             $integrationText -notmatch 'youtubeMseDisabled\s*=\s*mseDisabled')) {
        throw 'Packaged YouTube bridge must select progressive MP4 while leaving engine MediaSource globally enabled'
    }
    if ($ExpectedBuildId -ge 186 -and
            ($integrationText -notmatch 'function\s+youtubePlayerRect\s*\(' -or
             $integrationText -notmatch "youtubeGeometrySource\s*=\s*'viewport-16x9'" -or
             $integrationText -notmatch 'Math\.round\(viewportWidth\s*\*\s*9\s*/\s*16\)')) {
        throw 'Packaged YouTube bridge must keep zero-sized video elements visible through bounded 16:9 geometry'
    }
    if ($ExpectedBuildId -ge 187 -and
            ($integrationText -notmatch "scrollPolicy:\s*'hide-until-settled'" -or
             $integrationText -notmatch 'function\s+scheduleScrollUpdate\s*\(' -or
             $integrationText -notmatch 'requestAnimationFrame\(flushGeometryUpdate\)' -or
             $integrationText -notmatch "publishRect\(active,\s*'rect',\s*false\)")) {
        throw 'Packaged QNX media bridge must hide stale native planes and resynchronise geometry on animation frames'
    }
    if ($ExpectedBuildId -ge 188 -and
            ($integrationText -notmatch 'function\s+youtubeRouteIdentity\s*\(' -or
             $integrationText -notmatch 'function\s+youtubeVideoCandidate\s*\(' -or
             $integrationText -notmatch 'function\s+syncYouTubeRoute\s*\(' -or
             $integrationText -notmatch "post\(\['v1',\s*'stop'\]\)" -or
             $integrationText -notmatch "youtubeRouteEligible:\s*false" -or
             $integrationText -notmatch 'youtubeResourceFloorMs' -or
             $integrationText -notmatch "addEventListener\('yt-navigate-start'" -or
             $integrationText -notmatch "addEventListener\('yt-navigate-finish'" -or
             $integrationText -notmatch "var\s+video\s*=\s*youtubeVideoCandidate\(\)" -or
             $integrationText -match "videos\[i\]\.setAttribute\('data-bb10-native-src'")) {
        throw 'Packaged B188 YouTube bridge must gate native video by media route, bind one real player, reject stale resources, and stop on SPA navigation'
    }
    if ($ExpectedBuildId -ge 189) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'BB10_QNX_MEDIA_ASPECT_CONTAIN_V1',
                'GATE10_MEDIA_ASPECT_CONTAIN slot=%d,%d/%dx%d source=%d,%d buffer=%d,%d output=%d,%d/%dx%d fit=%s rc=%d/%d reason=%s',
                'BB10_WPE_IMAGE_ASYNC_DECODE_THRESHOLD_KB'
            )
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path $wpeProcessWrapper `
            -Patterns @('BB10_WPE_SLOW_SCRIPT_TELEMETRY')
        $geometrySourceText = Get-PinnedAppSourceText `
            -GitPath 'media_geometry.h'
        $mediaSourceText = Get-PinnedAppSourceText -GitPath 'media_qnx.c'
        $wrapperB189SourceText = Get-PinnedAppSourceText `
            -GitPath 'tools/runtime/wpe-process-env-wrapper.c'
        if (-not $mainSourceText.Contains('bb10_media_fit_contain(') -or
                -not $mainSourceText.Contains('SCREEN_PROPERTY_SOURCE_SIZE') -or
                -not $mainSourceText.Contains('SCREEN_PROPERTY_BUFFER_SIZE') -or
                -not $geometrySourceText.Contains(
                    'source_cross = (long long)source_width * slot_height;') -or
                -not $geometrySourceText.Contains(
                    'slot_cross = (long long)source_height * slot_width;') -or
                -not $mediaSourceText.Contains('nodstviewport=1') -or
                -not $mainSourceText.Contains(
                    'setenv("BB10_WPE_SLOW_SCRIPT_TELEMETRY",') -or
                -not $mainSourceText.Contains(
                    '"image-async-decode-threshold-kb", 0, 64, 4096') -or
                -not $mainSourceText.Contains(
                    '"BB10_WPE_IMAGE_ASYNC_DECODE_THRESHOLD_KB",') -or
                -not $wrapperB189SourceText.Contains(
                    'environment_is_enabled("BB10_WPE_SLOW_SCRIPT_TELEMETRY")') -or
                -not $wrapperB189SourceText.Contains(
                    '(phase_telemetry || slow_script_telemetry) && !general_trace')) {
            throw 'Packaged B189 must derive a centered media contain rectangle, route the reversible E7 image threshold, and keep opt-in slow-script telemetry WebProcess-only and RAM-backed'
        }
    }
    if ($ExpectedBuildId -ge 190) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'BB10_WPE_JPEG_SUBSAMPLING_MAX_LEVEL',
                'BB10_WPE_IMAGE_DECODE_TELEMETRY'
            )
        if (-not $mainSourceText.Contains(
                    '"jpeg-subsampling-max-level", 0, 0, 3') -or
                -not $mainSourceText.Contains(
                    '"BB10_WPE_JPEG_SUBSAMPLING_MAX_LEVEL",') -or
                -not $mainSourceText.Contains(
                    '"image-decode-telemetry", false') -or
                -not $mainSourceText.Contains(
                    '"BB10_WPE_IMAGE_DECODE_TELEMETRY",') -or
                -not $mainSourceText.Contains(
                    '"image-decode-telemetry",')) {
            throw 'Packaged B190 must route reversible JPEG level and Release-quiet image telemetry into the WebProcess environment'
        }
    }
    if ($ExpectedBuildId -ge 191) {
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'webp-subsampling-max-level',
                'BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL',
                'webp_subsampling_max='
            )
        if (-not $mainSourceText.Contains(
                    '"webp-subsampling-max-level", 0, 0, 3') -or
                -not $mainSourceText.Contains(
                    '"BB10_WPE_WEBP_SUBSAMPLING_MAX_LEVEL",') -or
                -not $mainSourceText.Contains(
                    'webp_subsampling_max=%ld')) {
            throw 'Packaged B191 must route the reversible static-WebP level into the WebProcess environment'
        }
        if ($settingsText -match
                '(?m)^webp-subsampling-max-level=[1-3]\s*$') {
            throw 'Packaged B191 product settings must leave WebP subsampling fail-closed until device A/B passes'
        }
    }
    if ($ExpectedBuildId -ge 192) {
        foreach ($expectedB192Setting in @(
            'fcp-image-admission=off',
            'image-async-decode-threshold-kb=256',
            'image-decode-telemetry=off',
            'jpeg-subsampling-max-level=1',
            'webp-subsampling-max-level=0'
        )) {
            $expectedB192Pattern =
                '(?m)^' + [regex]::Escape($expectedB192Setting) + '\r?$'
            if ([regex]::Matches(
                    $settingsText, $expectedB192Pattern).Count -ne 1) {
                throw "Packaged B192 must contain the selected image winner exactly once: $expectedB192Setting"
            }
        }
    }
    if ($ExpectedBuildId -ge 193) {
        $naverTelemetryFilterPath = Join-Path $staging `
            'assets\naver-telemetry-blocker.json'
        if (-not (Test-Path -LiteralPath $naverTelemetryFilterPath `
                    -PathType Leaf)) {
            throw 'Packaged B193 must contain the Naver telemetry filter asset'
        }
        $naverTelemetryFilterText =
            [IO.File]::ReadAllText($naverTelemetryFilterPath)
        foreach ($expectedNaverTelemetryPattern in @(
            'ntm\\.pstatic\\.net/scripts/ntm_',
            'ntm\\.pstatic\\.net/ex/nlog',
            'ntm\\.pstatic\\.net/ex/nil',
            '"if-domain": ["*naver.com"]'
        )) {
            if (-not $naverTelemetryFilterText.Contains(
                        $expectedNaverTelemetryPattern)) {
                throw "Packaged B193 Naver telemetry filter is missing: $expectedNaverTelemetryPattern"
            }
        }
        Assert-FileContainsAsciiPatternsLowMemory `
            -Path (Join-Path $staging 'BB10Browser44') `
            -Patterns @(
                'naver-telemetry-filter',
                'bb10browser-naver-telemetry-20260805-v1'
            )
        if (-not $mainSourceText.Contains(
                    'NAVER_TELEMETRY_FILTER_RULES_FILE') -or
                -not $mainSourceText.Contains(
                    'e1_boolean_setting("naver-telemetry-filter", true)') -or
                -not $mainSourceText.Contains(
                    'g_naver_telemetry_filter_active = installed;') -or
                [regex]::Matches($settingsText,
                    '(?m)^naver-telemetry-filter=on\r?$').Count -ne 1) {
            throw 'Packaged B193 must keep the narrow Naver telemetry filter reversible and enabled by default'
        }
    }
} elseif ($integrationText -notmatch 'function\s+installYouTubeListMode\s*\(' -or
        $integrationText -notmatch 'unsupported-element-factory' -or
        $integrationText -notmatch 'var\s+AudioConstructor\s*=\s*function\s+Audio\s*\(' -or
        $integrationText -notmatch 'unsupported-sentinel') {
    throw 'Packaged YouTube compatibility must provide unsupported media constructor surfaces without enabling playback'
}
if ($integrationText -notmatch 'function\s+slackCaptchaProbeEnabled\s*\(' -or
        $integrationText -notmatch '__bb10SlackCaptchaProbeEnabled\s*===\s*true' -or
        $integrationText -notmatch '!slackCaptchaProbeEnabled\(\)') {
    throw 'Packaged Slack CAPTCHA JavaScript must be inert unless its native diagnostic gate is explicitly enabled'
}
if ($integrationText -notmatch 'function\s+installInternalScrollAppPolicy\s*\(' -or
        $integrationText -notmatch "scrollbar:\s*'hidden'" -or
        $integrationText -match 'function\s+installTelegramScrollIndicator\s*\(') {
    throw 'Packaged Telegram policy must hide nested-scroll UI without the retired per-touchmove indicator'
}
if ($integrationText -notmatch 'id="loadTrack"' -or
        $integrationText -notmatch 'id="loadDot"' -or
        $integrationText -notmatch 'width:32px' -or
        $integrationText -notmatch 'border:2px solid' -or
        $integrationText -notmatch '__bb10BrowserChrome' -or
        $integrationText -notmatch 'navigationPending' -or
        $integrationText -notmatch 'function ensureSpacer' -or
        $integrationText -notmatch 'showSummary: showSummary' -or
        $integrationText -notmatch 'function openFromTopEdge' -or
        $integrationText -notmatch "addEventListener\('touchstart', openFromTopEdge, true\)") {
    throw 'Packaged Site View chrome must include the 32px progress endpoint, body-independent spacer, immediate top-edge capture, and URL navigation acknowledgement'
}
if ($integrationText -match '!documentRef\.documentElement\s*\|\|\s*!documentRef\.body') {
    throw 'Packaged Site View chrome must not wait for document.body before installing the physical top-edge control'
}
if ($inputBridgeText -notmatch
        'window\.webkit\.messageHandlers\.bb10InputFocus' -or
        $inputBridgeText -notmatch 'handler\.postMessage\(encoded\)' -or
        $inputBridgeText -notmatch 'seenOrder\.length\s*>\s*512' -or
        $inputBridgeText -match
            'console\.(?:log|debug|info|warn|error)\s*\(') {
    throw 'Packaged input bridge must use the bounded, payload-free UserContentManager focus channel without console transport'
}
if ($chromeText -notmatch 'width:720px' -or
        $chromeText -notmatch 'height:50px' -or
        $chromeText -notmatch 'id="loadDot"' -or
        $chromeText -notmatch 'width:32px' -or
        $chromeText -notmatch 'height:32px' -or
        $chromeText -notmatch 'border:2px solid' -or
        $chromeText -notmatch 'body\.collapsed #controls\{visibility:hidden\}' -or
        $chromeText -notmatch 'setToolbarVisible' -or
        $chromeText -notmatch 'progress\*7\.2') {
    throw 'Local Chrome View must remain 720x50 with collapsed controls, reveal state, and the 32px bordered progress endpoint centred on the bar value'
}
if ($settingsText -notmatch '(?m)^trackpad-scroll-scale=135\s*$') {
    throw 'Packaged settings must use the tuned Q20 trackpad response scale'
}
if ($settingsText -notmatch '(?m)^trackpad-dispatch-ms=8\s*$') {
    throw 'Packaged settings must use the low-latency Q20 trackpad dispatch interval'
}
if ($settingsText -notmatch '(?m)^chrome-view-smoke=off\s*$') {
    throw 'Packaged settings must disable the failed isolated WPE Chrome View and use Site View chrome fallback'
}
"AUDIT_OK elf_files=$elfCount needed_edges=$neededCount missing=0"
"PGO_STAGE=$pgoStage"
"BAR_SHA256=$hash"
"ENGINE_SHA256=$engineHash"
"SETTINGS_SHA256=$settingsHash"
"ENTRY_SHA256=$entryHash"
if ($ExpectedBuildId -eq 261) {
    "INTEGRATION_STRIPPED_PROBE_BYTES=$slackProbeRemovedBytes"
    "INTEGRATION_STRIPPED_LEGACY_MEDIA_BYTES=$legacyMediaRemovedBytes"
    "INTEGRATION_STRIPPED_ADDRESS_BYTES=$simulatedAddressRemovedBytes"
    "INTEGRATION_FINAL_NATIVE_CHROME_BYTES=$simulatedNativeChromeIntegrationByteCount"
    "INTEGRATION_FINAL_NATIVE_CHROME_SHA256=$simulatedNativeChromeIntegrationSha256"
} elseif ($ExpectedBuildId -eq 262) {
    "B262_COMMON_BYTES=$browserCommonByteCount"
    "B262_SITE_COMPAT_BYTES=$browserSiteCompatByteCount"
    "B262_INTEGRATION_RAW_BYTES=$($integrationBytes.LongLength)"
    "B262_STRIPPED_PROGRESSIVE_BYTES=$b262ProgressiveRemovedBytes"
    "B262_STRIPPED_ADDRESS_BYTES=$b262AddressRemovedBytes"
    "B262_STRIPPED_SITE_COMPAT_BYTES=$b262SiteCompatRemovedBytes"
    "B262_STRIPPED_LEGACY_MEDIA_BYTES=$b262LegacyMediaRemovedBytes"
    "B262_YOUTUBE_ONLY_BYTES=$b262YouTubeOnlyByteCount"
    "B262_YOUTUBE_ONLY_SHA256=$b262YouTubeOnlySha256"
    "B262_GENERAL_INJECTED_BYTES=$b262GeneralInjectedBytes"
    "B262_SITE_INJECTED_BYTES=$b262SiteInjectedBytes"
    "B262_YOUTUBE_INJECTED_BYTES=$b262YouTubeInjectedBytes"
    "B262_GENERAL_BYTES_SAVED=$($b261NativeChromeInjectedBytes - $b262GeneralInjectedBytes)"
    "B262_SITE_BYTES_SAVED=$($b261NativeChromeInjectedBytes - $b262SiteInjectedBytes)"
    "B262_YOUTUBE_BYTES_SAVED=$($b261NativeChromeInjectedBytes - $b262YouTubeInjectedBytes)"
} elseif ($ExpectedBuildId -eq 263) {
    "B263_MAIN_SOURCE_BYTES=$($b263MainSourceBytes.LongLength)"
    "B263_MAIN_SOURCE_SHA256=$b263MainSourceSha256"
    "B263_COMMON_BYTES=$browserCommonByteCount"
    "B263_SITE_COMPAT_BYTES=$browserSiteCompatByteCount"
    "B263_INTEGRATION_RAW_BYTES=$($integrationBytes.LongLength)"
    "B263_STRIPPED_PROGRESSIVE_BYTES=$b262ProgressiveRemovedBytes"
    "B263_STRIPPED_ADDRESS_BYTES=$b262AddressRemovedBytes"
    "B263_STRIPPED_SITE_COMPAT_BYTES=$b262SiteCompatRemovedBytes"
    "B263_STRIPPED_LEGACY_MEDIA_BYTES=$b262LegacyMediaRemovedBytes"
    "B263_YOUTUBE_ONLY_BYTES=$b262YouTubeOnlyByteCount"
    "B263_YOUTUBE_ONLY_SHA256=$b262YouTubeOnlySha256"
    "B263_GENERAL_INJECTED_BYTES=$b262GeneralInjectedBytes"
    "B263_SITE_INJECTED_BYTES=$b262SiteInjectedBytes"
    "B263_YOUTUBE_INJECTED_BYTES=$b262YouTubeInjectedBytes"
    "B263_GENERAL_BYTES_SAVED_VS_B261=$($b261NativeChromeInjectedBytes - $b262GeneralInjectedBytes)"
    "B263_SITE_BYTES_SAVED_VS_B261=$($b261NativeChromeInjectedBytes - $b262SiteInjectedBytes)"
    "B263_INTEGRATION_BYTES_STRIPPED=$($integrationBytes.LongLength - $b262YouTubeOnlyByteCount)"
} elseif ($ExpectedBuildId -eq 264 -or $ExpectedBuildId -eq 265 -or
        $ExpectedBuildId -eq 266 -or $ExpectedBuildId -eq 267 -or
        $ExpectedBuildId -eq 268 -or $ExpectedBuildId -ge 269) {
    $b264OutputLabel = "B$ExpectedBuildId"
    "$($b264OutputLabel)_MAIN_SOURCE_BYTES=$($b264MainSourceBytes.LongLength)"
    "$($b264OutputLabel)_MAIN_SOURCE_SHA256=$b264MainSourceSha256"
    "$($b264OutputLabel)_COMMON_BYTES=$browserCommonByteCount"
    "$($b264OutputLabel)_SITE_COMPAT_BYTES=$browserSiteCompatByteCount"
    "$($b264OutputLabel)_INTEGRATION_RAW_BYTES=$($integrationBytes.LongLength)"
    "$($b264OutputLabel)_STRIPPED_PROGRESSIVE_BYTES=$b262ProgressiveRemovedBytes"
    "$($b264OutputLabel)_STRIPPED_ADDRESS_BYTES=$b262AddressRemovedBytes"
    "$($b264OutputLabel)_STRIPPED_SITE_COMPAT_BYTES=$b262SiteCompatRemovedBytes"
    "$($b264OutputLabel)_STRIPPED_LEGACY_MEDIA_BYTES=$b262LegacyMediaRemovedBytes"
    "$($b264OutputLabel)_YOUTUBE_ONLY_BYTES=$b262YouTubeOnlyByteCount"
    "$($b264OutputLabel)_YOUTUBE_ONLY_SHA256=$b262YouTubeOnlySha256"
    "$($b264OutputLabel)_GENERAL_INJECTED_BYTES=$b262GeneralInjectedBytes"
    "$($b264OutputLabel)_SITE_INJECTED_BYTES=$b262SiteInjectedBytes"
    "$($b264OutputLabel)_YOUTUBE_INJECTED_BYTES=$b262YouTubeInjectedBytes"
    "$($b264OutputLabel)_INTEGRATION_BYTES_STRIPPED=$($integrationBytes.LongLength - $b262YouTubeOnlyByteCount)"
    "$($b264OutputLabel)_RECAPTCHA_GENERATED_BYTES=$b264RecaptchaGeneratedBytes"
    "$($b264OutputLabel)_RECAPTCHA_BUFFER_BYTES=$b264RecaptchaBufferBytes"
    "$($b264OutputLabel)_RECAPTCHA_HEADROOM_BYTES=$b264RecaptchaHeadroomBytes"
}
