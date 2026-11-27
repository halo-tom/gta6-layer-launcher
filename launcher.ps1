# GTA VI layer launcher - v0.1
# Wraps the community compatibility layers (ScarlettPort, cool_fox) with the
# presets and switches that were measured on this machine.
# Ships no game files and downloads no engine builds: it only starts a runtime
# the user already built, from a dump the user already owns.

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$script:here = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:cfgDir = Join-Path $env:APPDATA 'GTA6LayerLauncher'
$script:cfgPath = Join-Path $script:cfgDir 'config.json'

# ---------------------------------------------------------------- config

function New-DefaultConfig {
    [pscustomobject]@{
        game     = ''
        engines  = [pscustomobject]@{
            'ScarlettPort' = 'X:\game\scarlettport\engine\target\release\scarlett.exe'
            'cool_fox'     = 'X:\game\coolfox-archive\target\release\victory.exe'
        }
        engine   = 'ScarlettPort'
        preset   = 0
        capture  = $true
    }
}

function Load-Config {
    if (Test-Path $script:cfgPath) {
        try {
            $raw = Get-Content -Raw -Encoding UTF8 $script:cfgPath
            $o = $raw | ConvertFrom-Json
            $d = New-DefaultConfig
            if (-not $o.game) { $o | Add-Member -NotePropertyName game -NotePropertyValue $d.game -Force }
            if (-not $o.engines) { $o | Add-Member -NotePropertyName engines -NotePropertyValue $d.engines -Force }
            if (-not $o.engine) { $o | Add-Member -NotePropertyName engine -NotePropertyValue $d.engine -Force }
            return $o
        } catch { return New-DefaultConfig }
    }
    return New-DefaultConfig
}

function Save-Config($c) {
    if (-not (Test-Path $script:cfgDir)) { New-Item -ItemType Directory -Force -Path $script:cfgDir | Out-Null }
    $c | ConvertTo-Json -Depth 6 | Set-Content -Encoding UTF8 $script:cfgPath
}

$script:cfg = Load-Config

# ---------------------------------------------------------------- presets

$script:presets = @(
    [pscustomobject]@{
        name    = 'Sharp 4K   - 1080p render, presented at 4K'
        engine  = 'ScarlettPort'
        console = 'series-x'
        env     = @{ SCARLETT_RENDER_SCALE = '0.5' }
        note    = 'Measured here: 15.8 fps / 63 ms. The title upscales 1080p to 4K. Needs NVIDIA frame generation for smoothness.'
    },
    [pscustomobject]@{
        name    = 'Smooth 1080p  - Series S profile'
        engine  = 'ScarlettPort'
        console = 'series-s'
        env     = @{}
        note    = 'Measured here: 20.4 fps / 49 ms over 248 world samples. Renders 720p and the title upscales, so it looks softer on a 4K screen.'
    },
    [pscustomobject]@{
        name    = 'Legacy  - cool_fox, the 15-switch set'
        engine  = 'cool_fox'
        console = 'series-s'
        env     = @{
            VICTORY_ASYNC_SUBMIT = '1'; VICTORY_QUEUE2 = '1'; VICTORY_INDIRECT_WINDOW = '1'
            VICTORY_TEXTURE_NO_WAIT = '1'; VICTORY_LATE_WAIT = '3'; VICTORY_WIDE_BACK = '1'
            VICTORY_CARD_BUFFERS_MIN_MB = '1'; VICTORY_CARD_BUFFERS_MB = '1024'
            VICTORY_CARD_REHASH_RUNS = '1'; VICTORY_JOIN_COPIES = '1'; VICTORY_COPY_PLAIN = '1'
            VICTORY_JOIN_PARTS = '1'; VICTORY_BACK_OWN_VIEW = '1'; VICTORY_INDIRECT_GATHER = '1'
            VICTORY_REAPER = '1'
        }
        note    = 'Measured here: 9.1 fps / 110 ms. Slower, but it is the engine that rendered correctly first.'
    }
)

# ---------------------------------------------------------------- helpers

function Find-GameExe([string]$folder) {
    if (-not $folder) { return $null }
    $p = Join-Path $folder 'game_scarlett_master.exe'
    if (Test-Path $p) { return $p }
    $any = Get-ChildItem $folder -Filter '*.exe' -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($any) { return $any.FullName }
    return $null
}

function Get-EngineExe([string]$engine) {
    $path = $script:cfg.engines.$engine
    if ($path -and (Test-Path $path)) { return $path }
    return $null
}

function Show-Error([string]$text) {
    [System.Windows.MessageBox]::Show($text, 'GTA VI layer launcher', 'OK', 'Warning') | Out-Null
}

# ---------------------------------------------------------------- window

$window = New-Object System.Windows.Window
$window.Title = 'GTA VI layer launcher - v0.1'
$window.Width = 820
$window.Height = 620
$window.WindowStartupLocation = 'CenterScreen'
$window.Background = '#1b1b1f'

$panel = New-Object System.Windows.Controls.StackPanel
$panel.Margin = '16'
$window.Content = $panel

function Add-Text([string]$text, [double]$size = 12, [string]$colour = '#e8e8ea') {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $text
    $tb.FontSize = $size
    $tb.Foreground = $colour
    $tb.TextWrapping = 'Wrap'
    $tb.Margin = '0,2,0,6'
    $panel.Children.Add($tb) | Out-Null
    return $tb
}

Add-Text 'GTA VI layer launcher' 20 '#ffffff' | Out-Null
Add-Text 'Starts a compatibility runtime you built, from a dump you own. No game files are included or downloaded.' 11 '#9aa0a6' | Out-Null

# game folder
Add-Text 'Game folder (the one with game_scarlett_master.exe)' 12 '#c8c8cc' | Out-Null
$rowGame = New-Object System.Windows.Controls.StackPanel
$rowGame.Orientation = 'Horizontal'
$panel.Children.Add($rowGame) | Out-Null

$txtGame = New-Object System.Windows.Controls.TextBox
$txtGame.Width = 620
$txtGame.Text = $script:cfg.game
$txtGame.Margin = '0,0,8,8'
$rowGame.Children.Add($txtGame) | Out-Null

$btnGame = New-Object System.Windows.Controls.Button
$btnGame.Content = 'Browse...'
$btnGame.Width = 90
$btnGame.Margin = '0,0,0,8'
$rowGame.Children.Add($btnGame) | Out-Null

# engine
Add-Text 'Engine' 12 '#c8c8cc' | Out-Null
$rowEngine = New-Object System.Windows.Controls.StackPanel
$rowEngine.Orientation = 'Horizontal'
$panel.Children.Add($rowEngine) | Out-Null

$cmbEngine = New-Object System.Windows.Controls.ComboBox
$cmbEngine.Width = 180
$cmbEngine.Margin = '0,0,8,8'
foreach ($e in @('ScarlettPort', 'cool_fox')) { $cmbEngine.Items.Add($e) | Out-Null }
$cmbEngine.SelectedItem = $script:cfg.engine
$rowEngine.Children.Add($cmbEngine) | Out-Null

$txtEngine = New-Object System.Windows.Controls.TextBox
$txtEngine.Width = 430
$txtEngine.Margin = '0,0,8,8'
$rowEngine.Children.Add($txtEngine) | Out-Null

$btnEngine = New-Object System.Windows.Controls.Button
$btnEngine.Content = 'Browse...'
$btnEngine.Width = 90
$btnEngine.Margin = '0,0,0,8'
$rowEngine.Children.Add($btnEngine) | Out-Null

# presets
Add-Text 'Preset' 12 '#c8c8cc' | Out-Null
$lstPresets = New-Object System.Windows.Controls.ListBox
$lstPresets.Height = 96
$lstPresets.Margin = '0,0,0,8'
foreach ($p in $script:presets) { $lstPresets.Items.Add($p.name) | Out-Null }
$lstPresets.SelectedIndex = [int]$script:cfg.preset
$panel.Children.Add($lstPresets) | Out-Null

$lblNote = Add-Text '' 11 '#9aa0a6'
$lblNote.Margin = '0,0,0,10'

$chkCapture = New-Object System.Windows.Controls.CheckBox
$chkCapture.Content = 'Write a per-frame log (frames.csv) for measurements'
$chkCapture.Foreground = '#c8c8cc'
$chkCapture.IsChecked = [bool]$script:cfg.capture
$chkCapture.Margin = '0,0,0,10'
$panel.Children.Add($chkCapture) | Out-Null

# buttons
$rowButtons = New-Object System.Windows.Controls.StackPanel
$rowButtons.Orientation = 'Horizontal'
$panel.Children.Add($rowButtons) | Out-Null

function Add-Button([string]$text, [int]$width) {
    $b = New-Object System.Windows.Controls.Button
    $b.Content = $text
    $b.Width = $width
    $b.Height = 34
    $b.Margin = '0,0,8,8'
    $rowButtons.Children.Add($b) | Out-Null
    return $b
}

$btnPrep = Add-Button 'Prepare caches' 140
$btnPlay = Add-Button 'Play' 90
$btnLogs = Add-Button 'Open logs' 110
$btnReport = Add-Button 'Report' 90

$txtStatus = Add-Text '' 11 '#8fbf8f'
$txtStatus.Margin = '0,8,0,0'

# ---------------------------------------------------------------- wiring

function Refresh-EngineBox {
    $exe = $script:cfg.engines.$cmbEngine.SelectedItem
    $txtEngine.Text = $exe
}

function Update-Note {
    $i = $lstPresets.SelectedIndex
    if ($i -ge 0 -and $i -lt $script:presets.Count) {
        $lblNote.Text = $script:presets[$i].note
    }
}

function Update-Status {
    $game = $txtGame.Text
    $exe = $txtEngine.Text
    $lines = @()
    if ($game -and (Test-Path $game)) {
        $exeGame = Find-GameExe $game
        if ($exeGame) { $lines += "game: $(Split-Path $exeGame -Leaf) found" } else { $lines += 'game: no executable found in that folder' }
    } else { $lines += 'game folder not set' }
    if ($exe -and (Test-Path $exe)) { $lines += "engine: $(Split-Path $exe -Leaf) found" } else { $lines += 'engine executable not found' }
    $cache = Join-Path $env:LOCALAPPDATA 'ScarlettPort'
    if (Test-Path $cache) {
        $sum = (Get-ChildItem $cache -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $lines += ('runtime cache: {0:N1} GB' -f ($sum / 1GB))
    }
    $free = [int]((Get-PSDrive C).Free / 1GB)
    $lines += "C: free ${free} GB"
    $txtStatus.Text = ($lines -join '   |   ')
}

$btnGame.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    if ($txtGame.Text) { $dlg.SelectedPath = $txtGame.Text }
    if ($dlg.ShowDialog() -eq 'OK') {
        $txtGame.Text = $dlg.SelectedPath
        $script:cfg.game = $dlg.SelectedPath
        Save-Config $script:cfg
        Update-Status
    }
})

$btnEngine.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Filter = 'Executables (*.exe)|*.exe|All files (*.*)|*.*'
    if ($txtEngine.Text) { $dlg.InitialDirectory = (Split-Path -Parent $txtEngine.Text) }
    if ($dlg.ShowDialog() -eq 'OK') {
        $txtEngine.Text = $dlg.FileName
        $engine = $cmbEngine.SelectedItem
        $script:cfg.engines.$engine = $dlg.FileName
        Save-Config $script:cfg
        Update-Status
    }
})

$cmbEngine.Add_SelectionChanged({
    Refresh-EngineBox
    $script:cfg.engine = $cmbEngine.SelectedItem
    Save-Config $script:cfg
    Update-Status
})

$lstPresets.Add_SelectionChanged({
    Update-Note
    $script:cfg.preset = $lstPresets.SelectedIndex
    Save-Config $script:cfg
})

$chkCapture.Add_Click({
    $script:cfg.capture = [bool]$chkCapture.IsChecked
    Save-Config $script:cfg
})

$btnLogs.Add_Click({
    $exe = $txtEngine.Text
    $dir = if ($exe -and (Test-Path $exe)) { Join-Path (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $exe)))) 'logs' } else { $env:LOCALAPPDATA }
    if (Test-Path $dir) { Start-Process explorer.exe $dir } else { Start-Process explorer.exe $env:LOCALAPPDATA }
})

$btnReport.Add_Click({
    Start-Process 'https://github.com/halo-tom/gta6-layer-launcher/issues/new'
})

$btnPrep.Add_Click({
    try {
        $game = $txtGame.Text
        $exe = Get-EngineExe $cmbEngine.SelectedItem
        if (-not $game -or -not (Test-Path $game)) { Show-Error 'Pick the game folder first.'; return }
        if (-not $exe) { Show-Error 'The engine executable was not found. Use Browse to point at it.'; return }
        $tmp = Join-Path $env:TEMP 'gta6-prep.cmd'
        $lines = @(
            '@echo off',
            "set `"SCARLETT_GAME_DIR=$game`"",
            "echo === shaders ===",
            "`"$exe`" shaders --jobs 20",
            "echo === warm ===",
            "`"$exe`" warm",
            "echo === done ===",
            'pause'
        )
        Set-Content -Encoding ASCII -Path $tmp -Value $lines
        Start-Process cmd.exe -ArgumentList '/c', $tmp
        $txtStatus.Text = 'cache build started in its own window (it can be closed and resumed later)'
    } catch {
        Show-Error ("Could not start the cache build: " + $_.Exception.Message)
    }
})

$btnPlay.Add_Click({
    try {
        $game = $txtGame.Text
        $engine = $cmbEngine.SelectedItem
        $exe = Get-EngineExe $engine
        if ($lstPresets.SelectedIndex -lt 0) { Show-Error 'Pick a preset first.'; return }
        $preset = $script:presets[$lstPresets.SelectedIndex]
        if (-not $game -or -not (Test-Path $game)) { Show-Error 'Pick the game folder first.'; return }
        if (-not $exe) { Show-Error 'The engine executable was not found. Use Browse to point at it.'; return }
        $gameExe = Find-GameExe $game
        if (-not $gameExe) { Show-Error 'No game executable in that folder.'; return }

        # environment for this preset
        foreach ($k in $preset.env.Keys) { Set-Item -Path ("env:" + $k) -Value $preset.env[$k] }
        if ($engine -eq 'ScarlettPort') {
            $env:SCARLETT_GAME_DIR = $game
            if ($chkCapture.IsChecked) { $env:SCARLETT_CAPTURE_LOG = '1' } else { Remove-Item env:SCARLETT_CAPTURE_LOG -ErrorAction SilentlyContinue }
            if (-not $preset.env.ContainsKey('SCARLETT_RENDER_SCALE')) { Remove-Item env:SCARLETT_RENDER_SCALE -ErrorAction SilentlyContinue }
            $repo = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $exe)))
            $play = Join-Path $repo 'scripts\play-scarlett.ps1'
            if (Test-Path $play) {
                Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $play, '-Game', $game, '-Console', $preset.console, '-SkipPrecompile')
            } else {
                Start-Process $exe -ArgumentList @('run', $gameExe, '--console', $preset.console, '--execute')
            }
        } else {
            Start-Process $exe -ArgumentList @('run', $gameExe, '--console', $preset.console, '--execute')
        }
        $txtStatus.Text = ("launched: {0} / {1}" -f $engine, $preset.console)
    } catch {
        Show-Error ("Could not launch: " + $_.Exception.Message)
    }
})

# ---------------------------------------------------------------- start

Refresh-EngineBox
Update-Note
Update-Status

$window.Add_ContentRendered({
    Update-Status
})

$window.ShowDialog() | Out-Null
