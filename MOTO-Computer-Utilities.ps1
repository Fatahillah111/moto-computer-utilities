<#
    MOTO Computer Utilities
    ============================================================================
    A Windows utility with a graphical interface, built with PowerShell + WPF.
    Inspired by Chris Titus Tech's WinUtil.

    Tabs:
      1. Install              - Winget-based app installs / uninstalls
      2. Tweaks                - Essential & performance tweaks (apply / undo)
      3. Config                - Quick system configuration switches
      4. Updates               - Windows Update policy & update actions
      5. Diagnostic Tools      - Built-in Windows diagnostic apps & repairs
      6. Security & Privacy   - Defender, firewall, privacy & hardening

    Run from file:
        powershell -ExecutionPolicy Bypass -File .\MOTO-Computer-Utilities.ps1

    Run one-liner:
        irm https://raw.githubusercontent.com/Fatahillah111/moto-computer-utilities/main/MOTO-Computer-Utilities.ps1 | iex

    Requirements: Windows 10 (1809+) / Windows 11, PowerShell 5.1+,
                  Winget (App Installer) for the Install tab.
#>

$script:Version = '1.0.0'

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

# --- Security tools (button groups) -------------------------------------------
$script:SecurityTools = [ordered]@{
    'Windows Defender' = @(
        @{ Name = 'Defender Status';       Desc = 'Shows protection and signature status'; Ops = @(
            @{ T = 'Cmd'; S = 'Get-MpComputerStatus | Select-Object AMRunningMode, AntivirusEnabled, RealTimeProtectionEnabled, QuickScanEndTime, AntivirusSignatureLastUpdated | Format-List | Out-String' }
        ) }
        @{ Name = 'Update Definitions';    Desc = 'Refreshes Defender virus signatures'; Ops = @(
            @{ T = 'Cmd'; S = 'Update-MpSignature' }
        ) }
        @{ Name = 'Quick Scan';            Desc = 'Scans commonly infected areas'; Ops = @(
            @{ T = 'Cmd'; S = 'Start-MpScan -ScanType QuickScan' }
        ) }
        @{ Name = 'Full Scan';             Desc = 'Deep scan of all files (slow)'; Ops = @(
            @{ T = 'Cmd'; S = 'Start-MpScan -ScanType FullScan' }
        ) }
    )
    'Firewall' = @(
        @{ Name = 'Firewall Status';       Desc = 'Shows all three profile states'; Ops = @(
            @{ T = 'Cmd'; S = 'Get-NetFirewallProfile | Select-Object Name, Enabled | Format-Table -AutoSize | Out-String' }
        ) }
        @{ Name = 'Enable All Firewall Profiles'; Desc = 'Turns on Domain, Private and Public'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled True' }
        ) }
        @{ Name = 'Disable All Firewall Profiles'; Desc = 'Not recommended, debug only'; Admin = $true; Ops = @(
            @{ T = 'Cmd'; S = 'Set-NetFirewallProfile -Profile Domain,Private,Public -Enabled False' }
        ) }
    )
}

# --- Security toggles (Set / Revert rows) -------------------------------------
$script:SecurityToggles = [ordered]@{
    'Privacy' = @(
        @{
            Name = 'Disable Advertising ID'
            Desc = 'Stops Windows from using an advertising ID for apps'
            Set = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Activity History & Timeline'
            Desc = 'Stops Windows from collecting activity history'
            Admin = $true
            Set = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Location Tracking'
            Desc = 'Blocks system-level location access for apps'
            Admin = $true
            Set = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Data = 'Deny'; VT = 'String' }
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Name = 'DisableLocation'; Data = 1; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location'; Name = 'Value'; Data = 'Allow'; VT = 'String' }
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors'; Name = 'DisableLocation'; Data = 0; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Feedback Requests'
            Desc = 'Windows stops asking for feedback / surveys'
            Set = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Sihost'; Name = 'UserSurvey'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Sihost'; Name = 'UserSurvey'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Tailored Experiences'
            Desc = 'Stops personalized tips based on your data'
            Set = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name = 'TailoredExperiencesWithDiagnosticDataEnabled'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy'; Name = 'TailoredExperiencesWithDiagnosticDataEnabled'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable Suggested Apps & Tips'
            Desc = 'No more auto-installed suggestions in Start'
            Set = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Data = 0; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SilentInstalledAppsEnabled'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SoftLandingEnabled'; Data = 1; VT = 'DWord' }
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'; Name = 'SystemPaneSuggestionsEnabled'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable App Launch Tracking'
            Desc = 'Stops Windows from ranking your most-used apps'
            Set = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_TrackProgs'; Data = 1; VT = 'DWord' }
            )
        }
    )
    'Hardening' = @(
        @{
            Name = 'Block Remote Assistance'
            Desc = 'No one can request remote control of this PC'
            Admin = $true
            Set = @(
                @{ T = 'Reg'; Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance'; Name = 'fAllowToGetHelp'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Remote Assistance'; Name = 'fAllowToGetHelp'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Hide Last Signed-In User'
            Desc = 'Lock screen shows no username hint'
            Admin = $true
            Set = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'dontdisplaylastusername'; Data = 1; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'dontdisplaylastusername'; Data = 0; VT = 'DWord' }
            )
        }
        @{
            Name = 'Require Ctrl+Alt+Del at Sign-In'
            Desc = 'Secure sign-in sequence is enforced'
            Admin = $true
            Set = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'DisableCAD'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'; Name = 'DisableCAD'; Data = 1; VT = 'DWord' }
            )
        }
        @{
            Name = 'Disable SMBv1 Server'
            Desc = 'Removes the legacy SMB1 attack surface'
            Admin = $true
            Set = @(
                @{ T = 'Cmd'; S = 'Set-SmbServerConfiguration -EnableSMB1Protocol $false -Force' }
            )
            Revert = @(
                @{ T = 'Cmd'; S = 'Set-SmbServerConfiguration -EnableSMB1Protocol $true -Force' }
            )
        }
        @{
            Name = 'Disable LLMNR'
            Desc = 'Blocks legacy name resolution used in spoofing attacks'
            Admin = $true
            Set = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Data = 0; VT = 'DWord' }
            )
            Revert = @(
                @{ T = 'Reg'; Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient'; Name = 'EnableMulticast'; Data = 1; VT = 'DWord' }
            )
        }
    )
}

# --- XAML --------------------------------------------------------------------
$script:Xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="MOTO Computer Utilities" Height="840" Width="1160" MinHeight="640" MinWidth="940"
        WindowStartupLocation="CenterScreen" Background="{DynamicResource BgdApp}">
    <Window.Resources>
        <SolidColorBrush x:Key="BgdApp" Color="#F4F5F7"/>
        <SolidColorBrush x:Key="BgdPanel" Color="#FFFFFF"/>
        <SolidColorBrush x:Key="BrdPanel" Color="#E1E3E8"/>
        <SolidColorBrush x:Key="FgPrimary" Color="#1F2430"/>
        <SolidColorBrush x:Key="FgSecondary" Color="#6B7280"/>
        <SolidColorBrush x:Key="BgdAccent" Color="#FF8C00"/>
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
        <Style TargetType="TabItem">
            <Setter Property="Foreground" Value="{DynamicResource FgSecondary}"/>
            <Setter Property="Padding" Value="10,5"/>
            <Style.Triggers>
                <Trigger Property="IsSelected" Value="True">
                    <Setter Property="Foreground" Value="{DynamicResource FgPrimary}"/>
                    <Setter Property="FontWeight" Value="Bold"/>
                </Trigger>
            </Style.Triggers>
        </Style>
    </Window.Resources>
    <Grid Margin="14">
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
            <StackPanel Orientation="Horizontal" Grid.Column="0">
                <TextBlock Text="MOTO" FontSize="28" FontWeight="Bold" Foreground="{DynamicResource BgdAccent}" VerticalAlignment="Center"/>
                <StackPanel Margin="10,0,0,0" VerticalAlignment="Center">
                    <TextBlock Text="Computer Utilities" FontSize="16" FontWeight="SemiBold"/>
                    <TextBlock x:Name="VersionText" Text="v1.0.0 - Windows 10 &amp; 11" FontSize="11" Foreground="{DynamicResource FgSecondary}"/>
                </StackPanel>
            </StackPanel>
            <StackPanel Orientation="Horizontal" Grid.Column="1" VerticalAlignment="Center">
                <Border x:Name="AdminBadge" CornerRadius="12" Padding="10,4" Margin="0,0,8,0" Background="#2E9E44">
                    <TextBlock x:Name="AdminText" Text="Administrator" FontSize="11" Foreground="White" TextWrapping="NoWrap"/>
                </Border>
                <Button x:Name="BtnTheme" Content="Toggle Theme" Margin="0,0,8,0" Style="{StaticResource SecondaryButton}"/>
                <Button x:Name="BtnElevate" Content="Restart as Admin" Style="{StaticResource SecondaryButton}"/>
            </StackPanel>
        </Grid>
        <TabControl Grid.Row="1" Margin="0,12,0,12" Background="Transparent">
            <TabItem Header="Install">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelInstall" Margin="10,8,10,8"/>
                </ScrollViewer>
            </TabItem>
            <TabItem Header="Tweaks">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelTweaks" Margin="10,8,10,8"/>
                </ScrollViewer>
            </TabItem>
            <TabItem Header="Config">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelConfig" Margin="10,8,10,8"/>
                </ScrollViewer>
            </TabItem>
            <TabItem Header="Updates">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelUpdates" Margin="10,8,10,8"/>
                </ScrollViewer>
            </TabItem>
            <TabItem Header="Diagnostic Tools">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelDiag" Margin="10,8,10,8"/>
                </ScrollViewer>
            </TabItem>
            <TabItem Header="Security &amp; Privacy">
                <ScrollViewer VerticalScrollBarVisibility="Auto">
                    <StackPanel x:Name="PanelSec" Margin="10,8,10,8"/>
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
$sync.Busy = $false
$sync.ExitRunner = $false
$sync.AppChecks = @{}
$sync.TweakChecks = @{}
$sync.IsAdmin = $script:IsAdmin

$window.FindName('VersionText').Text = "v$($script:Version) - Windows 10 & 11"

function Write-MotoOutput([string]$line) {
    $sync.OutputQueue.Enqueue( ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $line) )
}

# --- Theme -------------------------------------------------------------------
$script:Themes = @{
    light = @{
        'BgdApp'      = '#F4F5F7'
        'BgdPanel'    = '#FFFFFF'
        'BrdPanel'    = '#E1E3E8'
        'FgPrimary'   = '#1F2430'
        'FgSecondary' = '#6B7280'
        'BgdAccent'   = '#FF8C00'
        'FgAccentText' = '#FFFFFF'
        'BgdConsole'  = '#101318'
        'FgConsole'   = '#D6DBE3'
    }
    dark = @{
        'BgdApp'      = '#16181D'
        'BgdPanel'    = '#212531'
        'BrdPanel'    = '#343A46'
        'FgPrimary'   = '#E8EAF0'
        'FgSecondary' = '#98A0B0'
        'BgdAccent'   = '#FF9E1B'
        'FgAccentText' = '#14161A'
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
    $grid = New-Object System.Windows.Controls.UniformGrid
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
        $grid = New-Object System.Windows.Controls.UniformGrid
        $grid.Columns = 2
        $group.Children.Add($grid) | Out-Null
        foreach ($tool in @($script:DiagnosticTools[$cat])) {
            New-MotoToolButton $tool $grid
        }
    }
}

function Invoke-MotoBuildSecurityTab {
    $root = $window.FindName('PanelSec')
    New-MotoHint 'Defender and firewall actions run instantly from buttons. Privacy and hardening rows have Set / Revert switches. [Admin] rows need elevation.' $root
    foreach ($cat in @($script:SecurityTools.Keys)) {
        $group = New-MotoGroup $cat $root
        $grid = New-Object System.Windows.Controls.UniformGrid
        $grid.Columns = 2
        $group.Children.Add($grid) | Out-Null
        foreach ($tool in @($script:SecurityTools[$cat])) {
            New-MotoToolButton $tool $grid
        }
    }
    foreach ($cat in @($script:SecurityToggles.Keys)) {
        $group = New-MotoGroup $cat $root
        foreach ($item in @($script:SecurityToggles[$cat])) {
            New-MotoRow $item $group
        }
    }
}

Invoke-MotoBuildInstallTab
Invoke-MotoBuildTweaksTab
Invoke-MotoBuildConfigTab
Invoke-MotoBuildUpdatesTab
Invoke-MotoBuildDiagTab
Invoke-MotoBuildSecurityTab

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
        }
        $sync.OutputBox.ScrollToEnd()
    }
    if ($sync.Busy) {
        $sync.StatusText.Text = 'Working - please wait...'
    } else {
        $sync.StatusText.Text = 'Ready'
    }
})
$timer.Start()

# --- Header --------------------------------------------------------------------
$adminBadge = $window.FindName('AdminBadge')
$adminText = $window.FindName('AdminText')
if ($script:IsAdmin) {
    $adminText.Text = 'Administrator'
    $adminBadge.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(255, 46, 158, 68))
} else {
    $adminText.Text = 'Not Elevated'
    $adminBadge.Background = New-Object System.Windows.Media.SolidColorBrush ([System.Windows.Media.Color]::FromArgb(255, 179, 89, 0))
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
