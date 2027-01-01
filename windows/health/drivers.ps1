$deviceProblems = @{ 1 = 'not configured'; 3 = 'driver corrupted or out of memory'; 10 = 'cannot start'; 12 = 'not enough resources'; 14 = 'needs a restart'
    18 = 'reinstall the driver'; 19 = 'registry entry corrupted'; 21 = 'being removed'; 24 = 'not present or not working'; 28 = 'driver not installed'
    31 = 'not working properly'; 32 = 'driver start disabled'; 37 = 'driver failed to start'; 39 = 'driver missing or corrupted'
    41 = 'driver loaded but device not found'; 43 = 'stopped after reporting problems'; 48 = 'driver blocked'; 52 = 'driver not signed' }
$suspectDrivers = [ordered]@{
    '^wsdd' = 'Warsaw (bank security module)'
    '^(AsIO|AsUpIO|GLCKIO)' = 'ASUS hardware access (AI Suite, Armoury Crate)'
    '^(WinRing0|RTCore|NTIOLib|cpuz|HWiNFO|gdrv)' = 'hardware monitor or overclocking tool'
    '^(ene|EneIo|MsIo|LgCoreTemp|SONiXDDR)' = 'RGB lighting tool'
}

function Format-Device($device) {
    $name = if ($device.Name) { $device.Name } else { $device.DeviceID }
    '{0} (code {1}: {2})' -f $name, $device.ConfigManagerErrorCode, $deviceProblems[[int]$device.ConfigManagerErrorCode]
}

function Test-DeviceProblem {
    $devices = @(Get-CimInstance Win32_PnPEntity -ErrorAction Stop | Where-Object { $_.ConfigManagerErrorCode })
    $bad = @($devices | Where-Object { $_.ConfigManagerErrorCode -notin 22, 45 })
    $off = @($devices | Where-Object { $_.ConfigManagerErrorCode -eq 22 })
    if ($bad.Count) { Add-Result 'FAIL' "$($bad.Count) in Device Manager" ($bad | ForEach-Object { Format-Device $_ }) }
    else { Add-Result 'OK' 'every device works' }
    if ($off.Count) { Add-Result 'INFO' "$($off.Count) disabled" ($off | ForEach-Object { $_.Name }) }
}

function Test-UnsignedDriver {
    $unsigned = @(Get-CimInstance Win32_PnPSignedDriver -ErrorAction Stop | Where-Object { $_.DeviceName -and $_.IsSigned -eq $false } | ForEach-Object { $_.DeviceName })
    if ($unsigned.Count) { Add-Result 'WARN' "$($unsigned.Count) unsigned" $unsigned }
    else { Add-Result 'OK' 'every driver is signed' }
}

function Test-GraphicsDriver {
    foreach ($video in Get-CimInstance Win32_VideoController -ErrorAction Stop) {
        if ($video.InfFilename -eq 'display.inf' -or $video.Name -match 'Basic Display|Basic Render') { Add-Result 'FAIL' "$($video.Name): no graphics driver; install the one from the GPU maker" }
        elseif ($video.DriverDate -and $video.DriverDate -lt (Get-Date).AddYears(-2)) { Add-Result 'WARN' ('{0} driver {1} from {2:yyyy-MM-dd}, over two years old' -f $video.Name, $video.DriverVersion, $video.DriverDate) }
        else { Add-Result 'OK' "$($video.Name) driver $($video.DriverVersion)" }
    }
}

function Test-MicrosoftFile($file) {
    $company = "$($file.VersionInfo.CompanyName)".Trim()
    if ($company -match 'Microsoft') { return $true }
    -not $company -and "$((Get-AuthenticodeSignature -LiteralPath $file.FullName).SignerCertificate.Subject)" -match '^CN=Microsoft Windows,'
}

function Get-ThirdPartyDriver {
    $filter = "State='Running' OR StartMode='Boot' OR StartMode='System' OR StartMode='Auto'"
    $drivers = foreach ($driver in Get-CimInstance Win32_SystemDriver -Filter $filter -ErrorAction Stop) {
        $path = Resolve-CommandPath $driver.PathName
        if (-not $path -or -not (Test-Path -LiteralPath $path)) { continue }
        $file = Get-Item -LiteralPath $path
        if (Test-MicrosoftFile $file) { continue }
        [pscustomobject]@{ File = $file.Name; Company = "$($file.VersionInfo.CompanyName)".Trim(); Date = $file.LastWriteTime }
    }
    $drivers | Sort-Object Company, File
}

function Test-ThirdPartyDriver {
    $drivers = @(Get-ThirdPartyDriver)
    $lines = $drivers | Group-Object Company | ForEach-Object {
        '{0}: {1}' -f $_.Name, (($_.Group | ForEach-Object { '{0} ({1:yyyy-MM})' -f $_.File, $_.Date }) -join ', ')
    }
    Add-Result 'INFO' "$($drivers.Count) running or starting with Windows" $lines
    foreach ($pattern in $suspectDrivers.Keys) {
        $hits = @($drivers | Where-Object { $_.File -match $pattern } | ForEach-Object { $_.File })
        if ($hits.Count) { Add-Result 'WARN' ('{0}: {1}; a common cause of blue screens, uninstall it if you do not need it' -f $suspectDrivers[$pattern], ($hits -join ', ')) }
    }
    $old = @($drivers | Where-Object { $_.Date -lt (Get-Date).AddYears(-3) } | ForEach-Object { '{0} ({1:yyyy-MM-dd})' -f $_.File, $_.Date })
    if ($old.Count) { Add-Result 'WARN' "$($old.Count) older than three years" $old }
}

function Get-FailedStartName($record) {
    if ($record.Id -eq 219) { return "$($record.Properties[4].Value)" -replace '^\\Driver\\', '' }
    "$($record.Properties[0].Value)" -split '\r?\n' | ForEach-Object { $_.Trim() } | Where-Object { $_ }
}

function Test-StartFailure {
    $events = @(Get-EventList @{ LogName = 'System'; Id = 7000, 7026, 219; StartTime = $since })
    $names = @($events | ForEach-Object { Get-FailedStartName $_ } | Where-Object { $_ -ne 'dam' })
    if (-not $names.Count) { Add-Result 'OK' "no services or drivers failed to start in the last $Days days"; return }
    Add-Result 'WARN' "$($names.Count) failed starts" (Get-TopCount $names 6)
}

function Test-GhostDevice {
    $ghosts = @(Get-PnpDevice -ErrorAction Stop | Where-Object { -not $_.Present })
    if ($ghosts.Count) { Add-Result 'INFO' "$($ghosts.Count) devices no longer connected keep their drivers; harmless, remove them in Device Manager > View > Show hidden devices" }
    else { Add-Result 'OK' 'none' }
}

function Test-DriverUpdate {
    $found = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher().Search("IsInstalled=0 and Type='Driver'").Updates
    if ($found.Count) { Add-Result 'INFO' "$($found.Count) offered by Windows Update" ($found | ForEach-Object { $_.Title }) }
    else { Add-Result 'OK' 'Windows Update offers none' }
}

function Test-DriverVerifier {
    $verified = Get-RegistryValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management' 'VerifyDrivers'
    if ($verified) { Add-Result 'WARN' "on for $verified; it causes blue screens on purpose, turn it off with verifier /reset" }
    else { Add-Result 'OK' 'off' }
}

function Test-DriverArea {
    Start-Area 'Drivers'
    Invoke-Check 'Devices with problems' { Test-DeviceProblem }
    Invoke-Check 'Unsigned drivers' { Test-UnsignedDriver }
    Invoke-Check 'Graphics driver' { Test-GraphicsDriver }
    Invoke-Check 'Third-party kernel drivers' { Test-ThirdPartyDriver }
    Invoke-Check 'Start failures' { Test-StartFailure }
    Invoke-Check 'Ghost devices' { Test-GhostDevice }
    Invoke-Check 'Driver updates' { Test-DriverUpdate }
    Invoke-Check 'Driver Verifier' { Test-DriverVerifier }
}
