$script:Colors = @{ OK = 'Green'; INFO = 'Cyan'; WARN = 'Yellow'; FAIL = 'Red'; SKIP = 'DarkGray'; DONE = 'Green'; NO = 'DarkGray' }
$script:LabelWidth = 28
$script:StepNumber = 0
$script:StepCount = 0
$script:Outcomes = New-Object System.Collections.Generic.List[object]

function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    ([Security.Principal.WindowsPrincipal]$identity).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-DiagnosticsFolder {
    $documents = [Environment]::GetFolderPath('MyDocuments')
    if (-not $documents) { $documents = Join-Path $env:USERPROFILE 'Documents' }
    Join-Path $documents 'diagnostics'
}

function Get-LineWidth {
    $width = 0
    try { $width = $Host.UI.RawUI.WindowSize.Width } catch {}
    if ($width -lt 60) { return 110 }
    [math]::Min($width - 1, 140)
}

function Split-Line([string]$text, [int]$width) {
    $line = ''
    foreach ($word in $text -split ' ') {
        while ($word.Length -gt $width) {
            if ($line) { $line; $line = '' }
            $word.Substring(0, $width)
            $word = $word.Substring($width)
        }
        if (-not $line) { $line = $word }
        elseif ($line.Length + $word.Length + 1 -le $width) { $line = "$line $word" }
        else { $line; $line = $word }
    }
    $line
}

function Write-Wrapped([string]$text, [int]$indent, $color = 'Gray') {
    foreach ($line in Split-Line $text ((Get-LineWidth) - $indent)) {
        Write-Host ((' ' * $indent) + $line) -ForegroundColor $color
    }
}

function Write-Title([string]$title, [string]$subtitle, [switch]$NoAdminNeeded) {
    $rule = '=' * [math]::Min((Get-LineWidth), 78)
    Write-Host "`n$rule" -ForegroundColor DarkGray
    Write-Host "  $title" -ForegroundColor White
    Write-Wrapped $subtitle 2 'DarkGray'
    Write-Host $rule -ForegroundColor DarkGray
    if (-not ($NoAdminNeeded -or (Test-Administrator))) {
        Write-Host '  Not running as Administrator: some parts will be skipped.' -ForegroundColor Yellow
    }
}

function Start-Steps([int]$count) {
    $script:StepNumber = 0
    $script:StepCount = $count
    $script:Outcomes.Clear()
}

function Start-Step([string]$name) {
    $script:StepNumber++
    Write-Host ("`n[{0}/{1}] {2}" -f $script:StepNumber, $script:StepCount, $name) -ForegroundColor White
}

function Write-Status([string]$status, [string]$label, [string]$detail) {
    $head = '  {0,-5} {1} ' -f $status, $label.PadRight($script:LabelWidth, '.')
    $lines = @(Split-Line $detail ((Get-LineWidth) - $head.Length))
    Write-Host ('  {0,-5} ' -f $status) -ForegroundColor $script:Colors[$status] -NoNewline
    Write-Host ($head.Substring(8) + $lines[0])
    foreach ($line in $lines | Select-Object -Skip 1) { Write-Host ((' ' * $head.Length) + $line) }
}

function Write-Items($items, [int]$limit = 6) {
    $items = @($items | Where-Object { $_ })
    foreach ($item in $items | Select-Object -First $limit) { Write-Wrapped "- $item" 10 'Gray' }
    if ($items.Count -gt $limit) { Write-Host ('          ... and {0} more' -f ($items.Count - $limit)) -ForegroundColor DarkGray }
}

function Confirm-Step([string]$question) {
    Write-Host "  ? $question" -ForegroundColor Cyan
    try { $reply = Read-Host '    y = yes, Enter = no' } catch { $reply = '' }
    "$reply".Trim() -eq 'y'
}

function Add-Outcome([string]$status, [string]$label, [string]$detail) {
    $script:Outcomes.Add([pscustomobject]@{ Status = $status; Label = $label; Detail = $detail })
    Write-Status $status $label $detail
}

function Write-Heading([string]$text) { Write-Host "`n--- $text ---" -ForegroundColor White }

function Write-OutcomeSummary {
    Write-Heading 'Summary'
    foreach ($o in $script:Outcomes) { Write-Status $o.Status $o.Label $o.Detail }
}

function Write-NextSteps($steps) {
    $steps = @($steps | Where-Object { $_ })
    if (-not $steps.Count) { return }
    Write-Heading 'Next steps'
    for ($i = 0; $i -lt $steps.Count; $i++) { Write-Wrapped ('{0}. {1}' -f ($i + 1), $steps[$i]) 2 'White' }
}

function Resolve-CommandPath($line) {
    if (-not $line) { return $null }
    $path = [Environment]::ExpandEnvironmentVariables([string]$line).Trim()
    if ($path.StartsWith('"')) {
        $end = $path.IndexOf('"', 1)
        if ($end -lt 0) { return $null }
        $path = $path.Substring(1, $end - 1)
    } elseif ($path -match '^(.+?\.(exe|dll|sys|com|bat|cmd|scr|ps1|vbs|js))(?=\s|,|$)') {
        $path = $Matches[1]
    } else {
        return $null
    }
    $path = $path -replace '^\\\?\?\\', '' -replace '(?i)^\\SystemRoot\\', ($env:SystemRoot + '\') -replace '(?i)^System32\\', ($env:SystemRoot + '\System32\')
    if ($path -match '^[A-Za-z]:\\') { $path }
}

function Test-MissingFile($commandLine) {
    $path = Resolve-CommandPath $commandLine
    if (-not $path) { return $false }
    # why: a file we are not allowed to look at must not count as missing
    try { -not (Test-Path -LiteralPath $path -ErrorAction Stop) } catch { $false }
}

function Get-RegistryValue([string]$path, [string]$name) {
    $key = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
    if ($key) { $key.GetValue($name) }
}
