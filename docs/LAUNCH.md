# 发布备忘

仓库名用 `win11-fps-booster`，About 填：Windows 11 游戏优化，网游/3A 双模式，全部可还原，零依赖。

Topics：`windows-11 gaming fps optimization powershell low-latency`

## HN

标题：

```
Show HN: WinFPS – Windows 11 gaming tweaks that print what they change and can undo it
```

正文：

```
Most Windows "gaming optimizer" scripts do the same thing: disable 40 services,
delete registry keys, and if the machine breaks you reinstall.

This one prints every registry path it's about to write, snapshots the old
value/type/existence into a JSON file, and has a revert mode that walks the log
backwards. It never disables Defender, never deletes a service, never touches
DNS or UAC. Laptops get detected and the battery-draining tweaks are skipped.

Two presets: online games (mouse accel, TCP Nagle, network throttling, Wi-Fi
power saving) and single-player (GPU scheduling, Game DVR, Defender exclusions).

It scores the machine 0-100 first so you can see what's actually wrong. Mine
came out 33 - Game DVR on, power plan on Balanced, GPU scheduling off.

Plain PowerShell 5.1, no dependencies, one .bat to double-click.

The risky ones (HVCI, VBS, pagefile) are opt-in behind an advanced menu because
they're real trade-offs, not free wins. Happy to hear which of the tweaks are
cargo cult.
```

## X

```
Windows optimizer scripts: disable 40 services, delete registry keys, break the PC.

Wrote one that prints every registry path, snapshots the old value, and undoes
the whole run with one command.

online games = latency. single-player = frame time. zero deps, one .bat.

My own machine scored 33/100.
```

## Reddit

- r/Windows11：`Made a Win11 tweaker that logs every change and can undo all of it`
- r/pcgaming：`Tired of sketchy optimizer scripts, so I wrote one that shows its work`
- r/GamingLaptops：重点写自动识别笔记本

正文用 HN 那段去掉 Show HN 前缀。各版块的推广规则不一样，发之前先看置顶。

## 中文

- V2EX 分享创造：`写了个能全部还原的 Win11 游戏优化脚本，顺手加了体检评分`
- 小黑盒 / NGA / 酷安：面向玩家，突出不改坏、能还原、笔记本不乱调
- 少数派：走工具投稿，配 preview-check.png

## 时间

英文渠道挑美西周二到周四上午，中文渠道工作日晚上。仓库先建好、README 带图、Release 打好再发帖。

发出去之后守在评论区。有人报 bug 当场修，顺手补进 README 的已知问题。
