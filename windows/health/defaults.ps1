$coreServices = 'RpcSs', 'DcomLaunch', 'EventLog', 'Winmgmt', 'PlugPlay', 'Power', 'ProfSvc', 'SamSs', 'Schedule', 'CryptSvc', 'BITS', 'wuauserv',
    'UsoSvc', 'TrustedInstaller', 'msiserver', 'AppXSvc', 'Dhcp', 'Dnscache', 'nsi', 'LanmanWorkstation', 'BFE', 'mpssvc', 'WinDefend', 'wscsvc',
    'Audiosrv', 'AudioEndpointBuilder', 'Themes', 'DPS', 'W32Time'

function Test-CoreService {
    $missing = @()
    $disabled = @()
    foreach ($name in $coreServices) {
        $service = Get-Service -Name $name -ErrorAction SilentlyContinue
        if (-not $service) { $missing += $name } elseif ("$($service.StartType)" -eq 'Disabled') { $disabled += $name }
    }
    if ($missing) { Add-Result 'FAIL' 'services missing' $missing }
    if ($disabled) { Add-Result 'WARN' 'services disabled' $disabled }
    if (-not $missing -and -not $disabled) { Add-Result 'OK' "all $($coreServices.Count) present and enabled" }
}

function Test-SystemProgram {
    $system = "$env:SystemRoot\System32"
    $files = "$env:SystemRoot\explorer.exe", "$env:SystemRoot\regedit.exe", "$system\cmd.exe", "$system\WindowsPowerShell\v1.0\powershell.exe", "$system\taskmgr.exe",
        "$system\mmc.exe", "$system\msiexec.exe", "$system\control.exe", "$system\rundll32.exe", "$system\svchost.exe", "$system\sfc.exe", "$system\Dism.exe"
    $missing = @($files | Where-Object { -not (Test-Path -LiteralPath $_) })
    if ($missing.Count) { Add-Result 'FAIL' 'system programs missing' $missing } else { Add-Result 'OK' "all $($files.Count) present" }
}

function Get-PathFolder([string]$scope) {
    [Environment]::GetEnvironmentVariable('Path', $scope) -split ';' | Where-Object { $_ } |
        ForEach-Object { [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') }
}

function Test-PathVariable {
    $machine = @(Get-PathFolder 'Machine')
    $user = @(Get-PathFolder 'User')
    $needed = "$env:SystemRoot\System32", $env:SystemRoot, "$env:SystemRoot\System32\Wbem", "$env:SystemRoot\System32\WindowsPowerShell\v1.0"
    $lost = @($needed | Where-Object { $machine -notcontains $_ })
    $gone = @($machine + $user | Where-Object { -not (Test-Path -LiteralPath $_) } | Select-Object -Unique)
    if ($lost.Count) { Add-Result 'FAIL' 'system PATH lacks folders' $lost }
    if ($gone.Count) { Add-Result 'WARN' 'PATH folders that no longer exist' $gone }
    if (-not $lost.Count -and -not $gone.Count) { Add-Result 'OK' 'system folders present, no dead entries' }
}

function Test-TempFolder {
    if (Test-Path -LiteralPath $env:TEMP) { Add-Result 'OK' $env:TEMP } else { Add-Result 'FAIL' "$env:TEMP does not exist; installers will fail" }
}

function Test-DotNet48 {
    $release = Get-RegistryValue 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full' 'Release'
    if ($release -ge 528040) { Add-Result 'OK' "release $release" } else { Add-Result 'WARN' "release $release; 4.8 or newer is expected" }
}

function Test-DotNet35 {
    if ("$((Get-WindowsOptionalFeature -Online -FeatureName NetFx3 -ErrorAction Stop).State)" -eq 'Enabled') { Add-Result 'OK' 'on' }
    else { Add-Result 'INFO' 'off; older programs ask for it (Windows Features)' }
}

function Test-VisualRuntime {
    $needed = "$env:SystemRoot\System32\vcruntime140.dll", "$env:SystemRoot\System32\vcruntime140_1.dll", "$env:SystemRoot\System32\msvcp140.dll",
        "$env:SystemRoot\SysWOW64\vcruntime140.dll", "$env:SystemRoot\SysWOW64\msvcp140.dll"
    $missing = @($needed | Where-Object { -not (Test-Path -LiteralPath $_) })
    if ($missing.Count) { Add-Result 'WARN' 'missing; install the latest Visual C++ Redistributable, x64 and x86' $missing }
    else { Add-Result 'OK' 'x64 and x86 present' }
}

function Test-DirectX9 {
    if (Test-Path -LiteralPath "$env:SystemRoot\System32\d3dx9_43.dll") { Add-Result 'OK' 'present' }
    else { Add-Result 'INFO' 'missing; older games need the DirectX End-User Runtime' }
}

function Test-WebView2 {
    $id = '{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}'
    $version = Get-RegistryValue "HKLM:\SOFTWARE\WOW6432Node\Microsoft\EdgeUpdate\Clients\$id" 'pv'
    if (-not $version) { $version = Get-RegistryValue "HKCU:\Software\Microsoft\EdgeUpdate\Clients\$id" 'pv' }
    if ($version -and $version -ne '0.0.0.0') { Add-Result 'OK' $version } else { Add-Result 'WARN' 'missing; many apps (Teams, Office add-ins) need it' }
}

function Test-Winget {
    if (Get-Command winget -ErrorAction SilentlyContinue) { Add-Result 'OK' 'present' } else { Add-Result 'WARN' 'missing; install App Installer from the Microsoft Store' }
}

function Test-Store {
    if (Get-AppxPackage -Name Microsoft.WindowsStore -ErrorAction Stop) { Add-Result 'OK' 'present' } else { Add-Result 'WARN' 'missing for this user' }
}

function Test-DefaultsArea {
    Start-Area 'Defaults'
    Invoke-Check 'Core services' { Test-CoreService }
    Invoke-Check 'System programs' { Test-SystemProgram }
    Invoke-Check 'PATH' { Test-PathVariable }
    Invoke-Check 'Temp folder' { Test-TempFolder }
    Invoke-Check '.NET Framework 4.8' { Test-DotNet48 }
    Invoke-Check '.NET Framework 3.5' { Test-DotNet35 } -Admin
    Invoke-Check 'Visual C++ runtime' { Test-VisualRuntime }
    Invoke-Check 'DirectX 9 extras' { Test-DirectX9 }
    Invoke-Check 'WebView2 runtime' { Test-WebView2 }
    Invoke-Check 'winget' { Test-Winget }
    Invoke-Check 'Microsoft Store' { Test-Store }
}
