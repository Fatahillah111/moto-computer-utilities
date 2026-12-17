# MOTO Computer Utilities

A Windows utility with a graphical interface, built with **PowerShell + WPF** — inspired by
[Chris Titus Tech's WinUtil](https://github.com/ChrisTitusTech/winutil), reimagined with its own
page set, dark mode, and preset files.

**v1.1.0 ships a redesigned UI** based on the *"MOTO Computer Utilities - Desktop App UI Concept"*
design (Canva): a dark navy **sidebar navigation** with Segoe MDL2 icons, a new **Dashboard**
landing page, white rounded cards on a light gray canvas, and a **blue accent** (#1D5FC2 in light
theme, #3B82F6 in dark theme) replacing the old orange.

Pages:

| Page | What it does |
| --- | --- |
| **Dashboard** | *Scan system* fills the This PC card (device, CPU, RAM, GPU, storage, Windows), System Health score, Protection (Defender + firewall), Windows Update service status, a storage bar, **Quick actions** (Install apps, Clean junk files, Run diagnostics, Review privacy) and a live **Activity log** |
| **Install & Tweaks** | Install / uninstall ~30 curated apps in bulk through Winget (left) + essential & performance tweaks with **Apply / Undo** (right column) |
| **Config & Updates** | Quick switches: hidden files, file extensions, classic right-click menu, DNS, startup delay (left) + Windows Update policy and actions (right column) |
| **Diagnostic Tools** | msinfo32, resmon, eventvwr, SFC, DISM, chkdsk, network diagnostics, battery reports |
| **Security & Privacy** | Laptop Security Manager v7.3 engine (see below) |

### Security & Privacy page

The whole tab runs the ported **Laptop Security Manager v7.3** engine in 7 cards:

1. **Status Dashboard &amp; Master PIN Admin** — live A–H security status (Find My Device, wallpaper
   lock, PC-name lock, account/linked-device lock, anti-tamper + watchdog, auto-login, BitLocker,
   Master PIN) plus *Refresh Status* and a *Kelola Master PIN* popup (Pasang / Ganti / Lepas,
   stored as SHA-256 hash in `HKLM:\SOFTWARE\DeviceGuardLock`).
2. **Identitas Perangkat &amp; Rename OS** — BIOS brand/model/serial read-out and an auto-generated
   device name (`[MODEL]-[5-digit-serial]-[BRANCH]`, max 20 chars) you can edit and apply.
3. **Manajemen Akun &amp; Auto-Login** — set admin password, create a Standard User (with or without
   password), delete protected-listed local accounts, enable/disable auto-login.
4. **Hardening, Find My Device &amp; Anti-Tampering** — P1 STRICT / P2 FLEX presets over 8 policy
   categories (FMD, WALL, NAME, ACCT, SYS, TAMPER, WATCHDOG, NOTICE), one-click FMD sync,
   selective apply, and PIN-protected Unlock All.
5. **BitLocker Drive C:** — TPM 2.0 / WinRE preflight, enable with auto backup of the 48-digit
   recovery key, export to a `RecoveryKeys` folder (or a folder you pick).
6. **1-Click Post-Use Sanitizer** — wipes a signed-out Standard User's personal folders, browser
   data (Edge/Chrome/Brave/Firefox), temp/recents/recycle bin, and Wi-Fi profiles outside the
   whitelist.
7. **Laporan Audit Unit** — exports a print-ready PDF (Edge/Chrome headless, native PDF fallback)
   and/or TXT audit report into the `Audit Unit` folder.

Sensitive actions (Unlock All, account deletion, auto-login, PIN changes) ask for the **Master
PIN** in a PasswordBox dialog (max 3 attempts) before running. Place a `Config-Default.ini` next
to the script to customize defaults (`DefaultStandardUser`, `DeviceNameBranch`, `KeepWifiSSID`,
`LegalNoticeTitle`, ...).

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
  the console panel at the bottom (mirrored in the Dashboard activity log).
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
.\scripts\moto-release.ps1 -Tag v1.1.0 -Owner Fatahillah111 -Repo moto-computer-utilities
```

Requires the [GitHub CLI](https://cli.github.com/) (`gh auth login` once).

## Disclaimer

Tweaks modify the registry, services and power settings of *your* PC. Use the Undo buttons,
create a restore point, and test on a non-critical machine first. Provided as-is under the MIT
license.

## Credits

- UI pattern and inspiration: [ChrisTitusTech/winutil](https://github.com/ChrisTitusTech/winutil)
- Built and maintained by **Fatahillah111** (MOTO Computer Utilities)
