$systemHomes = @{ 'svchost.exe' = 'System32'; 'lsass.exe' = 'System32'; 'csrss.exe' = 'System32'; 'winlogon.exe' = 'System32'; 'wininit.exe' = 'System32'
    'services.exe' = 'System32'; 'smss.exe' = 'System32'; 'rundll32.exe' = 'System32'; 'dllhost.exe' = 'System32'; 'conhost.exe' = 'System32'
    'taskhostw.exe' = 'System32'; 'spoolsv.exe' = 'System32'; 'explorer.exe' = 'Windows' }

function Get-OwnProcessTree($processes) {
    $parents = @{}
    $processes | ForEach-Object { $parents[[int]$_.ProcessId] = [int]$_.ParentProcessId }
    $tree = @{}
    $id = $PID
    while ($id -and -not $tree.ContainsKey($id)) { $tree[$id] = $true; $id = $parents[$id] }
    $tree
}

function Test-WrongSystemFolder([string]$name, [string]$path) {
    if (-not $path -or -not $systemHomes.ContainsKey($name)) { return $false }
    $expected = if ($systemHomes[$name] -eq 'Windows') { @($env:SystemRoot) } else { @("$env:SystemRoot\System32", "$env:SystemRoot\SysWOW64") }
    (Split-Path $path -Parent) -notin $expected
}

function ConvertTo-ProcessEntry($process, $ownTree) {
    $path = "$($process.ExecutablePath)" -replace '^\\\\\?\\', ''
    $signature = Get-Signer $path
    $flags = @(Get-Flag $path $process.CommandLine $signature)
    if ($ownTree.ContainsKey([int]$process.ProcessId)) { $flags = @($flags | Where-Object { $_ -ne 'script launcher pattern' }) }
    if (Test-WrongSystemFolder $process.Name $path) { $flags += 'system name in the wrong folder' }
    [pscustomobject]@{ Name = $process.Name; PID = $process.ProcessId; ParentPID = $process.ParentProcessId; Started = $process.CreationDate; Path = $path
        CommandLine = $process.CommandLine; Signature = $signature.Status; Signer = $signature.Signer; Flags = ($flags -join '; ') }
}

function Get-ProcessEntry {
    $processes = @(Get-CimInstance Win32_Process)
    $ownTree = Get-OwnProcessTree $processes
    $processes | ForEach-Object { ConvertTo-ProcessEntry $_ $ownTree } | Sort-Object Name, PID
}

function Get-ConnectionEntry($processes) {
    $byId = @{}
    $processes | ForEach-Object { $byId[[int]$_.PID] = $_ }
    Get-NetTCPConnection -State Listen, Established -ErrorAction Ignore | ForEach-Object {
        $owner = $byId[[int]$_.OwningProcess]
        [pscustomobject]@{ State = $_.State; Local = "$($_.LocalAddress):$($_.LocalPort)"; Remote = "$($_.RemoteAddress):$($_.RemotePort)"
            PID = $_.OwningProcess; Process = $owner.Name; Path = $owner.Path; Signature = $owner.Signature }
    } | Sort-Object State, Process
}
