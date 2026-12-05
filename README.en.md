<div align="center">

# WinFPS

**Windows 11 gaming tweaks that show their work — and can undo all of it**

[![Platform](https://img.shields.io/badge/Windows-11-0078D6?logo=windows&logoColor=white)](#)
[![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)](#)
[![Dependencies](https://img.shields.io/badge/dependencies-0-brightgreen)](#)
[![License](https://img.shields.io/badge/license-MIT-blue)](#)

`online games` → latency · `single-player AAA` → frame-time stability · every change logged and reversible

**[中文文档](README.md)**

<img src="docs/preview-check.png" width="820" alt="Health check">

<sub>Measured on one machine: **33 / 100** before → **76 / 100** after the full profile (Win11 Pro · RTX 4050 Laptop · 16 GB)</sub>

</div>

---

## Why not the usual "one-click optimizer"

Most gaming optimizer scripts floating around do the same thing: disable 40 services, delete registry keys nobody understands, install junk, and when your PC breaks you reinstall Windows.

This one does the opposite:

| | Typical optimizer | WinFPS |
|---|---|---|
| What it changed | Black box | Every registry path and value printed |
| Something broke | Reinstall | `-Mode revert` restores everything |
| Justification | Cargo-cult tweak bundle | Each item labelled with impact and real risk |
| Laptops | Desktop settings copied over, fans scream | Detected; battery-draining tweaks skipped |
| Windows Defender | Commonly disabled | **Never** — only folder exclusions |
| System services | Commonly deleted | **Never** — startup type at most, reversible |

## Start in 30 seconds

1. Download this repo (`Code` → `Download ZIP`), extract anywhere
2. Double-click **`双击我-启动.bat`** (self-elevates via UAC)
3. Type `3` + Enter → `Y` + Enter → reboot → play

Done. Regret it? Run again and press `5`.

> Just curious what state your PC is in? Press `4` — read-only, changes nothing.

## Two profiles

**Online games (FPS / MOBA / competitive)** — the goal is lower input latency and network jitter, not a bigger FPS number:

power plan → Ultimate Performance · Game DVR off · forced exclusive fullscreen · mouse acceleration off · TCP Nagle off · network throttling off · MMCSS game task priority · Wi-Fi full power · USB selective suspend off · PCIe link power saving off · background apps off

**Single-player AAA** — the goal is smoothing frame-time spikes; 1% lows matter more than averages:

power plan → Ultimate Performance · hardware-accelerated GPU scheduling on · Game DVR off · Defender exclusions for game folders · forced exclusive fullscreen · MMCSS · background apps off

## Health score first

Before touching anything, `4` prints a 0-100 **game readiness score** with the exact reason for each deduction and where the setting lives:

<img src="docs/preview-aaa.png" width="820" alt="Profile run">

After the full profile the same machine scores 76/100. What's left is stuff software can't fix — VBS, startup items, stale drivers, pagefile policy:

<img src="docs/preview-after.png" width="820" alt="Re-check after optimizing">

## Rollback

Every write snapshots the previous value, its type, and whether it existed at all:

```json
{ "Type": "Reg", "Path": "HKCU:\\Control Panel\\Mouse", "Name": "MouseSpeed",
  "Old": "1", "Existed": true, "OldKind": "String" }
```

`-Mode revert` walks the log backwards, restoring values and deleting the ones that didn't exist before. `powercfg` changes are reverted by duplicating the original power scheme up front.

> Verified round-trip on a real machine: 46 logged changes, **0 failures**, score 76 → 33 → 76, power plan / Game DVR / Nagle all back to their original values.

Backups: `%LOCALAPPDATA%\WinFPS\backup-<timestamp>.json`

## CLI

```powershell
.\WinFPS.ps1                       # interactive menu (recommended)
.\WinFPS.ps1 -Mode net             # online games
.\WinFPS.ps1 -Mode aaa             # single-player
.\WinFPS.ps1 -Mode all             # both
.\WinFPS.ps1 -Mode check           # read-only health report
.\WinFPS.ps1 -Mode all -DryRun     # print what would change, write nothing
.\WinFPS.ps1 -Mode aaa -GamePath "D:\Games\xxx\game.exe"
```

## Advanced (opt-in, real trade-offs)

Fixed pagefile · SysMain off · HVCI off (weakens kernel protection) · VBS off (breaks WSL2/Docker/Sandbox) · per-game fullscreen optimization off

These are behind `-Advanced` because they're not free wins, and pretending otherwise is how these tools lose people's trust.

## What this does NOT do

- Does not disable Windows Defender
- Does not delete services
- Does not change DNS or install drivers
- Does not touch UAC or Windows Update

## FAQ

**Needs anything installed?** No. PowerShell 5.1 ships with Windows 11.

**Antivirus flags it?** It edits the registry, adjusts services and adds AV exclusions — the exact behaviour EDR watches for. The script is 800 lines, all readable. Use `-DryRun` to see exactly what it would do.

**Score still low?** Software can't fix hardware. Enable XMP/EXPO in BIOS, plug in the laptop, confirm you're on the discrete GPU.

**Nothing changed?** GPU scheduling, HVCI and VBS need a reboot. If your GPU is the bottleneck, no script will save you.

## Author

**Masterpotato** · MIT License

If this saved you from reinstalling Windows, a star is the best thanks ⭐
