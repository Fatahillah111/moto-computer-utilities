# Portable USB use

MOTO Computer Utilities is a Windows PowerShell + WPF application. The app does not need a Node.js runtime or a browser.

## Build a USB folder

From a checked-out repository, open Windows PowerShell and run:

```powershell
.\scripts\Build-Portable.ps1 -Destination E:\
```

Replace `E:\` with the USB drive letter. The script creates `E:\MOTO Computer Utilities\`, copies the application, the Winget app catalog, and the one-click launcher.

Open `Run-MOTO.cmd` from the USB drive to start the utility. Windows PowerShell 5.1 and WPF are included with supported Windows versions. Winget is required for app installation and needs internet access.

## Device changes and stored data

The launcher starts the UI without requesting elevation. Individual operations that need administrator rights use the app's existing elevation flow. Review each selected tweak or security change before applying it.

Portable means the program files run from removable storage. Windows settings and security policy changes apply to the computer being serviced. The app's PIN and audit data follow the storage locations implemented by the application; they should not be assumed to travel with the USB drive. Export audit reports and BitLocker recovery keys to a technician-controlled location and protect them appropriately.

Use a restore point before system tweaks. Test rental security policies on a non-critical device before rolling them out.
