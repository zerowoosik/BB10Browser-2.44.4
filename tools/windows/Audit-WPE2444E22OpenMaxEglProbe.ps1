param(
    [string]$DebugBar = 'BB10Browser44-E22-OpenMAX-EGL-Debug.bar',
    [string]$ReleaseBar = 'BB10Browser44-E22-OpenMAX-EGL-Release.bar'
)

$ErrorActionPreference = 'Stop'
$root = Resolve-Path (Join-Path $PSScriptRoot '..\..')
$fixtureNames = @(
    'square-720x720-60.mp4',
    'landscape-720x404-60.mp4',
    'portrait-404x720-60.mp4',
    'square-720x720-30.mp4',
    'webkit-test-av-320x240-30.mp4',
    'square-720x720-60.ts'
)
$candidates = @(
    [pscustomobject]@{
        Flavor = 'Debug'
        Bar = Join-Path $root $DebugBar
        ApplicationName = 'BB10Browser44 E22 Debug'
        Entry = 'native/e22-openmax-egl-probe-debug'
    },
    [pscustomobject]@{
        Flavor = 'Release'
        Bar = Join-Path $root $ReleaseBar
        ApplicationName = 'BB10Browser44 E22 Release'
        Entry = 'native/e22-openmax-egl-probe-release'
    }
)

. C:\bb10dev\_scripts\bb10-env.ps1
foreach ($candidate in $candidates) {
    if (-not (Test-Path -LiteralPath $candidate.Bar -PathType Leaf)) {
        throw "Missing E22 BAR: $($candidate.Bar)"
    }
    $manifest = @(& blackberry-nativepackager -listManifest $candidate.Bar)
    if ($LASTEXITCODE -ne 0) {
        throw "Could not list E22 $($candidate.Flavor) BAR manifest"
    }
    $text = $manifest -join "`n"
    $unfolded = $text -replace "`r?`n[ `t]+", ''
    if ($text -notmatch '(?m)^Application-Development-Mode:\s*false\s*$' -or
        $text -notmatch '(?m)^Package-Id:\s*testRel_' -or
        $text -notmatch '(?m)^(?:Application|Package)-Version:\s*1\.0\.0\.223\s*$' -or
        $text -notmatch "(?m)^Application-Name:\s*$([regex]::Escape($candidate.ApplicationName))\s*$") {
        throw "E22 $($candidate.Flavor) identity contract failed"
    }
    if ($unfolded -notmatch
            '(?m)^Entry-Point-User-Actions:\s*[^\r\n]*\brun_when_backgrounded\b' -and
        $unfolded -notmatch
            '(?m)^Entry-Point-System-Actions:\s*[^\r\n]*\brun_when_backgrounded\b') {
        throw "E22 $($candidate.Flavor) background execution permission is missing"
    }
    $assets = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    foreach ($match in [regex]::Matches($unfolded,
            '(?m)^Archive-Asset-Name:\s+(\S+)\r?$')) {
        [void]$assets.Add($match.Groups[1].Value)
    }
    $expected = [Collections.Generic.HashSet[string]]::new(
        [StringComparer]::Ordinal)
    [void]$expected.Add($candidate.Entry)
    [void]$expected.Add('native/e22-display-on')
    [void]$expected.Add('native/bar-descriptor.xml')
    [void]$expected.Add('native/blackberry-tablet-default-icon.png')
    [void]$expected.Add('native/e22-probe-manifest.txt')
    foreach ($name in $fixtureNames) {
        [void]$expected.Add("native/fixtures/$name")
    }
    if (-not $assets.SetEquals($expected)) {
        throw "E22 $($candidate.Flavor) asset set mismatch actual=$($assets.Count) expected=$($expected.Count)"
    }
    $sha = (Get-FileHash -Algorithm SHA256 -LiteralPath $candidate.Bar).Hash.ToLowerInvariant()
    "E22_BAR_AUDIT_OK flavor=$($candidate.Flavor) sha256=$sha assets=$($assets.Count)" |
        Write-Output
}
