# 清理功能说明

两个独立功能，不参与网游 / 3A 那套优化，也不进 `-Mode all`。因为它们的性质和改注册表不一样：清理删掉的东西没有撤销。

## 清理内存

`-Mode ram`，或菜单 `7`。

做的是对每个可访问的进程调 `EmptyWorkingSet`，把工作集里的物理页压回页面文件。前台能看到的是可用内存变多。

实测这台机器：可用 6.51 GB → 7.96 GB，处理 113 个进程，172 个没权限跳过（系统进程）。

要清楚两点：

1. 这不是"释放"内存，是把它挪到硬盘上的页面文件里。程序下次用到还得读回来，那时会有一次缺页。
2. 所以开游戏前做这个没意义，反而可能让进场那几十秒更卡。它的正确用途是：关掉一堆程序之后想立刻把内存还回去，或者内存小的机器准备开大软件之前先腾地方。

不做的事：不清 standby list（需要未文档化的 `NtSetSystemInformation`，稳定性没法保证），不结束任何进程。

## 清理 C 盘

`-Mode disk`，或菜单 `8`。流程是扫描 → 列清单 → 确认 → 删 → 报结果，不会上来就删。

### 会清的东西

| 项目 | 路径 | 要管理员 |
|---|---|---|
| 用户临时文件 | `%TEMP%` | 否 |
| 系统临时文件 | `%SystemRoot%\Temp` | 是 |
| Windows 更新缓存 | `%SystemRoot%\SoftwareDistribution\Download` | 是（会临时停 wuauserv） |
| 传递优化缓存 | `%SystemRoot%\ServiceProfiles\NetworkService\...\DeliveryOptimization` | 是 |
| 缩略图缓存 | `%LOCALAPPDATA%\Microsoft\Windows\Explorer\thumbcache_*.db` | 否 |
| 崩溃转储 | `%SystemRoot%\Minidump`、`%SystemRoot%\MEMORY.DMP` | 是 |
| 错误报告 | `%ProgramData%\Microsoft\Windows\WER\ReportQueue` | 是 |

### 单独确认才清的

**回收站。** 里面是你自己删掉的文件，和缓存不是一回事，默认不动。交互模式下会单独问一次，命令行要显式加 `-Recycle`。

### 不碰的

- `Windows.old`：只在扫描结果里报大小，删它等于放弃回滚系统版本，得你自己决定
- 程序安装目录、用户文档、下载文件夹
- 系统还原点
- 休眠文件（`powercfg /h off` 能删，但会失去休眠）
- WinSxS 组件存储（`DISM /StartComponentCleanup` 能做，但要好几分钟，不在"一键"范围里）

### 删除策略

只删目录里的内容，不删目录本身。被占用的文件直接跳过并计数，不会因为一个文件删不掉就中断整轮。删完对比 C 盘剩余空间，报的是真实释放量，不是估算。

## 为什么这两个不进自动优化

改注册表有备份、能撤回；删文件删了就没了。把它们混进"一键优化"里，用户按一下 3 就会连带清掉缓存，这不符合这个工具"每一步都能退回"的前提。

所以它们是独立入口，且清理前一定要过一次确认。
