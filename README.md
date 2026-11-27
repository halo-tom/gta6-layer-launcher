# GTA VI 层启动器

一个 Windows 小工具，用来启动社区的 Xbox Series 兼容层（ScarlettPort / cool_fox），运行你自己构建的运行时和你自己合法拥有的转储。

它**不含、不下载、不破解**任何游戏内容。

做这个的原因不是"双击启动"——而是把实测过的参数固化成预设，跳过那些踩过的坑。

## 能做什么

- 选择游戏目录（自动寻找 `game_scarlett_master.exe`）
- 启动两种运行时：
  - **ScarlettPort**（`scarlett.exe`）——本次实测里跑得最远的公开树
  - **cool_fox**（`victory.exe`）——最早把画面渲对的老树
- 三个预设，每个都带本机实测数字（RTX 5070 Ti 16 GB / Core Ultra 7 265K / 31.5 GB / Windows 11）：

| 预设 | 引擎 | 档位 | 渲染 | 实测 |
|---|---|---|---|---|
| 清晰 4K | ScarlettPort | series-x | 1080p，由标题升到 4K | **15.8 fps / 63 ms** |
| 流畅 1080p | ScarlettPort | series-s | 720p，升到 1080p | **20.4 fps / 49 ms**（248 个世界样本） |
| 旧引擎 | cool_fox | series-s | 720p | **9.1 fps / 110 ms** |

- **准备缓存**：在独立窗口里跑运行时自带的、可中断续跑的缓存构建（`scarlett shaders`，然后 `scarlett warm`）
- **逐帧日志**：勾选后运行时写出 `frames.csv`，方便事后测量而不是凭感觉
- 记住目录、引擎和预设：`%APPDATA%\GTA6LayerLauncher\config.json`

## 不做什么

- 不提供游戏文件、密钥、转储或下载链接
- 不打包、不下载引擎二进制（用你自己构建的）
- 不修改游戏的存档和画质设置

## 运行要求

- Windows 10/11 x64
- PowerShell 5.1（系统自带，无需安装任何模块）
- 你已经构建好的运行时 + 你自己的游戏副本

## 直接使用（ZIP 包）

1. 解压整个 ZIP 到任意目录（**别只解压 exe**）
2. 双击 `launcher.cmd`
3. 选游戏目录 → 选预设 → 点「开始游戏」
4. 第一次进新区域会卡顿，那是管线在编译：先点一次「准备缓存」（本机约 25 分钟），之后就顺了

包内已经带了两个引擎的构建：

```
engines\scarlett\engine\target\release\scarlett.exe   ScarlettPort 运行时
engines\scarlett\scripts\play-scarlett.ps1            它的启动脚本
engines\coolfox\victory.exe                           cool_fox 运行时
```

## 自己构建运行时

ScarlettPort：

```powershell
git clone https://github.com/ZigZagBoi1/ScarlettPort
cd ScarlettPort
.\scripts\setup-scarlett.ps1 -SkipPrecompile
```

cool_fox：

```powershell
git clone https://github.com/DoubleGhosty/cool_fox
cd cool_fox
cargo build --release -p victory
```

然后在启动器里用「浏览…」指向 `engine\target\release\scarlett.exe` 或 `target\release\victory.exe`。

## 实测得到的几条结论（写进预设的原因）

- 标题自己的上采样器默认把输出乘 **2/3**：4K 输出实际渲染 1440p，1080p 输出实际渲染 **720p**。这就是"1080p 看起来糊"的根因。
- 把这个缩放强制设成 **1.0 会让标题崩溃**（两个引擎都崩）；**0.5 安全**，也就是"清晰 4K"预设：4K 输出、1080p 渲染。
- 把**输出尺寸**从 4K 改成 1440p 或 1080p 也会崩，所以启动器不提供那个选项。
- 帧率主要由内存流量决定，不是分辨率：4K 输出下，1440p 渲染和 1080p 渲染只差 9 ms；而把输出降到 1080p 省下的比这更多。
- 没有预热管线时，第一次进新区域会丢 draw 并卡几秒。跑一次「准备缓存」两者都会消失（本机 83,565 条管线，约 22 分钟）。

## 后续计划

- 读取上次运行的 `frames.csv`，在窗口里显示中位数和 1% low
- 检查上游是否有新版本（只提示，不自动下载）
- 一键导出测量报告，便于给上游提 issue

## 许可

MIT。它启动的运行时是 GPL-3.0-or-later，各自保留原许可；本启动器不含它们的代码。
