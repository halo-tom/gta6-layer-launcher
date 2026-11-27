# GTA VI 层启动器

> 如果它帮你少踩了几个坑，顺手点个 ⭐ 就够了 —— 不用别的，谢谢。

一个 Windows 小工具，用来启动社区的 Xbox Series 兼容层（ScarlettPort / cool_fox），运行你自己构建的运行时和你自己合法拥有的转储。

它**不含、不下载、不破解**任何游戏内容。

做这个的原因不是"双击启动"——而是把实测过的参数固化成预设，跳过那些踩过的坑。

![界面说明](docs/launcher-ui-guide.png)

---

## 一、ZIP 怎么用（三步）

先下载：**[最新发布包](https://github.com/halo-tom/gta6-layer-launcher/releases/latest)**（`gta6-layer-launcher-v0.1.zip`，12.3 MB）

1. **把 ZIP 整个解压**到任意目录（别只从压缩包里拖出 exe，`engines` 文件夹必须跟着）
2. 双击 **`launcher.cmd`**
3. 选游戏目录 → 选预设 → 点「**开始游戏**」

第一次进游戏，建议**先点一次「准备缓存」**（本机约 25 分钟）。不点也能进，只是第一次走到新区域会卡几秒到几十秒——那是管线在现编，不是死机。

解压后的目录长这样：

```
launcher.cmd                     双击这个
launcher.ps1                     启动器本体（PowerShell，免安装）
README.md / LICENSE / 来源与许可.txt
engines\scarlett\...\scarlett.exe   ScarlettPort 运行时
engines\scarlett\...\D3D12\*.dll    Direct3D 12 Agility SDK
engines\coolfox\victory.exe         cool_fox 运行时
```

> 缓存不跟着 ZIP 走，它在 `%LOCALAPPDATA%\ScarlettPort`。换机器或给别人时，记得先「准备缓存」。

---

## 二、NVIDIA「AI 插帧」怎么开（强烈建议）

这个标题在 PC 上只有 15–20 fps，**插帧是目前唯一能明显改善观感的免费手段**，而且实测有效：8 fps 的基础帧率插到 16 就有明显变化，20 fps 插到 40 已经算顺。

**步骤**（NVIDIA App，RTX 40/50 系都支持）：

1. 打开 **NVIDIA App** → 左侧「**图形**」
2. 切到「**程序设置**」标签
3. 点「**添加程序**」，选中你要用的那个引擎：
   - 用 ScarlettPort：`解压目录\engines\scarlett\engine\target\release\scarlett.exe`
   - 用 cool_fox：`解压目录\engines\coolfox\victory.exe`
4. 在列表里找到「**AI 插帧**」，把右边的「全局 - 关」改成「**开**」

**注意三点**：

- **每个 exe 分开设**。设了 `scarlett.exe` 不会作用到 `victory.exe`，反之亦然。
- **建议全屏**（游戏中按 `F11`）。窗口化时驱动插帧常常不接管。
- **基础帧率越低，伪影和延迟越明显**。15–20 fps 插帧是"能感觉到更顺，但快速转向会有拖影"；如果你更在意手感，就把插帧关掉，用「流畅 1080p」预设。

启动器的「开始游戏」不会去改 NVIDIA 设置，插帧要自己开一次，之后按程序记住。

---

## 三、三个预设（都是本机实测）

参考机：RTX 5070 Ti 16 GB / Core Ultra 7 265K / 31.5 GB / Windows 11 / 机械盘

| 预设 | 引擎 | 档位 | 实际渲染 | 实测 |
|---|---|---|---|---|
| **清晰 4K** | ScarlettPort | series-x | 1080p，由标题升到 4K | **15.8 fps / 63 ms** |
| **流畅 1080p** | ScarlettPort | series-s | 720p，升到 1080p | **20.4 fps / 49 ms**（248 个世界样本） |
| **旧引擎** | cool_fox | series-s | 720p | **9.1 fps / 110 ms** |

> 启动器只会列出**引擎确实存在**的预设：精简包（只带 ScarlettPort）里看不到「旧引擎」那一档。

配 NVIDIA 插帧后的观感：清晰 4K ≈ 31 帧呈现，流畅 1080p ≈ 40 帧呈现。

---

## 四、准备缓存（为什么第一次要等）

运行时需要先把标题的着色器翻译好、管线建好，否则每次走到新区域都要现编：

- 着色器：26,084 条（本机缓存 1.72 GB）
- 管线：**83,565 条**（本机 warm 用了 22 分 30 秒，其中 32 条失败）

「准备缓存」会在一个独立窗口里跑这两步，**可以随时关掉，下次接着做**（已完成的不会重来）。

---

## 五、它不做什么

- 不提供游戏文件、密钥、转储或下载链接
- 不打包、不下载引擎二进制（ZIP 里带的是别人按 GPL 构建的成品，来源写在 `来源与许可.txt`）
- 不修改游戏存档和画质设置

---

## 六、Windows 10 和 Windows 11 的差别

两个系统能跑，但 **Windows 10 需要 Agility SDK**，包内已经带好了：

| | Windows 11 | Windows 10 |
|---|---|---|
| 系统自带的 Direct3D 12 | 较新，含 Shader Model 6.6、mesh shader、直接索引描述符堆 | **只到 Shader Model 6.5**，遇到某些 root signature 标志（`c00`/`c01`）会直接拒绝 |
| 因此 | 直接能跑 | 必须用应用本地的 `D3D12Core.dll`，也就是 Agility SDK |

包内的处理：

```
engines\scarlett\engine\target\release\D3D12\D3D12Core.dll    ← ScarlettPort 用
engines\coolfox\D3D12\D3D12Core.dll                           ← cool_fox 用
```

两个运行时都会**先找 exe 旁边的 `D3D12\` 目录**，找不到才用系统的。所以：

- **Win11**：无视这些文件，用系统的就行
- **Win10**：靠这两个文件才能建出设备；如果把 exe 单独挪到别处，记得把 `D3D12\` 一起带走

自己构建时：ScarlettPort 的 `setup-scarlett.ps1` 会自动下载 Agility SDK；cool_fox 需要手动放 `D3D12Core.dll`（上游 `docs/` 里有说明）。

还有一个实际差异：Windows 10 上 NVIDIA 驱动版本普遍更老，`SCARLETT_*` 里跟管线缓存相关的行为可能不同——遇到怪问题先看是不是驱动太旧。

---

## 七、自己构建运行时（可选）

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

---

## 八、实测得到的几条结论（写进预设的原因）

- 标题自己的上采样器默认把输出乘 **2/3**：4K 输出实际渲染 1440p，1080p 输出实际渲染 **720p**。这就是"1080p 看起来糊"的根因。
- 把这个缩放强制设成 **1.0 会让标题崩溃**（两个引擎都崩）；**0.5 安全**，也就是「清晰 4K」预设：4K 输出、1080p 渲染。
- 把**输出尺寸**从 4K 改成 1440p 或 1080p 也会崩，所以启动器不提供那个选项。
- 帧率主要由内存流量决定，不是分辨率：4K 输出下，1440p 渲染和 1080p 渲染只差 9 ms；而把输出降到 1080p 省下的比这更多。
- 没有预热管线时，第一次进新区域会丢 draw 并卡几秒。跑一次「准备缓存」能明显减少这两种情况。

---

## 九、后续计划

- 读取上次运行的 `frames.csv`，在窗口里直接显示中位数和 1% low
- 检查上游是否有新版本（只提示，不自动下载）
- 一键导出测量报告，便于给上游提 issue

## 许可

MIT。它启动的运行时是 GPL-3.0-or-later，各自保留原许可；本启动器不含它们的代码。
