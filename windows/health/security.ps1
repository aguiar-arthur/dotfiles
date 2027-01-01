function Test-Antivirus {
    $defender = $null
    try { $defender = Get-MpComputerStatus -ErrorAction Stop } catch {}
    if ($defender -and $defender.AntivirusEnabled) {
        if (-not $defender.RealTimeProtectionEnabled) { Add-Result 'WARN' 'Microsoft Defender real-time protection is off' }
        elseif ($defender.AntivirusSignatureAge -gt 7) { Add-Result 'WARN' "Defender signatures are $($defender.AntivirusSignatureAge) days old" }
        else { Add-Result 'OK' 'Microsoft Defender on and up to date' }
        return
    }
    $others = @(Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop | ForEach-Object { $_.displayName })
    if ($others.Count) { Add-Result 'INFO' ('Defender off, using {0}' -f ($others -join ', ')) } else { Add-Result 'FAIL' 'no antivirus is on' }
}

function Test-MemoryIntegrity {
    $guard = Get-CimInstance -Namespace root/Microsoft/Windows/DeviceGuard -ClassName Win32_DeviceGuard -ErrorAction Stop
    if ($guard.SecurityServicesRunning -contains 2) { Add-Result 'OK' 'on; drivers that break it cannot load' }
    else { Add-Result 'INFO' 'off; Windows Security > Device security > Core isolation lists the drivers that keep it off' }
    if ((Get-RegistryValue 'HKLM:\SYSTEM\CurrentControlSet\Control\CI\Config' 'VulnerableDriverBlocklistEnable') -eq 0) {
        Add-Result 'WARN' 'the vulnerable driver blocklist is off'
    }
}

function Test-ForeignLoad($record) {
    $file = "$($record.Properties[1].Value)"
    $process = "$($record.Properties[3].Value)"
    -not $file.StartsWith((Split-Path $process -Parent), [StringComparison]::OrdinalIgnoreCase)
}

function Test-BlockedCode {
    $events = @(Get-EventList @{ LogName = 'Microsoft-Windows-CodeIntegrity/Operational'; Id = 3033, 3063; StartTime = $since })
    $loads = @($events | Where-Object { Test-ForeignLoad $_ } |
        ForEach-Object { '{0} into {1}' -f (Split-Path "$($_.Properties[1].Value)" -Leaf), (Split-Path "$($_.Properties[3].Value)" -Leaf) })
    if (-not $loads.Count) { Add-Result 'OK' "no code blocked from loading into other programs in the last $Days days"; return }
    Add-Result 'WARN' "$($loads.Count) unsigned loads blocked, a program injecting into others" (Get-TopCount $loads 6)
}

function Test-DefenderDetection {
    if (-not (Get-Command Get-MpThreat -ErrorAction SilentlyContinue)) { Add-Result 'SKIP' 'Microsoft Defender is not available'; return }
    $threats = @(Get-MpThreat -ErrorAction SilentlyContinue)
    $names = @{}
    $threats | ForEach-Object { $names[$_.ThreatID] = $_.ThreatName }
    $active = @($threats | Where-Object { $_.IsActive } | ForEach-Object { $_.ThreatName })
    $recent = @(Get-MpThreatDetection -ErrorAction SilentlyContinue | Where-Object { $_.InitialDetectionTime -gt $since } | ForEach-Object { $names[$_.ThreatID] } | Sort-Object -Unique)
    if ($active.Count) { Add-Result 'FAIL' 'threats still active; run a Microsoft Defender Offline scan' $active }
    if ($recent.Count) { Add-Result 'WARN' "$($recent.Count) threats detected in the last $Days days" $recent }
    if (-not $active.Count -and -not $recent.Count) { Add-Result 'OK' "nothing detected in the last $Days days" }
}

function Test-DefenderExclusion {
    $preference = Get-MpPreference -ErrorAction Stop
    $list = @(foreach ($kind in 'ExclusionPath', 'ExclusionProcess', 'ExclusionExtension', 'ExclusionIpAddress') {
        $preference.$kind | Where-Object { $_ -and $_ -notmatch '^N/A' }
    })
    if ($list.Count) { Add-Result 'WARN' "$($list.Count) files or folders Defender never scans (malware adds these; so do some dev tools)" $list }
    else { Add-Result 'OK' 'none' }
}

function Test-WmiPersistence {
    $consumers = @(Get-CimInstance -Namespace root/subscription -ClassName __EventConsumer -ErrorAction Stop | Where-Object { $_.Name -ne 'SCM Event Log Consumer' })
    if ($consumers.Count) { Add-Result 'WARN' 'programs started by WMI events, a hiding place for malware' ($consumers | ForEach-Object { "$($_.Name) ($($_.CimClass.CimClassName))" }) }
    else { Add-Result 'OK' 'none' }
}

function Test-Firewall {
    $off = @(Get-NetFirewallProfile -ErrorAction Stop | Where-Object { "$($_.Enabled)" -ne 'True' } | ForEach-Object { $_.Name })
    if ($off.Count) { Add-Result 'WARN' ('off for {0}' -f ($off -join ', ')) } else { Add-Result 'OK' 'on for every profile' }
}

function Test-UserAccountControl {
    if ((Get-RegistryValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'EnableLUA') -eq 0) { Add-Result 'FAIL' 'off; the Store and many apps break without it' }
    else { Add-Result 'OK' 'on' }
}

function Test-HostsFile {
    $path = "$env:SystemRoot\System32\drivers\etc\hosts"
    if (-not (Test-Path -LiteralPath $path)) { Add-Result 'INFO' 'no hosts file'; return }
    $entries = @(Get-Content -LiteralPath $path -ErrorAction Stop | ForEach-Object { $_.Trim() } |
        Where-Object { $_ -and -not $_.StartsWith('#') -and $_ -notmatch '\slocalhost$' })
    if ($entries.Count) { Add-Result 'WARN' "$($entries.Count) custom entries" $entries }
    else { Add-Result 'OK' 'no custom entries' }
}

function Test-Proxy {
    $settings = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
    $script = Get-RegistryValue $settings 'AutoConfigURL'
    if ((Get-RegistryValue $settings 'ProxyEnable') -eq 1) { Add-Result 'INFO' "proxy $(Get-RegistryValue $settings 'ProxyServer')" }
    elseif ($script) { Add-Result 'INFO' "proxy script $script" }
    else { Add-Result 'OK' 'no proxy' }
}

function Test-Dns {
    try {
        Resolve-DnsName -Name www.microsoft.com -QuickTimeout -ErrorAction Stop | Out-Null
        Add-Result 'OK' 'names resolve'
    } catch { Add-Result 'WARN' 'cannot resolve www.microsoft.com: no internet or broken DNS' }
}

function Test-SecurityArea {
    Start-Area 'Security and network'
    Invoke-Check 'Antivirus' { Test-Antivirus }
    Invoke-Check 'Memory integrity' { Test-MemoryIntegrity }
    Invoke-Check 'Blocked code' { Test-BlockedCode }
    Invoke-Check 'Defender detections' { Test-DefenderDetection }
    Invoke-Check 'Defender exclusions' { Test-DefenderExclusion } -Admin
    Invoke-Check 'WMI persistence' { Test-WmiPersistence } -Admin
    Invoke-Check 'Firewall' { Test-Firewall }
    Invoke-Check 'UAC' { Test-UserAccountControl }
    Invoke-Check 'Hosts file' { Test-HostsFile }
    Invoke-Check 'Proxy' { Test-Proxy }
    Invoke-Check 'DNS' { Test-Dns }
}
