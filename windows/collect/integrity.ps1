function Remove-NulCharacter([string]$path) {
    try { (Get-Content $path -Raw) -replace "`0", '' | Set-Content $path -Encoding UTF8 } catch {}
}

function Save-ComponentStore {
    if (-not (Test-Administrator)) { Save-Skipped '60_dism_checkhealth.txt' 'skipped: needs Administrator'; return }
    Save-CommandOutput '60_dism_checkhealth.txt' 'DISM /CheckHealth' { DISM /Online /Cleanup-Image /CheckHealth }
}

function Save-SystemFileCheck {
    $path = Get-OutputPath '61_sfc_verifyonly.txt'
    Write-Host '  Running sfc /verifyonly (may take a while)...' -ForegroundColor DarkGray
    cmd /c "sfc /verifyonly > `"$path`" 2>&1"
    $code = $LASTEXITCODE
    Remove-NulCharacter $path
    "exit code: $code" | Add-Content $path -Encoding UTF8
    Write-Saved '61_sfc_verifyonly.txt' "exit code $code"
}

function Save-FileSystemCheck {
    $path = Get-OutputPath '62_chkdsk_scan.txt'
    Write-Host '  Running chkdsk /scan (read-only)...' -ForegroundColor DarkGray
    chkdsk $env:SystemDrive /scan | Out-File $path -Encoding UTF8
    $code = $LASTEXITCODE
    "exit code: $code" | Add-Content $path -Encoding UTF8
    Write-Saved '62_chkdsk_scan.txt' "exit code $code"
}

function Save-Integrity {
    Save-ComponentStore
    if (-not $Deep) { Save-Skipped '61_sfc_skipped.txt' 'Skipped. Run again with -Deep to include sfc /verifyonly and chkdsk /scan.' 'only with -Deep'; return }
    Save-SystemFileCheck
    Save-FileSystemCheck
}
