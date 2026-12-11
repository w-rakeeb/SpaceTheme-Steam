[CmdletBinding()]
param(
    [string]$SteamPath,
    [switch]$NoLaunch,
    [string]$PayloadPath,
    [switch]$PreserveSettings
)

$ErrorActionPreference = 'Stop'
if (-not $PayloadPath) { $PayloadPath = $PSScriptRoot }

function Set-Property($Object, [string]$Name, $Value) {
    $Object | Add-Member -NotePropertyName $Name -NotePropertyValue $Value -Force
}

function Read-Configuration([string]$Path) {
    $value = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    if ($null -eq $value -or $value -isnot [pscustomobject]) { throw 'Millennium configuration must be a JSON object.' }
    foreach ($section in @($value, $value.general, $value.plugins, $value.themes, $value.themes.conditions, $value.themes.conditions.Steam)) {
        if ($null -ne $section -and $section -isnot [pscustomobject]) {
            throw 'Millennium configuration has an unsupported structure. No configuration was changed.'
        }
    }
    if ($null -eq $value) { throw 'Millennium configuration is empty.' }
    return $value
}

function Assert-NoLink([string]$Path) {
    $item = Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue
    while ($null -ne $item) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Linked folders/files are not supported by this installer: $($item.FullName)"
        }
        $item = $item.Parent
    }
}

$backup = $null
$oldThemeMoved = $false
$newThemeMoved = $false
$configWriteStarted = $false
$oldUpdaterMoved = $false
$newUpdaterMoved = $false
$closedSteam = $false
$installLock = $null
try {
    # The embedded launcher can inherit a module path without the inbox modules.
    Import-Module (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility')
    $installLock = [Threading.Mutex]::new($false, 'Local\SpaceThemeTopRightInstaller')
    try { $locked = $installLock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $locked = $true }
    if (-not $locked) { throw 'A SpaceTheme installation is already running.' }
    Write-Host 'SpaceTheme - Top Right Edition' -ForegroundColor Cyan
    $payload = @('skin.json', 'src', 'options', 'LICENSE', 'Install.ps1', 'Update.ps1', 'UpdateWindow.ps1')
    $updaterFiles = @('plugin.json', 'backend\main.lua')
    foreach ($required in $payload + @($updaterFiles | ForEach-Object { "updater\SpaceThemeUpdater\$_" })) {
        if (-not (Test-Path -LiteralPath (Join-Path $PayloadPath $required))) {
            throw 'Extract the complete theme ZIP first, then run Install.cmd inside the extracted folder.'
        }
    }
    $manifest = Get-Content -LiteralPath (Join-Path $PayloadPath 'skin.json') -Raw | ConvertFrom-Json
    if ($manifest.github.owner -ne 'w-rakeeb' -or $manifest.github.repo_name -ne 'SpaceTheme-Steam') {
        throw 'This installer requires the SpaceTheme Top Right Edition package.'
    }
    $metadataPath = Join-Path $PayloadPath 'metadata.json'
    if (Test-Path -LiteralPath $metadataPath) {
        $metadata = Get-Content -LiteralPath $metadataPath -Raw | ConvertFrom-Json
        if ($metadata.owner -ne 'w-rakeeb' -or $metadata.repo -ne 'SpaceTheme-Steam' -or $metadata.commit -notmatch '^[a-f0-9]{40}$') {
            throw 'The package contains invalid update metadata. Download a fresh release ZIP.'
        }
        $payload += 'metadata.json'
    } else {
        Write-Host 'Source checkout: release metadata is absent. Use the release ZIP to record the packaged commit.'
    }

    if (-not $SteamPath) {
        $candidates = @(
            (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).SteamPath
            (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
            (Get-ItemProperty 'HKLM:\SOFTWARE\Valve\Steam' -ErrorAction SilentlyContinue).InstallPath
            (Join-Path ${env:ProgramFiles(x86)} 'Steam')
        )
        $SteamPath = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'steam.exe')) } | Select-Object -First 1
    }
    if (-not $SteamPath -or -not (Test-Path -LiteralPath (Join-Path $SteamPath 'steam.exe'))) {
        throw 'Steam was not found. Install Steam, or run Install.cmd -SteamPath "C:\your\Steam".'
    }
    $SteamPath = (Resolve-Path -LiteralPath $SteamPath).Path
    $millennium = Join-Path $SteamPath 'millennium'
    $configPath = Join-Path $millennium 'config\config.json'
    $themes = Join-Path $millennium 'themes'
    $target = Join-Path $themes 'Steam'
    $plugins = Join-Path $millennium 'plugins'
    $updaterTarget = Join-Path $plugins 'spacetheme-updater'
    Assert-NoLink $SteamPath
    Assert-NoLink $configPath
    Assert-NoLink $themes
    Assert-NoLink $target
    Assert-NoLink $updaterTarget
    if (-not (Test-Path -LiteralPath $configPath) -or -not (Test-Path -LiteralPath (Join-Path $millennium 'bin'))) {
        throw 'Install Millennium from https://steambrew.app/ and start Steam once, then run this installer again.'
    }
    if (Test-Path -LiteralPath (Join-Path $SteamPath 'Steam.cfg')) {
        throw 'Millennium cannot start with Steam.cfg present. Resolve the Steam startup error before installing the theme.'
    }
    $PayloadPath = (Resolve-Path -LiteralPath $PayloadPath).Path
    if ($PayloadPath.TrimEnd('\') -eq $target.TrimEnd('\') -or $PayloadPath.StartsWith($target.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Run this installer from an extracted download outside the installed theme folder.'
    }
    # Validate configuration before asking Steam to close or changing any files.
    $null = Read-Configuration $configPath
    Write-Host "Detected Steam: $SteamPath"
    $steamExe = Join-Path $SteamPath 'steam.exe'
    $steamProcesses = @(Get-Process -Name steam -ErrorAction SilentlyContinue)
    if ($steamProcesses | Where-Object { -not $_.Path }) {
        throw 'A Steam process cannot be inspected. Close Steam normally, then run this installer again.'
    }
    $running = @($steamProcesses | Where-Object { $_.Path -eq $steamExe })
    if ($running.Count) {
        $runningGame = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction SilentlyContinue).RunningAppID
        if ($runningGame -and $runningGame -ne 0) {
            throw 'A Steam game is running. Close the game and run Install.cmd again.'
        }
        Write-Host 'Closing Steam normally. No process will be force-killed.'
        Start-Process -FilePath $steamExe -ArgumentList '-shutdown'
        $deadline = [DateTime]::UtcNow.AddSeconds(60)
        do {
            Start-Sleep -Milliseconds 500
            $running = @(Get-Process -Name steam -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $steamExe })
        } while ($running.Count -and [DateTime]::UtcNow -lt $deadline)
        if ($running.Count) { throw 'Steam is still open. Close it normally, then run Install.cmd again.' }
        $closedSteam = $true
    }

    $config = Read-Configuration $configPath
    $installUpdater = -not (Test-Path -LiteralPath $updaterTarget)
    $enableUpdater = $installUpdater -and 'spacetheme-updater' -notin $config.plugins.enabledPlugins
    if ($enableUpdater) {
        if ($null -eq $config.plugins) { Set-Property $config 'plugins' ([pscustomobject]@{}) }
        $enabled = @($config.plugins.enabledPlugins | Where-Object { $null -ne $_ })
        Set-Property $config.plugins 'enabledPlugins' ($enabled + 'spacetheme-updater')
    }
    foreach ($section in @('general', 'themes')) {
        if ($null -eq $config.$section) { Set-Property $config $section ([pscustomobject]@{}) }
    }
    if ($null -eq $config.themes.conditions) { Set-Property $config.themes 'conditions' ([pscustomobject]@{}) }
    if ($null -eq $config.themes.conditions.Steam) { Set-Property $config.themes.conditions 'Steam' ([pscustomobject]@{}) }
    if (-not $PreserveSettings) {
        Set-Property $config.themes 'activeTheme' 'Steam'
        Set-Property $config.themes 'allowedScripts' $true
        Set-Property $config.themes 'allowedStyles' $true
        Set-Property $config.general 'injectCSS' $true
        Set-Property $config.general 'injectJavascript' $true
        if ($null -eq $config.themes.conditions.Steam.'Userpanel position') {
            Set-Property $config.themes.conditions.Steam 'Userpanel position' 'Top right'
        }
    }
    $json = $config | ConvertTo-Json -Depth 100

    $backup = Join-Path $millennium ('backups\SpaceTheme-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
    Assert-NoLink (Join-Path $millennium 'backups')
    New-Item -ItemType Directory -Path $backup -Force | Out-Null
    Copy-Item -LiteralPath $configPath -Destination (Join-Path $backup 'config.json')
    $stage = Join-Path $backup 'new-theme'
    New-Item -ItemType Directory -Path $stage | Out-Null
    $updaterStage = Join-Path $backup 'new-updater'
    New-Item -ItemType Directory -Path (Join-Path $updaterStage 'backend') -Force | Out-Null
    foreach ($relative in $updaterFiles) {
        $source = Join-Path $PayloadPath "updater\SpaceThemeUpdater\$relative"
        Assert-NoLink $source
        $destination = Join-Path $updaterStage $relative
        Copy-Item -LiteralPath $source -Destination $destination
        if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) {
            throw "Updater copy verification failed: $relative"
        }
    }
    foreach ($name in $payload) {
        $source = Join-Path $PayloadPath $name
        Assert-NoLink $source
        if (Get-ChildItem -LiteralPath $source -Recurse -Force | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint }) {
            throw "The package contains linked files: $name"
        }
        Copy-Item -LiteralPath $source -Destination $stage -Recurse
    }
    foreach ($file in Get-ChildItem -LiteralPath $stage -File -Recurse) {
        $relative = $file.FullName.Substring($stage.Length + 1)
        if ((Get-FileHash -LiteralPath $file.FullName).Hash -ne (Get-FileHash -LiteralPath (Join-Path $PayloadPath $relative)).Hash) {
            throw "Copy verification failed: $relative"
        }
    }
    New-Item -ItemType Directory -Path $themes -Force | Out-Null
    if (Test-Path -LiteralPath $target) {
        Move-Item -LiteralPath $target -Destination (Join-Path $backup 'previous-theme')
        $oldThemeMoved = $true
    }
    Move-Item -LiteralPath $stage -Destination $target
    $newThemeMoved = $true
    New-Item -ItemType Directory -Path $plugins -Force | Out-Null
    if (-not $installUpdater) {
        Move-Item -LiteralPath $updaterTarget -Destination (Join-Path $backup 'previous-updater')
        $oldUpdaterMoved = $true
    }
    Move-Item -LiteralPath $updaterStage -Destination $updaterTarget
    $newUpdaterMoved = $true
    if (-not $PreserveSettings -or $enableUpdater) {
        $tempConfig = Join-Path (Split-Path $configPath) ('config-' + [guid]::NewGuid().ToString('N') + '.tmp')
        [IO.File]::WriteAllText($tempConfig, $json, (New-Object Text.UTF8Encoding($false)))
        [IO.File]::Replace($tempConfig, $configPath, (Join-Path $backup 'config-before-replace.json'))
        $configWriteStarted = $true
    }
    Write-Host 'Installed SpaceTheme Top Right Edition.' -ForegroundColor Green
    Write-Host "Backup: $backup"
    if (-not $NoLaunch) {
        $protocol = 'HKCU:\Software\Classes\spacetheme-topright'
        $null = New-Item -Path "$protocol\shell\open\command" -Force
        Set-Item -Path $protocol -Value 'URL:SpaceTheme Top Right Edition Update'
        New-ItemProperty -Path $protocol -Name 'URL Protocol' -Value '' -Force | Out-Null
        $powershell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $updater = Join-Path $target 'UpdateWindow.ps1'
        # The URL supplies no command-line arguments to the updater.
        Set-Item -Path "$protocol\shell\open\command" -Value ('"{0}" -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "{1}"' -f $powershell, $updater)
        Start-Process -FilePath $steamExe -WorkingDirectory $SteamPath
    }
    exit 0
} catch {
    $failure = $_.Exception.Message
    try {
        if ($configWriteStarted) { Copy-Item -LiteralPath (Join-Path $backup 'config.json') -Destination $configPath -Force }
        if ($newUpdaterMoved) { Move-Item -LiteralPath $updaterTarget -Destination (Join-Path $backup 'failed-updater') }
        if ($oldUpdaterMoved) { Move-Item -LiteralPath (Join-Path $backup 'previous-updater') -Destination $updaterTarget }
        if ($newThemeMoved) { Move-Item -LiteralPath $target -Destination (Join-Path $backup 'failed-theme') }
        if ($oldThemeMoved) { Move-Item -LiteralPath (Join-Path $backup 'previous-theme') -Destination $target }
        if ($closedSteam -and -not $NoLaunch) {
            Start-Process -FilePath $steamExe -WorkingDirectory $SteamPath -WindowStyle Normal
        }
    } catch {
        Write-Host "Automatic rollback needs attention: $($_.Exception.Message)" -ForegroundColor Red
    }
    Write-Host "Installation stopped: $failure" -ForegroundColor Red
    if ($backup) { Write-Host "Recovery files: $backup" }
    exit 1
} finally {
    if ($locked) { $installLock.ReleaseMutex() }
    if ($installLock) { $installLock.Dispose() }
}
