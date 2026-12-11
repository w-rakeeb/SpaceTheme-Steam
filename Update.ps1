[CmdletBinding()]
param([switch]$NoLaunch, [string]$StagePath)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Utility')
Import-Module (Join-Path $PSHOME 'Modules\Microsoft.PowerShell.Archive')
$releases = 'https://github.com/w-rakeeb/SpaceTheme-Steam/releases'
$stage = $null
try {
    $installed = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'metadata.json') -Raw | ConvertFrom-Json
    if ($installed.owner -ne 'w-rakeeb' -or $installed.repo -ne 'SpaceTheme-Steam') {
        throw 'This updater must run from an installed Top Right Edition release.'
    }
    $release = Invoke-RestMethod -UseBasicParsing -Uri "$releases/latest/download/SpaceTheme-Top-Right.json" -TimeoutSec 30
    $tag = $release.tag
    if ($tag -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw 'Unexpected GitHub release tag.' }
    $commit = $release.commit
    if ($commit -notmatch '^[a-f0-9]{40}$') { throw 'GitHub did not identify the release commit.' }
    if ($installed.commit -eq $commit) {
        Write-Host "Already up to date ($tag)."
        return
    }
    Write-Host "SpaceTheme $tag is available. Installing will close and restart Steam."
    if (-not $StagePath -and (Read-Host 'Enter Y to update') -ne 'Y') { return }

    if ($StagePath) {
        $stage = Get-Item -LiteralPath $StagePath
    } else {
        $stage = New-Item -ItemType Directory -Path (Join-Path ([IO.Path]::GetTempPath()) ('SpaceTheme-' + [guid]::NewGuid().ToString('N')))
    }
    $zip = Join-Path $stage.FullName 'SpaceTheme-Top-Right.zip'
    $checksum = Join-Path $stage.FullName 'SpaceTheme-Top-Right.sha256'
    foreach ($asset in @($zip, $checksum)) {
        $name = Split-Path $asset -Leaf
        Invoke-WebRequest -UseBasicParsing -Uri "$releases/download/$tag/$name" -OutFile $asset -TimeoutSec 120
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
    if ($StagePath) {
        @{tag=$tag; commit=$commit} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $StagePath 'verified.json') -Encoding ascii
        return
    }

    $steamPath = Split-Path (Split-Path (Split-Path $PSScriptRoot))
    $installerArgs = @('-SteamPath', $steamPath, '-PayloadPath', $payload, '-PreserveSettings')
    if ($NoLaunch) { $installerArgs += '-NoLaunch' }
    & (Join-Path $PSHOME 'powershell.exe') -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'Install.ps1') @installerArgs
    if ($LASTEXITCODE) { throw 'Installation failed. See the recovery message above.' }
} catch {
    if ($StagePath) { throw }
    Write-Host $_.Exception.Message -ForegroundColor Red
} finally {
    if (-not $StagePath -and $stage -and $stage.Parent.FullName -eq (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName) {
        Remove-Item -LiteralPath $stage.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
    if (-not $StagePath) { $null = Read-Host 'Press Enter to close' }
}
