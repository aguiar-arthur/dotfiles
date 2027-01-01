$script:SavedCount = 0
$script:ExitFailures = New-Object System.Collections.Generic.List[string]

function Get-OutputPath([string]$fileName) { Join-Path $out $fileName }

function Write-Saved([string]$fileName, [string]$note) {
    $script:SavedCount++
    Write-Status 'OK' $fileName $note
}

function Write-Empty([string]$fileName, [string]$note) {
    Write-Status 'SKIP' $fileName $note
}

function Save-Text([string]$fileName, $lines, [string]$note = 'saved') {
    $lines | Out-File (Get-OutputPath $fileName) -Encoding UTF8
    Write-Saved $fileName $note
}

function Save-Skipped([string]$fileName, [string]$reason, [string]$shown = $reason) {
    $reason | Out-File (Get-OutputPath $fileName) -Encoding UTF8
    Write-Empty $fileName $shown
}

function Save-Csv($data, [string]$name) {
    $rows = @($data | Where-Object { $null -ne $_ })
    if (-not $rows.Count) {
        '(no data)' | Out-File (Get-OutputPath "$name.txt") -Encoding UTF8
        Write-Empty $name 'no data'
        return
    }
    try {
        $rows | Export-Csv (Get-OutputPath "$name.csv") -NoTypeInformation -Encoding UTF8
        $unit = if ($rows.Count -eq 1) { 'row' } else { 'rows' }
        Write-Saved "$name.csv" "$($rows.Count) $unit"
    } catch {
        "error: $_" | Out-File (Get-OutputPath "$name.error.txt") -Encoding UTF8
        Write-Status 'FAIL' $name "$_"
    }
}

function Add-ExitFailure([string]$what) {
    if ($LASTEXITCODE) { $script:ExitFailures.Add("${what}: exit code $LASTEXITCODE") }
}

function Save-CommandOutput([string]$fileName, [string]$what, [scriptblock]$command) {
    try {
        & $command | Out-File (Get-OutputPath $fileName) -Encoding UTF8
        Add-ExitFailure $what
        if ($LASTEXITCODE) { Write-Status 'WARN' $fileName "exit code $LASTEXITCODE" } else { Write-Saved $fileName 'saved' }
    } catch {
        Write-Status 'FAIL' $fileName "$_"
    }
}

function Format-Message($record) { $record.Message -replace '\s+', ' ' }
