# WinFPS

Windows 10 / 11 的游戏优化脚本。网游和 3A 用两套参数，改了什么会打印出来，能整份撤回，不关杀软、不删服务、零依赖。

[![ci](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml/badge.svg)](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/masterpotato161616/win11-fps-booster)](https://github.com/masterpotato161616/win11-fps-booster/releases)
[![license](https://img.shields.io/github/license/masterpotato161616/win11-fps-booster)](LICENSE)
[![platform](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)](https://github.com/masterpotato161616/win11-fps-booster)

![菜单](docs/preview-menu.png)

---

## 这是什么

一个 PowerShell 脚本，做完 Windows 上跟游戏帧率、延迟有关的那点事：电源计划、游戏录制、独占全屏、鼠标加速、TCP Nagle、GPU 调度、杀软排除等等，一共 24 项。

和其他"一键优化"最大的不同是两件事：

1. 每一项改之前先打印出注册表路径和值，`-DryRun` 可以只看不改
2. 每一项改之前先把原值存进备份，一条命令全部还原

附带一个体检功能，先告诉你机器差在哪、差多少分，再决定要不要动。

零依赖：Windows 11 自带的 PowerShell 5.1 就能跑，不用装任何东西。

## 为什么不用网上那些优化脚本

那些脚本的逻辑一般是：关掉一屏看不懂的服务、删注册表、装上附带的东西。跑完你不知道动了什么，出问题只能重装。

这个反着来：

| | 常见优化脚本 | WinFPS |
|---|---|---|
| 做了什么 | 黑盒 | 每一项的注册表路径和值都打印出来 |
| 后果自负 | 是的 | 不需要，有备份 |
| 出问题 | 重装系统 | `-Mode revert` 全部还原 |
| 依据 | 玄学大礼包 | 每一项标注收益和风险 |
| 设备差异 | 台式机参数照搬到笔记本 | 笔记本和台式机同一套，不因设备少做一项 |
| Defender | 常被关掉 | 绝不关，只加游戏目录排除 |
| 系统服务 | 常被删除 | 绝不删，最多改启动类型 |

## 三种用法

**exe，最省事。** 下载 `WinFPS.exe`，双击，UAC 点是，菜单就出来了。

**zip。** 下载解压，双击 `双击我-启动.bat`，同样会自己申请管理员权限。

**命令行。** 在 PowerShell 里跑 `.\WinFPS.ps1`，权限不够时它会自己弹 UAC 用管理员身份重开。

exe 是脚本外面套了一层壳：双击时把内置的脚本解到自己旁边（`WinFPS-<哈希>\WinFPS.ps1`），再交给 PowerShell 执行。这个行为杀软有可能误报，介意就用 zip 版，功能完全一样。

## 菜单

```
  [1]  网游模式     降低输入延迟与网络抖动，适合 FPS / MOBA / 竞技
  [2]  3A 模式      稳定帧生成、削平卡顿尖峰，适合单机大作
  [3]  全量优化     两种一起做，最省事（推荐）
  [4]  只体检       只读生成报告和评分，不改任何东西
  [5]  一键还原     回到优化之前的原始状态
  [6]  高级选项     含 5 项有取舍的改动，默认不选
  [7]  清理内存     把进程工作集压回页面文件，会掉帧，开游戏前别用
  [8]  清理 C 盘    先扫描再确认，列出每一项能释放多少
  [0]  退出
```

第一次用，直接选 3，跑完重启一次。

## 24 项优化

### 公共项（两种模式都做）

| 项目 | 做什么 |
|---|---|
| 电源计划 → 卓越性能 | 处理器不再降频。系统没有这个方案时自动退到高性能 |
| 关闭游戏录制后台 | Game DVR 会持续录屏，实测吃掉 5-10% 帧率 |
| 强制独占全屏 | 绕开 Win11 的合成层，降低画面延迟 |
| 前台程序优先拿 CPU | `Win32PrioritySeparation=26` |
| MMCSS 游戏任务提权 | 让调度器把游戏当高优先级任务 |
| 关闭系统动画特效 | 少占一点 GPU 合成资源 |
| 关闭后台应用常驻 | 商店应用不在后台偷 CPU 和内存 |

### 网游模式专有

| 项目 | 做什么 |
|---|---|
| 关闭鼠标加速 | 瞄准变成线性，不跟手主要就是它 |
| 关闭 TCP Nagle | 小包不再攒批发送，延迟抖动明显下降 |
| 解除系统网络节流 | 默认会给多媒体预留带宽 |
| 关闭更新 P2P 上传 | 传递优化占用上行带宽 |
| 无线网卡满功率、关 USB 休眠 | 网卡不降功率，外设不被挂起 |
| 关闭 PCIe 链路省电 | 显卡不频繁进出低功耗状态 |
| 关闭 CPU 核心停泊 | 所有设备都执行，笔记本上更费电 |
| 关掉粘滞键等辅助快捷键 | 连按五次 Shift 不再弹粘滞键提示，游戏里不会突然跳出桌面 |
| MMCSS 少留 CPU 给后台 | 默认给非多媒体任务留 20% 调度预算，降到 10% |

### 3A 模式专有

| 项目 | 做什么 |
|---|---|
| 开硬件加速 GPU 调度 | GPU 直接管显存队列，降低 CPU 瓶颈，需重启 |
| 游戏目录加杀软排除 | 防止加载贴图时被实时扫描卡一下 |

每一条的注册表路径、收益、风险、还原方式见 [docs/ACTIONS.md](docs/ACTIONS.md)。

## 原理

每一项到底改了什么、为什么有用、代价在哪，单独写了一篇：[docs/HOW.md](docs/HOW.md)。

里面讲了这些：

- 为什么平均帧率好看也可能卡，帧生成时间才是关键
- 一帧从输入到屏幕要经过哪些环节，每个环节慢在哪里
- Nagle 算法为什么会让"ping 20ms 但开枪慢半拍"
- 硬件加速 GPU 调度到底加速了什么，什么时候无感
- `EmptyWorkingSet` 为什么不是"释放内存"，以及开游戏前做它的坏处
- 体检分数的权重是怎么定的

还有一节列了**那些流行但我没做的 tweak**：禁用 SysMain、清空 standby list、改 DNS 到 1.1.1.1、关闭 IPv6、`useplatformclock true`，以及不做的理由。有些是老 XP 时代的遗留，有些纯粹是心理作用。

### 高级项（默认不选）

固定虚拟内存、关闭 SysMain、关闭内存完整性 HVCI、关闭 VBS、关闭单个游戏的全屏优化、关网卡中断裁决和节能以太网。

这些都有真实取舍，比如关 VBS 会连带关掉 WSL2 和 Docker Desktop，关中断裁决会让网卡重连一次，所以单独放在 `6` 里，一条一条问你。

## 体检

`4` 是一个只读报告，输出 0-100 的分数和每条扣分原因：

![体检报告](docs/preview-check.png)

分数低也不是世界末日，它只是告诉你哪些设置有提升空间。硬件问题改不了，比如帧率瓶颈在显卡本身。

同一台机器跑完全量优化之后：

![优化后](docs/preview-after.png)

## 还原

每次改之前，脚本会读出目标值的当前状态，写进备份文件：

```json
{
  "Type": "Reg",
  "Path": "HKCU:\\Control Panel\\Mouse",
  "Name": "MouseSpeed",
  "Old": "1",
  "Existed": true,
  "OldKind": "String"
}
```

还原时倒序执行：原来不存在的值直接删掉，存在的按原类型写回原值。电源子项记的是改之前的 `ACSettingIndex`，读不到原值就不改这一项，宁可跳过也不留无法还原的改动。

备份位置 `%LOCALAPPDATA%\WinFPS\backup-时间戳.json`，可以自己打开看。

在这台机器上完整跑过一次往返：46 条记录全部还原，0 失败，分数 76 → 33 → 76。

## 清理内存

菜单 `7`。列出占用最高的进程和当前可用内存，把各进程的工作集压回页面文件，再报一次实测值。

实测 6.51 GB → 7.96 GB。

但这不算"内存变多"：物理页被换到了页面文件，下次用到还得读回来。开游戏前做这个没意义，甚至可能让进场那几十秒更卡。它适合的场景是关掉一堆程序之后想把内存立刻还给系统。

## 清理 C 盘

菜单 `8`。扫描 → 列清单 → 确认 → 删 → 报真实释放量。

```
用户临时文件       2.55 GB
Windows 更新缓存   1.04 GB   需要管理员
缩略图缓存         38.2 MB
回收站            27.86 GB

合计 29.01 GB，其中回收站 27.86 GB（默认不清）
```

清的是临时文件、更新缓存、传递优化缓存、缩略图缓存、崩溃转储、错误报告。

不碰 `Windows.old`（只报大小）、程序目录、用户文档、系统还原点。

回收站单独问一次，因为里面是你自己删的东西。命令行要清得加 `-Recycle`。

细节见 [docs/CLEAN.md](docs/CLEAN.md)。

## Windows 10

同一份脚本，按 Build 号自动分流，横幅上会打出「Windows 10 · Build 19045」。

2004 及以上全功能支持；更老的版本会提示升级并自动跳过硬件加速 GPU 调度。设置路径的提示语也按系统版本给，不会让你在 Win10 里找 Win11 才有的菜单。

细节见 [docs/WIN10.md](docs/WIN10.md)。

## 命令行

```powershell
.\WinFPS.ps1                       # 菜单
.\WinFPS.ps1 -Mode net             # 网游模式
.\WinFPS.ps1 -Mode aaa             # 3A 模式
.\WinFPS.ps1 -Mode all             # 两个一起
.\WinFPS.ps1 -Mode check           # 只体检
.\WinFPS.ps1 -Mode revert          # 还原
.\WinFPS.ps1 -Mode ram             # 清理内存
.\WinFPS.ps1 -Mode disk            # 清理 C 盘
.\WinFPS.ps1 -Mode backups         # 看备份列表
```

常用开关：

| 开关 | 作用 |
|---|---|
| `-DryRun` | 只打印要做什么，不写入 |
| `-Yes` | 跳过确认，用于自动化 |
| `-Advanced` | 把高级项也带上 |
| `-GamePath <exe>` | 给某个游戏关全屏优化 |
| `-Recycle` | 清理 C 盘时连回收站一起清 |
| `-Backup <json>` | 指定还原哪一份备份 |
| `-NoColor` | 关掉 ANSI 颜色 |

## 目录结构

```
WinFPS.ps1              主程序，1100 行，零注释
双击我-启动.bat          双击提权启动器
README.md               中文说明
README.en.md            English readme
LICENSE                 MIT
CHANGELOG.md            版本记录
CONTRIBUTING.md         怎么加一项优化、怎么打包 exe
docs/
  ACTIONS.md            24 项改动的注册表路径和风险
  HOW.md                原理：每一项切在哪、为什么有用、代价是什么
  CLEAN.md              清理功能会删什么、不删什么
  WIN10.md              Windows 10 差异说明
  LAUNCH.md             发布文案（写给自己的）
  preview-*.png         截图
tools/
  test.ps1              16 项自动化检查
  build-exe.ps1         用 csc 打包单文件 exe
  make-preview.ps1      终端输出转 PNG
.github/                CI 和 issue 模板
```

## 技术细节

- 纯 PowerShell 5.1，不用 PS7 才有的语法
- 单文件 1100 行，零第三方模块
- 文件存成 UTF-8 带 BOM，否则 5.1 会把中文读成 GBK 直接报语法错，CI 会查这个
- exe 用系统自带 `csc.exe` 编译，不需要装 SDK
- 每次运行先读注册表拿系统版本，不查 WMI

## 占用

| | |
|---|---|
| 单文件 | 53 KB |
| exe | 61.5 KB |
| zip | 20 KB |
| 解压后 | 60 KB |

没有安装程序，没有后台进程，不写系统服务。卸载就是删文件夹，真正留在系统里的只有 `%LOCALAPPDATA%\WinFPS\` 下的备份 JSON。

| 动作 | 耗时 |
|---|---|
| 启动到菜单 | 0.5 秒 |
| 体检 | 1.1 秒 |
| 全量演练 | 1.4 秒 |
| C 盘扫描 | 1.7 秒 |

## 常见问题

**需要装什么吗？**
不需要。Windows 10 1607 以上自带 PowerShell 5.1 就够。

**杀软报毒？**
脚本会改注册表、调服务、加杀软排除路径，这些都是杀软眼里的高危动作；exe 版还会往磁盘上释放脚本。代码全文可读，介意的话用 zip 版配合 `-DryRun` 先看它要干什么。

**改了没效果？**
先重启。GPU 调度、HVCI、VBS 都要重启才生效。如果帧率瓶颈在显卡本身，软件优化救不了。

**能还原吗？**
能，`5` 或 `-Mode revert`。还原的是写进备份的那些值，删掉的文件（C 盘清理）恢复不了，所以清理单独占一个菜单项。

**笔记本能用吗？**
能，而且是同一套流程。笔记本和台式机做的项目完全一样，唯一的提醒是：这些设置会让电池续航明显变短，插电用。

**会不会关掉 Defender？**
不会。只给游戏目录加排除路径，实时保护本身不动。

**支持 Windows 10 吗？**
支持，2004 及以上全功能。更老的版本会跳过硬件加速 GPU 调度。

## 已知问题

- Win11 上做过完整的写入和回滚往返；Win10 分支只按 Build 号跑过模拟验证，真机还没跑
- 部分主板没有 PCIe 节能或无线省电子项，那一条会报失败，不影响其他
- 驱动面板里的低延迟模式（NVIDIA 低延迟、AMD Anti-Lag）脚本改不了，得手动开
- 分数低到一定程度靠软件补不上，BIOS 里的 XMP、独显直连、插电跑这些得自己弄

## 参与

加一项优化的流程写在 [CONTRIBUTING.md](CONTRIBUTING.md)。报 bug 用 issue 模板，把 `-Mode check` 的输出贴上来。

改完跑一遍 `.\tools\test.ps1`，16 项检查，CI 里也在跑。

## 许可

MIT，作者 Masterpotato。
