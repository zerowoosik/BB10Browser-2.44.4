# One-shot replication of the fcp-image-admission campaign on the B166 app.
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path (Join-Path $PSScriptRoot '..\..'))
$out = '.device\settings-ab'
New-Item -ItemType Directory -Force $out | Out-Null
& .\tools\windows\Run-WPE2444SettingsAB.ps1 -CampaignName fcp-repl `
    -Key fcp-image-admission -BaselineValue off -CandidateValue on `
    -Blocks 4 -WaitSeconds 75 `
    *> (Join-Path $out 'campaign-4-fcp-repl.log')
Set-Content (Join-Path $out 'repl-done.txt') 'REPL_DONE'
