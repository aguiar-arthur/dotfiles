function Get-TemperatureText {
    try { (Get-ThermalZone | ForEach-Object { ConvertTo-Celsius $_.Temperature }) -join '|' } catch { '' }
}

function Get-GpuText([bool]$hasNvidia) {
    if (-not $hasNvidia) { return '' }
    $text = (& nvidia-smi --query-gpu=temperature.gpu,power.draw,utilization.gpu --format=csv,noheader 2>$null) -join ';'
    $text -replace ',', ';'
}

function Get-MonitorSample([bool]$hasNvidia) {
    $os = Get-CimInstance Win32_OperatingSystem
    $top = Get-CimInstance Win32_PerfFormattedData_PerfProc_Process |
        Where-Object { $_.Name -ne '_Total' -and $_.Name -ne 'Idle' } |
        Sort-Object PercentProcessorTime -Descending | Select-Object -First 1
    [pscustomobject]@{
        Time = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
        Cpu = (Get-CimInstance Win32_PerfFormattedData_PerfOS_Processor -Filter "Name='_Total'").PercentProcessorTime
        FreeMB = [math]::Round($os.FreePhysicalMemory / 1024)
        UsedPercent = [math]::Round(100 * (1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize), 1)
        Temperature = Get-TemperatureText
        Gpu = Get-GpuText $hasNvidia
        TopName = $top.Name
        TopPercent = $top.PercentProcessorTime
    }
}

function ConvertTo-CsvLine($sample) {
    '{0},{1},{2},{3},{4},{5},{6},{7}' -f $sample.Time, $sample.Cpu, $sample.FreeMB, $sample.UsedPercent, $sample.Temperature, $sample.Gpu, $sample.TopName, $sample.TopPercent
}

function Write-Sample($sample) {
    $gpu = if ($sample.Gpu) { "  GPU $($sample.Gpu)" } else { '' }
    Write-Host ('  {0}  CPU {1,3}%  RAM {2,5}%  top: {3} ({4}%){5}' -f $sample.Time.Substring(11), $sample.Cpu, $sample.UsedPercent, $sample.TopName, $sample.TopPercent, $gpu)
}

function Invoke-Monitor([int]$minutes) {
    $folder = Get-DiagnosticsFolder
    New-Item -ItemType Directory -Force $folder | Out-Null
    $csv = Join-Path $folder ('monitor_{0}.csv' -f (Get-Date -Format 'yyyyMMdd_HHmm'))
    'time,cpu_pct,ram_free_mb,ram_used_pct,thermal_zone_c,gpu_nvidia,top_cpu_process,top_cpu_process_pct' | Set-Content $csv -Encoding UTF8
    $hasNvidia = [bool](Get-Command nvidia-smi -ErrorAction SilentlyContinue)
    Write-Title 'Windows monitor' "Samples every 5 s for $minutes min to $csv. Use what causes the problem now; Ctrl+C stops."
    $end = (Get-Date).AddMinutes($minutes)
    while ((Get-Date) -lt $end) {
        try {
            $sample = Get-MonitorSample $hasNvidia
            Add-Content -Path $csv -Value (ConvertTo-CsvLine $sample) -Encoding UTF8
            Write-Sample $sample
        } catch {
            Write-Status 'WARN' 'Sample' "$_"
        }
        Start-Sleep -Seconds 5
    }
    Write-Host "`n  Monitoring done: $csv" -ForegroundColor Green
}
