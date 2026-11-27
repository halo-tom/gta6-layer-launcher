# GTA VI 层启动器 - v0.1
# 把社区兼容层（ScarlettPort / cool_fox）的启动参数、预设和缓存流程包在一起。
# 不含游戏文件，也不下载任何引擎：它只启动你自己构建的运行时和你自己的转储。

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$script:here = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:portable = Test-Path (Join-Path $script:here 'engines')
$script:cfgDir = Join-Path $env:APPDATA 'GTA6LayerLauncher'
$script:cfgPath = Join-Path $script:cfgDir 'config.json'

# ------------------------------------------------------------ 配置

function Find-LocalEngine([string]$engine) {
    if ($engine -eq 'ScarlettPort') {
        $p = Join-Path $script:here 'engines\scarlett\engine\target\release\scarlett.exe'
        if (Test-Path $p) { return $p }
    } else {
        $p = Join-Path $script:here 'engines\coolfox\victory.exe'
        if (Test-Path $p) { return $p }
    }
    return $null
}

function New-DefaultConfig {
    $sp = Find-LocalEngine 'ScarlettPort'
    if (-not $sp) { $sp = 'X:\game\scarlettport\engine\target\release\scarlett.exe' }
    $cf = Find-LocalEngine 'cool_fox'
    if (-not $cf) { $cf = 'X:\game\coolfox-archive\target\release\victory.exe' }
    [pscustomobject]@{
        game    = ''
        engines = [pscustomobject]@{ 'ScarlettPort' = $sp; 'cool_fox' = $cf }
        engine  = 'ScarlettPort'
        preset  = 0
        capture = $true
    }
}

function Load-Config {
    if (Test-Path $script:cfgPath) {
        try {
            $o = (Get-Content -Raw -Encoding UTF8 $script:cfgPath) | ConvertFrom-Json
            $d = New-DefaultConfig
            foreach ($k in 'game', 'engines', 'engine', 'preset', 'capture') {
                if ($null -eq $o.$k) { $o | Add-Member -NotePropertyName $k -NotePropertyValue $d.$k -Force }
            }
            if (-not (Test-Path $o.engines.ScarlettPort)) { $o.engines.ScarlettPort = $d.engines.ScarlettPort }
            if (-not (Test-Path $o.engines.cool_fox)) { $o.engines.cool_fox = $d.engines.cool_fox }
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

# ------------------------------------------------------------ 预设

$script:presets = @(
    [pscustomobject]@{
        name    = '清晰 4K —— 1080p 渲染，升到 4K 呈现'
        engine  = 'ScarlettPort'
        console = 'series-x'
        env     = @{ SCARLETT_RENDER_SCALE = '0.5' }
        note    = '本机实测：15.8 fps / 63 ms。标题把 1080p 升到 4K，画面最清楚；建议配合 NVIDIA「AI 插帧」使用。'
    },
    [pscustomobject]@{
        name    = '流畅 1080p —— Series S 档位'
        engine  = 'ScarlettPort'
        console = 'series-s'
        env     = @{}
        note    = '本机实测：20.4 fps / 49 ms（248 个世界样本）。标题内部只渲染 720p 再放大，在 4K 屏上会偏软。'
    },
    [pscustomobject]@{
        name    = '旧引擎 —— cool_fox，15 开关'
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
        note    = '本机实测：9.1 fps / 110 ms。明显更慢，但它是第一个把画面渲对的引擎，留作对照。'
    }
)

# ------------------------------------------------------------ 辅助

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
    # 便携包（旁边有 engines 目录）只认包内的引擎，避免用配置里的外部路径把已删掉的引擎又列出来
    if ($script:portable) {
        if ($path -and (Test-Path $path) -and ($path.StartsWith($script:here, 'OrdinalIgnoreCase'))) { return $path }
        $local = Find-LocalEngine $engine
        if ($local) { return $local }
        return $null
    }
    if ($path -and (Test-Path $path)) { return $path }
    $local = Find-LocalEngine $engine
    if ($local) { return $local }
    return $null
}

function Show-Error([string]$text) {
    [System.Windows.MessageBox]::Show($text, 'GTA VI 层启动器', 'OK', 'Warning') | Out-Null
}

# ------------------------------------------------------------ 界面

$window = New-Object System.Windows.Window
$window.Title = 'GTA VI 层启动器 - v0.1'
$window.Width = 840
$window.Height = 640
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

Add-Text 'GTA VI 层启动器' 20 '#ffffff' | Out-Null
Add-Text '启动你自己构建的兼容层，运行你自己合法拥有的转储。本程序不含、也不下载任何游戏文件。' 11 '#9aa0a6' | Out-Null

Add-Text '游戏目录（含 game_scarlett_master.exe 的那个文件夹）' 12 '#c8c8cc' | Out-Null
$rowGame = New-Object System.Windows.Controls.StackPanel
$rowGame.Orientation = 'Horizontal'
$panel.Children.Add($rowGame) | Out-Null

$txtGame = New-Object System.Windows.Controls.TextBox
$txtGame.Width = 630
$txtGame.Text = $script:cfg.game
$txtGame.Margin = '0,0,8,8'
$rowGame.Children.Add($txtGame) | Out-Null

$btnGame = New-Object System.Windows.Controls.Button
$btnGame.Content = '浏览…'
$btnGame.Width = 90
$btnGame.Margin = '0,0,0,8'
$rowGame.Children.Add($btnGame) | Out-Null

Add-Text '引擎' 12 '#c8c8cc' | Out-Null
$rowEngine = New-Object System.Windows.Controls.StackPanel
$rowEngine.Orientation = 'Horizontal'
$panel.Children.Add($rowEngine) | Out-Null

$cmbEngine = New-Object System.Windows.Controls.ComboBox
$cmbEngine.Width = 180
$cmbEngine.Margin = '0,0,8,8'
# 只列出有 exe 的引擎（便携包里没有的就是没有，下拉框也不该出现）
$script:engines = @(@('ScarlettPort', 'cool_fox') | Where-Object { $null -ne (Get-EngineExe $_) })
if ($script:engines.Count -eq 0) { $script:engines = @('ScarlettPort') }
foreach ($e in $script:engines) { $cmbEngine.Items.Add($e) | Out-Null }
if ($script:engines -contains $script:cfg.engine) { $cmbEngine.SelectedItem = $script:cfg.engine } else { $cmbEngine.SelectedItem = $script:engines[0] }
$rowEngine.Children.Add($cmbEngine) | Out-Null

$txtEngine = New-Object System.Windows.Controls.TextBox
$txtEngine.Width = 440
$txtEngine.Margin = '0,0,8,8'
$rowEngine.Children.Add($txtEngine) | Out-Null

$btnEngine = New-Object System.Windows.Controls.Button
$btnEngine.Content = '浏览…'
$btnEngine.Width = 90
$btnEngine.Margin = '0,0,0,8'
$rowEngine.Children.Add($btnEngine) | Out-Null

Add-Text '预设' 12 '#c8c8cc' | Out-Null
$lstPresets = New-Object System.Windows.Controls.ListBox
$lstPresets.Height = 100
$lstPresets.Margin = '0,0,0,8'
# 只列出引擎确实存在的预设，缺引擎的不显示（精简包里没有 cool_fox）
$script:shown = @($script:presets | Where-Object { Get-EngineExe $_.engine })
if ($script:shown.Count -eq 0) { $script:shown = $script:presets }
foreach ($p in $script:shown) { $lstPresets.Items.Add($p.name) | Out-Null }
$idx = [int]$script:cfg.preset
if ($idx -lt 0 -or $idx -ge $script:shown.Count) { $idx = 0 }
$lstPresets.SelectedIndex = $idx
$panel.Children.Add($lstPresets) | Out-Null

$lblNote = Add-Text '' 11 '#9aa0a6'
$lblNote.Margin = '0,0,0,10'

$chkCapture = New-Object System.Windows.Controls.CheckBox
$chkCapture.Content = '记录逐帧日志（frames.csv），便于事后测量'
$chkCapture.Foreground = '#c8c8cc'
$chkCapture.IsChecked = [bool]$script:cfg.capture
$chkCapture.Margin = '0,0,0,10'
$panel.Children.Add($chkCapture) | Out-Null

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

$btnPrep = Add-Button '准备缓存' 130
$btnPlay = Add-Button '开始游戏' 110
$btnLogs = Add-Button '打开日志目录' 130
$btnReport = Add-Button '反馈问题' 100

$txtStatus = Add-Text '' 11 '#8fbf8f'
$txtStatus.Margin = '0,8,0,0'

# ------------------------------------------------------------ 交互

function Refresh-EngineBox {
    $txtEngine.Text = (Get-EngineExe $cmbEngine.SelectedItem)
}

function Update-Note {
    $i = $lstPresets.SelectedIndex
    if ($i -ge 0 -and $i -lt $script:shown.Count) { $lblNote.Text = $script:shown[$i].note }
}

function Update-Status {
    $lines = @()
    if ($txtGame.Text -and (Test-Path $txtGame.Text)) {
        if (Find-GameExe $txtGame.Text) { $lines += '游戏：已找到可执行文件' } else { $lines += '游戏：该目录没有可执行文件' }
    } else { $lines += '游戏目录未设置' }

    if ($txtEngine.Text -and (Test-Path $txtEngine.Text)) { $lines += '引擎：已找到' } else { $lines += '引擎：未找到' }

    $cache = Join-Path $env:LOCALAPPDATA 'ScarlettPort'
    if (Test-Path $cache) {
        $sum = (Get-ChildItem $cache -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
        $lines += ('运行时缓存：{0:N1} GB' -f ($sum / 1GB))
    }
    $lines += ('C 盘剩余 {0} GB' -f [int]((Get-PSDrive C).Free / 1GB))
    $txtStatus.Text = ($lines -join '　|　')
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
    $dlg.Filter = '可执行文件 (*.exe)|*.exe|所有文件 (*.*)|*.*'
    if ($txtEngine.Text) { $dlg.InitialDirectory = (Split-Path -Parent $txtEngine.Text) }
    if ($dlg.ShowDialog() -eq 'OK') {
        $txtEngine.Text = $dlg.FileName
        $script:cfg.engines.($cmbEngine.SelectedItem) = $dlg.FileName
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
    if ($exe -and (Test-Path $exe)) {
        $repo = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $exe)))
        $dir = Join-Path $repo 'logs'
        if (Test-Path $dir) { Start-Process explorer.exe $dir; return }
    }
    Start-Process explorer.exe $env:LOCALAPPDATA
})

$btnReport.Add_Click({
    Start-Process 'https://github.com/halo-tom/gta6-layer-launcher/issues/new'
})

$btnPrep.Add_Click({
    try {
        $game = $txtGame.Text
        $exe = Get-EngineExe $cmbEngine.SelectedItem
        if (-not $game -or -not (Test-Path $game)) { Show-Error '请先选择游戏目录。'; return }
        if (-not $exe) { Show-Error '没有找到引擎可执行文件，请用「浏览…」指定。'; return }
        $tmp = Join-Path $env:TEMP 'gta6-prep.cmd'
        $lines = @(
            '@echo off',
            "set `"SCARLETT_GAME_DIR=$game`"",
            'echo === 着色器 ===',
            "`"$exe`" shaders --jobs 20",
            'echo === 管线 ===',
            "`"$exe`" warm",
            'echo === 完成 ===',
            'pause'
        )
        Set-Content -Encoding ASCII -Path $tmp -Value $lines
        Start-Process cmd.exe -ArgumentList '/c', $tmp
        $txtStatus.Text = '缓存构建已在独立窗口开始（可随时关闭，下次会接着做）'
    } catch {
        Show-Error ('无法启动缓存构建：' + $_.Exception.Message)
    }
})

$btnPlay.Add_Click({
    try {
        $game = $txtGame.Text
        $engine = $cmbEngine.SelectedItem
        $exe = Get-EngineExe $engine
        if ($lstPresets.SelectedIndex -lt 0) { Show-Error '请先选择一个预设。'; return }
        $preset = $script:shown[$lstPresets.SelectedIndex]
        if (-not $game -or -not (Test-Path $game)) { Show-Error '请先选择游戏目录。'; return }
        if (-not $exe) { Show-Error '没有找到引擎可执行文件，请用「浏览…」指定。'; return }
        $gameExe = Find-GameExe $game
        if (-not $gameExe) { Show-Error '该目录里没有游戏可执行文件。'; return }

        foreach ($k in $preset.env.Keys) { Set-Item -Path ('env:' + $k) -Value $preset.env[$k] }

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
        $txtStatus.Text = ('已启动：{0} / {1}' -f $engine, $preset.console)
    } catch {
        Show-Error ('无法启动：' + $_.Exception.Message)
    }
})

# ------------------------------------------------------------ 显示

Refresh-EngineBox
Update-Note
Update-Status
$window.Add_ContentRendered({ Update-Status })

$window.ShowDialog() | Out-Null
