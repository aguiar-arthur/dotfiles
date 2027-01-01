$uninstallKeys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'

function Save-PowerSetting {
    Save-CommandOutput '40_powercfg_states.txt' 'powercfg /a' { powercfg /a }
    Save-CommandOutput '41_powercfg_active_scheme.txt' 'powercfg /getactivescheme' { powercfg /getactivescheme }
    if (Test-Administrator) { Save-CommandOutput '42_powercfg_requests.txt' 'powercfg /requests' { powercfg /requests } }
    else { Save-Skipped '42_powercfg_requests.txt' 'skipped: needs Administrator' }
    Save-CommandOutput '43_powercfg_lastwake.txt' 'powercfg /lastwake' { powercfg /lastwake }
    Save-CommandOutput '44_powercfg_cpu.txt' 'powercfg /query' { powercfg /query SCHEME_CURRENT SUB_PROCESSOR }
}

function Save-InstalledSoftware {
    Save-Csv (Get-ItemProperty ($uninstallKeys | ForEach-Object { "$_\*" }) -ErrorAction Ignore | Where-Object { $_.DisplayName } |
        Select-Object DisplayName, DisplayVersion, Publisher, InstallDate | Sort-Object DisplayName) '50_installed_programs'
    Save-Csv (Get-HotFix | Select-Object HotFixID, Description, InstalledOn | Sort-Object InstalledOn -Descending) '51_windows_updates'
    Save-Csv (Get-CimInstance Win32_StartupCommand | Select-Object Name, Command, Location, User) '52_startup_programs'
    Save-Csv (Get-CimInstance Win32_Service | Where-Object { $_.StartMode -eq 'Auto' -and $_.State -ne 'Running' } |
        Select-Object Name, DisplayName, State, StartMode, PathName) '53_auto_services_stopped'
    Save-Csv (Get-Process | Sort-Object WorkingSet64 -Descending |
        Select-Object -First 25 Name, Id, @{n='RAM_MB'; e={ [math]::Round($_.WorkingSet64 / 1MB) }}, CPU) '54_top_ram_processes'
}
