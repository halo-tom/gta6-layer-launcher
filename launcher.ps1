param([switch]$SelfTest, [string]$Shot, [int]$DemoProgress, [string]$AutoRun, [int]$AutoSeconds = 20)

# GTA VI 启动器（larp v1.1.7）
# 中文界面，PowerShell + WPF。左侧预设，右侧全部参数，可直接改；预热带进度条。
# 只做三件事：把参数翻成 LARP_* 环境变量 / 把画质档写进 settings.ini / 起进程看日志。

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

$script:here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:cfgPath = Join-Path $script:here 'launcher.json'
$script:proc    = $null
$script:logFile = ''
$script:tick    = 0
$script:busyKind = ''

# ---------------------------------------------------------------- 参数定义
# 每个设置：表单名 / 环境变量名 / 默认值
function P([string]$label, [string]$env, [string]$def, $pairs) {
    [pscustomobject]@{ label = $label; env = $env; def = $def; pairs = $pairs }
}

$script:fields = [ordered]@{
    console    = (P '主机模式'     ''                        'series-x'   @(@('series-x','Series X（完整）'), @('series-s','Series S（省显存）')))
    fps        = (P '帧率上限'     'LARP_FRAME_RATE'         '60'         @(@('30','30'), @('40','40'), @('60','60')))
    stream     = (P '流送预算 MB'  ''                        'default'    @(@('default','默认（X 6236 / S 3977）'), @('5500','5500'), @('4500','4500'), @('4000','4000'), @('3000','3000'), @('2000','2000')))
    display    = (P '显示模式'     'LARP_DISPLAY_MODE'       'borderless' @(@('','由游戏决定'), @('windowed','窗口'), @('borderless','无边框全屏'), @('fullscreen','独占全屏')))
    refresh    = (P '全屏刷新率'   'LARP_DISPLAY_REFRESH'    'default'    @(@('default','跟桌面'), @('60','60'), @('120','120'), @('144','144'), @('165','165'), @('240','240')))
    res        = (P '输出分辨率'   'LARP_RESOLUTION'         '3840x2160'  @(@('default','游戏默认'), @('3840x2160','3840×2160（4K）'), @('3440x1440','3440×1440（带鱼屏）'), @('2560x1440','2560×1440（2K）'), @('1920x1080','1920×1080'), @('1664x936','1664×936'), @('1280x720','1280×720')))
    intro      = (P '开场动画'     'LARP_SKIP_INTRO'         '1'          @(@('1','跳过（快）'), @('0','播放')))

    upscaler   = (P '画面提升'     'LARP_UPSCALER'           'dlss'       @(@('dlss','DLSS'), @('fsr','FSR'), @('off','关闭（原生渲染）')))
    upMode     = (P '提升模式'     'LARP_UPSCALER_SCALE'     'quality'    @(@('native','原生（只抗锯齿）'), @('ultra quality','极致质量'), @('quality','质量'), @('balanced','平衡'), @('performance','性能'), @('ultra performance','极致性能')))
    sharpen    = (P '锐化'         'LARP_SHARPENING'         'off'        @(@('off','关'), @('0.2','0.2'), @('0.4','0.4'), @('0.5','0.5'), @('0.6','0.6'), @('0.8','0.8'), @('1','1.0')))
    fg         = (P '插帧'         'LARP_FRAME_GENERATION'   '2x'         @(@('off','关'), @('2x','2X'), @('3x','3X'), @('4x','4X')))
    fgType     = (P '帧生成器'     'LARP_FRAME_GENERATOR'    'dlss'       @(@('dlss','DLSS'), @('fsr','FSR'), @('mvfg','MVFG'), @('ditto','DittoSR')))
    reflex     = (P 'Reflex'       'LARP_REFLEX'             'on'         @(@('off','关'), @('on','开'), @('boost','Boost')))
    texDetail  = (P '纹理细节'     'LARP_TEXTURE_DETAIL'     'full'       @(@('full','完整'), @('1 level down','降 1 级（省显存）'), @('2 levels down','降 2 级')))
    exposure   = (P '曝光 EV'      'LARP_EXPOSURE'           'default'    @(@('default','默认'), @('-0.5','-0.5'), @('-0.25','-0.25'), @('0.0','0.0'), @('+0.25','+0.25'), @('+0.5','+0.5')))
    hdr        = (P 'HDR10'        'LARP_HDR'                '0'          @(@('0','关'), @('1','开（Windows 需开 HDR）')))
    firstPer   = (P '第一人称'     'LARP_FIRST_PERSON'       'off'        @(@('off','关（F7 可切）'), @('on','开')))

    quality    = (P '画质档'       ''                        'default'    @(@('default','不写入（保留游戏内）'), @('low','低'), @('medium','中'), @('high','高'), @('ultra','超高')))

    controls   = (P '控制方式'     'LARP_CONTROLS'           'auto'       @(@('auto','自动'), @('mnk','键鼠'), @('pad','手柄')))
    prompts    = (P '按键提示'     'LARP_PROMPTS'            'auto'       @(@('auto','自动'), @('keys','键位'), @('xbox','Xbox'), @('playstation','PlayStation')))
    language   = (P '界面语言'     'LARP_LANGUAGE'           'zh-CN'      @(@('auto','跟随系统'), @('zh-CN','简体中文'), @('zh-TW','繁體中文'), @('en','English')))
    mfg        = (P '插帧解锁'     'LARP_MFG_UNLOCKER'       '0'          @(@('0','关'), @('1','开（仅 RTX 30 需要）')))
    cvv        = (P 'CPU 可见显存' 'LARP_CVV'                'default'    @(@('default','默认'), @('off','关'), @('on','开（老系统上传慢可试）')))

    preload    = (P '预载线程'     'LARP_PRELOAD_THREADS'    'default'    @(@('default','自动（按内存）'), @('low','低'), @('medium','中'), @('high','高'), @('max','最大')))
    waitMs     = (P '管线等待'     'LARP_PIPELINE_WAIT_MS'   '0'          @(@('0','关'), @('4','4'), @('8','8'), @('12','12'), @('16','16')))
    dsWorkers  = (P 'DS 解压线程'  'LARP_DSTORAGE_WORKERS'   'default'    @(@('default','自动'), @('4','4'), @('8','8'), @('12','12'), @('16','16')))
    dsStage    = (P 'DS 暂存'      'LARP_DSTORAGE_STAGING_MB' 'default'   @(@('default','32'), @('64','64'), @('128','128'), @('256','256')))
    orphans    = (P '内存回收'     'LARP_MEMORY_ORPHANS'     '0'          @(@('0','关'), @('1','实验性开')))
    watchdog   = (P '标题看门狗'   'LARP_TITLE_WATCHDOG'     'default'    @(@('default','保持'), @('0','关（防误判崩溃）')))
    heapMb     = (P '显存堆 MiB'   ''                        '2048'       @(@('2048','2048（12 GB 以上）'), @('1024','1024（8–10 GB）')))
}

# 预设
$script:presets = @(
    [pscustomobject]@{
        id = 'quality'; name = '画质优先'; tag = '4K · DLSS 质量 · 2X'; accent = '#FF7A1A'
        note = '16 GB 以上。4K 输出 + DLSS 质量 + 插帧 2X，画面最完整。'
        v = @{ console='series-x'; fps='60'; stream='default'; display='borderless'; refresh='default'; res='3840x2160'; intro='1';
               upscaler='dlss'; upMode='quality'; sharpen='0.2'; fg='2x'; fgType='dlss'; reflex='boost'; texDetail='full'; exposure='default'; hdr='0'; firstPer='0';
               quality='high'; controls='auto'; prompts='auto'; language='zh-CN'; mfg='0'; cvv='default';
               preload='default'; waitMs='0'; dsWorkers='default'; dsStage='default'; orphans='0'; watchdog='default'; heapMb='2048' }
    }
    [pscustomobject]@{
        id = 'fast'; name = '高帧优先'; tag = '4K · DLSS 平衡 · 3X'; accent = '#C6FF3D'
        note = '16 GB 以上。DLSS 平衡 + 插帧 3X，画面略软，帧数最高。'
        v = @{ console='series-x'; fps='60'; stream='default'; display='borderless'; refresh='default'; res='3840x2160'; intro='1';
               upscaler='dlss'; upMode='balanced'; sharpen='0.2'; fg='3x'; fgType='dlss'; reflex='boost'; texDetail='full'; exposure='default'; hdr='0'; firstPer='0';
               quality='medium'; controls='auto'; prompts='auto'; language='zh-CN'; mfg='0'; cvv='default';
               preload='default'; waitMs='0'; dsWorkers='default'; dsStage='default'; orphans='0'; watchdog='default'; heapMb='2048' }
    }
    [pscustomobject]@{
        id = 'mid'; name = '中显存均衡'; tag = '12 GB · 性能 · 2X'; accent = '#FFB25E'
        note = '12 GB。DLSS 性能 + 插帧 2X，流送预算压到 4000 MB。'
        v = @{ console='series-x'; fps='60'; stream='4000'; display='borderless'; refresh='default'; res='3840x2160'; intro='1';
               upscaler='dlss'; upMode='performance'; sharpen='0.2'; fg='2x'; fgType='dlss'; reflex='on'; texDetail='1 level down'; exposure='default'; hdr='0'; firstPer='0';
               quality='medium'; controls='auto'; prompts='auto'; language='zh-CN'; mfg='0'; cvv='default';
               preload='default'; waitMs='0'; dsWorkers='default'; dsStage='default'; orphans='0'; watchdog='default'; heapMb='2048' }
    }
    [pscustomobject]@{
        id = 'small'; name = '小显存弱机'; tag = '8 GB · Series S'; accent = '#8E94A0'
        note = '8 GB 及以下。走 Series S 路径，1080p + DLSS 性能，不开插帧。'
        v = @{ console='series-s'; fps='60'; stream='default'; display='borderless'; refresh='default'; res='1920x1080'; intro='1';
               upscaler='dlss'; upMode='performance'; sharpen='off'; fg='off'; fgType='dlss'; reflex='on'; texDetail='1 level down'; exposure='default'; hdr='0'; firstPer='0';
               quality='low'; controls='auto'; prompts='auto'; language='zh-CN'; mfg='1'; cvv='default';
               preload='default'; waitMs='0'; dsWorkers='default'; dsStage='default'; orphans='0'; watchdog='default'; heapMb='1024' }
    }
    [pscustomobject]@{
        id = 'debug'; name = '排查模式'; tag = '30 fps · 不插帧'; accent = '#7A8290'
        note = '测掉帧和黑屏用：关掉提升和插帧，锁 30 帧，只留等待预算 8 ms。'
        v = @{ console='series-x'; fps='30'; stream='default'; display='windowed'; refresh='default'; res='1920x1080'; intro='1';
               upscaler='off'; upMode='native'; sharpen='off'; fg='off'; fgType='dlss'; reflex='off'; texDetail='full'; exposure='default'; hdr='0'; firstPer='0';
               quality='default'; controls='auto'; prompts='auto'; language='zh-CN'; mfg='0'; cvv='default';
               preload='default'; waitMs='8'; dsWorkers='default'; dsStage='default'; orphans='0'; watchdog='default'; heapMb='2048' }
    }
    [pscustomobject]@{
        id = 'custom'; name = '自定义'; tag = '全部参数自己调'; accent = '#57C7FF'
        note = '随便调，退出时自动记住。改完可以「存回预设」覆盖其它预设。'
        v = @{ console='series-x'; fps='60'; stream='default'; display='borderless'; refresh='default'; res='3840x2160'; intro='1';
               upscaler='dlss'; upMode='quality'; sharpen='off'; fg='2x'; fgType='dlss'; reflex='on'; texDetail='full'; exposure='default'; hdr='0'; firstPer='0';
               quality='default'; controls='auto'; prompts='auto'; language='zh-CN'; mfg='0'; cvv='default';
               preload='default'; waitMs='0'; dsWorkers='default'; dsStage='default'; orphans='0'; watchdog='default'; heapMb='2048' }
    }
)

# 画质档写进 settings.ini 的键
$script:qualityKeys = [ordered]@{
    directional_shadow_quality = 'shadow'; global_illumination_quality = 'gi'; lighting_quality = 'light'
    local_shadow_quality = 'shadow'; mirror_quality = 'refl'; reflection_quality = 'refl'
    subsurface_scatter_quality = 'tex'; volumetrics_quality = 'fx'; water_quality = 'fx'
    tree_quality = 'geo'; decal_quality = 'fx'; particle_quality = 'fx'
    texture_streaming_quality = 'tex'; tessellation = 'geo'; shadow_grass_shadows = 'fx'
}

# ---------------------------------------------------------------- 配置
$script:cfg = [ordered]@{
    larpRoot = 'F:\game\larp-pkg\Larp'
    selected = 'quality'
    presets  = @{}
    targets  = @{ shaders = 38422; pipelines = 76696 }
}
if (Test-Path $script:cfgPath) {
    try {
        $j = Get-Content $script:cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($j.larpRoot) { $script:cfg.larpRoot = $j.larpRoot }
        if ($j.selected) { $script:cfg.selected = $j.selected }
        if ($j.targets) { $script:cfg.targets = @{ shaders = [int]$j.targets.shaders; pipelines = [int]$j.targets.pipelines } }
        if ($j.presets) {
            foreach ($p in $script:presets) {
                $saved = $j.presets.($p.id)
                if ($saved) { foreach ($k in @($saved.PSObject.Properties.Name)) { $p.v[$k] = [string]$saved.$k } }
            }
        }
    } catch { }
}

function Save-Cfg {
    try {
        $out = [ordered]@{ larpRoot = $script:cfg.larpRoot; selected = $script:cfg.selected; targets = $script:cfg.targets; presets = @{} }
        foreach ($p in $script:presets) { $out.presets[$p.id] = $p.v }
        $json = $out | ConvertTo-Json -Depth 6
        [IO.File]::WriteAllText($script:cfgPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    } catch { }
}

# ---------------------------------------------------------------- 界面
$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="GTA VI 启动器 · larp" Width="1360" Height="900" MinWidth="1180" MinHeight="760"
        WindowStartupLocation="CenterScreen" Background="#0A0B0E"
        FontFamily="Microsoft YaHei UI" FontSize="13" UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="10"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent" Margin="0,2">
              <Track x:Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb>
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border Background="#2C313A" CornerRadius="4" Margin="2,0"/>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="False"/>
                </Track.IncreaseRepeatButton>
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="False"/>
                </Track.DecreaseRepeatButton>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#D6DAE2"/>
      <Setter Property="Background" Value="#16181E"/>
      <Setter Property="BorderBrush" Value="#262A32"/>
      <Setter Property="Padding" Value="15,8"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="8" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="b" Property="Background" Value="#1E222A"/>
                <Setter TargetName="b" Property="BorderBrush" Value="#3A404B"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Background" Value="#111317"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#FF7A1A"/>
      <Setter Property="BorderBrush" Value="#FF9A4A"/>
      <Setter Property="Foreground" Value="#0A0B0E"/>
      <Setter Property="FontSize" Value="15"/>
      <Setter Property="FontWeight" Value="Bold"/>
      <Setter Property="Padding" Value="34,10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="9" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="Background" Value="#FF8C3A"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="b" Property="Background" Value="#E56A10"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style TargetType="Button" BasedOn="{StaticResource Btn}"/>

    <Style x:Key="Preset" TargetType="RadioButton">
      <Setter Property="Margin" Value="0,0,0,7"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="RadioButton">
            <Border x:Name="bd" Background="#121419" BorderBrush="#1F232A" BorderThickness="1" CornerRadius="9" Padding="12,9">
              <Grid>
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="3"/>
                  <ColumnDefinition Width="*"/>
                </Grid.ColumnDefinitions>
                <Border x:Name="bar" Background="Transparent" CornerRadius="2" Margin="0,1,10,1"/>
                <ContentPresenter Grid.Column="1" VerticalAlignment="Center"/>
              </Grid>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#1B1F27"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#FF7A1A"/>
                <Setter TargetName="bar" Property="Background" Value="#FF7A1A"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="bd" Property="BorderBrush" Value="#3A404B"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Cmb" TargetType="ComboBox">
      <Setter Property="Foreground" Value="#D6DAE2"/>
      <Setter Property="Height" Value="32"/>
      <Setter Property="HorizontalAlignment" Value="Stretch"/>
      <Setter Property="ItemContainerStyle">
        <Setter.Value>
          <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="Padding" Value="11,6"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="ComboBoxItem">
                  <Border x:Name="b" Background="Transparent" Padding="{TemplateBinding Padding}">
                    <TextBlock x:Name="txt" Text="{TemplateBinding Content}" Foreground="#FFFFFF" FontSize="13" TextTrimming="CharacterEllipsis"/>
                  </Border>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsHighlighted" Value="True">
                      <Setter TargetName="b" Property="Background" Value="#232833"/>
                    </Trigger>
                    <Trigger Property="IsSelected" Value="True">
                      <Setter TargetName="txt" Property="Foreground" Value="#C6FF3D"/>
                    </Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
        </Setter.Value>
      </Setter>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton x:Name="tg" Focusable="False" ClickMode="Press"
                            IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border x:Name="b" Background="#121419" BorderBrush="#22262E" BorderThickness="1" CornerRadius="7" Padding="11,0">
                      <Grid>
                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                        <TextBlock Grid.Column="0" Text="{Binding SelectionBoxItem, RelativeSource={RelativeSource AncestorType=ComboBox}}"
                                   Foreground="#FFFFFF" FontSize="13" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                        <Path Grid.Column="1" Data="M0,0 L4,4 L8,0" Stroke="#9AA1AD" StrokeThickness="1.4"
                              VerticalAlignment="Center" Margin="8,1,0,0"/>
                      </Grid>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#3A404B"/></Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <Popup x:Name="pp" IsOpen="{TemplateBinding IsDropDownOpen}" Placement="Bottom" AllowsTransparency="True"
                     Focusable="False" PopupAnimation="Fade">
                <Border Background="#171A20" BorderBrush="#2C313A" BorderThickness="1" CornerRadius="8" Margin="0,4,0,0" Padding="0,4,0,4"
                        MinWidth="{Binding ActualWidth, RelativeSource={RelativeSource TemplatedParent}}">
                  <ScrollViewer MaxHeight="300" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled"><ItemsPresenter/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Tb" TargetType="TextBox">
      <Setter Property="Background" Value="#121419"/>
      <Setter Property="Foreground" Value="#D6DAE2"/>
      <Setter Property="BorderBrush" Value="#22262E"/>
      <Setter Property="BorderThickness" Value="1"/>
      <Setter Property="Height" Value="32"/>
      <Setter Property="Padding" Value="10,0"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
      <Setter Property="CaretBrush" Value="#C6FF3D"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="TextBox">
            <Border x:Name="b" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="7">
              <ScrollViewer x:Name="PART_ContentHost" Margin="{TemplateBinding Padding}" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="b" Property="BorderBrush" Value="#C6FF3D"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#C8CDD6"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
    </Style>

    <Style x:Key="Bar" TargetType="ProgressBar">
      <Setter Property="Height" Value="8"/>
      <Setter Property="Background" Value="#1A1D23"/>
      <Setter Property="Foreground" Value="#C6FF3D"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Border Background="{TemplateBinding Background}" CornerRadius="4">
              <Grid x:Name="PART_Track" ClipToBounds="True">
                <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" CornerRadius="4" HorizontalAlignment="Left"/>
              </Grid>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>

    <Style x:Key="Sec" TargetType="TextBlock">
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Foreground" Value="#8B93A0"/>
      <Setter Property="Margin" Value="2,14,0,8"/>
    </Style>
    <Style x:Key="Lbl" TargetType="TextBlock">
      <Setter Property="FontSize" Value="11"/>
      <Setter Property="Foreground" Value="#A6ADBA"/>
      <Setter Property="Margin" Value="1,0,0,5"/>
    </Style>
  </Window.Resources>

  <Grid>
    <Grid.RowDefinitions>
      <RowDefinition Height="132"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <!-- 顶部横幅 -->
    <Grid Grid.Row="0">
      <Border x:Name="bannerBox" Background="#0E1014"/>
      <Border>
        <Border.Background>
          <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
            <GradientStop Color="#F00A0B0E" Offset="0"/>
            <GradientStop Color="#B00A0B0E" Offset="0.55"/>
            <GradientStop Color="#600A0B0E" Offset="1"/>
          </LinearGradientBrush>
        </Border.Background>
      </Border>
      <Grid Margin="32,20,32,0">
        <StackPanel>
          <StackPanel Orientation="Horizontal">
            <TextBlock Text="GTA VI" FontSize="42" FontWeight="Bold" Foreground="#FFFFFF"/>
            <TextBlock Text="  启动器" FontSize="19" Foreground="#FF7A1A" VerticalAlignment="Bottom" Margin="0,0,0,8"/>
          </StackPanel>
          <TextBlock Text="Xbox Series 版兼容层 · larp 引擎 · 全中文" FontSize="12.5" Foreground="#9AA1AD" Margin="2,3,0,0"/>
        </StackPanel>
      </Grid>
      <StackPanel HorizontalAlignment="Right" VerticalAlignment="Top" Margin="0,24,32,0" Orientation="Horizontal">
        <Border Background="#0E1014" BorderBrush="#262A32" BorderThickness="1" CornerRadius="20" Padding="13,6" Margin="0,0,8,0">
          <TextBlock x:Name="txtVer" Text="larp" FontSize="11.5" Foreground="#C6FF3D"/>
        </Border>
        <Border Background="#0E1014" BorderBrush="#262A32" BorderThickness="1" CornerRadius="20" Padding="13,6">
          <TextBlock x:Name="txtGpu" Text="显卡" FontSize="11.5" Foreground="#9AA1AD"/>
        </Border>
      </StackPanel>
    </Grid>

    <!-- 主体 -->
    <Grid Grid.Row="1">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="300"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <!-- 左：预设 -->
      <Border Grid.Column="0" Background="#0C0E12" BorderBrush="#1B1F26" BorderThickness="0,1,1,0">
        <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="0,0,2,0">
        <StackPanel Margin="16,14,14,14">
          <TextBlock Text="预设" Style="{StaticResource Sec}" Margin="2,0,0,8"/>
          <RadioButton x:Name="pr_quality" GroupName="preset" Style="{StaticResource Preset}">
            <StackPanel>
              <TextBlock Text="画质优先" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock x:Name="tg_quality" Text="4K · DLSS 质量 · 2X" FontSize="10.5" Foreground="#8E94A0" Margin="0,2,0,0"/>
            </StackPanel>
          </RadioButton>
          <RadioButton x:Name="pr_fast" GroupName="preset" Style="{StaticResource Preset}">
            <StackPanel>
              <TextBlock Text="高帧优先" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock x:Name="tg_fast" Text="4K · DLSS 平衡 · 3X" FontSize="10.5" Foreground="#8E94A0" Margin="0,2,0,0"/>
            </StackPanel>
          </RadioButton>
          <RadioButton x:Name="pr_mid" GroupName="preset" Style="{StaticResource Preset}">
            <StackPanel>
              <TextBlock Text="中显存均衡" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock x:Name="tg_mid" Text="12 GB · 性能 · 2X" FontSize="10.5" Foreground="#8E94A0" Margin="0,2,0,0"/>
            </StackPanel>
          </RadioButton>
          <RadioButton x:Name="pr_small" GroupName="preset" Style="{StaticResource Preset}">
            <StackPanel>
              <TextBlock Text="小显存弱机" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock x:Name="tg_small" Text="8 GB · Series S" FontSize="10.5" Foreground="#8E94A0" Margin="0,2,0,0"/>
            </StackPanel>
          </RadioButton>
          <RadioButton x:Name="pr_debug" GroupName="preset" Style="{StaticResource Preset}">
            <StackPanel>
              <TextBlock Text="排查模式" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock x:Name="tg_debug" Text="30 fps · 不插帧" FontSize="10.5" Foreground="#8E94A0" Margin="0,2,0,0"/>
            </StackPanel>
          </RadioButton>
          <RadioButton x:Name="pr_custom" GroupName="preset" Style="{StaticResource Preset}">
            <StackPanel>
              <TextBlock Text="自定义" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock x:Name="tg_custom" Text="全部参数自己调" FontSize="10.5" Foreground="#8E94A0" Margin="0,2,0,0"/>
            </StackPanel>
          </RadioButton>

          <Border Background="#121419" BorderBrush="#1F232A" BorderThickness="1" CornerRadius="9" Padding="11,9" Margin="0,10,0,0">
            <StackPanel>
              <TextBlock x:Name="txtNote" Text="" FontSize="10.5" Foreground="#8E94A0" TextWrapping="Wrap" LineHeight="17"/>
              <StackPanel Orientation="Horizontal" Margin="0,9,0,0">
                <Ellipse x:Name="dotDirty" Width="6" Height="6" Fill="#FF7A1A" VerticalAlignment="Center" Margin="0,0,6,0" Visibility="Collapsed"/>
                <TextBlock x:Name="txtDirty" Text="已修改" FontSize="10.5" Foreground="#FF7A1A" Visibility="Collapsed"/>
              </StackPanel>
              <Button x:Name="btnSavePreset" Content="存回这个预设" Margin="0,8,0,0" FontSize="11" Padding="10,6" Visibility="Collapsed"/>
            </StackPanel>
          </Border>

          <Border Background="#0F1116" BorderBrush="#1B1F26" BorderThickness="1" CornerRadius="9" Padding="11,9" Margin="0,10,0,0">
            <StackPanel>
              <TextBlock Text="游戏目录" FontSize="10.5" Foreground="#6E7480"/>
              <TextBlock x:Name="txtGame" Text="" FontSize="10.5" Foreground="#9AA1AD" TextWrapping="Wrap" Margin="0,3,0,6"/>
              <Button x:Name="btnBrowse" Content="更换目录" FontSize="11" Padding="10,6"/>
              <TextBlock Text="引擎目录" FontSize="10.5" Foreground="#6E7480" Margin="0,10,0,0"/>
              <TextBlock x:Name="txtRoot" Text="" FontSize="10.5" Foreground="#9AA1AD" TextWrapping="Wrap" Margin="0,3,0,6"/>
              <Button x:Name="btnRoot" Content="更换引擎目录" FontSize="11" Padding="10,6"/>
            </StackPanel>
          </Border>
        </StackPanel>
        </ScrollViewer>
      </Border>

      <!-- 右：全部参数 -->
      <ScrollViewer Grid.Column="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="24,4,20,10">
        <StackPanel>
          <TextBlock Text="启动" Style="{StaticResource Sec}" Margin="2,6,0,8"/>
          <UniformGrid Columns="3">
            <StackPanel Margin="0,0,12,10"><TextBlock Text="主机模式" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_console" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="帧率上限" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_fps" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="流送预算" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_stream" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="显示模式" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_display" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="全屏刷新率" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_refresh" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="输出分辨率" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_res" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="开场动画" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_intro" Style="{StaticResource Cmb}"/></StackPanel>
          </UniformGrid>

          <TextBlock Text="画面" Style="{StaticResource Sec}"/>
          <UniformGrid Columns="3">
            <StackPanel Margin="0,0,12,10"><TextBlock Text="画面提升" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_upscaler" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="提升模式" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_upMode" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="锐化" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_sharpen" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="插帧" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_fg" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="帧生成器" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_fgType" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="Reflex" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_reflex" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="纹理细节" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_texDetail" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="曝光" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_exposure" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="HDR10" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_hdr" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="第一人称" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_firstPer" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="画质档（写 settings.ini）" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_quality" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="画质说明" Style="{StaticResource Lbl}"/><TextBlock Text="阴影/光照/反射/水面/植被等一起变" FontSize="10.5" Foreground="#6E7480" VerticalAlignment="Center" Height="32"/></StackPanel>
          </UniformGrid>

          <TextBlock Text="输入与界面" Style="{StaticResource Sec}"/>
          <UniformGrid Columns="3">
            <StackPanel Margin="0,0,12,10"><TextBlock Text="控制方式" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_controls" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="按键提示" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_prompts" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="界面语言" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_language" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="插帧解锁（MFG）" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_mfg" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="CPU 可见显存" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_cvv" Style="{StaticResource Cmb}"/></StackPanel>
          </UniformGrid>

          <TextBlock Text="性能与兼容" Style="{StaticResource Sec}"/>
          <UniformGrid Columns="3">
            <StackPanel Margin="0,0,12,10"><TextBlock Text="预载线程" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_preload" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="管线等待" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_waitMs" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="DS 解压线程" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_dsWorkers" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="DS 暂存" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_dsStage" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="内存回收" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_orphans" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,0,10"><TextBlock Text="标题看门狗" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_watchdog" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="显存堆 MiB" Style="{StaticResource Lbl}"/><ComboBox x:Name="cb_heapMb" Style="{StaticResource Cmb}"/></StackPanel>
            <StackPanel Margin="0,0,12,10"><TextBlock Text="应用显存堆" Style="{StaticResource Lbl}"/><Button x:Name="btnHeap" Content="设置（需管理员）" Height="32" FontSize="11"/></StackPanel>
          </UniformGrid>
        </StackPanel>
      </ScrollViewer>
    </Grid>

    <!-- 底部 -->
    <Border Grid.Row="2" Background="#0C0E12" BorderBrush="#1B1F26" BorderThickness="0,1,0,0">
      <Grid Margin="24,14,24,14">
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="330"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>

        <StackPanel VerticalAlignment="Center">
          <TextBlock x:Name="txtStatus" Text="未运行" FontSize="13" Foreground="#D6DAE2"/>
          <TextBlock x:Name="txtSub" Text="" FontSize="10.5" Foreground="#6E7480" Margin="0,3,0,0" TextTrimming="CharacterEllipsis"/>
        </StackPanel>

        <StackPanel Grid.Column="1" VerticalAlignment="Center" Margin="16,0,20,0" x:Name="prgBox" Visibility="Collapsed">
          <Grid>
            <TextBlock x:Name="txtProgLeft" Text="准备缓存" FontSize="10.5" Foreground="#8E94A0"/>
            <TextBlock x:Name="txtProgRight" Text="0%" FontSize="10.5" Foreground="#C6FF3D" HorizontalAlignment="Right"/>
          </Grid>
          <ProgressBar x:Name="prg" Style="{StaticResource Bar}" Maximum="100" Value="0" Margin="0,6,0,4"/>
          <TextBlock x:Name="txtProgSub" Text="" FontSize="10" Foreground="#6E7480" TextTrimming="CharacterEllipsis"/>
        </StackPanel>

        <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
          <Button x:Name="btnLogs" Content="日志" Margin="0,0,8,0"/>
          <Button x:Name="btnKill" Content="结束游戏" Margin="0,0,8,0" IsEnabled="False" ToolTip="关掉窗口后 larp.exe 可能还在跑，用这个结束"/> 
          <Button x:Name="btnPrep" Content="准备缓存" Margin="0,0,8,0" ToolTip="LARP_PRELOAD=1，把之前玩过用到的管线补齐后自己退出"/>
          <Button x:Name="btnPlay" Content="开始游戏" Style="{StaticResource Primary}"/>
        </StackPanel>
      </Grid>
    </Border>
  </Grid>
</Window>
'@

$win = [Windows.Markup.XamlReader]::Parse($xaml)
$script:ui = @{}
foreach ($n in 'txtVer','txtGpu','txtGame','txtRoot','btnBrowse','btnRoot','txtNote','txtDirty','dotDirty','btnSavePreset',
               'txtStatus','txtSub','btnPlay','btnPrep','btnLogs','btnKill','btnHeap','prg','prgBox','txtProgLeft','txtProgRight','txtProgSub','bannerBox') {
    $script:ui[$n] = $win.FindName($n)
}
foreach ($k in $script:fields.Keys) { $script:ui["cb_$k"] = $win.FindName("cb_$k") }
foreach ($p in $script:presets) { $script:ui["pr_$($p.id)"] = $win.FindName("pr_$($p.id)") }

$banner = Join-Path $script:here 'assets\banner.png'
if (Test-Path $banner) {
    $img = New-Object System.Windows.Media.Imaging.BitmapImage
    $img.BeginInit(); $img.UriSource = [Uri]$banner; $img.CacheOption = 'OnLoad'; $img.EndInit()
    $brush = New-Object System.Windows.Media.ImageBrush $img
    $brush.Stretch = 'UniformToFill'
    $script:ui.bannerBox.Background = $brush
}

# ---------------------------------------------------------------- 工具
function Show-Error([string]$msg) {
    [void][System.Windows.MessageBox]::Show($msg, 'GTA VI 启动器', 'OK', 'Warning')
}

function Resolve-Root {
    $cands = @()
    if ($script:cfg.larpRoot) { $cands += [string]$script:cfg.larpRoot }
    $up = Split-Path -Parent $script:here
    $cands += @(
        (Join-Path $script:here 'Larp'),
        (Join-Path $script:here 'larp'),
        (Join-Path $up 'Larp'),
        (Join-Path $up 'larp'),
        (Join-Path $up 'larp-pkg\Larp')
    )
    foreach ($c in $cands) {
        if ($c -and (Test-Path (Join-Path $c 'bin\larp.exe'))) { return (Resolve-Path $c).Path }
    }
    return ''
}

function Get-Root { [string]$script:cfg.larpRoot }

function Get-GameDir {
    $f = Join-Path (Get-Root) 'game-dir.txt'
    if (Test-Path $f) { $d = (Get-Content $f -TotalCount 1).Trim(); if ($d) { return $d } }
    return ''
}
function Get-GameExe {
    $d = Get-GameDir; if (-not $d) { return '' }
    return (Join-Path $d 'game_scarlett_master.exe')
}

function Fill-Combo($cb, $pairs, [string]$value) {
    $cb.Items.Clear()
    foreach ($p in $pairs) {
        $it = New-Object System.Windows.Controls.ComboBoxItem
        $it.Content = $p[1]; $it.Tag = $p[0]
        [void]$cb.Items.Add($it)
    }
    $hit = $null
    foreach ($it in $cb.Items) { if ([string]$it.Tag -eq $value) { $hit = $it; break } }
    if ($null -eq $hit -and $cb.Items.Count) { $hit = $cb.Items[0] }
    $cb.SelectedItem = $hit
}
function Read-Combo($cb) {
    if ($cb.SelectedItem) { return [string]$cb.SelectedItem.Tag }
    return ''
}

function Set-Form($v) {
    foreach ($k in $script:fields.Keys) {
        $cb = $script:ui["cb_$k"]
        if (-not $cb) { continue }
        $val = if ($v.ContainsKey($k)) { [string]$v[$k] } else { $script:fields[$k].def }
        Fill-Combo $cb $script:fields[$k].pairs $val
    }
}
function Read-Form {
    $h = @{}
    foreach ($k in $script:fields.Keys) {
        $cb = $script:ui["cb_$k"]
        if ($cb) { $h[$k] = Read-Combo $cb }
    }
    return $h
}

function Get-PresetById([string]$id) { return ($script:presets | Where-Object id -eq $id | Select-Object -First 1) }
function Get-CurrentPreset { return (Get-PresetById $script:cfg.selected) }

function Mark-Dirty([bool]$on) {
    $script:ui.dotDirty.Visibility = if ($on) { 'Visible' } else { 'Collapsed' }
    $script:ui.txtDirty.Visibility = if ($on) { 'Visible' } else { 'Collapsed' }
    $script:ui.btnSavePreset.Visibility = if ($on) { 'Visible' } else { 'Collapsed' }
}
function Test-Dirty {
    $p = Get-CurrentPreset
    if (-not $p) { return $false }
    $cur = Read-Form
    foreach ($k in $cur.Keys) {
        $old = if ($p.v.ContainsKey($k)) { [string]$p.v[$k] } else { $script:fields[$k].def }
        if ([string]$cur[$k] -ne $old) { return $true }
    }
    return $false
}

function Update-PresetTags {
    foreach ($p in $script:presets) {
        $tb = $win.FindName("tg_$($p.id)")
        if (-not $tb) { continue }
        $v = $p.v
        $res = if ($v.res -eq 'default') { '默认' } else { $v.res }
        $up = switch ($v.upscaler) { 'dlss' { 'DLSS' } 'fsr' { 'FSR' } 'off' { '无提升' } default { $v.upscaler } }
        $md = switch ($v.upMode) { 'quality' { '质量' } 'balanced' { '平衡' } 'performance' { '性能' } 'ultra performance' { '极速' } 'ultra quality' { '极致' } 'native' { '原生' } default { '' } }
        $fg = if ($v.fg -eq 'off') { '不插帧' } else { $v.fg }
        $tb.Text = "$res · $up $md · $fg"
    }
}

# ---------------------------------------------------------------- 显卡 / 缓存
function Get-GpuInfo {
    $o = [ordered]@{ name = '未知显卡'; vram = 0; driver = '' }
    $smi = 'C:\Windows\System32\nvidia-smi.exe'
    if (Test-Path $smi) {
        try {
            $line = & $smi --query-gpu=name,memory.total,driver_version --format=csv,noheader 2>$null | Select-Object -First 1
            if ($line -match '^(.*?),\s*(\d+)\s*MiB,\s*([\d.]+)') {
                $o.name = $Matches[1].Replace('NVIDIA GeForce ', '')
                $o.vram = [int]([double]$Matches[2] / 1024)
                $o.driver = $Matches[3]
            }
        } catch { }
    }
    return $o
}

function Get-CacheStats {
    $cache = Join-Path (Get-Root) 'cache'
    $sh = 0; $pl = 0; $mb = 0
    foreach ($p in 'shaders', 'pipelines') {
        $d = Join-Path $cache $p
        if (Test-Path $d) {
            $f = Get-ChildItem $d -Recurse -File -ErrorAction SilentlyContinue
            if ($p -eq 'shaders') { $sh = @($f).Count } else { $pl = @($f).Count }
            $mb += ((($f | Measure-Object Length -Sum).Sum) / 1MB)
        }
    }
    return [pscustomobject]@{ shaders = $sh; pipelines = $pl; mb = [int]$mb }
}

# ---------------------------------------------------------------- 应用参数
function Write-QualityIni([string]$level, [string]$root) {
    if ($level -eq 'default') { return $null }
    $data = Join-Path $root 'data'
    if (-not (Test-Path $data)) { return 'no-data' }
    $dir = Get-ChildItem $data -Directory -ErrorAction SilentlyContinue |
        Where-Object { Test-Path (Join-Path $_.FullName 'settings.ini') } | Select-Object -First 1
    if (-not $dir) { return 'no-ini' }
    $ini = Join-Path $dir.FullName 'settings.ini'
    $bak = "$ini.bak"
    if (-not (Test-Path $bak)) { Copy-Item $ini $bak -Force }

    $text = [IO.File]::ReadAllText($ini, (New-Object System.Text.UTF8Encoding($false)))
    $lod = switch ($level) { 'low' { '0.5' } 'medium' { '0.75' } 'high' { '1.5' } 'ultra' { '2' } default { '1' } }
    foreach ($k in $script:qualityKeys.Keys) {
        $val = $level
        $text = [regex]::Replace($text, "(?m)^($([regex]::Escape($k))\s*=\s*).*$", "`${1}$val")
    }
    $text = [regex]::Replace($text, '(?m)^(lod_scale\s*=\s*).*$', "`${1}$lod")
    $text = [regex]::Replace($text, '(?m)^(tex_lod_scale_global\s*=\s*).*$', "`${1}$lod")
    [IO.File]::WriteAllText($ini, $text, (New-Object System.Text.UTF8Encoding($false)))
    return $ini
}

function Set-LaunchEnv($v) {
    Get-ChildItem env:LARP_* -ErrorAction SilentlyContinue | ForEach-Object { Remove-Item "env:$($_.Name)" -ErrorAction SilentlyContinue }
    $root = Get-Root
    $env:LARP_CACHE_DIR      = Join-Path $root 'cache'
    $env:LARP_DATA_DIR       = Join-Path $root 'data'
    $env:LARP_DLSS_PATH      = Join-Path $root 'bin\dlss'
    $env:LARP_FSR_PATH       = Join-Path $root 'bin\fsr'
    $env:LARP_SHADER_REPLACE = Join-Path $root 'bin\shader-replace'
    $env:LARP_DS_TRIGGERS    = '1'
    $env:LARP_TRAINER        = '1'

    foreach ($k in $script:fields.Keys) {
        $envName = $script:fields[$k].env
        if (-not $envName) { continue }
        $val = [string]$v[$k]
        if ([string]::IsNullOrEmpty($val) -or $val -eq 'default') { continue }
        Set-Item -Path "env:$envName" -Value $val
    }
    # 控制方式连带按键提示
    if ($v.controls -eq 'mnk' -and (-not $v.prompts -or $v.prompts -eq 'auto')) { $env:LARP_PROMPTS = 'keys' }
}

function Build-Args($v) {
    $exe = Get-GameExe
    $a = @('run', "`"$exe`"", '--execute')
    if ($v.console -eq 'series-s') { $a += @('--console', 'series-s') }
    if ($v.stream -and $v.stream -ne 'default') { $a += @('--stream-budget', $v.stream) }
    $a += '--'
    if ($v.intro -ne '0') { $a += '-skipToIIS' }
    return $a
}

# ---------------------------------------------------------------- 运行
function Set-Busy([bool]$busy) {
    $script:ui.btnPlay.IsEnabled = -not $busy
    $script:ui.btnPrep.IsEnabled = -not $busy
    $script:ui.btnBrowse.IsEnabled = -not $busy
    $script:ui.btnRoot.IsEnabled = -not $busy
    $script:ui.btnHeap.IsEnabled = -not $busy
    $script:ui.btnKill.IsEnabled = $busy
}

function Start-Run([switch]$Prewarm) {
    if ($script:proc) {
        try { $script:proc.Refresh(); if (-not $script:proc.HasExited) { Show-Error '已经在跑了。'; return } } catch { }
    }
    $root = Get-Root
    $exe = Join-Path $root 'bin\larp.exe'
    if (-not (Test-Path $exe)) { Show-Error "找不到 larp.exe：$exe"; return }
    $game = Get-GameExe
    if (-not $game -or -not (Test-Path $game)) { Show-Error '找不到游戏。点「更换目录」指定含 game_scarlett_master.exe 的目录。'; return }

    $v = Read-Form
    $p = Get-CurrentPreset
    if ($p) { foreach ($k in $v.Keys) { $p.v[$k] = $v[$k] } }
    Update-PresetTags
    Save-Cfg

    Set-LaunchEnv $v
    $q = Write-QualityIni $v.quality $root
    if ($Prewarm) { $env:LARP_PRELOAD = '1' } else { Remove-Item env:LARP_PRELOAD -ErrorAction SilentlyContinue }

    $logs = Join-Path $root 'logs'
    New-Item -ItemType Directory -Force -Path $logs | Out-Null
    $kind = if ($Prewarm) { 'preload' } else { 'launcher' }
    $script:logFile = Join-Path $logs ('{0}-{1:yyyyMMdd-HHmmss}.log' -f $kind, (Get-Date))
    Remove-Item "$($script:logFile).err" -ErrorAction SilentlyContinue

    $argv = Build-Args $v
    try {
        $script:proc = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $root `
            -WindowStyle Hidden -RedirectStandardOutput $script:logFile `
            -RedirectStandardError "$($script:logFile).err" -PassThru
    } catch {
        Show-Error "启动失败：$($_.Exception.Message)"
        return
    }

    $script:busyKind = $kind
    Set-Busy $true
    if ($Prewarm) {
        $script:ui.prgBox.Visibility = 'Visible'
        $script:ui.prg.Value = 0
        $script:ui.txtProgLeft.Text = '准备缓存'
        $script:ui.txtStatus.Text = '准备缓存中'
        $script:ui.txtStatus.Foreground = '#C6FF3D'
    } else {
        $script:ui.prgBox.Visibility = 'Collapsed'
        $script:ui.txtStatus.Text = '启动中'
        $script:ui.txtStatus.Foreground = '#D6DAE2'
    }
    $sub = (($argv -join ' ') -replace '"', '')
    if ($q -and $q -notlike 'no-*') { $sub += '   ·   画质档已写入 settings.ini' }
    $script:ui.txtSub.Text = $sub
}

# ---------------------------------------------------------------- 刷新
function Update-Live {
    $script:tick++
    $running = $false
    if ($script:proc) {
        try { $script:proc.Refresh(); $running = -not $script:proc.HasExited } catch { $running = $false }
    }

    if ($running -and $script:busyKind -eq 'preload' -and ($script:tick % 3 -eq 0)) {
        $c = Get-CacheStats
        $ts = [double]$script:cfg.targets.shaders
        $tp = [double]$script:cfg.targets.pipelines
        $known = ($tp -gt 0 -or $ts -gt 0)
        if (-not $known) {
            $script:ui.prg.Visibility = 'Collapsed'
            $script:ui.txtProgLeft.Text = '准备缓存（第一次不显示百分比）'
            $script:ui.txtProgRight.Text = ''
            $script:ui.txtProgSub.Text = "着色器 $('{0:N0}' -f $c.shaders)　管线 $('{0:N0}' -f $c.pipelines)　$($c.mb) MB"
        } else {
            $script:ui.prg.Visibility = 'Visible'
            $ps = if ($ts -gt 0) { [Math]::Min(1.0, [double]$c.shaders / $ts) } else { 0.0 }
            $pp = if ($tp -gt 0) { [Math]::Min(1.0, [double]$c.pipelines / $tp) } else { 0.0 }
            # 预热主要补管线，进度按管线算；没有目标数时退回着色器
            $ratio = if ($tp -gt 0) { $pp } else { $ps }
            $pct = [int][Math]::Round($ratio * 100.0)
            if ($pct -gt 99) { $pct = 99 }
            $script:ui.prg.Value = $pct
            $script:ui.txtProgLeft.Text = '准备缓存'
            $script:ui.txtProgRight.Text = "$pct%"
            $script:ui.txtProgSub.Text = "着色器 $('{0:N0}' -f $c.shaders) / $('{0:N0}' -f [int]$ts)　管线 $('{0:N0}' -f $c.pipelines) / $('{0:N0}' -f [int]$tp)　$($c.mb) MB"
        }
        $script:ui.txtStatus.Text = '准备缓存中 · 跑完会自己退出'
    }

    if ($script:proc -and -not $running) {
        $code = '?'
        try { $code = $script:proc.ExitCode } catch { }
        $script:proc = $null
        Set-Busy $false
        # 从日志里学真实管线总数（larp 收尾会打 made=N），下次预热就能算百分比
        $made = 0
        try {
            if ($script:logFile -and (Test-Path $script:logFile)) {
                foreach ($line in (Get-Content $script:logFile -Tail 120 -ErrorAction SilentlyContinue)) {
                    $clean = ($line -replace "`e\[[0-9;]*m", '')
                    $mm = [regex]::Match($clean, 'made=(\d+)')
                    if ($mm.Success) { $made = [int]$mm.Groups[1].Value }
                }
            }
        } catch { }
        if ($made -gt $script:cfg.targets.pipelines) { $script:cfg.targets.pipelines = $made }
        if ($script:busyKind -eq 'preload') {
            $script:ui.prg.Visibility = 'Visible'
            $script:ui.prg.Value = 100
            $script:ui.txtProgRight.Text = '100%'
            $c = Get-CacheStats
            if ($c.shaders -gt $script:cfg.targets.shaders) { $script:cfg.targets.shaders = $c.shaders }
            if ($c.pipelines -gt $script:cfg.targets.pipelines) { $script:cfg.targets.pipelines = $c.pipelines }
            Save-Cfg
            $script:ui.txtProgSub.Text = "着色器 $('{0:N0}' -f $c.shaders)　管线 $('{0:N0}' -f $c.pipelines)　$($c.mb) MB"
            $script:ui.txtStatus.Text = "准备缓存结束（代码 $code）"
            $script:ui.txtStatus.Foreground = '#C6FF3D'
        } else {
            $script:ui.txtStatus.Text = "已退出（代码 $code）"
            $script:ui.txtStatus.Foreground = '#8E94A0'
            $script:ui.txtSub.Text = "日志：$([IO.Path]::GetFileName($script:logFile))"
        }
        $script:busyKind = ''
    } elseif ($running) {
        # larp 的帧率行写在 stderr（*.log.err），不是 stdout
        $src = if ($script:logFile -and (Test-Path "$($script:logFile).err")) { "$($script:logFile).err" } else { $script:logFile }
        if (-not $src -or -not (Test-Path $src)) { return }
        $tail = Get-Content $src -Tail 60 -Encoding UTF8 -ErrorAction SilentlyContinue
        if (-not $tail) { return }
        $m = $null; $mLine = ''
        foreach ($l in $tail) {
            $clean = ($l -replace "`e\[[0-9;]*m", '')
            $mm = [regex]::Match($clean, '([\d.]+) fps, ([\d.]+) ms/frame')
            if ($mm.Success) { $m = $mm; $mLine = $clean }
        }
        if ($m -and $script:busyKind -eq 'launcher') {
            $d = [regex]::Match($mLine, '(\d+) draws/frame')
            $dText = if ($d.Success) { " · $('{0:N0}' -f [int]$d.Groups[1].Value) draws" } else { '' }
            $script:ui.txtStatus.Text = "运行中 · $($m.Groups[1].Value) fps · $($m.Groups[2].Value) ms$dText"
            $script:ui.txtStatus.Foreground = '#C6FF3D'
        }
        # 窗口关了但进程还活着：Alt+F4 之后就是这样
        try {
            $script:proc.Refresh()
            if ($script:proc.MainWindowHandle -ne 0) { $script:sawWindow = $true }
            elseif ($script:sawWindow) {
                $script:ui.txtStatus.Text = '窗口已关闭 · 进程还在跑，点「结束游戏」'
                $script:ui.txtStatus.Foreground = '#FFB25E'
            }
        } catch { }
    }
}

# ---------------------------------------------------------------- 初始化
# 引擎目录：先认配置，再按常见位置找；都没有就让人选
$script:cfg.larpRoot = Resolve-Root
if (-not $script:cfg.larpRoot) {
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = '选择 Larp 文件夹（里面要有 bin\larp.exe）'
    if ($dlg.ShowDialog() -eq 'OK' -and (Test-Path (Join-Path $dlg.SelectedPath 'bin\larp.exe'))) {
        $script:cfg.larpRoot = (Resolve-Path $dlg.SelectedPath).Path
    } else {
        [void][System.Windows.MessageBox]::Show("没找到 larp 引擎。`n`n先把 larp 的完整包（v1.1.7 windows-nvidia FULL）解压出来，再在启动器里选它的 Larp 文件夹。", 'GTA VI 启动器')
        exit 1
    }
    Save-Cfg
}

Set-Form ((Get-PresetById $script:cfg.selected).v)
Update-PresetTags

function Get-VersionText {
    $f = Join-Path (Get-Root) 'BUILD.txt'
    if (Test-Path $f) {
        $l = (Get-Content $f -TotalCount 1).Trim()
        if ($l -match '(?i)(larp v[\d.]+)') { return $Matches[1] }
    }
    return 'larp'
}

$script:ui.txtVer.Text = (Get-VersionText)
$g = Get-GpuInfo
$script:ui.txtGpu.Text = if ($g.vram -gt 0) { "$($g.name) · $($g.vram) GB · $($g.driver)" } else { $g.name }
$script:ui.txtGame.Text = (Get-GameDir)
$script:ui.txtRoot.Text = (Get-Root)

# 首次：没有目标数就从备份缓存推一个
if ((Test-Path (Join-Path $script:here 'launcher.json')) -eq $false) {
    $bak = Join-Path (Split-Path -Parent (Get-Root)) 'Larp-v1.1.4\cache'
    if (Test-Path $bak) {
        $sh = @(Get-ChildItem (Join-Path $bak 'shaders') -Recurse -File -EA SilentlyContinue).Count
        $pl = @(Get-ChildItem (Join-Path $bak 'pipelines') -Recurse -File -EA SilentlyContinue).Count
        if ($sh -gt 0) { $script:cfg.targets.shaders = $sh }
        if ($pl -gt 0) { $script:cfg.targets.pipelines = $pl }
    }
}

# 事件
foreach ($p in $script:presets) {
    $rb = $script:ui["pr_$($p.id)"]
    $rb.Add_Checked({
        $id = ($this.Name -replace '^pr_', '')
        $script:cfg.selected = $id
        $pp = Get-PresetById $id
        Set-Form $pp.v
        $script:ui.txtNote.Text = $pp.note
        Mark-Dirty $false
        Update-PresetTags
        Save-Cfg
    })
}

foreach ($k in $script:fields.Keys) {
    $cb = $script:ui["cb_$k"]
    if ($cb) { $cb.Add_SelectionChanged({ Mark-Dirty (Test-Dirty) }) }
}

$script:ui.btnSavePreset.Add_Click({
    $id = $script:cfg.selected
    $p = Get-PresetById $id
    $v = Read-Form
    foreach ($k in $v.Keys) { $p.v[$k] = $v[$k] }
    Update-PresetTags
    Mark-Dirty $false
    Save-Cfg
    $script:ui.txtNote.Text = $p.note
})

$script:ui.btnPlay.Add_Click({ Start-Run })
$script:ui.btnPrep.Add_Click({ Start-Run -Prewarm })

$script:ui.btnKill.Add_Click({
    if (-not $script:proc) { return }
    try { $script:proc.Refresh(); if ($script:proc.HasExited) { return } } catch { return }
    $r = [System.Windows.MessageBox]::Show('结束 larp.exe？游戏里没保存的进度会丢。', 'GTA VI 启动器', 'YesNo', 'Question')
    if ($r -ne 'Yes') { return }
    try { Stop-Process -Id $script:proc.Id -Force -ErrorAction Stop } catch { }
    $script:ui.txtStatus.Text = '已结束进程'
    $script:ui.txtStatus.Foreground = '#8E94A0'
})

$script:ui.btnLogs.Add_Click({
    $dir = Join-Path (Get-Root) 'logs'
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    Start-Process explorer.exe $dir
})

$script:ui.btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = '选择含 game_scarlett_master.exe 的目录'
    $dlg.SelectedPath = (Get-GameDir)
    if ($dlg.ShowDialog() -eq 'OK') {
        $exe = Join-Path $dlg.SelectedPath 'game_scarlett_master.exe'
        if (-not (Test-Path $exe)) { Show-Error "这个目录里没有 game_scarlett_master.exe：`n$($dlg.SelectedPath)"; return }
        Set-Content -LiteralPath (Join-Path (Get-Root) 'game-dir.txt') -Value $dlg.SelectedPath -Encoding ASCII
        $script:ui.txtGame.Text = $dlg.SelectedPath
    }
})

$script:ui.btnRoot.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = '选择 Larp 文件夹（里面要有 bin\larp.exe）'
    $dlg.SelectedPath = (Get-Root)
    if ($dlg.ShowDialog() -eq 'OK') {
        if (-not (Test-Path (Join-Path $dlg.SelectedPath 'bin\larp.exe'))) {
            Show-Error "这个目录里没有 bin\larp.exe：`n$($dlg.SelectedPath)"
            return
        }
        $script:cfg.larpRoot = (Resolve-Path $dlg.SelectedPath).Path
        Save-Cfg
        $script:ui.txtRoot.Text = $script:cfg.larpRoot
        $script:ui.txtGame.Text = (Get-GameDir)
        $script:ui.txtVer.Text = (Get-VersionText)
    }
})

$script:ui.btnHeap.Add_Click({
    $v = Read-Form
    $mb = if ($v.console -eq 'series-s') { 1024 } else { [int]$v.heapMb }
    $exe = Join-Path (Get-Root) 'bin\larp.exe'
    if (-not (Test-Path $exe)) { Show-Error '找不到 larp.exe'; return }
    try {
        $p = Start-Process -FilePath $exe -ArgumentList @('nv-profile', '--mb', [string]$mb) -Verb RunAs -Wait -PassThru
        if ($p.ExitCode -eq 0) { $script:ui.txtSub.Text = "显存堆已设为 $mb MiB" }
        else { $script:ui.txtSub.Text = "显存堆返回 $($p.ExitCode)（可能已经设过）" }
    } catch { Show-Error '需要管理员权限，或驱动不支持。' }
})

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromSeconds(1.5)
$timer.Add_Tick({ Update-Live })
$timer.Start()

$win.Add_Closing({
    if ($script:proc) {
        try {
            $script:proc.Refresh()
            if (-not $script:proc.HasExited) {
                $r = [System.Windows.MessageBox]::Show("larp.exe 还在跑（Alt+F4 只关窗口，进程不会自己退）。`n`n要一起结束它吗？", 'GTA VI 启动器', 'YesNo', 'Question')
                if ($r -eq 'Yes') { Stop-Process -Id $script:proc.Id -Force -ErrorAction SilentlyContinue }
            }
        } catch { }
    }
    Save-Cfg
})

# 选中上次的预设
$sel = $script:ui["pr_$($script:cfg.selected)"]
if ($sel) { $sel.IsChecked = $true }
$script:ui.txtNote.Text = (Get-CurrentPreset).note
Mark-Dirty $false

if ($DemoProgress) {
    $script:ui.prgBox.Visibility = 'Visible'
    $script:ui.prg.Value = [double]$DemoProgress
    $script:ui.txtProgRight.Text = "$DemoProgress%"
    $script:ui.txtProgLeft.Text = '准备缓存'
    $script:ui.txtProgSub.Text = '着色器 19,190 / 38,422　管线 74,430 / 76,696　3,715 MB'
    $script:ui.txtStatus.Text = '准备缓存中 · 跑完会自己退出'
    $script:ui.txtStatus.Foreground = '#C6FF3D'
}

if ($AutoRun) {
    $win.Show()
    if ($AutoRun -eq 'prep') { Start-Run -Prewarm } elseif ($AutoRun -eq 'play') { Start-Run }
    $deadline = (Get-Date).AddSeconds([int]$AutoSeconds)
    while ((Get-Date) -lt $deadline) {
        $win.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
        Start-Sleep -Milliseconds 200
    }
}

if ($Shot) {
    $win.Show()
    $win.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle)
    Start-Sleep -Milliseconds 700
    $win.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle)
    $rtb = New-Object System.Windows.Media.Imaging.RenderTargetBitmap ([int]$win.ActualWidth), ([int]$win.ActualHeight), 96, 96, ([System.Windows.Media.PixelFormats]::Pbgra32)
    $rtb.Render($win)
    $enc = New-Object System.Windows.Media.Imaging.PngBitmapEncoder
    $enc.Frames.Add([System.Windows.Media.Imaging.BitmapFrame]::Create($rtb))
    $fs = [IO.File]::Create($Shot); $enc.Save($fs); $fs.Close()
    $win.Close()
    exit 0
}

if ($SelfTest) {
    "fields=$($script:fields.Count) presets=$($script:presets.Count)"
    $v = Read-Form
    Set-LaunchEnv $v
    foreach ($k in $v.Keys) {
        $e = $script:fields[$k].env
        if ($e) {
            $cur = [Environment]::GetEnvironmentVariable($e)
            "  {0,-28} {1,-26} -> {2}" -f $e, $v[$k], $(if ($cur) { $cur } else { '(不设置)' })
        }
    }
    "  args: " + ((Build-Args $v) -join ' ')
    exit 0
}

[void]$win.ShowDialog()
