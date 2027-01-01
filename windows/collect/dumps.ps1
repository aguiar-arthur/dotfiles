$dumpTimeoutMinutes = 5

function Copy-Minidump([string]$folder) {
    try {
        Copy-Item "$env:SystemRoot\Minidump\*.dmp" $folder -ErrorAction Stop
    } catch {
        'no minidumps (or no permission)' | Out-File (Join-Path $folder 'README.txt')
    }
}

function Save-DumpFileList {
    $memory = "$env:SystemRoot\Memory.dmp"
    if (Test-Path -LiteralPath $memory) {
        Save-Csv (Get-ChildItem $memory | Select-Object FullName, Length, LastWriteTime) '31_memory_dmp_info'
    }
    if (-not (Test-Administrator)) { Write-Empty '32_livekernelreports' 'needs Administrator'; return }
    try {
        Save-Csv (Get-ChildItem "$env:SystemRoot\LiveKernelReports" -Recurse -File -ErrorAction Stop |
            Select-Object FullName, Length, LastWriteTime) '32_livekernelreports'
    } catch { Write-Empty '32_livekernelreports' 'not readable' }
}

function Copy-ErrorReport([string]$folder) {
    foreach ($root in "$env:ProgramData\Microsoft\Windows\WER\ReportArchive", "$env:ProgramData\Microsoft\Windows\WER\ReportQueue") {
        if (-not (Test-Path $root)) { continue }
        Get-ChildItem $root -Recurse -Filter Report.wer -ErrorAction Ignore | Where-Object { $_.LastWriteTime -gt $since } |
            ForEach-Object { Copy-Item $_.FullName (Join-Path $folder "WER_$($_.Directory.Name).wer") -ErrorAction Ignore }
    }
}

function Find-Debugger {
    $onPath = (Get-Command cdb.exe -ErrorAction Ignore | Select-Object -First 1).Source
    if ($onPath) { return $onPath }
    $candidates = @("${env:ProgramFiles(x86)}\Windows Kits\10\Debuggers\x64\cdb.exe")
    $package = Get-AppxPackage -Name Microsoft.WinDbg -ErrorAction Ignore | Select-Object -First 1
    if ($package) { $candidates = @(Join-Path $package.InstallLocation 'amd64\cdb.exe') + $candidates }
    $candidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
}

function Invoke-DumpAnalysis([string]$debugger, $dump, [string]$log) {
    $symbols = "srv*$env:TEMP\symbols*https://msdl.microsoft.com/download/symbols"
    $arguments = @('-z', "`"$($dump.FullName)`"", '-y', "`"$symbols`"", '-c', '"!analyze -v; q"')
    $process = Start-Process -FilePath $debugger -ArgumentList $arguments -RedirectStandardOutput $log -NoNewWindow -PassThru
    if (-not $process.WaitForExit($dumpTimeoutMinutes * 60000)) { $process.Kill() }
}

function Get-AnalysisField([string]$text, [string]$name) {
    if ($text -match "(?m)^\s*$name\s*:\s*(.+)$") { $Matches[1].Trim() }
}

function Get-DumpVerdict([string]$debugger, $dump, [string]$folder) {
    Write-Host "  Analyzing $($dump.Name) (downloads symbols, up to $dumpTimeoutMinutes min)..." -ForegroundColor DarkGray
    $log = Join-Path $folder "$($dump.BaseName).txt"
    Invoke-DumpAnalysis $debugger $dump $log
    $text = Get-Content -LiteralPath $log -Raw -ErrorAction Ignore
    [pscustomobject]@{ Dump = $dump.Name; Date = $dump.LastWriteTime; BugCheck = Get-AnalysisField $text 'BUGCHECK_CODE'
        Module = Get-AnalysisField $text 'MODULE_NAME'; Image = Get-AnalysisField $text 'IMAGE_NAME'
        Process = Get-AnalysisField $text 'PROCESS_NAME'; Bucket = Get-AnalysisField $text 'FAILURE_BUCKET_ID' }
}

function Save-DumpAnalysis([string]$dumpFolder) {
    $dumps = @(Get-ChildItem $dumpFolder -Filter *.dmp -ErrorAction Ignore)
    if (-not $dumps.Count) { Save-Skipped '34_dump_analysis.txt' 'No minidumps to analyze.'; return }
    $debugger = Find-Debugger
    if (-not $debugger) { Save-Skipped '34_dump_analysis.txt' 'WinDbg not found; install it with: winget install Microsoft.WinDbg'; return }
    $logs = Get-OutputPath 'dump_analysis'
    New-Item -ItemType Directory -Force $logs | Out-Null
    $script:DumpVerdicts = @($dumps | ForEach-Object { Get-DumpVerdict $debugger $_ $logs })
    Save-Csv $script:DumpVerdicts '34_dump_analysis'
}

function Save-CrashDump {
    $folder = Get-OutputPath 'dumps'
    New-Item -ItemType Directory -Force $folder | Out-Null
    Copy-Minidump $folder
    Save-DumpFileList
    Copy-ErrorReport $folder
    Save-DumpAnalysis $folder
    try {
        Save-Text '33_crashcontrol_dump_settings.txt' (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl' | Select-Object * -ExcludeProperty PS*)
    } catch { Write-Status 'FAIL' '33_crashcontrol_dump_settings.txt' "$_" }
}
