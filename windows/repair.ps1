$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'lib.ps1')

$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$servicesKey = 'HKLM:\SYSTEM\CurrentControlSet\Services'

function Get-OrphanService {
    foreach ($key in Get-ChildItem -LiteralPath $servicesKey -ErrorAction SilentlyContinue) {
        if ($null -eq $key.GetValue('Type') -or $key.GetValue('Start') -eq 4) { continue }
        $command = $key.GetValue('ImagePath')
        if (Test-MissingFile $command) { [pscustomobject]@{ Name = $key.PSChildName; Path = Resolve-CommandPath $command } }
    }
}

function Remove-OrphanService($service, [string]$folder) {
    $label = $service.Name
    if (-not (Confirm-Step "Remove the service ${label}? Only if you know the program it came from is gone")) { Add-Outcome 'NO' $label 'service kept'; return }
    $backup = Join-Path $folder "service_$label.reg"
    reg export "HKLM\SYSTEM\CurrentControlSet\Services\$label" $backup /y | Out-Null
    if ($LASTEXITCODE) { Add-Outcome 'FAIL' $label 'kept: its registry key could not be saved first'; return }
    sc.exe delete $label | Out-Null
    if ($LASTEXITCODE) { Add-Outcome 'FAIL' $label "not removed (sc.exe exit $LASTEXITCODE)" }
    else { Add-Outcome 'DONE' $label "removed after the next restart; undo with: reg import `"$backup`"" }
}

function Invoke-LoggedCommand([string]$command, [string]$log) {
    Write-Host "  Running $command..." -ForegroundColor DarkGray
    cmd /c "$command > `"$log`" 2>&1"
    $code = $LASTEXITCODE
    try { (Get-Content $log -Raw) -replace "`0", '' | Set-Content $log -Encoding UTF8 } catch {}
    "exit code: $code" | Add-Content $log -Encoding UTF8
    $status = if ($code) { 'WARN' } else { 'DONE' }
    Add-Outcome $status $command.Split(' ')[0] "exit code $code, log: $log"
}

function Save-SfcDetail([string]$folder) {
    try {
        Select-String -Path "$env:SystemRoot\Logs\CBS\CBS.log" -Pattern '\[SR\]' -ErrorAction Stop |
            Select-Object -Last 3000 -ExpandProperty Line |
            Out-File (Join-Path $folder 'cbs_sfc_details.txt') -Encoding UTF8
    } catch {
        Write-Status 'WARN' 'CBS.log' $_.Exception.Message
    }
}

function Repair-SystemFile([string]$folder) {
    if (-not (Confirm-Step 'Run DISM /RestoreHealth and sfc /scannow (20 to 50 minutes, needs internet)?')) {
        Add-Outcome 'NO' 'System files' 'not checked'
        return
    }
    Invoke-LoggedCommand 'DISM /Online /Cleanup-Image /RestoreHealth' (Join-Path $folder 'dism_restorehealth.txt')
    Invoke-LoggedCommand 'sfc /scannow' (Join-Path $folder 'sfc_scannow.txt')
    Save-SfcDetail $folder
}

function Rename-UpdateCache {
    foreach ($folder in "$env:SystemRoot\SoftwareDistribution", "$env:SystemRoot\System32\catroot2") {
        if (-not (Test-Path -LiteralPath $folder)) { continue }
        Rename-Item -LiteralPath $folder -NewName "$(Split-Path $folder -Leaf).old_$stamp" -ErrorAction Stop
        Write-Status 'DONE' 'Old cache kept as' "$folder.old_$stamp"
    }
}

function Reset-UpdateCache {
    $label = 'Windows Update cache'
    if (-not (Confirm-Step 'Reset the Windows Update cache? Only when updates keep failing; the history list is cleared')) {
        Add-Outcome 'NO' $label 'not reset'
        return
    }
    $services = 'wuauserv', 'bits', 'cryptsvc'
    try {
        Stop-Service -Name $services -Force -ErrorAction Stop
        Rename-UpdateCache
        Add-Outcome 'DONE' $label 'reset'
    } catch {
        Add-Outcome 'FAIL' $label "$($_.Exception.Message) Restart the PC and try again."
    } finally {
        Start-Service -Name $services -ErrorAction SilentlyContinue
    }
}

function Invoke-Repair {
    $folder = Join-Path (Get-DiagnosticsFolder) "repair_$stamp"
    Write-Title 'Windows repair' 'Each step changes the system and asks first. Run backup.ps1 before this.'
    Start-Steps 3
    Start-Step 'Services and drivers whose file is gone'
    $orphans = @(Get-OrphanService)
    if (-not $orphans.Count) { Add-Outcome 'OK' 'Orphan services' 'none' }
    else { Write-Items ($orphans | ForEach-Object { "$($_.Name): $($_.Path)" }) 20 }
    if (-not (Test-Administrator)) {
        Write-Host "`n  Nothing was changed: run PowerShell as Administrator to repair." -ForegroundColor Yellow
        return
    }
    New-Item -ItemType Directory -Force $folder | Out-Null
    foreach ($service in $orphans) { Remove-OrphanService $service $folder }
    Start-Step 'Windows system files'
    Repair-SystemFile $folder
    Start-Step 'Windows Update'
    Reset-UpdateCache
    Write-OutcomeSummary
    Write-NextSteps @("Logs and backups are in $folder", 'Restart the PC if anything was repaired or removed.')
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-Repair }
