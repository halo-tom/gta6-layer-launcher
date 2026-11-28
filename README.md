# VIC-NV 启动器

> 如果它帮你少折腾几次，去给真正的作者点个 star：[VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) 和它底下的 [foxhound](https://github.com/readmet3xt-lab/foxhound)。
> 兼容层不是我写的，这里只是把实测过的参数和踩过的坑固定下来。

一个 Windows 小工具，用来启动 **VIctory-NVIDIA**（基于 foxhound 的 Xbox Series 兼容层），
运行自己构建或下载的运行时，和自己合法拥有的转储。

**不含、不下载、不破解任何游戏内容。**

---

## 一、三步用起来

1. **整个 ZIP 解压**到一个文件夹（别只从压缩包里拖出 `launcher.cmd`，`engines` 必须跟着）
2. 双击 **`launcher.cmd`**
3. 选游戏目录 → 选预设 → 点 **开始游戏**

如果选的预设带 DLSS，第一次会问要不要下载 NVIDIA 的 DLSS 文件（约 70 MB，
从 NVIDIA 官方 GitHub 拉，只下一次）。不想下就先选「原生 1440p」，那一档不需要。

---

## 二、三个预设

| 预设 | 场景渲染 | 插帧 | 本机实测（中位） |
|---|---|---|---|
| **清晰 1440p**（默认） | DLSS 质量，约 960p 升到 2560×1440 | 可开 | 22.4 渲染帧 / 44 ms |
| **流畅 1440p** | DLSS 平衡，场景再低一档 | 可开 | 16.8 渲染帧 / 77 ms（44 分钟长跑，440 个样本） |
| **原生 1440p** | 真 2560×1440，不用 DLSS | 不可 | 21.8 渲染帧 / 46 ms |

本机 = RTX 5070 Ti 16 GB + Ultra 7 265K + 31.5 GB 内存。
帧数会随显卡、内存、场景变化，这里只是参考值。

**帧数跟场景密度强相关**，同一档位实测：

| 场景 draws | 帧率 |
|---|---|
| 3,800 | 19.6 |
| 4,700 | 18.0 |
| 5,600 | 15.8 |
| 6,600 | 14.4 |

所以"有时候流畅有时候卡"多半不是设置问题，是你站在什么地方。

**「清晰」和「原生」怎么选**：清晰那档靠 DLSS 把 960p 拉到 1440p，能开插帧；
原生那档是真 1440p，细节更实，但没有插帧。两者帧数接近，看你更在意细节还是顺滑。

---

## 三、第一次一定要做：准备缓存（管线）

**这一步比选哪一档预设都重要。**

管线（pipeline）是"着色器 + 渲染状态"编译好的成品，显卡每画一种东西都要用一条。
这个标题总共会创建 **约 89,000 条**管线，每条第一次被用到时，驱动要现场编译——
**单条 1 毫秒到 3 秒**，而且是在游戏线程里编，所以画面会整个停住。

实测差别：

| | 没预热 | 预热后 |
|---|---|---|
| 进新区域时被丢掉的 draw | **2,748 个** | 150 个左右 |
| 最慢的单帧 | **250 ms** | 71 ms |

点启动器右侧的 **「准备缓存（管线预热）」**：

- 约 **20–30 分钟**，可以随时关掉，下次接着跑（已建好的不会重来）
- 会开一个黑窗口显示进度，跑完自动关
- 期间不要启动游戏（两边会抢显卡）
- 建好的缓存在 `%LOCALAPPDATA%\victory\cache`，约 1.5 GB；**不跟 exe 走，换位置启动也通用**

只跑一次。之后除非换显卡驱动或换这个运行时的新版本，都不用再跑。

---

## 四、游戏内按键

| 键 | 作用 |
|---|---|
| **F1** | 设置菜单。插帧（OFF / 2X / 3X …）改了立刻生效；DLSS 档位、分辨率、主机档改了要重启 |
| **F3** | 状态面板。`FPS` 是渲染帧，`FG` 是插帧后的呈现帧 |

菜单里改完按 Enter 存盘（`victory-settings.txt`），下次启动会沿用。
想回到启动器的预设，删掉那个文件即可。

**插帧建议 2X。** 3X 及以上输入延迟会明显变大，会出现"画面在动、人觉得被卡住"的手感——
帧数数字很高，实际反而不舒服。

---

## 五、配置要求

| 项 | 要求 |
|---|---|
| 系统 | Windows 10 / 11（64 位）。Win10 需要微软的新版 Direct3D 12 运行时，首次启动会提示并代下（约 22 MB） |
| 显卡 | NVIDIA RTX；插帧需要 RTX 40 系及以上 |
| 内存 | **32 GB 起**。本机 31.5 GB 实测能跑，但进程提交量会到 32 GB 左右；开游戏前建议关掉浏览器和 Discord |
| 硬盘 | **强烈建议 SSD。** 本机同一份游戏实测：机械盘单线程随机 256 KB 读 14.5 ms，20 并发下平均 186 ms、p95 406 ms——开车和对话时的顿挫主要来自这里。搬到 NVMe 后同一场景改善明显 |
| 其他 | 首次启动会写入 `%LOCALAPPDATA%\victory`（缓存、存档、日志） |

---

## 六、已知情况（不是故障）

- **换了新版本后第一跑会偏慢，要预热一次**：上游从 v2026.11.27.2 起会在新版本首次启动时
  先跑 20 秒、自己在画面上说明、然后关掉重开一次。这是有意的——不预热的话首跑会停在 14 帧左右。
  自己做的话，在 `engines\victory` 里执行 `target\release\victory.exe preload <游戏目录>`
  （可中断续跑），或在游戏里按 F1 选 `PRELOAD SHADERS`。
- **第一次走到新区域会顿一下**：管线在现编，跑过的地方以后就好。
- **显存打满会掉贴图**：本机 16 GB，插帧开到 4X 以上时显存到过 14.2/16.3 GB，
  人物脸部贴图会先消失。退回 2X，或切「原生 1440p」，就会恢复。
- **内存接近上限时整机会卡**：那不是游戏掉帧，是 Windows 在换页。关掉后台程序即可。
- **光追默认关闭**：菜单里那个 `RAY TRACING (SLOW, BROKEN)` 别开。
- **水面/热浪相关**：有几个着色器默认被跳过（菜单里 `HEAT HAZE AND DECAL DEFRAG` = LEFT OUT），
  这是上游的取舍，换来的是不卡。

---

## 七、它实际执行什么

```
powershell -File engines\victory\scripts\play-nvidia.ps1 ^
           -Exe <你的 game_scarlett_master.exe> -Dlss <预设>
```

参数全部可见，没有隐藏开关。完整日志在 `%LOCALAPPDATA%\victory\logs\victory-nvidia-*.log`
（旧版本叫 `foxhound-*.log`，两种都在同一个目录）。

---

## 八、目录

```
launcher.cmd                    双击这个
launcher.ps1                    启动器本体（PowerShell + WPF，免安装）
README.md                       本文件
来源与许可.txt                   来源、版本、许可
engines\victory\
    target\release\victory.exe  运行时（从源码构建）
    scripts\                    上游启动脚本，原样
    LICENSE                     GPL-3.0
```

**换机器 / 换目录**：整个文件夹搬走就行，缓存和存档在 `%LOCALAPPDATA%\victory`，与路径无关。
要换成自己的构建，替换 `engines\victory\target\release\victory.exe` 即可。

---

## 九、来源与许可

| 内容 | 来源 | 许可 |
|---|---|---|
| 运行时 `victory.exe` 与 `scripts\` | [trustno1-coder/VIctory-NVIDIA](https://github.com/trustno1-coder/VIctory-NVIDIA) | GPL-3.0-or-later |
| 底座 | [readmet3xt-lab/foxhound](https://github.com/readmet3xt-lab/foxhound) | GPL-3.0-or-later |
| 启动器 `launcher.ps1` | 本项目 | MIT |

NVIDIA 的 DLSS / Streamline 文件**没有**打包在内：它们由 `Get-NVIDIA-DLSS.cmd`
从 NVIDIA 官方仓库按需下载，许可见下载目录里的 `*.license.txt`。

本启动器只负责拼参数、调用上游脚本，不修改运行时。
若你是上游作者并希望更换分发方式，开个 issue 即可，会立刻处理。

---

## 十、常见问题

### 提示 `launcher.ps1 is missing next to launcher.cmd`

意思是：**正在运行的这个 `launcher.cmd` 旁边没有 `launcher.ps1`**。三个常见原因：

1. **从压缩包窗口里直接双击**
   360压缩 / WinRAR / Windows 自带的 ZIP 视图，会把你双击的那**一个**文件解到临时目录再运行。
   那样目录里只有 `launcher.cmd`，当然找不到另一个。
   → 先「解压到…」，再从解压出来的文件夹里双击 `launcher.cmd`。

2. **安全软件把 `.ps1` 改名或隔离了**
   有些防护会拦 PowerShell 脚本。
   → 看看文件夹里有没有一个叫 `launcher`（没有扩展名）或者别的 `.ps1`。
   启动器会自动使用同目录里唯一的那一个 `.ps1`，所以被改名的也能跑；
   被隔离的话，从隔离区恢复，或者重新解压一次。

3. **只解压了一半**，或者解压过程被中断。

新版 `launcher.cmd` 在找不到脚本时，会把「它自己在哪个目录」「那个目录里有什么」直接打印出来。
还是不行的话，把那个窗口截图发过来，一看就知道缺什么。

### 双击后闪一下就没了

`launcher.cmd` 打开的是 PowerShell 窗口 + 图形界面。
如果窗口立刻消失，说明 PowerShell 那一步就失败了（多数是执行策略或安全软件）。
在那个文件夹里按住 Shift 右键 →「在此处打开 PowerShell 窗口」，执行：

```
powershell -NoProfile -ExecutionPolicy Bypass -File .\launcher.ps1
```

报错信息会留在窗口里。

### 游戏能起，但一直停在「按 A」

那是游戏自己的标题画面，按一次 A 就进。启动器不参与这一步。

### 提示显卡 / 显存不足

这层对显存比较敏感。插帧开到 4X 以上，16 GB 卡会顶到 14 GB 以上，
表现为人物脸部贴图消失。退回 2X，或改用「原生 1440p」。

