# WinFPS

Gaming tweaker for Windows 10 and 11. Two presets, one for online games and one for single-player. Every change is printed before it happens and can be undone in one command. No service disabling, no Defender shutdown, zero dependencies.

[![ci](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml/badge.svg)](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml)
[![release](https://img.shields.io/github/v/release/masterpotato161616/win11-fps-booster)](https://github.com/masterpotato161616/win11-fps-booster/releases)
[![license](https://img.shields.io/github/license/masterpotato161616/win11-fps-booster)](LICENSE)
[![platform](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6)](https://github.com/masterpotato161616/win11-fps-booster)

![menu](docs/preview-menu.png)

---

## What it is

One PowerShell script covering the parts of Windows that actually affect frame rate and input latency: power plan, Game DVR, exclusive fullscreen, mouse acceleration, TCP Nagle, GPU scheduling, Defender exclusions — 24 items total.

Two things separate it from the usual "optimizer":

1. Every change prints its exact registry path and value first. `-DryRun` shows the whole list without touching anything.
2. Every value is snapshotted before it's written. One command puts all of it back.

There's also a health check that scores the machine 0-100 and tells you what's wrong before you change anything.

No dependencies. The PowerShell 5.1 that ships with Windows is enough.

## Why not the usual optimizer

Most of those scripts disable a screen of services you don't recognise, delete registry keys, and bundle something else in. When the machine breaks you reinstall.

| | Typical optimizer | WinFPS |
|---|---|---|
| What changed | Black box | Every registry path and value printed |
| Rollback | None | Full backup, one command |
| Justification | Cargo cult bundle | Each item labelled with impact and risk |
| Device parity | Desktop settings copied onto laptops | Same set on both, nothing skipped by device type |
| Defender | Often disabled | Never. Game folder exclusions only |
| Services | Often deleted | Never. Startup type at most |

## Three ways to run it

**exe** — download `WinFPS.exe`, double-click, accept the UAC prompt.

**zip** — extract, double-click `双击我-启动.bat`.

**Command line** — `.\WinFPS.ps1`. If it isn't elevated it relaunches itself through UAC.

The exe is a thin wrapper: it unpacks the embedded script next to itself (`WinFPS-<hash>\WinFPS.ps1`) and hands it to PowerShell. Antivirus software may flag that pattern; the zip does exactly the same thing without the wrapper.

## Menu

```
  [1]  online games     lower input latency and network jitter
  [2]  single-player    smoother frame times
  [3]  both             the usual choice
  [4]  check only       read-only report and score
  [5]  undo             back to the original state
  [6]  advanced         five items with real trade-offs
  [7]  free memory      trims working sets
  [8]  clean C:         scan, then confirm, then delete
```

First time: pick 3, reboot once.

## The 24 items

**Both presets:** power plan to Ultimate Performance (falls back to High Performance when the system doesn't expose it), Game DVR off, forced exclusive fullscreen, foreground CPU priority, MMCSS game task priority, system animations off, background apps off.

**Online games:** mouse acceleration off, TCP Nagle off, network throttling off, delivery optimization upload off, Wi-Fi full power and USB selective suspend off, PCIe link power saving off, CPU core parking off. Laptops get the same set — it just costs more battery.

**Single-player:** hardware-accelerated GPU scheduling on, Defender exclusions for game folders.

Registry paths, impact and risk for every item: [docs/ACTIONS.md](docs/ACTIONS.md).

## How it works

What each item changes, why it helps, and what it costs is written up in [docs/HOW.md](docs/HOW.md) (Chinese).

It covers the difference between average frame rate and frame time, the path a frame takes from input to scanout, why Nagle plus delayed ACK feels like "20 ms ping but you shoot late", what HAGS actually accelerates, why `EmptyWorkingSet` isn't "freeing memory", and how the health score weights are chosen.

There's also a section listing **popular tweaks this tool refuses to do** — disabling SysMain, clearing the standby list, switching DNS to 1.1.1.1, disabling IPv6, `useplatformclock true` — with the reasoning for each.

**Advanced, off by default:** fixed pagefile, SysMain off, HVCI off, VBS off, per-game fullscreen optimization off. These have real costs — turning off VBS also kills WSL2 and Docker Desktop — so they live behind `6` and ask one at a time.

## Health check

`4` prints a read-only score and the reason behind each deduction:

![health check](docs/preview-check.png)

Same machine after the full preset:

![after](docs/preview-after.png)

A low score isn't a disaster; it just points at settings with headroom. Hardware limits stay limits.

## Undo

Before each write the old value, its type and whether it existed go into a backup file:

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

Revert walks the log backwards, deletes values that weren't there and restores the rest with their original type. Power settings record the previous `ACSettingIndex`; if the old value can't be read, that item is skipped rather than changed without a way back.

Backups live in `%LOCALAPPDATA%\WinFPS\`.

One full round trip on a real machine: 46 records restored, 0 failures, score 76 → 33 → 76.

## Free memory

Menu `7`. Lists the top memory consumers, trims every process working set, prints available RAM again.

6.51 GB → 7.96 GB on this machine.

That is not extra memory. The pages went to the pagefile and will be faulted back in when used. Running it right before a game doesn't help and can make the first minute stutter. It's for after you close a pile of apps.

## Clean C: drive

Menu `8`. Scan, list, confirm, delete, report what was actually freed.

```
user temp          2.55 GB
Windows Update     1.04 GB   needs admin
thumbnail cache    38.2 MB
recycle bin       27.86 GB

total 29.01 GB, of which 27.86 GB is the recycle bin (not touched by default)
```

Removes temp files, update cache, delivery optimization cache, thumbnail cache, crash dumps, error reports.

Never touches `Windows.old` (reported, not deleted), program folders, your documents, or restore points.

The recycle bin is a separate question because it holds things you deleted on purpose. On the CLI you have to pass `-Recycle`.

Details: [docs/CLEAN.md](docs/CLEAN.md).

## Logs

Every run writes a log to `%LOCALAPPDATA%\WinFPS\logs\`, named with timestamp and mode. The header records version, OS, host and whether it ran elevated; then one line per action:

```
20:19:10  SKIP  power plan -> ultimate    already optimal
20:19:10  OK    sticky keys hotkeys off
20:19:10  FAIL  NIC interrupt moderation  not exposed by this adapter
```

Menu `9` or `-Mode logs` shows the last ten runs and the tail of the newest one.

## The window stays open

When started from the exe or the bat, the window stays open after the run and lists what happened this time. Press Enter to close:

```
  ──────────────────────────────────────────────
   done
     log  C:\Users\you\AppData\Local\WinFPS\logs\winfps-20261205-202541-net.log

     changed 14 items
       ✔  power plan -> ultimate
       ✔  game dvr off
       ...

  ──────────────────────────────────────────────
    press enter to close
```

Failed items are listed separately with the reason. Running from a shell (`.\WinFPS.ps1 -Mode check`) does not pause — the behaviour only applies when launched from the launcher.

## Windows 10

Same script, branches on the build number and prints it in the banner. Windows 10 2004 and newer get everything; older builds are told to upgrade and GPU scheduling is skipped. Settings hints match the OS you're on.

Details: [docs/WIN10.md](docs/WIN10.md).

## CLI

```powershell
.\WinFPS.ps1                  # menu
.\WinFPS.ps1 -Mode net        # online games
.\WinFPS.ps1 -Mode aaa        # single-player
.\WinFPS.ps1 -Mode all        # both
.\WinFPS.ps1 -Mode check      # report only
.\WinFPS.ps1 -Mode revert     # undo
.\WinFPS.ps1 -Mode ram        # memory trim
.\WinFPS.ps1 -Mode disk       # C: cleanup
.\WinFPS.ps1 -Mode backups    # list backups
```

| switch | purpose |
|---|---|
| `-DryRun` | print what would happen, write nothing |
| `-Yes` | skip confirmations |
| `-Advanced` | include the advanced items |
| `-GamePath <exe>` | per-game fullscreen optimization |
| `-Recycle` | include the recycle bin in disk cleanup |
| `-Backup <json>` | revert a specific backup |
| `-NoColor` | disable ANSI colour |

## Layout

```
WinFPS.ps1              main script, 1100 lines, no comments
双击我-启动.bat          double-click launcher with elevation
README.md               Chinese readme
README.en.md            this file
docs/                   action list, cleanup policy, Win10 notes, screenshots
tools/                  test suite, exe builder, screenshot renderer
.github/                CI and issue templates
```

## Internals

- PowerShell 5.1 only, no PS7-only syntax
- Single file, no third-party modules
- Saved as UTF-8 with BOM; without the BOM, 5.1 reads Chinese as GBK and throws parse errors. CI checks this
- The exe is built with the `csc.exe` that ships with .NET Framework — no SDK needed
- OS build comes from the registry, not a WMI call on every start

## Footprint

| | |
|---|---|
| script | 53 KB |
| exe | 61.5 KB |
| zip | 20 KB |

No installer, no background process, no service. Uninstall is deleting the folder; the only thing left behind is the backup JSON in `%LOCALAPPDATA%\WinFPS\`.

| Action | Time |
|---|---|
| Start to menu | 0.5 s |
| Health check | 1.1 s |
| Full dry run | 1.4 s |

## FAQ

**Anything to install?** No. PowerShell 5.1, present since Windows 10 1607.

**Antivirus flags it?** It edits the registry, adjusts services and adds AV exclusions — exactly what EDR watches for, and the exe unpacks a script to disk. The code is readable; use `-DryRun` to preview.

**No difference after applying?** Reboot. GPU scheduling, HVCI and VBS need it. If your GPU is the bottleneck, no script fixes that.

**Can I undo everything?** Yes. Files deleted by the disk cleanup are gone for good, which is why cleanup is a separate menu item.

**Does it disable Defender?** No. Game folder exclusions only.

**Windows 10?** Yes, 2004 and newer in full.

## Known limits

- Full write and rollback round trip verified on Windows 11. The Windows 10 branch is verified by build-number simulation only
- Some boards have no PCIe power saving or wireless adapter setting; that entry reports a failure and the rest continues
- Low latency modes in the GPU control panel can't be scripted
- A low score is sometimes hardware. XMP, discrete GPU routing and running on AC power are on you

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Run `.\tools\test.ps1` before opening a PR — 16 checks, also run in CI.

## License

MIT, Masterpotato.
