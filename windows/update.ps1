$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'lib.ps1')

function Update-Program {
    $label = 'Programs (winget)'
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Add-Outcome 'SKIP' $label 'winget is missing; install App Installer from the Microsoft Store'
        return
    }
    Write-Host '  Looking for newer versions...' -ForegroundColor DarkGray
    winget upgrade --accept-source-agreements --disable-interactivity | Out-Host
    if ($LASTEXITCODE) { Add-Outcome 'FAIL' $label "winget could not list updates (exit $LASTEXITCODE)"; return }
    if (-not (Confirm-Step 'Upgrade every program listed above?')) { Add-Outcome 'NO' $label 'nothing upgraded'; return }
    winget upgrade --all --accept-package-agreements --accept-source-agreements --disable-interactivity | Out-Host
    if ($LASTEXITCODE) { Add-Outcome 'WARN' $label "some upgrades failed (exit $LASTEXITCODE), see the lines above" }
    else { Add-Outcome 'DONE' $label 'upgraded' }
}

function Find-WindowsUpdate($session) {
    @($session.CreateUpdateSearcher().Search('IsInstalled=0 and IsHidden=0').Updates)
}

function New-UpdateCollection($updates) {
    $collection = New-Object -ComObject Microsoft.Update.UpdateColl
    foreach ($update in $updates) {
        if (-not $update.EulaAccepted) { $update.AcceptEula() }
        [void]$collection.Add($update)
    }
    # why: the comma keeps PowerShell from unrolling the COM collection
    , $collection
}

function Install-WindowsUpdate($session, $updates) {
    $collection = New-UpdateCollection $updates
    Write-Host "  Downloading $($collection.Count) updates..." -ForegroundColor DarkGray
    $downloader = $session.CreateUpdateDownloader()
    $downloader.Updates = $collection
    [void]$downloader.Download()
    Write-Host '  Installing...' -ForegroundColor DarkGray
    $installer = $session.CreateUpdateInstaller()
    $installer.Updates = $collection
    $installer.Install()
}

function Write-InstallResult($result, $updates) {
    $failed = 0
    for ($i = 0; $i -lt $updates.Count; $i++) {
        $code = $result.GetUpdateResult($i).ResultCode
        if ($code -eq 2) { Write-Status 'DONE' 'Installed' $updates[$i].Title }
        else { Write-Status 'FAIL' "Not installed (result $code)" $updates[$i].Title; $failed++ }
    }
    $restart = if ($result.RebootRequired) { '; restart the PC to finish' } else { '' }
    $status = if ($failed) { 'WARN' } else { 'DONE' }
    Add-Outcome $status 'Windows Update' ('{0} of {1} installed{2}' -f ($updates.Count - $failed), $updates.Count, $restart)
}

function Update-Windows {
    $label = 'Windows Update'
    try {
        Write-Host '  Searching (can take a minute)...' -ForegroundColor DarkGray
        $session = New-Object -ComObject Microsoft.Update.Session
        $updates = @(Find-WindowsUpdate $session)
        if (-not $updates.Count) { Add-Outcome 'OK' $label 'nothing pending'; return }
        Write-Items ($updates | ForEach-Object { $_.Title }) 20
        if (-not (Test-Administrator)) { Add-Outcome 'SKIP' $label "$($updates.Count) pending; installing needs Administrator"; return }
        if (-not (Confirm-Step 'Install them, accepting their license terms?')) { Add-Outcome 'NO' $label "$($updates.Count) left pending"; return }
        Write-InstallResult (Install-WindowsUpdate $session $updates) $updates
    } catch {
        Add-Outcome 'FAIL' $label $_.Exception.Message
    }
}

function Update-DefenderSignature {
    $label = 'Defender signatures'
    if (-not (Get-Command Update-MpSignature -ErrorAction SilentlyContinue)) { Add-Outcome 'SKIP' $label 'Microsoft Defender is not available'; return }
    if (-not (Confirm-Step 'Update the Microsoft Defender signatures now?')) { Add-Outcome 'NO' $label 'not updated'; return }
    try { Update-MpSignature -ErrorAction Stop; Add-Outcome 'DONE' $label 'up to date' }
    catch { Add-Outcome 'FAIL' $label $_.Exception.Message }
}

function Invoke-Update {
    Write-Title 'Windows updates' 'Each step lists what is pending and asks before installing. The PC is never restarted for you.'
    Start-Steps 3
    Start-Step 'Programs'
    Update-Program
    Start-Step 'Windows Update'
    Update-Windows
    Start-Step 'Microsoft Defender'
    Update-DefenderSignature
    Write-OutcomeSummary
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-Update }
