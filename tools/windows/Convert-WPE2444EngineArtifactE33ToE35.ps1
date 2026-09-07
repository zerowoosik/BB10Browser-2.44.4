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
function Normalize-Lines([string]$Value) {
    $result = $Value.Replace("`r`n", "`n").Replace("`r", "`n")
    if ($script:lineEnding -ceq "`r`n") { return $result.Replace("`n", "`r`n") }
    return $result
}
function Replace-Required([string]$Old, [string]$New, [int]$ExpectedCount = 1) {
    $oldValue = Normalize-Lines $Old
    $newValue = Normalize-Lines $New
    $count = [Regex]::Matches($script:workingText, [Regex]::Escape($oldValue)).Count
    if ($count -ne $ExpectedCount) {
        throw "E35 transform mismatch mode=$Mode expected=$ExpectedCount actual=$count anchor=$Old"
    }
    $script:workingText = $script:workingText.Replace($oldValue, $newValue)
}
if ($Mode -ceq 'WrapperSource') {
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($Text.Replace("`r`n", "`n").Replace("`r", "`n"))
        $sha = ([BitConverter]::ToString($algorithm.ComputeHash($bytes))).Replace('-', '').ToLowerInvariant()
    } finally { $algorithm.Dispose() }
    if ($sha -cne '9494c769f73ecf2ab9630b609fd8088062b81d09678eac7ca952818b2d2be63c') {
        throw "B253 wrapper fingerprint mismatch: $sha"
    }
    $anchor = '$directory = Split-Path -Parent $generated'
    $row = '$text = & (Join-Path $AppRoot ''tools\windows\Convert-WPE2444EngineArtifactE33ToE35.ps1'') -Mode GeneratedPackager -Text $text'
    Replace-Required $anchor ($row + $lineEnding + $anchor)
    Write-Output -NoEnumerate $workingText
    return
}
# Retain every E33 media/settings/source contract; add an audited call-IC delta.
Replace-Required 'e33-qnx-native-media-intermediate-hole-r1' 'e35-monomorphic-call-ic-r1' 5
Replace-Required 'E33_QNX_NATIVE_MEDIA_INTERMEDIATE_HOLE_R1' 'E35_MONOMORPHIC_CALL_IC_R1' 7
Replace-Required 'E33_EXPORT' 'E35_EXPORT' 6
Replace-Required 'e33-export' 'e35-export' 3
Replace-Required 'Export-E33Artifacts' 'Export-E35Artifacts' 2
Replace-Required 'e33-engine-dynamic' 'e35-engine-dynamic' 8
Replace-Required 'E33QnxNativeMediaIntermediateHoleR1' 'E35MonomorphicCallIcR1'
Replace-Required 'bb10browser44-e33-' 'bb10browser44-e35-'
Replace-Required 'isolated E33 export container' 'isolated E35 export container'
Replace-Required 'E33 artifact' 'E35 artifact' 2
Replace-Required 'E33 binary' 'E35 binary'
Replace-Required 'E33 worktree' 'E35 worktree'
Replace-Required 'E33_QNX_MEDIA_RENDERER_RECREATE_BAR_OK' 'E35_MONOMORPHIC_CALL_IC_BAR_OK'
Replace-Required 'e33_engine_artifact_volume' 'e35_engine_artifact_volume'
Replace-Required 'e33_staged_engine_sha256' 'e35_staged_engine_sha256'
Replace-Required 'e32-qnx-native-media-alpha-clear-r1' 'e33-qnx-native-media-intermediate-hole-r1' 3
Replace-Required '304a2ae43560bd1cdcc62c0f0a7505e0767fe61a57abd6a4103cf1f220258422' `
    '459a904ae8ce8e519786f97925dc6986b9afaac0e0499c03a0cc860372d60069'
# E33's inherited schema label is historical. Audit the new manifest explicitly.
$schemaLine = 'grep -Fxq schema=wpe2444-e33-qnx-native-media-intermediate-hole-engine-r1 "$manifest"'
$newSchemaLine = 'grep -Fxq schema=wpe2444-e35-monomorphic-call-ic-engine-r1 "$manifest"'
Replace-Required $schemaLine $newSchemaLine
$auditAnchor = 'grep -Fxq status=pass "$manifest"'
$audits = @'
grep -Fxq engine_sha256=e8cc4f58948959940f5d552641946389c62eb60ef5775411c72fe9c2aaa12577 "$manifest"
grep -Fxq changed_objects=1 "$manifest"
grep -Fxq other_object_compiles=0 "$manifest"
grep -Fxq call_ic_default=off "$manifest"
grep -Fxq call_ic_policy=opt-in-monomorphic-only "$manifest"
grep -Fxq property_ics=e17-compiled-out "$manifest"
grep -Fxq polymorphic_stubs=disabled "$manifest"
grep -Fxq patch_sha256=fcbebe7a18ac838e7055797ca8e689377305c0b5ad46434b7705e5fc8500b9bb "$manifest"
grep -aFq BB10_WPE_QNX_MONOMORPHIC_CALL_IC_E35 "$engine"
grep -Fxq status=pass "$manifest"
'@
Replace-Required $auditAnchor $audits
# Explicit opt-in in BOTH flavors; the app and jsc-llint-ics=off stay unchanged.
$envAnchor = '    <env var="BB10_WPE_QNX_NATIVE_MEDIA_ALPHA_CLEAR" value="1"/>'
$envNew = $envAnchor + $lineEnding +
    '    <env var="BB10_WPE_QNX_MONOMORPHIC_CALL_IC_E35" value="1"/>'
Replace-Required $envAnchor $envNew
$provenanceAnchor = '        native_media_alpha_clear = ''on-explicit-e32-retained'''
$provenanceNew = $provenanceAnchor + $lineEnding +
    '        qnx_call_ic_policy = ''e35-opt-in-monomorphic-only''' + $lineEnding +
    '        qnx_property_ics = ''e17-compiled-out-retained'''
Replace-Required $provenanceAnchor $provenanceNew
Write-Output -NoEnumerate $workingText
