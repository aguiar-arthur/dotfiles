$relevantProviders = 'Microsoft-Windows-WHEA-Logger', 'disk', 'Ntfs', 'storahci', 'stornvme', 'nvlddmkm', 'amdkmdag', 'amdwddmg', 'igfx', 'Display',
    'volmgr', 'Microsoft-Windows-Kernel-Processor-Power', 'Microsoft-Windows-Kernel-PnP', 'Microsoft-Windows-Kernel-Power',
    'Microsoft-Windows-MemoryDiagnostics-Results', 'Microsoft-Windows-WER-SystemErrorReporting', 'BugCheck', 'Microsoft-Windows-Hyper-V-Hypervisor',
    'Microsoft-Windows-DriverFrameworks-UserMode', 'Microsoft-Windows-Kernel-Boot', 'Microsoft-Windows-Kernel-General'
$officeProviders = 'Excel', 'Microsoft Office*', 'Office*', 'Outlook', 'Microsoft Office Alerts'

function Select-EventColumn {
    process { $_ | Select-Object TimeCreated, Id, LevelDisplayName, ProviderName, LogName, @{n='Message'; e={ Format-Message $_ }} }
}

function Save-EventLog($filter, [string]$name) {
    try {
        Save-Csv (Get-WinEvent -FilterHashtable $filter -ErrorAction Stop | Select-EventColumn) $name
    } catch {
        Save-Skipped "$name.txt" "no events found (or error): $($_.Exception.Message)" 'no events'
    }
}

function Get-ProviderEvent([string]$log, $providers) {
    foreach ($provider in $providers) {
        try { Get-WinEvent -FilterHashtable @{ LogName = $log; ProviderName = $provider; StartTime = $since } -ErrorAction Stop | Select-EventColumn } catch {}
    }
}

function Save-Event {
    Save-EventLog @{ LogName = 'System'; Level = 1, 2; StartTime = $since } '20_system_critical_errors'
    Save-EventLog @{ LogName = 'System'; Level = 3; StartTime = $since } '21_system_warnings'
    Save-EventLog @{ LogName = 'System'; Id = 41, 1001, 6005, 6006, 6008, 6009, 1074, 1076; StartTime = $since } '22_unexpected_shutdowns'
    Save-EventLog @{ LogName = 'Application'; Level = 1, 2; StartTime = $since } '23_application_critical_errors'
    Save-EventLog @{ LogName = 'Application'; Id = 1000, 1001, 1002; StartTime = $since } '24_application_crashes_wer'
    Save-EventLog @{ LogName = 'Microsoft-Windows-WHEA-Logger/Operational'; StartTime = $since } '25_whea_hardware_operational'
    Save-EventLog @{ LogName = 'Microsoft-Windows-Kernel-Power/Thermal-Operational'; StartTime = $since } '26_kernel_power_thermal'
    Save-Csv (Get-ProviderEvent 'System' $relevantProviders | Sort-Object TimeCreated -Descending) '27_system_relevant_providers'
    Save-Csv (Get-ProviderEvent 'Application' $officeProviders) '28_office_excel_events'
    Save-EventLog @{ LogName = 'System'; Id = 7000, 7026, 219; StartTime = $since } '29_service_driver_start_failures'
    Save-EventLog @{ LogName = 'Microsoft-Windows-Kernel-PnP/Configuration'; Id = 411, 412; StartTime = $since } '29_kernel_pnp_device_problems'
    Save-EventLog @{ LogName = 'Microsoft-Windows-CodeIntegrity/Operational'; Id = 3033, 3063, 3077; StartTime = $since } '29_code_integrity_blocks'
}

function Save-Reliability {
    try {
        Save-Csv (Get-CimInstance Win32_ReliabilityRecords | Where-Object { $_.TimeGenerated -gt $since } |
            Select-Object TimeGenerated, SourceName, EventIdentifier, ProductName, @{n='Message'; e={ Format-Message $_ }} |
            Sort-Object TimeGenerated -Descending) '30_reliability_monitor'
    } catch { Write-Status 'FAIL' '30_reliability_monitor' "$_" }
}
