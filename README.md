# WinFPS

Windows 10 / 11 游戏优化脚本。网游和 3A 用两套参数，改了什么会打印出来，能整份撤回。

![ci](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml/badge.svg)

![体检报告](docs/preview-check.png)

上面这台机器优化前 33 分，跑完全量后 76 分。

## 用法

两个包，二选一：

**exe 版**（省事）：下载 `WinFPS.exe`，双击。会弹 UAC，点是，菜单出来。

**脚本版**：下载 `win11-fps-booster.zip`，解压，双击 `双击我-启动.bat`。

也可以直接在 PowerShell 里跑 `.\WinFPS.ps1`，权限不够时它会自己弹 UAC 用管理员身份重开，不用先手动开管理员窗口。

exe 是脚本外面套了一层壳：双击时把内置的脚本解到自己旁边（`WinFPS-<哈希>\WinFPS.ps1`），再交给 PowerShell 执行。因为这个行为就是"释放脚本再执行"，杀毒软件有可能误报。介意的话用 zip 版，行为完全一样。

菜单：

| 键 | 作用 |
|---|---|
| 1 | 网游模式，压延迟 |
| 2 | 3A 模式，稳帧 |
| 3 | 两个一起 |
| 4 | 只体检，不改东西 |
| 5 | 还原到优化前 |
| 6 | 高级选项 |
| 7 | 清理内存 |
| 8 | 清理 C 盘 |

跑完重启一次，硬件加速 GPU 调度要重启才生效。

## Windows 10

同一份脚本，按 Build 号自动分流，横幅上会打出「Windows 10 · Build 19045」这样的字样。

Win10 2004 及以上全功能支持；更老的版本会提示升级，并自动跳过硬件加速 GPU 调度这项。设置路径的提示语也按系统版本给，不会让你在 Win10 里找 Win11 才有的菜单。

细节和已知空项见 [docs/WIN10.md](docs/WIN10.md)。

## 两个模式动了什么

网游：电源计划、游戏录制、独占全屏、鼠标加速、TCP Nagle、网络节流、P2P 上传、无线网卡省电、USB 休眠、PCIe 链路省电、MMCSS 游戏优先级、后台应用。

3A：电源计划、游戏录制、独占全屏、GPU 硬件调度、游戏目录加杀软排除、MMCSS、后台应用。

每一条对应的注册表路径、收益和风险在 [docs/ACTIONS.md](docs/ACTIONS.md)。

同一台机器跑完全量之后：

![优化后](docs/preview-after.png)

## 清理内存

菜单 7。列出占用最高的进程和当前可用内存，把各进程的工作集压回页面文件，再报一次可用内存。

这台机器实测 6.51 GB → 7.96 GB。但这不算"变多了"：物理页被换到了页面上，下次用到还得读回来。开游戏前做这个没意义，甚至可能让进场那几十秒更卡。它适合的场景是关掉一堆程序之后想把内存立刻还给系统。

## 清理 C 盘

菜单 8。扫描 → 列清单 → 确认 → 删 → 报真实释放量，不会上来就删。

清的是临时文件、Windows 更新缓存、传递优化缓存、缩略图缓存、崩溃转储、错误报告。

不碰 `Windows.old`（只报大小）、程序目录、用户文档、系统还原点。

回收站单独问一次，因为里面是你自己删的东西。命令行要清得加 `-Recycle`。

清单见 [docs/CLEAN.md](docs/CLEAN.md)。

## 命令行

```powershell
.\WinFPS.ps1
.\WinFPS.ps1 -Mode net
.\WinFPS.ps1 -Mode aaa
.\WinFPS.ps1 -Mode all
.\WinFPS.ps1 -Mode check
.\WinFPS.ps1 -Mode all -DryRun
.\WinFPS.ps1 -Mode aaa -GamePath "D:\Games\xxx\game.exe"
.\WinFPS.ps1 -Mode revert
.\WinFPS.ps1 -Mode ram
.\WinFPS.ps1 -Mode disk
.\WinFPS.ps1 -Mode disk -Recycle
```

`-DryRun` 只打印要写的东西，不动系统。脚本本身没装任何依赖，Win11 自带的 PowerShell 5.1 就能跑。

## 撤回

每次改之前会把原值、类型、存不存在记进 `%LOCALAPPDATA%\WinFPS\backup-时间戳.json`，还原时倒着走一遍。原来没有的值直接删掉。电源子项记的是改之前的 ACSettingIndex，还原时按原值写回去。

在这台机器上完整跑过一次往返，46 条记录全还原，0 失败，分数 76 到 33 再到 76。

## 不做的事

不关 Defender，只给游戏目录加排除。不删服务，最多改启动类型。不改 DNS，不装驱动，不动 UAC 和系统更新。

## 占用

一个 .ps1 文件 53 KB，零依赖，解压后整个目录 60 KB。exe 版 61.5 KB，把脚本和图标一起打进一个文件。没有安装程序、没有后台常驻、不装任何东西。

| 动作 | 耗时 |
|---|---|
| 启动到出菜单 | 0.5 秒 |
| 体检 | 1.1 秒 |
| 全量演练 | 1.4 秒 |
| C 盘扫描 | 1.7 秒 |
| 内存清理 | 0.7 秒 |

省下来的时间都是从没用的地方抠的：`Get-PhysicalDisk` 单次要 1 秒，只为在摘要里打一行"硬盘 SSD"，删了；启动项数量从 WMI 改成读注册表；显卡信息一次运行只查一次；系统版本改读注册表，不再每次启动都查 WMI。

卸载就是删掉文件夹。真正留在系统里的只有 `%LOCALAPPDATA%\WinFPS\` 下的备份 JSON，不要了直接删。

## 已知问题

- Win11 上做过完整的写入和回滚往返；Win10 分支只按 Build 号跑过模拟验证，真机还没跑
- 部分主板没有 PCIe 节能或无线省电子项，那一条会报失败，不影响其他
- 驱动面板里的低延迟模式（NVIDIA 低延迟、AMD Anti-Lag）脚本改不了，得手动开
- 分数低到一定程度靠软件补不上，BIOS 里的 XMP、独显直连、插电跑这些得自己弄
- 清理 C 盘删掉的东西没法撤回，所以它单独占一个菜单项，不进"一键全部"

## 参与

加一项优化的流程写在 [CONTRIBUTING.md](CONTRIBUTING.md)。报 bug 用 issue 模板，把 `-Mode check` 的输出贴上来。

改完跑一遍 `.\tools\test.ps1`，16 项检查，CI 里也在跑。

## 关于

MIT，作者 Masterpotato。
