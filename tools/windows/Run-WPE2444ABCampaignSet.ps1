# Sequential settings A/B campaign set for the 2026-08-02 candidates.
# Designed to run detached (Win32_Process Create) so it survives SSH drops.
param(
    [ValidateRange(1, 8)][int]$Blocks = 4,
    [ValidateRange(20, 300)][int]$WaitSeconds = 75
)
$ErrorActionPreference = 'Continue'
Set-Location (Resolve-Path (Join-Path $PSScriptRoot '..\..'))
$out = '.device\settings-ab'
New-Item -ItemType Directory -Force $out | Out-Null
$runner = '.\tools\windows\Run-WPE2444SettingsAB.ps1'

& $runner -CampaignName fcp-image -Key fcp-image-admission `
    -BaselineValue off -CandidateValue on `
    -Blocks $Blocks -WaitSeconds $WaitSeconds `
    *> (Join-Path $out 'campaign-1-fcp.log')
& $runner -CampaignName concurrent-jit -Key jsc-concurrent-jit `
    -BaselineValue off -CandidateValue on `
    -Blocks $Blocks -WaitSeconds $WaitSeconds `
    *> (Join-Path $out 'campaign-2-cjit.log')
& $runner -CampaignName webfont -Key webfont-block `
    -BaselineValue on -CandidateValue off `
    -Blocks $Blocks -WaitSeconds $WaitSeconds `
    *> (Join-Path $out 'campaign-3-webfont.log')

Set-Content (Join-Path $out 'all-done.txt') 'ALL_CAMPAIGNS_DONE'
