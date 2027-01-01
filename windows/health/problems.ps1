$blueScreenFilter = @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WER-SystemErrorReporting'; Id = 1001; StartTime = $since }

function Format-BlueScreen($record) {
    $code = ("$($record.Properties[0].Value)" -split ' ')[0] -replace '^0x0*', '0x'
    '{0:yyyy-MM-dd HH:mm}  stop code {1}' -f $record.TimeCreated, $code
}

function Test-BlueScreen {
    $events = @(Get-EventList $blueScreenFilter)
    Add-CountResult $events.Count 'blue screens' 1 ($events | ForEach-Object { Format-BlueScreen $_ })
}

function Test-UnexpectedShutdown {
    $events = @(Get-EventList @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-Kernel-Power'; Id = 41; StartTime = $since })
    $items = $events | ForEach-Object {
        $cause = if ($_.Properties[0].Value) { 'blue screen' } else { 'no blue screen: power cut, freeze or power button' }
        '{0:yyyy-MM-dd HH:mm}  {1}' -f $_.TimeCreated, $cause
    }
    Add-CountResult $events.Count 'unexpected shutdowns (Kernel-Power 41)' 3 $items
}

function Test-HardwareError {
    Add-CountResult @(Get-EventList @{ LogName = 'System'; ProviderName = 'Microsoft-Windows-WHEA-Logger'; StartTime = $since }).Count 'WHEA hardware errors' 10
}

function Test-DiskError {
    $disk = @(Get-EventList @{ LogName = 'System'; ProviderName = 'disk'; Id = 7, 51, 153; StartTime = $since })
    $files = @(Get-EventList @{ LogName = 'System'; ProviderName = 'Ntfs'; Id = 55, 98; StartTime = $since })
    Add-CountResult ($disk.Count + $files.Count) 'disk or file system errors' 1
}

function Test-GraphicsReset {
    Add-CountResult @(Get-EventList @{ LogName = 'System'; ProviderName = 'Display'; Id = 4101; StartTime = $since }).Count 'graphics driver resets' 3
}

function Test-AppCrash {
    $events = @(Get-EventList @{ LogName = 'Application'; ProviderName = 'Application Error'; Id = 1000; StartTime = $since })
    if (-not $events.Count) { Add-Result 'OK' "no app crashes in the last $Days days"; return }
    $status = if ($events.Count -ge 10) { 'WARN' } else { 'INFO' }
    Add-Result $status "$($events.Count) app crashes, most often" (Get-TopCount ($events | ForEach-Object { $_.Properties[0].Value }) 5)
}

function Get-NamedDump {
    Get-EventList $blueScreenFilter | ForEach-Object { if ($_.Message -match '([A-Za-z]:\\\S+\.dmp)') { $Matches[1].TrimEnd('.') } }
}

function Test-DumpFile {
    $folder = "$env:SystemRoot\Minidump"
    $dumps = @()
    if (Test-Path -LiteralPath $folder) { $dumps = @(Get-ChildItem -LiteralPath $folder -Filter *.dmp -ErrorAction Stop | Where-Object { $_.LastWriteTime -gt $since }) }
    $gone = @(Get-NamedDump | Where-Object { -not (Test-Path -LiteralPath $_) })
    if ($gone.Count) { Add-Result 'WARN' "$($gone.Count) dumps named by blue screens were deleted (Storage Sense or Disk Cleanup removes them)" $gone }
    if ($dumps.Count) { Add-Result 'INFO' "$($dumps.Count) minidumps in $folder; collect-diagnostics.ps1 copies and analyzes them" }
    elseif (-not $gone.Count) { Add-Result 'OK' 'no new minidumps' }
}

function Test-ProblemArea {
    Start-Area "Problems in the last $Days days"
    Invoke-Check 'Blue screens' { Test-BlueScreen }
    Invoke-Check 'Unexpected shutdowns' { Test-UnexpectedShutdown }
    Invoke-Check 'Hardware errors (WHEA)' { Test-HardwareError }
    Invoke-Check 'Disk errors' { Test-DiskError }
    Invoke-Check 'Graphics driver resets' { Test-GraphicsReset }
    Invoke-Check 'App crashes' { Test-AppCrash }
    Invoke-Check 'Crash dump files' { Test-DumpFile } -Admin
}
