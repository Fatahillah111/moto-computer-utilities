# MOTO Computer Utilities

A Windows utility with a graphical interface, built with **PowerShell + WPF** — inspired by
[Chris Titus Tech's WinUtil](https://github.com/ChrisTitusTech/winutil), reimagined with its own
tab set, dark mode, and preset files.

Tabs:

| Tab | What it does |
| --- | --- |
| **Install** | Install / uninstall ~30 curated apps in bulk through Winget |
| **Tweaks** | Essential & performance tweaks (telemetry, Copilot, taskbar, power...) with **Apply / Undo** |
| **Config** | Quick switches: hidden files, file extensions, classic right-click menu, DNS, startup delay |
| **Updates** | Windows Update policy (Default / Security-only / Disable) + update actions |
| **Diagnostic Tools** | msinfo32, resmon, eventvwr, SFC, DISM, chkdsk, network diagnostics, battery reports |
| **Security & Privacy** | Defender scans & status, firewall control, privacy toggles, hardening toggles |

Extras: light/dark **theme toggle**, **preset export/import** (`.moto` JSON files), hybrid
elevation (the GUI opens without admin; actions marked `[Admin]` ask you to restart elevated),
and a live console that streams everything the script does.

## Quick Start

Run the one-liner in Windows PowerShell (elevated or not — heavy actions will tell you):

```powershell
irm https://raw.githubusercontent.com/Fatahillah111/moto-computer-utilities/main/MOTO-Computer-Utilities.ps1 | iex
```

Or download/save the script and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\MOTO-Computer-Utilities.ps1
```

If Windows SmartScreen warns about the download, click *More info → Run anyway*.

## Requirements

- Windows 10 (1809+) or Windows 11
- Windows PowerShell 5.1 (built in)
- [Winget / App Installer](https://aka.ms/getwinget) — only needed for the **Install** tab

## How it works

- All work runs in a **background runspace**; the window never freezes and output streams to
  the console panel at the bottom.
- Tweak rows carry both `Apply` and `Undo` operation lists, so every change is reversible.
- Windows 11-only actions are skipped automatically on Windows 10 (and vice versa).
- A **restore point** button lives in *Diagnostic Tools → Maintenance & Repair* — use it before
  big tweak sessions.

## Customizing the app catalog

When the script sits in a repo/checkout (run with `-File`), it loads
`config/moto-apps.json` instead of the built-in catalog. Edit that file to add your own apps:

```json
{ "Browsers": [ { "Name": "Opera", "Id": "Opera.Opera", "Desc": "Feature-rich browser" } ] }
```

`Id` is the Winget package id (find with `winget search <name>`).

## Presets

Select apps and tweaks, then press **Export Preset** in the footer to save a `.moto` JSON file.
Press **Import Preset** on any machine to re-check the same items — handy for repeat setups.

## Repository layout

```
MOTO-Computer-Utilities.ps1   The whole utility in one script file
config/moto-apps.json         Editable Winget app catalog (optional override)
scripts/moto-release.ps1      Tag + GitHub release helper (uses the gh CLI)
LICENSE                       MIT
```

## Releasing

```powershell
.\scripts\moto-release.ps1 -Tag v1.0.1 -Owner Fatahillah111 -Repo moto-computer-utilities
```

Requires the [GitHub CLI](https://cli.github.com/) (`gh auth login` once).

## Disclaimer

Tweaks modify the registry, services and power settings of *your* PC. Use the Undo buttons,
create a restore point, and test on a non-critical machine first. Provided as-is under the MIT
license.

## Credits

- UI pattern and inspiration: [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil)
- Built and maintained by **Fatahillah111** (MOTO Computer Utilities)
