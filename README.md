# WinFPS

Windows 10 / 11 游戏优化脚本。网游和 3A 用两套参数，改了什么会打印出来，能整份撤回。

![ci](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml/badge.svg)

![体检报告](docs/preview-check.png)

上面这台机器优化前 33 分，跑完全量后 76 分。

## 用法

[下载 zip](https://github.com/masterpotato161616/win11-fps-booster/releases/latest/download/win11-fps-booster.zip)，解压，双击 `双击我-启动.bat`。会弹 UAC，点是。

菜单：

| 键 | 作用 |
|---|---|
| 1 | 网游模式，压延迟 |
| 2 | 3A 模式，稳帧 |
| 3 | 两个一起 |
| 4 | 只体检，不改东西 |
| 5 | 还原到优化前 |
| 6 | 高级选项 |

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
```

`-DryRun` 只打印要写的东西，不动系统。脚本本身没装任何依赖，Win11 自带的 PowerShell 5.1 就能跑。

## 撤回

每次改之前会把原值、类型、存不存在记进 `%LOCALAPPDATA%\WinFPS\backup-时间戳.json`，还原时倒着走一遍。原来没有的值直接删掉。电源子项记的是改之前的 ACSettingIndex，还原时按原值写回去。

在这台机器上完整跑过一次往返，46 条记录全还原，0 失败，分数 76 到 33 再到 76。

## 不做的事

不关 Defender，只给游戏目录加排除。不删服务，最多改启动类型。不改 DNS，不装驱动，不动 UAC 和系统更新。

## 已知问题

- Win11 上做过完整的写入和回滚往返；Win10 分支只按 Build 号跑过模拟验证，真机还没跑
- 部分主板没有 PCIe 节能或无线省电子项，那一条会报失败，不影响其他
- 驱动面板里的低延迟模式（NVIDIA 低延迟、AMD Anti-Lag）脚本改不了，得手动开
- 分数低到一定程度靠软件补不上，BIOS 里的 XMP、独显直连、插电跑这些得自己弄

## 参与

加一项优化的流程写在 [CONTRIBUTING.md](CONTRIBUTING.md)。报 bug 用 issue 模板，把 `-Mode check` 的输出贴上来。

## 关于

MIT，作者 Masterpotato。
