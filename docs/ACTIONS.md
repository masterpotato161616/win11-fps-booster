# 改动清单

24 项，全部可还原。`-Mode revert` 按倒序恢复。

收益是预期，不是保证。风险指对系统功能的影响，不指稳定性。

## 公共

两种模式都会做。

| 项 | 收益 | 风险 | 改动 | 生效 |
|---|---|---|---|---|
| 电源计划改卓越性能 | 高 | 低 | `powercfg /setactive e9a42b02-d5df-448d-aa00-03f14749eb61`，没有就先 `-duplicatescheme`。部分系统不给这个方案，自动退到高性能 `8c5e7fda…` | 立即 |
| 关游戏录制 | 高 | 低 | `HKCU\System\GameConfigStore\GameDVR_Enabled=0`<br>`HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR\AppCaptureEnabled=0`<br>`HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR\AllowGameDVR=0` | 重开游戏 |
| 强制独占全屏 | 中 | 低 | `HKCU\System\GameConfigStore\` 下 `GameDVR_FSEBehaviorMode=2`、`GameDVR_HonorUserFSEBehaviorMode=1`、`GameDVR_DXGIHonorFSEWindowsCompatible=1`、`GameDVR_EFSEFeatureFlags=0` | 重开游戏 |
| 前台优先拿 CPU | 中 | 低 | `HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl\Win32PrioritySeparation=26` | 立即 |
| MMCSS 游戏优先级 | 中 | 低 | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games` 下 `GPU Priority=8`、`Priority=6`、`Scheduling Category=High`、`SFIO Priority=High` | 重开游戏 |
| 关系统动画 | 低 | 低 | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects\VisualFXSetting=2` | 注销 |
| 关后台应用常驻 | 中 | 低 | `HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications\GlobalUserDisabled=1` | 立即 |

## 网游

| 项 | 收益 | 风险 | 改动 | 生效 |
|---|---|---|---|---|
| 关鼠标加速 | 高 | 低 | `HKCU\Control Panel\Mouse` 下 `MouseSpeed=0`、`MouseThreshold1=0`、`MouseThreshold2=0` | 注销 |
| 关 TCP Nagle | 高 | 低 | `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\*` 每个接口写 `TcpAckFrequency=1`、`TCPNoDelay=1` | 重连网络 |
| 解除网络节流 | 中 | 低 | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\NetworkThrottlingIndex=0xFFFFFFFF` | 立即 |
| 关 P2P 上传 | 中 | 低 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config\DODownloadMode=0` | 立即 |
| 无线网卡满功率、关 USB 休眠 | 中 | 低 | powercfg 无线适配器节能改最高性能，USB 选择性暂停关 | 立即 |
| 关 PCIe 链路省电 | 中 | 低 | powercfg 子项 `501a4d13…` / `ee12f906…` = 0 | 重启 |
| 关 CPU 核心停泊 | 中 | 中 | powercfg 子项 CPMINCORES=100、PROCTHROTTLEMIN=100。笔记本跳过，费电 | 立即 |
| 关粘滞键等辅助快捷键 | 中 | 低 | `HKCU\Control Panel\Accessibility\` 下 StickyKeys `Flags=506`、ToggleKeys `Flags=58`、FilterKeys `Flags=122` | 立即 |
| MMCSS 少留 CPU 给后台 | 低 | 低 | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\SystemResponsiveness=10`（默认 20） | 立即 |

## 3A

| 项 | 收益 | 风险 | 改动 | 生效 |
|---|---|---|---|---|
| 开硬件加速 GPU 调度 | 高 | 低 | `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\HwSchMode=2`，Win10 要 2004（19041）及以上 | 重启 |
| 游戏目录加杀软排除 | 高 | 低 | `Add-MpPreference -ExclusionPath`，扫 Steam / Epic / Riot / WeGame 常见路径，也可以 `-GamePath` 指定 | 立即 |

## 高级（默认不选）

| 项 | 收益 | 风险 | 改动 | 代价 |
|---|---|---|---|---|
| 固定虚拟内存 | 中 | 中 | `Win32_PageFileSetting` 固定为内存的 1.5 倍 | 占硬盘，极端情况会不够用 |
| 关 SysMain | 低 | 中 | `Set-Service SysMain -StartupType Disabled` | 纯 SSD 基本没收益 |
| 关 HVCI | 高 | 高 | `HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity\Enabled=0` | 内核防护变弱，要重启 |
| 关 VBS | 高 | 高 | `bcdedit /set hypervisorlaunchtype off` | WSL2、Docker Desktop、沙盒跟着一起没 |
| 关单个游戏的全屏优化 | 中 | 低 | `HKCU\...\AppCompatFlags\Layers` 给 exe 写 `~ DISABLEDXMAXIMIZEDWINDOWEDMODE` | 要 `-GamePath` 指定 exe |
| 关网卡中断裁决和节能以太网 | 高 | 中 | `Set-NetAdapterAdvancedProperty` 把 `InterruptModeration`、`EEE`、`EEELinkAdvertisement`、`GreenEthernet` 设 0 | 网卡会重连一次 |

## 还原怎么实现

写之前读一遍目标值的当前状态，存进备份 JSON：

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

还原倒序执行。`Existed` 是 false 的直接删，否则按原类型写回原值。电源子项记的是改之前的 `ACSettingIndex`，还原时写回原值；读不到原值就不改这一项，宁可跳过也不留无法还原的改动。

电源子项（无线省电、USB 休眠、PCIe 链路、核心停泊）的当前值从 `HKLM\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\<方案>\<子组>\<设置>\ACSettingIndex` 读，不走 `powercfg /query`，避免解析中文输出。
