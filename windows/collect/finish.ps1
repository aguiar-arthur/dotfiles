function Get-RecordedFailure {
    $recorded = @($Error | Where-Object { $_.FullyQualifiedErrorId -notmatch '^(NoMatching(Events|Providers|Logs)Found|LogsAndProvidersDontOverlap)' })
    [array]::Reverse($recorded)
    @($recorded | ForEach-Object { '{0}: {1}' -f $_.InvocationInfo.MyCommand, $_.Exception.Message }) + @($script:ExitFailures)
}

function Save-FailureList {
    $failures = @(Get-RecordedFailure)
    if ($failures.Count) { $failures | Out-File (Get-OutputPath 'errors.txt') -Encoding UTF8 }
    $failures.Count
}

function Compress-Collection {
    $zip = "$out.zip"
    try {
        Compress-Archive -Path "$out\*" -DestinationPath $zip -Force
        $zip
    } catch {
        Write-Status 'FAIL' 'ZIP' "could not create it: $_"
    }
}

function Write-AuditHighlight {
    Write-Heading 'Worth a look (details in 89_suspicious_summary.txt)'
    $found = @($script:AuditSections | Where-Object { $_.Items.Count -and "$($_.Items[0])" -notmatch '^\(needs' })
    if (-not $found.Count) { Write-Host '  Nothing flagged.' }
    foreach ($section in $found) {
        Write-Host "  $($section.Title) ($($section.Items.Count))" -ForegroundColor Yellow
        Write-Items $section.Items 4
    }
}

function Write-DumpHighlight {
    if (-not $script:DumpVerdicts) { return }
    Write-Heading 'Crash dumps'
    foreach ($v in $script:DumpVerdicts) {
        Write-Status 'INFO' ('{0:yyyy-MM-dd HH:mm}' -f $v.Date) "stop code $($v.BugCheck), driver $($v.Image), process $($v.Process)"
    }
}

function Write-CollectionSummary([datetime]$start) {
    $problems = Save-FailureList
    $zip = Compress-Collection
    Write-DumpHighlight
    Write-AuditHighlight
    Write-Heading 'Summary'
    Write-Status 'DONE' 'Files saved' "$($script:SavedCount) in $([math]::Round(((Get-Date) - $start).TotalSeconds)) s"
    if ($problems) { Write-Status 'WARN' 'Not collected' "$problems problem(s), listed in errors.txt" }
    Write-Status 'INFO' 'Folder' $out
    if ($zip) { Write-Status 'INFO' 'ZIP' $zip }
    $steps = @()
    if (-not (Test-Administrator)) { $steps += 'Run this again as Administrator to get the crash dumps and the skipped data.' }
    $steps += 'Read the files before sharing them: they hold computer and user names, serial numbers, event messages and crash dumps (pieces of memory).'
    $steps += 'Nothing was changed. To repair Windows, run backup.ps1 and then repair.ps1.'
    Write-NextSteps $steps
}
