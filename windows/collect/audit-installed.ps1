$chromiumBrowsers = [ordered]@{
    Brave = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"
    Chrome = "$env:LOCALAPPDATA\Google\Chrome\User Data"
    Edge = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
}

function Get-InstallDate([string]$text) {
    if ($text -match '^\d{8}$') { [datetime]::ParseExact($text, 'yyyyMMdd', $null) }
}

function ConvertTo-ProgramEntry($key, [string]$scope) {
    $name = "$($key.GetValue('DisplayName'))"
    if (-not $name -or $key.GetValue('SystemComponent') -eq 1) { return }
    $publisher = "$($key.GetValue('Publisher'))"
    $location = "$($key.GetValue('InstallLocation'))"
    $installed = Get-InstallDate "$($key.GetValue('InstallDate'))"
    $flags = @(Get-JunkLabel $name, $publisher)
    if (-not $publisher) { $flags += 'no publisher' }
    if ($installed -and $installed -gt $since) { $flags += 'installed recently' }
    if (Test-WritableFolder $location) { $flags += 'user-writable folder' }
    [pscustomobject]@{ Name = $name; Version = $key.GetValue('DisplayVersion'); Publisher = $publisher; Installed = $installed
        SizeMB = [math]::Round([double]$key.GetValue('EstimatedSize') / 1024); Scope = $scope
        Location = $location; Uninstall = $key.GetValue('UninstallString'); Flags = (@($flags | Where-Object { $_ }) -join '; ') }
}

function Get-ProgramEntry {
    $programs = foreach ($root in $uninstallKeys) {
        $scope = if ($root -like 'HKCU*') { 'user' } else { 'machine' }
        Get-ChildItem -LiteralPath $root -ErrorAction Ignore | ForEach-Object { ConvertTo-ProgramEntry $_ $scope }
    }
    $programs | Sort-Object Name
}

function Get-StoreAppEntry {
    Get-AppxPackage -ErrorAction Ignore | Where-Object { -not $_.IsFramework -and $_.SignatureKind -eq 'Store' -and $_.Publisher -notmatch 'O=Microsoft Corporation' } |
        ForEach-Object {
            [pscustomobject]@{ Name = $_.Name; Version = $_.Version; Publisher = $_.Publisher -replace '^CN=([^,]+).*', '$1'; Location = $_.InstallLocation
                Flags = "$(Get-JunkLabel $_.Name)" }
        } | Sort-Object Name
}

function Read-Json([string]$path) { Get-Content -LiteralPath $path -Raw -Encoding UTF8 | ConvertFrom-Json }

function Get-ExtensionName($manifest, [string]$folder) {
    if ("$($manifest.name)" -notmatch '^__MSG_(.+)__$') { return "$($manifest.name)" }
    $key = $Matches[1]
    $locale = if ($manifest.default_locale) { $manifest.default_locale } else { 'en' }
    $messages = Join-Path $folder "_locales\$locale\messages.json"
    if (Test-Path -LiteralPath $messages) { "$((Read-Json $messages).$key.message)" } else { "$($manifest.name)" }
}

function ConvertTo-ExtensionEntry([string]$browser, [string]$profileName, $extension) {
    $version = Get-ChildItem -LiteralPath $extension.FullName -Directory -ErrorAction Ignore | Sort-Object Name -Descending | Select-Object -First 1
    if (-not $version) { return }
    $path = Join-Path $version.FullName 'manifest.json'
    if (-not (Test-Path -LiteralPath $path)) { return }
    try { $manifest = Read-Json $path } catch { return }
    $permissions = @(@($manifest.permissions) + @($manifest.host_permissions) + @($manifest.content_scripts | ForEach-Object { $_.matches }) |
        Where-Object { $_ -is [string] } | Sort-Object -Unique)
    [pscustomobject]@{ Browser = $browser; Profile = $profileName; Name = Get-ExtensionName $manifest $version.FullName; Id = $extension.Name; Version = $manifest.version
        ReadsAllSites = [bool]($permissions -match '<all_urls>|^\*://\*/|^https?://\*/'); Permissions = ($permissions -join ' ') }
}

function Get-ChromiumExtensionEntry {
    foreach ($browser in $chromiumBrowsers.Keys) {
        $profiles = Get-ChildItem -LiteralPath $chromiumBrowsers[$browser] -Directory -ErrorAction Ignore | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' }
        foreach ($userProfile in $profiles) {
            Get-ChildItem -LiteralPath (Join-Path $userProfile.FullName 'Extensions') -Directory -ErrorAction Ignore |
                ForEach-Object { ConvertTo-ExtensionEntry $browser $userProfile.Name $_ }
        }
    }
}

function Get-FirefoxExtensionEntry {
    foreach ($userProfile in Get-ChildItem -LiteralPath "$env:APPDATA\Mozilla\Firefox\Profiles" -Directory -ErrorAction Ignore) {
        $file = Join-Path $userProfile.FullName 'extensions.json'
        if (-not (Test-Path -LiteralPath $file)) { continue }
        foreach ($addon in (Read-Json $file).addons | Where-Object { $_.type -eq 'extension' -and $_.location -eq 'app-profile' }) {
            $origins = @($addon.userPermissions.origins)
            [pscustomobject]@{ Browser = 'Firefox'; Profile = $userProfile.Name; Name = $addon.defaultLocale.name; Id = $addon.id; Version = $addon.version
                ReadsAllSites = [bool]($origins -match '<all_urls>|^\*://\*/'); Permissions = ($origins -join ' ') }
        }
    }
}

function Get-ExtensionEntry {
    @(Get-ChromiumExtensionEntry) + @(Get-FirefoxExtensionEntry) | Sort-Object Browser, Name
}
