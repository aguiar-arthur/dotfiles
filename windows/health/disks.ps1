function Test-PhysicalDisk {
    foreach ($disk in Get-PhysicalDisk -ErrorAction Stop) {
        $counter = $disk | Get-StorageReliabilityCounter -ErrorAction SilentlyContinue
        $text = "$($disk.FriendlyName): $($disk.HealthStatus)"
        if ($counter -and $counter.Wear) { $text += ", wear $($counter.Wear)%" }
        if ($counter -and $counter.Temperature) { $text += ", $($counter.Temperature) C" }
        if ("$($disk.HealthStatus)" -ne 'Healthy') { Add-Result 'FAIL' "$text; back up now" }
        elseif ($counter -and ($counter.Wear -ge 80 -or $counter.Temperature -ge 60)) { Add-Result 'WARN' $text }
        else { Add-Result 'OK' $text }
    }
}

function Test-FreeSpace {
    foreach ($volume in Get-CimInstance Win32_Volume -Filter 'DriveType=3' -ErrorAction Stop | Where-Object { $_.DriveLetter -and $_.Capacity }) {
        $percent = 100 * $volume.FreeSpace / $volume.Capacity
        $text = '{0} {1:N1} GB free of {2:N0} GB ({3:N0}%)' -f $volume.DriveLetter, ($volume.FreeSpace / 1GB), ($volume.Capacity / 1GB), $percent
        if ($percent -lt 5) { Add-Result 'FAIL' $text } elseif ($percent -lt 10) { Add-Result 'WARN' $text } else { Add-Result 'OK' $text }
        if ($volume.DirtyBitSet) { Add-Result 'FAIL' "$($volume.DriveLetter) is marked dirty; Windows runs chkdsk at the next start" }
    }
}

function Test-PageFile {
    $automatic = (Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).AutomaticManagedPagefile
    $files = @(Get-CimInstance Win32_PageFileUsage -ErrorAction Stop)
    if ($automatic) { Add-Result 'OK' 'managed by Windows' }
    elseif ($files.Count) { Add-Result 'OK' (($files | ForEach-Object { "$($_.Name) $($_.AllocatedBaseSize) MB" }) -join '; ') }
    else { Add-Result 'WARN' 'no page file; programs run out of memory and blue screens leave no dump' }
}

function Test-DumpSetting {
    if ((Get-RegistryValue 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' 'CrashDumpEnabled') -eq 0) { Add-Result 'WARN' 'off; blue screens leave no dump to read' }
    else { Add-Result 'OK' 'on' }
}

function Test-DiskArea {
    Start-Area 'Disks'
    Invoke-Check 'Physical disks' { Test-PhysicalDisk }
    Invoke-Check 'Free space' { Test-FreeSpace }
    Invoke-Check 'Page file' { Test-PageFile }
    Invoke-Check 'Crash dumps' { Test-DumpSetting }
}
