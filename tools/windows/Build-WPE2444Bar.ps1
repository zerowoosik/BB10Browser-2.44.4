param(
    [string]$TlsRuntimeRoot = 'C:\bb10dev\BB10Browser44-Inputs\TLS-OpenSSL11-r1',
    [string]$OutputBar = '',
    # No engine defaults on purpose: a forgotten argument used to silently
    # repackage a historical engine. Always name the exact volumes.
    [string]$ArtifactVolume = '',
    [string]$DepsVolume = '',
    [string]$RuntimeVolume = '',
    [string]$ContainerName = '',
    [ValidateRange(0, 65535)]
    [int]$BuildId = 141,
    [ValidateSet('Debug', 'Release')]
    [string]$BuildFlavor = 'Debug',
    [switch]$RequireWebAssembly,
    [switch]$RequireBrotli,
    [switch]$RequireWorkerRuntimeR2,
    # B141 keeps the proven scroll lineage below the E1 integrated engine.
    # Omission must not silently package an older engine.
    [switch]$RequireScrollPriorityV12 = $true,
    [switch]$RequireQnxInteractiveQoSV13 = $true,
    [switch]$RequireKineticRecoveryV14 = $true,
    [switch]$RequireIdleCompositorV15 = $true,
    [switch]$RequireKineticProgressV16 = $true,
    [switch]$RequireInputPriorityV17 = $true,
    [switch]$RequireMotionIsolationV18 = $true,
    [switch]$RequireScrollQueueV19 = $true,
    [switch]$RequireInputGateV20 = $true,
    [switch]$RequireWorkerMicrotaskFairnessV1 = $true,
    [switch]$RequireQnxMessagePortDispatchV1 = $true,
    [switch]$RequireQnxShortDigestV1 = $true,
    [switch]$RequireQnxFlatShmCacheV1 = $true,
    [switch]$RequireJscO3V1,
    [switch]$RequireQnxArmJitGateV1 = $true,
    [switch]$RequireQnxLaunchFailureV1 = $true,
    [switch]$RequireQnxSoftfpJitAbiV1 = $true,
    [switch]$RequireE1Integrated = $true,
    # Explicitly authorizes a new app-only package over the immutable E1
    # engine. It also selects the exact E3 hot-baseline runtime JIT settings
    # needed for a same-app/same-settings E1 versus E3 comparison.
    [switch]$RequireE1AppOnlyHotBaseline,
    [switch]$RequireE2PgoGenerate,
    [switch]$RequireE3PgoUse,
    [string]$PgoSession = '',
    [ValidateSet('shared', 'shmem')]
    [string]$PgoOutputStorage = 'shared',
    [string]$PinnedAppCommit = '',
    [switch]$IntermediateE3AppBase
)

$ErrorActionPreference = 'Stop'
$expectedParentE2PgoGenerateManifestSha256 =
    'bdb25011c393a673b310abca27d96ba54512e4560acca168299e4bd501364479'
$expectedParentE2PgoGenerateArtifactGateSha256 =
    '04578e06f860f7613806d1b15872a61fc5218d90d1d76cbdf40172f4e71cf543'
$expectedParentE2CompleteSha256 =
    '921874505d0ed8fed391c8292336a18e386c9765a77c737dafa0c19c6a7966cf'
$expectedParentE2PostbuildFinalizationSha256 =
    'ab911d3c0cfa63c8fae7e3657ef86a20e984743d2d884fe1e62eda0e9017c045'
$expectedParentE2PgoGenerateEngineSha256 =
    'e5bac98a243e7caa27baeda094b8a4091801677a6b74a61b8824c5d413b89d30'
$expectedParentE2WebProcessSha256 =
    '81c702b00a235eb941b6fcefe5952457cbebca24502ffb8dbcce4748c8205a9c'
$expectedParentE2NetworkProcessSha256 =
    'f671f1722d9654041be18e147ff257e4197b84389a25e751dae70f18a6b3fcc2'
$expectedParentE2LibraryHashSha256 =
    '81829991b3969c84a21f9a68b120e84f2c835939ff61fb55e60372a64463413b'
$expectedParentE2ToolsHashSha256 =
    'd5f1f66aaba2e75af78cde8e0bde9c9cc79fa8ea6048b11884c1dec1198cd1a0'
$expectedParentE2AllocatorEvidenceSha256 =
    'ecba68f6c800fd3e9c7297d31edc200aba82678a9cab85e6dc0e4b3d9f1cca4c'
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
$expectedE3ProfileVolume =
    'bb10browser-2444-pgo-profiles-e2-pgo-generate-r4'
$expectedE3JitPolicy =
    'hot-baseline-threshold-1000-concurrent-off-v1'
$expectedHotBaselineSettingsSha256 = if ($BuildId -ge 274) {
    '6da6f03253d4e4e542b3a8bd603815cf680194e72b6316ae3a0f8a7d225b3753'
} elseif ($BuildId -ge 270) {
    'c5a4ba730f7db71184eb5a072555153139fa1ffe56982d6ecf5b3584cd086886'
} elseif ($BuildId -ge 260) {
    'e57144c470b8e6b134b826bc9842dc120ee5290a903a2d67cef8c367b54e0c95'
} elseif ($BuildId -ge 242) {
    '5254c9d7cba2cae91344a7342c2de040315d0bab38740bdd7c9e7f60ac93f49c'
} elseif ($BuildId -ge 240) {
    '78a495ab44798b74bcec0c2d8967cbb2db726ab9ac2261f85aa03f5b9051f650'
} elseif ($BuildId -ge 239) {
    '826d4dbc66797fc453c614e0b64605654d568c7bb3f911c5e2e2ead5e43c63b9'
} elseif ($BuildId -ge 235) {
    'f8fa9b4196b9ee760916d540d9e923106cac96f77de3f198de76250f628ba09c'
} elseif ($BuildId -ge 230) {
    'ab47b422281806f662e434c7685f3bb98cd0f6eaabc10f8e374f72da311917ff'
} elseif ($BuildId -ge 229) {
    'd00fef5313407a2f994bd170d7a5a002e7fe671559df929179922bc88df25b6e'
} elseif ($BuildId -ge 228) {
    'fc680c9c676fbccc9ccea70d11493f635d17e441a13f44594e0aa0db525b2cab'
} elseif ($BuildId -ge 217) {
    'b3bb08b8f83a3a00227d4ccd4ebf9387f4dc2886434da9f1da8e35241bd6a78e'
} elseif ($BuildId -ge 213) {
    '81cee01f71263ea4d639913a87b6ae465964ea5255f07533686386855e8e395c'
} elseif ($BuildId -ge 211) {
    '57307cfe947cb02806d4d51efd9e2e3e1d95f89adddd52869175e147012f3b6f'
} elseif ($BuildId -ge 207) {
    '2913034e1466f3359fb284277e7440df0b1583f07b49669f49ce99c87b26fa11'
} elseif ($BuildId -ge 206) {
    'daf594ab1bb62405735893c20b88b49558106a5916e60bfaf77a94d3b06218ec'
} elseif ($BuildId -ge 205) {
    '491eda8fea153fc81b67c1868caf912122625df9031686a9b7f40e90f4fbfe86'
} elseif ($BuildId -ge 199) {
    'a6dff5df31a76889922c864c242b72cdebd95436581d80dda636d16e61dd3914'
} elseif ($BuildId -ge 198) {
    '31557cb0d334a42ce8ed910bb95a3a663c6c7ffeb47bfd72166373bf17025cb6'
} elseif ($BuildId -ge 197) {
    'a1fc933371d20c58b0f8153dcc42d65e45385796e8e4c6d7d2924fa64c37f832'
} elseif ($BuildId -ge 193) {
    '056b09ee374a69eb707bc830a42c9f1918c05d1c614d7525f4f8c4f1fe46edbf'
} elseif ($BuildId -ge 192) {
    '88a0b3e0e0aae1176991d4b26bbe15d69ff6ff2c3dc167b1a79fd2d1b38d79aa'
} elseif ($BuildId -ge 180) {
    '3f7c1f7f3154c1479d681dd74a2401a076f23912563415708df5237176cb5628'
} elseif ($BuildId -ge 175) {
    '70141bfde095ae4429ad07a6c44ebf5f1240502d49bd52c778689e305bb22227'
} elseif ($BuildId -ge 171) {
    '2ef3a37ab25cb15c301c8d0da46a9dca3ea35ebb4c65e90960df34449ab80cd7'
} elseif ($BuildId -ge 170) {
    'eadcf7fe2443e2cc058747e5ff484f187341abbb0d741895507e7561413d450d'
} elseif ($BuildId -ge 164) {
    'd86680818ffa62be90351d1cb16a7bd2bf77f02fb38c5e85fdcd8916fbe8f91f'
} elseif ($BuildId -ge 163) {
    '05400c42d8f97d41d318cfb819d2841c8146d57d136bee6148bf6edf134b1585'
} else {
    '84d16f8e901edfd2b43253ca00010eaecaf4986286f205846f34f5ccb612db24'
}
$expectedHotBaselineSettingsBytes = if ($BuildId -ge 274) {
    [long]4806
} elseif ($BuildId -ge 270) {
    [long]4780
} elseif ($BuildId -ge 260) {
    [long]4802
} elseif ($BuildId -ge 242) {
    [long]4803
} elseif ($BuildId -ge 240) {
    [long]4801
} elseif ($BuildId -ge 239) {
    [long]4785
} elseif ($BuildId -ge 235) {
    [long]4767
} elseif ($BuildId -ge 230) {
    [long]4765
} elseif ($BuildId -ge 229) {
    [long]4644
} elseif ($BuildId -ge 228) {
    [long]4607
} elseif ($BuildId -ge 217) {
    [long]4543
} elseif ($BuildId -ge 213) {
    [long]4508
} elseif ($BuildId -ge 211) {
    [long]4490
} elseif ($BuildId -ge 207) {
    [long]4489
} elseif ($BuildId -ge 206) {
    [long]4402
} elseif ($BuildId -ge 205) {
    [long]4374
} elseif ($BuildId -ge 199) {
    [long]4349
} elseif ($BuildId -ge 198) {
    [long]4295
} elseif ($BuildId -ge 197) {
    [long]4269
} elseif ($BuildId -ge 193) {
    [long]4269
} elseif ($BuildId -ge 192) {
    [long]4243
} elseif ($BuildId -ge 180) {
    [long]4098
} elseif ($BuildId -ge 175) {
    [long]4243
} elseif ($BuildId -ge 170) {
    [long]4214
} elseif ($BuildId -ge 164) {
    [long]4215
} else {
    [long]4214
}
$expectedE3UnifiedInputCSha256 =
    '8bd28c4627ca50c25d9e5c2eedaa86dc40311d853d111121a9513d3ae81f5707'
$expectedE3UnifiedInputCxxSha256 =
    'c3438a26f56e05d86198ee74cb3d67b7331fc0a05122e3418daa0befb18560d7'
$expectedE3UnifiedInputSharedSha256 =
    '33dfbd52c7d885c01383a0c5ac54d6244efe42dbaf5640372bf599dcae2643cb'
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
$expectedE3UnattendedArtifactLabels = [ordered]@{
    'bb10browser.collection-mode' = 'unattended-load-only'
    'bb10browser.collection-policy' =
        'general-web-unattended-load-only-v1'
    'bb10browser.promotion-scope' = 'candidate-unattended-only'
    'bb10browser.canonical-promotion-allowed' = 'false'
    'bb10browser.release-candidate-merge-eligible' = 'true'
    'bb10browser.explicit-unattended-promotion-authorized' = 'true'
    'bb10browser.promotion-authorization' = 'explicit-cli-switch'
    'bb10browser.interaction-scope' = 'load-residency-only'
    'bb10browser.operator-interaction-requested' = 'false'
    'bb10browser.manual-attestation-required' = 'false'
    'bb10browser.collector-input-injected' = 'false'
    'bb10browser.physical-user-interaction-observed' = 'not-monitored'
    'bb10browser.navigation-completion-verified' = 'false'
    'bb10browser.local-fixture-synthetic-events' = 'true'
}
$expectedE3UnattendedRows = @(
    $expectedE3UnattendedContracts.GetEnumerator() | ForEach-Object {
        "$($_.Key)=$($_.Value)"
    }
)
$expectedE2VolumeOwner =
    'aae9b61aa0c64afb8d1958c620dd3a66'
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
$expectedE2RepairSourceTreeSha256 =
    '6c178407d476b0ca307832ff0b09c1fbf6c5a4921069a6c93ff1ddf38a523dcb'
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
$expectedE2RepairBuildCheckpointSha256 =
    'd82fc9e558f771033feb2811da846fe97731e26fa7c095cefd55cc326ae1e36e'
$expectedE2RepairManifestSha256 =
    'a9597b85fa5679e4361868a437559a12bbbf9712689ae4c419172cb401d61503'
$expectedE2RepairGateSha256 =
    'ff5e3c33873bd2637137a03b7aad513105255454c06acc44696de6da8a2586c6'
$expectedE2RepairCompleteSha256 =
    '6cbfd889b86fa8dcb79750a1cf84c9b0bd24a44f68a4147730c251b01cbb534d'
$expectedE2RepairInstallHashSha256 =
    'd3daadadf301382edcfbfb41a18ad020207111a66ddd5a85a87dee9831feeb1e'
$expectedE2ParentR3EvidenceSha256 =
    '36b02f0a300bde8f7a727e275b963eb6728db665749b8dfdda35d8b001544c0f'
$expectedE2ParentR3ArchiveEntryCount = '211'
$expectedE2ParentR3ArchiveTreeSha256 =
    '32bd183d2e4e249be042084e94bca27f5b3fe2f7d1b3ed5c9cd471d8c9b90dff'
$expectedE2RepairHashesSha256 =
    'acb88a12c285cc10663c3c4100d42b8926491e2f1365f35198213744be0c58bf'
$expectedE2RepairSourceDeltaSha256 =
    'd9cdceb3fde65241889d58bad0f5bc566c88edd3f04fe294875b807a6c6200d4'
$expectedE2RepairRebuiltOutputsSha256 =
    '925b80cdc8120ad5ab27b3b9b87b613c30bf27bbd44991467c218ae1207f1ac1'
$expectedE2RepairAbiGateSha256 =
    '1450df97acb8b6dd9792e8fefeb837546a06424935be05d6cd62775d183a70f1'
if (($RequireE2PgoGenerate -or $RequireE3PgoUse) -and
        -not $PSBoundParameters.ContainsKey('RequireE1Integrated')) {
    # Preserve the historical E1 default while allowing an explicit PGO stage
    # to become the single active top-level truth without a redundant :$false.
    $RequireE1Integrated = $false
}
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
} elseif (-not [string]::IsNullOrWhiteSpace($PgoSession)) {
    throw 'PgoSession is valid only with -RequireE2PgoGenerate.'
}
if (-not $RequireE2PgoGenerate -and
        $PgoOutputStorage -cne 'shared') {
    throw 'PgoOutputStorage is valid only with -RequireE2PgoGenerate.'
}
$pgoSessionValue = if ($RequireE2PgoGenerate) { $PgoSession } else { 'none' }
$pgoFlavor = $BuildFlavor.ToLowerInvariant()
$pgoProfileFile = if ($RequireE2PgoGenerate) {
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
        (-not $PSBoundParameters.ContainsKey('BuildId') -or
            $BuildId -le 0)) {
    throw 'E2/E3 builds require an explicitly supplied non-zero -BuildId for stage provenance.'
}
if ($RequireE1AppOnlyHotBaseline -and -not $RequireE1Integrated) {
    throw '-RequireE1AppOnlyHotBaseline requires -RequireE1Integrated.'
}
if ($RequireE1Integrated) {
    if ($RequireE1AppOnlyHotBaseline) {
        if (-not $PSBoundParameters.ContainsKey('BuildId') -or
                $BuildId -lt 147) {
            throw 'E1 app-only hot-baseline packages require an explicitly supplied -BuildId 147 or newer.'
        }
    }
    elseif ($BuildId -ne 141) {
        throw 'Historical E1 requires -BuildId 141; BuildId 147 or newer additionally requires -RequireE1AppOnlyHotBaseline.'
    }
}
if ($RequireE2PgoGenerate -and $BuildId -ne 142) {
    throw 'The recovered E2 training package requires -BuildId 142.'
}
if ($RequireE3PgoUse -and $BuildId -lt 143) {
    throw 'The E3 base package starts at BuildId 143; app-only revisions must use BuildId 143 or newer while retaining the pinned E3 engine.'
}
if ($IntermediateE3AppBase -and
        (-not $RequireE3PgoUse -or $BuildId -lt 228 -or
        [string]::IsNullOrWhiteSpace($PinnedAppCommit))) {
    throw 'IntermediateE3AppBase requires E3, build 228 or newer, and a pinned app commit.'
}
$internalAuditSettingsSha256Override =
    if ($IntermediateE3AppBase) {
        $expectedHotBaselineSettingsSha256
    } else {
        ''
    }
$internalAuditSettingsBytesOverride =
    if ($IntermediateE3AppBase) {
        $expectedHotBaselineSettingsBytes
    } else {
        [long]0
    }
$packageAppVersion = if ($RequireE2PgoGenerate) {
    "b$BuildId-e2-pgo-generate-r4"
} elseif ($RequireE3PgoUse) {
    "b$BuildId-e3-pgo-use-r4"
} elseif ($RequireE1Integrated) {
    if ($RequireE1AppOnlyHotBaseline) {
        "b$BuildId-e1-app-only-hot-baseline-r1"
    }
    else {
        'b141-e1-runtime-r1'
    }
} else {
    "b$BuildId-legacy-r1"
}
$runtimeAppVersion = 'b141-e1-runtime-r1'
$foregroundWakeProfile = if ($BuildId -ge 195) {
    'lifecycle-staged-coalesced-media-quiesce-r6'
} else {
    'lifecycle-four-pass-idle-activity-only-r5'
}
$signalShutdownProfile = if ($BuildId -ge 196) {
    'sender-evidence+interruptible-memory+signal-fast-quiesce-r1'
} else {
    'legacy-bounded-quiesce-r0'
}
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
if ([string]::IsNullOrWhiteSpace($ArtifactVolume)) {
    throw 'ArtifactVolume is required (e.g. bb10browser-2444-artifacts-p234-integrated-r1). No default: an omitted argument must never repackage an older engine.'
}
if ([string]::IsNullOrWhiteSpace($DepsVolume)) {
    throw 'DepsVolume is required (e.g. bb10browser-2444-deps-p234-integrated-r1). No default: an omitted argument must never repackage an older dependency set.'
}
$image = 'bb10browser-clang17-qnx:2444-r1'
$expectedContainerImageId =
    'sha256:c7a8fea7c2ab9df8991041e81e188c2f4a36e393cbaf4119a363b3f79744f5ba'
$parentE1ArtifactVolume = $expectedE1AppOnlyArtifactVolume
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
$buildStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$diagnosticProfile = if ($BuildFlavor -eq 'Debug') {
    'debug-opt-in'
} else {
    'release-off'
}
if ([string]::IsNullOrWhiteSpace($OutputBar)) {
    $OutputBar = "BB10Browser44-WPE2444-$buildStamp-$BuildFlavor-Rooted.bar"
}
$safeOutput = ([IO.Path]::GetFileNameWithoutExtension($OutputBar) -replace '[^A-Za-z0-9_.-]', '_')
$safeVolumeSlug = $safeOutput.ToLowerInvariant()
if ([string]::IsNullOrWhiteSpace($RuntimeVolume)) {
    $RuntimeVolume = "bb10browser44-runtime-$safeVolumeSlug"
}
if ([string]::IsNullOrWhiteSpace($ContainerName)) {
    $ContainerName = "bb10browser44-$safeVolumeSlug-assemble"
}
$container = $ContainerName
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$stagingLeaf = ".staging-$safeOutput-$buildStamp"
$staging = Join-Path $root $stagingLeaf
$barPath = Join-Path $root $OutputBar
$packageDescriptor = Join-Path $root ".descriptor-$safeOutput-$buildStamp.xml"
$packageDescriptorName = Split-Path $packageDescriptor -Leaf
if ($packageDescriptorName -notmatch
        '^\.descriptor-[A-Za-z0-9_.-]+\.xml$') {
    throw "Generated package descriptor name is unsafe: $packageDescriptorName"
}
$packageDescriptorEntry = "native/$packageDescriptorName"
$copyStage = Join-Path $env:TEMP "bb10browser44-$safeVolumeSlug-$buildStamp"
$copyArchive = "$copyStage.tar"
$sourceDescriptorText = $null

# Freeze one committed app snapshot for the executable, settings, descriptor,
# and package provenance. PinnedAppCommit permits a reviewed app snapshot to be
# packaged by a newer clean tool HEAD without making the build self-referential.
# A later clean/HEAD check still rejects concurrent packaging-tool changes.
$toolHead = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $toolHead -notmatch '^[0-9a-f]{40}$') {
    throw 'Could not resolve the packaging tool HEAD'
}
$appCommitSpec = if ([string]::IsNullOrWhiteSpace($PinnedAppCommit)) {
    'HEAD^{commit}'
} else {
    if ($PinnedAppCommit -cnotmatch '^[0-9a-f]{40}$') {
        throw 'PinnedAppCommit must be an exact lowercase 40-character commit'
    }
    "$PinnedAppCommit^{commit}"
}
$appCommit = (git -C $root rev-parse $appCommitSpec).Trim()
if ($LASTEXITCODE -ne 0 -or $appCommit -notmatch '^[0-9a-f]{40}$') {
    throw 'Could not resolve a canonical app source commit'
}
$trackedChanges = @(& git -C $root status --porcelain --untracked-files=no)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect app worktree status' }
if ($trackedChanges.Count -gt 0) {
    throw "Tracked app worktree is dirty; commit all inputs before packaging: $($trackedChanges -join '; ')"
}
$initialPinnedHead = (git -C $root rev-parse HEAD).Trim()
if ($LASTEXITCODE -ne 0 -or $initialPinnedHead -cne $toolHead) {
    throw "App HEAD changed during initial provenance pin expected=$toolHead actual=$initialPinnedHead"
}

function Assert-AppSourcePinned {
    $currentHead = (git -C $root rev-parse HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $currentHead -cne $toolHead) {
        throw "App HEAD changed after source archive pin expected=$toolHead actual=$currentHead"
    }
    $currentTrackedChanges =
        @(& git -C $root status --porcelain --untracked-files=no)
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not re-inspect app worktree status'
    }
    if ($currentTrackedChanges.Count -gt 0) {
        throw "Tracked app worktree changed after source archive pin: $($currentTrackedChanges -join '; ')"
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

function Get-RequiredVolumeLabelValue {
    param(
        [Parameter(Mandatory = $true)]
        [object]$Labels,
        [Parameter(Mandatory = $true)]
        [string]$Name,
        [Parameter(Mandatory = $true)]
        [string]$Context
    )

    $property = $Labels.PSObject.Properties[$Name]
    if ($null -eq $property -or
            [string]::IsNullOrWhiteSpace("$($property.Value)")) {
        throw "$Context label is missing or empty: $Name"
    }
    return "$($property.Value)"
}

function Set-ExactSettingsValue {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Path,
        [Parameter(Mandatory = $true)]
        [string]$Key,
        [Parameter(Mandatory = $true)]
        [string]$Value,
        [switch]$AllowInsert
    )

    $lines = [Collections.Generic.List[string]]::new()
    $lines.AddRange([string[]][IO.File]::ReadAllLines($Path))
    $matchingIndexes = @(
        for ($index = 0; $index -lt $lines.Count; $index++) {
            if ($lines[$index] -cmatch (
                    '^' + [regex]::Escape($Key) + '=')) {
                $index
            }
        }
    )
    if ($matchingIndexes.Count -gt 1 -or
            ($matchingIndexes.Count -eq 0 -and -not $AllowInsert)) {
        throw "Settings key is missing or duplicated: $Key"
    }
    $setting = "$Key=$Value"
    if ($matchingIndexes.Count -eq 1) {
        $lines[$matchingIndexes[0]] = $setting
    } else {
        $lines.Add($setting)
    }
    [IO.File]::WriteAllLines(
        $Path, $lines, [Text.UTF8Encoding]::new($false))
}

if (Test-Path $barPath) {
    throw "Output BAR already exists; use a fresh experiment name: $barPath"
}

foreach ($required in @(
    (Join-Path $TlsRuntimeRoot 'lib\gio\modules\libgioopenssl.so'),
    (Join-Path $TlsRuntimeRoot 'lib\libssl.so.1.1'),
    (Join-Path $TlsRuntimeRoot 'lib\libcrypto.so.1.1'),
    (Join-Path $TlsRuntimeRoot 'lib\libintl.so.1'),
    (Join-Path $TlsRuntimeRoot 'cacert.pem'),
    (Join-Path $TlsRuntimeRoot 'SHA256SUMS.txt')
)) {
    if (-not (Test-Path $required)) { throw "Required input not found: $required" }
}

$containerImageIdRows = @(docker image inspect `
    --format '{{.Id}}' $image)
if ($LASTEXITCODE -ne 0 -or $containerImageIdRows.Count -ne 1) {
    throw "Could not resolve one immutable Docker image id for tag=$image"
}
$containerImageId = "$($containerImageIdRows[0])".Trim()
if ($containerImageId -cne $expectedContainerImageId) {
    throw "Docker image id mismatch tag=$image actual=$containerImageId expected=$expectedContainerImageId"
}

$volumeNames = @(docker volume ls --format '{{.Name}}')
if ($artifactVolume -notin $volumeNames) {
    throw "Requested WPE artifact volume is missing: $artifactVolume"
}
if ($DepsVolume -notin $volumeNames) {
    throw "Dependency volume is missing: $DepsVolume"
}
$e3ArtifactVolumeLabels = $null
$e3ArtifactVolumeOwner = 'none'
$e3ArtifactToolArchiveSha256 = 'none'
$e3ArtifactLabelContract = 'none'
if ($RequireE1AppOnlyHotBaseline) {
    if ($ArtifactVolume -cne $expectedE1AppOnlyArtifactVolume -or
            $DepsVolume -cne $expectedE1AppOnlyDepsVolume) {
        throw (
            'E1 app-only hot-baseline requires the exact immutable E1 ' +
            "artifact/dependency volumes: artifact=" +
            "$expectedE1AppOnlyArtifactVolume deps=" +
            $expectedE1AppOnlyDepsVolume
        )
    }
}
elseif ($RequireE2PgoGenerate) {
    if ($ArtifactVolume -cne $expectedE2ArtifactVolume -or
            $DepsVolume -cne $expectedE2DepsVolume) {
        throw (
            'B142 E2 r4 requires the exact repaired artifact/dependency ' +
            "volumes: artifact=$expectedE2ArtifactVolume " +
            "deps=$expectedE2DepsVolume"
        )
    }
    $e2ArtifactVolumeInspection = @(
        docker volume inspect $ArtifactVolume | ConvertFrom-Json
    )
    if ($LASTEXITCODE -ne 0 -or
            $e2ArtifactVolumeInspection.Count -ne 1) {
        throw "Could not inspect exact E2 r4 artifact volume: $ArtifactVolume"
    }
    $expectedE2ArtifactLabels = [ordered]@{
        'bb10browser.allocator-policy' = 'system'
        'bb10browser.clone-mode' = 'copy-parent'
        'bb10browser.image-id' = $expectedContainerImageId
        'bb10browser.immutable' = '1'
        'bb10browser.invocation' = $expectedE2VolumeOwner
        'bb10browser.mimalloc-compile-time' = 'off'
        'bb10browser.parent' =
            'bb10browser-2444-artifacts-e2-pgo-generate-r3'
        'bb10browser.parent-r3-invocation' =
            '1f04df5fc4cf49b8bc1746c790a722bc'
        'bb10browser.profile' =
            'bb10browser-2444-e2-pgo-generate-r4'
        'bb10browser.profile-dump-method' =
            'fixed-network-sigusr2-preterm-ui-term-v2'
        'bb10browser.repair-shell-sha256' =
            $expectedE2RepairShellSha256
        'bb10browser.role' = 'artifacts'
        'bb10browser.run' = 'e2-pgo-generate-r4'
        'bb10browser.scope' = 'wpe2444-integrated-pgo'
        'bb10browser.stage' = 'e2-generate'
        'bb10browser.tool-archive-sha256' =
            $expectedE2RepairToolArchiveSha256
        'bb10browser.tool-bundle-sha256' =
            $expectedE2RepairToolBundleSha256
        'bb10browser.tool-git-head' =
            $expectedE2RepairToolGitHead
        'bb10browser.tool-tree' =
            $expectedE2RepairToolTree
    }
    $e2ArtifactLabelsObject = $e2ArtifactVolumeInspection[0].Labels
    $e2ArtifactLabelProperties = $e2ArtifactLabelsObject.PSObject.Properties
    foreach ($expectedE2ArtifactLabel in
            $expectedE2ArtifactLabels.GetEnumerator()) {
        $actualLabelProperty =
            $e2ArtifactLabelProperties[$expectedE2ArtifactLabel.Key]
        if ($null -eq $actualLabelProperty -or
                "$($actualLabelProperty.Value)" -cne
                    "$($expectedE2ArtifactLabel.Value)") {
            throw (
                'E2 r4 artifact volume label mismatch: ' +
                "$($expectedE2ArtifactLabel.Key)"
            )
        }
    }
} elseif ($RequireE3PgoUse) {
    if ($ArtifactVolume -cne $expectedE3ArtifactVolume -or
            $DepsVolume -cne $expectedE3DepsVolume) {
        throw (
            'B143 E3 requires the exact final artifact/dependency volumes: ' +
            "artifact=$expectedE3ArtifactVolume deps=$expectedE3DepsVolume"
        )
    }
    $e3ArtifactVolumeInspection = @(
        docker volume inspect $ArtifactVolume | ConvertFrom-Json
    )
    if ($LASTEXITCODE -ne 0 -or
            $e3ArtifactVolumeInspection.Count -ne 1) {
        throw "Could not inspect exact E3 r4 artifact volume: $ArtifactVolume"
    }
    $e3ArtifactVolumeLabels = $e3ArtifactVolumeInspection[0].Labels
    $expectedE3StaticArtifactLabels = [ordered]@{
        'bb10browser.scope' = 'wpe2444-integrated-pgo'
        'bb10browser.run' = 'e3-pgo-use-r4'
        'bb10browser.stage' = 'e3-use'
        'bb10browser.profile' =
            'bb10browser-2444-e3-pgo-use-r4'
        'bb10browser.role' = 'artifacts'
        'bb10browser.parent' =
            'bb10browser-2444-artifacts-e1-integrated-r3'
        'bb10browser.clone-mode' = 'fresh-empty'
        'bb10browser.immutable' = '1'
        'bb10browser.image-id' = $expectedContainerImageId
        'bb10browser.parent-e1-git-head' =
            $expectedParentE1GitHead
        'bb10browser.parent-e1-webkit-sha256' =
            $expectedParentE1WebKitSha256
        'bb10browser.parent-e1-build-manifest-sha256' =
            $expectedParentE1BuildManifestSha256
        'bb10browser.parent-e1-artifact-gate-sha256' =
            $expectedParentE1ArtifactGateSha256
        'bb10browser.allocator-policy' = 'system'
        'bb10browser.mimalloc-compile-time' = 'off'
        'bb10browser.profile-policy' = 'general-web-v1'
        'bb10browser.jit-training-policy' = $expectedE3JitPolicy
        'bb10browser.jit-tier' = 'baseline'
        'bb10browser.jit-baseline-threshold' = '1000'
        'bb10browser.jit-dfg' = 'off'
        'bb10browser.jit-concurrent' = 'off'
        'bb10browser.jit-regexp' = 'off'
        'bb10browser.jsc-ram-mb' = '768'
        'bb10browser.ram-http-cache-limit-mb' = '192'
        'bb10browser.memory-resource-cache-mb' = '128'
        'bb10browser.page-cache' = 'on'
        'bb10browser.parent-e2-tool-git-head' =
            $expectedE2RepairToolGitHead
        'bb10browser.parent-e2-tool-tree' =
            $expectedE2RepairToolTree
        'bb10browser.parent-e2-tool-bundle-sha256' =
            $expectedE2RepairToolBundleSha256
        'bb10browser.parent-e2-tool-archive-sha256' =
            $expectedE2RepairToolArchiveSha256
        'bb10browser.parent-e2-repair-shell-sha256' =
            $expectedE2RepairShellSha256
        'bb10browser.parent-e2-staged-webkit-sha256' =
            $expectedE2RepairStagedEngineSha256
        'bb10browser.active-e2-authority' =
            'e2-network-dump-v2-repair-v2'
        'bb10browser.lineage-parent-r3-role' = 'lineage-only'
        'bb10browser.lineage-parent-r3-profile' =
            'bb10browser-2444-e2-pgo-generate-r3'
        'bb10browser.lineage-parent-r3-webkit-sha256' =
            $expectedParentE2PgoGenerateEngineSha256
        'bb10browser.lineage-parent-r3-allocator-sha256' =
            $expectedParentE2AllocatorEvidenceSha256
        'bb10browser.parent-e2-webkit-sha256' =
            $expectedE2RepairEngineSha256
        'bb10browser.parent-e2-source-tree-sha256' =
            $expectedE2RepairSourceTreeSha256
        'bb10browser.parent-e2-build-manifest-sha256' =
            $expectedE2RepairManifestSha256
        'bb10browser.parent-e2-artifact-gate-sha256' =
            $expectedE2RepairGateSha256
        'bb10browser.profile-volume' = $expectedE3ProfileVolume
    }
    foreach ($expectedE3UnattendedArtifactLabel in
            $expectedE3UnattendedArtifactLabels.GetEnumerator()) {
        $expectedE3StaticArtifactLabels[
            $expectedE3UnattendedArtifactLabel.Key
        ] = $expectedE3UnattendedArtifactLabel.Value
    }
    foreach ($expectedE3ArtifactLabel in
            $expectedE3StaticArtifactLabels.GetEnumerator()) {
        if ((Get-RequiredVolumeLabelValue `
                    -Labels $e3ArtifactVolumeLabels `
                    -Name $expectedE3ArtifactLabel.Key `
                    -Context 'E3 artifact volume') -cne
                "$($expectedE3ArtifactLabel.Value)") {
            throw (
                'E3 artifact volume label mismatch: ' +
                $expectedE3ArtifactLabel.Key
            )
        }
    }
    $e3ArtifactVolumeOwner = Get-RequiredVolumeLabelValue `
        -Labels $e3ArtifactVolumeLabels `
        -Name 'bb10browser.invocation' `
        -Context 'E3 artifact volume'
    $e3ArtifactToolArchiveSha256 = Get-RequiredVolumeLabelValue `
        -Labels $e3ArtifactVolumeLabels `
        -Name 'bb10browser.tool-archive-sha256' `
        -Context 'E3 artifact volume'
    if ($e3ArtifactVolumeOwner -cnotmatch '^[0-9a-f]{32}$' -or
            $e3ArtifactToolArchiveSha256 -cnotmatch
                '^[0-9a-f]{64}$') {
        throw 'E3 artifact producer owner/tool-archive labels are malformed'
    }
    $e3ArtifactLabelContract =
        'e3-r4-producer-required-labels-v2'
}
if (($RequireE2PgoGenerate -or $RequireE3PgoUse) -and
        $parentE1ArtifactVolume -notin $volumeNames) {
    throw "Exact parent E1 artifact volume is missing: $parentE1ArtifactVolume"
}

if ($RuntimeVolume -notin $volumeNames) {
    docker volume create $RuntimeVolume | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "Could not create volume: $RuntimeVolume" }
}
$existingRuntime = docker run --rm `
    --mount type=volume,src=$RuntimeVolume,dst=/runtime,readonly `
    $containerImageId find /runtime -mindepth 1 -print -quit
if ($LASTEXITCODE -ne 0) { throw "Could not inspect runtime volume: $RuntimeVolume" }
if ($existingRuntime) { throw "Fresh runtime volume is not empty: $RuntimeVolume" }
if (docker ps -a --format '{{.Names}}' | Select-String -SimpleMatch $container) {
    throw "Unexpected existing container: $container"
}
$requireWebAssemblyValue = if ($RequireWebAssembly) { '1' } else { '0' }
$requireBrotliValue = if ($RequireBrotli) { '1' } else { '0' }
$requireWorkerRuntimeR2Value = if ($RequireWorkerRuntimeR2) { '1' } else { '0' }
$requireScrollPriorityV12Value = if ($RequireScrollPriorityV12) { '1' } else { '0' }
$requireQnxInteractiveQoSV13Value = if ($RequireQnxInteractiveQoSV13) { '1' } else { '0' }
$requireKineticRecoveryV14Value = if ($RequireKineticRecoveryV14) { '1' } else { '0' }
$requireIdleCompositorV15Value = if ($RequireIdleCompositorV15) { '1' } else { '0' }
$requireKineticProgressV16Value = if ($RequireKineticProgressV16) { '1' } else { '0' }
$requireInputPriorityV17Value = if ($RequireInputPriorityV17) { '1' } else { '0' }
$requireMotionIsolationV18Value = if ($RequireMotionIsolationV18) { '1' } else { '0' }
$requireScrollQueueV19Value = if ($RequireScrollQueueV19) { '1' } else { '0' }
$requireInputGateV20Value = if ($RequireInputGateV20) { '1' } else { '0' }
$requireWorkerMicrotaskFairnessV1Value = if ($RequireWorkerMicrotaskFairnessV1) { '1' } else { '0' }
$requireQnxMessagePortDispatchV1Value = if ($RequireQnxMessagePortDispatchV1) { '1' } else { '0' }
$requireQnxShortDigestV1Value = if ($RequireQnxShortDigestV1) { '1' } else { '0' }
$requireQnxFlatShmCacheV1Value = if ($RequireQnxFlatShmCacheV1) { '1' } else { '0' }
$requireJscO3V1Value = if ($RequireJscO3V1) { '1' } else { '0' }
$requireQnxArmJitGateV1Value = if ($RequireQnxArmJitGateV1) { '1' } else { '0' }
$requireQnxLaunchFailureV1Value = if ($RequireQnxLaunchFailureV1) { '1' } else { '0' }
$requireQnxSoftfpJitAbiV1Value = if ($RequireQnxSoftfpJitAbiV1) { '1' } else { '0' }
$requireE1IntegratedValue = if ($RequireE1Integrated) { '1' } else { '0' }
$requireE1AppOnlyHotBaselineValue =
    if ($RequireE1AppOnlyHotBaseline) { '1' } else { '0' }
$requireE2PgoGenerateValue = if ($RequireE2PgoGenerate) { '1' } else { '0' }
$requireE3PgoUseValue = if ($RequireE3PgoUse) { '1' } else { '0' }
$e1AppOnlyRuntimeJitOverlay = 'none'
$e1AppOnlyRuntimeJitPolicy = 'none'
$e1AppOnlyRuntimeJscJit = 'none'
$e1AppOnlyRuntimeJscConcurrentJit = 'none'
$e1AppOnlyRuntimeJscRegexpJit = 'none'
$e1AppOnlyRuntimeJscBaselineThreshold = 'none'
$e1AppOnlyRuntimeJscJitScale = 'none'
$e1AppOnlyRuntimeJscRam = 'none'
$hotBaselineSettingsSha256 = 'none'
$hotBaselineSettingsBytes = 'none'
$e3RuntimeJitOverlay = 'none'
$e3RuntimeJitPolicy = 'none'
$e3RuntimeJscJit = 'none'
$e3RuntimeJscConcurrentJit = 'none'
$e3RuntimeJscRegexpJit = 'none'
$e3RuntimeJscBaselineThreshold = 'none'
$e3RuntimeJscJitScale = 'none'
$e3RuntimeJscRam = 'none'
$pgoParentE1ArtifactRoot = 'none'
$pgoParentE1MountArgs = @()
if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
    $pgoParentE1ArtifactRoot = '/parent-e1-artifacts'
    $pgoParentE1MountArgs = @(
        '--mount',
        "type=volume,src=$parentE1ArtifactVolume,dst=$pgoParentE1ArtifactRoot,readonly"
    )
}

docker create --name $container `
    --env "BB10_BUILD_FLAVOR=$BuildFlavor" `
    --env "BB10_REQUIRE_WASM_LLINT=$requireWebAssemblyValue" `
    --env "BB10_REQUIRE_BROTLI=$requireBrotliValue" `
    --env "BB10_REQUIRE_WORKER_RUNTIME_R2=$requireWorkerRuntimeR2Value" `
    --env "BB10_REQUIRE_SCROLL_PRIORITY_V12=$requireScrollPriorityV12Value" `
    --env "BB10_REQUIRE_QNX_INTERACTIVE_QOS_V13=$requireQnxInteractiveQoSV13Value" `
    --env "BB10_REQUIRE_KINETIC_RECOVERY_V14=$requireKineticRecoveryV14Value" `
    --env "BB10_REQUIRE_IDLE_COMPOSITOR_V15=$requireIdleCompositorV15Value" `
    --env "BB10_REQUIRE_KINETIC_PROGRESS_V16=$requireKineticProgressV16Value" `
    --env "BB10_REQUIRE_INPUT_PRIORITY_V17=$requireInputPriorityV17Value" `
    --env "BB10_REQUIRE_MOTION_ISOLATION_V18=$requireMotionIsolationV18Value" `
    --env "BB10_REQUIRE_SCROLL_QUEUE_V19=$requireScrollQueueV19Value" `
    --env "BB10_REQUIRE_INPUT_GATE_V20=$requireInputGateV20Value" `
    --env "BB10_REQUIRE_WORKER_MICROTASK_FAIRNESS_V1=$requireWorkerMicrotaskFairnessV1Value" `
    --env "BB10_REQUIRE_QNX_MESSAGEPORT_DISPATCH_V1=$requireQnxMessagePortDispatchV1Value" `
    --env "BB10_REQUIRE_QNX_SHORT_DIGEST_V1=$requireQnxShortDigestV1Value" `
    --env "BB10_REQUIRE_QNX_FLAT_SHM_CACHE_V1=$requireQnxFlatShmCacheV1Value" `
    --env "BB10_REQUIRE_JSC_O3_V1=$requireJscO3V1Value" `
    --env "BB10_REQUIRE_QNX_ARM_JIT_GATE_V1=$requireQnxArmJitGateV1Value" `
    --env "BB10_REQUIRE_QNX_LAUNCH_FAILURE_V1=$requireQnxLaunchFailureV1Value" `
    --env "BB10_REQUIRE_QNX_SOFTFP_JIT_ABI_V1=$requireQnxSoftfpJitAbiV1Value" `
    --env "BB10_REQUIRE_E1_INTEGRATED=$requireE1IntegratedValue" `
    --env "BB10_REQUIRE_E2_PGO_GENERATE=$requireE2PgoGenerateValue" `
    --env "BB10_REQUIRE_E3_PGO_USE=$requireE3PgoUseValue" `
    --env "BB10_PGO_PARENT_E1_ARTIFACT_ROOT=$pgoParentE1ArtifactRoot" `
    --mount type=volume,src=bb10browser-2444-toolchain-r1,dst=/toolchain,readonly `
    --mount type=volume,src=$DepsVolume,dst=/deps,readonly `
    --mount type=volume,src=$artifactVolume,dst=/artifacts,readonly `
    @pgoParentE1MountArgs `
    --mount type=volume,src=$RuntimeVolume,dst=/runtime `
    $containerImageId bash -lc "sed -i 's/\r$//' /project/tools/runtime/assemble-runtime.sh && bash /project/tools/runtime/assemble-runtime.sh" | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Could not create runtime assembly container' }

try {
    New-Item -ItemType Directory -Force $copyStage | Out-Null
    & git -C $root archive --format=tar --output=$copyArchive $appCommit
    if ($LASTEXITCODE -ne 0) { throw 'Could not archive tracked app source' }
    & tar -xf $copyArchive -C $copyStage
    if ($LASTEXITCODE -ne 0) { throw 'Could not expand tracked app source archive' }
    $archivedDescriptor = Join-Path $copyStage 'bar-descriptor.xml'
    $archivedSettings = Join-Path $copyStage 'config\settings.conf'
    $archivedAssets = Join-Path $copyStage 'assets'
    $archivedLicenses = Join-Path $copyStage 'licenses'
    $archivedDebugIcon = Join-Path $copyStage 'icon-debug.png'
    $archivedReleaseIcon = Join-Path $copyStage 'icon-release.png'
    $packagedAssetNames = @(
        'content-blocker.json',
        'content-blocker-firstparty.json',
        'naver-telemetry-blocker.json',
        'content-blocker-fallback.json',
        'content-blocker-adguard-manifest.json',
        'input-bridge.js',
        'browser-integration.js',
        'chrome-view.html',
        'pgo-general-core.html',
        'webfont-blocker.json'
    )
    if ($BuildId -ge 262) {
        # B262 keeps the all-page and site-specific document-start payloads
        # separate from the YouTube-only compatibility bundle.
        $packagedAssetNames += @(
            'browser-common.js',
            'browser-site-compat.js'
        )
    }
    $packagedLicenseNames = @(
        'AdGuardFilters-GPL-3.0.txt',
        'List-KR-GPL-3.0.txt'
    )
    $archivedInputs = @(
        $archivedDescriptor,
        $archivedSettings,
        $archivedDebugIcon,
        $archivedReleaseIcon
    )
    $archivedInputs += @($packagedAssetNames | ForEach-Object {
        Join-Path $archivedAssets $_
    })
    $archivedInputs += @($packagedLicenseNames | ForEach-Object {
        Join-Path $archivedLicenses $_
    })
    foreach ($archivedInput in $archivedInputs) {
        if (-not (Test-Path -LiteralPath $archivedInput -PathType Leaf)) {
            throw "Pinned app archive is missing a packaging input: $archivedInput"
        }
    }
    $sourceDescriptorText =
        [IO.File]::ReadAllText($archivedDescriptor)
    docker cp "$copyStage\." "${container}:/project"
    if ($LASTEXITCODE -ne 0) { throw 'docker cp into runtime assembly container failed' }

    $mountTypes = docker inspect --format '{{range .Mounts}}{{println .Type}}{{end}}' $container
    if ($mountTypes | Select-String -SimpleMatch 'bind') {
        throw 'Bind mount detected; refusing to build'
    }

    docker start --attach $container
    if ($LASTEXITCODE -ne 0) { throw 'Runtime assembly failed' }

    if (Test-Path $staging) { Remove-Item -Recurse -Force $staging }
    New-Item -ItemType Directory -Force $staging | Out-Null
    docker cp "${container}:/runtime/." $staging
    if ($LASTEXITCODE -ne 0) { throw 'docker cp from runtime volume failed' }
    New-Item -ItemType Directory -Force `
        (Join-Path $staging 'data') | Out-Null
    New-Item -ItemType Directory -Force `
        (Join-Path $staging 'assets') | Out-Null
    New-Item -ItemType Directory -Force `
        (Join-Path $staging 'licenses') | Out-Null
    $stagedSettings = Join-Path $staging 'data\settings.conf'
    Copy-Item -LiteralPath $archivedSettings `
        -Destination $stagedSettings
    if ($RequireE3PgoUse -or $RequireE1AppOnlyHotBaseline) {
        Set-ExactSettingsValue -Path $stagedSettings `
            -Key 'jsc-jit' -Value 'baseline'
        Set-ExactSettingsValue -Path $stagedSettings `
            -Key 'jsc-concurrent-jit' -Value 'off'
        Set-ExactSettingsValue -Path $stagedSettings `
            -Key 'jsc-regexp-jit' -Value 'off'
        Set-ExactSettingsValue -Path $stagedSettings `
            -Key 'jsc-baseline-threshold' -Value '1000' -AllowInsert
        Set-ExactSettingsValue -Path $stagedSettings `
            -Key 'jsc-jit-scale' -Value '100' -AllowInsert
        Set-ExactSettingsValue -Path $stagedSettings `
            -Key 'jsc-ram' -Value '768'
        if ($BuildId -ge 180) {
            # B180 pins the repository LF bytes exactly. WriteAllLines above
            # intentionally retains the historical Windows CRLF behavior for
            # older BuildIds, then normalize only the new contract generation.
            $normalizedSettings =
                [IO.File]::ReadAllText($stagedSettings)
            $normalizedSettings = $normalizedSettings.Replace(
                "`r`n", "`n").Replace("`r", "`n")
            [IO.File]::WriteAllText(
                $stagedSettings,
                $normalizedSettings,
                [Text.UTF8Encoding]::new($false))
        }
        $hotBaselineSettingsSha256 = (
            Get-FileHash -Algorithm SHA256 -LiteralPath $stagedSettings
        ).Hash.ToLowerInvariant()
        $hotBaselineSettingsBytes = (
            Get-Item -LiteralPath $stagedSettings
        ).Length
        if ($hotBaselineSettingsSha256 -cne
                $expectedHotBaselineSettingsSha256 -or
                $hotBaselineSettingsBytes -ne
                    $expectedHotBaselineSettingsBytes) {
            throw (
                'Staged hot-baseline settings identity mismatch: ' +
                "expected_sha256=$expectedHotBaselineSettingsSha256 " +
                "actual_sha256=$hotBaselineSettingsSha256 " +
                "expected_bytes=$expectedHotBaselineSettingsBytes " +
                "actual_bytes=$hotBaselineSettingsBytes"
            )
        }
    }
    if ($RequireE1AppOnlyHotBaseline) {
        $e1AppOnlyRuntimeJitOverlay =
            'e1-app-only-hot-baseline-v1'
        $e1AppOnlyRuntimeJitPolicy = $expectedE3JitPolicy
        $e1AppOnlyRuntimeJscJit = 'baseline'
        $e1AppOnlyRuntimeJscConcurrentJit = 'off'
        $e1AppOnlyRuntimeJscRegexpJit = 'off'
        $e1AppOnlyRuntimeJscBaselineThreshold = '1000'
        $e1AppOnlyRuntimeJscJitScale = '100'
        $e1AppOnlyRuntimeJscRam = '768'
    }
    if ($RequireE3PgoUse) {
        $e3RuntimeJitOverlay = 'e3-final-hot-baseline-v1'
        $e3RuntimeJitPolicy = $expectedE3JitPolicy
        $e3RuntimeJscJit = 'baseline'
        $e3RuntimeJscConcurrentJit = 'off'
        $e3RuntimeJscRegexpJit = 'off'
        $e3RuntimeJscBaselineThreshold = '1000'
        $e3RuntimeJscJitScale = '100'
        $e3RuntimeJscRam = '768'
    }
    foreach ($assetName in $packagedAssetNames) {
        Copy-Item -LiteralPath (Join-Path $archivedAssets $assetName) `
            -Destination (Join-Path $staging "assets\$assetName")
    }
    if ($BuildId -ge 261) {
        # Windows Git archive/export may apply core.autocrlf to unpinned text
        # attributes. Normalize every active document-start asset so audited
        # byte ranges and the device runtime are host-independent.
        $documentStartAssetNames = if ($BuildId -ge 262) {
            @(
                'browser-common.js',
                'browser-site-compat.js',
                'browser-integration.js'
            )
        } else {
            @('browser-integration.js')
        }
        foreach ($documentStartAssetName in $documentStartAssetNames) {
            $stagedDocumentStartAsset = Join-Path $staging (
                "assets\$documentStartAssetName")
            $documentStartBytesBefore =
                (Get-Item -LiteralPath $stagedDocumentStartAsset).Length
            $documentStartUtf8 = [Text.UTF8Encoding]::new($false, $true)
            $stagedDocumentStartText = $documentStartUtf8.GetString(
                [IO.File]::ReadAllBytes($stagedDocumentStartAsset))
            if ($stagedDocumentStartText.Length -gt 0 -and
                    [int]$stagedDocumentStartText[0] -eq 0xfeff) {
                throw (
                    "B$BuildId document-start asset must not contain a " +
                    "UTF-8 BOM: $documentStartAssetName"
                )
            }
            $stagedDocumentStartText = $stagedDocumentStartText.Replace(
                "`r`n", "`n")
            if ($stagedDocumentStartText.IndexOf(
                    "`r", [StringComparison]::Ordinal) -ge 0) {
                throw (
                    "B$BuildId document-start asset contains an unsupported " +
                    "bare CR: $documentStartAssetName"
                )
            }
            [IO.File]::WriteAllText(
                $stagedDocumentStartAsset,
                $stagedDocumentStartText,
                [Text.UTF8Encoding]::new($false))
            $documentStartBytesAfter =
                (Get-Item -LiteralPath $stagedDocumentStartAsset).Length
            Write-Output (
                "B$($BuildId)_DOCUMENT_START_LF_NORMALIZED " +
                "asset=$documentStartAssetName " +
                "before=$documentStartBytesBefore " +
                "after=$documentStartBytesAfter"
            )
        }
    }
    foreach ($licenseName in $packagedLicenseNames) {
        Copy-Item -LiteralPath (Join-Path $archivedLicenses $licenseName) `
            -Destination (Join-Path $staging "licenses\$licenseName")
    }
    Copy-Item -LiteralPath $archivedDebugIcon `
        -Destination (Join-Path $staging 'icon-debug.png')
    Copy-Item -LiteralPath $archivedReleaseIcon `
        -Destination (Join-Path $staging 'icon-release.png')
}
finally {
    docker rm -f $container | Out-Null
    if (Test-Path $copyStage) { Remove-Item -Recurse -Force $copyStage }
    if (Test-Path $copyArchive) { Remove-Item -Force $copyArchive }
}

New-Item -ItemType Directory -Force (Join-Path $staging 'lib\gio\modules') | Out-Null
New-Item -ItemType Directory -Force (Join-Path $staging 'data') | Out-Null
New-Item -ItemType Directory -Force (Join-Path $staging 'lib\build-provenance') | Out-Null

Copy-Item (Join-Path $TlsRuntimeRoot 'lib\gio\modules\libgioopenssl.so') (Join-Path $staging 'lib\gio\modules')
foreach ($library in @('libssl.so.1.1', 'libcrypto.so.1.1', 'libintl.so.1')) {
    Copy-Item (Join-Path $TlsRuntimeRoot "lib\$library") (Join-Path $staging 'lib')
}
Copy-Item (Join-Path $TlsRuntimeRoot 'cacert.pem') (Join-Path $staging 'lib\cacert.pem')
$tlsManifestPath = Join-Path $TlsRuntimeRoot 'SHA256SUMS.txt'
$tlsManifestHash = (Get-FileHash -Algorithm SHA256 $tlsManifestPath).Hash.ToLowerInvariant()
Copy-Item $tlsManifestPath (Join-Path $staging 'lib\build-provenance\TLS_INPUT_SHA256SUMS.txt')
$activeScrollPointerFile = Join-Path $staging `
    'lib\build-provenance\ACTIVE_SCROLL_PRIORITY_PROFILE.txt'
if (-not (Test-Path $activeScrollPointerFile)) {
    throw 'Required active scroll-priority profile pointer is missing'
}
$activeScrollPointerLines = @(Get-Content $activeScrollPointerFile)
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
$activeScrollManifestFile = Join-Path $staging `
    "lib\build-provenance\$activeScrollManifestName"
$activeScrollSourceHashManifestFile = Join-Path $staging `
    "lib\build-provenance\$activeScrollSourceHashManifestName"
$activeScrollStagedHashManifestFile = Join-Path $staging `
    "lib\build-provenance\$activeScrollStagedHashManifestName"
foreach ($requiredActiveProvenance in @(
    $activeScrollManifestFile,
    $activeScrollSourceHashManifestFile,
    $activeScrollStagedHashManifestFile
)) {
    if (-not (Test-Path $requiredActiveProvenance)) {
        throw "Required active scroll-priority provenance is missing: $requiredActiveProvenance"
    }
}
$activeScrollManifestText = [IO.File]::ReadAllText($activeScrollManifestFile)
if ($activeScrollManifestText -notmatch
        "(?m)^profile=$([regex]::Escape($activeScrollProfile))\s*$") {
    throw 'Active scroll-priority build manifest profile is invalid'
}
$activeScrollHashLines = @(Get-Content $activeScrollSourceHashManifestFile)
$activeScrollInvalidHashLines = @($activeScrollHashLines | Where-Object {
    $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
})
if ($activeScrollInvalidHashLines.Count -gt 0) {
    throw 'Active scroll-priority SHA256 manifest is malformed'
}
if ($activeScrollVersion -eq '11') {
    if ($activeScrollHashLines.Count -lt 7 -or
            $activeScrollManifestText -notmatch
                '(?m)^motion_source=eligible-scrolling-thread-overlay-timestamp\s*$') {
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
        if (-not (Test-Path (Join-Path $staging `
                    "lib\build-provenance\$v11LineageName"))) {
            throw "V12 package is missing inherited V11 lineage: $v11LineageName"
        }
    }
    if (Test-Path (Join-Path $staging `
                'lib\build-provenance\scroll-priority-v11-staged-sha256.txt')) {
        throw 'V12 package must not create or inherit a V11 staged DSO hash'
    }
}
$activeScrollEngineHashLines = @($activeScrollHashLines | Where-Object {
    $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
})
if ($activeScrollEngineHashLines.Count -ne 1) {
    throw 'Active scroll-priority SHA256 manifest must identify exactly one source engine DSO'
}
$activeScrollSourceEngineSha256 = `
    ([regex]::Match($activeScrollEngineHashLines[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
$activeScrollManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 $activeScrollManifestFile).Hash.ToLowerInvariant()
$activeScrollSourceHashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 `
        $activeScrollSourceHashManifestFile).Hash.ToLowerInvariant()
$activeScrollStagedHashLines = @(Get-Content $activeScrollStagedHashManifestFile)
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
$activeScrollStagedEngineSha256 = `
    $activeScrollStagedHashMatch.Groups[1].Value.ToLowerInvariant()
$actualStagedEngineSha256 = (Get-FileHash -Algorithm SHA256 `
    (Join-Path $staging 'lib\libWPEWebKit-2.0.so.1')).Hash.ToLowerInvariant()
if ($actualStagedEngineSha256 -cne $activeScrollStagedEngineSha256) {
    throw "Staged WebKit SHA256 mismatch: actual=$actualStagedEngineSha256 recorded=$activeScrollStagedEngineSha256"
}
$activeScrollStagedHashManifestSha256 = `
    (Get-FileHash -Algorithm SHA256 `
        $activeScrollStagedHashManifestFile).Hash.ToLowerInvariant()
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
        throw 'QNX interactive QoS V13 evidence requires the explicit build switch'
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
        throw 'Kinetic recovery V14 evidence requires the explicit build switch'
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
        throw 'V15, V14 and active scroll provenance identify different engine DSOs'
    }
    $idleCompositorV15ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $idleCompositorV15Manifest).Hash.ToLowerInvariant()
    $idleCompositorV15HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $idleCompositorV15Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $idleCompositorV15Manifest) -or
            (Test-Path $idleCompositorV15Hash)) {
        throw 'Idle compositor V15 evidence requires the explicit build switch'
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
        throw 'V16, V15 and active scroll provenance identify different engine DSOs'
    }
    $kineticProgressV16ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $kineticProgressV16Manifest).Hash.ToLowerInvariant()
    $kineticProgressV16HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $kineticProgressV16Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $kineticProgressV16Manifest) -or
            (Test-Path $kineticProgressV16Hash)) {
        throw 'Kinetic progress V16 evidence requires the explicit build switch'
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
        throw 'V17, V16 and active scroll provenance identify different engine DSOs'
    }
    $inputPriorityV17ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputPriorityV17Manifest).Hash.ToLowerInvariant()
    $inputPriorityV17HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputPriorityV17Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $inputPriorityV17Manifest) -or
            (Test-Path $inputPriorityV17Hash)) {
        throw 'Input priority V17 evidence requires the explicit build switch'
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
        throw 'V18, V17 and active scroll provenance identify different engine DSOs'
    }
    $motionIsolationV18ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $motionIsolationV18Manifest).Hash.ToLowerInvariant()
    $motionIsolationV18HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $motionIsolationV18Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $motionIsolationV18Manifest) -or
            (Test-Path $motionIsolationV18Hash)) {
        throw 'Motion isolation V18 evidence requires the explicit build switch'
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
        throw 'V19, V18 and active scroll provenance identify different engine DSOs'
    }
    $scrollQueueV19ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $scrollQueueV19Manifest).Hash.ToLowerInvariant()
    $scrollQueueV19HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $scrollQueueV19Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $scrollQueueV19Manifest) -or
            (Test-Path $scrollQueueV19Hash)) {
        throw 'Scroll queue V19 evidence requires the explicit build switch'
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
        throw 'V20, V19 and active scroll provenance identify different engine DSOs'
    }
    $inputGateV20ManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputGateV20Manifest).Hash.ToLowerInvariant()
    $inputGateV20HashSha256 = (Get-FileHash -Algorithm SHA256 `
        $inputGateV20Hash).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $inputGateV20Manifest) -or
            (Test-Path $inputGateV20Hash)) {
        throw 'Input gate V20 evidence requires the explicit build switch'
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
    # This row identifies the unstripped artifact and is checked against that
    # DSO by assemble-runtime.sh. The BAR carries a stripped DSO, whose own
    # runtime hash and mode-appropriate Worker witness are audited below.
    $workerMicrotaskFairnessV1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $workerMicrotaskFairnessV1Manifest
    ).Hash.ToLowerInvariant()
    $workerMicrotaskFairnessV1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $workerMicrotaskFairnessV1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $workerMicrotaskFairnessV1Manifest) -or
            (Test-Path $workerMicrotaskFairnessV1Hash)) {
        throw 'Worker microtask fairness V1 evidence requires the explicit build switch'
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
        throw 'QNX MessagePort dispatch V1 evidence requires the explicit build switch'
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
        throw 'QNX short-digest V1 evidence requires the explicit build switch'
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
        throw 'QNX flat-shm cache V1 evidence requires the explicit build switch'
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
$pgoImmediateLineageExpectedEngineSha256 =
    if ($RequireE2PgoGenerate) {
        $expectedParentE2PgoGenerateEngineSha256
    } else {
        'none'
    }
$jscO3V1ManifestName =
    "${pgoImmediateLineagePrefix}JSC_O3_V1_BUILD_MANIFEST.txt"
$jscO3V1HashName =
    "${pgoImmediateLineagePrefix}jsc-o3-v1-sha256.txt"
$jscO3V1Manifest = Join-Path $staging `
    "lib\build-provenance\$jscO3V1ManifestName"
$jscO3V1Hash = Join-Path $staging `
    "lib\build-provenance\$jscO3V1HashName"
if ($RequireJscO3V1) {
    foreach ($requiredJscO3Evidence in @(
        $jscO3V1Manifest,
        $jscO3V1Hash
    )) {
        if (-not (Test-Path $requiredJscO3Evidence)) {
            throw "Required JSC O3 V1 evidence is missing: $requiredJscO3Evidence"
        }
    }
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
            $jscO3V1EngineSha256 -cne
                $pgoImmediateLineageExpectedEngineSha256) {
        throw 'Nested parent-r3 JSC O3 lineage identifies a non-parent engine'
    }
    $jscO3V1ManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $jscO3V1Manifest
    ).Hash.ToLowerInvariant()
    $jscO3V1HashSha256 = (
        Get-FileHash -Algorithm SHA256 $jscO3V1Hash
    ).Hash.ToLowerInvariant()
} else {
    if ((Test-Path $jscO3V1Manifest) -or (Test-Path $jscO3V1Hash)) {
        throw 'JSC O3 V1 evidence requires the explicit build switch'
    }
    $jscO3V1EngineSha256 = ''
    $jscO3V1ManifestSha256 = ''
    $jscO3V1HashSha256 = ''
}
$qnxSoftfpJitV1ManifestName =
    "${pgoImmediateLineagePrefix}QNX_SOFTFP_JIT_ABI_V1_BUILD_MANIFEST.txt"
$qnxSoftfpJitV1HashName =
    "${pgoImmediateLineagePrefix}qnx-softfp-jit-abi-v1-sha256.txt"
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
                $pgoImmediateLineageExpectedEngineSha256) {
        throw 'Nested parent-r3 softfp JIT lineage identifies a non-parent engine'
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
        throw 'QNX softfp JIT ABI V1 evidence requires the explicit build switch'
    }
    $qnxSoftfpJitV1EngineSha256 = ''
    $qnxSoftfpJitV1ManifestSha256 = ''
    $qnxSoftfpJitV1HashSha256 = ''
}
$qnxArmJitGateV1ManifestName =
    "${pgoImmediateLineagePrefix}QNX_ARM_JIT_GATE_V1_BUILD_MANIFEST.txt"
$qnxArmJitGateV1HashName =
    "${pgoImmediateLineagePrefix}qnx-arm-jit-gate-v1-sha256.txt"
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
                $pgoImmediateLineageExpectedEngineSha256) {
        throw 'Nested parent-r3 ARM JIT lineage identifies a non-parent engine'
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
        throw 'QNX ARM JIT gate V1 evidence requires the explicit build switch'
    }
    $qnxArmJitGateV1EngineSha256 = ''
    $qnxArmJitGateV1ManifestSha256 = ''
    $qnxArmJitGateV1HashSha256 = ''
}
$qnxLaunchFailureV1ManifestName =
    "${pgoImmediateLineagePrefix}QNX_LAUNCH_FAILURE_V1_BUILD_MANIFEST.txt"
$qnxLaunchFailureV1HashName =
    "${pgoImmediateLineagePrefix}qnx-launch-failure-v1-sha256.txt"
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
                $pgoImmediateLineageExpectedEngineSha256) {
        throw 'Nested parent-r3 launch-failure lineage identifies a non-parent engine'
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
        throw 'QNX launch-failure V1 evidence requires the explicit build switch'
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
    }
    if (Test-Path (Join-Path $staging `
            "lib\build-provenance\$pgoAllocatorEvidenceName")) {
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

    $e1ComponentGateSets = @(
        [pscustomobject]@{
            Name = 'QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt'
            Gates = @(
                'source_prerequisites=qnx-worker-microtask-v1+qnx-messageport-v1',
                'worker_microtask_budget=self-replenishing-chain-env-0-128-256-512-default-0',
                'messageport_handler_coalescing=default-off-env-1-opt-in'
            )
        },
        [pscustomobject]@{
            Name = 'QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt'
            Gates = @(
                'runtime_default=all-performance-policies-off',
                'style_cache_entries=default-1024-range-1024..4096',
                'selector_cache_entries=default-512-range-512..2048'
            )
        },
        [pscustomobject]@{
            Name = 'KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt'
            Gates = @(
                'runtime_default=off',
                'state_header_forwarding=wtf-public-headers-verified',
                'forwarding_header_sync=content-verified-copy-if-different-before-build',
                'wtf_state_header_forwarding=match-source',
                'nicosia_scene_private_header_forwarding=match-source',
                'forwarding_header_timestamp_dependency=not-trusted',
                'state_contract=separate-fixed-384-byte-k1-kc1-ka1',
                'state_slots=input-offset-0-commit-offset-128-ack-offset-256-128-bytes-each',
                'event_attribution=newest-only-wall-age-to-monotonic-default-32ms-match'
            )
        },
        [pscustomobject]@{
            Name = 'WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt'
            Gates = @(
                'runtime_default=off',
                'payload=url-dom-text-script-source-none'
            )
        },
        [pscustomobject]@{
            Name = 'WEBPROCESS_MIMALLOC_E1_BUILD_MANIFEST.txt'
            Gates = @(
                'runtime_default=system',
                'initialization_mode=explicit-lazy',
                'interposition=none',
                'ld_preload=forbidden'
            )
        },
        [pscustomobject]@{
            Name = 'QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt'
            Gates = @(
                'parent=e1-worker-dom-keyboard-telemetry-mimalloc-integrated',
                'runtime_default=diagnostics-off',
                'error_and_crash_reporting=retained'
            )
        }
    )
    foreach ($e1ComponentGateSet in $e1ComponentGateSets) {
        $e1ComponentManifestPath = Join-Path $staging `
            "lib\build-provenance\$($e1ComponentGateSet.Name)"
        $e1ComponentManifestText = `
            [IO.File]::ReadAllText($e1ComponentManifestPath)
        foreach ($e1ComponentGate in $e1ComponentGateSet.Gates) {
            if ($e1ComponentManifestText -notmatch
                    "(?m)^$([regex]::Escape($e1ComponentGate))\s*$") {
                throw "Required E1 component gate is missing: $($e1ComponentGateSet.Name): $e1ComponentGate"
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
        if (Test-Path (Join-Path $staging `
                    "lib\build-provenance\$e1EvidenceName")) {
            throw 'E1 integrated evidence requires the explicit build switch'
        }
    }
    if (-not ($RequireE2PgoGenerate -or $RequireE3PgoUse) -and
            (Test-Path (Join-Path $staging `
                "lib\build-provenance\$pgoAllocatorEvidenceName"))) {
        throw 'PGO system allocator evidence requires an explicit PGO build'
    }
    $e1CandidateSha256 = ''
    $e1LibraryEngineSha256 = ''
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
$pgoShippedElfCount = 'none'
$pgoValidatedElfCount = 'none'
$pgoSourceEngineSha256 = 'none'
$pgoStagedEngineSha256 = 'none'
$pgoAllocatorEvidenceSha256 = 'none'
$pgoAllocatorPolicy = 'none'
$pgoAllocatorEvidenceRecordedName = 'none'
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
$pgoActiveAuthority = 'none'
$pgoAllocatorEvidenceRole = 'none'
$e2RepairCompleteName = 'none'
$e2RepairCompleteSha256 = 'none'
$e2RepairProfile = 'none'
$e2RepairSourceTreeSha256 = 'none'
$e2RepairBuildCheckpointSha256 = 'none'
$e2RepairActiveEngineSha256 = 'none'
$e2RepairActiveWebProcessSha256 = 'none'
$e2RepairActiveNetworkProcessSha256 = 'none'
$e2RepairActiveInjectedBundleSha256 = 'none'
$e2RepairParentR3EvidenceIndexName = 'none'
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
$integratedTopEvidenceNames = @(
    'E1_INTEGRATED_BUILD_MANIFEST.txt',
    'E1_INTEGRATED_ARTIFACT_GATE.txt',
    'e1-integrated-library-sha256.txt',
    'E2_PGO_GENERATE_BUILD_MANIFEST.txt',
    'E2_PGO_GENERATE_ARTIFACT_GATE.txt',
    'E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt',
    'e2-pgo-generate-library-sha256.txt',
    'e2-pgo-generate-tools-sha256.txt',
    'E3_PGO_USE_BUILD_MANIFEST.txt',
    'E3_PGO_USE_ARTIFACT_GATE.txt',
    'E3_PGO_USE_COMPLETE.txt',
    'PGO_STAGE_REBUILD_STATE.txt',
    'e3-pgo-use-library-sha256.txt',
    'e3-pgo-use-tools-sha256.txt'
)
if (-not $RequireE2PgoGenerate -and
        (Test-Path $e2PostbuildFinalizationManifest)) {
    throw 'E2 postbuild finalization evidence is valid only in E2'
}
if ($RequireE2PgoGenerate) {
    $pgoActiveAuthority = 'e2-network-dump-v2-repair-v2'
    $pgoStageManifestName =
        'E2_PGO_NETWORK_DUMP_V2_REPAIR_MANIFEST.txt'
    $pgoStageArtifactGateName =
        'E2_PGO_NETWORK_DUMP_V2_REPAIR_GATE.txt'
    $pgoStageLibraryHashName =
        'E2_PGO_NETWORK_DUMP_V2_REPAIR_INSTALL_SHA256.txt'
    $pgoStageStagedHashName = 'e2-pgo-generate-staged-sha256.txt'
    $pgoStageToolsHashName = 'none'
    $e2RepairCompleteName =
        'E2_PGO_NETWORK_DUMP_V2_REPAIR_COMPLETE.txt'
    $e2RepairBuildCheckpointName =
        'E2_PGO_NETWORK_DUMP_V2_REPAIR_BUILD_CHECKPOINT.txt'
    $e2RepairParentR3EvidenceIndexName =
        'parent-r3/PARENT_R3_EVIDENCE_SHA256.txt'
    $e2RepairProfile = 'bb10browser-2444-e2-pgo-generate-r4'
    $e2ParentR3EvidenceRole = 'lineage-only'
    $e2ParentR3Profile = 'bb10browser-2444-e2-pgo-generate-r3'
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
    $e2ParentR3ComponentHashPolicy = 'match-parent-engine'
    $pgoAllocatorEvidenceRole = 'parent-r3-lineage-only'
    $pgoAllocatorEvidenceRecordedName =
        'parent-r3/PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
    $pgoAllocatorPolicy = 'system'

    $e2ProvenanceRoot = Join-Path $staging 'lib\build-provenance'
    $pgoStageManifest = Join-Path $e2ProvenanceRoot `
        $pgoStageManifestName
    $pgoStageArtifactGate = Join-Path $e2ProvenanceRoot `
        $pgoStageArtifactGateName
    $pgoStageLibraryHash = Join-Path $e2ProvenanceRoot `
        $pgoStageLibraryHashName
    $pgoStageStagedHash = Join-Path $e2ProvenanceRoot `
        $pgoStageStagedHashName
    $e2RepairComplete = Join-Path $e2ProvenanceRoot `
        $e2RepairCompleteName
    $e2RepairBuildCheckpoint = Join-Path $e2ProvenanceRoot `
        $e2RepairBuildCheckpointName
    $e2ParentR3Root = Join-Path $e2ProvenanceRoot 'parent-r3'
    $e2RepairParentR3EvidenceIndex = Join-Path $e2ProvenanceRoot `
        $e2RepairParentR3EvidenceIndexName
    $e2RepairRequiredEvidence = @(
        $pgoStageManifest,
        $pgoStageArtifactGate,
        $pgoStageLibraryHash,
        $pgoStageStagedHash,
        $e2RepairComplete,
        $e2RepairBuildCheckpoint,
        $e2RepairParentR3EvidenceIndex
    )
    foreach ($e2RepairEvidence in $e2RepairRequiredEvidence) {
        if (-not (Test-Path -LiteralPath $e2RepairEvidence -PathType Leaf) -or
                (Get-Item -LiteralPath $e2RepairEvidence).Length -le 0) {
            throw "Required E2 r4 repair evidence is missing: $e2RepairEvidence"
        }
    }
    foreach ($forbiddenFlatParentR3Evidence in @(
        'E2_PGO_GENERATE_BUILD_MANIFEST.txt',
        'E2_PGO_GENERATE_ARTIFACT_GATE.txt',
        'E2_PGO_GENERATE_COMPLETE.txt',
        'E2_PGO_POSTBUILD_FINALIZATION_MANIFEST.txt',
        'e2-pgo-generate-library-sha256.txt',
        'e2-pgo-generate-tools-sha256.txt',
        'PGO_SYSTEM_ALLOCATOR_EVIDENCE.txt'
    ) + $e1ComponentEvidenceNames) {
        if (Test-Path -LiteralPath (Join-Path $e2ProvenanceRoot `
                    $forbiddenFlatParentR3Evidence)) {
            throw (
                'E2 r3 lineage evidence must be nested under parent-r3: ' +
                $forbiddenFlatParentR3Evidence
            )
        }
    }

    $pgoStageManifestText = [IO.File]::ReadAllText($pgoStageManifest)
    $pgoStageArtifactGateText =
        [IO.File]::ReadAllText($pgoStageArtifactGate)
    $e2RepairCompleteText = [IO.File]::ReadAllText($e2RepairComplete)
    foreach ($e2RepairManifestGate in @(
        'schema=wpe2444-e2-network-dump-v2-repair-manifest-v2',
        "profile=$e2RepairProfile",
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
    )) {
        $e2RepairManifestParts = $e2RepairManifestGate.Split('=', 2)
        if ((Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field $e2RepairManifestParts[0] `
                    -Context 'E2 r4 repair manifest') -cne
                $e2RepairManifestParts[1]) {
            throw "E2 r4 repair manifest mismatch: $($e2RepairManifestParts[0])"
        }
    }
    foreach ($e2RepairGateContract in @(
        'schema=wpe2444-e2-network-dump-v2-repair-artifact-gate-v2',
        "profile=$e2RepairProfile",
        'stage=e2-generate',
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
    )) {
        $e2RepairGateParts = $e2RepairGateContract.Split('=', 2)
        if ((Get-ExactManifestValue -Text $pgoStageArtifactGateText `
                    -Field $e2RepairGateParts[0] `
                    -Context 'E2 r4 repair artifact gate') -cne
                $e2RepairGateParts[1]) {
            throw "E2 r4 repair artifact gate mismatch: $($e2RepairGateParts[0])"
        }
    }
    foreach ($e2RepairCompleteContract in @(
        'schema=wpe2444-e2-network-dump-v2-repair-complete-v2',
        "profile=$e2RepairProfile",
        'stage=e2-generate',
        'canonical_parent_r3_evidence=byte-exact-preserved',
        'canonical_parent_r3_location=parent-r3',
        'canonical_parent_r3_component_hashes=lineage-only',
        'active_repair_is_old_e2_canonical=0',
        'authoritative_repair_output=artifact-install',
        'status=pass'
    )) {
        $e2RepairCompleteParts = $e2RepairCompleteContract.Split('=', 2)
        if ((Get-ExactManifestValue -Text $e2RepairCompleteText `
                    -Field $e2RepairCompleteParts[0] `
                    -Context 'E2 r4 repair complete') -cne
                $e2RepairCompleteParts[1]) {
            throw "E2 r4 repair complete mismatch: $($e2RepairCompleteParts[0])"
        }
    }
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
        Get-FileHash -Algorithm SHA256 $e2RepairBuildCheckpoint
    ).Hash.ToLowerInvariant()
    $pgoStageLibraryHashSha256 = (
        Get-FileHash -Algorithm SHA256 $pgoStageLibraryHash
    ).Hash.ToLowerInvariant()
    $e2RepairParentR3EvidenceIndexSha256 = (
        Get-FileHash -Algorithm SHA256 $e2RepairParentR3EvidenceIndex
    ).Hash.ToLowerInvariant()
    if ($pgoStageManifestSha256 -cne $expectedE2RepairManifestSha256 -or
            $pgoStageArtifactGateSha256 -cne
                $expectedE2RepairGateSha256 -or
            $e2RepairCompleteSha256 -cne
                $expectedE2RepairCompleteSha256 -or
            $e2RepairBuildCheckpointSha256 -cne
                $expectedE2RepairBuildCheckpointSha256 -or
            $pgoStageLibraryHashSha256 -cne
                $expectedE2RepairInstallHashSha256 -or
            $e2RepairParentR3EvidenceIndexSha256 -cne
                $expectedE2ParentR3EvidenceSha256) {
        throw 'B142 requires the exact finalized E2 r4 repair evidence set'
    }
    if ((Get-ExactManifestValue -Text $pgoStageArtifactGateText `
                -Field 'repair_manifest_sha256' `
                -Context 'E2 r4 repair artifact gate') -cne
            $pgoStageManifestSha256 -or
            (Get-ExactManifestValue -Text $e2RepairCompleteText `
                -Field 'repair_manifest_sha256' `
                -Context 'E2 r4 repair complete') -cne
            $pgoStageManifestSha256 -or
            (Get-ExactManifestValue -Text $e2RepairCompleteText `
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
        'active_engine_sha256' = $expectedE2RepairEngineSha256
        'active_web_process_sha256' =
            $expectedE2RepairWebProcessSha256
        'active_network_process_sha256' =
            $expectedE2RepairNetworkProcessSha256
        'active_injected_bundle_sha256' =
            $expectedE2RepairInjectedBundleSha256
        'engine_sha256' = $expectedE2RepairEngineSha256
        'web_process_sha256' = $expectedE2RepairWebProcessSha256
        'network_process_sha256' =
            $expectedE2RepairNetworkProcessSha256
        'injected_bundle_sha256' =
            $expectedE2RepairInjectedBundleSha256
        'source_tree_sha256' = $expectedE2RepairSourceTreeSha256
        'build_checkpoint_sha256' =
            $expectedE2RepairBuildCheckpointSha256
        'install_hash_manifest_sha256' =
            $expectedE2RepairInstallHashSha256
        'repair_hashes_sha256' = $expectedE2RepairHashesSha256
        'repair_source_delta_sha256' =
            $expectedE2RepairSourceDeltaSha256
        'repair_rebuilt_outputs_sha256' =
            $expectedE2RepairRebuiltOutputsSha256
        'repair_abi_gate_sha256' = $expectedE2RepairAbiGateSha256
        'parent_r3_evidence_sha256' =
            $expectedE2ParentR3EvidenceSha256
        'parent_r3_archive_entry_count' =
            $expectedE2ParentR3ArchiveEntryCount
        'parent_r3_archive_tree_sha256' =
            $expectedE2ParentR3ArchiveTreeSha256
        'parent_profile' = 'bb10browser-2444-e2-pgo-generate-r3'
        'parent_e1_git_head' = $expectedParentE1GitHead
        'parent_e1_webkit_sha256' = $expectedParentE1WebKitSha256
        'parent_e1_build_manifest_sha256' =
            $expectedParentE1BuildManifestSha256
        'parent_e1_artifact_gate_sha256' =
            $expectedParentE1ArtifactGateSha256
        'parent_engine_sha256' =
            $expectedParentE2PgoGenerateEngineSha256
        'parent_web_process_sha256' =
            $expectedParentE2WebProcessSha256
        'parent_network_process_sha256' =
            $expectedParentE2NetworkProcessSha256
        'parent_build_manifest_sha256' =
            $expectedParentE2PgoGenerateManifestSha256
        'parent_artifact_gate_sha256' =
            $expectedParentE2PgoGenerateArtifactGateSha256
        'parent_complete_sha256' = $expectedParentE2CompleteSha256
    }
    foreach ($e2RepairExpectedCrossField in
            $e2RepairExpectedCrossFields.GetEnumerator()) {
        foreach ($e2RepairEvidenceText in $e2RepairCrossEvidence) {
            if ((Get-ExactManifestValue -Text $e2RepairEvidenceText `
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
    if ((Get-ExactManifestValue -Text $pgoStageArtifactGateText `
                -Field 'candidate_sha256' `
                -Context 'E2 r4 repair artifact gate') -cne
            $expectedE2RepairEngineSha256) {
        throw 'E2 r4 repair gate candidate is not the active repaired engine'
    }

    $e2RepairToolGitHead = Get-ExactManifestValue `
        -Text $pgoStageManifestText -Field 'repair_tool_git_head' `
        -Context 'E2 r4 repair manifest'
    $e2RepairToolTree = Get-ExactManifestValue `
        -Text $pgoStageManifestText -Field 'repair_tool_tree' `
        -Context 'E2 r4 repair manifest'
    $e2RepairToolBundleSha256 = Get-ExactManifestValue `
        -Text $pgoStageManifestText -Field 'repair_tool_bundle_sha256' `
        -Context 'E2 r4 repair manifest'
    $e2RepairToolArchiveSha256 = Get-ExactManifestValue `
        -Text $pgoStageManifestText -Field 'repair_tool_archive_sha256' `
        -Context 'E2 r4 repair manifest'
    if ($e2RepairToolGitHead -cne $expectedE2RepairToolGitHead -or
            $e2RepairToolTree -cne $expectedE2RepairToolTree -or
            $e2RepairToolBundleSha256 -cne
                $expectedE2RepairToolBundleSha256 -or
            $e2RepairToolArchiveSha256 -cne
                $expectedE2RepairToolArchiveSha256) {
        throw 'E2 r4 repair tool identity does not match the pinned producer'
    }
    $e2RepairVolumeOwner = $expectedE2VolumeOwner
    $e2ParentR3VolumeOwner = '1f04df5fc4cf49b8bc1746c790a722bc'
    $e2RepairShellSha256 = $expectedE2RepairShellSha256
    $e2RepairSourceTreeSha256 = $expectedE2RepairSourceTreeSha256
    $e2RepairActiveEngineSha256 = $expectedE2RepairEngineSha256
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
    $pgoSourceEngineSha256 = $e2RepairActiveEngineSha256
    $pgoProfileRuntimeSha256 = Get-ExactManifestValue `
        -Text $pgoStageManifestText -Field 'profile_runtime_sha256' `
        -Context 'E2 r4 repair manifest'
    if ($pgoProfileRuntimeSha256 -cnotmatch '^[0-9a-f]{64}$') {
        throw 'E2 r4 profile runtime SHA256 is malformed'
    }

    $e2InstallHashLines = @(Get-Content $pgoStageLibraryHash)
    $e2InstallHashInvalidLines = @($e2InstallHashLines |
        Where-Object {
            $_ -notmatch '^[0-9a-fA-F]{64}\s+\S+\s*$'
        })
    if ($e2InstallHashInvalidLines.Count -gt 0) {
        throw 'E2 r4 repair install SHA256 manifest is malformed'
    }
    $e2InstallArtifacts = @(
        [pscustomobject]@{
            Name = 'engine'
            Pattern = 'lib/libWPEWebKit-2\.0\.so\.1\.3\.5$'
            Expected = $e2RepairActiveEngineSha256
            Staged = $null
        },
        [pscustomobject]@{
            Name = 'web process'
            Pattern = 'libexec/wpe-webkit-2\.0/WPEWebProcess$'
            Expected = $e2RepairActiveWebProcessSha256
            Staged = Join-Path $staging `
                'libexec\wpe-webkit-2.0\WPEWebProcess.bin'
        },
        [pscustomobject]@{
            Name = 'network process'
            Pattern = 'libexec/wpe-webkit-2\.0/WPENetworkProcess$'
            Expected = $e2RepairActiveNetworkProcessSha256
            Staged = Join-Path $staging `
                'libexec\wpe-webkit-2.0\WPENetworkProcess.bin'
        },
        [pscustomobject]@{
            Name = 'injected bundle'
            Pattern =
                'lib/wpe-webkit-2\.0/injected-bundle/libWPEInjectedBundle\.so$'
            Expected = $e2RepairActiveInjectedBundleSha256
            Staged = Join-Path $staging `
                'lib\wpe-webkit-2.0\injected-bundle\libWPEInjectedBundle.so'
        }
    )
    foreach ($e2InstallArtifact in $e2InstallArtifacts) {
        $e2InstallArtifactRows = @($e2InstallHashLines |
            Where-Object {
                $_ -match (
                    '^([0-9a-fA-F]{64})\s+\S*' +
                    $e2InstallArtifact.Pattern + '\s*$'
                )
            })
        if ($e2InstallArtifactRows.Count -ne 1) {
            throw (
                'E2 r4 repair install manifest must identify one ' +
                $e2InstallArtifact.Name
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
            $e2ActualStagedArtifactSha256 = (
                Get-FileHash -Algorithm SHA256 `
                    $e2InstallArtifact.Staged
            ).Hash.ToLowerInvariant()
            if ($e2ActualStagedArtifactSha256 -cne
                    $e2InstallArtifact.Expected) {
                throw (
                    'E2 r4 staged artifact does not match active repair: ' +
                    $e2InstallArtifact.Name
                )
            }
        }
    }

    $e2ParentR3BuildManifest = Join-Path $e2ProvenanceRoot `
        $e2ParentR3BuildManifestName
    $e2ParentR3ArtifactGate = Join-Path $e2ProvenanceRoot `
        $e2ParentR3ArtifactGateName
    $e2ParentR3Complete = Join-Path $e2ProvenanceRoot `
        $e2ParentR3CompleteName
    $e2ParentR3Postbuild = Join-Path $e2ProvenanceRoot `
        $e2ParentR3PostbuildName
    $e2ParentR3LibraryHash = Join-Path $e2ProvenanceRoot `
        $e2ParentR3LibraryHashName
    $e2ParentR3ToolsHash = Join-Path $e2ProvenanceRoot `
        $e2ParentR3ToolsHashName
    $e2ParentR3AllocatorEvidence = Join-Path $e2ParentR3Root `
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
        @($e1ComponentEvidenceNames | ForEach-Object {
            Join-Path $e2ParentR3Root $_
        })
    )
    foreach ($e2ParentR3Evidence in $e2ParentR3RequiredEvidence) {
        if (-not (Test-Path -LiteralPath $e2ParentR3Evidence `
                    -PathType Leaf) -or
                (Get-Item -LiteralPath $e2ParentR3Evidence).Length -le 0) {
            throw "Required parent-r3 lineage evidence is missing: $e2ParentR3Evidence"
        }
    }
    $e2ParentR3BuildManifestSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3BuildManifest
    ).Hash.ToLowerInvariant()
    $e2ParentR3ArtifactGateSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3ArtifactGate
    ).Hash.ToLowerInvariant()
    $e2ParentR3CompleteSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3Complete
    ).Hash.ToLowerInvariant()
    $e2ParentR3PostbuildSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3Postbuild
    ).Hash.ToLowerInvariant()
    $e2ParentR3LibraryHashSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3LibraryHash
    ).Hash.ToLowerInvariant()
    $e2ParentR3ToolsHashSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3ToolsHash
    ).Hash.ToLowerInvariant()
    $pgoAllocatorEvidenceSha256 = (
        Get-FileHash -Algorithm SHA256 $e2ParentR3AllocatorEvidence
    ).Hash.ToLowerInvariant()
    if ($e2ParentR3BuildManifestSha256 -cne
                $expectedParentE2PgoGenerateManifestSha256 -or
            $e2ParentR3ArtifactGateSha256 -cne
                $expectedParentE2PgoGenerateArtifactGateSha256 -or
            $e2ParentR3CompleteSha256 -cne
                $expectedParentE2CompleteSha256 -or
            $e2ParentR3PostbuildSha256 -cne
                $expectedParentE2PostbuildFinalizationSha256 -or
            $e2ParentR3LibraryHashSha256 -cne
                $expectedParentE2LibraryHashSha256 -or
            $e2ParentR3ToolsHashSha256 -cne
                $expectedParentE2ToolsHashSha256 -or
            $pgoAllocatorEvidenceSha256 -cne
                $expectedParentE2AllocatorEvidenceSha256) {
        throw 'Nested parent-r3 lineage does not match the exact E2 r3 parent'
    }
    foreach ($e2ParentProfileEvidence in @(
        $e2ParentR3BuildManifest,
        $e2ParentR3ArtifactGate,
        $e2ParentR3Complete,
        $e2ParentR3Postbuild
    )) {
        $e2ParentProfileEvidenceText =
            [IO.File]::ReadAllText($e2ParentProfileEvidence)
        if ((Get-ExactManifestValue -Text $e2ParentProfileEvidenceText `
                    -Field 'profile' -Context 'parent-r3 lineage') -cne
                $e2ParentR3Profile) {
            throw 'Nested parent-r3 evidence identifies a different profile'
        }
    }
    $e2ParentR3PostbuildText =
        [IO.File]::ReadAllText($e2ParentR3Postbuild)
    foreach ($e2ParentPostbuildContract in @(
        'schema=wpe2444-e2-postbuild-finalization-v1',
        'engine_recompiled=0',
        'engine_relinked=0',
        'install_invoked=0',
        'status=pass'
    )) {
        $e2ParentPostbuildParts =
            $e2ParentPostbuildContract.Split('=', 2)
        if ((Get-ExactManifestValue -Text $e2ParentR3PostbuildText `
                    -Field $e2ParentPostbuildParts[0] `
                    -Context 'parent-r3 postbuild lineage') -cne
                $e2ParentPostbuildParts[1]) {
            throw (
                'Nested parent-r3 postbuild contract mismatch: ' +
                $e2ParentPostbuildParts[0]
            )
        }
    }
    $e2ParentR3IndexText =
        [IO.File]::ReadAllText($e2RepairParentR3EvidenceIndex)
    $e2ParentR3IndexContracts = [ordered]@{
        'schema' =
            'wpe2444-e2-network-dump-v2-parent-r3-evidence-index-v1'
        'profile' = $e2ParentR3Profile
        'owner_nonce' = '1f04df5fc4cf49b8bc1746c790a722bc'
        'engine_sha256' = $expectedParentE2PgoGenerateEngineSha256
        'build_manifest_sha256' =
            $expectedParentE2PgoGenerateManifestSha256
        'artifact_gate_sha256' =
            $expectedParentE2PgoGenerateArtifactGateSha256
        'complete_sha256' = $expectedParentE2CompleteSha256
        'postbuild_sha256' =
            $expectedParentE2PostbuildFinalizationSha256
        'library_hash_sha256' = $expectedParentE2LibraryHashSha256
        'allocator_sha256' =
            $expectedParentE2AllocatorEvidenceSha256
        'archive_entry_count' = $expectedE2ParentR3ArchiveEntryCount
        'archive_tree_sha256' =
            $expectedE2ParentR3ArchiveTreeSha256
        'canonical_files' = 'byte-exact-readonly-parent'
        'status' = 'pass'
    }
    foreach ($e2ParentR3IndexContract in
            $e2ParentR3IndexContracts.GetEnumerator()) {
        if ((Get-ExactManifestValue -Text $e2ParentR3IndexText `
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
        $expectedE2ParentR3ArchiveEntryCount
    $e2RepairParentR3ArchiveTreeSha256 =
        $expectedE2ParentR3ArchiveTreeSha256
    $e2ParentR3EngineSha256 =
        $expectedParentE2PgoGenerateEngineSha256
    $e2ParentR3WebProcessSha256 = $expectedParentE2WebProcessSha256
    $e2ParentR3NetworkProcessSha256 =
        $expectedParentE2NetworkProcessSha256
    foreach ($e2ParentComponentHashName in $e1ComponentHashNames) {
        $e2ParentComponentHashPath = Join-Path $e2ParentR3Root `
            $e2ParentComponentHashName
        $e2ParentComponentEngineRows = @(
            Get-Content $e2ParentComponentHashPath | Where-Object {
                $_ -match '^([0-9a-fA-F]{64})\s+\S*libWPEWebKit-2\.0\.so\.1\.3\.5\s*$'
            })
        if ($e2ParentComponentEngineRows.Count -ne 1 -or
                ([regex]::Match(
                    $e2ParentComponentEngineRows[0],
                    '^[0-9a-fA-F]{64}').Value).ToLowerInvariant() -cne
                $e2ParentR3EngineSha256) {
            throw (
                'Nested parent-r3 component hash is not lineage-only: ' +
                $e2ParentComponentHashName
            )
        }
    }

    $pgoStagedRows = @(Get-Content $pgoStageStagedHash |
        Where-Object {
            $_ -match '^([0-9a-fA-F]{64})\s+lib/libWPEWebKit-2\.0\.so\.1\s*$'
        })
    if ($pgoStagedRows.Count -ne 1) {
        throw 'E2 r4 staged SHA256 must identify one packaged engine DSO'
    }
    $pgoStagedEngineSha256 = ([regex]::Match(
        $pgoStagedRows[0],
        '^[0-9a-fA-F]{64}').Value).ToLowerInvariant()
    $actualPgoStagedEngineSha256 = (
        Get-FileHash -Algorithm SHA256 `
            (Join-Path $staging 'lib\libWPEWebKit-2.0.so.1')
    ).Hash.ToLowerInvariant()
    if ($pgoStagedEngineSha256 -cne $actualPgoStagedEngineSha256) {
        throw 'E2 r4 staged SHA256 does not match the packaged engine'
    }
    if ($pgoStagedEngineSha256 -cne
            $expectedE2RepairStagedEngineSha256) {
        throw 'E2 r4 packaged engine is not the deterministic strip of the pinned repair engine'
    }
    $pgoStageStagedHashSha256 = (
        Get-FileHash -Algorithm SHA256 $pgoStageStagedHash
    ).Hash.ToLowerInvariant()

    $parentE1GitHead = $expectedParentE1GitHead
    $parentE1WebKitSha256 = $expectedParentE1WebKitSha256
    $parentE1BuildManifestSha256 =
        $expectedParentE1BuildManifestSha256
    $parentE1ArtifactGateSha256 =
        $expectedParentE1ArtifactGateSha256
    $pgoParentE1ArtifactVolumeRecorded = $parentE1ArtifactVolume
    $pgoParentE1LineageOverlayName =
        $pgoParentE1LineageOverlayEvidenceName
    $pgoParentE1LineageOverlay = Join-Path $e2ProvenanceRoot `
        $pgoParentE1LineageOverlayName
    if (-not (Test-Path -LiteralPath $pgoParentE1LineageOverlay `
                -PathType Leaf)) {
        throw 'E2 r4 parent E1 lineage overlay is missing'
    }
    $pgoParentE1LineageOverlayText =
        [IO.File]::ReadAllText($pgoParentE1LineageOverlay)
    foreach ($pgoParentOverlayGate in @(
        'schema=bb10browser44-pgo-parent-e1-r3-lineage-overlay-v2',
        'stage=e2-generate',
        'policy=pgo-stage-current-engine-authority+exact-e1-historical-lineage+parent-r3-lineage-only',
        "parent_e1_artifact_volume=$parentE1ArtifactVolume",
        "parent_e1_git_head=$parentE1GitHead",
        "parent_e1_webkit_sha256=$parentE1WebKitSha256",
        "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256",
        "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256",
        "current_engine_sha256=$pgoSourceEngineSha256",
        "current_engine_authority=$pgoStageManifestName+$pgoStageArtifactGateName+$e2RepairCompleteName+$pgoStageLibraryHashName",
        'parent_r3_directory=parent-r3',
        'parent_r3_role=lineage-only',
        "parent_r3_evidence_sha256=$e2RepairParentR3EvidenceIndexSha256",
        "parent_r3_archive_entry_count=$e2RepairParentR3ArchiveEntryCount",
        "parent_r3_archive_tree_sha256=$e2RepairParentR3ArchiveTreeSha256",
        'status=pass'
    )) {
        $pgoParentOverlayParts = $pgoParentOverlayGate.Split('=', 2)
        if ((Get-ExactManifestValue `
                    -Text $pgoParentE1LineageOverlayText `
                    -Field $pgoParentOverlayParts[0] `
                    -Context 'E2 r4 parent E1 lineage overlay') -cne
                $pgoParentOverlayParts[1]) {
            throw (
                'E2 r4 parent E1 lineage overlay mismatch: ' +
                $pgoParentOverlayParts[0]
            )
        }
    }
    $pgoParentE1LineageOverlaySha256 = (
        Get-FileHash -Algorithm SHA256 $pgoParentE1LineageOverlay
    ).Hash.ToLowerInvariant()
}
if ($requireIntegratedFamily -and -not $RequireE2PgoGenerate) {
    switch ($pgoStage) {
        'e1-off' {
            $pgoStageManifestName = 'E1_INTEGRATED_BUILD_MANIFEST.txt'
            $pgoStageArtifactGateName = 'E1_INTEGRATED_ARTIFACT_GATE.txt'
            $pgoStageLibraryHashName = 'e1-integrated-library-sha256.txt'
            $pgoStageStagedHashName = 'e1-integrated-staged-sha256.txt'
            $pgoExpectedProfile = 'bb10browser-2444-e1-integrated-r1'
            $pgoManifestGates = @(
                'pgo_mode=off',
                'pgo=off-e1-baseline'
            )
            $pgoBaselineArtifactGates = @(
                'public_abi=match',
                'public_dynsym_version_visibility=match',
                'needed_soname=match',
                'selected_elf_header=match',
                'version_requirements=match',
                'new_allocator_definitions=none',
                'new_tls_atomic_helpers=none',
                'textrel=absent',
                'executable_stack_request=not-detected'
            )
            $pgoArtifactGates = @(
                'pgo=absent'
            )
        }
        'e2-generate' {
            $pgoStageManifestName = 'E2_PGO_GENERATE_BUILD_MANIFEST.txt'
            $pgoStageArtifactGateName = 'E2_PGO_GENERATE_ARTIFACT_GATE.txt'
            $pgoStageLibraryHashName = 'e2-pgo-generate-library-sha256.txt'
            $pgoStageStagedHashName = 'e2-pgo-generate-staged-sha256.txt'
            $pgoStageToolsHashName = 'e2-pgo-generate-tools-sha256.txt'
            $pgoExpectedProfile = 'bb10browser-2444-e2-pgo-generate-r3'
            $pgoManifestGates = @(
                'stage=e2-generate',
                'pgo_mode=generate',
                'pgo=generate-instrumented',
                'training_only=1',
                'profile_filename_pattern=%p-%m.profraw'
            )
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
                'dynamic_profile_runtime_needed=absent'
            )
            $pgoArtifactGates = @(
                'pgo=generation-present',
                'profile_sections=present',
                'profile_runtime=static-present'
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
                'dynamic_profile_runtime_needed=absent'
            )
            $pgoArtifactGates = @(
                'pgo=use-optimized',
                'profile_sections=absent',
                'profile_runtime=absent',
                'source_and_normalized_config=match-e2'
            )
            $pgoManifestGates += $expectedE3UnattendedRows
            $pgoArtifactGates += $expectedE3UnattendedRows
        }
        default {
            throw "Unsupported integrated PGO stage: $pgoStage"
        }
    }

    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
        $pgoManifestGates += @(
            'allocator_policy=system',
            'mimalloc_compile_time=off',
            'explicit_profile_dump=ui-web-finalize-network-usr2-main-context-v2',
            'stack_link_policy=qnx-pgo-all-final-links-noexecstack-v1'
        )
        $pgoBaselineArtifactGates += @(
            'allocator_policy=system',
            'mimalloc_compile_time=off'
        )
        $pgoAllocatorPolicy = 'system'
        $pgoAllocatorEvidenceRecordedName =
            $pgoAllocatorEvidenceName
    }
    $pgoStageManifest = Join-Path $staging `
        "lib\build-provenance\$pgoStageManifestName"
    $pgoStageArtifactGate = Join-Path $staging `
        "lib\build-provenance\$pgoStageArtifactGateName"
    $pgoStageLibraryHash = Join-Path $staging `
        "lib\build-provenance\$pgoStageLibraryHashName"
    $pgoStageStagedHash = Join-Path $staging `
        "lib\build-provenance\$pgoStageStagedHashName"
    $requiredIntegratedEvidencePaths = @(
        $pgoStageManifest,
        $pgoStageArtifactGate,
        $pgoStageLibraryHash,
        $pgoStageStagedHash
    )
    if ($pgoStageToolsHashName -cne 'none') {
        $pgoStageToolsHash = Join-Path $staging `
            "lib\build-provenance\$pgoStageToolsHashName"
        $requiredIntegratedEvidencePaths += $pgoStageToolsHash
    }
    if ($RequireE3PgoUse) {
        $pgoStageComplete = Join-Path $staging `
            "lib\build-provenance\$pgoStageCompleteName"
        $pgoStageRebuildState = Join-Path $staging `
            "lib\build-provenance\$pgoStageRebuildStateName"
        $requiredIntegratedEvidencePaths += @(
            $pgoStageComplete,
            $pgoStageRebuildState
        )
    }
    if ($RequireE2PgoGenerate) {
        $requiredIntegratedEvidencePaths +=
            $e2PostbuildFinalizationManifest
        $e2PostbuildFinalizationManifestName =
            $e2PostbuildFinalizationEvidenceName
    }
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
        $pgoAllocatorEvidence = Join-Path $staging `
            "lib\build-provenance\$pgoAllocatorEvidenceName"
        $requiredIntegratedEvidencePaths += $pgoAllocatorEvidence
        $pgoParentE1ArtifactVolumeRecorded =
            $parentE1ArtifactVolume
        $pgoParentE1LineageOverlayName =
            $pgoParentE1LineageOverlayEvidenceName
        $pgoParentE1LineageOverlay = Join-Path $staging `
            "lib\build-provenance\$pgoParentE1LineageOverlayName"
        $requiredIntegratedEvidencePaths +=
            $pgoParentE1LineageOverlay
    }
    foreach ($requiredIntegratedEvidence in
            $requiredIntegratedEvidencePaths) {
        if (-not (Test-Path $requiredIntegratedEvidence) -or
                (Get-Item $requiredIntegratedEvidence).Length -le 0) {
            throw "Required integrated stage evidence is missing: $requiredIntegratedEvidence"
        }
    }
    if ($RequireE3PgoUse) {
        if (-not (Test-Path $e3PgoProfileInputManifest) -or
                (Get-Item $e3PgoProfileInputManifest).Length -le 0) {
            throw 'Required E3 PGO profile input manifest is missing'
        }
        $e3PgoProfileInputManifestName =
            $e3PgoProfileInputEvidenceName
    } elseif (Test-Path $e3PgoProfileInputManifest) {
        throw 'E3 PGO profile input manifest is valid only in E3'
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
            $e2PostbuildFinalizationEvidenceName
    }
    foreach ($integratedTopEvidenceName in $integratedTopEvidenceNames) {
        if ($integratedTopEvidenceName -notin
                $selectedIntegratedTopEvidenceNames -and
                (Test-Path (Join-Path $staging `
                    "lib\build-provenance\$integratedTopEvidenceName"))) {
            throw "Non-selected integrated top evidence is present: $integratedTopEvidenceName"
        }
    }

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
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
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
        $pgoArtifactGates += @(
            "stage=$pgoStage",
            "parent_e1_git_head=$parentE1GitHead",
            "parent_e1_webkit_sha256=$parentE1WebKitSha256",
            "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256",
            "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256"
        )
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
        $pgoArtifactGates +=
            "tool_bundle_sha256=$pgoToolBundleSha256"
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
        $pgoArtifactGates +=
            "profile_runtime_sha256=$pgoProfileRuntimeSha256"
    }
    if ($RequireE3PgoUse) {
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
            'active_e2_authority' = 'e2-network-dump-v2-repair-v2'
            'active_e2_profile' =
                'bb10browser-2444-e2-pgo-generate-r4'
            'active_e2_webkit_sha256' = $expectedE2RepairEngineSha256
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
                $expectedE2RepairGateSha256
            'active_e2_repair_complete_sha256' =
                $expectedE2RepairCompleteSha256
            'active_e2_repair_checkpoint_sha256' =
                $expectedE2RepairBuildCheckpointSha256
            'active_e2_install_hash_manifest_sha256' =
                $expectedE2RepairInstallHashSha256
            'active_e2_tool_git_head' = $expectedE2RepairToolGitHead
            'active_e2_tool_tree' = $expectedE2RepairToolTree
            'active_e2_tool_bundle_sha256' =
                $expectedE2RepairToolBundleSha256
            'active_e2_tool_archive_sha256' =
                $expectedE2RepairToolArchiveSha256
            'active_e2_repair_shell_sha256' =
                $expectedE2RepairShellSha256
            'active_e2_parent_r3_evidence_index_sha256' =
                $expectedE2ParentR3EvidenceSha256
            'active_e2_parent_r3_archive_entry_count' =
                $expectedE2ParentR3ArchiveEntryCount
            'active_e2_parent_r3_archive_tree_sha256' =
                $expectedE2ParentR3ArchiveTreeSha256
            'active_e2_engine_recompiled' = '1'
            'active_e2_engine_relinked' = '1'
            'active_e2_explicit_profile_dump' =
                'ui-web-finalize-network-usr2-main-context-v2'
            'parent_e2_webkit_sha256' = $expectedE2RepairEngineSha256
            'parent_e2_staged_webkit_sha256' =
                $expectedE2RepairStagedEngineSha256
            'parent_e2_source_tree_sha256' =
                $expectedE2RepairSourceTreeSha256
            'parent_e2_build_manifest_sha256' =
                $expectedE2RepairManifestSha256
            'parent_e2_artifact_gate_sha256' =
                $expectedE2RepairGateSha256
            'parent_e2_complete_manifest_sha256' =
                $expectedE2RepairCompleteSha256
            'lineage_parent_r3_role' = 'lineage-only'
            'lineage_parent_r3_profile' =
                'bb10browser-2444-e2-pgo-generate-r3'
            'lineage_parent_r3_allocator_evidence_sha256' =
                $expectedParentE2AllocatorEvidenceSha256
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
            $expectedE3UnattendedContracts['canonical_promotion_allowed']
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
            $expectedE3UnattendedContracts['promotion_authorization']
        $pgoInteractionScope =
            $expectedE3UnattendedContracts['interaction_scope']
        $pgoOperatorInteractionRequested =
            $expectedE3UnattendedContracts[
                'operator_interaction_requested'
            ]
        $pgoManualAttestationRequired =
            $expectedE3UnattendedContracts['manual_attestation_required']
        $pgoCollectorInputInjected =
            $expectedE3UnattendedContracts['collector_input_injected']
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
        $e3ActiveStagedHashManifestSha256 = Get-ExactManifestValue `
            -Text $e3PgoProfileInputManifestText `
            -Field 'active_e2_staged_hash_manifest_sha256' `
            -Context 'E3 PGO promotion-v5 manifest'
        $e3ParentStagedHashManifestSha256 = Get-ExactManifestValue `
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
        $pgoArtifactGates += "profdata_sha256=$profdataSha256"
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
    foreach ($pgoArtifactGate in @(
        "profile=$pgoExpectedProfile",
        'status=pass'
    ) + $pgoBaselineArtifactGates + $pgoArtifactGates) {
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
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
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
                        $expectedParentE2AllocatorEvidenceSha256) {
                throw 'E3 profile input parent-r3 allocator lineage SHA256 is missing or inconsistent'
            }
            $parentE2AllocatorEvidenceSha256 =
                $parentE2AllocatorEvidenceMatches[0].Groups[1].Value
        }
    }
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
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
    }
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
            if ($lineageValues[0] -cne $lineageValues[1] -or
                    $lineageValues[0] -cne $lineageValues[2]) {
                throw "E3 lineage differs across manifest, artifact gate, and profile input: $parentE2Field"
            }
            switch ($parentE2Field) {
                'parent_e2_webkit_sha256' {
                    $parentE2WebKitSha256 = $lineageValues[0]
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
                    $expectedE2RepairGateSha256) {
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
            'rebuild_state_sha256' = $pgoStageRebuildStateSha256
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
            'e3_tool_bundle_sha256' = $pgoStageToolsHashSha256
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
            'missing_warning_log_sha256' = 'missing_warning_log_sha256'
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

        $e3DynamicArtifactLabels = [ordered]@{
            'bb10browser.tool-git-head' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'tool_git_head' -Context 'E3 build manifest')
            'bb10browser.tool-tree' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'tool_tree' -Context 'E3 build manifest')
            'bb10browser.tool-bundle-sha256' = $pgoToolBundleSha256
            'bb10browser.unified-profile-input-c-sha256' =
                $expectedE3UnifiedInputCSha256
            'bb10browser.unified-profile-input-cxx-sha256' =
                $expectedE3UnifiedInputCxxSha256
            'bb10browser.unified-profile-input-shared-sha256' =
                $expectedE3UnifiedInputSharedSha256
            'bb10browser.unified-profile-use-preflight-sha256' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'parent_e2_unified_preflight_sha256' `
                    -Context 'E3 build manifest')
            'bb10browser.unified-profile-use-profdata-sha256' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'parent_e2_unified_profdata_sha256' `
                    -Context 'E3 build manifest')
            'bb10browser.local-fixture-sha256' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'local_fixture_sha256' `
                    -Context 'E3 promotion manifest')
            'bb10browser.parent-e2-normalized-config-sha256' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'parent_e2_normalized_config_sha256' `
                    -Context 'E3 promotion manifest')
            'bb10browser.profile-policy-tool-git-head' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'profile_policy_tool_git_head' `
                    -Context 'E3 promotion manifest')
            'bb10browser.profile-policy-tool-tree' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'profile_policy_tool_tree' `
                    -Context 'E3 promotion manifest')
            'bb10browser.profile-policy-tool-bundle-sha256' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'profile_policy_tool_bundle_sha256' `
                    -Context 'E3 promotion manifest')
            'bb10browser.e3-tool-git-head' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'e3_tool_git_head' `
                    -Context 'E3 build manifest')
            'bb10browser.e3-tool-tree' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'e3_tool_tree' -Context 'E3 build manifest')
            'bb10browser.e3-tool-bundle-sha256' =
                (Get-ExactManifestValue -Text $pgoStageManifestText `
                    -Field 'e3_tool_bundle_sha256' `
                    -Context 'E3 build manifest')
            'bb10browser.lineage-parent-r3-comdat-sha256' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'lineage_parent_r3_comdat_object_census_sha256' `
                    -Context 'E3 promotion manifest')
            'bb10browser.profdata-sha256' = $profdataSha256
            'bb10browser.promotion-manifest-sha256' =
                $e3PgoProfileInputManifestSha256
            'bb10browser.raw-manifest-sha256' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'raw_manifest_sha256' `
                    -Context 'E3 promotion manifest')
            'bb10browser.workload-manifest-sha256' =
                (Get-ExactManifestValue `
                    -Text $e3PgoProfileInputManifestText `
                    -Field 'workload_manifest_sha256' `
                    -Context 'E3 promotion manifest')
        }
        foreach ($e3DynamicArtifactLabel in
                $e3DynamicArtifactLabels.GetEnumerator()) {
            if ((Get-RequiredVolumeLabelValue `
                        -Labels $e3ArtifactVolumeLabels `
                        -Name $e3DynamicArtifactLabel.Key `
                        -Context 'E3 artifact volume') -cne
                    "$($e3DynamicArtifactLabel.Value)") {
                throw (
                    'E3 artifact volume dynamic label mismatch: ' +
                    $e3DynamicArtifactLabel.Key
                )
            }
        }
    }
    if ($RequireE2PgoGenerate) {
        $e2RecoveryContext = 'E2 postbuild finalization manifest'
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
            $recoveryContractParts = $recoveryContract.Split('=', 2)
            $actualRecoveryValue = Get-ExactManifestValue `
                -Text $e2RecoveryText `
                -Field $recoveryContractParts[0] `
                -Context $e2RecoveryContext
            if ($actualRecoveryValue -cne $recoveryContractParts[1]) {
                throw "E2 recovery contract mismatch: $($recoveryContractParts[0])"
            }
        }
        $compiledToolGitHead = Get-ExactManifestValue `
            -Text $e2RecoveryText -Field 'compiled_tool_git_head' `
            -Context $e2RecoveryContext
        $compiledToolTree = Get-ExactManifestValue `
            -Text $e2RecoveryText -Field 'compiled_tool_tree' `
            -Context $e2RecoveryContext
        $compiledToolBundleSha256 = Get-ExactManifestValue `
            -Text $e2RecoveryText `
            -Field 'compiled_tool_bundle_sha256' `
            -Context $e2RecoveryContext
        $pgoCompiledToolGitHead = $compiledToolGitHead
        $pgoCompiledToolTree = $compiledToolTree
        $pgoCompiledToolBundleSha256 =
            $compiledToolBundleSha256
        $pgoCompiledToolArchiveSha256 = Get-ExactManifestValue `
            -Text $e2RecoveryText `
            -Field 'compiled_tool_archive_sha256' `
            -Context $e2RecoveryContext
        $pgoValidatorToolGitHead = Get-ExactManifestValue `
            -Text $e2RecoveryText -Field 'validator_tool_git_head' `
            -Context $e2RecoveryContext
        $pgoValidatorToolTree = Get-ExactManifestValue `
            -Text $e2RecoveryText -Field 'validator_tool_tree' `
            -Context $e2RecoveryContext
        $pgoValidatorToolBundleSha256 = Get-ExactManifestValue `
            -Text $e2RecoveryText `
            -Field 'validator_tool_bundle_sha256' `
            -Context $e2RecoveryContext
        $pgoValidatorToolArchiveSha256 = Get-ExactManifestValue `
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
        if ($compiledToolGitHead -cne (Get-ExactManifestValue `
                    -Text $pgoStageManifestText -Field 'tool_git_head' `
                    -Context 'E2 build manifest') -or
                $compiledToolTree -cne (Get-ExactManifestValue `
                    -Text $pgoStageManifestText -Field 'tool_tree' `
                    -Context 'E2 build manifest') -or
                $compiledToolBundleSha256 -cne $pgoToolBundleSha256 -or
                $compiledToolBundleSha256 -cne (Get-ExactManifestValue `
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
                    Get-ExactManifestValue -Text $compiledEvidenceText `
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
            $recoveryValidatorValue = Get-ExactManifestValue `
                -Text $e2RecoveryText -Field $validatorField `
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
                    -Text $e2RecoveryText -Field 'engine_sha256' `
                    -Context $e2RecoveryContext) -cne
                $pgoSourceEngineSha256 -or
                (Get-ExactManifestValue `
                    -Text $e2RecoveryText -Field 'web_process_sha256' `
                    -Context $e2RecoveryContext) -cne
                $stagedWebProcessSha256 -or
                (Get-ExactManifestValue `
                    -Text $e2RecoveryText -Field 'network_process_sha256' `
                    -Context $e2RecoveryContext) -cne
                $stagedNetworkProcessSha256) {
            throw 'E2 recovery engine/process hashes do not match staged inputs'
        }
    }
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
        $pgoParentE1LineageOverlayText =
            [IO.File]::ReadAllText($pgoParentE1LineageOverlay)
        $pgoCurrentEngineAuthority =
            "$pgoStageManifestName+$pgoStageArtifactGateName+" +
            "$pgoStageLibraryHashName"
        $pgoParentOverlayGates = @(
            'schema=bb10browser44-pgo-parent-e1-lineage-overlay-v1',
            "stage=$pgoStage",
            'policy=pgo-stage-current-engine-authority+exact-e1-historical-lineage-only',
            "parent_e1_artifact_volume=$parentE1ArtifactVolume",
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
    }
    foreach ($e1ComponentHashName in $e1ComponentHashNames) {
        $e1ComponentHashPath = Join-Path $staging `
            "lib\build-provenance\$e1ComponentHashName"
        if (-not (Test-Path $e1ComponentHashPath)) {
            throw "Integrated component SHA256 is missing: $e1ComponentHashName"
        }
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
        if ($e1ComponentEngineSha256 -cne $pgoSourceEngineSha256) {
            throw "Integrated component SHA256 does not match the active candidate: $e1ComponentHashName"
        }
    }
    foreach ($e1ComponentManifestName in $e1ComponentManifestNames) {
        $e1ComponentManifestPath = Join-Path $staging `
            "lib\build-provenance\$e1ComponentManifestName"
        if (-not (Test-Path $e1ComponentManifestPath) -or
                (Get-Item $e1ComponentManifestPath).Length -le 0) {
            throw "Integrated component manifest is missing: $e1ComponentManifestName"
        }
    }
    if ($RequireE2PgoGenerate -or $RequireE3PgoUse) {
        $integratedComponentGateSets = @(
            [pscustomobject]@{
                Name = 'QNX_WORKER_SCHEDULING_E1_BUILD_MANIFEST.txt'
                Gates = @(
                    'source_prerequisites=qnx-worker-microtask-v1+qnx-messageport-v1',
                    'worker_microtask_budget=self-replenishing-chain-env-0-128-256-512-default-0',
                    'messageport_handler_coalescing=default-off-env-1-opt-in'
                )
            },
            [pscustomobject]@{
                Name = 'QNX_DOM_LOADING_FASTPATH_E1_BUILD_MANIFEST.txt'
                Gates = @(
                    'runtime_default=all-performance-policies-off',
                    'style_cache_entries=default-1024-range-1024..4096',
                    'selector_cache_entries=default-512-range-512..2048'
                )
            },
            [pscustomobject]@{
                Name = 'KEYBOARD_PRIORITY_E1_BUILD_MANIFEST.txt'
                Gates = @(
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
                    'event_attribution=newest-only-wall-age-to-monotonic-default-32ms-match'
                )
            },
            [pscustomobject]@{
                Name = 'WEBCORE_PHASE_TELEMETRY_V1_BUILD_MANIFEST.txt'
                Gates = @(
                    'runtime_default=off',
                    'payload=url-dom-text-script-source-none'
                )
            },
            [pscustomobject]@{
                Name = 'QNX_RELEASE_HOTPATH_PRUNING_E1_BUILD_MANIFEST.txt'
                Gates = @(
                    'parent=e1-worker-dom-keyboard-telemetry-integrated-source-lineage',
                    'runtime_default=diagnostics-off',
                    'error_and_crash_reporting=retained'
                )
            }
        )
        foreach ($integratedComponentGateSet in
                $integratedComponentGateSets) {
            $integratedComponentManifestText = [IO.File]::ReadAllText(
                (Join-Path $staging `
                    "lib\build-provenance\$($integratedComponentGateSet.Name)"))
            foreach ($integratedComponentGate in
                    $integratedComponentGateSet.Gates) {
                if ($integratedComponentManifestText -notmatch
                        "(?m)^$([regex]::Escape($integratedComponentGate))\s*$") {
                    throw "Required integrated component gate is missing: $($integratedComponentGateSet.Name): $integratedComponentGate"
                }
            }
        }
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
    $actualPgoStagedEngineSha256 = (Get-FileHash -Algorithm SHA256 `
        (Join-Path $staging 'lib\libWPEWebKit-2.0.so.1')
    ).Hash.ToLowerInvariant()
    if ($pgoStagedEngineSha256 -cne $actualPgoStagedEngineSha256) {
        throw 'Integrated staged SHA256 does not match the packaged engine'
    }

    $pgoStageManifestSha256 = (Get-FileHash -Algorithm SHA256 `
        $pgoStageManifest).Hash.ToLowerInvariant()
    $pgoStageArtifactGateSha256 = (Get-FileHash -Algorithm SHA256 `
        $pgoStageArtifactGate).Hash.ToLowerInvariant()
    $pgoStageLibraryHashSha256 = (Get-FileHash -Algorithm SHA256 `
        $pgoStageLibraryHash).Hash.ToLowerInvariant()
    $pgoStageStagedHashSha256 = (Get-FileHash -Algorithm SHA256 `
        $pgoStageStagedHash).Hash.ToLowerInvariant()
} elseif (Test-Path $e3PgoProfileInputManifest) {
    throw 'E3 PGO profile input manifest is present without the E3 stage'
}
Assert-AppSourcePinned
@(
    "app_commit=$appCommit"
    "runtime_app_version=$runtimeAppVersion"
    "package_profile=$packageAppVersion"
    "scroll_state_publication=fixed-slot-223-v10"
    "axis_timestamp=strict-monotonic-r1"
    "trackpad_resampler=group96-capture160-nearest-residual-webcore-handoff-r7"
    "input_scheduler=bounded-glib-main-loop-r1"
    "compact_chrome_geometry=translate-crop-native-r2+internal-webapp-overlay-r1"
    "foreground_wake=$foregroundWakeProfile"
    "signal_shutdown=$signalShutdownProfile"
    "standard_fd_guard=navigator-stdio-ebadf-r1"
    "telegram_stall_watchdog=ui8+bootstrap3x30s+worker2x60s+probe20s-r2"
    "ram_cache_policy=session-only+qnx-reopen-scan+clear-http-dom-on-telegram-stall-r2"
    "artifact_volume=$ArtifactVolume"
    "deps_volume=$DepsVolume"
    "e3_artifact_label_contract=$e3ArtifactLabelContract"
    "e3_artifact_volume_owner=$e3ArtifactVolumeOwner"
    "e3_artifact_tool_archive_sha256=$e3ArtifactToolArchiveSha256"
    "runtime_volume=$RuntimeVolume"
    "container_image=$image"
    "container_image_id=$containerImageId"
    "tls_runtime_root=$TlsRuntimeRoot"
    "tls_manifest_sha256=$tlsManifestHash"
    "build_flavor=$BuildFlavor"
    "diagnostic_profile=$diagnosticProfile"
    "build_id_override=$BuildId"
    "package_descriptor_name=$packageDescriptorName"
    "package_descriptor_entry=$packageDescriptorEntry"
    "require_webassembly=$requireWebAssemblyValue"
    "require_brotli=$requireBrotliValue"
    "require_worker_runtime_r2=$requireWorkerRuntimeR2Value"
    "require_scroll_priority_v12=$requireScrollPriorityV12Value"
    "require_qnx_interactive_qos_v13=$requireQnxInteractiveQoSV13Value"
    "require_kinetic_recovery_v14=$requireKineticRecoveryV14Value"
    "require_idle_compositor_v15=$requireIdleCompositorV15Value"
    "require_kinetic_progress_v16=$requireKineticProgressV16Value"
    "require_input_priority_v17=$requireInputPriorityV17Value"
    "require_motion_isolation_v18=$requireMotionIsolationV18Value"
    "require_scroll_queue_v19=$requireScrollQueueV19Value"
    "require_input_gate_v20=$requireInputGateV20Value"
    "require_worker_microtask_fairness_v1=$requireWorkerMicrotaskFairnessV1Value"
    "require_qnx_messageport_dispatch_v1=$requireQnxMessagePortDispatchV1Value"
    "require_qnx_short_digest_v1=$requireQnxShortDigestV1Value"
    "require_qnx_flat_shm_cache_v1=$requireQnxFlatShmCacheV1Value"
    "require_jsc_o3_v1=$requireJscO3V1Value"
    "require_qnx_arm_jit_gate_v1=$requireQnxArmJitGateV1Value"
    "require_qnx_launch_failure_v1=$requireQnxLaunchFailureV1Value"
    "require_qnx_softfp_jit_abi_v1=$requireQnxSoftfpJitAbiV1Value"
    "require_e1_integrated=$requireE1IntegratedValue"
    "require_e1_app_only_hot_baseline=$requireE1AppOnlyHotBaselineValue"
    "require_e2_pgo_generate=$requireE2PgoGenerateValue"
    "require_e3_pgo_use=$requireE3PgoUseValue"
    "pgo_stage=$pgoStage"
    "pgo_mode=$pgoMode"
    "pgo_profile_pattern=$pgoProfilePattern"
    "pgo_session=$pgoSessionValue"
    "pgo_profile_file=$pgoProfileFile"
    "profile_runtime_sha256=$pgoProfileRuntimeSha256"
    "profdata_sha256=$profdataSha256"
    "e3_pgo_profile_input_manifest=$e3PgoProfileInputManifestName"
    "e3_pgo_profile_input_manifest_sha256=$e3PgoProfileInputManifestSha256"
    "parent_e1_git_head=$parentE1GitHead"
    "parent_e1_webkit_sha256=$parentE1WebKitSha256"
    "parent_e1_build_manifest_sha256=$parentE1BuildManifestSha256"
    "parent_e1_artifact_gate_sha256=$parentE1ArtifactGateSha256"
    "pgo_parent_e1_artifact_volume=$pgoParentE1ArtifactVolumeRecorded"
    "pgo_parent_e1_lineage_overlay=$pgoParentE1LineageOverlayName"
    "pgo_parent_e1_lineage_overlay_sha256=$pgoParentE1LineageOverlaySha256"
    "parent_e2_webkit_sha256=$parentE2WebKitSha256"
    "parent_e2_staged_webkit_sha256=$parentE2StagedWebKitSha256"
    "parent_e2_build_manifest_sha256=$parentE2BuildManifestSha256"
    "parent_e2_artifact_gate_sha256=$parentE2ArtifactGateSha256"
    "parent_e2_allocator_evidence_sha256=$parentE2AllocatorEvidenceSha256"
    "pgo_stage_manifest=$pgoStageManifestName"
    "pgo_stage_manifest_sha256=$pgoStageManifestSha256"
    "pgo_stage_artifact_gate=$pgoStageArtifactGateName"
    "pgo_stage_artifact_gate_sha256=$pgoStageArtifactGateSha256"
    "pgo_stage_complete=$pgoStageCompleteName"
    "pgo_stage_complete_sha256=$pgoStageCompleteSha256"
    "pgo_stage_complete_status=$pgoStageCompleteStatus"
    "pgo_stage_complete_hash_chain=$pgoStageCompleteHashChain"
    "pgo_stage_rebuild_state=$pgoStageRebuildStateName"
    "pgo_stage_rebuild_state_sha256=$pgoStageRebuildStateSha256"
    "pgo_stage_library_hash_manifest=$pgoStageLibraryHashName"
    "pgo_stage_library_hash_manifest_sha256=$pgoStageLibraryHashSha256"
    "pgo_stage_source_engine_sha256=$pgoSourceEngineSha256"
    "pgo_stage_staged_hash_manifest=$pgoStageStagedHashName"
    "pgo_stage_staged_hash_manifest_sha256=$pgoStageStagedHashSha256"
    "pgo_stage_staged_engine_sha256=$pgoStagedEngineSha256"
    "pgo_stage_tools_hash_manifest=$pgoStageToolsHashName"
    "pgo_stage_tools_hash_manifest_sha256=$pgoStageToolsHashSha256"
    "pgo_tool_bundle_sha256=$pgoToolBundleSha256"
    "pgo_active_authority=$pgoActiveAuthority"
    "e2_repair_volume_owner=$e2RepairVolumeOwner"
    "e2_parent_r3_volume_owner=$e2ParentR3VolumeOwner"
    "e2_repair_shell_sha256=$e2RepairShellSha256"
    "e2_repair_complete=$e2RepairCompleteName"
    "e2_repair_complete_sha256=$e2RepairCompleteSha256"
    "e2_repair_profile=$e2RepairProfile"
    "e2_repair_source_tree_sha256=$e2RepairSourceTreeSha256"
    "e2_repair_build_checkpoint_sha256=$e2RepairBuildCheckpointSha256"
    "e2_repair_active_engine_sha256=$e2RepairActiveEngineSha256"
    "e2_repair_active_web_process_sha256=$e2RepairActiveWebProcessSha256"
    "e2_repair_active_network_process_sha256=$e2RepairActiveNetworkProcessSha256"
    "e2_repair_active_injected_bundle_sha256=$e2RepairActiveInjectedBundleSha256"
    "e2_repair_parent_r3_evidence_index=$e2RepairParentR3EvidenceIndexName"
    "e2_repair_parent_r3_evidence_index_sha256=$e2RepairParentR3EvidenceIndexSha256"
    "e2_repair_parent_r3_archive_entry_count=$e2RepairParentR3ArchiveEntryCount"
    "e2_repair_parent_r3_archive_tree_sha256=$e2RepairParentR3ArchiveTreeSha256"
    "e2_repair_tool_git_head=$e2RepairToolGitHead"
    "e2_repair_tool_tree=$e2RepairToolTree"
    "e2_repair_tool_bundle_sha256=$e2RepairToolBundleSha256"
    "e2_repair_tool_archive_sha256=$e2RepairToolArchiveSha256"
    "e2_repair_engine_recompiled=$e2RepairEngineRecompiled"
    "e2_repair_engine_relinked=$e2RepairEngineRelinked"
    "e2_repair_explicit_profile_dump=$e2RepairExplicitProfileDump"
    "e2_parent_r3_evidence_role=$e2ParentR3EvidenceRole"
    "e2_parent_r3_profile=$e2ParentR3Profile"
    "e2_parent_r3_engine_sha256=$e2ParentR3EngineSha256"
    "e2_parent_r3_web_process_sha256=$e2ParentR3WebProcessSha256"
    "e2_parent_r3_network_process_sha256=$e2ParentR3NetworkProcessSha256"
    "e2_parent_r3_build_manifest=$e2ParentR3BuildManifestName"
    "e2_parent_r3_build_manifest_sha256=$e2ParentR3BuildManifestSha256"
    "e2_parent_r3_artifact_gate=$e2ParentR3ArtifactGateName"
    "e2_parent_r3_artifact_gate_sha256=$e2ParentR3ArtifactGateSha256"
    "e2_parent_r3_complete=$e2ParentR3CompleteName"
    "e2_parent_r3_complete_sha256=$e2ParentR3CompleteSha256"
    "e2_parent_r3_postbuild=$e2ParentR3PostbuildName"
    "e2_parent_r3_postbuild_sha256=$e2ParentR3PostbuildSha256"
    "e2_parent_r3_library_hash_manifest=$e2ParentR3LibraryHashName"
    "e2_parent_r3_library_hash_manifest_sha256=$e2ParentR3LibraryHashSha256"
    "e2_parent_r3_tools_hash_manifest=$e2ParentR3ToolsHashName"
    "e2_parent_r3_tools_hash_manifest_sha256=$e2ParentR3ToolsHashSha256"
    "e2_parent_r3_component_hash_policy=$e2ParentR3ComponentHashPolicy"
    "pgo_compiled_tool_git_head=$pgoCompiledToolGitHead"
    "pgo_compiled_tool_tree=$pgoCompiledToolTree"
    "pgo_compiled_tool_bundle_sha256=$pgoCompiledToolBundleSha256"
    "pgo_compiled_tool_archive_sha256=$pgoCompiledToolArchiveSha256"
    "pgo_validator_tool_git_head=$pgoValidatorToolGitHead"
    "pgo_validator_tool_tree=$pgoValidatorToolTree"
    "pgo_validator_tool_bundle_sha256=$pgoValidatorToolBundleSha256"
    "pgo_validator_tool_archive_sha256=$pgoValidatorToolArchiveSha256"
    "pgo_engine_recompiled_during_finalization=$pgoEngineRecompiledDuringFinalization"
    "e2_postbuild_finalization_manifest=$e2PostbuildFinalizationManifestName"
    "e2_postbuild_finalization_manifest_sha256=$e2PostbuildFinalizationManifestSha256"
    "pgo_profile_promotion_schema=$pgoProfilePromotionSchema"
    "collection_mode=$pgoCollectionMode"
    "collection_policy=$pgoCollectionPolicy"
    "promotion_scope=$pgoPromotionScope"
    "canonical_promotion_allowed=$pgoCanonicalPromotionAllowed"
    "release_candidate_merge_eligible=$pgoReleaseCandidateMergeEligible"
    "debug_candidate_merge_eligible=$pgoDebugCandidateMergeEligible"
    "explicit_unattended_promotion_authorized=$pgoExplicitUnattendedPromotionAuthorized"
    "promotion_authorization=$pgoPromotionAuthorization"
    "interaction_scope=$pgoInteractionScope"
    "operator_interaction_requested=$pgoOperatorInteractionRequested"
    "manual_attestation_required=$pgoManualAttestationRequired"
    "collector_input_injected=$pgoCollectorInputInjected"
    "physical_user_interaction_observed=$pgoPhysicalUserInteractionObserved"
    "navigation_completion_verified=$pgoNavigationCompletionVerified"
    "local_fixture_in_page_synthetic_events=$pgoLocalFixtureInPageSyntheticEvents"
    "jit_training_policy=$pgoJitTrainingPolicy"
    "jit_tier=$pgoJitTier"
    "jit_baseline_threshold=$pgoJitBaselineThreshold"
    "jit_dfg=$pgoJitDfg"
    "jit_concurrent=$pgoJitConcurrent"
    "jit_regexp=$pgoJitRegexp"
    "hot_baseline_settings_sha256=$hotBaselineSettingsSha256"
    "hot_baseline_settings_bytes=$hotBaselineSettingsBytes"
    "e1_app_only_runtime_jit_overlay=$e1AppOnlyRuntimeJitOverlay"
    "e1_app_only_runtime_jit_policy=$e1AppOnlyRuntimeJitPolicy"
    "e1_app_only_runtime_jsc_jit=$e1AppOnlyRuntimeJscJit"
    "e1_app_only_runtime_jsc_concurrent_jit=$e1AppOnlyRuntimeJscConcurrentJit"
    "e1_app_only_runtime_jsc_regexp_jit=$e1AppOnlyRuntimeJscRegexpJit"
    "e1_app_only_runtime_jsc_baseline_threshold=$e1AppOnlyRuntimeJscBaselineThreshold"
    "e1_app_only_runtime_jsc_jit_scale=$e1AppOnlyRuntimeJscJitScale"
    "e1_app_only_runtime_jsc_ram=$e1AppOnlyRuntimeJscRam"
    "e3_runtime_jit_overlay=$e3RuntimeJitOverlay"
    "e3_runtime_jit_policy=$e3RuntimeJitPolicy"
    "e3_runtime_jsc_jit=$e3RuntimeJscJit"
    "e3_runtime_jsc_concurrent_jit=$e3RuntimeJscConcurrentJit"
    "e3_runtime_jsc_regexp_jit=$e3RuntimeJscRegexpJit"
    "e3_runtime_jsc_baseline_threshold=$e3RuntimeJscBaselineThreshold"
    "e3_runtime_jsc_jit_scale=$e3RuntimeJscJitScale"
    "e3_runtime_jsc_ram=$e3RuntimeJscRam"
    "jsc_ram_mb=$pgoJscRamMb"
    "ram_http_cache_limit_mb=$pgoRamHttpCacheLimitMb"
    "memory_resource_cache_mb=$pgoMemoryResourceCacheMb"
    "page_cache=$pgoPageCache"
    "pgo_shipped_elf_count=$pgoShippedElfCount"
    "pgo_validated_elf_count=$pgoValidatedElfCount"
    "pgo_allocator_policy=$pgoAllocatorPolicy"
    "pgo_allocator_evidence=$pgoAllocatorEvidenceRecordedName"
    "pgo_allocator_evidence_sha256=$pgoAllocatorEvidenceSha256"
    "pgo_allocator_evidence_role=$pgoAllocatorEvidenceRole"
    "e1_integrated_manifest=$e1ManifestName"
    "e1_integrated_manifest_sha256=$e1ManifestSha256"
    "e1_integrated_artifact_gate=$e1ArtifactGateName"
    "e1_integrated_artifact_gate_sha256=$e1ArtifactGateSha256"
    "e1_integrated_library_hash_manifest=$e1LibraryHashName"
    "e1_integrated_library_hash_manifest_sha256=$e1LibraryHashSha256"
    "e1_integrated_source_engine_sha256=$e1CandidateSha256"
    "qnx_softfp_jit_abi_v1_manifest=$qnxSoftfpJitV1ManifestName"
    "qnx_softfp_jit_abi_v1_manifest_sha256=$qnxSoftfpJitV1ManifestSha256"
    "qnx_softfp_jit_abi_v1_source_hash_manifest=$qnxSoftfpJitV1HashName"
    "qnx_softfp_jit_abi_v1_source_hash_manifest_sha256=$qnxSoftfpJitV1HashSha256"
    "qnx_softfp_jit_abi_v1_source_engine_sha256=$qnxSoftfpJitV1EngineSha256"
    "qnx_interactive_qos_default=on"
    "qnx_interactive_priority_default=11"
    "qnx_interactive_fifo_default=on"
    "qnx_interactive_v13_manifest=$qnxInteractiveV13ManifestName"
    "qnx_interactive_v13_manifest_sha256=$qnxInteractiveV13ManifestSha256"
    "qnx_interactive_v13_source_hash_manifest=$qnxInteractiveV13HashName"
    "qnx_interactive_v13_source_hash_manifest_sha256=$qnxInteractiveV13HashSha256"
    "qnx_interactive_v13_source_engine_sha256=$qnxInteractiveV13EngineSha256"
    "kinetic_recovery_v14_manifest=$kineticRecoveryV14ManifestName"
    "kinetic_recovery_v14_manifest_sha256=$kineticRecoveryV14ManifestSha256"
    "kinetic_recovery_v14_source_hash_manifest=$kineticRecoveryV14HashName"
    "kinetic_recovery_v14_source_hash_manifest_sha256=$kineticRecoveryV14HashSha256"
    "kinetic_recovery_v14_source_engine_sha256=$kineticRecoveryV14EngineSha256"
    "idle_compositor_v15_manifest=$idleCompositorV15ManifestName"
    "idle_compositor_v15_manifest_sha256=$idleCompositorV15ManifestSha256"
    "idle_compositor_v15_source_hash_manifest=$idleCompositorV15HashName"
    "idle_compositor_v15_source_hash_manifest_sha256=$idleCompositorV15HashSha256"
    "idle_compositor_v15_source_engine_sha256=$idleCompositorV15EngineSha256"
    "kinetic_progress_v16_manifest=$kineticProgressV16ManifestName"
    "kinetic_progress_v16_manifest_sha256=$kineticProgressV16ManifestSha256"
    "kinetic_progress_v16_source_hash_manifest=$kineticProgressV16HashName"
    "kinetic_progress_v16_source_hash_manifest_sha256=$kineticProgressV16HashSha256"
    "kinetic_progress_v16_source_engine_sha256=$kineticProgressV16EngineSha256"
    "input_priority_v17_manifest=$inputPriorityV17ManifestName"
    "input_priority_v17_manifest_sha256=$inputPriorityV17ManifestSha256"
    "input_priority_v17_source_hash_manifest=$inputPriorityV17HashName"
    "input_priority_v17_source_hash_manifest_sha256=$inputPriorityV17HashSha256"
    "input_priority_v17_source_engine_sha256=$inputPriorityV17EngineSha256"
    "motion_isolation_v18_manifest=$motionIsolationV18ManifestName"
    "motion_isolation_v18_manifest_sha256=$motionIsolationV18ManifestSha256"
    "motion_isolation_v18_source_hash_manifest=$motionIsolationV18HashName"
    "motion_isolation_v18_source_hash_manifest_sha256=$motionIsolationV18HashSha256"
    "motion_isolation_v18_source_engine_sha256=$motionIsolationV18EngineSha256"
    "scroll_queue_v19_manifest=$scrollQueueV19ManifestName"
    "scroll_queue_v19_manifest_sha256=$scrollQueueV19ManifestSha256"
    "scroll_queue_v19_source_hash_manifest=$scrollQueueV19HashName"
    "scroll_queue_v19_source_hash_manifest_sha256=$scrollQueueV19HashSha256"
    "scroll_queue_v19_source_engine_sha256=$scrollQueueV19EngineSha256"
    "input_gate_v20_manifest=$inputGateV20ManifestName"
    "input_gate_v20_manifest_sha256=$inputGateV20ManifestSha256"
    "input_gate_v20_source_hash_manifest=$inputGateV20HashName"
    "input_gate_v20_source_hash_manifest_sha256=$inputGateV20HashSha256"
    "input_gate_v20_source_engine_sha256=$inputGateV20EngineSha256"
    "worker_microtask_fairness_v1_manifest=$workerMicrotaskFairnessV1ManifestName"
    "worker_microtask_fairness_v1_manifest_sha256=$workerMicrotaskFairnessV1ManifestSha256"
    "worker_microtask_fairness_v1_source_hash_manifest=$workerMicrotaskFairnessV1HashName"
    "worker_microtask_fairness_v1_source_hash_manifest_sha256=$workerMicrotaskFairnessV1HashSha256"
    "worker_microtask_fairness_v1_source_engine_sha256=$workerMicrotaskFairnessV1EngineSha256"
    "qnx_messageport_dispatch_v1_manifest=$qnxMessagePortDispatchV1ManifestName"
    "qnx_messageport_dispatch_v1_manifest_sha256=$qnxMessagePortDispatchV1ManifestSha256"
    "qnx_messageport_dispatch_v1_source_hash_manifest=$qnxMessagePortDispatchV1HashName"
    "qnx_messageport_dispatch_v1_source_hash_manifest_sha256=$qnxMessagePortDispatchV1HashSha256"
    "qnx_messageport_dispatch_v1_source_engine_sha256=$qnxMessagePortDispatchV1EngineSha256"
    "qnx_short_digest_v1_manifest=$qnxShortDigestV1ManifestName"
    "qnx_short_digest_v1_manifest_sha256=$qnxShortDigestV1ManifestSha256"
    "qnx_short_digest_v1_source_hash_manifest=$qnxShortDigestV1HashName"
    "qnx_short_digest_v1_source_hash_manifest_sha256=$qnxShortDigestV1HashSha256"
    "qnx_short_digest_v1_source_engine_sha256=$qnxShortDigestV1EngineSha256"
    "qnx_flat_shm_cache_v1_manifest=$qnxFlatShmCacheV1ManifestName"
    "qnx_flat_shm_cache_v1_manifest_sha256=$qnxFlatShmCacheV1ManifestSha256"
    "qnx_flat_shm_cache_v1_source_hash_manifest=$qnxFlatShmCacheV1HashName"
    "qnx_flat_shm_cache_v1_source_hash_manifest_sha256=$qnxFlatShmCacheV1HashSha256"
    "qnx_flat_shm_cache_v1_source_engine_sha256=$qnxFlatShmCacheV1EngineSha256"
    "jsc_o3_v1_manifest=$jscO3V1ManifestName"
    "jsc_o3_v1_manifest_sha256=$jscO3V1ManifestSha256"
    "jsc_o3_v1_source_hash_manifest=$jscO3V1HashName"
    "jsc_o3_v1_source_hash_manifest_sha256=$jscO3V1HashSha256"
    "jsc_o3_v1_source_engine_sha256=$jscO3V1EngineSha256"
    "qnx_arm_jit_gate_v1_manifest=$qnxArmJitGateV1ManifestName"
    "qnx_arm_jit_gate_v1_manifest_sha256=$qnxArmJitGateV1ManifestSha256"
    "qnx_arm_jit_gate_v1_source_hash_manifest=$qnxArmJitGateV1HashName"
    "qnx_arm_jit_gate_v1_source_hash_manifest_sha256=$qnxArmJitGateV1HashSha256"
    "qnx_arm_jit_gate_v1_source_engine_sha256=$qnxArmJitGateV1EngineSha256"
    "qnx_launch_failure_v1_manifest=$qnxLaunchFailureV1ManifestName"
    "qnx_launch_failure_v1_manifest_sha256=$qnxLaunchFailureV1ManifestSha256"
    "qnx_launch_failure_v1_source_hash_manifest=$qnxLaunchFailureV1HashName"
    "qnx_launch_failure_v1_source_hash_manifest_sha256=$qnxLaunchFailureV1HashSha256"
    "qnx_launch_failure_v1_source_engine_sha256=$qnxLaunchFailureV1EngineSha256"
    "ram_http_cache_default=on"
    "ram_http_cache_model_default=web-browser"
    "ram_http_cache_limit_mb_default=192"
    "scroll_animation_fallback=qnx-scrolling-thread-16ms-guard12"
    "runtime_webassembly_default=off"
    "jsc_jit_default=off"
    "jsc_llint_ics_default=off"
    "jsc_regexp_jit_default=off"
    "jsc_concurrent_gc_default=auto"
    "jsc_gc_markers_default=auto"
    "idle_frame_ms_default=33"
    "idle_animation_frame_ms_default=100"
    "page_animation_frame_ms_default=33"
    "interaction_page_animation_frame_ms_default=100"
    "settling_page_animation_frame_ms_default=66"
    "memory_cache_clear_mb_default=620"
    "memory_soft_suspend_mb_default=560"
    "memory_soft_resume_mb_default=620"
    "foreground_resume_grace_ms_default=30000"
    "telegram_worker_mode_default=main"
    "telegram_legacy_idb_cleanup_default=auto"
    "telegram_cold_idb_retry_default=off"
    "rich_ascii_input_default=site"
    "keyboard_interaction_default=on"
    "keyboard_interaction_ms_default=250"
    "e1_runtime_defaults=baseline-opt-in-process-restart"
    "webprocess_allocator_default=system"
    "mimalloc_collect_default=off"
    "worker_microtask_budget_default=0"
    "messageport_handler_coalescing_default=off"
    "style_dedup_cache_entries_default=1024"
    "selector_query_cache_entries_default=512"
    "dom_cache_preserve_hits_default=off"
    "large_image_async_visible_default=off"
    "loading_visible_tiles_only_default=on"
    "loading_style_frame_coalesce_default=off"
    "qnx_render_timer_fallback_default=off"
    "keyboard_priority_default=off"
    "keyboard_state_contract=384-bytes+3x128+offsets-0-128-256"
    "keyboard_attribution=newest-only-32ms-match-no-input-serialization"
    "keyboard_coverage=native-web-key-events-only-ime-and-js-bridge-excluded"
    "keyboard_bridge_policy=no-k1-prepublish-to-avoid-next-event-misattribution"
    "keyboard_state_failure=retry-3-publisher-disabled-engine-policy-cached-restart-required"
    "keyboard_event_match_ms_default=32"
    "keyboard_present_max_age_ms_default=1500"
    "keyboard_visible_paint_default=off"
    "keyboard_force_render_default=off"
    "keyboard_metrics_default=off"
    "keyboard_visible_tile_budget_default=2"
    "keyboard_page_animation_frame_ms_default=16"
    "webcore_phase_telemetry_default=off"
    "webcore_phase_report_ms_default=5000"
    "webcore_phase_output=webprocess-stderr-ram-opt-in"
    "indexeddb_policy_default=known-sites"
    "slack_ua_default=supported-safari"
    "slack_cdn_fallback_default=block-after-load-finished"
    "recaptcha_math_compat_default=off"
    "recaptcha_worker_mode_default=native"
    "recaptcha_handshake_timeout_ms_default=60000"
    "progressive_white_loading_default=on"
    "loading_cover_surface_ack=v4"
    "async_scroll_overlay_default=on"
    "kinetic_scroll_default=native"
    "kinetic_capture_ms_default=160"
    "kinetic_velocity_gain_default=1.55"
    "kinetic_friction_default=2.65"
    "kinetic_max_velocity_default=3400"
    "kinetic_max_duration_ms_default=4000"
    "kinetic_stale_timeout_ms_default=5000"
    "trackpad_kinetic_idle_ms_default=96"
    "trackpad_capture_horizon_ms_default=160"
    "trackpad_resample_decay_default=0.65"
    "memory_resource_cache_mb_default=128"
    "nicosia_painting_threads_default=2"
    "painting_outstanding_cap_default=2"
    "texture_budget_mb_default=160"
    "texture_budget_range_mb=64..256"
    "scroll_priority_active_version=$activeScrollVersion"
    "scroll_priority_active_profile=$activeScrollProfile"
    "scroll_priority_active_manifest=$activeScrollManifestName"
    "scroll_priority_active_manifest_sha256=$activeScrollManifestSha256"
    "scroll_priority_active_source_hash_manifest=$activeScrollSourceHashManifestName"
    "scroll_priority_active_source_hash_manifest_sha256=$activeScrollSourceHashManifestSha256"
    "scroll_priority_active_source_engine_sha256=$activeScrollSourceEngineSha256"
    "scroll_priority_active_staged_hash_manifest=$activeScrollStagedHashManifestName"
    "scroll_priority_active_staged_hash_manifest_sha256=$activeScrollStagedHashManifestSha256"
    "scroll_priority_active_staged_engine_sha256=$activeScrollStagedEngineSha256"
    "scroll_raster_fast_threshold_default=0.70"
    "scroll_raster_fast_interval_ms_default=64"
    "scroll_raster_slow_interval_ms_default=32"
    "scroll_direct_tiles=0"
    "scroll_kinetic_visible_tiles=1"
    "scroll_raster_legacy_active_tiles_default=1"
    "scroll_raster_idle_tiles_default=3"
    "scroll_raster_idle_tiles_max=4"
    "scroll_raster_recovery_interval_ms_default=16"
    "idle_upload_tiles_default=3"
    "idle_upload_tiles_max=4"
    "idle_prepaint_viewports_default=$(if ($BuildId -ge 260) { 2 } else { 3 })"
    "idle_prepaint_viewports_mid=$(if ($BuildId -ge 260) { 4 } else { 6 })"
    "idle_prepaint_viewports_max=$(if ($BuildId -ge 260) { 6 } else { 10 })"
    "touch_tap_mode_default=wpe-touch"
    "touch_tap_slop_px_default=2"
    "touch_click_slop_px=8"
    "media_video_frame_pacing_default=on"
    "media_video_frame_ms_default=25"
    "media_video_frame_coalescing_default=off"
    "media_video_max_lateness_ms_default=50"
    $(if ($BuildId -ge 217) {
        "media_video_codec_policy_default=h264-only"
    })
    "youtube_mobile_mode_default=on"
    "webapp_overlay_chrome_default=on"
    "internal_webapp_scrollbar=hidden"
    "slack_captcha_probe_default=off"
    "trackpad_scroll_scale_default=135"
    "trackpad_dispatch_ms_default=8"
) | Set-Content -Encoding ASCII (Join-Path $staging 'lib\build-provenance\PACKAGE_INPUTS.txt')

$manifest = Join-Path $staging 'lib\build-provenance\runtime-windows-sha256.txt'
Get-ChildItem $staging -Recurse -File |
    Where-Object FullName -NE $manifest |
    Sort-Object FullName | ForEach-Object {
    $hash = (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLowerInvariant()
    $relative = $_.FullName.Substring($staging.Length + 1).Replace('\', '/')
    "$hash  $relative"
} | Set-Content -Encoding ASCII $manifest

. C:\bb10dev\_scripts\bb10-env.ps1
Push-Location $root
try {
    Assert-AppSourcePinned
    if ($null -eq $sourceDescriptorText) {
        throw 'Pinned BAR descriptor content was not retained'
    }
    $descriptorText = $sourceDescriptorText
    if ([Regex]::Matches($descriptorText,
            '<env\s+var="LLVM_PROFILE_FILE"\b').Count -ne 0) {
        throw 'Source BAR descriptor must not contain LLVM_PROFILE_FILE'
    }
    $descriptorLibraryEnv =
        '<env var="LD_LIBRARY_PATH" value="app/native/lib"/>'
    if ([Regex]::Matches($descriptorText,
            [regex]::Escape($descriptorLibraryEnv)).Count -ne 1) {
        throw 'BAR descriptor must contain exactly one LD_LIBRARY_PATH anchor'
    }
    if ($BuildId -ge 262) {
        $integrationAssetRow =
            '    <asset path="assets/browser-integration.js">assets/browser-integration.js</asset>'
        $commonAssetRow =
            '    <asset path="assets/browser-common.js">assets/browser-common.js</asset>'
        $siteCompatAssetRow =
            '    <asset path="assets/browser-site-compat.js">assets/browser-site-compat.js</asset>'
        $integrationAssetCount = [Regex]::Matches(
            $descriptorText,
            [regex]::Escape($integrationAssetRow)).Count
        $commonAssetCount = [Regex]::Matches(
            $descriptorText,
            [regex]::Escape($commonAssetRow)).Count
        $siteCompatAssetCount = [Regex]::Matches(
            $descriptorText,
            [regex]::Escape($siteCompatAssetRow)).Count
        if ($integrationAssetCount -ne 1 -or
                $commonAssetCount -notin @(0, 1) -or
                $siteCompatAssetCount -notin @(0, 1) -or
                $commonAssetCount -ne $siteCompatAssetCount) {
            throw (
                'B262 source descriptor split-asset contract mismatch: ' +
                "integration=$integrationAssetCount " +
                "common=$commonAssetCount site_compat=$siteCompatAssetCount"
            )
        }
        if ($commonAssetCount -eq 0) {
            $descriptorLineEnding = if ($descriptorText.Contains("`r`n")) {
                "`r`n"
            } else {
                "`n"
            }
            $descriptorText = $descriptorText.Replace(
                $integrationAssetRow,
                $integrationAssetRow + $descriptorLineEnding +
                    $commonAssetRow + $descriptorLineEnding +
                    $siteCompatAssetRow)
        }
        if ([Regex]::Matches(
                $descriptorText,
                [regex]::Escape($commonAssetRow)).Count -ne 1 -or
                [Regex]::Matches(
                    $descriptorText,
                    [regex]::Escape($siteCompatAssetRow)).Count -ne 1) {
            throw 'B262 descriptor must contain each split asset exactly once'
        }
    }
    if ($RequireE2PgoGenerate) {
        $descriptorPgoEnv =
            "    <env var=`"LLVM_PROFILE_FILE`" value=`"$pgoProfileFile`"/>"
        $descriptorText = $descriptorText.Replace(
            $descriptorLibraryEnv,
            "$descriptorLibraryEnv`r`n$descriptorPgoEnv")
    }
    $descriptorText = $descriptorText.Replace(
        'path="staging/',
        "path=`"$stagingLeaf/")
    $descriptorText = $descriptorText.Replace(
        'path="assets/',
        "path=`"$stagingLeaf/assets/")
    $descriptorText = $descriptorText.Replace(
        'path="licenses/',
        "path=`"$stagingLeaf/licenses/")
    $descriptorText = $descriptorText.Replace(
        'path="icon-debug.png"',
        "path=`"$stagingLeaf/icon-debug.png`"")
    $descriptorText = $descriptorText.Replace(
        'path="icon-release.png"',
        "path=`"$stagingLeaf/icon-release.png`"")
    if ($BuildId -gt 0) {
        if ([Regex]::Matches($descriptorText,
                '<buildId>[0-9]+</buildId>').Count -ne 1) {
            throw 'BAR descriptor must contain exactly one numeric buildId'
        }
        $descriptorText = [Regex]::Replace($descriptorText,
            '<buildId>[0-9]+</buildId>', "<buildId>$BuildId</buildId>")
    }
    $buildIdMatch = [Regex]::Match($descriptorText,
        '<buildId>([0-9]+)</buildId>')
    if (-not $buildIdMatch.Success) {
        throw 'BAR descriptor has no numeric buildId'
    }
    $effectiveBuildId = [int]$buildIdMatch.Groups[1].Value
    if ($BuildFlavor -eq 'Debug') {
        $descriptorText = $descriptorText.Replace(
            '<id>com.example.BB10Browser44</id>',
            '<id>com.example.BB10Browser44Debug</id>')
        $descriptorText = $descriptorText.Replace(
            '<name>BB10Browser44</name>',
            '<name>BB10Browser44 Debug</name>')
        $descriptorText = $descriptorText.Replace(
            '<image>icon-release.png</image>',
            '<image>icon-debug.png</image>')
    }
    $descriptorPgoMatches = [Regex]::Matches(
        $descriptorText,
        '<env\s+var="LLVM_PROFILE_FILE"\s+value="([^"]+)"\s*/>')
    if ($RequireE2PgoGenerate) {
        if ($descriptorPgoMatches.Count -ne 1 -or
                $descriptorPgoMatches[0].Groups[1].Value -cne
                    $pgoProfileFile) {
            throw 'Generated E2 descriptor has an invalid LLVM_PROFILE_FILE'
        }
    } elseif ($descriptorPgoMatches.Count -ne 0) {
        throw 'LLVM_PROFILE_FILE must be absent from E1/E3 descriptors'
    }
    [IO.File]::WriteAllText($packageDescriptor, $descriptorText,
        [Text.UTF8Encoding]::new($false))
    $packageDescriptorSha256 = (Get-FileHash -Algorithm SHA256 `
        $packageDescriptor).Hash.ToLowerInvariant()
    $descriptorForPackage = $packageDescriptorName
    $packageArgs = @('-package', $barPath, $descriptorForPackage)
    & blackberry-nativepackager @packageArgs
    if ($LASTEXITCODE -ne 0) { throw 'BAR packaging failed' }
    & (Join-Path $PSScriptRoot 'Audit-WPE2444Bar.ps1') `
        -BarRel $OutputBar -StagingDir $staging `
        -ExpectedBuildId $effectiveBuildId -ExpectedFlavor $BuildFlavor `
        -RequireScrollPriorityV12:$RequireScrollPriorityV12 `
        -RequireQnxInteractiveQoSV13:$RequireQnxInteractiveQoSV13 `
        -RequireKineticRecoveryV14:$RequireKineticRecoveryV14 `
        -RequireIdleCompositorV15:$RequireIdleCompositorV15 `
        -RequireKineticProgressV16:$RequireKineticProgressV16 `
        -RequireInputPriorityV17:$RequireInputPriorityV17 `
        -RequireMotionIsolationV18:$RequireMotionIsolationV18 `
        -RequireScrollQueueV19:$RequireScrollQueueV19 `
        -RequireInputGateV20:$RequireInputGateV20 `
        -RequireWorkerMicrotaskFairnessV1:$RequireWorkerMicrotaskFairnessV1 `
        -RequireQnxMessagePortDispatchV1:$RequireQnxMessagePortDispatchV1 `
        -RequireQnxShortDigestV1:$RequireQnxShortDigestV1 `
        -RequireQnxFlatShmCacheV1:$RequireQnxFlatShmCacheV1 `
        -RequireJscO3V1:$RequireJscO3V1 `
        -RequireQnxArmJitGateV1:$RequireQnxArmJitGateV1 `
        -RequireQnxLaunchFailureV1:$RequireQnxLaunchFailureV1 `
        -RequireQnxSoftfpJitAbiV1:$RequireQnxSoftfpJitAbiV1 `
        -RequireE1Integrated:$RequireE1Integrated `
        -RequireE1AppOnlyHotBaseline:$RequireE1AppOnlyHotBaseline `
        -RequireE2PgoGenerate:$RequireE2PgoGenerate `
        -RequireE3PgoUse:$RequireE3PgoUse `
        -PgoSession $PgoSession `
        -PgoOutputStorage $PgoOutputStorage `
        -ExpectedHotBaselineSettingsSha256Override `
            $internalAuditSettingsSha256Override `
        -ExpectedHotBaselineSettingsBytesOverride `
            $internalAuditSettingsBytesOverride `
        -IntermediateE3AppBase:$IntermediateE3AppBase
}
finally {
    Pop-Location
    if (Test-Path -LiteralPath $packageDescriptor) {
        $descriptorToRemove =
            (Resolve-Path -LiteralPath $packageDescriptor).Path
        if ($descriptorToRemove -cne
                [IO.Path]::GetFullPath($packageDescriptor) -or
                (Split-Path $descriptorToRemove -Leaf) -cne
                    $packageDescriptorName) {
            throw "Refusing to remove an unexpected generated descriptor: $descriptorToRemove"
        }
        Remove-Item -Force -LiteralPath $descriptorToRemove
    }
}

$barHash = (Get-FileHash -Algorithm SHA256 $barPath).Hash
$engineFile = Join-Path $staging 'lib\libWPEWebKit-2.0.so.1'
$settingsFile = Join-Path $staging 'data\settings.conf'
$entryFile = Join-Path $staging 'BB10Browser44'
$provenance = [pscustomobject]@{
    app_commit = $appCommit
    runtime_app_version = $runtimeAppVersion
    package_profile = $packageAppVersion
    scroll_state_publication = 'fixed-slot-223-v10'
    axis_timestamp = 'strict-monotonic-r1'
    trackpad_resampler = 'group96-capture160-nearest-residual-webcore-handoff-r7'
    input_scheduler = 'bounded-glib-main-loop-r1'
    compact_chrome_geometry = 'translate-crop-native-r2+internal-webapp-overlay-r1'
    foreground_wake = $foregroundWakeProfile
    signal_shutdown = $signalShutdownProfile
    telegram_stall_watchdog = 'ui8+bootstrap3x30s+worker2x60s+probe20s-r2'
    ram_cache_policy = 'session-only+qnx-reopen-scan+clear-http-dom-on-telegram-stall-r2'
    build_id = $effectiveBuildId
    artifact_volume = $ArtifactVolume
    deps_volume = $DepsVolume
    e3_artifact_label_contract = $e3ArtifactLabelContract
    e3_artifact_volume_owner = $e3ArtifactVolumeOwner
    e3_artifact_tool_archive_sha256 = $e3ArtifactToolArchiveSha256
    runtime_volume = $RuntimeVolume
    container_image = $image
    container_image_id = $containerImageId
    tls_runtime_root = $TlsRuntimeRoot
    tls_manifest_sha256 = $tlsManifestHash
    staging_dir = $staging
    build_flavor = $BuildFlavor
    diagnostic_profile = $diagnosticProfile
    package_descriptor_name = $packageDescriptorName
    package_descriptor_entry = $packageDescriptorEntry
    require_webassembly = [bool]$RequireWebAssembly
    require_brotli = [bool]$RequireBrotli
    require_worker_runtime_r2 = [bool]$RequireWorkerRuntimeR2
    require_scroll_priority_v12 = [bool]$RequireScrollPriorityV12
    require_qnx_interactive_qos_v13 = [bool]$RequireQnxInteractiveQoSV13
    require_kinetic_recovery_v14 = [bool]$RequireKineticRecoveryV14
    require_idle_compositor_v15 = [bool]$RequireIdleCompositorV15
    require_kinetic_progress_v16 = [bool]$RequireKineticProgressV16
    require_input_priority_v17 = [bool]$RequireInputPriorityV17
    require_motion_isolation_v18 = [bool]$RequireMotionIsolationV18
    require_scroll_queue_v19 = [bool]$RequireScrollQueueV19
    require_input_gate_v20 = [bool]$RequireInputGateV20
    require_worker_microtask_fairness_v1 = [bool]$RequireWorkerMicrotaskFairnessV1
    require_qnx_messageport_dispatch_v1 = [bool]$RequireQnxMessagePortDispatchV1
    require_qnx_short_digest_v1 = [bool]$RequireQnxShortDigestV1
    require_qnx_flat_shm_cache_v1 = [bool]$RequireQnxFlatShmCacheV1
    require_jsc_o3_v1 = [bool]$RequireJscO3V1
    require_qnx_arm_jit_gate_v1 = [bool]$RequireQnxArmJitGateV1
    require_qnx_launch_failure_v1 = [bool]$RequireQnxLaunchFailureV1
    require_qnx_softfp_jit_abi_v1 = [bool]$RequireQnxSoftfpJitAbiV1
    require_e1_integrated = [bool]$RequireE1Integrated
    require_e1_app_only_hot_baseline =
        [bool]$RequireE1AppOnlyHotBaseline
    require_e2_pgo_generate = [bool]$RequireE2PgoGenerate
    require_e3_pgo_use = [bool]$RequireE3PgoUse
    pgo_stage = $pgoStage
    pgo_mode = $pgoMode
    pgo_profile_pattern = $pgoProfilePattern
    pgo_session = $pgoSessionValue
    pgo_profile_file = $pgoProfileFile
    profile_runtime_sha256 = $pgoProfileRuntimeSha256
    profdata_sha256 = $profdataSha256
    e3_pgo_profile_input_manifest = $e3PgoProfileInputManifestName
    e3_pgo_profile_input_manifest_sha256 = `
        $e3PgoProfileInputManifestSha256
    parent_e1_git_head = $parentE1GitHead
    parent_e1_webkit_sha256 = $parentE1WebKitSha256
    parent_e1_build_manifest_sha256 = `
        $parentE1BuildManifestSha256
    parent_e1_artifact_gate_sha256 = `
        $parentE1ArtifactGateSha256
    pgo_parent_e1_artifact_volume = `
        $pgoParentE1ArtifactVolumeRecorded
    pgo_parent_e1_lineage_overlay = `
        $pgoParentE1LineageOverlayName
    pgo_parent_e1_lineage_overlay_sha256 = `
        $pgoParentE1LineageOverlaySha256
    parent_e2_webkit_sha256 = $parentE2WebKitSha256
    parent_e2_staged_webkit_sha256 = $parentE2StagedWebKitSha256
    parent_e2_build_manifest_sha256 = `
        $parentE2BuildManifestSha256
    parent_e2_artifact_gate_sha256 = `
        $parentE2ArtifactGateSha256
    parent_e2_allocator_evidence_sha256 = `
        $parentE2AllocatorEvidenceSha256
    pgo_stage_manifest = $pgoStageManifestName
    pgo_stage_manifest_sha256 = $pgoStageManifestSha256
    pgo_stage_artifact_gate = $pgoStageArtifactGateName
    pgo_stage_artifact_gate_sha256 = $pgoStageArtifactGateSha256
    pgo_stage_complete = $pgoStageCompleteName
    pgo_stage_complete_sha256 = $pgoStageCompleteSha256
    pgo_stage_complete_status = $pgoStageCompleteStatus
    pgo_stage_complete_hash_chain = $pgoStageCompleteHashChain
    pgo_stage_rebuild_state = $pgoStageRebuildStateName
    pgo_stage_rebuild_state_sha256 = $pgoStageRebuildStateSha256
    pgo_stage_library_hash_manifest = $pgoStageLibraryHashName
    pgo_stage_library_hash_manifest_sha256 = $pgoStageLibraryHashSha256
    pgo_stage_source_engine_sha256 = $pgoSourceEngineSha256
    pgo_stage_staged_hash_manifest = $pgoStageStagedHashName
    pgo_stage_staged_hash_manifest_sha256 = $pgoStageStagedHashSha256
    pgo_stage_staged_engine_sha256 = $pgoStagedEngineSha256
    pgo_stage_tools_hash_manifest = $pgoStageToolsHashName
    pgo_stage_tools_hash_manifest_sha256 = `
        $pgoStageToolsHashSha256
    pgo_tool_bundle_sha256 = $pgoToolBundleSha256
    pgo_active_authority = $pgoActiveAuthority
    e2_repair_volume_owner = $e2RepairVolumeOwner
    e2_parent_r3_volume_owner = $e2ParentR3VolumeOwner
    e2_repair_shell_sha256 = $e2RepairShellSha256
    e2_repair_complete = $e2RepairCompleteName
    e2_repair_complete_sha256 = $e2RepairCompleteSha256
    e2_repair_profile = $e2RepairProfile
    e2_repair_source_tree_sha256 = $e2RepairSourceTreeSha256
    e2_repair_build_checkpoint_sha256 = `
        $e2RepairBuildCheckpointSha256
    e2_repair_active_engine_sha256 = $e2RepairActiveEngineSha256
    e2_repair_active_web_process_sha256 = `
        $e2RepairActiveWebProcessSha256
    e2_repair_active_network_process_sha256 = `
        $e2RepairActiveNetworkProcessSha256
    e2_repair_active_injected_bundle_sha256 = `
        $e2RepairActiveInjectedBundleSha256
    e2_repair_parent_r3_evidence_index = `
        $e2RepairParentR3EvidenceIndexName
    e2_repair_parent_r3_evidence_index_sha256 = `
        $e2RepairParentR3EvidenceIndexSha256
    e2_repair_parent_r3_archive_entry_count = `
        $e2RepairParentR3ArchiveEntryCount
    e2_repair_parent_r3_archive_tree_sha256 = `
        $e2RepairParentR3ArchiveTreeSha256
    e2_repair_tool_git_head = $e2RepairToolGitHead
    e2_repair_tool_tree = $e2RepairToolTree
    e2_repair_tool_bundle_sha256 = $e2RepairToolBundleSha256
    e2_repair_tool_archive_sha256 = $e2RepairToolArchiveSha256
    e2_repair_engine_recompiled = $e2RepairEngineRecompiled
    e2_repair_engine_relinked = $e2RepairEngineRelinked
    e2_repair_explicit_profile_dump = $e2RepairExplicitProfileDump
    e2_parent_r3_evidence_role = $e2ParentR3EvidenceRole
    e2_parent_r3_profile = $e2ParentR3Profile
    e2_parent_r3_engine_sha256 = $e2ParentR3EngineSha256
    e2_parent_r3_web_process_sha256 = $e2ParentR3WebProcessSha256
    e2_parent_r3_network_process_sha256 = `
        $e2ParentR3NetworkProcessSha256
    e2_parent_r3_build_manifest = $e2ParentR3BuildManifestName
    e2_parent_r3_build_manifest_sha256 = `
        $e2ParentR3BuildManifestSha256
    e2_parent_r3_artifact_gate = $e2ParentR3ArtifactGateName
    e2_parent_r3_artifact_gate_sha256 = `
        $e2ParentR3ArtifactGateSha256
    e2_parent_r3_complete = $e2ParentR3CompleteName
    e2_parent_r3_complete_sha256 = $e2ParentR3CompleteSha256
    e2_parent_r3_postbuild = $e2ParentR3PostbuildName
    e2_parent_r3_postbuild_sha256 = $e2ParentR3PostbuildSha256
    e2_parent_r3_library_hash_manifest = $e2ParentR3LibraryHashName
    e2_parent_r3_library_hash_manifest_sha256 = `
        $e2ParentR3LibraryHashSha256
    e2_parent_r3_tools_hash_manifest = $e2ParentR3ToolsHashName
    e2_parent_r3_tools_hash_manifest_sha256 = `
        $e2ParentR3ToolsHashSha256
    e2_parent_r3_component_hash_policy = `
        $e2ParentR3ComponentHashPolicy
    pgo_compiled_tool_git_head = $pgoCompiledToolGitHead
    pgo_compiled_tool_tree = $pgoCompiledToolTree
    pgo_compiled_tool_bundle_sha256 = `
        $pgoCompiledToolBundleSha256
    pgo_compiled_tool_archive_sha256 = `
        $pgoCompiledToolArchiveSha256
    pgo_validator_tool_git_head = $pgoValidatorToolGitHead
    pgo_validator_tool_tree = $pgoValidatorToolTree
    pgo_validator_tool_bundle_sha256 = `
        $pgoValidatorToolBundleSha256
    pgo_validator_tool_archive_sha256 = `
        $pgoValidatorToolArchiveSha256
    pgo_engine_recompiled_during_finalization = `
        $pgoEngineRecompiledDuringFinalization
    e2_postbuild_finalization_manifest = `
        $e2PostbuildFinalizationManifestName
    e2_postbuild_finalization_manifest_sha256 = `
        $e2PostbuildFinalizationManifestSha256
    pgo_profile_promotion_schema = $pgoProfilePromotionSchema
    collection_mode = $pgoCollectionMode
    collection_policy = $pgoCollectionPolicy
    promotion_scope = $pgoPromotionScope
    canonical_promotion_allowed = $pgoCanonicalPromotionAllowed
    release_candidate_merge_eligible = `
        $pgoReleaseCandidateMergeEligible
    debug_candidate_merge_eligible = `
        $pgoDebugCandidateMergeEligible
    explicit_unattended_promotion_authorized = `
        $pgoExplicitUnattendedPromotionAuthorized
    promotion_authorization = $pgoPromotionAuthorization
    interaction_scope = $pgoInteractionScope
    operator_interaction_requested = `
        $pgoOperatorInteractionRequested
    manual_attestation_required = $pgoManualAttestationRequired
    collector_input_injected = $pgoCollectorInputInjected
    physical_user_interaction_observed = `
        $pgoPhysicalUserInteractionObserved
    navigation_completion_verified = `
        $pgoNavigationCompletionVerified
    local_fixture_in_page_synthetic_events = `
        $pgoLocalFixtureInPageSyntheticEvents
    jit_training_policy = $pgoJitTrainingPolicy
    jit_tier = $pgoJitTier
    jit_baseline_threshold = $pgoJitBaselineThreshold
    jit_dfg = $pgoJitDfg
    jit_concurrent = $pgoJitConcurrent
    jit_regexp = $pgoJitRegexp
    hot_baseline_settings_sha256 = $hotBaselineSettingsSha256
    hot_baseline_settings_bytes = $hotBaselineSettingsBytes
    e1_app_only_runtime_jit_overlay = $e1AppOnlyRuntimeJitOverlay
    e1_app_only_runtime_jit_policy = $e1AppOnlyRuntimeJitPolicy
    e1_app_only_runtime_jsc_jit = $e1AppOnlyRuntimeJscJit
    e1_app_only_runtime_jsc_concurrent_jit =
        $e1AppOnlyRuntimeJscConcurrentJit
    e1_app_only_runtime_jsc_regexp_jit =
        $e1AppOnlyRuntimeJscRegexpJit
    e1_app_only_runtime_jsc_baseline_threshold =
        $e1AppOnlyRuntimeJscBaselineThreshold
    e1_app_only_runtime_jsc_jit_scale =
        $e1AppOnlyRuntimeJscJitScale
    e1_app_only_runtime_jsc_ram = $e1AppOnlyRuntimeJscRam
    e3_runtime_jit_overlay = $e3RuntimeJitOverlay
    e3_runtime_jit_policy = $e3RuntimeJitPolicy
    e3_runtime_jsc_jit = $e3RuntimeJscJit
    e3_runtime_jsc_concurrent_jit = $e3RuntimeJscConcurrentJit
    e3_runtime_jsc_regexp_jit = $e3RuntimeJscRegexpJit
    e3_runtime_jsc_baseline_threshold = `
        $e3RuntimeJscBaselineThreshold
    e3_runtime_jsc_jit_scale = $e3RuntimeJscJitScale
    e3_runtime_jsc_ram = $e3RuntimeJscRam
    jsc_ram_mb = $pgoJscRamMb
    ram_http_cache_limit_mb = $pgoRamHttpCacheLimitMb
    memory_resource_cache_mb = $pgoMemoryResourceCacheMb
    page_cache = $pgoPageCache
    pgo_shipped_elf_count = $pgoShippedElfCount
    pgo_validated_elf_count = $pgoValidatedElfCount
    pgo_allocator_policy = $pgoAllocatorPolicy
    pgo_allocator_evidence = $pgoAllocatorEvidenceRecordedName
    pgo_allocator_evidence_sha256 = $pgoAllocatorEvidenceSha256
    pgo_allocator_evidence_role = $pgoAllocatorEvidenceRole
    package_descriptor_sha256 = $packageDescriptorSha256
    e1_integrated_manifest = $e1ManifestName
    e1_integrated_manifest_sha256 = $e1ManifestSha256
    e1_integrated_artifact_gate = $e1ArtifactGateName
    e1_integrated_artifact_gate_sha256 = $e1ArtifactGateSha256
    e1_integrated_library_hash_manifest = $e1LibraryHashName
    e1_integrated_library_hash_manifest_sha256 = $e1LibraryHashSha256
    e1_integrated_source_engine_sha256 = $e1CandidateSha256
    e1_runtime_defaults = 'baseline-opt-in-process-restart'
    webprocess_allocator_default = 'system'
    mimalloc_collect_default = 'off'
    worker_microtask_budget_default = 0
    messageport_handler_coalescing_default = 'off'
    style_dedup_cache_entries_default = 1024
    selector_query_cache_entries_default = 512
    dom_cache_preserve_hits_default = 'off'
    large_image_async_visible_default = 'off'
    loading_visible_tiles_only_default = 'on'
    loading_style_frame_coalesce_default = 'off'
    qnx_render_timer_fallback_default = 'off'
    keyboard_priority_default = 'off'
    keyboard_state_contract = '384-bytes+3x128+offsets-0-128-256'
    keyboard_attribution = 'newest-only-32ms-match-no-input-serialization'
    keyboard_coverage = 'native-web-key-events-only-ime-and-js-bridge-excluded'
    keyboard_bridge_policy = 'no-k1-prepublish-to-avoid-next-event-misattribution'
    keyboard_state_failure = 'retry-3-publisher-disabled-engine-policy-cached-restart-required'
    keyboard_event_match_ms_default = 32
    keyboard_present_max_age_ms_default = 1500
    keyboard_visible_paint_default = 'off'
    keyboard_force_render_default = 'off'
    keyboard_metrics_default = 'off'
    keyboard_visible_tile_budget_default = 2
    keyboard_page_animation_frame_ms_default = 16
    webcore_phase_telemetry_default = 'off'
    webcore_phase_report_ms_default = 5000
    webcore_phase_output = 'webprocess-stderr-ram-opt-in'
    qnx_interactive_qos_default = 'on'
    qnx_interactive_priority_default = 11
    qnx_interactive_fifo_default = 'on'
    qnx_interactive_v13_manifest = $qnxInteractiveV13ManifestName
    qnx_interactive_v13_manifest_sha256 = $qnxInteractiveV13ManifestSha256
    qnx_interactive_v13_source_hash_manifest = $qnxInteractiveV13HashName
    qnx_interactive_v13_source_hash_manifest_sha256 = `
        $qnxInteractiveV13HashSha256
    qnx_interactive_v13_source_engine_sha256 = $qnxInteractiveV13EngineSha256
    kinetic_recovery_v14_manifest = $kineticRecoveryV14ManifestName
    kinetic_recovery_v14_manifest_sha256 = $kineticRecoveryV14ManifestSha256
    kinetic_recovery_v14_source_hash_manifest = $kineticRecoveryV14HashName
    kinetic_recovery_v14_source_hash_manifest_sha256 = `
        $kineticRecoveryV14HashSha256
    kinetic_recovery_v14_source_engine_sha256 = $kineticRecoveryV14EngineSha256
    idle_compositor_v15_manifest = $idleCompositorV15ManifestName
    idle_compositor_v15_manifest_sha256 = $idleCompositorV15ManifestSha256
    idle_compositor_v15_source_hash_manifest = $idleCompositorV15HashName
    idle_compositor_v15_source_hash_manifest_sha256 = `
        $idleCompositorV15HashSha256
    idle_compositor_v15_source_engine_sha256 = $idleCompositorV15EngineSha256
    kinetic_progress_v16_manifest = $kineticProgressV16ManifestName
    kinetic_progress_v16_manifest_sha256 = $kineticProgressV16ManifestSha256
    kinetic_progress_v16_source_hash_manifest = $kineticProgressV16HashName
    kinetic_progress_v16_source_hash_manifest_sha256 = `
        $kineticProgressV16HashSha256
    kinetic_progress_v16_source_engine_sha256 = `
        $kineticProgressV16EngineSha256
    input_priority_v17_manifest = $inputPriorityV17ManifestName
    input_priority_v17_manifest_sha256 = $inputPriorityV17ManifestSha256
    input_priority_v17_source_hash_manifest = $inputPriorityV17HashName
    input_priority_v17_source_hash_manifest_sha256 = `
        $inputPriorityV17HashSha256
    input_priority_v17_source_engine_sha256 = `
        $inputPriorityV17EngineSha256
    motion_isolation_v18_manifest = $motionIsolationV18ManifestName
    motion_isolation_v18_manifest_sha256 = $motionIsolationV18ManifestSha256
    motion_isolation_v18_source_hash_manifest = $motionIsolationV18HashName
    motion_isolation_v18_source_hash_manifest_sha256 = `
        $motionIsolationV18HashSha256
    motion_isolation_v18_source_engine_sha256 = `
        $motionIsolationV18EngineSha256
    scroll_queue_v19_manifest = $scrollQueueV19ManifestName
    scroll_queue_v19_manifest_sha256 = $scrollQueueV19ManifestSha256
    scroll_queue_v19_source_hash_manifest = $scrollQueueV19HashName
    scroll_queue_v19_source_hash_manifest_sha256 = `
        $scrollQueueV19HashSha256
    scroll_queue_v19_source_engine_sha256 = `
        $scrollQueueV19EngineSha256
    input_gate_v20_manifest = $inputGateV20ManifestName
    input_gate_v20_manifest_sha256 = $inputGateV20ManifestSha256
    input_gate_v20_source_hash_manifest = $inputGateV20HashName
    input_gate_v20_source_hash_manifest_sha256 = `
        $inputGateV20HashSha256
    input_gate_v20_source_engine_sha256 = `
        $inputGateV20EngineSha256
    worker_microtask_fairness_v1_manifest = `
        $workerMicrotaskFairnessV1ManifestName
    worker_microtask_fairness_v1_manifest_sha256 = `
        $workerMicrotaskFairnessV1ManifestSha256
    worker_microtask_fairness_v1_source_hash_manifest = `
        $workerMicrotaskFairnessV1HashName
    worker_microtask_fairness_v1_source_hash_manifest_sha256 = `
        $workerMicrotaskFairnessV1HashSha256
    worker_microtask_fairness_v1_source_engine_sha256 = `
        $workerMicrotaskFairnessV1EngineSha256
    qnx_messageport_dispatch_v1_manifest = `
        $qnxMessagePortDispatchV1ManifestName
    qnx_messageport_dispatch_v1_manifest_sha256 = `
        $qnxMessagePortDispatchV1ManifestSha256
    qnx_messageport_dispatch_v1_source_hash_manifest = `
        $qnxMessagePortDispatchV1HashName
    qnx_messageport_dispatch_v1_source_hash_manifest_sha256 = `
        $qnxMessagePortDispatchV1HashSha256
    qnx_messageport_dispatch_v1_source_engine_sha256 = `
        $qnxMessagePortDispatchV1EngineSha256
    qnx_short_digest_v1_manifest = $qnxShortDigestV1ManifestName
    qnx_short_digest_v1_manifest_sha256 = $qnxShortDigestV1ManifestSha256
    qnx_short_digest_v1_source_hash_manifest = $qnxShortDigestV1HashName
    qnx_short_digest_v1_source_hash_manifest_sha256 = `
        $qnxShortDigestV1HashSha256
    qnx_short_digest_v1_source_engine_sha256 = $qnxShortDigestV1EngineSha256
    qnx_flat_shm_cache_v1_manifest = $qnxFlatShmCacheV1ManifestName
    qnx_flat_shm_cache_v1_manifest_sha256 = $qnxFlatShmCacheV1ManifestSha256
    qnx_flat_shm_cache_v1_source_hash_manifest = $qnxFlatShmCacheV1HashName
    qnx_flat_shm_cache_v1_source_hash_manifest_sha256 = `
        $qnxFlatShmCacheV1HashSha256
    qnx_flat_shm_cache_v1_source_engine_sha256 = $qnxFlatShmCacheV1EngineSha256
    jsc_o3_v1_manifest = $jscO3V1ManifestName
    jsc_o3_v1_manifest_sha256 = $jscO3V1ManifestSha256
    jsc_o3_v1_source_hash_manifest = $jscO3V1HashName
    jsc_o3_v1_source_hash_manifest_sha256 = $jscO3V1HashSha256
    jsc_o3_v1_source_engine_sha256 = $jscO3V1EngineSha256
    qnx_arm_jit_gate_v1_manifest = $qnxArmJitGateV1ManifestName
    qnx_arm_jit_gate_v1_manifest_sha256 = $qnxArmJitGateV1ManifestSha256
    qnx_arm_jit_gate_v1_source_hash_manifest = $qnxArmJitGateV1HashName
    qnx_arm_jit_gate_v1_source_hash_manifest_sha256 = `
        $qnxArmJitGateV1HashSha256
    qnx_arm_jit_gate_v1_source_engine_sha256 = $qnxArmJitGateV1EngineSha256
    qnx_softfp_jit_abi_v1_manifest = $qnxSoftfpJitV1ManifestName
    qnx_softfp_jit_abi_v1_manifest_sha256 = $qnxSoftfpJitV1ManifestSha256
    qnx_softfp_jit_abi_v1_source_engine_sha256 = $qnxSoftfpJitV1EngineSha256
    qnx_launch_failure_v1_manifest = $qnxLaunchFailureV1ManifestName
    qnx_launch_failure_v1_manifest_sha256 = $qnxLaunchFailureV1ManifestSha256
    qnx_launch_failure_v1_source_hash_manifest = $qnxLaunchFailureV1HashName
    qnx_launch_failure_v1_source_hash_manifest_sha256 = `
        $qnxLaunchFailureV1HashSha256
    qnx_launch_failure_v1_source_engine_sha256 = `
        $qnxLaunchFailureV1EngineSha256
    scroll_animation_fallback = 'qnx-scrolling-thread-16ms-guard12'
    jsc_jit_default = 'off'
    jsc_llint_ics_default = 'off'
    jsc_regexp_jit_default = 'off'
    jsc_concurrent_gc_default = 'auto'
    jsc_gc_markers_default = 'auto'
    idle_frame_ms_default = 33
    idle_animation_frame_ms_default = 100
    page_animation_frame_ms_default = 33
    interaction_page_animation_frame_ms_default = 100
    settling_page_animation_frame_ms_default = 66
    memory_cache_clear_mb_default = 620
    memory_soft_suspend_mb_default = 560
    memory_soft_resume_mb_default = 620
    foreground_resume_grace_ms_default = 30000
    telegram_worker_mode_default = 'main'
    telegram_legacy_idb_cleanup_default = 'auto'
    telegram_cold_idb_retry_default = 'off'
    rich_ascii_input_default = 'site'
    keyboard_interaction_default = 'on'
    keyboard_interaction_ms_default = 250
    indexeddb_policy_default = 'known-sites'
    slack_ua_default = 'supported-safari'
    slack_cdn_fallback_default = 'block-after-load-finished'
    recaptcha_math_compat_default = 'off'
    recaptcha_worker_mode_default = 'native'
    recaptcha_handshake_timeout_ms_default = 60000
    progressive_white_loading_default = 'on'
    loading_cover_surface_ack = 'v4'
    async_scroll_overlay_default = 'on'
    kinetic_scroll_default = 'native'
    kinetic_capture_ms_default = 160
    kinetic_velocity_gain_default = 1.55
    kinetic_friction_default = 2.65
    kinetic_max_velocity_default = 3400
    kinetic_max_duration_ms_default = 4000
    kinetic_stale_timeout_ms_default = 5000
    trackpad_kinetic_idle_ms_default = 96
    trackpad_capture_horizon_ms_default = 160
    trackpad_resample_decay_default = 0.65
    memory_resource_cache_mb_default = 128
    nicosia_painting_threads_default = 2
    painting_outstanding_cap_default = 2
    texture_budget_mb_default = 160
    texture_budget_range_mb = '64..256'
    scroll_priority_active_version = [int]$activeScrollVersion
    scroll_priority_active_profile = $activeScrollProfile
    scroll_priority_active_manifest = $activeScrollManifestName
    scroll_priority_active_manifest_sha256 = $activeScrollManifestSha256
    scroll_priority_active_source_hash_manifest = `
        $activeScrollSourceHashManifestName
    scroll_priority_active_source_hash_manifest_sha256 = `
        $activeScrollSourceHashManifestSha256
    scroll_priority_active_source_engine_sha256 = `
        $activeScrollSourceEngineSha256
    scroll_priority_active_staged_hash_manifest = `
        $activeScrollStagedHashManifestName
    scroll_priority_active_staged_hash_manifest_sha256 = `
        $activeScrollStagedHashManifestSha256
    scroll_priority_active_staged_engine_sha256 = `
        $activeScrollStagedEngineSha256
    scroll_raster_fast_threshold_default = 0.70
    scroll_raster_fast_interval_ms_default = 64
    scroll_raster_slow_interval_ms_default = 32
    scroll_direct_tiles = 0
    scroll_kinetic_visible_tiles = 1
    scroll_raster_legacy_active_tiles_default = 1
    scroll_raster_idle_tiles_default = 3
    scroll_raster_idle_tiles_max = 4
    scroll_raster_recovery_interval_ms_default = 16
    idle_upload_tiles_default = 3
    idle_upload_tiles_max = 4
    idle_prepaint_viewports_default = $(if ($BuildId -ge 260) { 2 } else { 3 })
    idle_prepaint_viewports_mid = $(if ($BuildId -ge 260) { 4 } else { 6 })
    idle_prepaint_viewports_max = $(if ($BuildId -ge 260) { 6 } else { 10 })
    touch_tap_mode_default = 'wpe-touch'
    touch_tap_slop_px_default = 2
    touch_click_slop_px = 8
    media_video_frame_pacing_default = 'on'
    media_video_frame_ms_default = 25
    media_video_frame_coalescing_default = 'off'
    media_video_max_lateness_ms_default = 50
    media_video_codec_policy_default = $(
        if ($BuildId -ge 217) { 'h264-only' } else { 'auto' })
    youtube_mobile_mode_default = 'on'
    webapp_overlay_chrome_default = 'on'
    internal_webapp_scrollbar = 'hidden'
    slack_captcha_probe_default = 'off'
    trackpad_scroll_scale_default = 135
    trackpad_dispatch_ms_default = 8
    bar_file = (Split-Path $barPath -Leaf)
    bar_sha256 = $barHash.ToLowerInvariant()
    engine_sha256 = (Get-FileHash -Algorithm SHA256 $engineFile).Hash.ToLowerInvariant()
    settings_sha256 = (Get-FileHash -Algorithm SHA256 $settingsFile).Hash.ToLowerInvariant()
    entry_sha256 = (Get-FileHash -Algorithm SHA256 $entryFile).Hash.ToLowerInvariant()
}
$provenancePath = "$barPath.provenance.json"
$provenance | ConvertTo-Json | Set-Content -Encoding ASCII $provenancePath
"BAR=$barPath"
"BUILD_FLAVOR=$BuildFlavor"
"PGO_STAGE=$pgoStage"
"SHA256=$barHash"
"PROVENANCE=$provenancePath"
