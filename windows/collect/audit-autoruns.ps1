$runKeys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'

function New-AutorunEntry([string]$kind, [string]$location, [string]$name, [string]$command) {
    $path = Get-ExePath $command
    $signature = Get-Signer $path
    [pscustomobject]@{ Kind = $kind; Location = $location; Name = $name; Command = $command; Path = $path
        Signature = $signature.Status; Signer = $signature.Signer; Flags = (@(Get-Flag $path $command $signature) -join '; ') }
}

function Get-RunKeyEntry {
    foreach ($path in $runKeys) {
        $key = Get-Item -LiteralPath $path -ErrorAction Ignore
        if ($key) { foreach ($name in $key.GetValueNames()) { New-AutorunEntry 'Run key' $path $name $key.GetValue($name) } }
    }
}

function Get-StartupFolderEntry {
    $shell = New-Object -ComObject WScript.Shell
    foreach ($folder in "$env:APPDATA\Microsoft\Windows\Start Menu\Programs\Startup", "$env:ProgramData\Microsoft\Windows\Start Menu\Programs\StartUp") {
        foreach ($file in Get-ChildItem -LiteralPath $folder -File -ErrorAction Ignore | Where-Object { $_.Name -ne 'desktop.ini' }) {
            $command = "`"$($file.FullName)`""
            if ($file.Extension -eq '.lnk') {
                $link = $shell.CreateShortcut($file.FullName)
                $command = "`"$($link.TargetPath)`" $($link.Arguments)".Trim()
            }
            New-AutorunEntry 'Startup folder' $folder $file.Name $command
        }
    }
}

function Get-TaskEntry {
    foreach ($task in Get-ScheduledTask -ErrorAction Ignore | Where-Object { $_.TaskPath -notlike '\Microsoft\*' }) {
        foreach ($action in $task.Actions | Where-Object { $_.Execute }) {
            $command = "`"$($action.Execute.Trim('"'))`" $($action.Arguments)".Trim()
            New-AutorunEntry "Scheduled task ($($task.State))" $task.TaskPath $task.TaskName $command
        }
    }
}

function Get-ServiceAutorunEntry {
    foreach ($service in Get-CimInstance Win32_Service) {
        $entry = New-AutorunEntry "Service ($($service.StartMode), $($service.State))" 'Services' $service.Name $service.PathName
        if ($entry.Signer -notmatch '^Microsoft Windows') { $entry }
    }
}

function Get-WmiCommand($consumer) {
    if ($consumer.CommandLineTemplate) { return $consumer.CommandLineTemplate }
    if ($consumer.ScriptText) { return 'script: ' + ($consumer.ScriptText -replace '\s+', ' ') }
    $consumer.CimClass.CimClassName
}

function Get-WmiEntry {
    if (-not (Test-Administrator)) { return }
    $consumers = Get-CimInstance -Namespace root/subscription -ClassName __EventConsumer -ErrorAction Ignore | Where-Object { $_.Name -ne 'SCM Event Log Consumer' }
    foreach ($consumer in $consumers) {
        $entry = New-AutorunEntry 'WMI subscription' $consumer.CimClass.CimClassName $consumer.Name (Get-WmiCommand $consumer)
        $entry.Flags = (@($entry.Flags, 'WMI persistence') | Where-Object { $_ }) -join '; '
        $entry
    }
}

function Get-AutorunEntry {
    @(Get-RunKeyEntry) + @(Get-StartupFolderEntry) + @(Get-TaskEntry) + @(Get-ServiceAutorunEntry) + @(Get-WmiEntry) | Sort-Object Kind, Name
}
