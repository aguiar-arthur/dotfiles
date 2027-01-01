$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'lib.ps1')

$diagnosticKinds = @(
    [pscustomobject]@{ Label = 'Health reports'; Pattern = 'health_*.txt'; Note = '' }
    [pscustomobject]@{ Label = 'Collections and ZIPs'; Pattern = 'collection_*'; Note = 'crash dumps in them cannot be collected again if Windows already deleted them' }
    [pscustomobject]@{ Label = 'Monitor logs'; Pattern = 'monitor_*.csv'; Note = '' }
    [pscustomobject]@{ Label = 'Repair logs'; Pattern = 'repair_*'; Note = 'they hold the backups that undo removed services' }
)

function Get-DiagnosticItem([string]$folder, [string]$pattern) {
    Get-ChildItem -LiteralPath $folder -Filter $pattern -Force -ErrorAction SilentlyContinue | Sort-Object Name
}

function Get-SizeMB($items) {
    $files = $items | ForEach-Object { if ($_.PSIsContainer) { Get-ChildItem -LiteralPath $_.FullName -Recurse -File -Force -ErrorAction SilentlyContinue } else { $_ } }
    ($files | Measure-Object Length -Sum).Sum / 1MB
}

function Remove-DiagnosticItem($items) {
    $removed = 0
    foreach ($item in $items) {
        try { Remove-Item -LiteralPath $item.FullName -Recurse -Force -ErrorAction Stop; $removed++ }
        catch { Write-Status 'WARN' $item.Name $_.Exception.Message }
    }
    $removed
}

function Clear-DiagnosticKind([string]$folder, $kind) {
    $items = @(Get-DiagnosticItem $folder $kind.Pattern)
    if (-not $items.Count) { Add-Outcome 'OK' $kind.Label 'none'; return }
    $unit = if ($items.Count -eq 1) { 'item' } else { 'items' }
    $size = '{0} {1}, {2:N1} MB' -f $items.Count, $unit, (Get-SizeMB $items)
    Write-Items ($items | ForEach-Object { $_.Name })
    if ($kind.Note) { Write-Wrapped "Note: $($kind.Note)." 4 'Yellow' }
    if (-not (Confirm-Step "Delete for good: ${size}?")) { Add-Outcome 'NO' $kind.Label "$size kept"; return }
    $removed = Remove-DiagnosticItem $items
    $status = if ($removed -eq $items.Count) { 'DONE' } else { 'WARN' }
    Add-Outcome $status $kind.Label "$removed of $($items.Count) deleted"
}

function Invoke-ClearDiagnostics {
    $folder = Get-DiagnosticsFolder
    Write-Title 'Clear diagnostics' "Deletes what the other scripts saved in $folder. Each kind is listed and asks first." -NoAdminNeeded
    if (-not (Test-Path -LiteralPath $folder)) { Write-Host "`n  Nothing to delete: the folder does not exist."; return }
    Start-Steps $diagnosticKinds.Count
    foreach ($kind in $diagnosticKinds) {
        Start-Step $kind.Label
        Clear-DiagnosticKind $folder $kind
    }
    Write-OutcomeSummary
    if ($folder -match 'OneDrive') { Write-NextSteps @('OneDrive keeps deleted files in its online recycle bin: empty it to remove them from the cloud.') }
}

if ($MyInvocation.InvocationName -ne '.') { Invoke-ClearDiagnostics }
