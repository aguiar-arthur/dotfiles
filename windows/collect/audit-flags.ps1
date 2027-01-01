$writableFolders = @($env:LOCALAPPDATA, $env:APPDATA, $env:TEMP, (Join-Path $env:USERPROFILE 'Downloads'), $env:PUBLIC, "$env:SystemRoot\Temp") |
    Where-Object { $_ } | ForEach-Object { $_.TrimEnd('\') + '\' }
$junk = [ordered]@{
    '(?i)driver ?(booster|easy|genius|pack|max|reviver|updater|support|talent)' = 'driver updater'
    '(?i)advanced ?systemcare|ccleaner|wise (care|registry)|glary|iobit|pc ?(optimizer|accelerate|cleaner|speed ?up)|reimage|restoro|fortect|slimcleaner|systweak|auslogics|registry (cleaner|mechanic)|onesafe' = 'cleaner or optimizer'
    '(?i)onelaunch|wave browser|webnavigator|shift browser|segurazo|shield antivirus|bytefence|web ?companion|mypc backup|conduit|babylon|ask toolbar|hola vpn|search ?(protect|baron)|pc app store|mindspark' = 'adware or browser hijacker'
    '(?i)mcafee|norton|avast|\bavg\b|360 total security|baidu|kaspersky|bitdefender|avira|totalav|pc protect|scanguard' = 'third-party antivirus (two at once conflict; bundled trials expire)'
    '(?i)armoury crate|driverhub|asus live update|myasus|supportassist|hp support assistant|lenovo vantage|msi center|gigabyte (app|control) center' = 'vendor tool (often unneeded)'
    '(?i)king\.com|candy ?crush|bubble ?witch|tiktok|bytedance|disney|prime ?video|hidden ?city|march ?of ?empires' = 'preinstalled promotional app'
}
$junkLabels = ($junk.Values | ForEach-Object { [regex]::Escape($_) }) -join '|'
$script:Signatures = @{}

function Get-Signer([string]$path) {
    if (-not $path) { return [pscustomobject]@{ Status = ''; Signer = '' } }
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { return [pscustomobject]@{ Status = 'Missing'; Signer = '' } }
    if (-not $script:Signatures.ContainsKey($path)) {
        $signature = Get-AuthenticodeSignature -LiteralPath $path -ErrorAction Ignore
        $script:Signatures[$path] = [pscustomobject]@{ Status = "$($signature.Status)"; Signer = "$($signature.SignerCertificate.Subject)" -replace '^CN="?([^,"]+).*', '$1' }
    }
    $script:Signatures[$path]
}

function Get-ExePath($line) {
    if (-not $line) { return $null }
    $path = Resolve-CommandPath $line
    if ($path) { return $path }
    $text = [Environment]::ExpandEnvironmentVariables([string]$line).Trim().Trim('"')
    if ($text -match '^[A-Za-z]:\\') { return $text }
    if ($text -notmatch '\\') { (Get-Command ($text -split ' ')[0] -CommandType Application -ErrorAction Ignore | Select-Object -First 1).Source }
}

function Test-WritableFolder([string]$path) {
    [bool]($path -and ($writableFolders | Where-Object { $path.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }))
}

function Get-Flag([string]$path, [string]$commandLine, $signature) {
    if (Test-WritableFolder $path) { 'user-writable folder' }
    if ($signature.Status -eq 'NotSigned') { 'unsigned' }
    elseif ($signature.Status -eq 'Missing') { 'file missing' }
    elseif ($signature.Status -and $signature.Status -ne 'Valid') { "signature $($signature.Status)" }
    if ($commandLine -match '(?i)-enc(odedcommand)?\s|frombase64string|invoke-expression|\biex\b|downloadstring|downloadfile|bitsadmin|mshta|regsvr32.+/i:|certutil.+-urlcache') { 'script launcher pattern' }
}

function Test-Suspicious([string]$flags) {
    $flags -match 'script launcher|signature |wrong folder|WMI' -or ($flags -match 'unsigned' -and $flags -match 'user-writable')
}

function Get-JunkLabel([string[]]$texts) {
    $junk.Keys | Where-Object { $pattern = $_; @($texts | Where-Object { $_ -match $pattern }).Count } |
        ForEach-Object { $junk[$_] } | Select-Object -First 1
}
