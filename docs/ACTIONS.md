# 改动清单

共 21 项，全部可还原。`-Mode revert` 会按倒序把每一项恢复成改动前的状态。

图例：**模式** `网游` = net，`3A` = aaa；**收益** ★ 越多预期收益越大。

---

## 基础项（两种模式都做）

| # | 项目 | 模式 | 收益 | 风险 | 具体改动 | 生效 |
|---|---|---|---|---|---|---|
| 1 | 电源计划 → 卓越性能 | 网游 3A | ★★★★ | 低 | `powercfg /setactive e9a42b02-d5df-448d-aa00-03f14749eb61`（不存在则先用 `-duplicatescheme` 创建；部分系统不提供该方案时自动退到「高性能」`8c5e7fda…`） | 立即 |
| 2 | 关闭游戏录制后台 | 网游 3A | ★★★★ | 低 | `HKCU\System\GameConfigStore\GameDVR_Enabled=0`<br>`HKCU\Software\Microsoft\Windows\CurrentVersion\GameDVR\AppCaptureEnabled=0`<br>`HKLM\SOFTWARE\Policies\Microsoft\Windows\GameDVR\AllowGameDVR=0` | 重启游戏 |
| 3 | 强制独占全屏 | 网游 3A | ★★★ | 低 | `HKCU\System\GameConfigStore\` 下 `GameDVR_FSEBehaviorMode=2`、`GameDVR_HonorUserFSEBehaviorMode=1`、`GameDVR_DXGIHonorFSEWindowsCompatible=1`、`GameDVR_EFSEFeatureFlags=0` | 重启游戏 |
| 4 | 前台程序优先拿 CPU | 网游 3A | ★★ | 低 | `HKLM\SYSTEM\CurrentControlSet\Control\PriorityControl\Win32PrioritySeparation=26` | 立即 |
| 5 | MMCSS 游戏任务提权 | 网游 3A | ★★ | 低 | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games` 下 `GPU Priority=8`、`Priority=6`、`Scheduling Category=High`、`SFIO Priority=High` | 重启游戏 |
| 6 | 关闭系统动画特效 | 网游 3A | ★ | 低 | `HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects\VisualFXSetting=2` | 注销 |
| 7 | 关闭后台应用常驻 | 网游 3A | ★★ | 低 | `HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications\GlobalUserDisabled=1` | 立即 |

## 网游专用

| # | 项目 | 收益 | 风险 | 具体改动 | 生效 |
|---|---|---|---|---|---|
| 8 | 关闭鼠标加速 | ★★★ | 低 | `HKCU\Control Panel\Mouse` 下 `MouseSpeed=0`、`MouseThreshold1=0`、`MouseThreshold2=0` | 注销 |
| 9 | 关闭 TCP Nagle | ★★★ | 低 | 遍历 `HKLM\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters\Interfaces\*`，每个接口写 `TcpAckFrequency=1`、`TCPNoDelay=1` | 重启或重连网络 |
| 10 | 解除系统网络节流 | ★★ | 低 | `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\NetworkThrottlingIndex=0xFFFFFFFF` | 立即 |
| 11 | 关闭更新 P2P 上传 | ★★ | 低 | `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Config\DODownloadMode=0` | 立即 |
| 12 | 无线网卡满功率 + 关 USB 休眠 | ★★ | 低 | `powercfg` 子项：无线适配器节能 → 最高性能；USB 选择性暂停 → 关闭 | 立即 |
| 13 | 关闭 PCIe 链路省电 | ★★ | 低 | `powercfg` 子项 `501a4d13…/ee12f906…` = 0 | 重启 |
| 14 | 关闭 CPU 核心停泊 | ★★ | 中 | `powercfg` 子项 CPMINCORES=100、PROCTHROTTLEMIN=100。**笔记本自动跳过**（耗电显著增加） | 立即 |

## 3A 专用

| # | 项目 | 收益 | 风险 | 具体改动 | 生效 |
|---|---|---|---|---|---|
| 15 | 开启硬件加速 GPU 调度 | ★★★★ | 低 | `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\HwSchMode=2` | **重启** |
| 16 | 给游戏目录加杀软排除 | ★★★ | 低 | `Add-MpPreference -ExclusionPath <Steam/Epic/Riot/WeGame 常见路径>`，也可用 `-GamePath` 指定 | 立即 |

## 高级项（默认不选，需 `-Advanced`）

| # | 项目 | 收益 | 风险 | 具体改动 | 代价 |
|---|---|---|---|---|---|
| 17 | 固定虚拟内存 | ★★ | 中 | `Win32_PageFileSetting` 固定为物理内存 ×1.5 | 占用硬盘；极端情况下可能不足 |
| 18 | 关闭 SysMain 预读 | ★ | 中 | `Set-Service SysMain -StartupType Disabled` | 纯 SSD 机型收益很小 |
| 19 | 关闭 HVCI 内存完整性 | ★★★★ | 高 | `HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard\Scenarios\HypervisorEnforcedCodeIntegrity\Enabled=0` | 降低内核防护，需重启 |
| 20 | 关闭 VBS | ★★★★ | 高 | `bcdedit /set hypervisorlaunchtype off` | 连带关闭 WSL2 / Docker Desktop / Windows 沙盒 |
| 21 | 关闭指定游戏全屏优化 | ★★ | 低 | `HKCU\...\AppCompatFlags\Layers` 下为 exe 写入 `~ DISABLEDXMAXIMIZEDWINDOWEDMODE` | 需要 `-GamePath` 指定 exe |

---

## 回滚机制

每一次写入前，脚本会读取目标值的**当前状态**（值、类型、是否存在），写进备份 JSON：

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

还原时倒序执行：`Existed=false` 的直接删掉，否则写回原值与原类型。`powercfg` 类改动通过提前复制电源方案实现整体回退。

备份位置：`%LOCALAPPDATA%\WinFPS\backup-<时间戳>.json`

## 已知限制

- 只在 Windows 11 上测过，Windows 10 大部分项可用但未逐项验证
- 部分主板/网卡没有 PCIe 或无线节能子项，对应项会显示失败并跳过，不影响其他项
- 驱动层面的设置（NVIDIA 低延迟模式、AMD Anti-Lag）无法脚本化，请在驱动面板里手动开
