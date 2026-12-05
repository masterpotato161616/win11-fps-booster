# WinFPS

Windows 10 / 11 gaming script. Two presets, one for online games and one for single-player. It prints every registry path it touches and can undo the whole run.

![ci](https://github.com/masterpotato161616/win11-fps-booster/actions/workflows/ci.yml/badge.svg)

![health check](docs/preview-check.png)

That machine scored 33 before, 76 after the full preset.

## Usage

[Download the zip](https://github.com/masterpotato161616/win11-fps-booster/releases/latest/download/win11-fps-booster.zip), extract, double-click `双击我-启动.bat`. Say yes to the UAC prompt.

Menu:

| key | what |
|---|---|
| 1 | online games, latency |
| 2 | single-player, frame time |
| 3 | both |
| 4 | report only, changes nothing |
| 5 | undo |
| 6 | advanced |
| 7 | free memory |
| 8 | clean C: drive |

Reboot once afterwards. GPU scheduling needs it.

## Windows 10

Same script, branches on the build number and prints it in the banner. Windows 10 2004 and newer get everything; older builds are told to upgrade and the GPU scheduling entry is skipped automatically. Settings hints match the OS you're on, so you won't be sent to a menu that only exists on 11.

Details in [docs/WIN10.md](docs/WIN10.md).

## What the presets change

Online: power plan, Game DVR, exclusive fullscreen, mouse acceleration, TCP Nagle, network throttling, delivery optimization upload, Wi-Fi power saving, USB selective suspend, PCIe link power saving, MMCSS, background apps.

Single-player: power plan, Game DVR, exclusive fullscreen, hardware GPU scheduling, Defender exclusions for game folders, MMCSS, background apps.

Registry paths, impact and risk for each item are in [docs/ACTIONS.md](docs/ACTIONS.md).

Same machine after the full preset:

![after](docs/preview-after.png)

## Free memory

Menu 7. Prints the top memory consumers and available RAM, trims every process working set, then prints available RAM again.

This machine went 6.51 GB to 7.96 GB. That is not extra memory — the pages were pushed to the pagefile and will be faulted back in when used. Running it right before a game doesn't help and can make the first minute stutter. It's for after you close a pile of apps and want the RAM back now.

## Clean C: drive

Menu 8. Scan, list, confirm, delete, then report what was actually freed.

Cleans temp files, Windows Update cache, delivery optimization cache, thumbnail cache, crash dumps, error reports.

Does not touch `Windows.old` (size is reported only), program folders, your documents, or restore points.

The recycle bin is a separate question because it holds things you deleted on purpose. On the CLI you have to pass `-Recycle`.

Full list in [docs/CLEAN.md](docs/CLEAN.md).

## CLI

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

`-DryRun` prints what would change and writes nothing. No dependencies, the PowerShell 5.1 that ships with Windows 11 is enough.

## Undo

Before each write the old value, its type and whether it existed go into `%LOCALAPPDATA%\WinFPS\backup-<timestamp>.json`. Revert walks that log backwards and deletes values that weren't there. Power settings are reverted by duplicating the scheme up front and switching back.

One full round trip on a real machine: 46 records restored, 0 failures, score 76 to 33 and back to 76.

## What it won't do

No disabling Defender. It only adds game folder exclusions. No deleting services, no DNS changes, no drivers, no touching UAC or Windows Update.

## Footprint

One .ps1 file, 53 KB. No dependencies, 60 KB unpacked. No installer, no background service, nothing installed.

| Action | Time |
|---|---|
| Start to menu | 0.5 s |
| Health check | 1.1 s |
| Full dry run | 1.4 s |
| C: scan | 1.7 s |
| Memory trim | 0.7 s |

The speed came from deleting waste: `Get-PhysicalDisk` costs a full second just to print one line saying the disk is an SSD, so it's gone. Startup item count reads the registry instead of WMI. GPU info is queried once per run. The OS build comes from the registry instead of a WMI call on every start.

Uninstall is deleting the folder. The only thing left on the system is the backup JSON in `%LOCALAPPDATA%\WinFPS\`.

## Known limits

- Full write and rollback round trip verified on Windows 11. The Windows 10 branch is verified by build-number simulation only, not on real hardware yet
- Some boards have no PCIe power saving or wireless adapter setting, that entry reports a failure and the rest continues
- Low latency modes in the GPU control panel can't be scripted, set them by hand
- A low score is sometimes a hardware problem. XMP, discrete GPU routing, running on AC power are on you

## Contributing

How to add a tweak is in [CONTRIBUTING.md](CONTRIBUTING.md). For bugs use the issue template and paste what `-Mode check` prints.

## Author

MIT, Masterpotato.
