param(
    [switch]$Deep,
    [switch]$Monitor,
    [int]$Minutes = 30,
    [int]$Days = 30
)

$ErrorActionPreference = 'Continue'
$since = (Get-Date).AddDays(-$Days)

. (Join-Path $PSScriptRoot 'lib.ps1')
foreach ($part in 'output', 'hardware', 'drivers', 'events', 'dumps', 'software', 'audit-flags', 'audit-running', 'audit-autoruns', 'audit-installed', 'audit', 'integrity', 'monitor', 'finish') {
    . (Join-Path $PSScriptRoot "collect\$part.ps1")
}

$script:LabelWidth = 38

function Invoke-CollectionStep([string]$name, [scriptblock]$collect) {
    Start-Step $name
    Write-Progress -Activity 'Windows diagnostics' -Status $name -PercentComplete (100 * ($script:StepNumber - 1) / $script:StepCount)
    try { & $collect } catch { Write-Status 'FAIL' $name "$($_.Exception.Message)"; $script:ExitFailures.Add("${name}: $($_.Exception.Message)") }
}

function Invoke-Collection {
    $start = Get-Date
    $script:out = Join-Path (Get-DiagnosticsFolder) ('collection_{0}' -f (Get-Date -Format 'yyyyMMdd_HHmm'))
    New-Item -ItemType Directory -Force $script:out | Out-Null
    Write-Title 'Windows diagnostics' "Read-only: collects the last $Days days into $script:out"
    $Error.Clear()
    $script:ExitFailures.Clear()
    Start-Steps 10
    Invoke-CollectionStep 'Hardware and system' { Save-Hardware }
    Invoke-CollectionStep 'Disk health' { Save-DiskHealth }
    Invoke-CollectionStep 'Drivers' { Save-Driver }
    Invoke-CollectionStep 'Event logs' { Save-Event }
    Invoke-CollectionStep 'Reliability history' { Save-Reliability }
    Invoke-CollectionStep 'Crash dumps' { Save-CrashDump }
    Invoke-CollectionStep 'Power' { Save-PowerSetting }
    Invoke-CollectionStep 'Installed software and updates' { Save-InstalledSoftware }
    Invoke-CollectionStep 'Software audit (junk, suspicious programs, persistence)' { Save-SoftwareAudit }
    Invoke-CollectionStep 'System integrity' { Save-Integrity }
    Write-Progress -Activity 'Windows diagnostics' -Completed
    Write-CollectionSummary $start
}

if ($MyInvocation.InvocationName -ne '.') {
    if ($Monitor) { Invoke-Monitor $Minutes } else { Invoke-Collection }
}
