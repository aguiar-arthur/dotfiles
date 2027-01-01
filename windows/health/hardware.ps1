function Test-Architecture {
    if ([Environment]::Is64BitOperatingSystem) { Add-Result 'OK' '64-bit Windows' } else { Add-Result 'FAIL' '32-bit Windows; Windows 11 needs 64-bit' }
}

function Test-Firmware {
    if ($env:firmware_type -eq 'UEFI') { Add-Result 'OK' 'UEFI' } else { Add-Result 'WARN' "$env:firmware_type; Windows 11 needs UEFI" }
}

function Test-SecureBoot {
    try { $on = Confirm-SecureBootUEFI -ErrorAction Stop } catch { Add-Result 'WARN' 'not supported (legacy BIOS)'; return }
    if ($on) { Add-Result 'OK' 'on' } else { Add-Result 'WARN' 'off; turn it on in the UEFI setup' }
}

function Test-Tpm {
    $tpm = Get-CimInstance -Namespace root/cimv2/security/microsofttpm -ClassName Win32_Tpm -ErrorAction Stop
    if (-not $tpm) { Add-Result 'FAIL' 'no TPM found; turn on fTPM or PTT in the UEFI setup'; return }
    $version = ($tpm.SpecVersion -split ',')[0].Trim()
    if (-not $tpm.IsEnabled_InitialValue) { Add-Result 'WARN' "TPM $version is disabled" }
    elseif ([double]$version -lt 2) { Add-Result 'FAIL' "TPM $version; Windows 11 needs 2.0" }
    else { Add-Result 'OK' "TPM $version" }
}

function Test-Memory {
    $gb = [math]::Round((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB, 1)
    if ($gb -lt 4) { Add-Result 'FAIL' "$gb GB; Windows 11 needs 4 GB" }
    elseif ($gb -lt 8) { Add-Result 'WARN' "$gb GB; 8 GB or more is comfortable" }
    else { Add-Result 'OK' "$gb GB" }
}

function Format-MemoryModule($module) {
    '{0} {1} GB {2}/{3} MT/s' -f $module.DeviceLocator, [math]::Round($module.Capacity / 1GB), $module.ConfiguredClockSpeed, $module.Speed
}

function Test-MemoryModule {
    $modules = @(Get-CimInstance Win32_PhysicalMemory -ErrorAction Stop)
    $slots = (Get-CimInstance Win32_PhysicalMemoryArray -ErrorAction Stop | Measure-Object MemoryDevices -Sum).Sum
    $parts = @($modules | ForEach-Object { "$($_.PartNumber)".Trim() } | Sort-Object -Unique)
    $text = '{0} of {1} slots: {2}' -f $modules.Count, $slots, (($modules | ForEach-Object { Format-MemoryModule $_ }) -join '; ')
    if ($parts.Count -gt 1) { Add-Result 'WARN' "$text; mixed modules ($($parts -join ', ')) are a common cause of instability" }
    elseif ($modules.Count -eq 1 -and $slots -gt 1) { Add-Result 'INFO' "$text; one module runs single channel, which is slower but stable" }
    else { Add-Result 'OK' $text }
}

function Test-Bios {
    $bios = Get-CimInstance Win32_BIOS -ErrorAction Stop
    $board = Get-CimInstance Win32_BaseBoard -ErrorAction Stop
    $text = '{0} {1}, BIOS {2} from {3:yyyy-MM-dd}' -f $board.Manufacturer, $board.Product, $bios.SMBIOSBIOSVersion, $bios.ReleaseDate
    if ($bios.ReleaseDate -lt (Get-Date).AddYears(-1)) { Add-Result 'WARN' "$text, over a year old; newer ones often fix memory and CPU stability" }
    else { Add-Result 'OK' $text }
}

function Test-HardwareArea {
    Start-Area 'Hardware and compatibility'
    Invoke-Check '64-bit' { Test-Architecture }
    Invoke-Check 'Firmware' { Test-Firmware }
    Invoke-Check 'Secure Boot' { Test-SecureBoot } -Admin
    Invoke-Check 'TPM' { Test-Tpm } -Admin
    Invoke-Check 'Memory' { Test-Memory }
    Invoke-Check 'Memory modules' { Test-MemoryModule }
    Invoke-Check 'BIOS' { Test-Bios }
}
