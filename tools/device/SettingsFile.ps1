function Set-BB10Browser44ConsolidatedSettings {
    param(
        [Parameter(Mandatory = $true)]
        [hashtable]$Values,
        [string]$Device = '169.254.0.1',
        [string]$SeedProfile = 'p1-optimized',
        [switch]$NoDeviceDeletion
    )

    $remoteDir = '/accounts/1000/shared/misc/BB10Browser44'
    $remoteFile = "$remoteDir/settings.conf"
    $remoteTemporary = if ($NoDeviceDeletion) {
        "$remoteDir/settings.conf.new-$([Guid]::NewGuid().ToString('N'))"
    } else {
        "$remoteDir/settings.conf.new"
    }
    $plink = 'C:\bb10dev\bb10ssh\putty\PLINK.EXE'
    $pscp = 'C:\bb10dev\bb10ssh\putty\PSCP.EXE'
    $key = 'C:\bb10dev\bb10ssh\private.ppk'
    $seed = Join-Path $PSScriptRoot "profiles\$SeedProfile.conf"
    $temporary = Join-Path ([IO.Path]::GetTempPath()) (
        'BB10Browser44-settings-{0}.conf' -f [Guid]::NewGuid().ToString('N'))

    foreach ($required in @($plink, $pscp, $key, $seed)) {
        if (-not (Test-Path $required)) { throw "Required path not found: $required" }
    }
    foreach ($entry in $Values.GetEnumerator()) {
        if ($entry.Key -notmatch '^[A-Za-z0-9_.-]+$') {
            throw "Invalid setting key: $($entry.Key)"
        }
        if ("$($entry.Value)" -match '[\r\n]') {
            throw "Invalid multiline setting value: $($entry.Key)"
        }
    }

    try {
        & $plink -batch -ssh "root@$Device" -i $key "mkdir -p $remoteDir" | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Could not create settings directory' }

        & $pscp -batch -scp -i $key "root@${Device}:$remoteFile" $temporary 2>$null | Out-Null
        if ($LASTEXITCODE -ne 0 -or -not (Test-Path $temporary)) {
            Copy-Item $seed $temporary
        }

        $lines = @([IO.File]::ReadAllLines($temporary))
        foreach ($entry in @($Values.GetEnumerator() | Sort-Object Key)) {
            $name = "$($entry.Key)"
            $value = "$($entry.Value)"
            $pattern = '^\s*' + [Regex]::Escape($name) + '\s*='
            $next = New-Object 'System.Collections.Generic.List[string]'
            foreach ($line in $lines) {
                if ($line -notmatch $pattern) { $next.Add($line) }
            }
            $next.Add("$name=$value")
            $lines = @($next)
        }
        [IO.File]::WriteAllLines($temporary, $lines, [Text.Encoding]::ASCII)

        if (-not $NoDeviceDeletion) {
            & $plink -batch -ssh "root@$Device" -i $key "rm -f $remoteTemporary" | Out-Null
        }
        & $pscp -batch -scp -i $key $temporary "root@${Device}:$remoteTemporary" | Out-Null
        if ($LASTEXITCODE -ne 0) { throw 'Could not upload consolidated settings' }
        & $plink -batch -ssh "root@$Device" -i $key (
            "chmod 644 $remoteTemporary; mv $remoteTemporary $remoteFile; sync; " +
            "echo SETTINGS_FILE:$remoteFile; wc -c $remoteFile")
        if ($LASTEXITCODE -ne 0) { throw 'Could not activate consolidated settings' }

        $sha = (Get-FileHash -Algorithm SHA256 $temporary).Hash.ToLowerInvariant()
        "BB10BROWSER44_CONSOLIDATED_SETTINGS_OK sha256=$sha keys=$($Values.Keys -join ',')"
    }
    finally {
        if (Test-Path $temporary) { Remove-Item -Force $temporary }
    }
}
