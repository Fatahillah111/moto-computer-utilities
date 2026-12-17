<#
    MOTO Computer Utilities
    ============================================================================
    A Windows utility with a graphical interface, built with PowerShell + WPF.
    Inspired by Chris Titus Tech's WinUtil.

    UI (v1.1.0, based on the "MOTO Computer Utilities - Desktop App UI Concept"
    design in Canva): dark navy sidebar navigation with a Dashboard landing page.
    Pages:
      1. Dashboard            - This PC specs, system health, protection, updates,
                                storage bar, quick actions, live activity log
      2. Install & Tweaks     - Winget app installs / uninstalls + tweaks (apply / undo)
      3. Config & Updates     - Quick configuration switches + Windows Update policy
      4. Diagnostic Tools     - Built-in Windows diagnostic apps & repairs
      5. Security & Privacy   - Laptop Security Manager v7.3 engine: status dashboard,
                                Master PIN, device rename, accounts & auto-login,
                                hardening presets, BitLocker, post-use sanitizer, audit

    Run from file:
        powershell -ExecutionPolicy Bypass -File .\MOTO-Computer-Utilities.ps1

    Run one-liner:
        irm https://raw.githubusercontent.com/Fatahillah111/moto-computer-utilities/main/MOTO-Computer-Utilities.ps1 | iex

    Requirements: Windows 10 (1809+) / Windows 11, PowerShell 5.1+,
                  Winget (App Installer) for the Install tab.
#>

$script:Version = '1.1.0'

# --- WPF ---------------------------------------------------------------------
try {
    Add-Type -AssemblyName PresentationFramework -ErrorAction Stop
    Add-Type -AssemblyName PresentationCore -ErrorAction Stop
    Add-Type -AssemblyName WindowsBase -ErrorAction Stop
} catch {
    throw 'Unable to load WPF assemblies. This script must run on Windows PowerShell 5.1+.'
}

# --- Environment -------------------------------------------------------------
$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
$script:IsAdmin = $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

$script:Build = 0
try {
    $script:Build = [int](Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -Name 'CurrentBuildNumber' -ErrorAction Stop).CurrentBuildNumber
} catch { }

# --- Application catalog (Winget) --------------------------------------------
$script:AppCatalog = [ordered]@{
    'Browsers' = @(
        @{ Name = 'Google Chrome';     Id = 'Google.Chrome';     Desc = 'Fast web browser by Google' }
        @{ Name = 'Mozilla Firefox';   Id = 'Mozilla.Firefox';   Desc = 'Open-source web browser by Mozilla' }
        @{ Name = 'Brave';             Id = 'Brave.Brave';       Desc = 'Privacy-focused browser with built-in adblock' }
        @{ Name = 'Vivaldi';           Id = 'Vivaldi.Vivaldi';   Desc = 'Highly customizable browser' }
    )
    'Utilities' = @(
        @{ Name = '7-Zip';             Id = '7zip.7zip';                  Desc = 'Free file archiver with high compression' }
        @{ Name = 'PowerToys';         Id = 'Microsoft.PowerToys';        Desc = 'Microsoft power-user tools (FancyZones, etc.)' }
        @{ Name = 'Everything';        Id = 'voidtools.Everything';       Desc = 'Instant filename search' }
        @{ Name = 'ShareX';            Id = 'ShareX.ShareX';             Desc = 'Screenshot capture and sharing' }
        @{ Name = 'qBittorrent';       Id = 'qBittorrent.qBittorrent';   Desc = 'Free BitTorrent client' }
        @{ Name = 'Notepad++';         Id = 'Notepad++.Notepad++';       Desc = 'Lightweight source code editor' }
    )
    'Development' = @(
        @{ Name = 'Visual Studio Code'; Id = 'Microsoft.VisualStudioCode'; Desc = 'Code editor by Microsoft' }
        @{ Name = 'Git';                Id = 'Git.Git';                   Desc = 'Distributed version control' }
        @{ Name = 'Windows Terminal';   Id = 'Microsoft.WindowsTerminal'; Desc = 'Modern multi-tab terminal' }
        @{ Name = 'Python 3.12';        Id = 'Python.Python.3.12';        Desc = 'Python runtime' }
        @{ Name = 'Node.js LTS';        Id = 'OpenJS.NodeJS.LTS';         Desc = 'JavaScript runtime (LTS)' }
    )
    'Productivity' = @(
        @{ Name = 'LibreOffice';        Id = 'TheDocumentFoundation.LibreOffice'; Desc = 'Free office suite' }
        @{ Name = 'Notion';             Id = 'Notion.Notion';             Desc = 'All-in-one workspace and notes' }
        @{ Name = 'Obsidian';           Id = 'Obsidian.Obsidian';         Desc = 'Markdown knowledge base' }
        @{ Name = 'Zoom';               Id = 'Zoom.Zoom';                 Desc = 'Video meetings and chat' }
        @{ Name = 'Slack';              Id = 'Slack.Slack';               Desc = 'Team chat and collaboration' }
        @{ Name = 'Discord';            Id = 'Discord.Discord';           Desc = 'Voice, video and text chat' }
    )
    'Multimedia' = @(
        @{ Name = 'VLC';                Id = 'VideoLAN.VLC';              Desc = 'Plays nearly every media format' }
        @{ Name = 'Spotify';            Id = 'Spotify.Spotify';          Desc = 'Music and podcast streaming' }
        @{ Name = 'Audacity';           Id = 'Audacity.Audacity';        Desc = 'Audio editor and recorder' }
        @{ Name = 'GIMP';               Id = 'GIMP.GIMP';                Desc = 'Image editor and retouching' }
    )
    'Games' = @(
        @{ Name = 'Steam';              Id = 'Valve.Steam';               Desc = 'Game store and launcher' }
        @{ Name = 'GOG Galaxy';         Id = 'GOG.Galaxy';               Desc = 'DRM-free game launcher' }
    )
    'Security Tools' = @(
        @{ Name = 'KeePassXC';          Id = 'KeePassXC.KeePassXC';       Desc = 'Password manager with local vault' }
        @{ Name = 'Malwarebytes';       Id = 'Malwarebytes.Malwarebytes'; Desc = 'On-demand malware scanner' }
    )
}

# If config/moto-apps.json exists next to this script, use it to override the catalog.
if ($PSScriptRoot) {
    $catalogPath = Join-Path $PSScriptRoot 'config\moto-apps.json'
    if (Test-Path -LiteralPath $catalogPath) {
        try {
            $json = Get-Content -LiteralPath $catalogPath -Raw -Encoding UTF8 | ConvertFrom-Json
            $loaded = [ordered]@{}
            foreach ($prop in $json.PSObject.Properties) {
                $apps = @()
                foreach ($app in @($prop.Value)) {
                    $apps += @{ Name = $app.Name; Id = $app.Id; Desc = $app.Desc }
                }
                $loaded[$prop.Name] = $apps
            }
            $script:AppCatalog = $loaded
            $script:ExternalCatalog = $true
        } catch { }
    }
}

# --- Tweaks catalog ----------------------------------------------------------
# Each tweak: Name, Desc, Admin (optional), MinBuild / MaxBuild (optional), Apply ops, Undo ops.
# Op shapes:
#   @{ T='Reg'; Path=...; Name=...; Data=...; VT='DWord'|'String' }   (Data=$null deletes the value)
#   @{ T='Svc'; Name=...; Startup='Disabled'|'Manual'|'Automatic'; Stop=$true }
#   @{ T='Cmd'; S='<powershell command string>' }
$script:TweakCatalog = [ordered]@{
    'Essential Tweaks' = @(
        @{
            Name = 'Disable Telemetry & Diagnostic Data'
            Desc = 'Sets AllowTelemetry to 0 and stops the DiagTrack service'
            Admin = $true
            Apply = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Data = 0; VT = 'DWord' }
                @{ T = 'Svc'; Name = 'DiagTrack'; Startup = 'Disabled'; Stop = $true }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Data = 1; VT = 'DWord' }
                @{ T = 'Svc'; Name = 'DiagTrack'; Startup = 'Manual' }
            )
        }
        @{
            Name = 'Disable Bing & Web Results in Start Menu'
            Desc = 'Stops Windows from searching the web from the Start menu'
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Data = 1; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Data = $null; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Windows Copilot'
            Desc = 'Turns off Copilot and removes its taskbar button (Windows 11)'
            MinBuild = 22000
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowCopilotButton'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot'; Name = 'TurnOffWindowsCopilot'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowCopilotButton'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Hide Widgets from Taskbar'
            Desc = 'Removes the Widgets button from the taskbar (Windows 11)'
            MinBuild = 22000
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarDa'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarDa'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Left-Align Taskbar Icons'
            Desc = 'Aligns taskbar icons to the left like Windows 10 (Windows 11)'
            MinBuild = 22000
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAl'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAl'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Cortana'
            Desc = 'Turns off Cortana via group policy (Windows 10)'
            MaxBuild = 21999
            Admin = $true
            Apply = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowCortana'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search'; Name = 'AllowCortana'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Enable Dark Mode (System & Apps)'
            Desc = 'Switches Windows and apps to the dark color theme'
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'AppsUseLightTheme'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'SystemUsesLightTheme'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'AppsUseLightTheme'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'SystemUsesLightTheme'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Transparency Effects'
            Desc = 'Turns off acrylic / blur effects for a snappier UI'
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Data = 1; VT = 'DWord' }
            )
        }
    )
    'Performance & Power' = @(
        @{
            Name = 'Disable Hibernation & Fast Startup'
            Desc = 'Runs powercfg /hibernate off to save disk space'
            Admin = $true
            Apply = @(
                @{ T = 'Cmd'; S = 'powercfg /hibernate off' }
            )
            Undo = @(
                @{ T = 'Cmd'; S = 'powercfg /hibernate on' }
            )
        }
        @{
            Name = 'Activate High Performance Power Plan'
            Desc = 'Switches the active power scheme to High Performance'
            Admin = $true
            Apply = @(
                @{ T = 'Cmd'; S = 'powercfg /setactive 8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c' }
            )
            Undo = @(
                @{ T = 'Cmd'; S = 'powercfg /setactive 381b4222-f694-41f0-9685-ff5bb260df2e' }
            )
        }
        @{
            Name = 'Disable Xbox Game Bar & DVR'
            Desc = 'Turns off background game capture that costs FPS'
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Data = 0; VT = 'DWord' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Sticky Keys Hotkey'
            Desc = 'Stops the Sticky Keys popup from interrupting games'
            Apply = @(
                @{ T = 'Reg'; Path = 'HKCU:\Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Data = '506'; VT = 'String' }
            )
            Undo = @(
                @{ T = 'Reg'; Path = 'HKCU:\Control Panel\Accessibility\StickyKeys'; Name = 'Flags'; Data = '510'; VT = 'String' }
            )
        }
    )
}

# --- Config items ------------------------------------------------------------
# One-shot switches with Set / Revert buttons. Same op shapes as tweaks.
$script:ConfigItems = @(
    @{
        Name = 'Show Hidden Files'
        Desc = 'Explorer shows hidden files and folders'
        Set = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Hidden'; Data = 1; VT = 'DWord' }
        )
        Revert = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Hidden'; Data = 2; VT = 'DWord' }
        )
    }
    @{
        Name = 'Show File Extensions'
        Desc = 'Explorer shows extensions like .txt and .exe'
        Set = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Data = 0; VT = 'DWord' }
        )
        Revert = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Data = 1; VT = 'DWord' }
        )
    }
    @{
        Name = 'Open Explorer to This PC'
        Desc = 'Explorer starts on This PC instead of Quick Access'
        Set = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LaunchTo'; Data = 1; VT = 'DWord' }
        )
        Revert = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'LaunchTo'; Data = 2; VT = 'DWord' }
        )
    }
    @{
        Name = 'Classic Right-Click Menu'
        Desc = 'Restores the full Windows 10 context menu (Windows 11)'
        MinBuild = 22000
        Set = @(
            @{ T = 'Cmd'; S = 'reg add "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32" /ve /d "" /f' }
            @{ T = 'Cmd'; S = 'Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue' }
        )
        Revert = @(
            @{ T = 'Cmd'; S = 'reg delete "HKCU\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}" /f' }
            @{ T = 'Cmd'; S = 'Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue' }
        )
    }
    @{
        Name = 'Taskbar Clock with Seconds'
        Desc = 'Shows seconds in the taskbar clock (Windows 11)'
        MinBuild = 22000
        Set = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSecondsInSystray'; Data = 1; VT = 'DWord' }
        )
        Revert = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowSecondsInSystray'; Data = 0; VT = 'DWord' }
        )
    }
    @{
        Name = 'Remove App Startup Delay'
        Desc = 'Startup apps launch without the artificial delay'
        Set = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'StartupDelayInMSec'; Data = 0; VT = 'DWord' }
        )
        Revert = @(
            @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Serialize'; Name = 'StartupDelayInMSec'; Data = $null; VT = 'DWord' }
        )
    }
    @{
        Name = 'Set DNS to Cloudflare (1.1.1.1)'
        Desc = 'Faster, privacy-friendly DNS on all active adapters'
        Admin = $true
        Set = @(
            @{ T = 'Cmd'; S = 'Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | Set-DnsClientServerAddress -ServerAddresses 1.1.1.1,1.0.0.1' }
        )
        Revert = @(
            @{ T = 'Cmd'; S = 'Get-NetAdapter | Where-Object { $_.Status -eq "Up" } | Set-DnsClientServerAddress -ResetServerAddresses' }
        )
    }
)

# --- Update policies ---------------------------------------------------------
$script:UpdatePolicies = @(
    @{
        Name = 'Default (Recommended)'
        Desc = 'Standard Windows Update behavior'
        Ops = @(
            @{ T = 'Cmd'; S = 'Remove-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" -Recurse -Force -ErrorAction SilentlyContinue' }
        )
    }
    @{
        Name = 'Security Updates Only'
        Desc = 'Feature updates deferred 365 days, security updates still arrive'
        Ops = @(
            @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DeferFeatureUpdates'; Data = 1; VT = 'DWord' }
            @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate'; Name = 'DeferFeatureUpdatesPeriodInDays'; Data = 365; VT = 'DWord' }
        )
    }
    @{
        Name = 'Disable Windows Updates'
        Desc = 'Turns off automatic updates (not recommended)'
        Ops = @(
            @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'; Name = 'NoAutoUpdate'; Data = 1; VT = 'DWord' }
        )
    }
)

$script:UpdateActions = @(
    @{ Name = 'Check for Updates';   Desc = 'Triggers Windows Update scan';   Ops = @(
        @{ T = 'Cmd'; S = 'Start-Process -FilePath "$env:windir\System32\UsoClient.exe" -ArgumentList "StartInteractiveScan"' }
    ) }
    @{ Name = 'Open Windows Update Settings'; Desc = 'Opens the Settings app'; Proc = 'ms-settings:windowsupdate' }
    @{ Name = 'View Update History';   Desc = 'Opens update history page';     Proc = 'ms-settings:windowsupdate-history' }
    @{ Name = 'Update All Apps (Winget)'; Desc = 'Upgrades every installed app'; Ops = @(
        @{ T = 'Cmd'; S = 'winget upgrade --all --silent --accept-package-agreements --accept-source-agreements' }
    ) }
)

# --- Diagnostic tools --------------------------------------------------------
$script:DiagnosticTools = [ordered]@{
    'System Tools' = @(
        @{ Name = 'System Information';    Desc = 'Hardware and software summary (msinfo32)'; Proc = 'msinfo32' }
        @{ Name = 'Resource Monitor';      Desc = 'CPU, disk, network and memory usage';      Proc = 'resmon' }
        @{ Name = 'Performance Monitor';   Desc = 'Performance counters and data sets';       Proc = 'perfmon' }
        @{ Name = 'Task Manager';          Desc = 'Running processes and usage';              Proc = 'taskmgr' }
        @{ Name = 'Event Viewer';          Desc = 'Windows logs and events';                  Proc = 'eventvwr' }
        @{ Name = 'Device Manager';        Desc = 'Hardware devices and drivers';             Proc = 'devmgmt.msc' }
        @{ Name = 'Services';              Desc = 'Windows services console';                Proc = 'services.msc' }
        @{ Name = 'Disk Management';       Desc = 'Volumes and partitions';                   Proc = 'diskmgmt.msc' }
        @{ Name = 'System Configuration';  Desc = 'Boot and service configuration';          Proc = 'msconfig' }
        @{ Name = 'Disk Cleanup';          Desc = 'Free up disk space';                      Proc = 'cleanmgr' }
    )
    'Maintenance & Repair' = @(
        @{ Name = 'Create Restore Point';  Desc = 'Makes a system restore point before risky changes'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'Enable-ComputerRestore -Drive "$env:SystemDrive\"' }
            @{ T = 'Cmd'; S = 'Checkpoint-Computer -Description "MOTO Utilities Restore Point" -RestorePointType MODIFY_SETTINGS' }
        ) }
        @{ Name = 'System File Checker (SFC)'; Desc = 'Scans and repairs system files'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'sfc /scannow' }
        ) }
        @{ Name = 'DISM Component Repair'; Desc = 'Repairs the Windows component store'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'DISM /Online /Cleanup-Image /RestoreHealth' }
        ) }
        @{ Name = 'Check Disk (C:)';       Desc = 'Online scan of the system drive'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'chkdsk C: /scan' }
        ) }
    )
    'Network' = @(
        @{ Name = 'IP Configuration';     Desc = 'Full ipconfig /all output'; Ops = @(
            @{ T = 'Cmd'; S = 'ipconfig /all' }
        ) }
        @{ Name = 'Flush DNS Cache';       Desc = 'Clears the DNS resolver cache'; Ops = @(
            @{ T = 'Cmd'; S = 'ipconfig /flushdns' }
        ) }
        @{ Name = 'Release / Renew IP';    Desc = 'Requests a new address from DHCP'; Ops = @(
            @{ T = 'Cmd'; S = 'ipconfig /release' }
            @{ T = 'Cmd'; S = 'ipconfig /renew' }
        ) }
        @{ Name = 'Reset Network Stack';    Desc = 'Winsock and TCP/IP reset, reboot required'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'netsh winsock reset' }
            @{ T = 'Cmd'; S = 'netsh int ip reset' }
        ) }
        @{ Name = 'Ping Test';             Desc = 'Tests connectivity to 1.1.1.1'; Ops = @(
            @{ T = 'Cmd'; S = 'ping -n 4 1.1.1.1' }
        ) }
    )
    'Reports' = @(
        @{ Name = 'Battery Report';       Desc = 'HTML battery report saved to Desktop'; Ops = @(
            @{ T = 'Cmd'; S = 'powercfg /batteryreport /output "$env:USERPROFILE\Desktop\moto-battery-report.html"' }
            @{ T = 'Cmd'; S = 'Start-Process "$env:USERPROFILE\Desktop\moto-battery-report.html"' }
        ) }
        @{ Name = 'System Health Summary'; Desc = 'OS, RAM and disk overview in the console'; Ops = @(
            @{ T = 'Cmd'; S = 'Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber, OSArchitecture, LastBootUpTime | Format-List | Out-String' }
            @{ T = 'Cmd'; S = 'Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | Select-Object DeviceID, VolumeName, @{ n = "SizeGB"; e = { [math]::Round($_.Size / 1GB, 1) } }, @{ n = "FreeGB"; e = { [math]::Round($_.FreeSpace / 1GB, 1) } } | Format-Table -AutoSize | Out-String' }
        ) }
    )
}

# --- XAML --------------------------------------------------------------------
$script:Xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="MOTO Computer Utilities" Height="860" Width="1220" MinHeight="660" MinWidth="980"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BgdApp}">
    <Window.Resources>
        <SolidColorBrush x:Key="BgdApp" Color="#F1F4F9"/>
        <SolidColorBrush x:Key="BgdPanel" Color="#FFFFFF"/>
        <SolidColorBrush x:Key="BrdPanel" Color="#E1E7F0"/>
        <SolidColorBrush x:Key="FgPrimary" Color="#1B2B4B"/>
        <SolidColorBrush x:Key="FgSecondary" Color="#64748B"/>
        <SolidColorBrush x:Key="BgdAccent" Color="#1D5FC2"/>
        <SolidColorBrush x:Key="FgAccentText" Color="#FFFFFF"/>
        <SolidColorBrush x:Key="BgdConsole" Color="#101318"/>
        <SolidColorBrush x:Key="FgConsole" Color="#D6DBE3"/>
        <Style TargetType="TextBlock">
            <Setter Property="Foreground" Value="{DynamicResource FgPrimary}"/>
            <Setter Property="TextWrapping" Value="Wrap"/>
        </Style>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="{DynamicResource FgPrimary}"/>
            <Setter Property="Margin" Value="2,8,2,2"/>
            <Setter Property="VerticalAlignment" Value="Center"/>
        </Style>
        <Style TargetType="RadioButton">
            <Setter Property="Foreground" Value="{DynamicResource FgPrimary}"/>
            <Setter Property="Margin" Value="4,6,10,6"/>
        </Style>
        <Style TargetType="Button">
            <Setter Property="Background" Value="{DynamicResource BgdAccent}"/>
            <Setter Property="Foreground" Value="{DynamicResource FgAccentText}"/>
            <Setter Property="Padding" Value="14,7"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
        </Style>
        <Style x:Key="SecondaryButton" TargetType="Button" BasedOn="{StaticResource {x:Type Button}}">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="{DynamicResource FgPrimary}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="BorderBrush" Value="{DynamicResource BrdPanel}"/>
            <Setter Property="FontWeight" Value="Normal"/>
        </Style>
        <Style TargetType="TabControl">
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TabControl">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="232"/>
                                <ColumnDefinition Width="*"/>
                            </Grid.ColumnDefinitions>
                            <Border Grid.Column="0" Background="#0F2148">
                                <DockPanel LastChildFill="True">
                                    <StackPanel DockPanel.Dock="Top" Margin="18,18,18,10">
                                        <Border Width="46" Height="46" CornerRadius="10" Background="#FFFFFF" HorizontalAlignment="Left">
                                            <TextBlock Text="M" FontSize="24" FontWeight="Bold" Foreground="#0F2148" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                        </Border>
                                        <TextBlock Text="MOTO" FontSize="20" FontWeight="Bold" Foreground="#FFFFFF" Margin="0,12,0,0"/>
                                        <TextBlock Text="COMPUTER UTILITIES" FontSize="10" Foreground="#9FB2D8" Margin="0,1,0,0"/>
                                        <TextBlock x:Name="VersionText" Text="v1.0.0" FontSize="10" Foreground="#9FB2D8" Margin="0,6,0,0"/>
                                    </StackPanel>
                                    <StackPanel DockPanel.Dock="Bottom" Margin="18,0,18,16">
                                        <Border x:Name="AdminBadge" CornerRadius="10" Padding="10,4" HorizontalAlignment="Left" Background="#2E9E44">
                                            <TextBlock x:Name="AdminText" Text="Administrator" FontSize="10" Foreground="White" TextWrapping="NoWrap"/>
                                        </Border>
                                    </StackPanel>
                                    <StackPanel IsItemsHost="True" Margin="10,8,10,8"/>
                                </DockPanel>
                            </Border>
                            <Border Grid.Column="1" Background="{DynamicResource BgdApp}">
                                <ContentPresenter ContentSource="SelectedContent" Margin="18,12,12,2"/>
                            </Border>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style TargetType="TabItem">
            <Setter Property="Foreground" Value="#9FB2D8"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TabItem">
                        <Border x:Name="Bd" CornerRadius="8" Padding="12,9" Margin="0,2" Background="Transparent">
                            <ContentPresenter ContentSource="Header" RecognizesAccessKey="True"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="Bd" Property="Background" Value="#2456C4"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <MultiTrigger>
                                <MultiTrigger.Conditions>
                                    <Condition Property="IsMouseOver" Value="True"/>
                                    <Condition Property="IsSelected" Value="False"/>
                                </MultiTrigger.Conditions>
                                <Setter TargetName="Bd" Property="Background" Value="#1B2E5E"/>
                                <Setter Property="Foreground" Value="#D6E0F5"/>
                            </MultiTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>
    <Grid Margin="14,12,14,10">
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
        </Grid.RowDefinitions>
        <Grid Grid.Row="0">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="*"/>
                <ColumnDefinition Width="Auto"/>
            </Grid.ColumnDefinitions>
            <StackPanel Orientation="Vertical" Grid.Column="0" VerticalAlignment="Center">
                <TextBlock x:Name="PageTitle" Text="Dashboard" FontSize="22" FontWeight="Bold"/>
                <TextBlock x:Name="PageDesc" Text="Overview of your PC's core health" FontSize="12" Foreground="{DynamicResource FgSecondary}" Margin="0,1,0,0"/>
            </StackPanel>
            <StackPanel Orientation="Horizontal" Grid.Column="1" VerticalAlignment="Center">
                <Button x:Name="BtnTheme" Content="Toggle Theme" Margin="0,0,8,0" Style="{StaticResource SecondaryButton}"/>
                <Button x:Name="BtnElevate" Content="Restart as Admin" Style="{StaticResource SecondaryButton}"/>
            </StackPanel>
        </Grid>
        <TabControl x:Name="MainTabs" Grid.Row="1" Margin="0,10,0,8" Background="Transparent" BorderThickness="0">
            <TabItem x:Name="TabDash">
                <TabItem.Header>
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE80F;" FontFamily="Segoe MDL2 Assets" FontSize="15" Margin="0,0,10,0" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                        <TextBlock Text="Dashboard" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                    </StackPanel>
                </TabItem.Header>
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel Margin="0,0,4,8">
                        <Grid Margin="0,0,0,10">
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*"/>
                                <ColumnDefinition Width="Auto"/>
                            </Grid.ColumnDefinitions>
                            <Button x:Name="BtnDashScan" Grid.Column="1" Content="Scan system" Padding="20,9" FontWeight="SemiBold" Cursor="Hand"/>
                        </Grid>
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="2.1*"/>
                                <ColumnDefinition Width="14"/>
                                <ColumnDefinition Width="3*"/>
                            </Grid.ColumnDefinitions>
                            <StackPanel Grid.Column="0">
                                <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                                    <StackPanel>
                                        <TextBlock Text="This PC" FontSize="15" FontWeight="Bold" Margin="0,0,0,10"/>
                                        <Grid>
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="110"/>
                                                <ColumnDefinition Width="*"/>
                                            </Grid.ColumnDefinitions>
                                            <Grid.RowDefinitions>
                                                <RowDefinition Height="Auto"/>
                                                <RowDefinition Height="Auto"/>
                                                <RowDefinition Height="Auto"/>
                                                <RowDefinition Height="Auto"/>
                                                <RowDefinition Height="Auto"/>
                                                <RowDefinition Height="Auto"/>
                                            </Grid.RowDefinitions>
                                            <TextBlock Grid.Row="0" Grid.Column="0" Text="Device name" Foreground="{DynamicResource FgSecondary}" Margin="0,3"/>
                                            <TextBlock x:Name="DashName" Grid.Row="0" Grid.Column="1" Text="-" FontWeight="SemiBold" Margin="0,3"/>
                                            <TextBlock Grid.Row="1" Grid.Column="0" Text="Processor" Foreground="{DynamicResource FgSecondary}" Margin="0,3"/>
                                            <TextBlock x:Name="DashCpu" Grid.Row="1" Grid.Column="1" Text="-" FontWeight="SemiBold" Margin="0,3"/>
                                            <TextBlock Grid.Row="2" Grid.Column="0" Text="Memory" Foreground="{DynamicResource FgSecondary}" Margin="0,3"/>
                                            <TextBlock x:Name="DashRam" Grid.Row="2" Grid.Column="1" Text="-" FontWeight="SemiBold" Margin="0,3"/>
                                            <TextBlock Grid.Row="3" Grid.Column="0" Text="Graphics" Foreground="{DynamicResource FgSecondary}" Margin="0,3"/>
                                            <TextBlock x:Name="DashGpu" Grid.Row="3" Grid.Column="1" Text="-" FontWeight="SemiBold" Margin="0,3"/>
                                            <TextBlock Grid.Row="4" Grid.Column="0" Text="Storage" Foreground="{DynamicResource FgSecondary}" Margin="0,3"/>
                                            <TextBlock x:Name="DashStorage" Grid.Row="4" Grid.Column="1" Text="-" FontWeight="SemiBold" Margin="0,3"/>
                                            <TextBlock Grid.Row="5" Grid.Column="0" Text="Windows" Foreground="{DynamicResource FgSecondary}" Margin="0,3"/>
                                            <TextBlock x:Name="DashOs" Grid.Row="5" Grid.Column="1" Text="-" FontWeight="SemiBold" Margin="0,3"/>
                                        </Grid>
                                    </StackPanel>
                                </Border>
                                <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                                    <StackPanel>
                                        <DockPanel Margin="0,0,0,10">
                                            <TextBlock Text="Storage" FontSize="15" FontWeight="Bold"/>
                                            <TextBlock x:Name="TxtDashStorageNote" Text="Run a scan to measure" DockPanel.Dock="Right" HorizontalAlignment="Right" FontSize="11" Foreground="{DynamicResource FgSecondary}"/>
                                        </DockPanel>
                                        <ProgressBar x:Name="DashStorageBar" Height="8" Minimum="0" Maximum="100" Value="0" Foreground="{DynamicResource BgdAccent}" Background="{DynamicResource BrdPanel}"/>
                                    </StackPanel>
                                </Border>
                                <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="16">
                                    <StackPanel>
                                        <TextBlock Text="Quick actions" FontSize="15" FontWeight="Bold" Margin="0,0,0,10"/>
                                        <UniformGrid Columns="2" Rows="2">
                                            <Button x:Name="DashBtnInstall" Margin="0,0,8,8" HorizontalContentAlignment="Left">
                                                <StackPanel Margin="4,2">
                                                    <TextBlock Text="Install apps" FontSize="13" FontWeight="SemiBold"/>
                                                    <TextBlock Text="Open the Install &amp; Tweaks page" FontSize="11" Foreground="{DynamicResource FgSecondary}"/>
                                                </StackPanel>
                                            </Button>
                                            <Button x:Name="DashBtnClean" Margin="8,0,0,8" HorizontalContentAlignment="Left">
                                                <StackPanel Margin="4,2">
                                                    <TextBlock Text="Clean junk files" FontSize="13" FontWeight="SemiBold"/>
                                                    <TextBlock Text="Remove temp files and empty the recycle bin" FontSize="11" Foreground="{DynamicResource FgSecondary}"/>
                                                </StackPanel>
                                            </Button>
                                            <Button x:Name="DashBtnDiag" Margin="0,8,8,0" HorizontalContentAlignment="Left">
                                                <StackPanel Margin="4,2">
                                                    <TextBlock Text="Run diagnostics" FontSize="13" FontWeight="SemiBold"/>
                                                    <TextBlock Text="Quick hardware report to the console" FontSize="11" Foreground="{DynamicResource FgSecondary}"/>
                                                </StackPanel>
                                            </Button>
                                            <Button x:Name="DashBtnPrivacy" Margin="8,8,0,0" HorizontalContentAlignment="Left">
                                                <StackPanel Margin="4,2">
                                                    <TextBlock Text="Review privacy" FontSize="13" FontWeight="SemiBold"/>
                                                    <TextBlock Text="Open Security &amp; Privacy" FontSize="11" Foreground="{DynamicResource FgSecondary}"/>
                                                </StackPanel>
                                            </Button>
                                        </UniformGrid>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                            <StackPanel Grid.Column="2">
                                <UniformGrid Columns="3" Margin="0,0,0,12">
                                    <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="14" Margin="0,0,5,0">
                                        <StackPanel>
                                            <TextBlock Text="System Health" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource FgSecondary}"/>
                                            <TextBlock x:Name="TxtDashHealth" Text="-" FontSize="26" FontWeight="Bold" Margin="0,6,0,2"/>
                                            <ProgressBar x:Name="DashHealthBar" Height="6" Minimum="0" Maximum="100" Value="0" Foreground="{DynamicResource BgdAccent}" Background="{DynamicResource BrdPanel}" Margin="0,6,0,6"/>
                                            <TextBlock x:Name="TxtDashHealthNote" Text="Run a scan to calculate" FontSize="10.5" Foreground="{DynamicResource FgSecondary}"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="14" Margin="6,0,6,0">
                                        <StackPanel>
                                            <TextBlock Text="Protection" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource FgSecondary}"/>
                                            <TextBlock x:Name="TxtDashProt" Text="-" FontSize="26" FontWeight="Bold" Margin="0,6,0,2"/>
                                            <TextBlock x:Name="TxtDashProtNote" Text="Defender and firewall status" FontSize="10.5" Foreground="{DynamicResource FgSecondary}" Margin="0,12,0,0"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="14" Margin="6,0,0,0">
                                        <StackPanel>
                                            <TextBlock Text="Updates" FontSize="12" FontWeight="SemiBold" Foreground="{DynamicResource FgSecondary}"/>
                                            <TextBlock x:Name="TxtDashUpdates" Text="-" FontSize="26" FontWeight="Bold" Margin="0,6,0,2"/>
                                            <TextBlock x:Name="TxtDashUpdNote" Text="Check from the Updates page" FontSize="10.5" Foreground="{DynamicResource FgSecondary}" Margin="0,12,0,0"/>
                                        </StackPanel>
                                    </Border>
                                </UniformGrid>
                                <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="10" Padding="16">
                                    <StackPanel>
                                        <DockPanel Margin="0,0,0,6">
                                            <TextBlock Text="Activity log" FontSize="15" FontWeight="Bold"/>
                                            <TextBlock Text="Full history in Console Output" DockPanel.Dock="Right" HorizontalAlignment="Right" FontSize="10.5" Foreground="{DynamicResource FgSecondary}"/>
                                        </DockPanel>
                                        <TextBlock x:Name="DashLog" Text="Belum ada aktivitas." FontFamily="Consolas" FontSize="10.5" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </Grid>
                    </StackPanel>
                </ScrollViewer>
            </TabItem>
            <TabItem x:Name="TabInstall">
                <TabItem.Header>
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE71D;" FontFamily="Segoe MDL2 Assets" FontSize="15" Margin="0,0,10,0" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                        <TextBlock Text="Install &amp; Tweaks" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                    </StackPanel>
                </TabItem.Header>
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="14"/>
                        <ColumnDefinition Width="330"/>
                    </Grid.ColumnDefinitions>
                    <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="PanelInstall" Margin="0,0,6,8"/>
                    </ScrollViewer>
                    <ScrollViewer Grid.Column="2" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="PanelTweaks" Margin="0,0,0,8"/>
                    </ScrollViewer>
                </Grid>
            </TabItem>
            <TabItem x:Name="TabConfig">
                <TabItem.Header>
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE713;" FontFamily="Segoe MDL2 Assets" FontSize="15" Margin="0,0,10,0" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                        <TextBlock Text="Config &amp; Updates" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                    </StackPanel>
                </TabItem.Header>
                <Grid>
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="14"/>
                        <ColumnDefinition Width="360"/>
                    </Grid.ColumnDefinitions>
                    <ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="PanelConfig" Margin="0,0,6,8"/>
                    </ScrollViewer>
                    <ScrollViewer Grid.Column="2" VerticalScrollBarVisibility="Auto">
                        <StackPanel x:Name="PanelUpdates" Margin="0,0,0,8"/>
                    </ScrollViewer>
                </Grid>
            </TabItem>
            <TabItem x:Name="TabDiag">
                <TabItem.Header>
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE768;" FontFamily="Segoe MDL2 Assets" FontSize="15" Margin="0,0,10,0" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                        <TextBlock Text="Diagnostic Tools" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                    </StackPanel>
                </TabItem.Header>
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelDiag" Margin="0,0,6,8"/>
                </ScrollViewer>
            </TabItem>
            <TabItem x:Name="TabSec">
                <TabItem.Header>
                    <StackPanel Orientation="Horizontal">
                        <TextBlock Text="&#xE72E;" FontFamily="Segoe MDL2 Assets" FontSize="15" Margin="0,0,10,0" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                        <TextBlock Text="Security &amp; Privacy" VerticalAlignment="Center" Foreground="{Binding Foreground, RelativeSource={RelativeSource AncestorType=TabItem}}"/>
                    </StackPanel>
                </TabItem.Header>
                <ScrollViewer VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Padding="12">
                    <StackPanel Margin="0,0,8,12">

                        <!-- Deskripsi Singkat -->
                        <TextBlock Text="Laptop Security &amp; Semi-Auto Deployment Manager v7.3 (Moto Computer). Semua log eksekusi tampil di Console Output di bawah."
                                   FontWeight="SemiBold" FontSize="12" Foreground="{DynamicResource FgSecondary}" Margin="0,0,0,12" TextWrapping="Wrap"/>

                        <!-- CARD 1: STATUS DASHBOARD & MASTER PIN ADMIN -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14" Margin="0,0,0,12">
                            <StackPanel>
                                <DockPanel Margin="0,0,0,10">
                                    <TextBlock Text="1. Status Keamanan &amp; Master PIN Admin" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}" VerticalAlignment="Center"/>
                                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                                        <Button x:Name="BtnSecRefreshStatus" Content="Refresh Status" Padding="12,5" Margin="0,0,6,0"
                                                Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                        <Button x:Name="BtnSecManagePin" Content="Kelola Master PIN" Padding="12,5" Cursor="Hand"/>
                                    </StackPanel>
                                </DockPanel>

                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="16"/>
                                        <ColumnDefinition Width="*"/>
                                    </Grid.ColumnDefinitions>
                                    <Grid.RowDefinitions>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                        <RowDefinition Height="Auto"/>
                                    </Grid.RowDefinitions>

                                    <!-- Kolom Kiri -->
                                    <StackPanel Grid.Row="0" Grid.Column="0" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[A] Find My Device: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusFMD" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="1" Grid.Column="0" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[B] Wallpaper Lock: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusWall" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="2" Grid.Column="0" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[C] Kunci Nama PC: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusNamePC" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="3" Grid.Column="0" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[D] Akun &amp; LinkedDev: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusAcct" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="4" Grid.Column="0" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="Internet: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusInternet" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>

                                    <!-- Kolom Kanan -->
                                    <StackPanel Grid.Row="0" Grid.Column="2" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[E] Anti-Tamper/WD: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusTamper" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="1" Grid.Column="2" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[F] Auto-Login User: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusAutoLogin" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="2" Grid.Column="2" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[G] BitLocker (C:): " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusBitLocker" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="3" Grid.Column="2" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="[H] Master PIN Admin: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusPin" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                    <StackPanel Grid.Row="4" Grid.Column="2" Orientation="Horizontal" Margin="0,2">
                                        <TextBlock Text="Serial / Build OS: " FontWeight="SemiBold" Width="150"/>
                                        <TextBlock x:Name="TxtStatusSerialBuild" Text="-" Foreground="{DynamicResource FgSecondary}"/>
                                    </StackPanel>
                                </Grid>
                            </StackPanel>
                        </Border>

                        <!-- CARD 2: IDENTITAS PERANGKAT & RENAME OS -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14" Margin="0,0,0,12">
                            <StackPanel>
                                <TextBlock Text="2. Identitas Perangkat &amp; Rename OS (Maks. 20 Karakter)" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}" Margin="0,0,0,8"/>
                                <TextBlock x:Name="TxtDeviceInfoLine" Text="Merk/Model: - | Serial: - | Nama Aktif: -" Foreground="{DynamicResource FgSecondary}" FontSize="12" Margin="0,0,0,8"/>

                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="Auto"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Nama OS Baru:" VerticalAlignment="Center" Margin="0,0,10,0" FontWeight="SemiBold"/>
                                    <TextBox x:Name="TxtNewDeviceName" Grid.Column="1" Height="28" VerticalContentAlignment="Center" Padding="6,0"
                                             MaxLength="20" Margin="0,0,10,0"/>
                                    <Button x:Name="BtnSecRenamePc" Grid.Column="2" Content="Terapkan Rename PC" Padding="14,5" Cursor="Hand"/>
                                </Grid>
                                <TextBlock Text="*Perubahan nama komputer akan aktif setelah laptop di-restart." FontSize="11" Foreground="{DynamicResource FgSecondary}" Margin="0,4,0,0"/>
                            </StackPanel>
                        </Border>

                        <!-- CARD 3: MANAJEMEN AKUN & AUTO-LOGIN -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14" Margin="0,0,0,12">
                            <StackPanel>
                                <TextBlock Text="3. Manajemen Akun Lokal &amp; Auto-Login" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}" Margin="0,0,0,10"/>

                                <!-- Set Password Admin -->
                                <Grid Margin="0,0,0,8">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="150"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="10"/>
                                        <ColumnDefinition Width="160"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Password Admin:" VerticalAlignment="Center" FontWeight="SemiBold"/>
                                    <PasswordBox x:Name="PwdAdminNew" Grid.Column="1" Height="28" VerticalContentAlignment="Center" Padding="6,0"/>
                                    <Button x:Name="BtnSecSetAdminPwd" Grid.Column="3" Content="Set Password Admin" Height="28"
                                            Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                </Grid>

                                <!-- Buat Standard User -->
                                <Grid Margin="0,0,0,8">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="150"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="8"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="10"/>
                                        <ColumnDefinition Width="160"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Buat Standard User:" VerticalAlignment="Center" FontWeight="SemiBold"/>
                                    <TextBox x:Name="TxtNewStdUser" Grid.Column="1" Height="28" VerticalContentAlignment="Center" Padding="6,0" ToolTip="Username"/>
                                    <PasswordBox x:Name="PwdNewStdUser" Grid.Column="3" Height="28" VerticalContentAlignment="Center" Padding="6,0" ToolTip="Password (opsional - kosongkan untuk tanpa password)"/>
                                    <Button x:Name="BtnSecCreateStdUser" Grid.Column="5" Content="Buat Standard User" Height="28" Cursor="Hand"/>
                                </Grid>

                                <!-- Hapus Akun Lokal -->
                                <Grid Margin="0,0,0,8">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="150"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="10"/>
                                        <ColumnDefinition Width="160"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Hapus Akun Lokal:" VerticalAlignment="Center" FontWeight="SemiBold"/>
                                    <ComboBox x:Name="CmbDeleteUser" Grid.Column="1" Height="28" VerticalContentAlignment="Center"
                                              ToolTip="Daftar akun yang boleh dihapus (akun sistem, akun aktif, dan Admin terakhir dilindungi)"/>
                                    <Button x:Name="BtnSecDeleteUser" Grid.Column="3" Content="Hapus Akun Terpilih" Height="28"
                                            Background="#FEE2E2" BorderBrush="#FCA5A5" Foreground="#991B1B" FontWeight="SemiBold" Cursor="Hand"/>
                                </Grid>

                                <!-- Auto-Login Standard User -->
                                <Grid Margin="0,4,0,0">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="150"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="8"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="10"/>
                                        <ColumnDefinition Width="78"/>
                                        <ColumnDefinition Width="4"/>
                                        <ColumnDefinition Width="78"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Auto-Login User:" VerticalAlignment="Center" FontWeight="SemiBold"/>
                                    <ComboBox x:Name="CmbAutoLoginUser" Grid.Column="1" Height="28" VerticalContentAlignment="Center"/>
                                    <PasswordBox x:Name="PwdAutoLogin" Grid.Column="3" Height="28" VerticalContentAlignment="Center" Padding="6,0" ToolTip="Password akun (kosongkan jika tanpa password)"/>
                                    <Button x:Name="BtnSecAutoLoginOn" Grid.Column="5" Content="Aktifkan" Height="28"
                                            Background="#DCFCE7" BorderBrush="#86EFAC" Foreground="#166534" FontWeight="SemiBold" Cursor="Hand"/>
                                    <Button x:Name="BtnSecAutoLoginOff" Grid.Column="7" Content="Matikan" Height="28"
                                            Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                </Grid>
                            </StackPanel>
                        </Border>

                        <!-- CARD 4: HARDENING, FIND MY DEVICE & ANTI-TAMPERING -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14" Margin="0,0,0,12">
                            <StackPanel>
                                <DockPanel Margin="0,0,0,8">
                                    <TextBlock Text="4. Hardening Kebijakan, Find My Device &amp; Anti-Tampering" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}" VerticalAlignment="Center"/>
                                    <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                                        <Button x:Name="BtnPresetStrict" Content="Preset P1: STRICT" Padding="10,4" Margin="0,0,6,0"
                                                Background="#FEF3C7" BorderBrush="#F59E0B" Foreground="#92400E" FontWeight="SemiBold" Cursor="Hand"/>
                                        <Button x:Name="BtnPresetFlex" Content="Preset P2: FLEX" Padding="10,4"
                                                Background="#E0F2FE" BorderBrush="#38BDF8" Foreground="#075985" FontWeight="SemiBold" Cursor="Hand"/>
                                    </StackPanel>
                                </DockPanel>

                                <UniformGrid Columns="2" Margin="0,0,0,10">
                                    <CheckBox x:Name="ChkPolFMD" Content="[FMD] Find My Device &amp; Location (ON &amp; Hidden)" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolWALL" Content="[WALL] Wallpaper &amp; Lock Screen (Sinkron &amp; Kunci)" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolNAME" Content="[NAME] Kunci Nama PC (Sembunyikan About)" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolACCT" Content="[ACCT] Akun, Linked Devices &amp; Browser SSO" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolSYS" Content="[SYS] Reset PC, Dev Mode &amp; Jam (CMD Aktif)" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolTAMPER" Content="[TAMPER] Blokir Regedit Std User &amp; NoAutoRun" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolWATCHDOG" Content="[WATCHDOG] Auto-Sync Lokasi Tiap Online" IsChecked="True" Margin="0,4"/>
                                    <CheckBox x:Name="ChkPolNOTICE" Content="[NOTICE] Pesan Kepemilikan di Layar Login" IsChecked="False" Margin="0,4"/>
                                </UniformGrid>

                                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                                    <Button x:Name="BtnSecActivateFMD" Content="Aktifkan &amp; Sync FMD" Padding="12,6" Margin="0,0,8,0"
                                            Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                    <Button x:Name="BtnSecApplyPolicies" Content="Terapkan Kebijakan Terpilih" Padding="14,6" Margin="0,0,8,0" Cursor="Hand"/>
                                    <Button x:Name="BtnSecUnlockAll" Content="Unlock All (Buka Semua Kunci)" Padding="12,6"
                                            Background="#FEE2E2" BorderBrush="#FCA5A5" Foreground="#991B1B" FontWeight="SemiBold" Cursor="Hand"/>
                                </StackPanel>
                            </StackPanel>
                        </Border>

                        <!-- CARD 5: BITLOCKER DRIVE C: & BACKUP KEY -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14" Margin="0,0,0,12">
                            <DockPanel>
                                <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                                    <TextBlock Text="5. BitLocker Drive C: &amp; Backup Recovery Key" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}"/>
                                    <TextBlock x:Name="TxtBitLockerDetail" Text="TPM 2.0: - | WinRE: - | Status C: -" Foreground="{DynamicResource FgSecondary}" FontSize="12" Margin="0,4,0,0"/>
                                </StackPanel>
                                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                                    <Button x:Name="BtnSecExportBLKey" Content="Ekspor Recovery Key (.txt)" Padding="12,6" Margin="0,0,8,0"
                                            Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                    <Button x:Name="BtnSecEnableBL" Content="Aktifkan BitLocker + Backup" Padding="12,6" Cursor="Hand"/>
                                </StackPanel>
                            </DockPanel>
                        </Border>

                        <!-- CARD 6: 1-CLICK POST-USE SANITIZER -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14" Margin="0,0,0,12">
                            <StackPanel>
                                <TextBlock Text="6. 1-Click Post-Use Sanitizer (Pembersih Jejak Pengguna)" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}" Margin="0,0,0,8"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="150"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="10"/>
                                        <ColumnDefinition Width="150"/>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="10"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBlock Grid.Column="0" Text="Akun Standard User:" VerticalAlignment="Center" FontWeight="SemiBold"/>
                                    <ComboBox x:Name="CmbSanitizeUser" Grid.Column="1" Height="28" VerticalContentAlignment="Center"/>
                                    <TextBlock Grid.Column="3" Text="Wi-Fi Whitelist:" VerticalAlignment="Center" FontWeight="SemiBold"/>
                                    <TextBox x:Name="TxtWifiWhitelist" Grid.Column="4" Height="28" VerticalContentAlignment="Center" Padding="6,0"
                                             ToolTip="Profil Wi-Fi di luar daftar ini akan dihapus. Pisahkan dengan koma jika lebih dari 1"/>
                                    <Button x:Name="BtnSecSanitize" Grid.Column="6" Content="Bersihkan Jejak" Padding="14,5" Height="28" Cursor="Hand"/>
                                </Grid>
                                <TextBlock Text="*Target harus akun Standard User dan sudah Sign Out (tidak sedang aktif)." FontSize="11" Foreground="{DynamicResource FgSecondary}" Margin="0,4,0,0"/>
                            </StackPanel>
                        </Border>

                        <!-- CARD 7: EKSPOR LAPORAN AUDIT UNIT -->
                        <Border Background="{DynamicResource BgdPanel}" BorderBrush="{DynamicResource BrdPanel}" BorderThickness="1" CornerRadius="6" Padding="14">
                            <DockPanel>
                                <StackPanel DockPanel.Dock="Left" VerticalAlignment="Center">
                                    <TextBlock Text="7. Ekspor Laporan Audit Unit" FontSize="14" FontWeight="Bold" Foreground="{DynamicResource FgPrimary}"/>
                                    <TextBlock Text="Simpan hasil pemeriksaan spesifikasi &amp; status keamanan ke folder 'Audit Unit'." Foreground="{DynamicResource FgSecondary}" FontSize="12" Margin="0,2,0,0"/>
                                </StackPanel>
                                <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
                                    <Button x:Name="BtnSecExportPDF" Content="Ekspor PDF" Padding="14,6" Margin="0,0,8,0" Cursor="Hand"/>
                                    <Button x:Name="BtnSecExportTXT" Content="Ekspor TXT" Padding="14,6" Margin="0,0,8,0"
                                            Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                    <Button x:Name="BtnSecExportBoth" Content="Buat Keduanya" Padding="14,6"
                                            Style="{StaticResource SecondaryButton}" Cursor="Hand"/>
                                </StackPanel>
                            </DockPanel>
                        </Border>

                    </StackPanel>
                </ScrollViewer>
            </TabItem>
        </TabControl>
        <StackPanel Grid.Row="2">
            <TextBlock Text="Console Output" FontSize="11" Foreground="{DynamicResource FgSecondary}" Margin="0,0,0,4"/>
            <TextBox x:Name="OutputBox" Height="150" IsReadOnly="True" FontFamily="Consolas" FontSize="12"
                     Background="{DynamicResource BgdConsole}" Foreground="{DynamicResource FgConsole}"
                     VerticalScrollBarVisibility="Auto" TextWrapping="Wrap" BorderThickness="1"
                     BorderBrush="{DynamicResource BrdPanel}"/>
        </StackPanel>
        <DockPanel Grid.Row="3" Margin="0,10,0,0">
            <TextBlock x:Name="StatusText" Text="Ready" FontSize="11" Foreground="{DynamicResource FgSecondary}" DockPanel.Dock="Left" VerticalAlignment="Center"/>
            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="BtnExport" Content="Export Preset" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0"/>
                <Button x:Name="BtnImport" Content="Import Preset" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0"/>
                <Button x:Name="BtnClear" Content="Clear Console" Style="{StaticResource SecondaryButton}"/>
            </StackPanel>
        </DockPanel>
    </Grid>
</Window>
'@

# --- Load window & shared state ----------------------------------------------
try {
    [xml]$xamlDoc = $script:Xaml
    $reader = New-Object System.Xml.XmlNodeReader $xamlDoc
    $window = [System.Windows.Markup.XamlReader]::Load($reader)
} catch {
    throw "Unable to load XAML UI: $($_.Exception.Message)"
}

$sync = [hashtable]::Synchronized(@{})
$sync.Window = $window
$sync.OutputBox = $window.FindName('OutputBox')
$sync.StatusText = $window.FindName('StatusText')
$sync.OutputQueue = [System.Collections.Queue]::Synchronized((New-Object System.Collections.Queue))
$sync.TaskQueue = [System.Collections.Queue]::Synchronized((New-Object System.Collections.Queue))
$sync.ActivityLog = [System.Collections.ArrayList]::Synchronized((New-Object System.Collections.ArrayList))
$sync.Busy = $false
$sync.ExitRunner = $false
$sync.AppChecks = @{}
$sync.TweakChecks = @{}
$sync.IsAdmin = $script:IsAdmin
$secScriptDir = $null
if ($PSScriptRoot) { $secScriptDir = $PSScriptRoot } elseif ($PSCommandPath) { $secScriptDir = Split-Path -Parent $PSCommandPath }
if (-not $secScriptDir) { $secScriptDir = 'C:\ProgramData\MOTO' }

function Get-MotoWinPart([string]$name) {
    # Window namescope first; fall back to the TabControl template namescope
    # (sidebar chrome like VersionText/AdminBadge lives inside that ControlTemplate,
    # so $window.FindName cannot see it).
    $el = $window.FindName($name)
    if ($el) { return $el }
    try {
        $tc = $window.FindName('MainTabs')
        if ($tc) {
            [void]$tc.ApplyTemplate()
            if ($tc.Template) { return $tc.Template.FindName($name, $tc) }
        }
    } catch { }
    return $null
}

$verText = Get-MotoWinPart 'VersionText'
if ($verText) { $verText.Text = "v$($script:Version) - Windows 10 & 11" }

function Write-MotoOutput([string]$line) {
    $sync.OutputQueue.Enqueue( ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $line) )
}

# --- Theme -------------------------------------------------------------------
$script:Themes = @{
    light = @{
        'BgdApp'      = '#F1F4F9'
        'BgdPanel'    = '#FFFFFF'
        'BrdPanel'    = '#E1E7F0'
        'FgPrimary'   = '#1B2B4B'
        'FgSecondary' = '#64748B'
        'BgdAccent'   = '#1D5FC2'
        'FgAccentText' = '#FFFFFF'
        'BgdConsole'  = '#101318'
        'FgConsole'   = '#D6DBE3'
    }
    dark = @{
        'BgdApp'      = '#151A24'
        'BgdPanel'    = '#1E2534'
        'BrdPanel'    = '#323B4F'
        'FgPrimary'   = '#E8EAF0'
        'FgSecondary' = '#98A0B0'
        'BgdAccent'   = '#3B82F6'
        'FgAccentText' = '#FFFFFF'
        'BgdConsole'  = '#0B0D11'
        'FgConsole'   = '#C9D1DC'
    }
}
$script:CurrentTheme = 'light'

function Set-MotoTheme([string]$name) {
    $map = $script:Themes[$name]
    if (-not $map) { return }
    foreach ($key in @($map.Keys)) {
        $brush = $window.Resources[$key]
        if ($brush) {
            $brush.Color = [System.Windows.Media.ColorConverter]::ConvertFromString($map[$key])
        }
    }
}

# --- UI helper functions -----------------------------------------------------
function New-MotoGroup([string]$title, $parent) {
    $border = New-Object System.Windows.Controls.Border
    $border.CornerRadius = New-Object System.Windows.CornerRadius 6
    $border.Padding = New-Object System.Windows.Thickness 14
    $border.Margin = New-Object System.Windows.Thickness 0,10,0,10
    $border.BorderThickness = New-Object System.Windows.Thickness 1
    $border.SetResourceReference([System.Windows.Controls.Border]::BorderBrushProperty, 'BrdPanel')
    $border.SetResourceReference([System.Windows.Controls.Border]::BackgroundProperty, 'BgdPanel')
    $panel = New-Object System.Windows.Controls.StackPanel
    $titleBlock = New-Object System.Windows.Controls.TextBlock
    $titleBlock.Text = $title
    $titleBlock.FontSize = 15
    $titleBlock.FontWeight = [System.Windows.FontWeights]::SemiBold
    $titleBlock.Margin = New-Object System.Windows.Thickness 0,0,0,8
    $panel.Children.Add($titleBlock) | Out-Null
    $border.Child = $panel
    $border.Tag = $panel
    $parent.Children.Add($border) | Out-Null
    return $panel
}

function New-MotoCheck([string]$name, [string]$desc, [string]$tip) {
    $cb = New-Object System.Windows.Controls.CheckBox
    $sp = New-Object System.Windows.Controls.StackPanel
    $t1 = New-Object System.Windows.Controls.TextBlock
    $t1.Text = $name
    $t1.FontSize = 13
    $t1.FontWeight = [System.Windows.FontWeights]::SemiBold
    $t1.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $t2 = New-Object System.Windows.Controls.TextBlock
    $t2.Text = $desc
    $t2.FontSize = 11
    $t2.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $t2.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'FgSecondary')
    $sp.Children.Add($t1) | Out-Null
    $sp.Children.Add($t2) | Out-Null
    $cb.Content = $sp
    if ($tip) { $cb.ToolTip = $tip }
    return $cb
}

function New-MotoHint([string]$text, $parent) {
    $tb = New-Object System.Windows.Controls.TextBlock
    $tb.Text = $text
    $tb.FontSize = 11
    $tb.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $tb.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'FgSecondary')
    $tb.Margin = New-Object System.Windows.Thickness 0,2,0,2
    $parent.Children.Add($tb) | Out-Null
}

function New-MotoRow($item, $parent) {
    # Config / security toggle row: [name+desc] [Set] [Revert]
    $row = New-Object System.Windows.Controls.Grid
    $cd1 = New-Object System.Windows.Controls.ColumnDefinition
    $cd2 = New-Object System.Windows.Controls.ColumnDefinition
    $cd2.Width = [System.Windows.GridLength]::Auto
    $row.ColumnDefinitions.Add($cd1) | Out-Null
    $row.ColumnDefinitions.Add($cd2) | Out-Null
    $row.Margin = New-Object System.Windows.Thickness 0,6,0,6

    $left = New-Object System.Windows.Controls.StackPanel
    $t1 = New-Object System.Windows.Controls.TextBlock
    $t1.Text = $item.Name
    $t1.FontSize = 13
    $t1.FontWeight = [System.Windows.FontWeights]::SemiBold
    $t1.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $t2 = New-Object System.Windows.Controls.TextBlock
    $t2.Text = $item.Desc
    $t2.FontSize = 11
    $t2.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $t2.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'FgSecondary')
    $left.Children.Add($t1) | Out-Null
    $left.Children.Add($t2) | Out-Null
    $left.Margin = New-Object System.Windows.Thickness 0,0,14,0
    [System.Windows.Controls.Grid]::SetColumn($left, 0)
    $row.Children.Add($left) | Out-Null

    $right = New-Object System.Windows.Controls.StackPanel
    $right.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $btnSet = New-Object System.Windows.Controls.Button
    $btnSet.Content = 'Set'
    $btnSet.Padding = New-Object System.Windows.Thickness 14,5,14,5
    $btnSet.Margin = New-Object System.Windows.Thickness 0,0,6,0
    $btnSet.Add_Click({
        $sync.TaskQueue.Enqueue(@{
            Kind = 'Ops'
            Label = ($item.Name + ' (Set)')
            Ops = $item.Set
            AdminRequired = [bool]$item.Admin
            MinBuild = $item.MinBuild
        })
        Write-MotoOutput ('Queued: ' + $item.Name + ' (Set)')
    }.GetNewClosure())
    $btnRev = New-Object System.Windows.Controls.Button
    $btnRev.Content = 'Revert'
    $btnRev.Padding = New-Object System.Windows.Thickness 14,5,14,5
    $btnRev.Background = [System.Windows.Media.Brushes]::Transparent
    $btnRev.SetResourceReference([System.Windows.Controls.Control]::BorderBrushProperty, 'BrdPanel')
    $btnRev.SetResourceReference([System.Windows.Controls.Control]::ForegroundProperty, 'FgPrimary')
    $btnRev.FontWeight = [System.Windows.FontWeights]::Normal
    $btnRev.Add_Click({
        $sync.TaskQueue.Enqueue(@{
            Kind = 'Ops'
            Label = ($item.Name + ' (Revert)')
            Ops = $item.Revert
            AdminRequired = [bool]$item.Admin
            MinBuild = $item.MinBuild
        })
        Write-MotoOutput ('Queued: ' + $item.Name + ' (Revert)')
    }.GetNewClosure())
    $right.Children.Add($btnSet) | Out-Null
    $right.Children.Add($btnRev) | Out-Null
    [System.Windows.Controls.Grid]::SetColumn($right, 1)
    $row.Children.Add($right) | Out-Null

    $parent.Children.Add($row) | Out-Null
}

function New-MotoToolButton($tool, $parent) {
    # Two-line tool button (secondary style) that queues a task on click.
    $btn = New-Object System.Windows.Controls.Button
    $btn.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
    $btn.HorizontalContentAlignment = [System.Windows.HorizontalAlignment]::Left
    $btn.Margin = New-Object System.Windows.Thickness 4,2,4,6
    $btn.Padding = New-Object System.Windows.Thickness 10,8,10,8
    $desc = $tool.Desc
    if ($tool.Admin)     { $desc = "$desc [Admin]" }
    if ($tool.MinBuild)  { $desc = "$desc [Win 11]" }
    $sp = New-Object System.Windows.Controls.StackPanel
    $t1 = New-Object System.Windows.Controls.TextBlock
    $t1.Text = $tool.Name
    $t1.FontSize = 13
    $t1.FontWeight = [System.Windows.FontWeights]::SemiBold
    $t1.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $t2 = New-Object System.Windows.Controls.TextBlock
    $t2.Text = $desc
    $t2.FontSize = 11
    $t2.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $t2.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'FgSecondary')
    $sp.Children.Add($t1) | Out-Null
    $sp.Children.Add($t2) | Out-Null
    $btn.Content = $sp
    $btn.Add_Click({
        if ($tool.Proc) {
            $sync.TaskQueue.Enqueue(@{ Kind = 'Proc'; Label = $tool.Name; Path = $tool.Proc })
            Write-MotoOutput ('Launching: ' + $tool.Name)
        } else {
            $sync.TaskQueue.Enqueue(@{
                Kind = 'Ops'
                Label = $tool.Name
                Ops = $tool.Ops
                AdminRequired = [bool]$tool.Admin
                MinBuild = $tool.MinBuild
            })
            Write-MotoOutput ('Queued: ' + $tool.Name)
        }
    }.GetNewClosure())
    $parent.Children.Add($btn) | Out-Null
}

# --- Tab builders --------------------------------------------------------------
function Invoke-MotoBuildInstallTab {
    $root = $window.FindName('PanelInstall')
    $bar = New-Object System.Windows.Controls.StackPanel
    $bar.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $bar.Margin = New-Object System.Windows.Thickness 0,0,0,4
    $rbInstall = New-Object System.Windows.Controls.RadioButton
    $rbInstall.Content = 'Install'
    $rbInstall.GroupName = 'AppMode'
    $rbInstall.IsChecked = $true
    $rbUninstall = New-Object System.Windows.Controls.RadioButton
    $rbUninstall.Content = 'Uninstall'
    $rbUninstall.GroupName = 'AppMode'
    $rbUninstall.Margin = New-Object System.Windows.Thickness 0,0,16,0
    $go = New-Object System.Windows.Controls.Button
    $go.Content = 'Run Selected Apps'
    $go.Add_Click({
        $mode = 'Install'
        if (-not $sync.RadioInstall.IsChecked) { $mode = 'Uninstall' }
        $ids = @()
        foreach ($k in @($sync.AppChecks.Keys)) {
            if ($sync.AppChecks[$k].IsChecked) { $ids += $k }
        }
        if ($ids.Count -eq 0) {
            Write-MotoOutput 'No apps selected.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'Apps'; Mode = $mode; Ids = $ids })
        Write-MotoOutput ('Queued {0} of {1} app(s): {2}' -f $mode, $ids.Count, ($ids -join ', '))
    })
    $bar.Children.Add($rbInstall) | Out-Null
    $bar.Children.Add($rbUninstall) | Out-Null
    $bar.Children.Add($go) | Out-Null
    $root.Children.Add($bar) | Out-Null
    $sync.RadioInstall = $rbInstall
    New-MotoHint 'Apps install silently through Winget (App Installer). Uninstall removes them the same way.' $root

    foreach ($cat in @($script:AppCatalog.Keys)) {
        $group = New-MotoGroup $cat $root
        $header = New-Object System.Windows.Controls.StackPanel
        $header.Orientation = [System.Windows.Controls.Orientation]::Horizontal
        $header.Margin = New-Object System.Windows.Thickness 0,0,0,4
        $spacer = New-Object System.Windows.Controls.TextBlock
        $spacer.Text = ''
        $spacer.Width = 0
        $selectAll = New-Object System.Windows.Controls.Button
        $selectAll.Content = 'Select All'
        $selectAll.Padding = New-Object System.Windows.Thickness 10,3,10,3
        $selectAll.FontSize = 11
        $selectAll.FontWeight = [System.Windows.FontWeights]::Normal
        $selectAll.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
        $selectAll.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
        $selectAll.Add_Click({
            $catName = $cat
            $checks = @()
            foreach ($k in @($sync.AppChecks.Keys)) {
                if ($sync.AppChecks[$k].Tag -eq $catName) { $checks += $sync.AppChecks[$k] }
            }
            $allSet = $true
            foreach ($c in $checks) { if (-not $c.IsChecked) { $allSet = $false } }
            foreach ($c in $checks) { $c.IsChecked = (-not $allSet) }
        }.GetNewClosure())
        $header.Children.Add($spacer) | Out-Null
        $header.Children.Add($selectAll) | Out-Null
        $group.Children.Add($header) | Out-Null

        foreach ($app in @($script:AppCatalog[$cat])) {
            $cb = New-MotoCheck $app.Name $app.Desc ('winget: ' + $app.Id)
            $cb.Tag = $cat
            $sync.AppChecks[$app.Id] = $cb
            $group.Children.Add($cb) | Out-Null
        }
    }
}

function Invoke-MotoBuildTweaksTab {
    $root = $window.FindName('PanelTweaks')
    $bar = New-Object System.Windows.Controls.StackPanel
    $bar.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $bar.Margin = New-Object System.Windows.Thickness 0,0,0,2
    $apply = New-Object System.Windows.Controls.Button
    $apply.Content = 'Apply Selected Tweaks'
    $apply.Margin = New-Object System.Windows.Thickness 0,0,8,0
    $apply.Add_Click({
        $items = @()
        foreach ($k in @($sync.TweakChecks.Keys)) {
            if ($sync.TweakChecks[$k].IsChecked) { $items += $sync.TweakChecks[$k].Tag }
        }
        if ($items.Count -eq 0) {
            Write-MotoOutput 'No tweaks selected.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'Tweaks'; Mode = 'Apply'; Items = $items })
        Write-MotoOutput ('Queued Apply for {0} tweak(s).' -f $items.Count)
    })
    $undo = New-Object System.Windows.Controls.Button
    $undo.Content = 'Undo Selected Tweaks'
    $undo.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
    $undo.Add_Click({
        $items = @()
        foreach ($k in @($sync.TweakChecks.Keys)) {
            if ($sync.TweakChecks[$k].IsChecked) { $items += $sync.TweakChecks[$k].Tag }
        }
        if ($items.Count -eq 0) {
            Write-MotoOutput 'No tweaks selected.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'Tweaks'; Mode = 'Undo'; Items = $items })
        Write-MotoOutput ('Queued Undo for {0} tweak(s).' -f $items.Count)
    })
    $bar.Children.Add($apply) | Out-Null
    $bar.Children.Add($undo) | Out-Null
    $root.Children.Add($bar) | Out-Null
    New-MotoHint 'Checked tweaks run in order. Undo restores stock behaviour. Some changes need an Explorer restart or reboot. [Admin] actions require elevation, [Win 11] actions are skipped on Windows 10.' $root

    foreach ($cat in @($script:TweakCatalog.Keys)) {
        $group = New-MotoGroup $cat $root
        foreach ($t in @($script:TweakCatalog[$cat])) {
            $d = $t.Desc
            if ($t.Admin)     { $d = "$d [Admin]" }
            if ($t.MinBuild)  { $d = "$d [Win 11]" }
            if ($t.MaxBuild)  { $d = "$d [Win 10]" }
            $cb = New-MotoCheck $t.Name $d ''
            $cb.Tag = $t
            $sync.TweakChecks[$t.Name] = $cb
            $group.Children.Add($cb) | Out-Null
        }
    }
}

function Invoke-MotoBuildConfigTab {
    $root = $window.FindName('PanelConfig')
    New-MotoHint 'Click Set to apply a switch instantly and Revert to go back to stock. [Admin] rows need elevation, [Win 11] rows are skipped on Windows 10.' $root
    $group = New-MotoGroup 'Quick Configuration' $root
    foreach ($item in @($script:ConfigItems)) {
        New-MotoRow $item $group
    }
}

function Invoke-MotoBuildUpdatesTab {
    $root = $window.FindName('PanelUpdates')
    $group = New-MotoGroup 'Windows Update Policy' $root
    $radios = @()
    foreach ($p in @($script:UpdatePolicies)) {
        $rb = New-Object System.Windows.Controls.RadioButton
        $rb.GroupName = 'UpdatePolicy'
        $sp = New-Object System.Windows.Controls.StackPanel
        $t1 = New-Object System.Windows.Controls.TextBlock
        $t1.Text = $p.Name
        $t1.FontSize = 13
        $t1.FontWeight = [System.Windows.FontWeights]::SemiBold
        $t1.TextWrapping = [System.Windows.TextWrapping]::Wrap
        $t2 = New-Object System.Windows.Controls.TextBlock
        $t2.Text = $p.Desc
        $t2.FontSize = 11
        $t2.TextWrapping = [System.Windows.TextWrapping]::Wrap
        $t2.SetResourceReference([System.Windows.Controls.TextBlock]::ForegroundProperty, 'FgSecondary')
        $sp.Children.Add($t1) | Out-Null
        $sp.Children.Add($t2) | Out-Null
        $rb.Content = $sp
        $rb.Tag = $p
        $radios += $rb
        $group.Children.Add($rb) | Out-Null
    }
    $radios[0].IsChecked = $true
    $apply = New-Object System.Windows.Controls.Button
    $apply.Content = 'Apply Update Policy'
    $apply.Margin = New-Object System.Windows.Thickness 2,10,0,0
    $apply.Add_Click({
        $sel = $null
        foreach ($rb in @($radios)) { if ($rb.IsChecked) { $sel = $rb.Tag } }
        if ($sel) {
            $sync.TaskQueue.Enqueue(@{
                Kind = 'Ops'
                Label = ('Update policy: ' + $sel.Name)
                Ops = $sel.Ops
                AdminRequired = $true
            })
            Write-MotoOutput ('Queued update policy: ' + $sel.Name)
        }
    }.GetNewClosure())
    $group.Children.Add($apply) | Out-Null
    New-MotoHint 'Policy changes write registry keys under HKLM (admin). Re-apply the Default option to remove them again.' $root

    $actionsGroup = New-MotoGroup 'Update Actions' $root
    $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
    $grid.Columns = 2
    $actionsGroup.Children.Add($grid) | Out-Null
    foreach ($tool in @($script:UpdateActions)) {
        New-MotoToolButton $tool $grid
    }
}

function Invoke-MotoBuildDiagTab {
    $root = $window.FindName('PanelDiag')
    New-MotoHint 'One click per tool. Output of commands lands in the console below; GUI tools open in their own windows. [Admin] tools need elevation.' $root
    foreach ($cat in @($script:DiagnosticTools.Keys)) {
        $group = New-MotoGroup $cat $root
        $grid = New-Object System.Windows.Controls.Primitives.UniformGrid
        $grid.Columns = 2
        $group.Children.Add($grid) | Out-Null
        foreach ($tool in @($script:DiagnosticTools[$cat])) {
            New-MotoToolButton $tool $grid
        }
    }
}

# --- Security tab: Master PIN helpers (UI thread) -------------------------------
# Ported from Laptop-Security-Manager-v7.3.bat. All CLI prompts (Read-Host,
# pause, Clear-Host) were replaced with WPF dialogs and the Console Output panel.
$script:GuardRegPath = 'HKLM:\SOFTWARE\DeviceGuardLock'

function Get-StringHash([string]$text) {
    # UI-side SHA-256 for the Master PIN dialog (the background runner keeps its own copy).
    $sha256 = [System.Security.Cryptography.SHA256]::Create()
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
    $hashBytes = $sha256.ComputeHash($bytes)
    return ([BitConverter]::ToString($hashBytes) -replace '-', '').ToLower()
}

function New-MotoPromptWindow([string]$title, [double]$width) {
    $win = New-Object System.Windows.Window
    $win.Title = $title
    $win.Width = $width
    $win.SizeToContent = [System.Windows.SizeToContent]::Height
    $win.WindowStartupLocation = [System.Windows.WindowStartupLocation]::CenterScreen
    $win.ResizeMode = [System.Windows.ResizeMode]::NoResize
    $win.WindowStyle = [System.Windows.WindowStyle]::ToolWindow
    $win.Owner = $sync.Window
    return $win
}

function Read-MotoPasswordDialog([string]$title, [string]$label) {
    # Replaces Read-PlainPassword: one PasswordBox entry, returns pin or $null on cancel.
    $win = New-MotoPromptWindow $title 360
    $win.Tag = $null
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-Object System.Windows.Thickness 12
    $lbl = New-Object System.Windows.Controls.TextBlock
    $lbl.Text = $label
    $lbl.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $lbl.Margin = New-Object System.Windows.Thickness 0,0,0,8
    $pwd = New-Object System.Windows.Controls.PasswordBox
    $pwd.Height = 28
    $pwd.Margin = New-Object System.Windows.Thickness 0,0,0,10
    $row = New-Object System.Windows.Controls.StackPanel
    $row.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $row.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
    $ok = New-Object System.Windows.Controls.Button
    $ok.Content = 'OK'
    $ok.Padding = New-Object System.Windows.Thickness 18,5,18,5
    $ok.Margin = New-Object System.Windows.Thickness 0,0,8,0
    $cancel = New-Object System.Windows.Controls.Button
    $cancel.Content = 'Batal'
    $cancel.Padding = New-Object System.Windows.Thickness 18,5,18,5
    $cancel.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
    $ok.Add_Click({ $win.Tag = 'ok'; $win.Close() }.GetNewClosure())
    $cancel.Add_Click({ $win.Tag = $null; $win.Close() }.GetNewClosure())
    $pwd.Add_KeyDown({ if ($_.Key -eq [System.Windows.Input.Key]::Enter) { $win.Tag = 'ok'; $win.Close() } }.GetNewClosure())
    $row.Children.Add($ok) | Out-Null
    $row.Children.Add($cancel) | Out-Null
    $sp.Children.Add($lbl) | Out-Null
    $sp.Children.Add($pwd) | Out-Null
    $sp.Children.Add($row) | Out-Null
    $win.Content = $sp
    $win.ShowDialog() | Out-Null
    if ($win.Tag -eq 'ok') { return $pwd.Password }
    return $null
}

function Show-MotoNewPinDialog {
    # Returns @{ Result = 'ok'|'cancel'; Pin = <string> } (empty Pin = mode Tanpa Sandi).
    $win = New-MotoPromptWindow 'Buat Master PIN Admin Baru' 360
    $win.Tag = 'cancel'
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-Object System.Windows.Thickness 12
    $lbl1 = New-Object System.Windows.Controls.TextBlock
    $lbl1.Text = 'Buat Master PIN/Password baru (min. 4 karakter, kosongkan untuk mode Tanpa Sandi):'
    $lbl1.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $pwd1 = New-Object System.Windows.Controls.PasswordBox
    $pwd1.Height = 28
    $pwd1.Margin = New-Object System.Windows.Thickness 0,6,0,8
    $lbl2 = New-Object System.Windows.Controls.TextBlock
    $lbl2.Text = 'Ulangi Master PIN/Password:'
    $pwd2 = New-Object System.Windows.Controls.PasswordBox
    $pwd2.Height = 28
    $pwd2.Margin = New-Object System.Windows.Thickness 0,6,0,6
    $warn = New-Object System.Windows.Controls.TextBlock
    $warn.Text = ''
    $warn.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $warn.Foreground = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromRgb(0xB3, 0x26, 0x1E))
    $warn.Margin = New-Object System.Windows.Thickness 0,0,0,6
    $row = New-Object System.Windows.Controls.StackPanel
    $row.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $row.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
    $ok = New-Object System.Windows.Controls.Button
    $ok.Content = 'Simpan'
    $ok.Padding = New-Object System.Windows.Thickness 18,5,18,5
    $ok.Margin = New-Object System.Windows.Thickness 0,0,8,0
    $cancel = New-Object System.Windows.Controls.Button
    $cancel.Content = 'Batal'
    $cancel.Padding = New-Object System.Windows.Thickness 18,5,18,5
    $cancel.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
    $ok.Add_Click({
        if ($pwd1.Password.Length -gt 0 -and $pwd1.Password.Length -lt 4) {
            $warn.Text = '[!] Minimal 4 karakter agar aman (atau kosongkan untuk Tanpa Sandi).'
            return
        }
        if ($pwd1.Password -cne $pwd2.Password) {
            $warn.Text = '[!] PIN tidak cocok, silakan ulangi.'
            return
        }
        $win.Tag = 'ok'
        $win.Close()
    }.GetNewClosure())
    $cancel.Add_Click({ $win.Tag = 'cancel'; $win.Close() }.GetNewClosure())
    $row.Children.Add($ok) | Out-Null
    $row.Children.Add($cancel) | Out-Null
    $sp.Children.Add($lbl1) | Out-Null
    $sp.Children.Add($pwd1) | Out-Null
    $sp.Children.Add($lbl2) | Out-Null
    $sp.Children.Add($pwd2) | Out-Null
    $sp.Children.Add($warn) | Out-Null
    $sp.Children.Add($row) | Out-Null
    $win.Content = $sp
    $win.ShowDialog() | Out-Null
    return @{ Result = $win.Tag; Pin = $pwd1.Password }
}

function Test-MotoPinProtected {
    # GUI replacement of Verify-MasterPin: checks PinHash in HKLM:\SOFTWARE\DeviceGuardLock,
    # max 3 attempts through a WPF PasswordBox dialog. Returns $true when the action may run.
    $savedHash = (Get-ItemProperty -Path $script:GuardRegPath -Name 'PinHash' -ErrorAction SilentlyContinue).PinHash
    if ([string]::IsNullOrWhiteSpace($savedHash)) { return $true }
    Write-MotoOutput '[PROTEKSI ADMIN] Aksi ini dilindungi Master PIN/Password.'
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $pin = Read-MotoPasswordDialog 'Verifikasi Master PIN Admin' ('Masukkan Master PIN/Password Admin (percobaan {0}/3):' -f $attempt)
        if ($null -eq $pin) {
            Write-MotoOutput '[BATAL] Verifikasi Master PIN dibatalkan.'
            return $false
        }
        if ((Get-StringHash $pin) -eq $savedHash) {
            Write-MotoOutput '[OK] Verifikasi PIN berhasil!'
            return $true
        }
        Write-MotoOutput '[!] PIN/Password salah.'
    }
    Write-MotoOutput '[DITOLAK] Salah 3 kali. Aksi dibatalkan demi keamanan.'
    return $false
}

function Set-MotoPinHash([string]$pin) {
    if (-not $sync.IsAdmin) {
        Write-MotoOutput '[!] Butuh hak Administrator untuk mengubah Master PIN. Klik "Restart as Admin" lalu ulangi.'
        return $false
    }
    if (-not (Test-Path $script:GuardRegPath)) { New-Item -Path $script:GuardRegPath -Force | Out-Null }
    New-ItemProperty -Path $script:GuardRegPath -Name 'PinHash' -Value (Get-StringHash $pin) -PropertyType String -Force | Out-Null
    Write-MotoOutput '[OK] Master PIN tersimpan aman (Hash SHA-256).'
    return $true
}

function Remove-MotoPinHash {
    if (-not $sync.IsAdmin) {
        Write-MotoOutput '[!] Butuh hak Administrator untuk melepas Master PIN. Klik "Restart as Admin" lalu ulangi.'
        return $false
    }
    Remove-ItemProperty -Path $script:GuardRegPath -Name 'PinHash' -ErrorAction SilentlyContinue
    Write-MotoOutput '[OK] Master PIN dilepas! Aplikasi sekarang berjalan dalam mode TANPA SANDI.'
    return $true
}

function Invoke-MotoPinFlow([string]$mode) {
    # mode: Set (no verify needed when no PIN exists) / Change / Remove (verify first).
    if ($mode -ne 'Set') {
        if (-not (Test-MotoPinProtected)) { return }
    }
    if ($mode -eq 'Remove') {
        [void](Remove-MotoPinHash)
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecStatus'; Label = 'SecStatus' })
        return
    }
    $r = Show-MotoNewPinDialog
    if ($r.Result -ne 'ok') {
        Write-MotoOutput '[BATAL] Perubahan Master PIN dibatalkan.'
        return
    }
    if ([string]::IsNullOrWhiteSpace($r.Pin)) {
        Write-MotoOutput '[INFO] PIN kosong: beralih ke mode Tanpa Sandi.'
        [void](Remove-MotoPinHash)
    } else {
        [void](Set-MotoPinHash $r.Pin)
    }
    $sync.TaskQueue.Enqueue(@{ Kind = 'SecStatus'; Label = 'SecStatus' })
}

function Show-MotoManagePinDialog {
    $existingHash = (Get-ItemProperty -Path $script:GuardRegPath -Name 'PinHash' -ErrorAction SilentlyContinue).PinHash
    $win = New-MotoPromptWindow 'Kelola Master PIN Admin (Pasang / Ganti / Lepas)' 400
    $sp = New-Object System.Windows.Controls.StackPanel
    $sp.Margin = New-Object System.Windows.Thickness 12
    $lbl = New-Object System.Windows.Controls.TextBlock
    $lbl.Text = 'Master PIN Admin melindungi aksi sensitif: Unlock All, Hapus Akun, Auto-Login, dan perubahan PIN itu sendiri. Tersimpan sebagai hash SHA-256 di HKLM:\SOFTWARE\DeviceGuardLock.'
    $lbl.TextWrapping = [System.Windows.TextWrapping]::Wrap
    $lbl.Margin = New-Object System.Windows.Thickness 0,0,0,10
    $st = New-Object System.Windows.Controls.TextBlock
    if ([string]::IsNullOrWhiteSpace($existingHash)) {
        $st.Text = 'Status saat ini: TANPA SANDI (Master PIN tidak aktif)'
    } else {
        $st.Text = 'Status saat ini: AKTIF (Terproteksi Master PIN)'
        $st.FontWeight = [System.Windows.FontWeights]::Bold
    }
    $st.Margin = New-Object System.Windows.Thickness 0,0,0,10
    $row = New-Object System.Windows.Controls.StackPanel
    $row.Orientation = [System.Windows.Controls.Orientation]::Horizontal
    $row.HorizontalAlignment = [System.Windows.HorizontalAlignment]::Right
    if ([string]::IsNullOrWhiteSpace($existingHash)) {
        $bSet = New-Object System.Windows.Controls.Button
        $bSet.Content = 'Pasang PIN'
        $bSet.Padding = New-Object System.Windows.Thickness 14,5,14,5
        $bSet.Margin = New-Object System.Windows.Thickness 0,0,8,0
        $bSet.Add_Click({ $win.Close(); Invoke-MotoPinFlow 'Set' }.GetNewClosure())
        $row.Children.Add($bSet) | Out-Null
    } else {
        $bChange = New-Object System.Windows.Controls.Button
        $bChange.Content = 'Ganti PIN'
        $bChange.Padding = New-Object System.Windows.Thickness 14,5,14,5
        $bChange.Margin = New-Object System.Windows.Thickness 0,0,8,0
        $bChange.Add_Click({ $win.Close(); Invoke-MotoPinFlow 'Change' }.GetNewClosure())
        $bRemove = New-Object System.Windows.Controls.Button
        $bRemove.Content = 'Lepas PIN'
        $bRemove.Padding = New-Object System.Windows.Thickness 14,5,14,5
        $bRemove.Margin = New-Object System.Windows.Thickness 0,0,8,0
        $bRemove.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
        $bRemove.Add_Click({ $win.Close(); Invoke-MotoPinFlow 'Remove' }.GetNewClosure())
        $row.Children.Add($bChange) | Out-Null
        $row.Children.Add($bRemove) | Out-Null
    }
    $bClose = New-Object System.Windows.Controls.Button
    $bClose.Content = 'Tutup'
    $bClose.Padding = New-Object System.Windows.Thickness 14,5,14,5
    $bClose.SetResourceReference([System.Windows.FrameworkElement]::StyleProperty, 'SecondaryButton')
    $bClose.Add_Click({ $win.Close() }.GetNewClosure())
    $row.Children.Add($bClose) | Out-Null
    $sp.Children.Add($lbl) | Out-Null
    $sp.Children.Add($st) | Out-Null
    $sp.Children.Add($row) | Out-Null
    $win.Content = $sp
    $win.ShowDialog() | Out-Null
}

function Show-MotoFolderDialog([string]$title) {
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = $title
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) { return $dlg.SelectedPath }
    } catch {
        Write-MotoOutput ('[INFO] Folder picker tidak tersedia: ' + $_.Exception.Message)
    }
    return $null
}

function Invoke-MotoWireSecurityTab {
    # Security & Privacy tab powered by the Laptop Security Manager v7.3 engine.
    # The XAML cards are defined inline; here we wire every control, verify the
    # Master PIN on the UI thread, and enqueue background tasks for the runner.
    $sec = @{}
    foreach ($n in @(
        'BtnSecRefreshStatus','BtnSecManagePin','TxtStatusFMD','TxtStatusWall','TxtStatusNamePC',
        'TxtStatusAcct','TxtStatusInternet','TxtStatusTamper','TxtStatusAutoLogin','TxtStatusBitLocker',
        'TxtStatusPin','TxtStatusSerialBuild','TxtDeviceInfoLine','TxtNewDeviceName','BtnSecRenamePc',
        'PwdAdminNew','BtnSecSetAdminPwd','TxtNewStdUser','PwdNewStdUser','BtnSecCreateStdUser',
        'CmbDeleteUser','BtnSecDeleteUser','CmbAutoLoginUser','PwdAutoLogin','BtnSecAutoLoginOn',
        'BtnSecAutoLoginOff','BtnPresetStrict','BtnPresetFlex','ChkPolFMD','ChkPolWALL','ChkPolNAME',
        'ChkPolACCT','ChkPolSYS','ChkPolTAMPER','ChkPolWATCHDOG','ChkPolNOTICE','BtnSecActivateFMD',
        'BtnSecApplyPolicies','BtnSecUnlockAll','TxtBitLockerDetail','BtnSecExportBLKey','BtnSecEnableBL',
        'CmbSanitizeUser','TxtWifiWhitelist','BtnSecSanitize','BtnSecExportPDF','BtnSecExportTXT',
        'BtnSecExportBoth'
    )) { $sec[$n] = $window.FindName($n) }
    $sync.Sec = $sec
    $sync.SecStatusResult = $null
    $sync.SecStatusDirty = $false
    $sync.SecUsersResult = $null
    $sync.SecUsersDirty = $false

    # Card 1: Status dashboard & Master PIN admin
    $sec.BtnSecRefreshStatus.Add_Click({
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecStatus'; Label = 'SecStatus' })
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecUsers'; Label = 'SecUsers' })
        Write-MotoOutput 'Menyegarkan status keamanan & daftar akun...'
    })
    $sec.BtnSecManagePin.Add_Click({ Show-MotoManagePinDialog })

    # Card 2: Identitas perangkat & rename OS
    $sec.BtnSecRenamePc.Add_Click({
        $newName = $sec.TxtNewDeviceName.Text.Trim().ToUpper()
        $newName = ($newName -replace '[^A-Z0-9-]', '-').Trim('-')
        if ([string]::IsNullOrWhiteSpace($newName) -or $newName -match '^\d+$') {
            Write-MotoOutput '[!] Nama tidak valid (tidak boleh kosong atau angka semua).'
            return
        }
        if ($newName.Length -gt 20) { $newName = $newName.Substring(0, 20).TrimEnd('-') }
        if ($newName -ieq $env:COMPUTERNAME) {
            Write-MotoOutput ('[OK] Nama OS sudah sesuai ({0}).' -f $newName)
            return
        }
        $r = [System.Windows.MessageBox]::Show(("Ubah nama PC menjadi '{0}'? Perubahan aktif setelah restart." -f $newName), 'Konfirmasi Rename PC', 'YesNo', 'Warning')
        if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
            Write-MotoOutput '[BATAL] Rename PC dibatalkan.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecRename'; Label = 'Rename PC'; AdminRequired = $true; NewName = $newName })
        Write-MotoOutput ('Queued: Rename PC -> ' + $newName)
    }.GetNewClosure())

    # Card 3: Manajemen akun & auto-login
    $sec.BtnSecSetAdminPwd.Add_Click({
        $p = $sec.PwdAdminNew.Password
        if ([string]::IsNullOrEmpty($p)) {
            Write-MotoOutput '[!] Password Admin tidak boleh kosong.'
            return
        }
        $r = [System.Windows.MessageBox]::Show('Pasang/ganti password Windows untuk akun Administrator aktif sekarang?', 'Konfirmasi Password Admin', 'YesNo', 'Warning')
        if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
            Write-MotoOutput '[BATAL] Pengaturan password Admin dibatalkan.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecAdminPwd'; Label = 'Set Password Admin'; AdminRequired = $true; Password = $p })
        Write-MotoOutput 'Queued: Set Password Admin.'
        $sec.PwdAdminNew.Clear()
    }.GetNewClosure())

    $sec.BtnSecCreateStdUser.Add_Click({
        $uName = $sec.TxtNewStdUser.Text.Trim()
        $uPass = $sec.PwdNewStdUser.Password
        if ([string]::IsNullOrWhiteSpace($uName)) {
            Write-MotoOutput '[!] Username Standard User tidak boleh kosong.'
            return
        }
        if ($uName -match '[\\/"\[\]:|<>+=;,?*@]' -or $uName.EndsWith('.')) {
            Write-MotoOutput '[!] Username mengandung karakter terlarang Windows (\ / " [ ] : | < > + = ; , ? * @).'
            return
        }
        if ($uName -ieq $env:COMPUTERNAME) {
            Write-MotoOutput ('[!] Username tidak boleh sama dengan Nama Perangkat ({0})!' -f $env:COMPUTERNAME)
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecCreateUser'; Label = 'Buat Standard User'; AdminRequired = $true; UserName = $uName; Password = $uPass })
        Write-MotoOutput ('Queued: Buat Standard User "' + $uName + '".')
        $sec.PwdNewStdUser.Clear()
    }.GetNewClosure())

    $sec.BtnSecDeleteUser.Add_Click({
        $sel = $sec.CmbDeleteUser.SelectedItem
        if (-not $sel) {
            Write-MotoOutput '[INFO] Pilih dulu akun pada daftar Hapus Akun Lokal.'
            return
        }
        $name = ($sel -replace '\s*\([^)]*\)\s*$', '').Trim()
        if (-not (Test-MotoPinProtected)) { return }
        $r = [System.Windows.MessageBox]::Show(("Akun '{0}' dan seluruh folder profilnya akan dihapus permanen. Lanjutkan?" -f $name), 'Konfirmasi Hapus Akun', 'YesNo', 'Warning')
        if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
            Write-MotoOutput ('[BATAL] Penghapusan akun "' + $name + '" dibatalkan.')
            return
        }
        $sid = ''
        if ($sync.SecUsersResult) {
            foreach ($d in @($sync.SecUsersResult.Deletable)) {
                if ($d.Name -ieq $name) { $sid = $d.SID }
            }
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecDeleteUser'; Label = 'Hapus Akun Lokal'; AdminRequired = $true; UserName = $name; Sid = $sid })
        Write-MotoOutput ('Queued: Hapus akun lokal "' + $name + '".')
    }.GetNewClosure())

    $sec.BtnSecAutoLoginOn.Add_Click({
        $sel = $sec.CmbAutoLoginUser.SelectedItem
        if (-not $sel) {
            Write-MotoOutput '[INFO] Pilih akun Standard User untuk Auto-Login.'
            return
        }
        if (-not (Test-MotoPinProtected)) { return }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecAutoLogin'; Label = 'Aktifkan Auto-Login'; AdminRequired = $true; Enable = $true; UserName = $sel; Password = $sec.PwdAutoLogin.Password })
        Write-MotoOutput ('Queued: Aktifkan Auto-Login ke "' + $sel + '".')
    }.GetNewClosure())

    $sec.BtnSecAutoLoginOff.Add_Click({
        if (-not (Test-MotoPinProtected)) { return }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecAutoLogin'; Label = 'Matikan Auto-Login'; AdminRequired = $true; Enable = $false; UserName = ''; Password = '' })
        Write-MotoOutput 'Queued: Matikan Auto-Login.'
    })

    # Card 4: Hardening, FMD & anti-tampering
    $sec.BtnPresetStrict.Add_Click({
        foreach ($k in @('FMD','WALL','NAME','ACCT','SYS','TAMPER','WATCHDOG')) { $sync.Sec[('ChkPol' + $k)].IsChecked = $true }
        $sync.Sec.ChkPolNOTICE.IsChecked = $false
        Write-MotoOutput '[OK] Preset P1 MODE KETAT (STRICT) dipilih. Klik "Terapkan Kebijakan Terpilih" untuk mengeksekusi.'
    })
    $sec.BtnPresetFlex.Add_Click({
        foreach ($k in @('FMD','NAME','ACCT','TAMPER','WATCHDOG')) { $sync.Sec[('ChkPol' + $k)].IsChecked = $true }
        foreach ($k in @('WALL','SYS','NOTICE')) { $sync.Sec[('ChkPol' + $k)].IsChecked = $false }
        Write-MotoOutput '[OK] Preset P2 MODE FLEKSIBEL (FLEX) dipilih. Klik "Terapkan Kebijakan Terpilih" untuk mengeksekusi.'
    })
    $sec.BtnSecActivateFMD.Add_Click({
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecFmd'; Label = 'Aktifkan & Sync FMD'; AdminRequired = $true })
        Write-MotoOutput 'Queued: Aktivasi & sinkronisasi Find My Device + Location.'
    })
    $sec.BtnSecApplyPolicies.Add_Click({
        $sel = [ordered]@{}
        foreach ($k in @('FMD','WALL','NAME','ACCT','SYS','TAMPER','WATCHDOG','NOTICE')) {
            $sel[$k] = [bool]$sync.Sec[('ChkPol' + $k)].IsChecked
        }
        $any = $false
        foreach ($v in $sel.Values) { if ($v) { $any = $true } }
        if (-not $any) {
            Write-MotoOutput '[INFO] Tidak ada kategori kebijakan yang dicentang.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecPolicies'; Label = 'Terapkan Kebijakan Terpilih'; AdminRequired = $true; Selected = $sel })
        Write-MotoOutput 'Queued: Terapkan kebijakan keamanan terpilih (hardening selektif).'
    })
    $sec.BtnSecUnlockAll.Add_Click({
        if (-not (Test-MotoPinProtected)) { return }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecUnlock'; Label = 'Unlock All'; AdminRequired = $true })
        Write-MotoOutput 'Queued: Unlock All - membuka seluruh kunci kebijakan.'
    })

    # Card 5: BitLocker & backup key
    $sec.BtnSecEnableBL.Add_Click({
        $r = [System.Windows.MessageBox]::Show('Aktifkan BitLocker pada Drive C: dan simpan Recovery Key ke folder RecoveryKeys?', 'Konfirmasi BitLocker', 'YesNo', 'Warning')
        if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
            Write-MotoOutput '[BATAL] Aktivasi BitLocker dibatalkan.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecBitLocker'; Label = 'Aktifkan BitLocker + Backup Key'; AdminRequired = $true; Mode = 'Enable'; OutDir = '' })
    })
    $sec.BtnSecExportBLKey.Add_Click({
        $dir = Show-MotoFolderDialog 'Pilih folder simpan Recovery Key (kosong/batal = folder RecoveryKeys)'
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecBitLocker'; Label = 'Ekspor Recovery Key'; AdminRequired = $true; Mode = 'Export'; OutDir = $dir })
        Write-MotoOutput 'Queued: Ekspor Recovery Key BitLocker.'
    })

    # Card 6: 1-click post-use sanitizer
    $sec.BtnSecSanitize.Add_Click({
        $sel = $sec.CmbSanitizeUser.SelectedItem
        if (-not $sel) {
            Write-MotoOutput '[INFO] Pilih dulu akun Standard User pada panel Sanitizer.'
            return
        }
        $name = ($sel -split '\s+\[')[0].Trim()
        if ($sel -match 'SEDANG LOGIN') {
            Write-MotoOutput ('[DITOLAK] Akun "' + $name + '" sedang login. Sign Out dulu dari akun tersebut sebelum membersihkan jejak.')
            return
        }
        $r = [System.Windows.MessageBox]::Show(("Hapus semua jejak pengguna untuk '{0}'? File pribadi, browser, temp, recycle bin, dan profil Wi-Fi di luar whitelist akan dihapus permanen." -f $name), 'Konfirmasi 1-Click Sanitizer', 'YesNo', 'Warning')
        if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
            Write-MotoOutput '[BATAL] Pembersihan jejak dibatalkan.'
            return
        }
        $sync.TaskQueue.Enqueue(@{ Kind = 'SecSanitize'; Label = 'Post-Use Sanitizer'; AdminRequired = $true; UserName = $name; KeepWifi = $sec.TxtWifiWhitelist.Text.Trim() })
        Write-MotoOutput ('Queued: Bersihkan jejak pengguna "' + $name + '".')
    }.GetNewClosure())

    # Card 7: Laporan audit unit
    $auditMap = @{ 'BtnSecExportPDF' = 'Pdf'; 'BtnSecExportTXT' = 'Txt'; 'BtnSecExportBoth' = 'Both' }
    foreach ($btnName in @($auditMap.Keys)) {
        $fmt = $auditMap[$btnName]
        $sec[$btnName].Add_Click({
            $sync.TaskQueue.Enqueue(@{ Kind = 'SecAudit'; Label = 'Ekspor Laporan Audit'; Format = $fmt; OutDir = '' })
            Write-MotoOutput 'Queued: Ekspor laporan audit unit.'
        }.GetNewClosure())
    }

    Write-MotoOutput 'Security & Privacy: engine Laptop Security Manager v7.3 siap (7 kartu aksi).'
    $sync.TaskQueue.Enqueue(@{ Kind = 'SecStatus'; Label = 'SecStatus' })
    $sync.TaskQueue.Enqueue(@{ Kind = 'SecUsers'; Label = 'SecUsers' })
}

Invoke-MotoBuildInstallTab
Invoke-MotoBuildTweaksTab
Invoke-MotoBuildConfigTab
Invoke-MotoBuildUpdatesTab
Invoke-MotoBuildDiagTab
Invoke-MotoWireSecurityTab

# --- Dashboard wiring (v1.1.0, Canva concept) -----------------------------------
$sync.Dash = @{
    Name        = $window.FindName('DashName')
    Cpu         = $window.FindName('DashCpu')
    Ram         = $window.FindName('DashRam')
    Gpu         = $window.FindName('DashGpu')
    Storage     = $window.FindName('DashStorage')
    Os          = $window.FindName('DashOs')
    Health      = $window.FindName('TxtDashHealth')
    HealthBar   = $window.FindName('DashHealthBar')
    HealthNote  = $window.FindName('TxtDashHealthNote')
    Prot        = $window.FindName('TxtDashProt')
    ProtNote    = $window.FindName('TxtDashProtNote')
    Updates     = $window.FindName('TxtDashUpdates')
    UpdNote     = $window.FindName('TxtDashUpdNote')
    StorageBar  = $window.FindName('DashStorageBar')
    StorageNote = $window.FindName('TxtDashStorageNote')
    Log         = $window.FindName('DashLog')
}
$sync.DashResult = $null
$sync.DashDirty = $false

$script:PageMeta = @{
    'TabDash'    = @('Dashboard', "Overview of your PC's core health")
    'TabInstall' = @('Install & Tweaks', 'Install apps in bulk and apply Windows tweaks')
    'TabConfig'  = @('Config & Updates', 'Windows configuration and update status')
    'TabDiag'    = @('Diagnostic Tools', 'Hardware checks, resources and repair shortcuts')
    'TabSec'     = @('Security & Privacy', 'Laptop Security Manager v7.3 - hardening, Master PIN, BitLocker, sanitizer, audit')
}
$sync.MainTabs = $window.FindName('MainTabs')
$sync.MainTabs.Add_SelectionChanged({
    param($snd, $ev)
    try {
        $tab = $snd.SelectedItem
        if ($tab -and $script:PageMeta.ContainsKey($tab.Name)) {
            $m = $script:PageMeta[$tab.Name]
            $window.FindName('PageTitle').Text = $m[0]
            $window.FindName('PageDesc').Text = $m[1]
        }
    } catch { }
})
$window.FindName('PageTitle').Text = $script:PageMeta['TabDash'][0]
$window.FindName('PageDesc').Text = $script:PageMeta['TabDash'][1]

$window.FindName('BtnDashScan').Add_Click({
    $sync.TaskQueue.Enqueue(@{ Kind = 'DashScan'; Label = 'Scan system' })
    Write-MotoOutput 'Queued: Scan system (Dashboard).'
})
$window.FindName('DashBtnInstall').Add_Click({
    $t = $window.FindName('TabInstall')
    if ($t) { $t.IsSelected = $true }
})
$window.FindName('DashBtnPrivacy').Add_Click({
    $t = $window.FindName('TabSec')
    if ($t) { $t.IsSelected = $true }
})
$window.FindName('DashBtnClean').Add_Click({
    $r = [System.Windows.MessageBox]::Show('Remove temp files (user + Windows temp) and empty the Recycle Bin now?', 'Clean junk files', 'YesNo', 'Warning')
    if ($r -ne [System.Windows.MessageBoxResult]::Yes) {
        Write-MotoOutput '[BATAL] Clean junk files dibatalkan.'
        return
    }
    $sync.TaskQueue.Enqueue(@{
        Kind = 'Ops'
        Label = 'Clean junk files'
        AdminRequired = $true
        Ops = @(
            @{ T = 'Cmd'; S = 'Remove-Item -Path (Join-Path $env:TEMP "*") -Recurse -Force -ErrorAction SilentlyContinue; Write-Output "User temp cleaned."' }
            @{ T = 'Cmd'; S = 'Remove-Item -Path "C:\Windows\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue; Write-Output "Windows temp cleaned."' }
            @{ T = 'Cmd'; S = 'Clear-RecycleBin -Force -ErrorAction SilentlyContinue; Write-Output "Recycle bin emptied."' }
        )
    })
    Write-MotoOutput 'Queued: Clean junk files (temp + recycle bin, butuh Administrator).'
})
$window.FindName('DashBtnDiag').Add_Click({
    $sync.TaskQueue.Enqueue(@{
        Kind = 'Ops'
        Label = 'Run quick diagnostics'
        AdminRequired = $false
        Ops = @(
            @{ T = 'Cmd'; S = '$os = Get-CimInstance Win32_OperatingSystem; Write-Output ("OS      : " + $os.Caption + " (Build " + $os.BuildNumber + ")")' }
            @{ T = 'Cmd'; S = '$c = Get-CimInstance Win32_Processor | Select-Object -First 1; Write-Output ("CPU     : " + $c.Name.Trim() + " (" + $c.NumberOfCores + " cores)")' }
            @{ T = 'Cmd'; S = '$g = Get-CimInstance Win32_VideoController | Select-Object -First 1; Write-Output ("GPU     : " + $g.Name)' }
            @{ T = 'Cmd'; S = '$m = Get-CimInstance Win32_OperatingSystem; Write-Output ("RAM     : {0:N1} GB free of {1:N1} GB" -f ($m.FreePhysicalMemory/1MB), ($m.TotalVisibleMemorySize/1MB))' }
            @{ T = 'Cmd'; S = 'Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" | ForEach-Object { Write-Output ("Disk {0} : {1:N0} GB free of {2:N0} GB" -f $_.DeviceID, ($_.FreeSpace/1GB), ($_.Size/1GB)) }' }
        )
    })
    Write-MotoOutput 'Queued: Quick diagnostics report (hasil tampil di console).'
})
$sync.TaskQueue.Enqueue(@{ Kind = 'DashScan'; Label = 'DashScan' })

# --- Background runner ---------------------------------------------------------
# A single dedicated runspace dequeues task objects and executes them so the GUI
# stays responsive. Output flows back through $sync.OutputQueue and is appended
# to the console by a DispatcherTimer on the UI thread.
$script:RunnerCode = @'
param($sync, $isElevated, $build)

function Q([string]$line) {
    $sync.OutputQueue.Enqueue( ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $line) )
}

function Invoke-MotoOp($op) {
    switch ($op.T) {
        'Reg' {
            if ($null -ne $op.Data) {
                if (-not (Test-Path $op.Path)) { New-Item -Path $op.Path -Force | Out-Null }
                New-ItemProperty -Path $op.Path -Name $op.Name -Value $op.Data -PropertyType $op.VT -Force | Out-Null
                Q ('    [registry] {0} -> {1} = {2}' -f $op.Path, $op.Name, $op.Data)
            } else {
                if (Test-Path $op.Path) {
                    Remove-ItemProperty -Path $op.Path -Name $op.Name -Force -ErrorAction SilentlyContinue
                }
                Q ('    [registry] {0} -> {1} removed' -f $op.Path, $op.Name)
            }
        }
        'Svc' {
            $svc = Get-Service -Name $op.Name -ErrorAction SilentlyContinue
            if ($svc) {
                if ($op.Stop -and $svc.Status -eq 'Running') {
                    Stop-Service -Name $op.Name -Force -ErrorAction SilentlyContinue
                }
                Set-Service -Name $op.Name -StartupType $op.Startup
                Q ('    [service] {0} -> {1}' -f $op.Name, $op.Startup)
            } else {
                Q ('    [service] {0} not found, skipped' -f $op.Name)
            }
        }
        'Cmd' {
            Q ('    [run] {0}' -f $op.S)
            try {
                $res = Invoke-Expression $op.S 2>&1
                $txt = ($res | Out-String).Trim()
                if ($txt) {
                    foreach ($l in ($txt -split '\r?\n')) {
                        if ($l.Trim()) { Q ('        ' + $l.Trim()) }
                    }
                }
            } catch {
                Q ('        ERROR: ' + $_.Exception.Message)
            }
        }
    }
}

function Test-MotoGate($task) {
    if ($task.AdminRequired -and -not $isElevated) {
        Q ('SKIPPED "{0}": it requires Administrator. Press Restart as Admin in the header, then retry.' -f $task.Label)
        return $false
    }
    if ($task.MinBuild -and $build -lt [int]$task.MinBuild) {
        Q ('SKIPPED "{0}": it requires Windows 11 (build {1}+).' -f $task.Label, $task.MinBuild)
        return $false
    }
    if ($task.MaxBuild -and $build -gt [int]$task.MaxBuild) {
        Q ('SKIPPED "{0}": it applies to Windows 10 only.' -f $task.Label)
        return $false
    }
    return $true
}

    # -----------------------------------------------------------------------
    # Security & Privacy engine (ported from Laptop-Security-Manager-v7.3.bat).
    # CLI prompts (Read-Host / Clear-Host / pause / menu loops) were removed:
    # every status line goes to the GUI Console Output through Q(), and all
    # sensitive actions are verified against the Master PIN on the UI thread
    # BEFORE the task is enqueued into this runspace.
    # -----------------------------------------------------------------------
    $script:GuardRegPath     = 'HKLM:\SOFTWARE\DeviceGuardLock'
    $script:GuardDataDir     = 'C:\ProgramData\DeviceGuardLock'
    $script:WatchdogTaskName = 'DeviceGuardLocationWatchdog'
    $script:ScriptDir        = if ($secScriptDir) { $secScriptDir } else { 'C:\ProgramData\MOTO' }
    $script:PlannedDeviceName = $env:COMPUTERNAME
    $script:isWin11 = $build -ge 22000
    $script:isLTSC  = $false

    # Kategori kebijakan untuk Selective Hardening & Preset (8 kategori).
    $script:PolicyCategories = [ordered]@{
        'FMD' = @{
            Label = 'Find My Device & Location (Kunci ON & Sembunyikan dari Settings)'
            Pages = @('findmydevice', 'privacy-location')
        }
        'WALL' = @{
            Label = 'Wallpaper & Lock Screen (Samakan posisi Fill/Fit wallpaper & kunci)'
            Pages = @('personalization-background', 'personalization-lockscreen')
        }
        'NAME' = @{
            Label = 'Nama Perangkat / Rename PC (Sembunyikan About & Properties PC)'
            Pages = @('about')
        }
        'ACCT' = @{
            Label = 'Akun, Linked Devices & Browser SSO (Cegah remove device & sign-out MS)'
            Pages = @('accounts', 'yourinfo', 'emailandaccounts', 'linkeddevices', 'workplace', 'sync', 'family', 'signinoptions', 'otherusers')
        }
        'SYS' = @{
            Label = 'Reset PC, Developer Mode & Jam Sistem (CMD Tetap Bisa Running)'
            Pages = @('recovery', 'developers', 'dateandtime')
        }
        'TAMPER' = @{
            Label = 'Anti-Tampering (Blokir Regedit di Standard User + NoAutoRun USB)'
            Pages = @()
        }
        'WATCHDOG' = @{
            Label = 'Watchdog Lokasi Otomatis (Sinkronisasi FMD tiap internet tersambung)'
            Pages = @()
        }
        'NOTICE' = @{
            Label = 'Pesan Kepemilikan di Layar Login (Legal Notice - butuh klik OK saat boot)'
            Pages = @()
        }
    }

    function Load-IniConfig {
        $cfg = @{
            DefaultStandardUser  = 'User'
            DefaultStandardPass  = ''
            DeviceNameBranch     = 'PWT'
            DefaultWallpaperFile = 'wallpaper.jpg'
            DefaultRecoveryDir   = 'RecoveryKeys'
            AuditOutputDir       = 'Audit Unit'
            DefaultPreset        = 'STRICT'
            KeepWifiSSID         = ''
            LegalNoticeTitle     = 'PERANGKAT INI MILIK MOTO COMPUTER - TERDAFTAR & DIPANTAU'
            LegalNoticeText      = 'Perangkat ini dilindungi sistem keamanan dan pelacakan lokasi aktif. Dilarang mengubah pengaturan sistem atau memindahtangankan unit tanpa izin.'
        }
        $iniPath = Join-Path $script:ScriptDir 'Config-Default.ini'
        if (Test-Path -LiteralPath $iniPath) {
            foreach ($line in (Get-Content -LiteralPath $iniPath -Encoding UTF8)) {
                $trim = $line.Trim()
                if ($trim -eq '' -or $trim.StartsWith('#') -or $trim.StartsWith(';')) { continue }
                $eqIdx = $trim.IndexOf('=')
                if ($eqIdx -gt 0) {
                    $k = $trim.Substring(0, $eqIdx).Trim()
                    $v = $trim.Substring($eqIdx + 1).Trim()
                    if ($cfg.ContainsKey($k)) { $cfg[$k] = $v }
                }
            }
        }
        return $cfg
    }

    function Ensure-RegValue($path, $name, $value, $type = 'DWord') {
        if (-not (Test-Path $path)) {
            New-Item -Path $path -Force | Out-Null
        }
        New-ItemProperty -Path $path -Name $name -Value $value -PropertyType $type -Force | Out-Null
    }

    function Get-StringHash($text) {
        $sha256 = [System.Security.Cryptography.SHA256]::Create()
        $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
        $hashBytes = $sha256.ComputeHash($bytes)
        return ([BitConverter]::ToString($hashBytes) -replace '-', '').ToLower()
    }

    function Get-WallpaperStyleLabel([string]$styleCode, [string]$tileCode) {
        if ($tileCode -eq '1') { return 'Tile (0/1)' }
        switch ($styleCode) {
            '10' { return 'Fill (10)' }
            '6'  { return 'Fit (6)' }
            '2'  { return 'Stretch (2)' }
            '0'  { return 'Center (0)' }
            '22' { return 'Span (22)' }
            default { return ('Custom ({0})' -f $styleCode) }
        }
    }

    function Refresh-DesktopWallpaper([string]$wallFile = '') {
        try {
            $csWall = @"
using System;
using System.Runtime.InteropServices;
public class WallpaperRefresher {
    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@
            Add-Type -TypeDefinition $csWall -ErrorAction SilentlyContinue
            if ([string]::IsNullOrWhiteSpace($wallFile)) {
                $wallFile = (Get-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -Name 'WallPaper' -ErrorAction SilentlyContinue).WallPaper
            }
            if (-not [string]::IsNullOrWhiteSpace($wallFile) -and (Test-Path -LiteralPath $wallFile)) {
                [WallpaperRefresher]::SystemParametersInfo(0x0014, 0, $wallFile, 0x01 -bor 0x02) | Out-Null
            }
        } catch {}
        & rundll32.exe user32.dll,UpdatePerUserSystemParameters 1, True >$null 2>&1
    }

    function Restart-ExplorerSafely {
        Stop-Process -Name 'SystemSettings' -Force -ErrorAction SilentlyContinue
        & gpupdate.exe /force >$null 2>&1
        Stop-Process -Name 'explorer' -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1
        if (-not (Get-Process -Name 'explorer' -ErrorAction SilentlyContinue)) {
            Start-Process 'explorer.exe'
        }
    }

    function Get-AdminAccountsStatus {
        $adminGroupName = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-544')).Translate([System.Security.Principal.NTAccount]).Value.Split('\')[-1]
        $members = @()
        try {
            if (Get-Command Get-LocalGroupMember -ErrorAction SilentlyContinue) {
                $members = Get-LocalGroupMember -Group $adminGroupName -ErrorAction Stop | Where-Object { $_.ObjectClass -eq 'User' } | ForEach-Object { $_.Name.Split('\')[-1] }
            }
        } catch {}

        if ($members.Count -eq 0) {
            $rawOut = & net.exe localgroup $adminGroupName 2>$null
            $inList = $false
            foreach ($line in $rawOut) {
                if ($line -match '^-{5,}') { $inList = $true; continue }
                if ($line -match 'The command completed|Perintah berhasil') { break }
                if ($inList -and -not [string]::IsNullOrWhiteSpace($line)) {
                    $members += $line.Trim()
                }
            }
        }

        $allLocal = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True'
        $adminInfo = @()
        foreach ($m in $members) {
            $acc = $allLocal | Where-Object { $_.Name -ieq $m }
            if ($acc -and -not $acc.Disabled) {
                $adminInfo += @{
                    Name             = $acc.Name
                    SID              = $acc.SID
                    PasswordRequired = $acc.PasswordRequired
                }
            }
        }
        return $adminInfo
    }

    function Get-ActiveLoggedInUserNames {
        $loggedUsers = @()
        try {
            $quserOut = & quser.exe 2>$null
            foreach ($line in $quserOut) {
                if ($line -match 'USERNAME|NAMA PENGGUNA') { continue }
                $cleanLine = $line.TrimStart('>', ' ')
                if ($cleanLine -match '^(\S+)\s+') {
                    $loggedUsers += $Matches[1].ToLower()
                }
            }
        } catch {}

        try {
            $expProcs = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" -ErrorAction SilentlyContinue
            foreach ($p in $expProcs) {
                $owner = ($p | Invoke-CimMethod -MethodName GetOwner -ErrorAction SilentlyContinue).User
                if (-not [string]::IsNullOrWhiteSpace($owner)) {
                    $loggedUsers += $owner.ToLower()
                }
            }
        } catch {}

        return @($loggedUsers | Select-Object -Unique)
    }

    function Get-StandardUserAccounts {
        $admins = Get-AdminAccountsStatus
        $adminNames = @($admins | ForEach-Object { $_.Name.ToLower() })
        $activeSessions = Get-ActiveLoggedInUserNames
        $allLocal = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True AND Disabled=False'
        $stdUsers = @()
        foreach ($u in $allLocal) {
            if ($u.Name -match '^(Administrator|Guest|DefaultAccount|WDAGUtilityAccount)$') { continue }
            if ($adminNames -contains $u.Name.ToLower()) { continue }
            $prof = Get-CimInstance Win32_UserProfile -Filter "SID='$($u.SID)'" -ErrorAction SilentlyContinue
            $isLoaded   = if ($prof) { [bool]$prof.Loaded } else { $false }
            $isSession  = ($activeSessions -contains $u.Name.ToLower())
            $isLoggedIn = ($isLoaded -or $isSession -or ($u.Name -ieq $env:USERNAME))

            $stdUsers += @{
                Name        = $u.Name
                SID         = $u.SID
                ProfilePath = if ($prof) { $prof.LocalPath } else { '' }
                Loaded      = $isLoaded
                IsLoggedIn  = $isLoggedIn
            }
        }
        return $stdUsers
    }

    function Get-AllActiveHumanLocalAccounts {
        $allLocal = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True AND Disabled=False'
        $list = @()
        foreach ($u in $allLocal) {
            if ($u.Name -match '^(Guest|DefaultAccount|WDAGUtilityAccount)$') { continue }
            $list += $u
        }
        return $list
    }

    # Modifies the registry hive of every Standard User (online HKU\<SID> or
    # offline NTUSER.DAT mounted temporarily through reg.exe load/unload).
    function Invoke-ForEachStandardUserHive([scriptblock]$ActionBlock) {
        $stdUsers = Get-StandardUserAccounts
        if ($stdUsers.Count -eq 0) {
            return 0
        }

        $csProfile = @"
using System;
using System.Text;
using System.Runtime.InteropServices;
public class UserProfileInit {
    [DllImport("userenv.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern int CreateProfile(string pszUserSid, string pszUserName, StringBuilder pszProfilePath, uint cchProfilePath);
}
"@
        Add-Type -TypeDefinition $csProfile -ErrorAction SilentlyContinue

        $count = 0
        foreach ($su in $stdUsers) {
            $sid = $su.SID
            $uName = $su.Name
            $profPath = $su.ProfilePath

            if ([string]::IsNullOrWhiteSpace($profPath) -or -not (Test-Path -LiteralPath $profPath)) {
                $sb = New-Object System.Text.StringBuilder 260
                [UserProfileInit]::CreateProfile($sid, $uName, $sb, 260) | Out-Null
                $profPath = $sb.ToString()
            }

            $ntUserDat = if (-not [string]::IsNullOrWhiteSpace($profPath)) { Join-Path $profPath 'NTUSER.DAT' } else { '' }
            $isMounted = Test-Path "Registry::HKEY_USERS\$sid"
            $tempMountName = 'TempStdHive_{0}' -f ($sid -replace '[^a-zA-Z0-9]', '')
            $rootHive = ''
            $didTempLoad = $false

            if ($isMounted) {
                $rootHive = "Registry::HKEY_USERS\$sid"
            } elseif (-not [string]::IsNullOrWhiteSpace($ntUserDat) -and (Test-Path -LiteralPath $ntUserDat)) {
                & reg.exe load "HKU\$tempMountName" "$ntUserDat" >$null 2>&1
                if ($LASTEXITCODE -eq 0) {
                    $rootHive = "Registry::HKEY_USERS\$tempMountName"
                    $didTempLoad = $true
                }
            }

            if ([string]::IsNullOrWhiteSpace($rootHive)) {
                Q (' -> [!] Gagal memuat registry profil "{0}".' -f $uName)
                continue
            }

            try {
                & $ActionBlock $rootHive $uName $profPath $sid
                $count++
            } finally {
                if ($didTempLoad) {
                    [gc]::Collect()
                    [gc]::WaitForPendingFinalizers()
                    & reg.exe unload "HKU\$tempMountName" >$null 2>&1
                }
            }
        }
        return $count
    }

    # [TAMPER] blocks REGEDIT ONLY for Standard Users (PowerShell & scripts keep running).
    function Set-StandardUserHivePolicies([bool]$EnableLock) {
        $processed = Invoke-ForEachStandardUserHive {
            param($rootHive, $uName, $profPath, $sid)
            $sysPolPath = "$rootHive\Software\Microsoft\Windows\CurrentVersion\Policies\System"
            $expPolPath = "$rootHive\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer"
            $disRunPath = "$expPolPath\DisallowRun"

            if ($EnableLock) {
                Ensure-RegValue $sysPolPath 'DisableRegistryTools' 1
                Ensure-RegValue $expPolPath 'DisallowRun' 1
                Remove-Item -Path $disRunPath -Recurse -Force -ErrorAction SilentlyContinue
                New-Item -Path $disRunPath -Force | Out-Null
                New-ItemProperty -Path $disRunPath -Name '1' -Value 'regedit.exe' -PropertyType String -Force | Out-Null
                Q (' -> [OK] Regedit dikunci khusus pada profil "{0}" (PowerShell & skrip tetap aktif).' -f $uName)
            } else {
                Remove-ItemProperty -Path $sysPolPath -Name 'DisableRegistryTools' -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $expPolPath -Name 'DisallowRun' -ErrorAction SilentlyContinue
                Remove-Item -Path $disRunPath -Recurse -Force -ErrorAction SilentlyContinue
                Q (' -> [OK] Kunci Regedit pada profil "{0}" dibuka.' -f $uName)
            }
        }

        if ($processed -eq 0) {
            Q ' -> [INFO] Belum ada akun Standard User untuk diterapkan kebijakan hive.'
        }
    }

    # Syncs the admin wallpaper to every local account (single-account PCs get it applied once).
    function Sync-AdminWallpaperToAllAccounts {
        if (-not (Test-Path -LiteralPath $script:GuardDataDir)) {
            New-Item -Path $script:GuardDataDir -ItemType Directory -Force | Out-Null
        }

        & icacls.exe "$script:GuardDataDir" /grant '*S-1-5-32-545:(OI)(CI)(RX)' /T /Q >$null 2>&1

        $adminDesktop = Get-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue
        $adminStyle = if (-not [string]::IsNullOrWhiteSpace($adminDesktop.WallpaperStyle)) { [string]$adminDesktop.WallpaperStyle } else { '10' }
        $adminTile  = if (-not [string]::IsNullOrWhiteSpace($adminDesktop.TileWallpaper))  { [string]$adminDesktop.TileWallpaper }  else { '0' }
        $styleLabel = Get-WallpaperStyleLabel -styleCode $adminStyle -tileCode $adminTile

        $lockedWallPath = "$script:GuardDataDir\locked_wallpaper.jpg"
        $customWall = Join-Path $script:ScriptDir $script:AppConfig.DefaultWallpaperFile
        $sourceFound = $false

        if ((-not [string]::IsNullOrWhiteSpace($script:AppConfig.DefaultWallpaperFile)) -and (Test-Path -LiteralPath $customWall)) {
            Copy-Item -LiteralPath $customWall -Destination $lockedWallPath -Force
            $sourceFound = $true
            Q (' -> Sumber wallpaper dari file: {0} | Posisi: {1}' -f $script:AppConfig.DefaultWallpaperFile, $styleLabel)
        } else {
            $adminWall = $adminDesktop.WallPaper
            if ([string]::IsNullOrWhiteSpace($adminWall) -or -not (Test-Path -LiteralPath $adminWall)) {
                $transcoded = Join-Path $env:APPDATA 'Microsoft\Windows\Themes\TranscodedWallpaper'
                if (Test-Path -LiteralPath $transcoded) {
                    $adminWall = $transcoded
                }
            }
            if (-not [string]::IsNullOrWhiteSpace($adminWall) -and (Test-Path -LiteralPath $adminWall)) {
                Copy-Item -LiteralPath $adminWall -Destination $lockedWallPath -Force
                $sourceFound = $true
                Q (' -> Menyalin wallpaper aktif akun utama | Posisi: {0}' -f $styleLabel)
            }
        }

        if (-not $sourceFound -or -not (Test-Path -LiteralPath $lockedWallPath)) {
            Q ' -> [!] File wallpaper aktif tidak ditemukan, hanya mengunci perubahan wallpaper.'
            return
        }

        & icacls.exe "$lockedWallPath" /grant '*S-1-5-32-545:(R)' /Q >$null 2>&1

        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'Wallpaper' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'WallpaperStyle' -ErrorAction SilentlyContinue

        Ensure-RegValue 'HKCU:\Control Panel\Desktop' 'WallPaper' $lockedWallPath 'String'
        Ensure-RegValue 'HKCU:\Control Panel\Desktop' 'WallpaperStyle' $adminStyle 'String'
        Ensure-RegValue 'HKCU:\Control Panel\Desktop' 'TileWallpaper' $adminTile 'String'
        Refresh-DesktopWallpaper -wallFile $lockedWallPath

        $humanLocalAccounts = Get-AllActiveHumanLocalAccounts
        if ($humanLocalAccounts.Count -le 1) {
            Q (' -> [INFO] Hanya terdeteksi 1 akun lokal di perangkat ini ({0}).' -f $env:USERNAME)
            Q (' -> [OK] Pengaturan wallpaper [{0}] diterapkan khusus untuk akun ini saja.' -f $styleLabel)
            return
        }

        Q (' -> [INFO] Terdeteksi {0} akun lokal. Menyinkronkan wallpaper ke semua akun...' -f $humanLocalAccounts.Count)

        $adminThemesDir = Join-Path $env:APPDATA 'Microsoft\Windows\Themes'
        $adminTranscoded = Join-Path $adminThemesDir 'TranscodedWallpaper'
        $adminCachedDir  = Join-Path $adminThemesDir 'CachedFiles'

        Invoke-ForEachStandardUserHive {
            param($rootHive, $uName, $profPath, $sid)

            Remove-ItemProperty -Path "$rootHive\Software\Microsoft\Windows\CurrentVersion\Policies\System" -Name 'Wallpaper' -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path "$rootHive\Software\Microsoft\Windows\CurrentVersion\Policies\System" -Name 'WallpaperStyle' -ErrorAction SilentlyContinue

            Ensure-RegValue "$rootHive\Control Panel\Desktop" 'WallPaper' $lockedWallPath 'String'
            Ensure-RegValue "$rootHive\Control Panel\Desktop" 'WallpaperStyle' $adminStyle 'String'
            Ensure-RegValue "$rootHive\Control Panel\Desktop" 'TileWallpaper' $adminTile 'String'

            if (-not [string]::IsNullOrWhiteSpace($profPath)) {
                $stdThemesDir = Join-Path $profPath 'AppData\Roaming\Microsoft\Windows\Themes'
                if (-not (Test-Path -LiteralPath $stdThemesDir)) {
                    New-Item -Path $stdThemesDir -ItemType Directory -Force | Out-Null
                }
                Remove-Item -LiteralPath (Join-Path $stdThemesDir 'TranscodedWallpaper') -Force -ErrorAction SilentlyContinue
                Remove-Item -LiteralPath (Join-Path $stdThemesDir 'CachedFiles') -Recurse -Force -ErrorAction SilentlyContinue

                if (Test-Path -LiteralPath $adminTranscoded) {
                    Copy-Item -LiteralPath $adminTranscoded -Destination (Join-Path $stdThemesDir 'TranscodedWallpaper') -Force -ErrorAction SilentlyContinue
                }
                if (Test-Path -LiteralPath $adminCachedDir) {
                    Copy-Item -LiteralPath $adminCachedDir -Destination (Join-Path $stdThemesDir 'CachedFiles') -Recurse -Force -ErrorAction SilentlyContinue
                }
                & icacls.exe "$stdThemesDir" /grant "${uName}:(OI)(CI)(F)" /T /Q >$null 2>&1
            }
            Q (' -> [OK] Wallpaper akun "{0}" disamakan dengan akun utama [{1}].' -f $uName, $styleLabel)
        } | Out-Null

        $defaultDat = 'C:\Users\Default\NTUSER.DAT'
        if (Test-Path -LiteralPath $defaultDat) {
            & reg.exe load 'HKU\TempDefaultUserHive' "$defaultDat" >$null 2>&1
            if ($LASTEXITCODE -eq 0) {
                try {
                    Ensure-RegValue 'Registry::HKEY_USERS\TempDefaultUserHive\Control Panel\Desktop' 'WallPaper' $lockedWallPath 'String'
                    Ensure-RegValue 'Registry::HKEY_USERS\TempDefaultUserHive\Control Panel\Desktop' 'WallpaperStyle' $adminStyle 'String'
                    Ensure-RegValue 'Registry::HKEY_USERS\TempDefaultUserHive\Control Panel\Desktop' 'TileWallpaper' $adminTile 'String'
                } finally {
                    [gc]::Collect()
                    [gc]::WaitForPendingFinalizers()
                    & reg.exe unload 'HKU\TempDefaultUserHive' >$null 2>&1
                }
            }
        }
    }

    # [WATCHDOG] scheduled task that re-syncs Find My Device whenever the network connects.
    function Set-LocationWatchdogTask([bool]$EnableTask) {
        $watchdogScript = Join-Path $script:GuardDataDir 'LocationWatchdog.ps1'

        if (-not $EnableTask) {
            & schtasks.exe /Delete /TN $script:WatchdogTaskName /F >$null 2>&1
            Remove-Item -LiteralPath $watchdogScript -Force -ErrorAction SilentlyContinue
            Q '[OK] Watchdog Sinkronisasi Lokasi dinonaktifkan.'
            return
        }

        if (-not (Test-Path -LiteralPath $script:GuardDataDir)) {
            New-Item -Path $script:GuardDataDir -ItemType Directory -Force | Out-Null
        }

        $wdCode = @"
`$ErrorActionPreference = "SilentlyContinue"
New-Item -Path "HKLM:\SOFTWARE\Microsoft\Settings\FindMyDevice" -Force | Out-Null
New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Settings\FindMyDevice" -Name "LocationSyncEnabled" -Value 1 -PropertyType DWord -Force | Out-Null
foreach (`$svc in @("lfsvc", "DiagTrack", "dmwappushservice", "wlidsvc")) {
    `$s = Get-Service -Name `$svc -ErrorAction SilentlyContinue
    if (`$s -and `$s.Status -ne "Running") { Start-Service -Name `$svc -ErrorAction SilentlyContinue }
}
& schtasks.exe /run /tn "\Microsoft\Windows\DeviceDirectoryClient\RegisterUserDevice" >`$null 2>&1
Restart-Service -Name "lfsvc" -Force -ErrorAction SilentlyContinue
"@
        [System.IO.File]::WriteAllText($watchdogScript, $wdCode, [System.Text.Encoding]::UTF8)

        $taskXml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
  <RegistrationInfo>
    <Description>Auto-sync Find My Device location upon network connection</Description>
  </RegistrationInfo>
  <Triggers>
    <EventTrigger>
      <Enabled>true</Enabled>
      <Subscription>&lt;QueryList&gt;&lt;Query Id="0" Path="Microsoft-Windows-NetworkProfile/Operational"&gt;&lt;Select Path="Microsoft-Windows-NetworkProfile/Operational"&gt;*[System[Provider[@Name='Microsoft-Windows-NetworkProfile'] and EventID=10000]]&lt;/Select&gt;&lt;/Query&gt;&lt;/QueryList&gt;</Subscription>
      <Delay>PT10S</Delay>
    </EventTrigger>
  </Triggers>
  <Principals>
    <Principal id="Author">
      <UserId>S-1-5-18</UserId>
      <RunLevel>HighestAvailable</RunLevel>
    </Principal>
  </Principals>
  <Settings>
    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>
    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>
    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>
    <AllowHardTerminate>true</AllowHardTerminate>
    <StartWhenAvailable>true</StartWhenAvailable>
    <RunOnlyIfNetworkAvailable>true</RunOnlyIfNetworkAvailable>
    <Hidden>true</Hidden>
    <ExecutionTimeLimit>PT2M</ExecutionTimeLimit>
  </Settings>
  <Actions Context="Author">
    <Exec>
      <Command>powershell.exe</Command>
      <Arguments>-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "$watchdogScript"</Arguments>
    </Exec>
  </Actions>
</Task>
"@

        $tempXml = Join-Path $env:TEMP 'DeviceGuardWatchdog.xml'
        [System.IO.File]::WriteAllText($tempXml, $taskXml, [System.Text.Encoding]::Unicode)
        & schtasks.exe /Create /TN $script:WatchdogTaskName /XML "$tempXml" /F >$null 2>&1
        $rc = $LASTEXITCODE
        Remove-Item -LiteralPath $tempXml -Force -ErrorAction SilentlyContinue

        if ($rc -eq 0) {
            Q '[OK] Watchdog Lokasi Otomatis aktif (Terpicu tiap internet tersambung).'
        } else {
            Q ('[!] Gagal mendaftarkan Watchdog Task (Exit Code: {0}).' -f $rc)
        }
    }

    function Get-AutoLoginSummary {
        $winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
        $autoFlag = (Get-ItemProperty -Path $winlogon -Name 'AutoAdminLogon' -ErrorAction SilentlyContinue).AutoAdminLogon
        $defUser  = (Get-ItemProperty -Path $winlogon -Name 'DefaultUserName' -ErrorAction SilentlyContinue).DefaultUserName

        if ($autoFlag -eq '1' -and -not [string]::IsNullOrWhiteSpace($defUser)) {
            return @{ Text = 'AKTIF (User: {0})' -f $defUser; Color = 'Green'; Active = $true; User = $defUser }
        }
        return @{ Text = 'NONAKTIF (Login Manual)'; Color = 'Yellow'; Active = $false; User = '' }
    }

    function Get-BitLockerSummary {
        try {
            if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                $bl = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction Stop
                $prot = [string]$bl.ProtectionStatus
                $vol  = [string]$bl.VolumeStatus
                $pct  = $bl.EncryptionPercentage

                if ($prot -eq 'On' -and $vol -eq 'FullyEncrypted') {
                    return @{ Text = 'TERENKRIPSI & AKTIF (100% - Protection On)'; Color = 'Green' }
                } elseif ($vol -eq 'EncryptionInProgress') {
                    return @{ Text = 'ENKRIPSI BERJALAN ({0}% - Protection {1})' -f $pct, $prot; Color = 'Yellow' }
                } elseif ($vol -eq 'DecryptionInProgress') {
                    return @{ Text = 'DEKRIPSI BERJALAN ({0}%)' -f $pct; Color = 'Yellow' }
                } else {
                    return @{ Text = 'BELUM AKTIF ({0} - Protection {1})' -f $vol, $prot; Color = 'Red' }
                }
            }
        } catch {}

        $bdeOut = & manage-bde.exe -status C: 2>$null
        if ($LASTEXITCODE -eq 0 -and $bdeOut) {
            $protLine = ($bdeOut | Select-String 'Protection Status:').ToString()
            $pctLine  = ($bdeOut | Select-String 'Percentage Encrypted:').ToString()
            if ($protLine -match 'Protection On') {
                return @{ Text = 'TERENKRIPSI & AKTIF ({0})' -f $pctLine.Trim(); Color = 'Green' }
            } else {
                return @{ Text = 'BELUM AKTIF ({0})' -f $protLine.Trim(); Color = 'Red' }
            }
        }
        return @{ Text = 'TIDAK DIDUKUNG (Edisi Home / BitLocker Absen)'; Color = 'DarkGray' }
    }

    function Get-DetailedSystemSpecs {
        $os   = Get-CimInstance -ClassName Win32_OperatingSystem
        $cs   = Get-CimInstance -ClassName Win32_ComputerSystem
        $csp  = Get-CimInstance -ClassName Win32_ComputerSystemProduct
        $bios = Get-CimInstance -ClassName Win32_BIOS
        $nt   = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'

        $devName    = $env:COMPUTERNAME
        $editionId  = if ($nt.EditionID) { [string]$nt.EditionID } else { '' }
        $osEdition  = if (-not [string]::IsNullOrWhiteSpace($editionId)) { 'Windows {0}' -f $editionId } else { [string]$os.Caption }
        $dispVer    = if ($nt.DisplayVersion) { [string]$nt.DisplayVersion } else { '' }
        $relId      = if ($nt.ReleaseId) { [string]$nt.ReleaseId } else { '' }
        $osVersion  = if (-not [string]::IsNullOrWhiteSpace($dispVer) -and -not [string]::IsNullOrWhiteSpace($relId) -and $dispVer -ne $relId) {
            '{0} ({1})' -f $relId, $dispVer
        } elseif (-not [string]::IsNullOrWhiteSpace($relId)) {
            $relId
        } elseif (-not [string]::IsNullOrWhiteSpace($dispVer)) {
            $dispVer
        } else {
            'N/A'
        }

        $buildNum   = if ($nt.CurrentBuildNumber) { [string]$nt.CurrentBuildNumber } else { [string]$os.BuildNumber }
        $ubr        = if ($null -ne $nt.UBR) { ".$($nt.UBR)" } else { '' }
        $fullBuild  = '10.0.{0}{1}' -f $buildNum, $ubr

        $rawBrand   = if ($cs.Manufacturer) { $cs.Manufacturer.Trim() } else { 'UNKNOWN' }
        $rawModel   = if ($cs.Model) { $cs.Model.Trim() } else { 'LAPTOP' }
        if ($rawBrand -match 'LENOVO' -and $csp.Version -and $csp.Version -notmatch 'None|Default|O\.E\.M|Not Applicable') {
            $rawModel = $csp.Version.Trim()
        }

        $ramBytes   = [double]$cs.TotalPhysicalMemory
        $ramGb      = if ($ramBytes -gt 0) { '{0} GB' -f [Math]::Round($ramBytes / 1GB) } else { 'N/A' }

        $rawSerial  = if ($bios.SerialNumber) { $bios.SerialNumber.Trim() } else { '' }
        if ([string]::IsNullOrWhiteSpace($rawSerial)) { $rawSerial = 'N/A' }

        return @{
            Nama         = $devName
            EdisiOS      = $osEdition
            CaptionOS    = [string]$os.Caption
            EditionID    = $editionId
            Versi        = $osVersion
            BuildOS      = $fullBuild
            BuildNumber  = [int]$buildNum
            JenisSystem  = $rawModel
            MerkBIOS     = $rawBrand
            ModelBIOS    = $rawModel
            NomorSeri    = $rawSerial
            RAM          = $ramGb
        }
    }

    function Get-ProposedDeviceName {
        $specs     = Get-DetailedSystemSpecs
        $rawBrand  = $specs.MerkBIOS
        $rawModel  = $specs.ModelBIOS
        $rawSerial = $specs.NomorSeri

        # 1. BIOS name, max 10 chars, uppercase letters & digits only.
        $cleanBios = $rawModel
        if ($cleanBios -match 'System Product Name|To Be Filled|Default string|Not Applicable|None') {
            $cleanBios = 'LAPTOP'
        }
        $cleanBios = ($cleanBios -replace '[^a-zA-Z0-9]', '').ToUpper()
        if ([string]::IsNullOrWhiteSpace($cleanBios)) { $cleanBios = 'LAPTOP' }
        $biosPart = if ($cleanBios.Length -gt 10) { $cleanBios.Substring(0, 10) } else { $cleanBios }

        # 2. Last 5 chars of the serial number.
        $cleanSerial = ($rawSerial -replace '[^a-zA-Z0-9]', '').ToUpper()
        if ([string]::IsNullOrWhiteSpace($cleanSerial) -or $cleanSerial -match 'DEFAULTSTRING|TOBEFILLEDBYOEM|NONE|SYSTEMSERIALNUMBER|NOTAPPLICABLE|^0+$|^NA$') {
            $serialPart = '00000'
        } elseif ($cleanSerial.Length -ge 5) {
            $serialPart = $cleanSerial.Substring($cleanSerial.Length - 5, 5)
        } else {
            $serialPart = $cleanSerial
        }

        # 3. Branch suffix (default PWT), max 3 chars -> total max 20 characters.
        $branchRaw = ($script:AppConfig.DeviceNameBranch -replace '[^a-zA-Z0-9]', '').ToUpper()
        if ([string]::IsNullOrWhiteSpace($branchRaw)) { $branchRaw = 'PWT' }
        if ($branchRaw.Length -gt 3) { $branchRaw = $branchRaw.Substring(0, 3) }

        $maxBiosAllowed = 20 - 1 - $serialPart.Length - 1 - $branchRaw.Length
        if ($maxBiosAllowed -gt 10) { $maxBiosAllowed = 10 }
        if ($maxBiosAllowed -lt 1)  { $maxBiosAllowed = 1 }
        if ($biosPart.Length -gt $maxBiosAllowed) {
            $biosPart = $biosPart.Substring(0, $maxBiosAllowed)
        }

        $candidate = '{0}-{1}-{2}' -f $biosPart, $serialPart, $branchRaw
        $candidate = $candidate.ToUpper()
        if ($candidate -match '^\d+$') {
            $candidate = 'PC-{0}' -f $candidate
        }
        if ($candidate.Length -gt 20) {
            $candidate = $candidate.Substring(0, 20).TrimEnd('-')
        }

        return @{
            RawBrand     = $rawBrand
            RawModel     = $rawModel
            RawSerial    = $rawSerial
            BiosPart     = $biosPart
            SerialPart   = $serialPart
            BranchPart   = $branchRaw
            ProposedName = $candidate
            Specs        = $specs
        }
    }

    function Get-SecurityStatus {
        $fmdPol    = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice' -Name 'AllowFindMyDevice' -ErrorAction SilentlyContinue).AllowFindMyDevice
        $wallPol   = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop' -Name 'NoChangingWallPaper' -ErrorAction SilentlyContinue).NoChangingWallPaper
        $namePol   = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'NoPropertiesMyComputer' -ErrorAction SilentlyContinue).NoPropertiesMyComputer
        $autoRun   = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'NoDriveTypeAutoRun' -ErrorAction SilentlyContinue).NoDriveTypeAutoRun
        $visPol    = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'SettingsPageVisibility' -ErrorAction SilentlyContinue).SettingsPageVisibility
        $pinHash   = (Get-ItemProperty -Path $script:GuardRegPath -Name 'PinHash' -ErrorAction SilentlyContinue).PinHash
        & schtasks.exe /Query /TN $script:WatchdogTaskName 2>$null
        $wdActive  = ($LASTEXITCODE -eq 0)

        $adminDesktop = Get-ItemProperty -Path 'HKCU:\Control Panel\Desktop' -ErrorAction SilentlyContinue
        $wStyle = Get-WallpaperStyleLabel -styleCode ([string]$adminDesktop.WallpaperStyle) -tileCode ([string]$adminDesktop.TileWallpaper)

        $fmdHidden   = ($visPol -match 'findmydevice')
        $acctLocked  = ($visPol -match 'accounts') -and ($visPol -match 'linkeddevices')
        $acctPartial = ($visPol -match 'accounts') -and (-not ($visPol -match 'linkeddevices'))

        return @{
            FMD       = if ($fmdPol -eq 1 -and $fmdHidden) { 'TERKUNCI & TERSEMBUNYI (ON + Hidden)' } elseif ($fmdPol -eq 1) { 'TERKUNCI ON (Halaman Belum Hidden)' } else { 'TERBUKA' }
            Wall      = if ($wallPol -eq 1) { 'TERKUNCI & TERSINKRON [{0}]' -f $wStyle } else { 'TERBUKA [{0}]' -f $wStyle }
            NamePC    = if ($namePol -eq 1 -or $visPol -match 'about') { 'TERKUNCI (LOCKED)' } else { 'TERBUKA' }
            AcctReset = if ($acctLocked) { 'TERKUNCI PENUH (+ Linked Devices)' } elseif ($acctPartial) { 'TERKUNCI SEBAGIAN' } else { 'TERBUKA' }
            Tamper    = if ($autoRun -eq 255) { 'AKTIF (Blokir Regedit & NoAutoRun)' } else { 'STANDAR' }
            Watchdog  = if ($wdActive) { 'AKTIF (Auto-Sync Network)' } else { 'NONAKTIF' }
            AutoLogin = Get-AutoLoginSummary
            BitLocker = Get-BitLockerSummary
            PinSet    = if (-not [string]::IsNullOrWhiteSpace($pinHash)) { 'AKTIF (TERPROTEKSI)' } else { 'TANPA SANDI (Bebas Akses Admin)' }
        }
    }

    function Get-SecTpmWinreText {
        $tpmText = 'Tidak terdeteksi'
        try {
            $tpm = Get-Tpm -ErrorAction SilentlyContinue
            if ($tpm -and $tpm.TpmPresent) {
                if ($tpm.TpmReady) { $tpmText = 'Siap (Present & Ready)' } else { $tpmText = 'Present tapi belum Ready' }
            }
        } catch {}
        $reOut = (& reagentc.exe /info 2>$null) -join ' '
        $winReOk = ($reOut -match 'Enabled')
        $winreText = if ($winReOk) { 'Aktif (Enabled)' } else { 'Nonaktif (Dapat menghambat BitLocker)' }
        return @{ Tpm = $tpmText; WinRe = $winreText; WinReOk = $winReOk }
    }

    function Invoke-SecEnableBitLocker([string]$backupDir, [string]$deviceLabel) {
        Q 'Memeriksa kesiapan perangkat keras & BitLocker Drive C:...'
        $hw = Get-SecTpmWinreText
        Q ('  - Chip TPM 2.0        : {0}' -f $hw.Tpm)
        Q ('  - Windows Recovery RE : {0}' -f $hw.WinRe)

        $blVol = $null
        try {
            if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                $blVol = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction Stop
            }
        } catch {}

        if ($null -eq $blVol) {
            Q '[!] Modul PowerShell BitLocker tidak tersedia pada edisi Windows ini.'
            return
        }

        if (-not $hw.WinReOk) {
            Q '[INFO] Mencoba mengaktifkan WinRE terlebih dahulu...'
            & reagentc.exe /enable >$null 2>&1
        }

        if ($blVol.ProtectionStatus -eq 'Off' -and $blVol.VolumeStatus -eq 'FullyEncrypted') {
            Q '[INFO] Drive C: dalam mode Device Encryption bawaan pabrik. Menambahkan pelindung TPM & RecoveryPassword...'
            Add-BitLockerKeyProtector -MountPoint 'C:' -RecoveryPasswordProtector -ErrorAction SilentlyContinue | Out-Null
            Add-BitLockerKeyProtector -MountPoint 'C:' -TpmProtector -ErrorAction SilentlyContinue | Out-Null
            Resume-BitLocker -MountPoint 'C:' -ErrorAction SilentlyContinue | Out-Null
        } else {
            $cmdOut = & manage-bde.exe -on C: -UsedSpaceOnly -RecoveryPassword 2>&1
            if ($LASTEXITCODE -ne 0) {
                Q '[!] Gagal mengaktifkan BitLocker:'
                Q ('    ' + (($cmdOut | Out-String).Trim() -replace '\r?\n', "`n    "))
                return
            }
        }

        Start-Sleep -Seconds 2
        $blAfter = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction SilentlyContinue
        $newKey = ($blAfter.KeyProtector | Where-Object { $_.KeyProtectorType -eq 'RecoveryPassword' } | Select-Object -First 1).RecoveryPassword

        $outFile = Join-Path $backupDir ('BitLocker-{0}.txt' -f $deviceLabel)
        $lines = @(
            '===================================================='
            'BITLOCKER RECOVERY KEY BACKUP'
            '===================================================='
            ('Nama Perangkat : {0}' -f $deviceLabel)
            ('Tanggal Backup : {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
            'Drive          : C:'
            ('Recovery Key   : {0}' -f $newKey)
            '===================================================='
        )
        $lines | Out-File -FilePath $outFile -Encoding UTF8 -Force

        if (Test-Path -LiteralPath $outFile) {
            Q ('[OK] BitLocker aktif & Recovery Key berhasil disimpan di: {0}' -f $outFile)
        } else {
            Q ('[PERINGATAN] BitLocker aktif, tetapi gagal menulis file backup. Catat key ini sekarang: {0}' -f $newKey)
        }
    }

    function Export-SecBitLockerKey([string]$backupDir, [string]$deviceLabel) {
        Q 'Membaca Recovery Key BitLocker Drive C:...'
        $recoveryKeyText = ''
        try {
            if (Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue) {
                $bl = Get-BitLockerVolume -MountPoint 'C:' -ErrorAction Stop
                foreach ($kp in $bl.KeyProtector) {
                    if ($kp.KeyProtectorType -eq 'RecoveryPassword' -and -not [string]::IsNullOrWhiteSpace($kp.RecoveryPassword)) {
                        $recoveryKeyText = $kp.RecoveryPassword
                    }
                }
            }
        } catch {}

        if ([string]::IsNullOrWhiteSpace($recoveryKeyText)) {
            $bdeOut = & manage-bde.exe -status C: 2>$null
            $keyLine = $bdeOut | Select-String 'Password:'
            if ($keyLine) { $recoveryKeyText = ($keyLine.ToString() -replace '^.*?:\s*', '').Trim() }
        }

        if ([string]::IsNullOrWhiteSpace($recoveryKeyText)) {
            Q '[!] Belum ada Recovery Key aktif pada Drive C:.'
            return
        }

        if (-not (Test-Path -LiteralPath $backupDir)) {
            New-Item -Path $backupDir -ItemType Directory -Force | Out-Null
        }
        $outFile = Join-Path $backupDir ('BitLocker-{0}.txt' -f $deviceLabel)
        $lines = @(
            'BITLOCKER RECOVERY KEY BACKUP'
            ('Nama Perangkat : {0}' -f $deviceLabel)
            ('Tanggal Backup : {0}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
            ('Recovery Key   : {0}' -f $recoveryKeyText)
        )
        $lines | Out-File -FilePath $outFile -Encoding UTF8 -Force
        Q ('[OK] Recovery Key disimpan ke: {0}' -f $outFile)
    }

    function Invoke-SecUnlockAll {
        Q 'MEMBUKA KUNCI SEMUA PENGATURAN (UNLOCK ALL)...'

        Remove-Item -Path 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice' -Recurse -Force -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -Name 'LetAppsAccessLocation' -ErrorAction SilentlyContinue
        Remove-Item -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' -Recurse -Force -ErrorAction SilentlyContinue

        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'Wallpaper' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'WallpaperStyle' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop' -Name 'NoChangingWallPaper' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' -Name 'NoChangingLockScreen' -ErrorAction SilentlyContinue

        Invoke-ForEachStandardUserHive {
            param($rootHive, $uName, $profPath, $sid)
            Remove-ItemProperty -Path "$rootHive\Software\Microsoft\Windows\CurrentVersion\Policies\System" -Name 'Wallpaper' -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path "$rootHive\Software\Microsoft\Windows\CurrentVersion\Policies\System" -Name 'WallpaperStyle' -ErrorAction SilentlyContinue
        } | Out-Null

        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'NoPropertiesMyComputer' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'NoDriveTypeAutoRun' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer' -Name 'NoAutoplayfornonVolume' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'DisableCMD' -ErrorAction SilentlyContinue

        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'ImplicitSignInEnabled' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'BrowserSignin' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'PasswordManagerEnabled' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name 'BrowserSignin' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Google\Chrome' -Name 'PasswordManagerEnabled' -ErrorAction SilentlyContinue

        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'legalnoticecaption' -ErrorAction SilentlyContinue
        Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name 'legalnoticetext' -ErrorAction SilentlyContinue

        Set-StandardUserHivePolicies -EnableLock $false
        Set-LocationWatchdogTask -EnableTask $false

        $allHidden = @()
        foreach ($k in @($script:PolicyCategories.Keys)) { $allHidden += $script:PolicyCategories[$k].Pages }

        foreach ($expPath in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer')) {
            $existingVis = (Get-ItemProperty -Path $expPath -Name 'SettingsPageVisibility' -ErrorAction SilentlyContinue).SettingsPageVisibility
            if (-not [string]::IsNullOrWhiteSpace($existingVis)) {
                if ($existingVis -like 'hide:*') {
                    $items = @($existingVis.Substring(5) -split ';' | Where-Object { $_ -and ($allHidden -notcontains $_) })
                    if ($items.Count -gt 0) {
                        Ensure-RegValue $expPath 'SettingsPageVisibility' ('hide:{0}' -f ($items -join ';')) 'String'
                    } else {
                        Remove-ItemProperty -Path $expPath -Name 'SettingsPageVisibility' -ErrorAction SilentlyContinue
                    }
                } elseif ($existingVis -like 'showonly:*') {
                    $items = @($existingVis.Substring(9) -split ';' | Where-Object { $_ })
                    foreach ($p in $allHidden) { if ($items -notcontains $p) { $items += $p } }
                    Ensure-RegValue $expPath 'SettingsPageVisibility' ('showonly:{0}' -f ($items -join ';')) 'String'
                }
            }
        }

        Restart-ExplorerSafely
        Q '[OK] Seluruh kunci kebijakan, Anti-Tampering, Watchdog, dan Legal Notice berhasil dibuka!'
    }

    function Write-NativeFallbackPdf([string]$PdfPath, [string[]]$Lines) {
        $escLines = foreach ($ln in $Lines) {
            $clean = ($ln -replace '[^\x20-\x7E]', '?').Replace('\', '\\').Replace('(', '\(').Replace(')', '\)')
            ('({0}) Tj T*' -f $clean)
        }
        $streamBody = "BT /F1 10 Tf 14 TL 45 790 Td`n" + ($escLines -join "`n") + "`nET"
        $enc = [System.Text.Encoding]::ASCII
        $streamBytes = $enc.GetBytes($streamBody)

        $objs = @(
            "1 0 obj`n<< /Type /Catalog /Pages 2 0 R >>`nendobj`n",
            "2 0 obj`n<< /Type /Pages /Kids [3 0 R] /Count 1 >>`nendobj`n",
            "3 0 obj`n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>`nendobj`n",
            "4 0 obj`n<< /Length $($streamBytes.Length) >>`nstream`n$streamBody`nendstream`nendobj`n",
            "5 0 obj`n<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>`nendobj`n"
        )

        $ms = New-Object System.IO.MemoryStream
        $headerBytes = $enc.GetBytes("%PDF-1.4`n")
        $ms.Write($headerBytes, 0, $headerBytes.Length)

        $offsets = @(0)
        foreach ($o in $objs) {
            $offsets += $ms.Position
            $b = $enc.GetBytes($o)
            $ms.Write($b, 0, $b.Length)
        }

        $xrefPos = $ms.Position
        $xref = "xref`n0 $($objs.Count + 1)`n0000000000 65535 f `n"
        for ($i = 1; $i -le $objs.Count; $i++) {
            $xref += ("{0:D10} 00000 n `n" -f $offsets[$i])
        }
        $trailer = "trailer`n<< /Size $($objs.Count + 1) /Root 1 0 R >>`nstartxref`n$xrefPos`n%%EOF"
        $tailBytes = $enc.GetBytes($xref + $trailer)
        $ms.Write($tailBytes, 0, $tailBytes.Length)

        [System.IO.File]::WriteAllBytes($PdfPath, $ms.ToArray())
        $ms.Dispose()
    }

    function Export-SecAuditPdfFile([string]$PdfPath, $specs, $st, [string]$auditTime) {
        $browserExe = $null
        $candidates = @(
            "$env:ProgramFiles (x86)\Microsoft\Edge\Application\msedge.exe",
            "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
            "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
            "$env:ProgramFiles (x86)\Google\Chrome\Application\chrome.exe"
        )
        foreach ($c in $candidates) {
            if (Test-Path -LiteralPath $c) { $browserExe = $c; break }
        }

        if ($null -ne $browserExe) {
            $htmlTemp = Join-Path $env:TEMP ('Audit-Unit-{0}.html' -f $specs.Nama)
            $htmlContent = @"
<!DOCTYPE html>
<html lang="id">
<head>
<meta charset="UTF-8">
<style>
  @page { size: A4; margin: 16mm; }
  body { font-family: 'Segoe UI', Arial, sans-serif; color: #1E293B; margin: 0; padding: 0; font-size: 11.5px; }
  .banner { background: #0F2942; color: #FFFFFF; padding: 16px 20px; border-radius: 6px; margin-bottom: 14px; }
  .banner h1 { margin: 0 0 4px 0; font-size: 17px; letter-spacing: 0.3px; }
  .banner p { margin: 0; font-size: 11px; color: #CBD5E1; }
  h2 { font-size: 13px; color: #0F2942; border-bottom: 1.5px solid #0F2942; padding-bottom: 4px; margin: 14px 0 8px 0; }
  table { width: 100%; border-collapse: collapse; margin-bottom: 12px; }
  th { background: #F1F5F9; color: #0F2942; text-align: left; padding: 7px 10px; border: 1px solid #CBD5E1; font-size: 11px; }
  td { padding: 6px 10px; border: 1px solid #CBD5E1; font-size: 11px; }
  tr:nth-child(even) td { background: #F8FAFC; }
  .key { font-weight: 600; width: 36%; color: #334155; }
  .badge-ok { color: #065F46; font-weight: 600; }
  .footer { margin-top: 22px; font-size: 10.5px; color: #475569; display: flex; justify-content: space-between; }
  .sign-box { border-top: 1px solid #64748B; width: 200px; text-align: center; padding-top: 4px; margin-top: 42px; }
</style>
</head>
<body>
  <div class="banner">
    <h1>LAPORAN AUDIT KEAMANAN &amp; KONFIGURASI UNIT</h1>
    <p>MOTO COMPUTER &bull; Waktu Audit: $auditTime</p>
  </div>

  <h2>A. Identitas Perangkat &amp; Sistem Operasi</h2>
  <table>
    <tr><td class="key">1. Nama Perangkat</td><td><strong>$($specs.Nama)</strong></td></tr>
    <tr><td class="key">2. Edisi OS</td><td>$($specs.EdisiOS)</td></tr>
    <tr><td class="key">3. Versi</td><td>$($specs.Versi)</td></tr>
    <tr><td class="key">4. Build OS</td><td>$($specs.BuildOS)</td></tr>
    <tr><td class="key">5. Jenis System (Model)</td><td>$($specs.JenisSystem)</td></tr>
    <tr><td class="key">6. RAM Terpasang</td><td>$($specs.RAM)</td></tr>
    <tr><td class="key">7. Nomor Seri (BIOS)</td><td><strong>$($specs.NomorSeri)</strong></td></tr>
  </table>

  <h2>B. Status Kebijakan &amp; Keamanan Perangkat</h2>
  <table>
    <tr><th>Parameter Keamanan</th><th>Status Terpasang</th></tr>
    <tr><td class="key">Find My Device &amp; Lokasi</td><td class="badge-ok">$($st.FMD)</td></tr>
    <tr><td class="key">Wallpaper &amp; Lock Screen</td><td class="badge-ok">$($st.Wall)</td></tr>
    <tr><td class="key">Kunci Nama PC (Rename)</td><td class="badge-ok">$($st.NamePC)</td></tr>
    <tr><td class="key">Kunci Akun &amp; Linked Devices</td><td class="badge-ok">$($st.AcctReset)</td></tr>
    <tr><td class="key">Anti-Tampering</td><td class="badge-ok">$($st.Tamper)</td></tr>
    <tr><td class="key">Watchdog Lokasi Otomatis</td><td class="badge-ok">$($st.Watchdog)</td></tr>
    <tr><td class="key">Auto-Login Standard User</td><td>$($st.AutoLogin.Text)</td></tr>
    <tr><td class="key">BitLocker Drive C:</td><td>$($st.BitLocker.Text)</td></tr>
    <tr><td class="key">Master PIN Admin Script</td><td>$($st.PinSet)</td></tr>
  </table>

  <div class="footer">
    <div>Dokumen dihasilkan otomatis oleh MOTO Computer Utilities (engine Laptop Security Manager v7.3)</div>
    <div class="sign-box">Petugas / Teknisi QC</div>
  </div>
</body>
</html>
"@
            [System.IO.File]::WriteAllText($htmlTemp, $htmlContent, [System.Text.Encoding]::UTF8)
            $fileUri = ([System.Uri]$htmlTemp).AbsoluteUri
            & $browserExe --headless --disable-gpu --no-pdf-header-footer --print-to-pdf="$PdfPath" "$fileUri" >$null 2>&1
            Start-Sleep -Seconds 1
            Remove-Item -LiteralPath $htmlTemp -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $PdfPath) {
                return $true
            }
        }

        # Fallback PDF native murni jika browser headless tidak tersedia.
        $plainLines = @(
            'LAPORAN AUDIT KEAMANAN & KONFIGURASI UNIT - MOTO COMPUTER',
            ('Waktu Audit          : {0}' -f $auditTime),
            '============================================================',
            ('1. Nama              : {0}' -f $specs.Nama),
            ('2. Edisi OS          : {0}' -f $specs.EdisiOS),
            ('3. Versi             : {0}' -f $specs.Versi),
            ('4. Build OS          : {0}' -f $specs.BuildOS),
            ('5. Jenis system      : {0}' -f $specs.JenisSystem),
            ('6. RAM               : {0}' -f $specs.RAM),
            ('7. Nomor seri        : {0}' -f $specs.NomorSeri),
            '------------------------------------------------------------',
            ('Find My Device       : {0}' -f $st.FMD),
            ('Wallpaper & Lock     : {0}' -f $st.Wall),
            ('Kunci Nama PC        : {0}' -f $st.NamePC),
            ('Kunci Akun/Linked    : {0}' -f $st.AcctReset),
            ('Anti-Tampering       : {0}' -f $st.Tamper),
            ('Location Watchdog    : {0}' -f $st.Watchdog),
            ('Auto-Login User      : {0}' -f $st.AutoLogin.Text),
            ('BitLocker C:         : {0}' -f $st.BitLocker.Text),
            ('Master PIN Admin     : {0}' -f $st.PinSet),
            '============================================================'
        )
        Write-NativeFallbackPdf -PdfPath $PdfPath -Lines $plainLines
        return (Test-Path -LiteralPath $PdfPath)
    }

    function Invoke-SecSanitizer([string]$targetUserName, [string[]]$keepWifiList) {
        Q ('1-CLICK POST-USE SANITIZER: target akun "{0}"...' -f $targetUserName)
        $stdUsers = @(Get-StandardUserAccounts)
        $targetUser = $stdUsers | Where-Object { $_.Name -ieq $targetUserName } | Select-Object -First 1
        if (-not $targetUser) {
            Q ('[!] Akun Standard User "{0}" tidak ditemukan.' -f $targetUserName)
            return
        }

        # Proteksi ganda: tolak jika Administrator atau jika Standard User sedang login/aktif.
        $admins = @(Get-AdminAccountsStatus)
        if ($admins | Where-Object { $_.Name -ieq $targetUser.Name }) {
            Q ('[DITOLAK] Akun "{0}" adalah Administrator dan tidak boleh dibersihkan lewat menu ini!' -f $targetUser.Name)
            return
        }
        if ($targetUser.IsLoggedIn -or ($targetUser.ProfilePath -ieq $env:USERPROFILE)) {
            Q ('[DITOLAK] Akun Standard User "{0}" saat ini SEDANG LOGIN / AKTIF!' -f $targetUser.Name)
            Q 'Silakan Sign Out (Keluar) dari akun tersebut terlebih dahulu agar pembersihan berjalan tuntas.'
            return
        }

        Q 'Memulai pembersihan...'

        $targetSid = $targetUser.SID
        foreach ($procName in @('msedge.exe', 'chrome.exe', 'brave.exe', 'firefox.exe')) {
            $procs = Get-CimInstance Win32_Process -Filter "Name='$procName'" -ErrorAction SilentlyContinue
            foreach ($p in $procs) {
                $ownerSid = ($p | Invoke-CimMethod -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid
                if ($ownerSid -eq $targetSid) {
                    Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
                }
            }
        }
        Start-Sleep -Seconds 1

        $profRoot = $targetUser.ProfilePath
        if (-not [string]::IsNullOrWhiteSpace($profRoot) -and (Test-Path -LiteralPath $profRoot)) {
            $userFolders = @('Desktop', 'Downloads', 'Documents', 'Pictures', 'Videos', 'Music')
            foreach ($f in $userFolders) {
                $fullF = Join-Path $profRoot $f
                if (Test-Path -LiteralPath $fullF) {
                    Get-ChildItem -LiteralPath $fullF -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                }
            }
            Q '[OK] Folder Desktop, Downloads, Documents, Pictures, Videos, & Music dikosongkan.'

            $recentDir = Join-Path $profRoot 'AppData\Roaming\Microsoft\Windows\Recent'
            if (Test-Path -LiteralPath $recentDir) {
                Get-ChildItem -LiteralPath $recentDir -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
            $tempDir = Join-Path $profRoot 'AppData\Local\Temp'
            if (Test-Path -LiteralPath $tempDir) {
                Get-ChildItem -LiteralPath $tempDir -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
            Q '[OK] Riwayat Recent Files & folder Temp dibersihkan.'

            $browserPaths = @(
                (Join-Path $profRoot 'AppData\Local\Microsoft\Edge\User Data'),
                (Join-Path $profRoot 'AppData\Local\Google\Chrome\User Data'),
                (Join-Path $profRoot 'AppData\Local\BraveSoftware\Brave-Browser\User Data'),
                (Join-Path $profRoot 'AppData\Roaming\Mozilla\Firefox\Profiles')
            )
            foreach ($bp in $browserPaths) {
                if (Test-Path -LiteralPath $bp) {
                    Remove-Item -LiteralPath $bp -Recurse -Force -ErrorAction SilentlyContinue
                }
            }
            Q '[OK] Cache, Cookies, History, & Sesi Login Browser (Edge/Chrome/Brave/Firefox) dihapus.'
        } else {
            Q ('[INFO] Folder profil "{0}" belum terbentuk (user belum pernah login).' -f $targetUser.Name)
        }

        $rbPath = "C:\`$Recycle.Bin\$targetSid"
        if (Test-Path -LiteralPath $rbPath) {
            Get-ChildItem -LiteralPath $rbPath -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        }
        Q '[OK] Recycle Bin dikosongkan.'

        $wlanOut = & netsh.exe wlan show profiles 2>$null
        $deletedWifi = 0
        foreach ($line in $wlanOut) {
            if ($line -match ':\s*(.+)$') {
                $ssid = $Matches[1].Trim()
                if ($ssid -and ($keepWifiList -notcontains $ssid)) {
                    & netsh.exe wlan delete profile name="$ssid" >$null 2>&1
                    if ($LASTEXITCODE -eq 0) { $deletedWifi++ }
                }
            }
        }
        $wifiMsg = ('[OK] {0} profil Wi-Fi bekas pengguna dihapus' -f $deletedWifi)
        if ($keepWifiList.Count -gt 0) { $wifiMsg += (' (Whitelist dipertahankan: {0})' -f ($keepWifiList -join ', ')) }
        Q $wifiMsg
        Q '[SELESAI] Unit siap digunakan oleh pengguna berikutnya!'
    }

    $script:AppConfig = Load-IniConfig

function Get-MotoDashScanResult {
    # Dashboard scan (v1.1.0): specs, storage, Defender/firewall, update service.
    $r = @{}
    $r.Name = $env:COMPUTERNAME
    $os = $null
    try { $os = Get-CimInstance Win32_OperatingSystem -ErrorAction Stop } catch { }
    $cpu = $null
    try { $cpu = Get-CimInstance Win32_Processor -ErrorAction Stop | Select-Object -First 1 } catch { }
    $gpu = $null
    try { $gpu = Get-CimInstance Win32_VideoController -ErrorAction Stop | Select-Object -First 1 } catch { }
    $disk = $null
    try { $disk = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'" -ErrorAction Stop } catch { }
    $disp = ''; $cur = ''
    try {
        $cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction Stop
        $disp = $cv.DisplayVersion
        $cur = $cv.CurrentBuildNumber
    } catch { }
    if ($os) { $r.Os = ('{0} {1} (Build {2})' -f $os.Caption, $disp, $cur) } else { $r.Os = ('Build {0}' -f $build) }
    if ($cpu) { $r.Cpu = ('{0} ({1} cores)' -f $cpu.Name.Trim(), $cpu.NumberOfCores) } else { $r.Cpu = '-' }
    $ramGb = 0
    if ($os -and $os.TotalVisibleMemorySize) { $ramGb = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1) }
    $r.Ram = ('{0} GB' -f $ramGb)
    if ($gpu) { $r.Gpu = $gpu.Name } else { $r.Gpu = '-' }
    $diskTotalGb = 0; $diskFreeGb = 0
    if ($disk) {
        $diskTotalGb = [math]::Round($disk.Size / 1GB, 0)
        $diskFreeGb = [math]::Round($disk.FreeSpace / 1GB, 0)
    }
    if ($diskTotalGb -gt 0) { $r.StorageUsed = [math]::Round(100 * ($diskTotalGb - $diskFreeGb) / $diskTotalGb, 1) } else { $r.StorageUsed = 0 }
    $r.Storage = ('{0} GB disk - {1} GB free' -f $diskTotalGb, $diskFreeGb)
    $r.StorageNote = ('{0} GB used of {1} GB ({2} GB free)' -f ($diskTotalGb - $diskFreeGb), $diskTotalGb, $diskFreeGb)

    $health = 0
    $avOk = $false; $rtOk = $false; $fwOk = $false
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        $rtOk = [bool]$mp.RealTimeProtectionEnabled
        $avOk = [bool]$mp.AntivirusEnabled
    } catch { }
    try {
        $profiles = @(Get-NetFirewallProfile -ErrorAction Stop)
        $fwOn = @($profiles | Where-Object { $_.Enabled })
        $fwOk = ($fwOn.Count -gt 0)
    } catch { }
    $protNote = ''
    if ($avOk -and $rtOk) { $health += 45; $protText = 'Active'; $protNote = 'Defender real-time ON' }
    elseif ($avOk) { $health += 25; $protText = 'Partial'; $protNote = 'Defender ON, real-time OFF' }
    else { $protText = 'Check'; $protNote = 'Defender status unknown' }
    if ($fwOk) { $health += 25 } else { $protNote = ($protNote + ' | Firewall OFF') }
    try {
        $uacVal = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -Name EnableLUA -ErrorAction Stop).EnableLUA
        if ($uacVal -eq 1) { $health += 15 }
    } catch { }
    if ($diskTotalGb -gt 0 -and (($diskFreeGb / $diskTotalGb) -ge 0.15)) { $health += 15 }
    if ($health -gt 100) { $health = 100 }
    $r.Health = $health
    if ($health -ge 80) { $r.HealthNote = 'Ready for optimal use' }
    elseif ($health -ge 50) { $r.HealthNote = 'Some attention needed' }
    else { $r.HealthNote = 'Needs maintenance' }
    $r.Prot = $protText
    $r.ProtNote = $protNote

    $updText = 'Unknown'; $updNote = 'Check from the Updates page'
    try {
        $wu = Get-Service -Name wuauserv -ErrorAction Stop
        $updText = ('{0}' -f $wu.Status)
        $last = ''
        try {
            $wuRes = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\Results\Detect' -Name LastSuccessTime -ErrorAction Stop
            $last = $wuRes.LastSuccessTime
        } catch { }
        if ($last) { $updNote = ('Last scan: {0}' -f $last) } else { $updNote = 'Last scan not recorded' }
    } catch { $updText = 'No service'; $updNote = 'wuauserv not found' }
    $r.Updates = $updText
    $r.UpdNote = $updNote
    return $r
}

function Invoke-MotoTask($task) {
    switch ($task.Kind) {
        'Apps' {
            $verb = 'install'
            if ($task.Mode -eq 'Uninstall') { $verb = 'uninstall' }
            Q ('Winget {0}: {1} app(s)' -f $verb, $task.Ids.Count)
            if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
                Q '    winget not found. Install "App Installer" from the Microsoft Store first.'
                return
            }
            foreach ($id in @($task.Ids)) {
                Q ('--> winget {0} {1}' -f $verb, $id)
                $wa = @('install', '--id', $id, '--exact', '--silent', '--accept-package-agreements', '--accept-source-agreements')
                if ($verb -eq 'uninstall') {
                    $wa = @('uninstall', '--id', $id, '--exact', '--silent', '--accept-source-agreements')
                }
                & winget @wa 2>&1 | ForEach-Object {
                    $l = $_.ToString().Trim()
                    if ($l) { Q ('    ' + $l) }
                }
                if ($LASTEXITCODE -ne 0) { Q ('    winget exit code: {0}' -f $LASTEXITCODE) }
            }
            Q ('Winget {0} finished.' -f $verb)
        }
        'Tweaks' {
            $mode = $task.Mode
            foreach ($item in @($task.Items)) {
                $gate = @{
                    Label = $item.Name
                    AdminRequired = [bool]$item.Admin
                    MinBuild = $item.MinBuild
                    MaxBuild = $item.MaxBuild
                }
                if (-not (Test-MotoGate $gate)) { continue }
                $verb = 'Applying'
                $ops = $item.Apply
                if ($mode -eq 'Undo') { $verb = 'Undoing'; $ops = $item.Undo }
                Q ('{0}: {1}' -f $verb, $item.Name)
                foreach ($op in @($ops)) { Invoke-MotoOp $op }
            }
            Q ('Tweaks ({0}) finished. Restart Explorer or reboot if you see no change yet.' -f $mode)
        }
        'Ops' {
            if (-not (Test-MotoGate $task)) { return }
            Q $task.Label
            foreach ($op in @($task.Ops)) { Invoke-MotoOp $op }
            Q ('{0} done.' -f $task.Label)
        }
        'Proc' {
            Q ('Launching: ' + $task.Label)
            try { Start-Process -FilePath $task.Path } catch { Q ('    ERROR: ' + $_.Exception.Message) }
        }
        # --- Security & Privacy task kinds (engine v7.3) --------------------------
        'SecStatus' {
            $cfg = Load-IniConfig
            $specs = Get-DetailedSystemSpecs
            $script:isWin11 = $specs.BuildNumber -ge 22000
            $script:isLTSC  = ($specs.EditionID -match 'EnterpriseS') -or ($specs.CaptionOS -match 'LTSC')
            $st = Get-SecurityStatus
            $info = Get-ProposedDeviceName
            $netText = 'TIDAK TERHUBUNG (Sinkronisasi FMD butuh internet)'
            try {
                $netProfiles = Get-NetConnectionProfile -ErrorAction SilentlyContinue
                $netOk = @($netProfiles | Where-Object { $_.IPv4Connectivity -eq 'Internet' -or $_.IPv6Connectivity -eq 'Internet' })
                if ($netOk.Count -gt 0) { $netText = 'Terhubung ({0})' -f ($netOk.Name -join ', ') }
            } catch {}
            $hw = Get-SecTpmWinreText
            $sync.SecStatusResult = @{
                FMD             = $st.FMD
                Wall            = $st.Wall
                NamePC          = $st.NamePC
                Acct            = $st.AcctReset
                Tamper          = '{0} | {1}' -f $st.Tamper, $st.Watchdog
                AutoLogin       = $st.AutoLogin.Text
                BitLocker       = $st.BitLocker.Text
                Pin             = $st.PinSet
                Internet        = $netText
                SerialBuild     = '{0} | Build {1}' -f $specs.NomorSeri, $specs.BuildOS
                DeviceLine      = 'Merk/Model: {0} | Serial: {1} | Nama Aktif: {2}' -f $specs.MerkBIOS, $specs.ModelBIOS, $specs.Nama
                BitLockerDetail = 'TPM 2.0: {0} | WinRE: {1} | Status C: {2}' -f $hw.Tpm, $hw.WinRe, $st.BitLocker.Text
                ProposedName    = $info.ProposedName
                DefaultUser     = $cfg.DefaultStandardUser
                KeepWifi        = $cfg.KeepWifiSSID
                Branch          = $cfg.DeviceNameBranch
            }
            $sync.SecStatusDirty = $true
            Q ('[STATUS] Dashboard keamanan diperbarui. Nama PC: {0} | Master PIN: {1}' -f $specs.Nama, $st.PinSet)
        }
        'DashScan' {
            Q 'Scanning system (specs, storage, Defender, firewall, update service)...'
            try {
                $res = Get-MotoDashScanResult
                $sync.DashResult = $res
                $sync.DashDirty = $true
                Q ('[OK] Dashboard: {0} | Health {1}% | Protection {2}' -f $res.Name, $res.Health, $res.Prot)
            } catch {
                Q ('[ERROR] Dashboard scan failed: ' + $_.Exception.Message)
            }
        }
        'SecUsers' {
            $std = @(Get-StandardUserAccounts)
            $admins = @(Get-AdminAccountsStatus)
            $adminNames = @($admins | ForEach-Object { $_.Name.ToLower() })
            $allLocal = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True'
            $deletable = @()
            foreach ($u in $allLocal) {
                $isBuiltIn = ($u.SID -match '-500$|-501$|-503$|-504$') -or ($u.Name -match '^(Administrator|Guest|DefaultAccount|WDAGUtilityAccount)$')
                $isCurrent = ($u.Name -ieq $env:USERNAME)
                $isAdmin   = ($adminNames -contains $u.Name.ToLower())
                $isLastAdm = ($isAdmin -and $admins.Count -le 1)
                if ($isBuiltIn -or $isCurrent -or $isLastAdm) { continue }
                $role = 'Standard User'
                if ($isAdmin) { $role = 'Admin Cadangan' }
                $deletable += @{ Name = $u.Name; SID = $u.SID; Role = $role }
            }
            $sync.SecUsersResult = @{ StdUsers = $std; Deletable = $deletable }
            $sync.SecUsersDirty = $true
            Q ('[AKUN] Terdeteksi {0} Standard User, {1} akun boleh dihapus (akun sistem/aktif/Admin terakhir dilindungi).' -f $std.Count, $deletable.Count)
        }
        'SecRename' {
            if (-not (Test-MotoGate $task)) { return }
            $targetName = $task.NewName
            if ($env:COMPUTERNAME -eq $targetName) {
                Q ('[OK] Nama OS sudah sesuai ({0}).' -f $targetName)
                return
            }
            try {
                Rename-Computer -NewName $targetName -Force -ErrorAction Stop | Out-Null
                Q ('[OK] Nama OS dijadwalkan berubah menjadi: {0} (aktif setelah restart).' -f $targetName)
                Q '[INFO] Silakan restart laptop agar nama baru diterapkan.'
                $script:PlannedDeviceName = $targetName
            } catch {
                Q ('[!] Gagal mengubah nama OS: {0}' -f $_.Exception.Message)
            }
        }
        'SecAdminPwd' {
            if (-not (Test-MotoGate $task)) { return }
            $target = $env:USERNAME
            $admins = @(Get-AdminAccountsStatus)
            if ($admins.Count -gt 0) {
                $matched = $admins | Where-Object { $_.Name -ieq $env:USERNAME } | Select-Object -First 1
                if ($matched) { $target = $matched.Name } else { $target = $admins[0].Name }
            }
            Q ('Menerapkan password Windows baru untuk Admin "{0}"...' -f $target)
            try {
                if (Get-Command Set-LocalUser -ErrorAction SilentlyContinue) {
                    $secPw = ConvertTo-SecureString $task.Password -AsPlainText -Force
                    Set-LocalUser -Name $target -Password $secPw -ErrorAction Stop
                } else {
                    $adsi = [ADSI]"WinNT://$env:COMPUTERNAME/$target,user"
                    $adsi.SetPassword($task.Password)
                    $adsi.SetInfo()
                }
                Q ('[OK] Password Windows untuk Admin "{0}" berhasil dipasang!' -f $target)
            } catch {
                Q ('[!] Gagal mengatur password Admin: {0}' -f $_.Exception.Message)
            }
        }
        'SecCreateUser' {
            if (-not (Test-MotoGate $task)) { return }
            $uName = $task.UserName
            $uPass = [string]$task.Password
            $existingUsers = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True'
            if ($existingUsers | Where-Object { $_.Name -ieq $uName }) {
                Q ('[INFO] Akun "{0}" sudah ada di unit ini dan siap digunakan.' -f $uName)
                return
            }
            try {
                if ([string]::IsNullOrEmpty($uPass)) {
                    & net.exe accounts /minpwlen:0 >$null 2>&1
                    if (Get-Command New-LocalUser -ErrorAction SilentlyContinue) {
                        New-LocalUser -Name $uName -NoPassword -PasswordNeverExpires -ErrorAction Stop | Out-Null
                    } else {
                        $comp = [ADSI]"WinNT://$env:COMPUTERNAME"
                        $newU = $comp.Create('user', $uName)
                        $newU.SetPassword('')
                        $newU.UserFlags = 0x10020
                        $newU.SetInfo()
                    }
                    Q ('[OK] Akun Standard User "{0}" berhasil dibuat (TANPA Password)!' -f $uName)
                } else {
                    if (Get-Command New-LocalUser -ErrorAction SilentlyContinue) {
                        $secPw = ConvertTo-SecureString $uPass -AsPlainText -Force
                        New-LocalUser -Name $uName -Password $secPw -PasswordNeverExpires -ErrorAction Stop | Out-Null
                    } else {
                        $comp = [ADSI]"WinNT://$env:COMPUTERNAME"
                        $newU = $comp.Create('user', $uName)
                        $newU.SetPassword($uPass)
                        $newU.UserFlags = 0x10000
                        $newU.SetInfo()
                    }
                    Q ('[OK] Akun Standard User "{0}" berhasil dibuat (dengan Password)!' -f $uName)
                }
                $usersGroup = (New-Object System.Security.Principal.SecurityIdentifier('S-1-5-32-545')).Translate([System.Security.Principal.NTAccount]).Value.Split('\')[-1]
                & net.exe localgroup $usersGroup $uName /add >$null 2>&1
            } catch {
                Q ('[!] Gagal membuat akun "{0}": {1}' -f $uName, $_.Exception.Message)
            }
        }
        'SecDeleteUser' {
            if (-not (Test-MotoGate $task)) { return }
            $tName = $task.UserName
            $tSid = $task.Sid
            # Aturan keamanan: akun bawaan sistem, akun sedang login, dan satu-satunya Admin dilindungi.
            if ($tName -match '^(Administrator|Guest|DefaultAccount|WDAGUtilityAccount)$') {
                Q '[DITOLAK] Akun bawaan sistem Windows tidak boleh dihapus.'
                return
            }
            if ($tName -ieq $env:USERNAME) {
                Q '[DITOLAK] Tidak bisa menghapus akun yang sedang login sekarang.'
                return
            }
            $admins = @(Get-AdminAccountsStatus)
            $adminNames = @($admins | ForEach-Object { $_.Name.ToLower() })
            if ($adminNames -contains $tName.ToLower() -and $admins.Count -le 1) {
                Q '[DITOLAK] Akun ini adalah satu-satunya Akun Administrator aktif (wajib dipertahankan).'
                return
            }
            if ([string]::IsNullOrWhiteSpace($tSid)) {
                $acc = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True' | Where-Object { $_.Name -ieq $tName }
                if ($acc) { $tSid = $acc.SID }
            }
            $winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
            $autoUser = (Get-ItemProperty -Path $winlogon -Name 'DefaultUserName' -ErrorAction SilentlyContinue).DefaultUserName
            if ($autoUser -ieq $tName) {
                Ensure-RegValue $winlogon 'AutoAdminLogon' '0' 'String'
                Remove-ItemProperty -Path $winlogon -Name 'DefaultUserName' -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $winlogon -Name 'DefaultPassword' -ErrorAction SilentlyContinue
                Q (' -> Auto-Login untuk "{0}" otomatis dinonaktifkan.' -f $tName)
            }
            try {
                if (Get-Command Remove-LocalUser -ErrorAction SilentlyContinue) {
                    Remove-LocalUser -Name $tName -ErrorAction Stop
                } else {
                    & net.exe user "$tName" /delete >$null 2>&1
                    if ($LASTEXITCODE -ne 0) { throw ('Perintah net user delete gagal (Exit Code: {0})' -f $LASTEXITCODE) }
                }
                Q ('[OK] Akun lokal "{0}" berhasil dihapus dari sistem!' -f $tName)
                $profObj = Get-CimInstance Win32_UserProfile -Filter "SID='$tSid'" -ErrorAction SilentlyContinue
                if ($profObj) {
                    try {
                        Remove-CimInstance -InputObject $profObj -ErrorAction Stop
                        Q ('[OK] Folder profil "{0}" berhasil dibersihkan.' -f $profObj.LocalPath)
                    } catch {
                        Q '[INFO] Folder profil sedang terkunci sesi dan akan bersih setelah restart.'
                    }
                }
            } catch {
                Q ('[!] Gagal menghapus akun "{0}": {1}' -f $tName, $_.Exception.Message)
            }
        }
        'SecAutoLogin' {
            if (-not (Test-MotoGate $task)) { return }
            $winlogon = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
            if (-not $task.Enable) {
                Ensure-RegValue $winlogon 'AutoAdminLogon' '0' 'String'
                Remove-ItemProperty -Path $winlogon -Name 'DefaultPassword' -ErrorAction SilentlyContinue
                Remove-ItemProperty -Path $winlogon -Name 'ForceAutoLogon' -ErrorAction SilentlyContinue
                Q '[OK] Auto-Login dinonaktifkan.'
                return
            }
            $uName = $task.UserName
            $localAccs = Get-CimInstance Win32_UserAccount -Filter 'LocalAccount=True AND Disabled=False'
            if (-not ($localAccs | Where-Object { $_.Name -ieq $uName })) {
                Q ('[!] Akun "{0}" tidak ditemukan di sistem.' -f $uName)
                return
            }
            $admins = @(Get-AdminAccountsStatus)
            if ($admins | Where-Object { $_.Name -ieq $uName }) {
                Q ('[DITOLAK] "{0}" adalah akun ADMINISTRATOR - Auto-Login hanya diizinkan ke Standard User.' -f $uName)
                return
            }
            Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\PasswordLess\Device' 'DevicePasswordLessBuildVersion' 0
            Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'DontDisplayLastUserName' 0
            Ensure-RegValue $winlogon 'AutoAdminLogon' '1' 'String'
            Ensure-RegValue $winlogon 'DefaultUserName' $uName 'String'
            Ensure-RegValue $winlogon 'DefaultPassword' ([string]$task.Password) 'String'
            Ensure-RegValue $winlogon 'DefaultDomainName' '.' 'String'
            Remove-ItemProperty -Path $winlogon -Name 'ForceAutoLogon' -ErrorAction SilentlyContinue
            Q ('[OK] Auto-Login ke "{0}" berhasil diaktifkan (Domain: local "."). Berlaku setelah restart.' -f $uName)
        }
        'SecFmd' {
            if (-not (Test-MotoGate $task)) { return }
            if ($script:isLTSC) {
                Q '[INFO] Terdeteksi Windows Edisi LTSC. Fitur Find My Device cloud biasanya terbatas pada edisi LTSC,'
                Q '       namun Location Services & Telemetri tetap dapat diaktifkan.'
            }
            Remove-Item -Path 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice' -Recurse -Force -ErrorAction SilentlyContinue
            Remove-Item -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' -Recurse -Force -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' -Name 'LetAppsAccessLocation' -ErrorAction SilentlyContinue

            Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 3
            Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection' 'AllowTelemetry' 3
            Ensure-RegValue 'HKLM:\SYSTEM\CurrentControlSet\Services\lfsvc\Service\Configuration' 'Status' 1
            Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Allow' 'String'
            Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location\NonPackaged' 'Value' 'Allow' 'String'
            Ensure-RegValue 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' 'Value' 'Allow' 'String'
            Ensure-RegValue 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location\NonPackaged' 'Value' 'Allow' 'String'
            Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Settings\FindMyDevice' 'LocationSyncEnabled' 1

            foreach ($svcName in @('lfsvc', 'DiagTrack', 'dmwappushservice', 'wlidsvc')) {
                $s = Get-Service -Name $svcName -ErrorAction SilentlyContinue
                if ($null -ne $s) {
                    if ($s.StartType -ne 'Automatic') { Set-Service -Name $svcName -StartupType Automatic -ErrorAction SilentlyContinue }
                    if ($s.Status -ne 'Running') { Start-Service -Name $svcName -ErrorAction SilentlyContinue }
                    $sAfter = Get-Service -Name $svcName -ErrorAction SilentlyContinue
                    Q (' -> Service {0}: {1}' -f $svcName, $sAfter.Status)
                }
            }

            $msaFound = @()
            try {
                $localMsa = Get-LocalUser -ErrorAction SilentlyContinue | Where-Object { $_.Enabled -eq $true -and $_.PrincipalSource -eq 'MicrosoftAccount' }
                if ($localMsa) { $msaFound += $localMsa.Name }
            } catch {}
            try {
                $crlPath = 'HKCU:\Software\Microsoft\IdentityCRL\UserExtendedProperties'
                if (Test-Path $crlPath) {
                    $emails = (Get-ChildItem -Path $crlPath -ErrorAction SilentlyContinue).PSChildName
                    if ($emails) { $msaFound += $emails }
                }
            } catch {}

            if ($msaFound.Count -gt 0) {
                Q ('[OK] Akun Microsoft terdeteksi: {0}' -f (($msaFound | Select-Object -Unique) -join ', '))
                Q '[TIP] Tautkan Akun Microsoft HANYA di akun Administrator (bukan di Standard User).'
            } else {
                Q '[PERINGATAN] Belum ada Akun Microsoft yang tertaut di Windows ini!'
                Q '             Tunda penguncian kategori ACCT jika Anda masih perlu login Akun MS.'
            }

            & schtasks.exe /run /tn '\Microsoft\Windows\DeviceDirectoryClient\RegisterUserDevice' >$null 2>&1
            & schtasks.exe /run /tn '\Microsoft\Windows\PushToInstall\Registration' >$null 2>&1
            Restart-Service -Name 'lfsvc' -Force -ErrorAction SilentlyContinue
            Q '[OK] Sinkronisasi Find My Device & Location dijalankan.'
        }
        'SecPolicies' {
            if (-not (Test-MotoGate $task)) { return }
            $selected = $task.Selected
            $anySelected = $false
            foreach ($v in @($selected.Values)) { if ($v) { $anySelected = $true } }
            if (-not $anySelected) {
                Q '[INFO] Tidak ada kategori yang dipilih untuk dikunci.'
                return
            }
            $pinHash = (Get-ItemProperty -Path $script:GuardRegPath -Name 'PinHash' -ErrorAction SilentlyContinue).PinHash
            if ([string]::IsNullOrWhiteSpace($pinHash)) {
                Q '[TIP] Master PIN belum dipasang - pasang lewat "Kelola Master PIN" agar Unlock All & aksi sensitif terproteksi.'
            }

            $pagesToHide = @()

            # 1. FMD
            if ($selected['FMD']) {
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Settings\FindMyDevice' 'LocationSyncEnabled' 1
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\FindMyDevice' 'AllowFindMyDevice' 1
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy' 'LetAppsAccessLocation' 1
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 3
                $pagesToHide += $script:PolicyCategories['FMD'].Pages
                Q '[OK] Find My Device & Location dikunci ON dan disembunyikan dari Settings.'
            }

            # 2. WALLPAPER (sesuai jumlah akun lokal)
            if ($selected['WALL']) {
                Sync-AdminWallpaperToAllAccounts
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\ActiveDesktop' 'NoChangingWallPaper' 1
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Personalization' 'NoChangingLockScreen' 1
                $pagesToHide += $script:PolicyCategories['WALL'].Pages
                Q '[OK] Penguncian Wallpaper & Lock Screen aktif.'
            }

            # 3. NAMA PC
            if ($selected['NAME']) {
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoPropertiesMyComputer' 1
                $pagesToHide += $script:PolicyCategories['NAME'].Pages
                Q '[OK] Nama Perangkat (Rename PC) dikunci.'
            }

            # 4. AKUN, LINKED DEVICES & BROWSER HARDENING
            if ($selected['ACCT']) {
                $pagesToHide += $script:PolicyCategories['ACCT'].Pages
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ImplicitSignInEnabled' 0
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'BrowserSignin' 0
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'PasswordManagerEnabled' 0
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'BrowserSignin' 0
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Google\Chrome' 'PasswordManagerEnabled' 0
                Q '[OK] Akun, Linked Devices (Remove Device), & Browser SSO/Password Save dikunci.'
            }

            # 5. SISTEM (Reset PC, Developer Mode, Jam Sistem dikunci; CMD tetap bisa running)
            if ($selected['SYS']) {
                Remove-ItemProperty -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'DisableCMD' -ErrorAction SilentlyContinue
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'ConsentPromptBehaviorUser' 1
                $pagesToHide += $script:PolicyCategories['SYS'].Pages
                Q '[OK] Reset PC, Developer Mode & Jam Sistem dikunci (CMD tetap bisa running).'
            }

            # 6. ANTI-TAMPERING (blokir Regedit Standard User + NoAutoRun USB)
            if ($selected['TAMPER']) {
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' 'NoDriveTypeAutoRun' 255
                Ensure-RegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer' 'NoAutoplayfornonVolume' 1
                Set-StandardUserHivePolicies -EnableLock $true
                Q '[OK] Anti-Tampering (Blokir Regedit di Standard User & NoAutoRun USB) aktif.'
            }

            # 7. WATCHDOG LOKASI OTOMATIS
            if ($selected['WATCHDOG']) {
                Set-LocationWatchdogTask -EnableTask $true
            }

            # 8. LEGAL NOTICE DI LAYAR LOGIN (Moto Computer)
            if ($selected['NOTICE']) {
                $cap = $script:AppConfig.LegalNoticeTitle
                $txt = $script:AppConfig.LegalNoticeText
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'legalnoticecaption' $cap 'String'
                Ensure-RegValue 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' 'legalnoticetext' $txt 'String'
                Q '[OK] Pesan kepemilikan Moto Computer dipasang di layar sebelum login.'
            }

            # Gabungkan SettingsPageVisibility secara aman
            if ($pagesToHide.Count -gt 0) {
                Remove-ItemProperty -Path 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer' -Name 'SettingsPageVisibility' -ErrorAction SilentlyContinue
                $expPath = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer'
                $existingVis = (Get-ItemProperty -Path $expPath -Name 'SettingsPageVisibility' -ErrorAction SilentlyContinue).SettingsPageVisibility

                if ([string]::IsNullOrWhiteSpace($existingVis)) {
                    Ensure-RegValue $expPath 'SettingsPageVisibility' ('hide:{0}' -f (($pagesToHide | Select-Object -Unique) -join ';')) 'String'
                } elseif ($existingVis -like 'hide:*') {
                    $items = @($existingVis.Substring(5) -split ';' | Where-Object { $_ })
                    foreach ($p in $pagesToHide) {
                        if ($items -notcontains $p) { $items += $p }
                    }
                    Ensure-RegValue $expPath 'SettingsPageVisibility' ('hide:{0}' -f ($items -join ';')) 'String'
                } elseif ($existingVis -like 'showonly:*') {
                    $items = @($existingVis.Substring(9) -split ';' | Where-Object { $_ -and ($pagesToHide -notcontains $_) })
                    Ensure-RegValue $expPath 'SettingsPageVisibility' ('showonly:{0}' -f ($items -join ';')) 'String'
                }
            }

            Restart-ExplorerSafely
            Q '[SELESAI] Seluruh kebijakan terpilih berhasil diterapkan!'
        }
        'SecUnlock' {
            if (-not (Test-MotoGate $task)) { return }
            Invoke-SecUnlockAll
        }
        'SecBitLocker' {
            if (-not (Test-MotoGate $task)) { return }
            $cfg = Load-IniConfig
            $backupDir = Join-Path $script:ScriptDir $cfg.DefaultRecoveryDir
            if (-not [string]::IsNullOrWhiteSpace([string]$task.OutDir) -and (Test-Path -LiteralPath $task.OutDir)) {
                $backupDir = $task.OutDir
            }
            $deviceLabel = $env:COMPUTERNAME
            if ($task.Mode -eq 'Export') {
                Export-SecBitLockerKey -backupDir $backupDir -deviceLabel $deviceLabel
            } else {
                Invoke-SecEnableBitLocker -backupDir $backupDir -deviceLabel $deviceLabel
            }
        }
        'SecSanitize' {
            if (-not (Test-MotoGate $task)) { return }
            $keepWifiList = @([string]$task.KeepWifi -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne '' })
            Invoke-SecSanitizer -targetUserName $task.UserName -keepWifiList $keepWifiList
        }
        'SecAudit' {
            $cfg = Load-IniConfig
            $auditFolder = Join-Path $script:ScriptDir $cfg.AuditOutputDir
            if (-not [string]::IsNullOrWhiteSpace([string]$task.OutDir) -and (Test-Path -LiteralPath $task.OutDir)) {
                $auditFolder = $task.OutDir
            }
            if (-not (Test-Path -LiteralPath $auditFolder)) {
                New-Item -Path $auditFolder -ItemType Directory -Force | Out-Null
                Q ('[INFO] Folder "{0}" otomatis dibuat.' -f $cfg.AuditOutputDir)
            }
            $st = Get-SecurityStatus
            $specs = Get-DetailedSystemSpecs
            $auditTime = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
            $baseName = 'Audit-Unit-{0}' -f $specs.Nama
            $txtFile = Join-Path $auditFolder ('{0}.txt' -f $baseName)
            $pdfFile = Join-Path $auditFolder ('{0}.pdf' -f $baseName)

            if ($task.Format -eq 'Txt' -or $task.Format -eq 'Both') {
                $txtLines = @(
                    '============================================================'
                    'LAPORAN AUDIT KEAMANAN & KONFIGURASI UNIT (MOTO COMPUTER)'
                    '============================================================'
                    ('Waktu Audit          : {0}' -f $auditTime)
                    '------------------------------------------------------------'
                    ('1. Nama              : {0}' -f $specs.Nama)
                    ('2. Edisi OS          : {0}' -f $specs.EdisiOS)
                    ('3. Versi             : {0}' -f $specs.Versi)
                    ('4. Build OS          : {0}' -f $specs.BuildOS)
                    ('5. Jenis system      : {0}' -f $specs.JenisSystem)
                    ('6. RAM               : {0}' -f $specs.RAM)
                    ('7. Nomor seri        : {0}' -f $specs.NomorSeri)
                    '------------------------------------------------------------'
                    ('A. Find My Device    : {0}' -f $st.FMD)
                    ('B. Wallpaper & Lock  : {0}' -f $st.Wall)
                    ('C. Kunci Nama PC     : {0}' -f $st.NamePC)
                    ('D. Kunci Akun/Linked : {0}' -f $st.AcctReset)
                    ('E. Anti-Tampering    : {0}' -f $st.Tamper)
                    ('F. Location Watchdog : {0}' -f $st.Watchdog)
                    ('G. Auto-Login User   : {0}' -f $st.AutoLogin.Text)
                    ('H. BitLocker C:      : {0}' -f $st.BitLocker.Text)
                    ('I. Master PIN Admin  : {0}' -f $st.PinSet)
                    '============================================================'
                )
                $txtLines | Out-File -FilePath $txtFile -Encoding UTF8 -Force
                Q ('[OK] Laporan TXT disimpan ke: {0}' -f $txtFile)
            }

            if ($task.Format -eq 'Pdf' -or $task.Format -eq 'Both') {
                Q 'Membuat file PDF siap cetak (Edge/Chrome headless, fallback PDF native)...'
                $okPdf = Export-SecAuditPdfFile -PdfPath $pdfFile -specs $specs -st $st -auditTime $auditTime
                if ($okPdf) {
                    Q ('[OK] Laporan PDF disimpan ke: {0}' -f $pdfFile)
                } else {
                    Q '[!] Gagal membuat file PDF.'
                }
            }
        }
        'Msg' { Q $task.Text }
    }
}

Q ('MOTO runner ready. Build {0}, elevated: {1}.' -f $build, $isElevated)
while (-not $sync.ExitRunner) {
    if ($sync.TaskQueue.Count -gt 0) {
        $sync.Busy = $true
        try {
            $task = $sync.TaskQueue.Dequeue()
            Invoke-MotoTask $task
        } catch {
            Q ('ERROR: ' + $_.Exception.Message)
        } finally {
            $sync.Busy = $false
        }
    } else {
        Start-Sleep -Milliseconds 100
    }
}
'@

$script:Runspace = [runspacefactory]::CreateRunspace()
$script:Runspace.ApartmentState = 'MTA'
$script:Runspace.ThreadOptions = 'ReuseThread'
$script:Runspace.Open()
$script:Runspace.SessionStateProxy.SetVariable('sync', $sync)
$script:Runspace.SessionStateProxy.SetVariable('isElevated', $script:IsAdmin)
$script:Runspace.SessionStateProxy.SetVariable('build', $script:Build)
$script:Runspace.SessionStateProxy.SetVariable('secScriptDir', $secScriptDir)
$script:PowerShellInstance = [powershell]::Create()
$script:PowerShellInstance.Runspace = $script:Runspace
$script:PowerShellInstance.AddScript($script:RunnerCode) | Out-Null
$script:RunnerHandle = $script:PowerShellInstance.BeginInvoke()

# --- Console pump --------------------------------------------------------------
$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(150)
$timer.Add_Tick({
    if ($sync.OutputQueue.Count -gt 0) {
        while ($sync.OutputQueue.Count -gt 0) {
            $line = $sync.OutputQueue.Dequeue()
            $sync.OutputBox.AppendText($line + [Environment]::NewLine)
            $sync.ActivityLog.Add($line) | Out-Null
            while ($sync.ActivityLog.Count -gt 40) { $sync.ActivityLog.RemoveAt(0) | Out-Null }
        }
        $sync.OutputBox.ScrollToEnd()
        try {
            $d = $sync.Dash
            if ($d -and $d.Log) {
                $start = [Math]::Max(0, $sync.ActivityLog.Count - 12)
                $d.Log.Text = (($sync.ActivityLog.GetRange($start, $sync.ActivityLog.Count - $start)) -join [Environment]::NewLine)
            }
        } catch { }
    }
    if ($sync.DashDirty) {
        $sync.DashDirty = $false
        try {
            $r = $sync.DashResult
            $d = $sync.Dash
            if ($r -and $d) {
                if ($d.Name) { $d.Name.Text = $r.Name }
                if ($d.Cpu) { $d.Cpu.Text = $r.Cpu }
                if ($d.Ram) { $d.Ram.Text = $r.Ram }
                if ($d.Gpu) { $d.Gpu.Text = $r.Gpu }
                if ($d.Storage) { $d.Storage.Text = $r.Storage }
                if ($d.Os) { $d.Os.Text = $r.Os }
                if ($d.Health) { $d.Health.Text = ('{0}%' -f $r.Health) }
                if ($d.HealthBar) { $d.HealthBar.Value = [double]$r.Health }
                if ($d.HealthNote) { $d.HealthNote.Text = $r.HealthNote }
                if ($d.Prot) { $d.Prot.Text = $r.Prot }
                if ($d.ProtNote) { $d.ProtNote.Text = $r.ProtNote }
                if ($d.Updates) { $d.Updates.Text = $r.Updates }
                if ($d.UpdNote) { $d.UpdNote.Text = $r.UpdNote }
                if ($d.StorageBar) { $d.StorageBar.Value = [double]$r.StorageUsed }
                if ($d.StorageNote) { $d.StorageNote.Text = $r.StorageNote }
            }
        } catch { }
    }
    if ($sync.SecStatusDirty) {
        $sync.SecStatusDirty = $false
        $r = $sync.SecStatusResult
        $s = $sync.Sec
        if ($r -and $s) {
            $s.TxtStatusFMD.Text = $r.FMD
            $s.TxtStatusWall.Text = $r.Wall
            $s.TxtStatusNamePC.Text = $r.NamePC
            $s.TxtStatusAcct.Text = $r.Acct
            $s.TxtStatusInternet.Text = $r.Internet
            $s.TxtStatusTamper.Text = $r.Tamper
            $s.TxtStatusAutoLogin.Text = $r.AutoLogin
            $s.TxtStatusBitLocker.Text = $r.BitLocker
            $s.TxtStatusPin.Text = $r.Pin
            $s.TxtStatusSerialBuild.Text = $r.SerialBuild
            $s.TxtDeviceInfoLine.Text = $r.DeviceLine
            $s.TxtBitLockerDetail.Text = $r.BitLockerDetail
            $s.TxtNewDeviceName.Text = $r.ProposedName
            if ([string]::IsNullOrWhiteSpace($s.TxtNewStdUser.Text) -and $r.DefaultUser) { $s.TxtNewStdUser.Text = $r.DefaultUser }
            if ([string]::IsNullOrWhiteSpace($s.TxtWifiWhitelist.Text) -and $r.KeepWifi) { $s.TxtWifiWhitelist.Text = $r.KeepWifi }
        }
    }
    if ($sync.SecUsersDirty) {
        $sync.SecUsersDirty = $false
        $u = $sync.SecUsersResult
        $s = $sync.Sec
        if ($u -and $s) {
            $cmbDel = $s.CmbDeleteUser
            $cmbDel.Items.Clear()
            foreach ($d in @($u.Deletable)) { $cmbDel.Items.Add(('{0} ({1})' -f $d.Name, $d.Role)) | Out-Null }
            $cmbAuto = $s.CmbAutoLoginUser
            $cmbAuto.Items.Clear()
            foreach ($su in @($u.StdUsers)) { $cmbAuto.Items.Add($su.Name) | Out-Null }
            $cmbSan = $s.CmbSanitizeUser
            $cmbSan.Items.Clear()
            foreach ($su in @($u.StdUsers)) {
                $tag = 'OFFLINE'
                if ($su.IsLoggedIn) { $tag = 'SEDANG LOGIN - SIGN OUT DULU' }
                $cmbSan.Items.Add(('{0}  [{1}]' -f $su.Name, $tag)) | Out-Null
            }
        }
    }
    if ($sync.Busy) {
        $sync.StatusText.Text = 'Working - please wait...'
    } else {
        $sync.StatusText.Text = 'Ready'
    }
})
$timer.Start()

# --- Header --------------------------------------------------------------------
$adminBadge = Get-MotoWinPart 'AdminBadge'
$adminText = Get-MotoWinPart 'AdminText'
if ($adminBadge -and $adminText) {
    if ($script:IsAdmin) {
        $adminText.Text = 'Administrator'
        $adminBadge.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(255, 46, 158, 68))
    } else {
        $adminText.Text = 'Not Elevated'
        $adminBadge.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(255, 179, 89, 0))
    }
}

$btnTheme = $window.FindName('BtnTheme')
$btnTheme.Add_Click({
    if ($script:CurrentTheme -eq 'light') { $script:CurrentTheme = 'dark' } else { $script:CurrentTheme = 'light' }
    Set-MotoTheme $script:CurrentTheme
})

$btnElevate = $window.FindName('BtnElevate')
if ($script:IsAdmin) {
    $btnElevate.Visibility = 'Collapsed'
} else {
    $btnElevate.Add_Click({
        if ($PSCommandPath) {
            $elevArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath))
            Start-Process -FilePath 'powershell.exe' -ArgumentList $elevArgs -Verb RunAs
            $sync.ExitRunner = $true
            $sync.Window.Close()
        } else {
            Write-MotoOutput 'Running via Invoke-Expression: save the script to a file first, then relaunch elevated.'
        }
    })
}

# --- Preset export / import ------------------------------------------------------
$btnExport = $window.FindName('BtnExport')
$btnExport.Add_Click({
    $apps = @()
    foreach ($k in @($sync.AppChecks.Keys)) { if ($sync.AppChecks[$k].IsChecked) { $apps += $k } }
    $tweaks = @()
    foreach ($k in @($sync.TweakChecks.Keys)) { if ($sync.TweakChecks[$k].IsChecked) { $tweaks += $k } }
    if (($apps.Count -eq 0) -and ($tweaks.Count -eq 0)) {
        Write-MotoOutput 'Nothing selected to export.'
        return
    }
    $dlg = New-Object Microsoft.Win32.SaveFileDialog -Property @{
        Filter = 'MOTO Preset (*.moto)|*.moto'
        FileName = 'moto-preset.moto'
    }
    if ($dlg.ShowDialog() -eq $true) {
        $preset = @{ Version = $script:Version; Apps = $apps; Tweaks = $tweaks }
        ConvertTo-Json -InputObject $preset -Depth 4 | Set-Content -Path $dlg.FileName -Encoding UTF8
        Write-MotoOutput ('Preset saved: ' + $dlg.FileName)
    }
})

$btnImport = $window.FindName('BtnImport')
$btnImport.Add_Click({
    $dlg = New-Object Microsoft.Win32.OpenFileDialog -Property @{
        Filter = 'MOTO Preset (*.moto)|*.moto'
    }
    if ($dlg.ShowDialog() -eq $true) {
        try {
            $preset = Get-Content -LiteralPath $dlg.FileName -Raw -Encoding UTF8 | ConvertFrom-Json
            $imported = 0
            foreach ($id in @($preset.Apps)) {
                if ($sync.AppChecks.ContainsKey($id)) { $sync.AppChecks[$id].IsChecked = $true; $imported++ }
            }
            foreach ($name in @($preset.Tweaks)) {
                if ($sync.TweakChecks.ContainsKey($name)) { $sync.TweakChecks[$name].IsChecked = $true; $imported++ }
            }
            Write-MotoOutput ('Preset imported: {0} item(s) selected from {1}' -f $imported, $dlg.FileName)
        } catch {
            Write-MotoOutput ('Could not read preset: ' + $_.Exception.Message)
        }
    }
})

$btnClear = $window.FindName('BtnClear')
$btnClear.Add_Click({ $sync.OutputBox.Clear() })

# --- Startup banner ---------------------------------------------------------------
Write-MotoOutput ('MOTO Computer Utilities v{0}' -f $script:Version)
Write-MotoOutput ('OS build {0} - elevation: {1}' -f $script:Build, $script:IsAdmin)
if ($script:ExternalCatalog) { Write-MotoOutput 'App catalog loaded from config/moto-apps.json.' }
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-MotoOutput 'Winget was not found: the Install tab needs "App Installer" from the Microsoft Store.'
}
Write-MotoOutput 'Queue tasks from the tabs; output appears here. Heavy actions marked [Admin] need elevation.'

# --- Show ----------------------------------------------------------------------
$window.Add_Closing({ $sync.ExitRunner = $true })

try {
    [void]$window.ShowDialog()
} finally {
    $sync.ExitRunner = $true
    $timer.Stop()
    try { $script:PowerShellInstance.EndInvoke($script:RunnerHandle) | Out-Null } catch { }
    try { $script:PowerShellInstance.Dispose() } catch { }
    try { $script:Runspace.Close() } catch { }
}
