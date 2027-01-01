$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'lib.ps1')

$keepDays = 7

function Get-OldFile([string]$root, [datetime]$limit) {
    $pending = New-Object System.Collections.Generic.Stack[string]
    $pending.Push($root)
    while ($pending.Count) {
        foreach ($item in Get-ChildItem -LiteralPath $pending.Pop() -Force -ErrorAction SilentlyContinue) {
            # why: Windows PowerShell follows junctions, which can lead out of the temp folder
            if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($item.PSIsContainer) { $pending.Push($item.FullName) }
            elseif ($item.LastWriteTime -lt $limit -and $item.CreationTime -lt $limit) { $item }
        }
    }
}

function Remove-FileList($files) {
    $removed = 0
    foreach ($file in $files) {
        try { Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop; $removed++ } catch {}
    }
    $removed
}

function Clear-TempFolder([string]$label, [string]$path) {
    Write-Host "  Scanning $path..." -ForegroundColor DarkGray
    $files = @(Get-OldFile $path (Get-Date).AddDays(-$keepDays))
    if (-not $files.Count) { Add-Outcome 'OK' $label "nothing older than $keepDays days"; return }
    $size = '{0:N0} MB' -f (($files | Measure-Object Length -Sum).Sum / 1MB)
    if (-not (Confirm-Step "Delete $($files.Count) files older than $keepDays days ($size)?")) { Add-Outcome 'NO' $label "$size kept"; return }
    $removed = Remove-FileList $files
    Add-Outcome 'DONE' $label ('deleted {0}, kept {1} that are in use or protected' -f $removed, ($files.Count - $removed))
}

function Invoke-Removal([string]$label, [string]$question, [scriptblock]$remove) {
    if (-not (Confirm-Step $question)) { Add-Outcome 'NO' $label 'kept'; return }
    try { & $remove; Add-Outcome 'DONE' $label 'cleared' }
    catch { Add-Outcome 'FAIL' $label $_.Exception.Message }
}

function Clear-DeletedFile {
    Invoke-Removal 'Recycle Bin' 'Empty the Recycle Bin? Its files cannot be recovered afterwards' {
        Clear-RecycleBin -Force -ErrorAction Stop
    }
}

function Clear-DeliveryCache {
    Invoke-Removal 'Delivery Optimization' 'Delete the downloaded update files kept for sharing?' {
        Delete-DeliveryOptimizationCache -Force -ErrorAction Stop
    }
}

function Clear-OldComponent {
    Invoke-Removal 'Old Windows components' 'Remove replaced component versions (DISM, several minutes)?' {
        DISM /Online /Cleanup-Image /StartComponentCleanup | Out-Host
        if ($LASTEXITCODE) { throw "DISM failed (exit $LASTEXITCODE)" }
    }
}

function Invoke-AdminStep([string]$label, [scriptblock]$step) {
    if (Test-Administrator) { & $step } else { Add-Outcome 'SKIP' $label 'needs Administrator' }
}

function Get-FreeSpaceGB { (Get-PSDrive $env:SystemDrive.TrimEnd(':')).Free / 1GB }

function Invoke-Cleanup {
    Write-Title 'Windows cleanup' 'Each step asks before deleting. Crash dumps and Downloads are never touched.'
    $before = Get-FreeSpaceGB
    Start-Steps 5
    Start-Step 'Your temp files'
    Clear-TempFolder 'Your temp files' $env:TEMP
    Start-Step 'Windows temp files'
    Invoke-AdminStep 'Windows temp files' { Clear-TempFolder 'Windows temp files' "$env:SystemRoot\Temp" }
    Start-Step 'Recycle Bin'
    Clear-DeletedFile
    Start-Step 'Update download cache'
    Invoke-AdminStep 'Delivery Optimization' { Clear-DeliveryCache }
    Start-Step 'Old Windows components'
    Invoke-AdminStep 'Old Windows components' { Clear-OldComponent }
    Write-OutcomeSummary
    Write-Host ("`n  Freed {0:N1} GB; {1:N0} GB free on {2}" -f [math]::Max(0, (Get-FreeSpaceGB) - $before), (Get-FreeSpaceGB), $env:SystemDrive) -ForegroundColor Green
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-Cleanup }
