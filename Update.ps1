[CmdletBinding()]
param([switch]$NoLaunch)

$ErrorActionPreference = 'Stop'
$base = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases/download/'
$api = 'https://api.github.com/repos/w-rakeeb/SpaceTheme-Steam'
$stage = $null
try {
    $installed = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'metadata.json') -Raw | ConvertFrom-Json
    if ($installed.owner -ne 'w-rakeeb' -or $installed.repo -ne 'SpaceTheme-Steam') {
        throw 'This updater must run from an installed Top Right Edition release.'
    }
    $release = Invoke-RestMethod -Uri "$api/releases/latest" -TimeoutSec 30
    $tag = $release.tag_name
    if ($tag -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw 'Unexpected GitHub release tag.' }
    $commit = (Invoke-RestMethod -Uri "$api/commits/$tag" -TimeoutSec 30).sha
    if ($commit -notmatch '^[a-f0-9]{40}$') { throw 'GitHub did not identify the release commit.' }
    if ($installed.commit -eq $commit) {
        Write-Host "Already up to date ($tag)."
        return
    }
    Write-Host "SpaceTheme $tag is available. Installing will close and restart Steam."
    if ((Read-Host 'Enter Y to update') -ne 'Y') { return }

    $stage = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('SpaceTheme-' + [guid]::NewGuid().ToString('N')))
    $zip = Join-Path $stage.FullName 'SpaceTheme-Top-Right.zip'
    $checksum = Join-Path $stage.FullName 'SpaceTheme-Top-Right.sha256'
    foreach ($asset in @($zip, $checksum)) {
        $name = Split-Path $asset -Leaf
        Invoke-WebRequest -UseBasicParsing -Uri "$base$tag/$name" -OutFile $asset -TimeoutSec 120
    }
    $expected = (Get-Content -LiteralPath $checksum -Raw).Trim()
    if ($expected -notmatch '^([a-fA-F0-9]{64})\s+SpaceTheme-Top-Right\.zip$' -or (Get-FileHash -LiteralPath $zip).Hash -ne $Matches[1]) {
        throw 'The download failed SHA-256 verification.'
    }
    $expanded = Join-Path $stage.FullName 'expanded'
    Expand-Archive -LiteralPath $zip -DestinationPath $expanded
    $payload = Join-Path $expanded 'Steam'
    $metadata = Get-Content -LiteralPath (Join-Path $payload 'metadata.json') -Raw | ConvertFrom-Json
    if ($metadata.commit -ne $commit) { throw 'The downloaded package does not match the GitHub release commit.' }

    $steamPath = Split-Path (Split-Path (Split-Path $PSScriptRoot))
    $installerArgs = @('-SteamPath', $steamPath, '-PayloadPath', $payload, '-PreserveSettings')
    if ($NoLaunch) { $installerArgs += '-NoLaunch' }
    & (Join-Path $PSHOME 'powershell.exe') -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Install.ps1') @installerArgs
    if ($LASTEXITCODE) { throw 'Installation failed. See the recovery message above.' }
} catch {
    Write-Host $_.Exception.Message -ForegroundColor Red
} finally {
    if ($stage -and $stage.Parent.FullName -eq (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName) {
        Remove-Item -LiteralPath $stage.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
    $null = Read-Host 'Press Enter to close'
}
