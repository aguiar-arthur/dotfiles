$minSupportedBuild = 26200
$currentVersionKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'

function Test-WindowsVersion {
    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop
    $text = '{0} {1} build {2}.{3}' -f $os.Caption, (Get-RegistryValue $currentVersionKey 'DisplayVersion'), $os.BuildNumber, (Get-RegistryValue $currentVersionKey 'UBR')
    if ([int]$os.BuildNumber -lt $minSupportedBuild) { Add-Result 'WARN' "$text is older than 25H2 and may be out of support" }
    else { Add-Result 'OK' $text }
}

function Test-Activation {
    $license = Get-CimInstance SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" -ErrorAction Stop |
        Select-Object -First 1
    if ($license -and $license.LicenseStatus -eq 1) { Add-Result 'OK' 'Windows is activated' } else { Add-Result 'WARN' 'Windows is not activated' }
}

function Test-PendingRestart {
    $pending = @()
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $pending += 'servicing' }
    if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $pending += 'Windows Update' }
    $renames = Get-RegistryValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' 'PendingFileRenameOperations'
    if ($pending) { Add-Result 'WARN' ('restart pending ({0}); restart before trusting the other results' -f ($pending -join ', ')) }
    elseif ($renames) { Add-Result 'INFO' 'files waiting to be replaced at the next restart' }
    else { Add-Result 'OK' 'no restart pending' }
}

function Test-Uptime {
    $up = (Get-Date) - (Get-CimInstance Win32_OperatingSystem -ErrorAction Stop).LastBootUpTime
    if ($up.TotalDays -gt 14) { Add-Result 'WARN' ('up for {0:N0} days; restart to finish updates' -f $up.TotalDays) }
    else { Add-Result 'OK' ('up for {0:N1} days' -f $up.TotalDays) }
}

function Test-FastStartup {
    if ((Get-RegistryValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' 'HiberbootEnabled') -eq 1) {
        Add-Result 'INFO' 'on: shutting down does not restart Windows or reload drivers; use Restart when debugging'
    } else { Add-Result 'OK' 'off' }
}

function Test-LastUpdate {
    $last = Get-HotFix -ErrorAction Stop | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending | Select-Object -First 1
    if (-not $last) { Add-Result 'WARN' 'no installed updates found' }
    elseif ($last.InstalledOn -lt (Get-Date).AddDays(-60)) { Add-Result 'WARN' ('{0} on {1:yyyy-MM-dd}, over 60 days ago' -f $last.HotFixID, $last.InstalledOn) }
    else { Add-Result 'OK' ('{0} on {1:yyyy-MM-dd}' -f $last.HotFixID, $last.InstalledOn) }
}

function Test-FailedUpdate {
    $failed = @(Get-EventList @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WindowsUpdateClient'; Id = 20; StartTime = $since })
    $store = @($failed | Where-Object { "$($_.Properties[1].Value)" -match '^9[A-Z0-9]{11}-' })
    Add-CountResult ($failed.Count - $store.Count) 'failed Windows updates' 3
    if ($store.Count) {
        $apps = $store | ForEach-Object { "$($_.Properties[1].Value)" -replace '^9[A-Z0-9]{11}-', '' } | Sort-Object -Unique
        Add-Result 'INFO' ('{0} Store app updates failed, usually because the app was open' -f $store.Count) $apps
    }
}

function Test-StabilityIndex {
    $metric = Get-CimInstance Win32_ReliabilityStabilityMetrics -ErrorAction Stop | Sort-Object TimeGenerated -Descending | Select-Object -First 1
    if (-not $metric) { Add-Result 'INFO' 'no data (Reliability Monitor may be off)' }
    elseif ($metric.SystemStabilityIndex -lt 5) { Add-Result 'WARN' ('{0:N1} of 10; open Reliability Monitor (perfmon /rel) to see why' -f $metric.SystemStabilityIndex) }
    else { Add-Result 'OK' ('{0:N1} of 10' -f $metric.SystemStabilityIndex) }
}

function Test-SystemArea {
    Start-Area 'System'
    Invoke-Check 'Windows version' { Test-WindowsVersion }
    Invoke-Check 'Activation' { Test-Activation }
    Invoke-Check 'Pending restart' { Test-PendingRestart }
    Invoke-Check 'Uptime' { Test-Uptime }
    Invoke-Check 'Fast Startup' { Test-FastStartup }
    Invoke-Check 'Last update' { Test-LastUpdate }
    Invoke-Check 'Failed updates' { Test-FailedUpdate }
    Invoke-Check 'Stability index' { Test-StabilityIndex }
}
