function Get-SystemSummary {
    $computer = Get-CimInstance Win32_ComputerSystem
    $os = Get-CimInstance Win32_OperatingSystem
    $board = Get-CimInstance Win32_BaseBoard
    $bios = Get-CimInstance Win32_BIOS
    $processors = Get-CimInstance Win32_Processor
    "Computer: $($computer.Name)"
    "Manufacturer/Model: $($computer.Manufacturer) / $($computer.Model)"
    "Motherboard: $($board.Manufacturer) $($board.Product)"
    "BIOS: $($bios.SMBIOSBIOSVersion) ($($bios.ReleaseDate))"
    "Windows: $($os.Caption) build $($os.BuildNumber) / installed $($os.InstallDate)"
    "Last boot: $($os.LastBootUpTime)"
    "CPU: $(($processors | ForEach-Object { "$($_.Name) | $($_.NumberOfCores) cores | current clock $($_.CurrentClockSpeed) MHz / max $($_.MaxClockSpeed) MHz" }) -join ' ; ')"
    "Total RAM (GB): $([math]::Round($computer.TotalPhysicalMemory / 1GB, 1))"
}

function Get-ThermalZone {
    Get-CimInstance -Namespace root/cimv2 -ClassName Win32_PerfFormattedData_Counters_ThermalZoneInformation -ErrorAction Stop
}

function ConvertTo-Celsius($kelvin) { [math]::Round($kelvin - 273.15, 1) }

function Save-Hardware {
    Save-Text '01_system_summary.txt' (Get-SystemSummary)
    Save-Csv (Get-CimInstance Win32_PhysicalMemory | Select-Object BankLabel, DeviceLocator, Manufacturer, PartNumber, SerialNumber,
        @{n='CapacityGB'; e={ [math]::Round($_.Capacity / 1GB, 1) }}, Speed, ConfiguredClockSpeed, ConfiguredVoltage, MinVoltage, MaxVoltage, SMBIOSMemoryType) '02_ram_modules'
    Save-Csv (Get-CimInstance Win32_VideoController | Select-Object Name, DriverVersion, DriverDate, AdapterRAM, VideoProcessor, Status) '03_video'
    Save-Csv (Get-CimInstance Win32_DiskDrive | Select-Object Model, InterfaceType, @{n='SizeGB'; e={ [math]::Round($_.Size / 1GB) }}, Status, FirmwareRevision) '04_disks'
    Save-Csv (Get-CimInstance Win32_Battery -ErrorAction Ignore) '05_battery_ups'
    Save-Csv (Get-CimInstance Win32_Fan -ErrorAction Ignore) '06_fans_wmi'
    try { Save-Csv (Get-ThermalZone | Select-Object Name, @{n='TempC'; e={ ConvertTo-Celsius $_.Temperature }}) '07_thermal_zone_temperature' }
    catch { Write-Empty '07_thermal_zone_temperature' 'not reported by this PC' }
}

function Get-DiskCounter {
    foreach ($disk in Get-PhysicalDisk) {
        $counter = $disk | Get-StorageReliabilityCounter -ErrorAction Ignore
        if ($counter) {
            [pscustomobject]@{ Disk = $disk.FriendlyName; TempC = $counter.Temperature; TempMaxC = $counter.TemperatureMax; Wear = $counter.Wear
                PowerOnHours = $counter.PowerOnHours; ReadErrors = $counter.ReadErrorsTotal; WriteErrors = $counter.WriteErrorsTotal }
        }
    }
}

function Save-DiskHealth {
    Save-Csv (Get-PhysicalDisk | Select-Object FriendlyName, MediaType, BusType, HealthStatus, OperationalStatus, @{n='SizeGB'; e={ [math]::Round($_.Size / 1GB) }}) '08_disk_health'
    Save-Csv (Get-DiskCounter) '09_disk_smart_basic'
    Save-Csv (Get-Volume | Select-Object DriveLetter, FileSystemLabel, FileSystem, HealthStatus,
        @{n='FreeGB'; e={ [math]::Round($_.SizeRemaining / 1GB, 1) }}, @{n='TotalGB'; e={ [math]::Round($_.Size / 1GB, 1) }}) '10_volumes'
}
