param(
    [switch]$Deep,
    [int]$Days = 30
)

$ErrorActionPreference = 'Continue'
$since = (Get-Date).AddDays(-$Days)

. (Join-Path $PSScriptRoot 'lib.ps1')
foreach ($part in 'report', 'system', 'integrity', 'hardware', 'drivers', 'disks', 'registry', 'defaults', 'security', 'problems') {
    . (Join-Path $PSScriptRoot "health\$part.ps1")
}

function Invoke-HealthCheck {
    Write-Title 'Windows health check' "Read-only: nothing is changed. Events of the last $Days days."
    Start-Steps 9
    Test-SystemArea
    Test-IntegrityArea
    Test-HardwareArea
    Test-DriverArea
    Test-DiskArea
    Test-RegistryArea
    Test-DefaultsArea
    Test-SecurityArea
    Test-ProblemArea
    Write-Progress -Activity 'Windows health check' -Completed
    $report = Save-HealthReport (Join-Path (Get-DiagnosticsFolder) ('health_{0}.txt' -f (Get-Date -Format 'yyyyMMdd_HHmm')))
    Write-HealthSummary $report
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-HealthCheck }
