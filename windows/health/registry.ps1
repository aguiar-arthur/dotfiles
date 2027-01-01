$runKeys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Run',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce'
$appPathKeys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\App Paths', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\App Paths',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\App Paths'
$uninstallKeys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall',
    'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall'

function Add-MissingResult([string]$what, $items) {
    $items = @($items | Where-Object { $_ } | Sort-Object -Unique)
    if (-not $items.Count) { Add-Result 'OK' "no $what point to missing files" }
    else { Add-Result 'WARN' "$($items.Count) $what point to missing files" $items }
}

function Get-BrokenExtension {
    $expected = [ordered]@{ '.exe' = 'exefile'; '.com' = 'comfile'; '.bat' = 'batfile'; '.cmd' = 'cmdfile'; '.lnk' = 'lnkfile'; '.reg' = 'regfile'; '.msi' = 'Msi.Package' }
    foreach ($extension in $expected.Keys) {
        $value = Get-RegistryValue "HKLM:\SOFTWARE\Classes\$extension" ''
        if ($value -ne $expected[$extension]) { "$extension is '$value', not '$($expected[$extension])'" }
    }
    foreach ($extension in '.exe', '.com', '.bat', '.cmd', '.lnk') {
        if (Get-RegistryValue "HKCU:\Software\Classes\$extension" '') { "$extension is overridden for this user" }
    }
}

function Get-BrokenOpenCommand {
    foreach ($class in 'exefile', 'comfile', 'batfile', 'cmdfile') {
        $command = Get-RegistryValue "HKLM:\SOFTWARE\Classes\$class\shell\open\command" ''
        if ($command -ne '"%1" %*') { "$class opens with '$command'" }
    }
    $shortcut = Get-Item -LiteralPath 'HKLM:\SOFTWARE\Classes\lnkfile' -ErrorAction SilentlyContinue
    if (-not $shortcut -or $shortcut.GetValueNames() -notcontains 'IsShortcut') { 'lnkfile lost IsShortcut (shortcut arrows and opening break)' }
}

function Test-FileAssociation {
    $broken = @(Get-BrokenExtension) + @(Get-BrokenOpenCommand)
    if ($broken) { Add-Result 'FAIL' 'programs or shortcuts open the wrong way' $broken }
    else { Add-Result 'OK' 'programs, scripts and shortcuts open normally' }
}

function Test-LogonShell {
    $winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
    $broken = @()
    $shell = Get-RegistryValue $winlogon 'Shell'
    $userinit = Get-RegistryValue $winlogon 'Userinit'
    if ($shell -ne 'explorer.exe') { $broken += "Shell is '$shell'" }
    if ($userinit -notmatch '^[A-Za-z]:\\Windows\\system32\\userinit\.exe,?$') { $broken += "Userinit is '$userinit'" }
    $userShell = Get-RegistryValue 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon' 'Shell'
    if ($userShell) { $broken += "this user's Shell is '$userShell'" }
    if ($broken) { Add-Result 'FAIL' 'sign-in starts something else' $broken } else { Add-Result 'OK' 'explorer.exe and userinit.exe' }
}

function Test-ProgramRedirection {
    $roots = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Image File Execution Options'
    $hits = @(foreach ($root in $roots) {
        Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | Where-Object { $_.GetValue('Debugger') } |
            ForEach-Object { "$($_.PSChildName) -> $($_.GetValue('Debugger'))" }
    })
    if ($hits.Count) { Add-Result 'WARN' 'programs started through another program' $hits }
    else { Add-Result 'OK' 'none' }
}

function Test-AppInitDll {
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Windows', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows NT\CurrentVersion\Windows'
    $hits = @(foreach ($key in $keys) {
        $dlls = Get-RegistryValue $key 'AppInit_DLLs'
        if ($dlls -and (Get-RegistryValue $key 'LoadAppInit_DLLs') -eq 1) { $dlls }
    })
    if ($hits.Count) { Add-Result 'WARN' 'loaded into every program' $hits } else { Add-Result 'OK' 'none' }
}

function New-PolicyRule([string]$path, [string]$value, [string]$blocks) {
    [pscustomobject]@{ Path = $path; Value = $value; Blocks = $blocks }
}

function Get-PolicyRule {
    foreach ($root in 'HKCU:', 'HKLM:') {
        New-PolicyRule "$root\Software\Microsoft\Windows\CurrentVersion\Policies\System" 'DisableTaskMgr' "Task Manager ($root)"
        New-PolicyRule "$root\Software\Microsoft\Windows\CurrentVersion\Policies\System" 'DisableRegistryTools' "Registry Editor ($root)"
        New-PolicyRule "$root\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" 'NoControlPanel' "Control Panel and Settings ($root)"
        New-PolicyRule "$root\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" 'NoRun' "Run dialog ($root)"
        New-PolicyRule "$root\Software\Policies\Microsoft\Windows\System" 'DisableCMD' "Command Prompt ($root)"
    }
    New-PolicyRule 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' 'DisableAntiSpyware' 'Microsoft Defender'
    New-PolicyRule 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU' 'NoAutoUpdate' 'automatic updates'
}

function Test-PolicyRestriction {
    $blocked = @(Get-PolicyRule | Where-Object { Get-RegistryValue $_.Path $_.Value } | ForEach-Object { $_.Blocks })
    if ($blocked.Count) { Add-Result 'WARN' 'blocked by policy' $blocked } else { Add-Result 'OK' 'nothing blocked' }
}

function Test-StartupEntry {
    $missing = foreach ($path in $runKeys) {
        $key = Get-Item -LiteralPath $path -ErrorAction SilentlyContinue
        if ($key) { $key.GetValueNames() | Where-Object { Test-MissingFile $key.GetValue($_) } }
    }
    Add-MissingResult 'startup entries' $missing
}

function Test-AppPath {
    $missing = foreach ($root in $appPathKeys) {
        Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue | Where-Object { Test-MissingFile $_.GetValue('') } | ForEach-Object { $_.PSChildName }
    }
    Add-MissingResult 'App Paths entries' $missing
}

function Test-UninstallEntry {
    $missing = foreach ($root in $uninstallKeys) {
        Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue |
            Where-Object { $_.GetValue('DisplayName') -and (Test-MissingFile $_.GetValue('UninstallString')) } | ForEach-Object { $_.GetValue('DisplayName') }
    }
    Add-MissingResult 'installed programs' $missing
}

function Test-ServiceEntry {
    $missing = foreach ($key in Get-ChildItem -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Services' -ErrorAction Stop) {
        if ($null -eq $key.GetValue('Type') -or $key.GetValue('Start') -eq 4) { continue }
        if (Test-MissingFile $key.GetValue('ImagePath')) { $key.PSChildName; continue }
        $dll = Get-RegistryValue "$($key.PSPath)\Parameters" 'ServiceDll'
        if ($dll -and -not (Test-Path -LiteralPath $dll)) { "$($key.PSChildName) (ServiceDll)" }
    }
    Add-MissingResult 'services and drivers' $missing
}

function Test-UserFolder {
    $key = Get-Item -LiteralPath 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders' -ErrorAction Stop
    $missing = @(foreach ($name in 'Desktop', 'Personal', '{374DE290-123F-4565-9164-39C4925E467B}', 'My Pictures', 'My Music', 'My Video', 'AppData', 'Local AppData') {
        $path = $key.GetValue($name)
        if ($path -and -not (Test-Path -LiteralPath $path)) { "$name ($path)" }
    })
    if ($missing.Count) { Add-Result 'FAIL' 'point to missing folders' $missing } else { Add-Result 'OK' 'Desktop, Documents, Downloads and the rest exist' }
}

function Test-RegistryArea {
    Start-Area 'Registry'
    Invoke-Check 'File associations' { Test-FileAssociation }
    Invoke-Check 'Logon shell' { Test-LogonShell }
    Invoke-Check 'Program redirections (IFEO)' { Test-ProgramRedirection }
    Invoke-Check 'AppInit DLLs' { Test-AppInitDll }
    Invoke-Check 'Policy restrictions' { Test-PolicyRestriction }
    Invoke-Check 'Startup entries' { Test-StartupEntry }
    Invoke-Check 'App Paths' { Test-AppPath }
    Invoke-Check 'Uninstall entries' { Test-UninstallEntry }
    Invoke-Check 'Services and drivers' { Test-ServiceEntry }
    Invoke-Check 'User folders' { Test-UserFolder }
}
