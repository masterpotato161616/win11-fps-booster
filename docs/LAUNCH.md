# 首发文案包

> 仓库名建议：`win11-fps-booster`（搜索友好）或 `WinFPS`（好记）
> GitHub About：`Windows 11 游戏帧率优化 · 网游/3A 双模式 · 全部改动可回滚 · 零依赖 by Masterpotato`
> Topics：`windows-11` `gaming` `fps` `optimization` `powershell` `low-latency` `gaming-tools`

---

## Hacker News（Show HN）

标题：

```
Show HN: WinFPS – Windows 11 gaming tweaks that actually tell you what they change, and undo it
```

正文：

```
Every "gaming optimizer" for Windows I've found does the same thing: disables 40 services, deletes
registry keys it doesn't understand, and if your machine breaks you reinstall.

I wanted the opposite. This one:

- prints every registry path and value it's about to write (or -DryRun to only print)
- snapshots the previous value/type/existence before each write into a JSON file
- has `-Mode revert` that walks the log backwards and restores everything
- never disables Defender, never deletes a service, never touches DNS or UAC
- detects laptops and skips the tweaks that just drain your battery

Two profiles: network games (latency: mouse accel off, TCP Nagle off, network throttling off,
Wi-Fi power saving off) vs single-player AAA (frame-time stability: HAGS on, Game DVR off,
Defender exclusions for game folders).

It also gives you a 0-100 "game readiness score" first, so you can see what's actually wrong
before changing anything. My own machine scored 33/100 — Game DVR was on, power plan was Balanced,
GPU scheduling off.

Pure PowerShell 5.1, zero dependencies, one .bat to double-click.

The risky stuff (HVCI, VBS, pagefile) is opt-in behind an Advanced menu because it's a real
tradeoff, not a free win. Would rather people understand that than have a tool that pretends
everything is free.

Feedback on the tweak list welcome — especially if you think one of them is cargo cult.
```

---

## X / Twitter

**英文版：**

```
Windows "optimizer" scripts usually: disable 40 services, delete registry keys, break your PC.

So I built WinFPS:
· 21 tweaks, each one printed with its exact registry path
· every change snapshotted → `-Mode revert` undoes all of it
· 网游 mode = latency · 3A mode = frame-time stability
· 0 deps, one .bat

Scored my own PC 33/100 before fixing it. 🧵
```

**中文版：**

```
网上那些"一键优化游戏"的 bat，跑完你根本不知道它改了什么，出问题只能重装。

我自己写了一个反着来的：
· 每一项改动都打印出注册表路径和值
· 改之前自动快照，一条命令全部还原
· 网游模式抢延迟 / 3A 模式稳帧率
· 零依赖，双击就跑

顺手加了个 0-100 分体检——我自己的机器测出来 33 分。
```

---

## Reddit

- `r/Windows11`：标题 `I made a Win11 gaming optimizer that logs every change and can undo all of it`
- `r/pcgaming`：标题 `Tired of sketchy "gaming optimizer" scripts, so I wrote one that shows its work`
- `r/GamingLaptops`：强调自动识别笔记本、跳过耗电项
- 正文都用 HN 那段，去掉 Show HN 前缀

注意：每个 sub 的自我推广规则不同，发之前看置顶。

---

## 中文社区

- **V2EX**（分享创造节点）：标题「写了个能全部还原的 Win11 游戏优化脚本，顺手加了体检评分」
- **少数派**：走「工具」投稿，配 preview-check.png
- **NGA / 酷安 / 小黑盒**：面向玩家，文案要更直白，突出"不改坏、能还原、笔记本不乱调"

---

## 发布时机

- 英文渠道：美西时间周二至周四 08:00–10:00（HN 的黄金窗口）
- 中文渠道：工作日 20:00–22:00
- GitHub 仓库先建好、README 带图、Release 打 v1.0.0，再发帖——有人点进来看到半成品就走了

## 前 48 小时

1. 发布后 1 小时内**守在评论区**，前几条回复决定帖子能不能活
2. 有人报 bug 就当场修，并在 README 里加进 FAQ
3. 有人问"能不能加 XX"——先判断是不是你自己的使用场景，是就做，不是就记进 issue 说清楚
4. 把帖子链接发到 2-3 个 Discord / 群里请朋友点个 star（**别刷**，GitHub 会隐藏异常增长）
5. 第二天发一条"发布 24 小时数据 + 修了哪些 bug"的 follow-up，能吃到第二波流量
