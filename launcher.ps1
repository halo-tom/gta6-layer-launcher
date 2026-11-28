$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$script:here = Split-Path -Parent $MyInvocation.MyCommand.Path
$script:packed = Test-Path (Join-Path $script:here 'engines\victory\target\release\victory.exe')
if ($script:packed) { $script:repo = Join-Path $script:here 'engines\victory' }
else { $script:repo = 'F:\game\victory-nvidia' }
$script:play = Join-Path $script:repo 'scripts\play-nvidia.ps1'
$script:settingsFile = Join-Path $script:repo 'victory-settings.txt'
$script:cfgDir = Join-Path $env:APPDATA 'VIC-NV'
$script:cfgFile = Join-Path $script:cfgDir 'settings.json'
$script:version = 'v0.4'

# ---------- 设备预设 ----------
$script:presets = @(
    [pscustomobject]@{
        Name='大显存 · 画质'; Note='16 GB+'; Desc='5070 Ti / 9070 XT / 4080｜DLSS 质量 1706×960，插帧关'
        Console='series-x'; ResX='1440'; ResS='720'; Dlss='quality'; Model='k'
        Fg='0'; FgType='auto'; Fps='1000'; Ambient='0.8'; Spec=''; Air='1'; Room='86'; Ready='1'
    }
    [pscustomobject]@{
        Name='原生 1440p'; Note='最清晰'; Desc='16 GB+｜DLAA 不放大，场景就是 2560×1440'
        Console='series-x'; ResX='1440'; ResS='720'; Dlss='dlaa'; Model='k'
        Fg='0'; FgType='auto'; Fps='1000'; Ambient='0.8'; Spec=''; Air='1'; Room='86'; Ready='1'
    }
    [pscustomobject]@{
        Name='中显存 · 均衡'; Note='12 GB'; Desc='4070 / 4070 S｜DLSS 平衡 1484×835 + 插帧 2X'
        Console='series-x'; ResX='1440'; ResS='720'; Dlss='balanced'; Model='k'
        Fg='2'; FgType='auto'; Fps='1000'; Ambient='0.8'; Spec=''; Air='1'; Room='80'; Ready='1'
    }
    [pscustomobject]@{
        Name='小显存 / 弱机'; Note='8 GB 及以下'; Desc='4060 / 3060 Ti / 核显｜720p + 纹理池 64%，插帧关'
        Console='series-x'; ResX='1440'; ResS='720'; Dlss='performance'; Model=''
        Fg='0'; FgType='auto'; Fps='1000'; Ambient='0.5'; Spec=''; Air='1'; Room='64'; Ready='0'
    }
)

$banner = Join-Path $script:here 'assets\banner.png'
if (-not (Test-Path $banner)) { $script:bannerPath = '' } else { $script:bannerPath = $banner }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="VIC-NV 启动器" Width="1500" Height="1100" MinWidth="1200" MinHeight="900"
        WindowStartupLocation="CenterScreen" ResizeMode="CanMinimize"
        Background="#0B0C0F" FontFamily="Microsoft YaHei UI" FontSize="13"
        UseLayoutRounding="True" SnapsToDevicePixels="True">
  <Window.Resources>

    <Style TargetType="Button">
      <Setter Property="Background" Value="#1A1D23"/>
      <Setter Property="Foreground" Value="#D6DAE2"/>
      <Setter Property="BorderBrush" Value="#24272E"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}"
                    BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"
                                Margin="{TemplateBinding Padding}"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#23272F"/>
                <Setter TargetName="bd" Property="BorderBrush" Value="#3A3F49"/>
              </Trigger>
              <Trigger Property="IsPressed" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#12141A"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.5"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ComboBox">
      <Setter Property="Height" Value="28"/>
      <Setter Property="Background" Value="#0B0C0F"/>
      <Setter Property="Foreground" Value="#D6DAE2"/>
      <Setter Property="BorderBrush" Value="#24272E"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ComboBox">
            <Grid>
              <ToggleButton Focusable="False" ClickMode="Press"
                            IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                <ToggleButton.Template>
                  <ControlTemplate TargetType="ToggleButton">
                    <Border Background="#0B0C0F" BorderBrush="#2A2E36" BorderThickness="1" CornerRadius="4">
                      <Path Data="M0,0 L4,4 L8,0" Stroke="#8E94A0" StrokeThickness="1.4"
                            HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,0"/>
                    </Border>
                  </ControlTemplate>
                </ToggleButton.Template>
              </ToggleButton>
              <ContentPresenter Margin="9,0,26,0" VerticalAlignment="Center" IsHitTestVisible="False"
                                Content="{TemplateBinding SelectionBoxItem}"
                                ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"
                                ContentStringFormat="{TemplateBinding SelectionBoxItemStringFormat}"/>
              <Popup AllowsTransparency="True" Placement="Bottom" Focusable="False"
                     IsOpen="{TemplateBinding IsDropDownOpen}">
                <Border Background="#15171C" BorderBrush="#2A2E36" BorderThickness="1" CornerRadius="4"
                        Margin="0,2,0,0" MinWidth="{TemplateBinding ActualWidth}" MaxHeight="240">
                  <ScrollViewer><StackPanel IsItemsHost="True"/></ScrollViewer>
                </Border>
              </Popup>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
      <Setter Property="ItemContainerStyle">
        <Setter.Value>
          <Style TargetType="ComboBoxItem">
            <Setter Property="Padding" Value="9,5"/>
            <Setter Property="Foreground" Value="#D6DAE2"/>
            <Setter Property="Template">
              <Setter.Value>
                <ControlTemplate TargetType="ComboBoxItem">
                  <Border x:Name="bi" Background="Transparent" Padding="{TemplateBinding Padding}">
                    <TextBlock Text="{Binding Text}" Foreground="#D6DAE2"/>
                  </Border>
                  <ControlTemplate.Triggers>
                    <Trigger Property="IsHighlighted" Value="True">
                      <Setter TargetName="bi" Property="Background" Value="#2A1A0C"/>
                    </Trigger>
                  </ControlTemplate.Triggers>
                </ControlTemplate>
              </Setter.Value>
            </Setter>
          </Style>
        </Setter.Value>
      </Setter>
      <Setter Property="ItemTemplate">
        <Setter.Value>
          <DataTemplate>
            <TextBlock Text="{Binding Text}" Foreground="#D6DAE2"/>
          </DataTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Viewbox Stretch="Uniform">
  <Grid Width="1200" Height="880">
    <Grid.RowDefinitions>
      <RowDefinition Height="150"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0">
      <Border x:Name="bannerBox" Background="#101216"/>
      <Grid Margin="30,24,30,0">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
        </Grid.RowDefinitions>
        <StackPanel Grid.Row="0" Orientation="Horizontal">
          <TextBlock Text="VIC-NV" FontSize="46" FontWeight="Bold" Foreground="#FFFFFF">
            <TextBlock.Effect>
              <DropShadowEffect Color="#FF7A1A" BlurRadius="26" ShadowDepth="0" Opacity="0.85"/>
            </TextBlock.Effect>
          </TextBlock>
          <Border Margin="14,10,0,0" VerticalAlignment="Top" Background="#2A1A0C"
                  BorderBrush="#FF7A1A" BorderThickness="1" CornerRadius="3" Padding="7,2">
            <TextBlock x:Name="txtVersion" Text="v0.4" FontSize="11" Foreground="#FFB25E"/>
          </Border>
        </StackPanel>
        <TextBlock Grid.Row="1" Margin="3,2,0,0" FontSize="13" Foreground="#B9BEC8"
                   Text="GTA VI · Xbox Series 移植层 · 便携启动器"/>
        <StackPanel Grid.Row="2" Orientation="Horizontal" Margin="3,14,0,0">
          <Border x:Name="chipGame" Background="#15171C" BorderBrush="#24272E" BorderThickness="1" CornerRadius="11" Padding="11,4" Margin="0,0,8,0">
            <TextBlock x:Name="chipGameText" Text="本体" FontSize="11" Foreground="#8E94A0"/>
          </Border>
          <Border x:Name="chipExe" Background="#15171C" BorderBrush="#24272E" BorderThickness="1" CornerRadius="11" Padding="11,4" Margin="0,0,8,0">
            <TextBlock x:Name="chipExeText" Text="运行时" FontSize="11" Foreground="#8E94A0"/>
          </Border>
          <Border x:Name="chipDlss" Background="#15171C" BorderBrush="#24272E" BorderThickness="1" CornerRadius="11" Padding="11,4" Margin="0,0,8,0">
            <TextBlock x:Name="chipDlssText" Text="DLSS" FontSize="11" Foreground="#8E94A0"/>
          </Border>
          <Border x:Name="chipWarm" Background="#15171C" BorderBrush="#24272E" BorderThickness="1" CornerRadius="11" Padding="11,4">
            <TextBlock x:Name="chipWarmText" Text="管线库" FontSize="11" Foreground="#8E94A0"/>
          </Border>
        </StackPanel>
      </Grid>
      <Border Height="3" VerticalAlignment="Bottom">
        <Border.Background>
          <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
            <GradientStop Color="#00FF7A1A" Offset="0"/>
            <GradientStop Color="#FF7A1A" Offset="0.45"/>
            <GradientStop Color="#C6FF3D" Offset="0.85"/>
            <GradientStop Color="#00C6FF3D" Offset="1"/>
          </LinearGradientBrush>
        </Border.Background>
      </Border>
    </Grid>

    <Grid Grid.Row="1" Margin="26,18,26,0">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="*"/>
        <ColumnDefinition Width="322"/>
      </Grid.ColumnDefinitions>

      <Grid Grid.Column="0" Margin="0,0,18,0">
        <Grid.RowDefinitions>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="*"/>
          <RowDefinition Height="Auto"/>
          <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>

        <StackPanel Grid.Row="0" Orientation="Horizontal" Margin="2,0,0,8">
          <Rectangle Width="3" Height="15" Fill="#FF7A1A" VerticalAlignment="Center"/>
          <TextBlock Text="设备预设" Margin="9,0,0,0" FontSize="14" FontWeight="SemiBold" Foreground="#F2F3F5"/>
          <TextBlock Text="选完可直接开始，下面还能单独改" Margin="10,0,0,0" FontSize="11"
                     Foreground="#6E7480" VerticalAlignment="Center"/>
        </StackPanel>

        <ListBox x:Name="lstPresets" Grid.Row="1" Background="Transparent" BorderThickness="0"
                 ScrollViewer.HorizontalScrollBarVisibility="Disabled" Padding="0">
          <ListBox.ItemContainerStyle>
            <Style TargetType="ListBoxItem">
              <Setter Property="Margin" Value="0,0,0,6"/>
              <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
              <Setter Property="Template">
                <Setter.Value>
                  <ControlTemplate TargetType="ListBoxItem">
                    <Border x:Name="card" Background="#15171C" BorderBrush="#24272E" BorderThickness="1" CornerRadius="7">
                      <Grid>
                        <Grid.ColumnDefinitions>
                          <ColumnDefinition Width="4"/>
                          <ColumnDefinition Width="*"/>
                        </Grid.ColumnDefinitions>
                        <Border x:Name="bar" Grid.Column="0" Background="Transparent" CornerRadius="7,0,0,7"/>
                        <ContentPresenter Grid.Column="1"/>
                      </Grid>
                    </Border>
                    <ControlTemplate.Triggers>
                      <Trigger Property="IsMouseOver" Value="True">
                        <Setter TargetName="card" Property="BorderBrush" Value="#3A3F49"/>
                      </Trigger>
                      <Trigger Property="IsSelected" Value="True">
                        <Setter TargetName="card" Property="BorderBrush" Value="#FF7A1A"/>
                        <Setter TargetName="card" Property="Background" Value="#1B1410"/>
                        <Setter TargetName="bar" Property="Background" Value="#FF7A1A"/>
                      </Trigger>
                    </ControlTemplate.Triggers>
                  </ControlTemplate>
                </Setter.Value>
              </Setter>
            </Style>
          </ListBox.ItemContainerStyle>
          <ListBox.ItemTemplate>
            <DataTemplate>
              <Grid Margin="15,6,15,6">
                <Grid.ColumnDefinitions>
                  <ColumnDefinition Width="*"/>
                  <ColumnDefinition Width="Auto"/>
                </Grid.ColumnDefinitions>
                <StackPanel Grid.Column="0">
                  <TextBlock Text="{Binding Name}" FontSize="14" FontWeight="SemiBold" Foreground="#F2F3F5"/>
                  <TextBlock Text="{Binding Desc}" FontSize="11" Foreground="#8E94A0" Margin="0,3,0,0"/>
                </StackPanel>
                <TextBlock Grid.Column="1" Text="{Binding Note}" FontSize="12" Foreground="#C6FF3D"
                           VerticalAlignment="Center" Margin="12,0,0,0"/>
              </Grid>
            </DataTemplate>
          </ListBox.ItemTemplate>
        </ListBox>

        <Border Grid.Row="2" Margin="0,0,0,10" Background="#12140F" BorderBrush="#2A3A14" BorderThickness="1"
                CornerRadius="7" Padding="14,11">
          <StackPanel>
            <TextBlock FontSize="12" FontWeight="SemiBold" Foreground="#FFB25E"
                       Text="① 先点一次「准备缓存」——这一步比选哪档都重要"/>
            <TextBlock Margin="0,4,0,0" FontSize="11.5" Foreground="#9AA0AA" TextWrapping="Wrap" LineHeight="17"
                       Text="标题总共会创建约 89,000 条管线，没预热时每条都要现编：进新区域会顿 0.2–3 秒（实测 dropped 冲到 2,748 个 draw、单帧 250 ms）。预热一次 20–30 分钟，可中断续跑，之后就不再编译。"/>
            <TextBlock Margin="0,6,0,0" FontSize="12" FontWeight="SemiBold" Foreground="#C6FF3D"
                       Text="② 再按显存选一排预设"/>
            <TextBlock Margin="0,3,0,0" FontSize="11.5" Foreground="#8A8F99" TextWrapping="Wrap" LineHeight="17"
                       Text="16 GB 以上选「大显存」或「原生 1440p」，12 GB 选「中显存」，8 GB 及以下选最后一档。"/>
        </StackPanel>
        </Border>

        <Border Grid.Row="3" Background="#101216" BorderBrush="#24272E" BorderThickness="1"
                CornerRadius="7" Padding="14,12">
          <StackPanel>
            <StackPanel Orientation="Horizontal" Margin="0,0,0,10">
              <Rectangle Width="3" Height="14" Fill="#C6FF3D" VerticalAlignment="Center"/>
              <TextBlock Text="游戏设置" Margin="9,0,0,0" FontSize="13" FontWeight="SemiBold" Foreground="#F2F3F5"/>
              <TextBlock Text="等同于游戏内 F1，改完点开始就生效" FontSize="11" Foreground="#6E7480"
                         Margin="10,1,0,0" VerticalAlignment="Center"/>
            </StackPanel>
            <Grid>
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <StackPanel Grid.Column="0" Margin="0,0,8,0">
                <TextBlock Text="主机档" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbConsole" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="1" Margin="0,0,8,0">
                <TextBlock Text="画面尺寸（DLSS 关时生效）" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbRes" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="2">
                <TextBlock Text="DLSS" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbDlss" Height="28"/>
              </StackPanel>
            </Grid>
            <Grid Margin="0,9,0,0">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <StackPanel Grid.Column="0" Margin="0,0,8,0">
                <TextBlock Text="插帧倍率" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbFg" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="1" Margin="0,0,8,0">
                <TextBlock Text="插帧类型" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbFgType" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="2">
                <TextBlock Text="帧率上限" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbFps" Height="28"/>
              </StackPanel>
            </Grid>
            <Grid Margin="0,9,0,0">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <StackPanel Grid.Column="0" Margin="0,0,8,0">
                <TextBlock Text="环境光" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbAmbient" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="1" Margin="0,0,8,0">
                <TextBlock Text="反射补光" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbSpec" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="2" Margin="0,0,8,0">
                <TextBlock Text="雾上限" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbAir" Height="28"/>
              </StackPanel>
              <StackPanel Grid.Column="3">
                <TextBlock Text="DLSS 模型" FontSize="11" Foreground="#8E94A0" Margin="2,0,0,4"/>
                <ComboBox x:Name="cmbModel" Height="28"/>
              </StackPanel>
            </Grid>
          </StackPanel>
        </Border>
      </Grid>

      <Border Grid.Column="1" Background="#101216" BorderBrush="#24272E" BorderThickness="1"
              CornerRadius="7" Padding="16,14">
        <StackPanel>
          <StackPanel Orientation="Horizontal">
            <Rectangle Width="3" Height="15" Fill="#C6FF3D" VerticalAlignment="Center"/>
            <TextBlock Text="运行状态" Margin="9,0,0,0" FontSize="14" FontWeight="SemiBold" Foreground="#F2F3F5"/>
          </StackPanel>

          <TextBlock Text="游戏目录" FontSize="11" Foreground="#8E94A0" Margin="0,14,0,5"/>
          <Grid>
            <Grid.ColumnDefinitions>
              <ColumnDefinition Width="*"/>
              <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <TextBox x:Name="txtGame" Grid.Column="0" Height="30" Padding="8,0" FontSize="12"
                     VerticalContentAlignment="Center" Background="#0B0C0F" Foreground="#D6DAE2"
                     BorderBrush="#24272E" CaretBrush="#FF7A1A"/>
            <Button x:Name="btnBrowse" Grid.Column="1" Content="…" Width="34" Height="30" Margin="6,0,0,0"
                    Background="#1A1D23" Foreground="#D6DAE2" BorderBrush="#24272E"/>
          </Grid>

          <Border Height="1" Background="#1E2128" Margin="0,14,0,12"/>

          <Grid Margin="0,0,0,8">
            <Grid.ColumnDefinitions><ColumnDefinition Width="76"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <TextBlock Text="运行时" Grid.Column="0" FontSize="12" Foreground="#8E94A0"/>
            <TextBlock x:Name="valEngine" Grid.Column="1" FontSize="12" Foreground="#D6DAE2" TextWrapping="Wrap"/>
          </Grid>
          <Grid Margin="0,0,0,8">
            <Grid.ColumnDefinitions><ColumnDefinition Width="76"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <TextBlock Text="管线库" Grid.Column="0" FontSize="12" Foreground="#8E94A0"/>
            <TextBlock x:Name="valWarm" Grid.Column="1" FontSize="12" Foreground="#D6DAE2"/>
          </Grid>
          <Grid Margin="0,0,0,8">
            <Grid.ColumnDefinitions><ColumnDefinition Width="76"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <TextBlock Text="DLSS" Grid.Column="0" FontSize="12" Foreground="#8E94A0"/>
            <TextBlock x:Name="valDlss" Grid.Column="1" FontSize="12" Foreground="#D6DAE2"/>
          </Grid>
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="76"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
            <TextBlock Text="预计" Grid.Column="0" FontSize="12" Foreground="#8E94A0"/>
            <TextBlock x:Name="valExpect" Grid.Column="1" FontSize="12" Foreground="#C6FF3D" TextWrapping="Wrap"/>
          </Grid>

          <Border Height="1" Background="#1E2128" Margin="0,13,0,12"/>
          <Button x:Name="btnPrep" Content="准备缓存（管线预热）" Height="34" FontSize="12"
                  Background="#1A1D23" Foreground="#D6DAE2" BorderBrush="#24272E"/>
          <Button x:Name="btnDlss" Content="下载 DLSS 文件" Height="34" FontSize="12" Margin="0,8,0,0"
                  Background="#1A1D23" Foreground="#D6DAE2" BorderBrush="#24272E"/>
          <Button x:Name="btnFsr" Content="下载 FSR 3（RTX 20/30、AMD 用）" Height="34" FontSize="12" Margin="0,8,0,0"
                  Background="#1A1D23" Foreground="#D6DAE2" BorderBrush="#24272E"/>
          <Button x:Name="btnLogs" Content="打开日志目录" Height="34" FontSize="12" Margin="0,8,0,0"
                  Background="#1A1D23" Foreground="#D6DAE2" BorderBrush="#24272E"/>

          <Border x:Name="taskBox" Margin="0,16,0,0" Visibility="Collapsed">
            <StackPanel>
              <TextBlock x:Name="txtTask" FontSize="12" FontWeight="SemiBold" Foreground="#FFB25E" Text="准备缓存"/>
              <ProgressBar x:Name="prgTask" Height="7" Margin="0,7,0,0" Minimum="0" Maximum="100"
                           Background="#1A1D23" BorderBrush="#24272E" BorderThickness="1"
                           Foreground="#FF7A1A"/>
              <TextBlock x:Name="txtTaskDetail" FontSize="11" Foreground="#8E94A0" Margin="0,6,0,0"
                         TextWrapping="Wrap" Text=""/>
            </StackPanel>
          </Border>

          <TextBlock Text="游戏内 F1 仍可临时改；F3 看帧数。" FontSize="11" Foreground="#6E7480"
                     TextWrapping="Wrap" LineHeight="17" Margin="0,12,0,0"/>
        </StackPanel>
      </Border>
    </Grid>

    <Border Grid.Row="2" Background="#0E1014" BorderBrush="#1B1E24" BorderThickness="0,1,0,0" Padding="26,13,26,13">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <TextBlock x:Name="txtStatus" Grid.Column="0" VerticalAlignment="Center" FontSize="12"
                   Foreground="#8E94A0" TextTrimming="CharacterEllipsis" Text="选一套预设，点开始游戏。"/>
        <Button x:Name="btnPlay" Grid.Column="1" Content="开始游戏" Height="42" Width="190"
                FontSize="15" FontWeight="SemiBold" Foreground="#12100C" BorderThickness="0">
          <Button.Background>
            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
              <GradientStop Color="#FFB25E" Offset="0"/>
              <GradientStop Color="#FF7A1A" Offset="1"/>
            </LinearGradientBrush>
          </Button.Background>
        </Button>
      </Grid>
    </Border>
  </Grid>
  </Viewbox>
</Window>
'@

$win = [Windows.Markup.XamlReader]::Parse($xaml)
foreach ($n in 'txtVersion','txtGame','btnBrowse','lstPresets','cmbConsole','cmbRes','cmbDlss','cmbFg','cmbFgType',
               'cmbFps','cmbAmbient','cmbSpec','cmbAir','cmbModel','btnPlay','btnPrep','btnDlss','btnFsr','btnLogs','taskBox','txtTask','prgTask','txtTaskDetail',
               'txtStatus','valEngine','valWarm','valDlss','valExpect',
               'chipGame','chipGameText','chipExe','chipExeText','chipDlss','chipDlssText','chipWarm','chipWarmText',
               'bannerBox') {
    Set-Variable -Name $n -Scope Script -Value $win.FindName($n)
}

if ($script:bannerPath) {
    $img = New-Object System.Windows.Media.Imaging.BitmapImage
    $img.BeginInit(); $img.UriSource = [Uri]$script:bannerPath; $img.CacheOption = 'OnLoad'; $img.EndInit()
    $brush = New-Object System.Windows.Media.ImageBrush $img
    $brush.Stretch = 'UniformToFill'
    $bannerBox.Background = $brush
}
$txtVersion.Text = $script:version

# ---------- 下拉项 ----------
function New-Items($pairs) {
    $list = New-Object System.Collections.ArrayList
    foreach ($p in $pairs) {
        [void]$list.Add([pscustomobject]@{ Text=$p[0]; Tag=$p[1] })
    }
    return $list
}

$script:consoleItems = New-Items @(@('Series X（完整画质）','series-x'), @('Series S（更快）','series-s'))
$script:resXItems    = New-Items @(@('2560×1440','1440'), @('1080p → 1440p','1080to1440'), @('4K 3840×2160','4k'))
$script:resSItems    = New-Object System.Collections.ArrayList
[void]$script:resSItems.Add([pscustomobject]@{ Text='1280×720（游戏原生）'; Tag='720' })
$script:dlssItems    = New-Items @(@('质量（最清晰）','quality'), @('平衡','balanced'), @('性能','performance'), @('DLAA（原生）','dlaa'), @('关','off'))
$script:fgItems      = New-Items @(@('关','0'), @('2X','2'), @('3X','3'), @('4X','4'), @('6X','6'))
$script:fgTypeItems  = New-Items @(@('自动','auto'), @('DLSS 插帧','dlss'), @('FSR 3（老卡）','fsr'))
$script:fpsItems     = New-Items @(@('不限','1000'), @('120','120'), @('60','60'), @('30（游戏原生）','30'))
$script:ambientItems = New-Items @(@('0.8（默认）','0.8'), @('0.5（更暗更实）','0.5'), @('1','1'), @('关（可能全黑）',''))
$script:specItems    = New-Items @(@('关（无地面白光）',''), @('开（反射补天光）','1'))
$script:airItems     = New-Items @(@('1（压黄雾）','1'), @('1.5（默认）','1.5'), @('2','2'), @('不限制（最黄）',''))

foreach ($pair in @(
    @($cmbConsole,$script:consoleItems), @($cmbRes,$script:resXItems), @($cmbDlss,$script:dlssItems),
    @($cmbFg,$script:fgItems), @($cmbFgType,$script:fgTypeItems), @($cmbFps,$script:fpsItems),
    @($cmbAmbient,$script:ambientItems), @($cmbSpec,$script:specItems), @($cmbAir,$script:airItems),
    @($cmbModel,$(New-Items @(@('默认',''), @('K（推荐）','k'), @('M','m'), @('J','j'))))
)) {
    $cb = $pair[0]
    $cb.DisplayMemberPath = 'Text'
    $cb.ItemsSource = $pair[1]
    $cb.SelectedIndex = 0
}

# ---------- 通用 ----------
function Show-Error([string]$msg) {
    [System.Windows.MessageBox]::Show($msg, 'VIC-NV 启动器', 'OK', 'Warning') | Out-Null
}
function Select-Tag($combo, [string]$tag) {
    for ($i = 0; $i -lt $combo.Items.Count; $i++) {
        if ([string]$combo.Items[$i].Tag -eq $tag) { $combo.SelectedIndex = $i; return }
    }
    $combo.SelectedIndex = 0
}
function Get-Tag($combo) { return [string]$combo.SelectedItem.Tag }

function Get-GameExe([string]$dir) {
    if (-not $dir -or -not (Test-Path $dir)) { return $null }
    $direct = Join-Path $dir 'game_scarlett_master.exe'
    if (Test-Path $direct) { return $direct }
    $hit = Get-ChildItem -Path $dir -Filter 'game_scarlett_master.exe' -File -Recurse -Depth 2 -ErrorAction SilentlyContinue |
           Select-Object -First 1
    if ($hit) { return $hit.FullName }
    return $null
}
function Get-Engine { Join-Path $script:repo 'target\release\victory.exe' }
function Test-Dlss {
    foreach ($p in @(
        (Join-Path $script:repo 'nvidia-sdk\Streamline\bin\x64\sl.interposer.dll'),
        (Join-Path $script:here 'nvidia-sdk\Streamline\bin\x64\sl.interposer.dll'),
        (Join-Path $env:LOCALAPPDATA 'victory\nvidia-sdk\Streamline\bin\x64\sl.interposer.dll')
    )) {
        if (Test-Path $p) { return $true }
    }
    return $false
}

function Test-Fsr {
    foreach ($p in @(
        (Join-Path $script:repo 'amd-sdk\FidelityFX\bin\amd_fidelityfx_framegeneration_dx12.dll'),
        (Join-Path $script:repo 'amd-sdk\FidelityFX\bin\amd_fidelityfx_loader_dx12.dll')
    )) {
        if (Test-Path $p) { return $true }
    }
    return $false
}

function Get-GpuName {
    try {
        $vc = Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue |
              Sort-Object -Property AdapterRAM -Descending | Select-Object -First 1
        if ($vc) { return $vc.Name }
    } catch { }
    return ''
}

function Get-FgCapability([string]$gpu) {
    if ($gpu -match 'RTX\s*50') { return 'DLSS 插帧（最高 6X）' }
    if ($gpu -match 'RTX\s*40') { return 'DLSS 插帧（2X）' }
    if ($gpu -match 'RTX\s*(20|30)') { return 'FSR 3 插帧（2X，需下载 FSR）' }
    if ($gpu -match 'GeForce') { return 'FSR 3 插帧（可能不支持）' }
    return 'FSR 3 插帧（2X，需下载 FSR）'
}
function Get-WarmCount {
    $p = Join-Path $env:LOCALAPPDATA 'victory\cache\pipelines\warm-done.txt'
    if (Test-Path $p) { return (Get-Content $p -ErrorAction SilentlyContinue | Measure-Object).Count }
    return 0
}

function Set-Chip($border, $text, [bool]$ok, [string]$label) {
    if ($ok) {
        $border.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(26,38,22))
        $border.BorderBrush = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(90,130,60))
        $text.Foreground = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(198,255,61))
        $text.Text = "$label · 就绪"
    } else {
        $border.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(36,22,16))
        $border.BorderBrush = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(120,60,30))
        $text.Foreground = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(255,178,94))
        $text.Text = "$label · 缺失"
    }
}

function Update-State {
    $game = $txtGame.Text.Trim()
    $gameExe = Get-GameExe $game
    $engine = Get-Engine
    $hasDlss = Test-Dlss
    $warm = Get-WarmCount

    Set-Chip $chipGame $chipGameText ([bool]$gameExe) '本体'
    Set-Chip $chipExe $chipExeText (Test-Path $engine) '运行时'
    Set-Chip $chipDlss $chipDlssText $hasDlss 'DLSS'
    Set-Chip $chipWarm $chipWarmText ($warm -gt 0) '管线库'

    $valEngine.Text = if (Test-Path $engine) { (Split-Path $engine -Leaf) } else { '缺失' }
    $valWarm.Text = if ($warm -gt 0) { ('{0:N0} 条已预热' -f $warm) } else { '未预热' }
    $valDlss.Text = if ($hasDlss) { '已就位' } else { '未下载' }

    $fg = Get-Tag $cmbFg
    $dlss = Get-Tag $cmbDlss
    if (-not $hasDlss) { $valExpect.Text = '需先下载 DLSS / FSR' }
    elseif ($dlss -eq 'off') { $valExpect.Text = '无插帧（DLSS 关）' }
    elseif ($fg -eq '0') { $valExpect.Text = '可开插帧（F1 里切）' }
    else { $valExpect.Text = $fg + 'X · ' + (Get-FgCapability (Get-GpuName)) }
}

function Apply-Preset($p) {
    Select-Tag $cmbConsole $p.Console
    Update-ResItems
    if ($p.Console -eq 'series-x') { Select-Tag $cmbRes $p.ResX } else { Select-Tag $cmbRes $p.ResS }
    Select-Tag $cmbDlss $p.Dlss
    Select-Tag $cmbModel $p.Model
    Select-Tag $cmbFg $p.Fg
    Select-Tag $cmbFgType $p.FgType
    Select-Tag $cmbFps $p.Fps
    Select-Tag $cmbAmbient $p.Ambient
    Select-Tag $cmbSpec $p.Spec
    Select-Tag $cmbAir $p.Air
    $script:presetRoom = $p.Room
    $script:presetReady = $p.Ready
}

function Update-ResItems {
    $isS = ((Get-Tag $cmbConsole) -eq 'series-s')
    if ($isS) {
        $cmbRes.ItemsSource = $script:resSItems
    } else {
        $cmbRes.ItemsSource = $script:resXItems
    }
}

function Read-Settings {
    @{
        game    = $txtGame.Text
        preset  = $lstPresets.SelectedIndex
        console = Get-Tag $cmbConsole
        res     = Get-Tag $cmbRes
        dlss    = Get-Tag $cmbDlss
        fg      = Get-Tag $cmbFg
        fgtype  = Get-Tag $cmbFgType
        fps     = Get-Tag $cmbFps
        ambient = Get-Tag $cmbAmbient
        spec    = Get-Tag $cmbSpec
        air     = Get-Tag $cmbAir
        model   = Get-Tag $cmbModel
    }
}
function Save-Cfg {
    New-Item -ItemType Directory -Force $script:cfgDir | Out-Null
    (Read-Settings) | ConvertTo-Json | Set-Content -Path $script:cfgFile -Encoding UTF8
}
function Load-Cfg {
    if (-not (Test-Path $script:cfgFile)) { return $false }
    try {
        $c = Get-Content $script:cfgFile -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($c.game) { $txtGame.Text = $c.game }
        if ($null -ne $c.preset) { $lstPresets.SelectedIndex = [int]$c.preset }
        Select-Tag $cmbConsole ([string]$c.console)
        Update-ResItems
        Select-Tag $cmbRes ([string]$c.res)
        Select-Tag $cmbDlss ([string]$c.dlss)
        Select-Tag $cmbFg ([string]$c.fg)
        Select-Tag $cmbFgType ([string]$c.fgtype)
        Select-Tag $cmbFps ([string]$c.fps)
        Select-Tag $cmbAmbient ([string]$c.ambient)
        Select-Tag $cmbSpec ([string]$c.spec)
        Select-Tag $cmbAir ([string]$c.air)
        Select-Tag $cmbModel ([string]$c.model)
        return $true
    } catch { return $false }
}

function Write-VictorySettings {
    $s = Read-Settings
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('VICTORY_DSTORAGE_IO = overlapped')
    $lines.Add('VICTORY_MENU_CONSOLE = ' + $s.console)
    if ($s.console -ne 'series-s') { $lines.Add('VICTORY_MENU_RES = ' + $s.res) }
    $lines.Add('VICTORY_MENU_DLSS = ' + $s.dlss)
    $lines.Add('VICTORY_MENU_FRAMEGEN = ' + $s.fg)
    $lines.Add('VICTORY_MENU_FG_TYPE = ' + $s.fgtype)
    $lines.Add('VICTORY_MENU_FPS = ' + $s.fps)
    $lines.Add('VICTORY_DLSS_PRESET = ' + $s.model)
    $lines.Add('VICTORY_AMBIENT = ' + $s.ambient)
    $lines.Add('VICTORY_AMBIENT_SPECULAR = ' + $s.spec)
    $lines.Add('VICTORY_AMBIENT_AIR = ' + $s.air)
    $lines.Add('VICTORY_AMBIENT_SHADE = 1.6,0.8')
    $room = if ($script:presetRoom) { $script:presetRoom } else { '86' }
    $lines.Add('VICTORY_TEXTURE_ROOM_PERCENT = ' + $room)
    Set-Content -Path $script:settingsFile -Value $lines -Encoding ASCII
}

# ---------- 事件 ----------
$lstPresets.ItemsSource = $script:presets
$lstPresets.SelectedIndex = 0
$txtGame.Text = 'F:\game\GTA6.Xbox.v1.0.2.1-CYBERLEEK'

$script:loading = $true
$null = Load-Cfg
if ($lstPresets.SelectedIndex -lt 0) { $lstPresets.SelectedIndex = 0 }
Apply-Preset $script:presets[$lstPresets.SelectedIndex]
$script:loading = $false
Update-State
Save-Cfg

$lstPresets.Add_SelectionChanged({
    if ($script:loading) { return }
    $script:loading = $true
    if ($lstPresets.SelectedIndex -ge 0) { Apply-Preset $script:presets[$lstPresets.SelectedIndex] }
    $script:loading = $false
    Save-Cfg; Update-State
})

$cmbConsole.Add_SelectionChanged({
    if ($script:loading) { return }
    $old = Get-Tag $cmbRes
    Update-ResItems
    if ($script:loading) { return }
    Select-Tag $cmbRes $old
    Save-Cfg; Update-State
})

foreach ($cb in @($cmbRes,$cmbDlss,$cmbFg,$cmbFgType,$cmbFps,$cmbAmbient,$cmbSpec,$cmbAir,$cmbModel)) {
    $cb.Add_SelectionChanged({ if (-not $script:loading) { Save-Cfg; Update-State } })
}
$txtGame.Add_TextChanged({ try { Save-Cfg } catch { }; try { Update-State } catch { } })

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = '选游戏目录（里面应该有 game_scarlett_master.exe）'
    if ($dlg.ShowDialog() -eq 'OK') { $txtGame.Text = $dlg.SelectedPath }
})

$btnLogs.Add_Click({
    $dir = Join-Path $env:LOCALAPPDATA 'victory\logs'
    if (-not (Test-Path $dir)) { Show-Error '还没有日志目录，先启动一次游戏。'; return }
    Start-Process explorer.exe $dir
})

$btnDlss.Add_Click({
    if (Test-Dlss) {
        [System.Windows.MessageBox]::Show("DLSS 文件已经在了：`n$(Join-Path $script:repo 'nvidia-sdk\Streamline\bin\x64')", 'VIC-NV 启动器', 'OK', 'Information') | Out-Null
        return
    }
    $cmd = Join-Path $script:repo 'Get-NVIDIA-DLSS.cmd'
    if (-not (Test-Path $cmd)) { Show-Error "找不到 Get-NVIDIA-DLSS.cmd：`n$($script:repo)"; return }
    Start-Process cmd.exe -ArgumentList ('/c ""{0}""' -f $cmd) -WorkingDirectory $script:repo
    $script:taskTarget = Join-Path $script:repo 'nvidia-sdk'
    Start-TaskBox 'dlss' '下载 DLSS 文件（约 70 MB）' '正在下载…'
    $prgTask.IsIndeterminate = $true
    $txtStatus.Text = '正在下载 NVIDIA 的 DLSS 文件。'
})

$btnFsr.Add_Click({
    if (Test-Fsr) {
        [System.Windows.MessageBox]::Show("FSR 3 文件已经在了：`n$(Join-Path $script:repo 'amd-sdk\FidelityFX\bin')", 'VIC-NV 启动器', 'OK', 'Information') | Out-Null
        return
    }
    $cmd = Join-Path $script:repo 'Get-AMD-FSR.cmd'
    if (-not (Test-Path $cmd)) { Show-Error "找不到 Get-AMD-FSR.cmd：`n$($script:repo)"; return }
    Start-Process cmd.exe -ArgumentList ('/c ""{0}""' -f $cmd) -WorkingDirectory $script:repo
    $script:taskTarget = Join-Path $script:repo 'amd-sdk'
    Start-TaskBox 'fsr' '下载 FSR 3 文件（约 30 MB）' '正在下载…'
    $prgTask.IsIndeterminate = $true
    $txtStatus.Text = '正在下载 AMD 的 FSR 3 文件。'
})

$script:taskKind = ''
$script:taskProc = $null
$script:taskLog = ''
$script:taskTarget = ''

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(800)
$timer.Add_Tick({
    if (-not $script:taskKind) { return }
    try {
        if ($script:taskKind -eq 'preload') {
            if (Test-Path $script:taskLog) {
                $line = Get-Content $script:taskLog -Tail 200 -ErrorAction SilentlyContinue |
                        Where-Object { $_ -match '(\d+)\s+of\s+(\d+)' } | Select-Object -Last 1
                if ($line -and $line -match '(\d+)\s+of\s+(\d+)') {
                    $done = [int]$Matches[1]; $all = [int]$Matches[2]
                    $prgTask.Maximum = $all
                    $prgTask.Value = $done
                    $txtTaskDetail.Text = ('{0:N0} / {1:N0} 条管线（{2:N0}%）' -f $done, $all, (100 * $done / $all))
                }
            }
            if (-not (Get-Process -Id $script:taskProc.Id -ErrorAction SilentlyContinue)) {
                $prgTask.Maximum = 100; $prgTask.Value = 100
                $txtTaskDetail.Text = '完成。之后进游戏不会再现编管线。'
                $txtStatus.Text = '管线预热完成：' + ('{0:N0} 条' -f $prgTask.Maximum) + '。'
                $script:taskKind = ''
                Update-State
            }
        } else {
            $ok = switch ($script:taskKind) {
                'dlss' { Test-Dlss }
                'fsr'  { Test-Fsr }
                default { $false }
            }
            if ($ok) {
                $prgTask.IsIndeterminate = $false
                $prgTask.Maximum = 100; $prgTask.Value = 100
                $txtTaskDetail.Text = '完成。'
                $txtStatus.Text = '下载完成。'
                $script:taskKind = ''
                Update-State
            } elseif ($script:taskTarget -and (Test-Path $script:taskTarget)) {
                $mb = [math]::Round((Get-ChildItem $script:taskTarget -Recurse -File -ErrorAction SilentlyContinue |
                      Measure-Object Length -Sum).Sum / 1MB, 1)
                $txtTaskDetail.Text = ('已下载 {0:N1} MB' -f $mb)
            }
        }
    } catch { }
})
$timer.Start()

function Start-TaskBox([string]$kind, [string]$title, [string]$detail) {
    $script:taskKind = $kind
    $taskBox.Visibility = 'Visible'
    $txtTask.Text = $title
    $prgTask.IsIndeterminate = $false
    $prgTask.Maximum = 100
    $prgTask.Value = 0
    $txtTaskDetail.Text = $detail
}

$btnPrep.Add_Click({
    $game = $txtGame.Text.Trim()
    if (-not (Get-GameExe $game)) { Show-Error '先选一个有效的游戏目录。'; return }
    $engine = Get-Engine
    if (-not (Test-Path $engine)) { Show-Error "找不到运行时：`n$engine"; return }
    $ok = [System.Windows.MessageBox]::Show(
        "会把标题的 88,000 多条管线全部预建好（约 20-30 分钟，可随时关掉，下次接着跑）。`n`n现在开始吗？",
        'VIC-NV 启动器', 'YesNo', 'Question')
    if ($ok -ne 'Yes') { return }
    $log = Join-Path $env:TEMP 'vicnv-preload.log'
    if (Test-Path $log) { Remove-Item $log -Force -ErrorAction SilentlyContinue }
    $script:taskLog = $log
    $script:taskProc = Start-Process $engine -ArgumentList @('preload', $game) -PassThru `
        -RedirectStandardOutput $log -RedirectStandardError (Join-Path $env:TEMP 'vicnv-preload.err') `
        -WindowStyle Hidden
    Start-TaskBox 'preload' '准备缓存：正在编译管线' '启动中…'
    $txtStatus.Text = '正在预热管线，进度见右上。期间不要启动游戏。'
})

$btnPlay.Add_Click({
    try {
        $game = $txtGame.Text.Trim()
        if (-not (Get-GameExe $game)) { Show-Error '这个目录里没找到 game_scarlett_master.exe。'; return }
        $engine = Get-Engine
        if (-not (Test-Path $engine)) { Show-Error "找不到运行时：`n$engine"; return }
        if (-not (Test-Path $script:play)) { Show-Error "找不到启动脚本：`n$($script:play)"; return }

        $s = Read-Settings
        if ($s.dlss -ne 'off' -and -not (Test-Dlss)) {
            $yes = [System.Windows.MessageBox]::Show(
                "这档要 NVIDIA 的 DLSS 文件，现在还没有。`n`n要现在下载吗？（约 70 MB）`n`n不下载就把 DLSS 设成「关」。",
                'VIC-NV 启动器', 'YesNo', 'Question')
            if ($yes -eq 'Yes') { $btnDlss.RaiseEvent((New-Object System.Windows.RoutedEventArgs ([System.Windows.Controls.Button]::ClickEvent))) }
            return
        }

        Write-VictorySettings
        $consoleArg = if ($s.console -eq 'series-s') { 'series-s' } else { 'series-x' }
        $extra = ''
        if ($script:presetReady -eq '1') { $extra = ' -FrameGenReady' }
        $arg = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -Exe "{1}" -Dlss {2}{3}' -f $script:play, $game, $s.dlss, $extra
        Start-Process powershell.exe -ArgumentList $arg -WorkingDirectory $script:repo
        $txtStatus.Text = ('已启动：{0} / {1} / DLSS {2}。游戏内 F1 仍可改。' -f $consoleArg, $s.res, $s.dlss)
    } catch {
        Show-Error ('启动失败：' + $_.Exception.Message)
    }
})

Save-Cfg
[void]$win.ShowDialog()
