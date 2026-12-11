$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$mutex = [Threading.Mutex]::new($false, 'Local\SpaceThemeTopRightUpdateWindow')
try { $owner = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owner = $true }
if (-not $owner) { $mutex.Dispose(); return }

$temp = (Get-Item -LiteralPath ([IO.Path]::GetTempPath())).FullName
$stage = $null
$state = $null
$timer = [Windows.Forms.Timer]::new()
try {
    $stage = New-Item -ItemType Directory -Path (Join-Path $temp ('SpaceTheme-' + [guid]::NewGuid().ToString('N')))
    $form = [Windows.Forms.Form]::new()
    $form.Text = 'SpaceTheme update'
    $form.StartPosition = 'CenterScreen'
    $form.TopMost = $true
    $form.ClientSize = [Drawing.Size]::new(420, 126)
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $label = [Windows.Forms.Label]::new()
    $label.SetBounds(16, 16, 388, 48)
    $label.Text = 'Downloading and verifying the latest SpaceTheme release...'
    $bar = [Windows.Forms.ProgressBar]::new()
    $bar.SetBounds(16, 69, 388, 8)
    $bar.Style = 'Marquee'
    $close = [Windows.Forms.Button]::new()
    $close.Text = 'Close'
    $close.SetBounds(324, 87, 80, 28)
    $close.Add_Click({ $form.Close() })
    $restart = [Windows.Forms.Button]::new()
    $restart.Text = 'Restart Steam'
    $restart.SetBounds(200, 87, 116, 28)
    $restart.Visible = $false
    $form.Controls.AddRange(@($label, $bar, $restart, $close))

    $state = @{job=(Start-Job -ScriptBlock { param($script, $dir) & $script -StagePath $dir } -ArgumentList (Join-Path $PSScriptRoot 'Update.ps1'), $stage.FullName); applying=$false}
    $timer.Interval = 200
    $timer.Add_Tick({
        if ($state.job.State -in @('NotStarted', 'Running')) { return }
        $timer.Stop()
        $jobErrors = @()
        $result = Receive-Job $state.job -ErrorAction SilentlyContinue -ErrorVariable jobErrors
        $failed = $state.job.State -eq 'Failed' -or $jobErrors.Count -gt 0
        Remove-Job $state.job
        $state.job = $null
        $close.Enabled = $true
        $bar.Style = 'Blocks'
        if ($failed) {
            $label.Text = if ($jobErrors) { $jobErrors[0].Exception.Message } else { 'The update could not complete.' }
            return
        }
        if ($state.applying) {
            $bar.Value = 100
            $label.Text = $result -join ' '
            return
        }
        $marker = Join-Path $stage.FullName 'verified.json'
        if (-not (Test-Path -LiteralPath $marker)) {
            $label.Text = if ($result) { $result -join ' ' } else { 'Already up to date.' }
            return
        }
        $release = Get-Content -LiteralPath $marker -Raw | ConvertFrom-Json
        $bar.Value = 100
        $label.Text = "SpaceTheme $($release.tag) is verified. Restart Steam to apply it."
        $restart.Visible = $true
    })
    $restart.Add_Click({
        $restart.Visible = $false
        $state.applying = $true
        $close.Enabled = $false
        $label.Text = 'Applying the update and restarting Steam...'
        $bar.Style = 'Marquee'
        $steam = Split-Path (Split-Path (Split-Path $PSScriptRoot))
        $state.job = Start-Job -ScriptBlock {
            param($script, $steam, $payload)
            $output = & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -SteamPath $steam -PayloadPath $payload -PreserveSettings
            if ($LASTEXITCODE) { throw ($output -join ' ') }
            $steamExe = Join-Path $steam 'steam.exe'
            $deadline = [DateTime]::UtcNow.AddSeconds(15)
            do {
                $running = Get-Process -Name steam -ErrorAction SilentlyContinue | Where-Object { $_.Path -eq $steamExe }
                if ($running) { return 'Theme updated. Steam is starting.' }
                Start-Sleep -Milliseconds 500
            } while ([DateTime]::UtcNow -lt $deadline)
            'Theme updated. Steam did not start. Open it from your usual shortcut.'
        } -ArgumentList (Join-Path $PSScriptRoot 'Install.ps1'), $steam, (Join-Path $stage.FullName 'expanded\Steam')
        $timer.Start()
    })
    $form.Add_FormClosing({ if ($state.applying -and $state.job) { $_.Cancel = $true } })
    $timer.Start()
    $null = $form.ShowDialog()
} catch {
    $null = [Windows.Forms.MessageBox]::Show($_.Exception.Message, 'SpaceTheme update')
} finally {
    $timer.Dispose()
    if ($state -and $state.job) { Stop-Job $state.job; Remove-Job $state.job }
    if ($stage -and $stage.Parent.FullName -eq $temp) { Remove-Item -LiteralPath $stage.FullName -Recurse -Force -ErrorAction SilentlyContinue }
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}
