function ConvertTo-ThirdPartyDriver($driver) {
    $path = Resolve-CommandPath $driver.PathName
    if (-not $path -or -not (Test-Path -LiteralPath $path)) { return }
    $file = Get-Item -LiteralPath $path
    $signer = "$((Get-AuthenticodeSignature -LiteralPath $path).SignerCertificate.Subject)"
    if ("$($file.VersionInfo.CompanyName)" -match 'Microsoft' -or $signer -match '^CN=Microsoft Windows,') { return }
    [pscustomobject]@{ Name = $driver.Name; State = $driver.State; StartMode = $driver.StartMode; Company = $file.VersionInfo.CompanyName
        Version = $file.VersionInfo.FileVersion; FileDate = $file.LastWriteTime; Signer = $signer; Path = $path }
}

function Save-DriverLog {
    try {
        $lines = Get-Content "$env:SystemRoot\INF\setupapi.dev.log" -Tail 5000 -ErrorAction Stop
        Save-Text '17_setupapi_dev_log_tail.txt' $lines
    } catch { Write-Empty '17_setupapi_dev_log_tail.txt' 'log not readable' }
}

function Save-Driver {
    Save-Csv (Get-CimInstance Win32_PnPSignedDriver | Where-Object { $_.DeviceName } |
        Select-Object DeviceName, DeviceClass, Manufacturer, DriverVersion, DriverDate, InfName, IsSigned | Sort-Object DeviceClass, DeviceName) '11_drivers_pnp'
    Save-CommandOutput '12_driverquery.csv' 'driverquery' { driverquery /v /fo csv }
    Save-Csv (Get-CimInstance Win32_SystemDriver | ForEach-Object { ConvertTo-ThirdPartyDriver $_ } | Sort-Object Company, Name) '13_third_party_drivers'
    Save-CommandOutput '14_driver_store.txt' 'pnputil /enum-drivers' { pnputil /enum-drivers }
    Save-CommandOutput '15_devices_with_problems.txt' 'pnputil /enum-devices' { pnputil /enum-devices /problem }
    Save-Csv (Get-PnpDevice | Where-Object { -not $_.Present } | Select-Object Class, FriendlyName, InstanceId | Sort-Object Class, FriendlyName) '16_ghost_devices'
    Save-DriverLog
}
