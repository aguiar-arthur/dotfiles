function Test-ComponentStore {
    $state = "$((Repair-WindowsImage -Online -CheckHealth -ErrorAction Stop).ImageHealthState)"
    if ($state -eq 'Healthy') { Add-Result 'OK' 'healthy' }
    else { Add-Result 'FAIL' "$state; run repair.ps1" }
}

function Test-WmiRepository {
    $null = winmgmt /verifyrepository
    if ($LASTEXITCODE -eq 0) { Add-Result 'OK' 'consistent' } else { Add-Result 'FAIL' "inconsistent (winmgmt exit $LASTEXITCODE)" }
}

function Test-SystemFile {
    $started = (Get-Date).AddSeconds(-5)
    Write-Host '  running sfc /verifyonly (several minutes)...' -ForegroundColor DarkGray
    cmd /c 'sfc /verifyonly >nul 2>&1'
    $bad = @(Select-String -Path "$env:SystemRoot\Logs\CBS\CBS.log" -Pattern '\[SR\].*(corrupt|Cannot|damaged|do not match)' -ErrorAction Stop |
        Where-Object { $_.Line -match '^(\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2})' -and [datetime]$Matches[1] -ge $started })
    if ($bad.Count) { Add-Result 'FAIL' "$($bad.Count) integrity problems in CBS.log; run repair.ps1" }
    else { Add-Result 'OK' 'no integrity violations' }
}

function Test-FileSystem {
    Write-Host '  running chkdsk /scan (several minutes)...' -ForegroundColor DarkGray
    $null = chkdsk $env:SystemDrive /scan
    if ($LASTEXITCODE -eq 0) { Add-Result 'OK' "$env:SystemDrive has no errors" }
    else { Add-Result 'WARN' "chkdsk found problems on $env:SystemDrive (exit $LASTEXITCODE)" }
}

function Test-IntegrityArea {
    Start-Area 'Integrity'
    Invoke-Check 'Component store (DISM)' { Test-ComponentStore } -Admin
    Invoke-Check 'WMI repository' { Test-WmiRepository } -Admin
    if ($Deep) {
        Invoke-Check 'System files (sfc /verifyonly)' { Test-SystemFile } -Admin
        Invoke-Check 'File system (chkdsk /scan)' { Test-FileSystem } -Admin
    }
}
