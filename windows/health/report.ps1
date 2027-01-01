$script:Results = New-Object System.Collections.Generic.List[object]
$script:Area = ''
$script:Check = ''
$statusOrder = @{ FAIL = 0; WARN = 1; INFO = 2; SKIP = 3; OK = 4 }

function Start-Area([string]$name) {
    $script:Area = $name
    Start-Step $name
}

function Add-Result([string]$status, [string]$detail, $items = @()) {
    $items = @($items | Where-Object { $_ })
    $script:Results.Add([pscustomobject]@{ Index = $script:Results.Count; Status = $status; Area = $script:Area; Check = $script:Check; Detail = $detail; Items = $items })
    Write-Status $status $script:Check $detail
    Write-Items $items
}

function Invoke-Check([string]$name, [scriptblock]$test, [switch]$Admin) {
    $script:Check = $name
    if ($Admin -and -not (Test-Administrator)) { Add-Result 'SKIP' 'needs PowerShell as Administrator'; return }
    Write-Progress -Activity 'Windows health check' -Status "$($script:Area): $name" -PercentComplete (100 * ($script:StepNumber - 1) / $script:StepCount)
    try { & $test } catch { Add-Result 'SKIP' "could not check: $($_.Exception.Message)" }
}

function Get-SortedResult {
    $script:Results | Sort-Object { $statusOrder[$_.Status] }, Index
}

function Save-HealthReport([string]$path) {
    New-Item -ItemType Directory -Force (Split-Path $path -Parent) | Out-Null
    $lines = foreach ($r in Get-SortedResult) {
        '[{0}] {1} / {2}: {3}' -f $r.Status, $r.Area, $r.Check, $r.Detail
        $r.Items | ForEach-Object { "    - $_" }
    }
    $lines | Set-Content -LiteralPath $path -Encoding UTF8
    $path
}

function Get-HealthAdvice {
    $bad = @($script:Results | Where-Object { $_.Status -eq 'FAIL' -or $_.Status -eq 'WARN' })
    $crashed = @($bad | Where-Object { $_.Check -in 'Blue screens', 'Unexpected shutdowns' })
    if ($crashed.Count) { 'Run collect-diagnostics.ps1 as Administrator: it reads the crash dumps and names the driver.' }
    if (@($bad | Where-Object { $_.Detail -match '0x1a\b' -or ($_.Items -match '0x1a\b') }).Count) {
        'Blue screens 0x1A point at memory: run Windows Memory Diagnostic (mdsched.exe) or MemTest86.'
    }
    if (@($bad | Where-Object { $_.Check -in 'Component store (DISM)', 'System files (sfc /verifyonly)', 'Services and drivers' }).Count) {
        'Run backup.ps1, then repair.ps1.'
    }
    if (-not (Test-Administrator)) { 'Run this again as Administrator to do the skipped checks.' }
}

function Write-HealthSummary([string]$report) {
    Write-Heading 'Summary'
    Write-Host '  ' -NoNewline
    foreach ($status in 'FAIL', 'WARN', 'INFO', 'SKIP', 'OK') {
        $count = @($script:Results | Where-Object { $_.Status -eq $status }).Count
        Write-Host ('{0} {1}   ' -f $count, $status) -ForegroundColor $script:Colors[$status] -NoNewline
    }
    Write-Host ''
    $attention = @(Get-SortedResult | Where-Object { $_.Status -eq 'FAIL' -or $_.Status -eq 'WARN' })
    if ($attention.Count) { Write-Heading 'Needs attention (worst first)' }
    foreach ($r in $attention) { Write-Status $r.Status $r.Check $r.Detail }
    Write-NextSteps @(Get-HealthAdvice)
    Write-Host "`n  Full report: $report" -ForegroundColor Cyan
}

function Get-EventList($filter) {
    try { Get-WinEvent -FilterHashtable $filter -ErrorAction Stop } catch {}
}

function Get-TopCount($names, [int]$limit) {
    $names | Group-Object | Sort-Object Count -Descending | Select-Object -First $limit | ForEach-Object { "$($_.Name) x$($_.Count)" }
}

function Add-CountResult([int]$count, [string]$what, [int]$failAt, $items = @()) {
    if ($count -eq 0) { Add-Result 'OK' "no $what in the last $Days days"; return }
    $status = if ($count -lt $failAt) { 'WARN' } else { 'FAIL' }
    Add-Result $status "$count $what in the last $Days days" $items
}
