$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'lib.ps1')

function Get-BackupFolder {
    Join-Path $env:USERPROFILE ('windows-backup\' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
}

function Export-ProgramList([string]$folder) {
    $label = 'Program list'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { Add-Outcome 'SKIP' $label 'winget is missing'; return }
    $list = Join-Path $folder 'programs.json'
    winget export -o $list --accept-source-agreements --disable-interactivity |
        Out-File (Join-Path $folder 'programs_not_in_winget.txt') -Encoding UTF8
    if (Test-Path -LiteralPath $list) { Add-Outcome 'DONE' $label "programs.json (restore with: winget import -i `"$list`")" }
    else { Add-Outcome 'FAIL' $label "winget export failed (exit $LASTEXITCODE)" }
}

function Test-SystemProtection {
    [bool](Get-RegistryValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'RPSessionInterval')
}

function Enable-SystemProtection {
    if (-not (Confirm-Step "System Protection is off. Turn it on for ${env:SystemDrive}?")) { return $false }
    try { Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop; $true }
    catch { Write-Status 'FAIL' 'System Protection' $_.Exception.Message; $false }
}

function New-RestorePoint {
    $label = 'Restore point'
    if (-not ((Test-SystemProtection) -or (Enable-SystemProtection))) { Add-Outcome 'SKIP' $label 'System Protection is off'; return }
    try {
        Checkpoint-Computer -Description 'backup.ps1' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop -WarningVariable skipped -WarningAction SilentlyContinue
        if ($skipped) { Add-Outcome 'WARN' $label "not created: $skipped" } else { Add-Outcome 'DONE' $label 'created' }
    } catch {
        Add-Outcome 'FAIL' $label $_.Exception.Message
    }
}

function Export-Driver([string]$folder) {
    $label = 'Third-party drivers'
    $drivers = Join-Path $folder 'drivers'
    New-Item -ItemType Directory -Force $drivers | Out-Null
    Write-Host '  Exporting drivers (a few minutes)...' -ForegroundColor DarkGray
    pnputil /export-driver * $drivers | Out-File (Join-Path $folder 'drivers.txt') -Encoding UTF8
    if ($LASTEXITCODE) { Add-Outcome 'FAIL' $label "pnputil failed (exit $LASTEXITCODE), see drivers.txt" }
    else { Add-Outcome 'DONE' $label 'drivers\ (restore with: pnputil /add-driver drivers\*.inf /subdirs /install)' }
}

function Get-RecoveryAdvice($volume) {
    $ids = @($volume.KeyProtector | Where-Object { "$($_.KeyProtectorType)" -eq 'RecoveryPassword' } | ForEach-Object { $_.KeyProtectorId })
    if ($ids.Count) { "encrypted; check you have the recovery key for ID $($ids -join ', ') at https://account.microsoft.com/devices/recoverykey" }
    else { 'encrypted and has no recovery key; add one in Control Panel > BitLocker' }
}

function Test-RecoveryKey {
    try {
        $volumes = @(Get-BitLockerVolume -ErrorAction Stop | Where-Object { "$($_.VolumeStatus)" -ne 'FullyDecrypted' })
    } catch {
        Add-Outcome 'SKIP' 'BitLocker' $_.Exception.Message
        return
    }
    if (-not $volumes.Count) { Add-Outcome 'OK' 'BitLocker' 'no drive is encrypted'; return }
    foreach ($volume in $volumes) { Add-Outcome 'WARN' "BitLocker $($volume.MountPoint)" (Get-RecoveryAdvice $volume) }
}

function Invoke-AdminStep([string]$label, [scriptblock]$step) {
    if (Test-Administrator) { & $step } else { Add-Outcome 'SKIP' $label 'needs Administrator' }
}

function Invoke-Backup {
    $folder = Get-BackupFolder
    Write-Title 'Windows backup' "Saves what helps rebuild or roll back this PC, to $folder"
    New-Item -ItemType Directory -Force $folder | Out-Null
    Start-Steps 4
    Start-Step 'Installed programs'
    Export-ProgramList $folder
    Start-Step 'Restore point'
    Invoke-AdminStep 'Restore point' { New-RestorePoint }
    Start-Step 'Drivers'
    Invoke-AdminStep 'Third-party drivers' { Export-Driver $folder }
    Start-Step 'BitLocker recovery key'
    Invoke-AdminStep 'BitLocker' { Test-RecoveryKey }
    Write-OutcomeSummary
    Write-NextSteps @(
        "Copy $folder to another drive: it is on the same disk as Windows."
        'Back up your own files separately: none are in this folder.'
    )
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-Backup }
