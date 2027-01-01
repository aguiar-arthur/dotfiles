function Get-DefenderDetection {
    if (-not (Get-Command Get-MpThreat -ErrorAction Ignore)) { return }
    $names = @{}
    Get-MpThreat -ErrorAction Ignore | ForEach-Object { $names[$_.ThreatID] = $_.ThreatName }
    Get-MpThreatDetection -ErrorAction Ignore | ForEach-Object {
        [pscustomobject]@{ Detected = $_.InitialDetectionTime; Threat = $names[$_.ThreatID]; ActionSuccess = $_.ActionSuccess
            Process = $_.ProcessName; User = $_.DomainUser; Resources = ($_.Resources -join '; ') }
    } | Sort-Object Detected -Descending
}

function Get-DefenderExclusion {
    try { $preference = Get-MpPreference -ErrorAction Stop } catch { return }
    foreach ($kind in 'ExclusionPath', 'ExclusionProcess', 'ExclusionExtension', 'ExclusionIpAddress') {
        $preference.$kind | Where-Object { $_ -and $_ -notmatch '^N/A' } | ForEach-Object { "${kind}: $_" }
    }
}

function ConvertTo-RootEntry($certificate, [string]$store) {
    $flags = @()
    if ($store -eq 'CurrentUser') { $flags += 'added for this user only' }
    if ($certificate.NotBefore -gt (Get-Date).AddYears(-1)) { $flags += 'issued in the last year' }
    [pscustomobject]@{ Store = $store; Subject = $certificate.Subject; Issuer = $certificate.Issuer; Thumbprint = $certificate.Thumbprint
        NotBefore = $certificate.NotBefore; NotAfter = $certificate.NotAfter; Flags = ($flags -join '; ') }
}

function Get-RootEntry {
    $machine = @(Get-ChildItem Cert:\LocalMachine\Root -ErrorAction Ignore)
    $machine | ForEach-Object { ConvertTo-RootEntry $_ 'LocalMachine' }
    $thumbprints = @($machine | ForEach-Object { $_.Thumbprint })
    Get-ChildItem Cert:\CurrentUser\Root -ErrorAction Ignore | Where-Object { $_.Thumbprint -notin $thumbprints } |
        ForEach-Object { ConvertTo-RootEntry $_ 'CurrentUser' }
}

function New-Section([string]$title, $items) {
    [pscustomobject]@{ Title = $title; Items = @($items | Where-Object { $_ }) }
}

function Get-AuditSection($audit) {
    $exclusions = if (Test-Administrator) { $audit.Exclusions } else { @('(needs Administrator to read)') }
    New-Section 'Defender: threats detected' ($audit.Detections | ForEach-Object { '{0:yyyy-MM-dd} {1} ({2})' -f $_.Detected, $_.Threat, $_.Resources })
    New-Section 'Defender: exclusions (malware adds these; so do some dev tools)' $exclusions
    New-Section 'Programs to review' (@($audit.Programs) + @($audit.Apps) | Where-Object { $_.Flags -and $_.Flags -match $junkLabels } | ForEach-Object { "$($_.Name) [$($_.Flags)]" })
    New-Section 'Suspicious processes' ($audit.Processes | Where-Object { Test-Suspicious $_.Flags } | ForEach-Object { "$($_.Name) (PID $($_.PID)) $($_.Path) [$($_.Flags)]" })
    New-Section 'Suspicious startup entries, tasks, services and WMI subscriptions' ($audit.Autoruns | Where-Object { Test-Suspicious $_.Flags } | ForEach-Object { "$($_.Kind): $($_.Name) -> $($_.Command) [$($_.Flags)]" })
    New-Section 'Startup entries pointing to missing files (leftovers)' ($audit.Autoruns | Where-Object { $_.Flags -match 'file missing' } | ForEach-Object { "$($_.Kind): $($_.Name) -> $($_.Path)" })
    New-Section 'Browser extensions that can read every site' ($audit.Extensions | Where-Object { $_.ReadsAllSites } | ForEach-Object { "$($_.Browser) / $($_.Profile): $($_.Name) ($($_.Id))" })
    New-Section 'Root certificates added for this user or issued in the last year' ($audit.Roots | Where-Object { $_.Flags } | ForEach-Object { "$($_.Subject) [$($_.Flags)]" })
    New-Section "Programs installed in the last $Days days" ($audit.Programs | Where-Object { $_.Flags -match 'installed recently' } | ForEach-Object { '{0:yyyy-MM-dd} {1} ({2})' -f $_.Installed, $_.Name, $_.Publisher })
}

function Save-AuditSummary($sections) {
    $lines = @(
        'Heuristics, not verdicts: a flag means "look at this", not "this is malware".'
        'For a real scan, run Microsoft Defender Offline (Windows Security > Virus & threat protection > Scan options).'
    )
    foreach ($section in $sections) {
        $lines += ''
        $lines += "== $($section.Title) ($($section.Items.Count))"
        $lines += if ($section.Items.Count) { $section.Items | ForEach-Object { "  $_" } } else { '  none' }
    }
    Save-Text '89_suspicious_summary.txt' $lines 'what deserves a look'
}

function Save-SoftwareAudit {
    Write-Host '  Checking signatures of processes and startup entries...' -ForegroundColor DarkGray
    $audit = @{}
    $audit.Processes = @(Get-ProcessEntry)
    Save-Csv $audit.Processes '80_processes'
    Save-Csv (Get-ConnectionEntry $audit.Processes) '81_network_connections'
    $audit.Autoruns = @(Get-AutorunEntry)
    Save-Csv $audit.Autoruns '82_autoruns'
    $audit.Programs = @(Get-ProgramEntry)
    Save-Csv $audit.Programs '83_installed_programs_detail'
    $audit.Apps = @(Get-StoreAppEntry)
    Save-Csv $audit.Apps '84_store_apps'
    $audit.Extensions = @(Get-ExtensionEntry)
    Save-Csv $audit.Extensions '85_browser_extensions'
    $audit.Detections = @(Get-DefenderDetection)
    Save-Csv $audit.Detections '86_defender_detections'
    $audit.Exclusions = @(Get-DefenderExclusion)
    Save-Csv ($audit.Exclusions | ForEach-Object { [pscustomobject]@{ Exclusion = $_ } }) '86_defender_exclusions'
    $audit.Roots = @(Get-RootEntry)
    Save-Csv $audit.Roots '87_root_certificates'
    $script:AuditSections = @(Get-AuditSection $audit)
    Save-AuditSummary $script:AuditSections
}
