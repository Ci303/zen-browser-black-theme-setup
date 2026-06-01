[CmdletBinding()]
param(
    [switch]$AlsoDisableWindowsAccentBorders
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$ZenRoot = Join-Path $env:APPDATA 'zen'
$ProfilesIni = Join-Path $ZenRoot 'profiles.ini'
$ProfilesRoot = Join-Path $ZenRoot 'Profiles'
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

function Write-Step {
    param([string]$Message)
    Write-Host "[ZenSetup] $Message"
}

function Get-ZenDefaultProfilePath {
    if (Test-Path $ProfilesIni) {
        $profiles = @()
        $current = $null

        foreach ($line in Get-Content -LiteralPath $ProfilesIni) {
            $trimmed = $line.Trim()

            if ($trimmed -match '^\[(.+)\]$') {
                if ($current -ne $null) {
                    $profiles += [pscustomobject]$current
                }

                $current = @{
                    Section    = $matches[1]
                    Path       = $null
                    IsRelative = '1'
                    Default    = '0'
                }

                continue
            }

            if ($current -ne $null -and $trimmed -match '^([^=]+)=(.*)$') {
                $key = $matches[1].Trim()
                $value = $matches[2].Trim()

                if ($current.ContainsKey($key)) {
                    $current[$key] = $value
                }
            }
        }

        if ($current -ne $null) {
            $profiles += [pscustomobject]$current
        }

        $defaultProfile = $profiles |
            Where-Object { $_.Path -and $_.Default -eq '1' } |
            Select-Object -First 1

        if (-not $defaultProfile) {
            $defaultProfile = $profiles |
                Where-Object { $_.Path -and $_.Path -match 'release|default' } |
                Select-Object -First 1
        }

        if ($defaultProfile) {
            if ($defaultProfile.IsRelative -eq '1') {
                return (Join-Path $ZenRoot $defaultProfile.Path)
            }

            return $defaultProfile.Path
        }
    }

    if (Test-Path $ProfilesRoot) {
        $fallback = Get-ChildItem -LiteralPath $ProfilesRoot -Directory |
            Where-Object { $_.Name -match 'release|default' } |
            Sort-Object LastWriteTime -Descending |
            Select-Object -First 1

        if ($fallback) {
            return $fallback.FullName
        }
    }

    throw "Could not find a Zen profile. Open Zen once, then re-run this script."
}

function Backup-FileIfExists {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$BackupFolder
    )

    if (Test-Path -LiteralPath $Path) {
        Copy-Item -LiteralPath $Path -Destination $BackupFolder -Force
    }
}

function Set-ManagedBlock {
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$BlockName,

        [Parameter(Mandatory)]
        [string]$Content
    )

    $begin = "/* BEGIN $BlockName */"
    $end = "/* END $BlockName */"
    $newBlock = "$begin`r`n$Content`r`n$end"

    $existing = ''
    if (Test-Path -LiteralPath $Path) {
        $existing = Get-Content -LiteralPath $Path -Raw
    }

    $pattern = [regex]::Escape($begin) + '(?s).*?' + [regex]::Escape($end)
    $cleaned = [regex]::Replace($existing, $pattern, '').Trim()

    if ([string]::IsNullOrWhiteSpace($cleaned)) {
        Set-Content -LiteralPath $Path -Value $newBlock -Encoding UTF8
    } else {
        Set-Content -LiteralPath $Path -Value ($cleaned + "`r`n`r`n" + $newBlock) -Encoding UTF8
    }
}

$zenProcesses = Get-Process -Name 'zen', 'zen-browser' -ErrorAction SilentlyContinue
if ($zenProcesses) {
    throw "Close Zen Browser before running this script. It writes profile preferences that Zen reads on startup."
}

$ProfilePath = Get-ZenDefaultProfilePath

if (-not (Test-Path -LiteralPath $ProfilePath)) {
    throw "Resolved profile path does not exist: $ProfilePath"
}

Write-Step "Using profile: $ProfilePath"

$BackupFolder = Join-Path $ProfilePath "ZenCustomBackup-$Timestamp"
New-Item -ItemType Directory -Path $BackupFolder -Force | Out-Null

$UserJsPath = Join-Path $ProfilePath 'user.js'
$ChromeFolder = Join-Path $ProfilePath 'chrome'
$UserChromePath = Join-Path $ChromeFolder 'userChrome.css'

New-Item -ItemType Directory -Path $ChromeFolder -Force | Out-Null

Backup-FileIfExists -Path $UserJsPath -BackupFolder $BackupFolder
Backup-FileIfExists -Path $UserChromePath -BackupFolder $BackupFolder

$userJsBlock = @'
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

/* URL bar: keep it attached to the top, not floating in the middle */
user_pref("zen.urlbar.behavior", "normal");
user_pref("zen.urlbar.replace-newtab", false);

/* Theme: black instead of inherited purple/accent colours */
user_pref("zen.theme.accent-color", "#000000");
user_pref("zen.theme.gradient", false);
user_pref("zen.theme.gradient.show-custom-colors", false);

/* Remove/reduce internal Zen border spacing */
user_pref("zen.theme.content-element-separation", 0);

/* Stop compact mode colouring the sidebar/toolbar with the theme colour */
user_pref("zen.view.compact.color-sidebar", false);
user_pref("zen.view.compact.color-toolbar", false);
user_pref("zen.view.compact.toolbar-flash-popup", false);

/* Keep bookmarks visible on the top toolbar */
user_pref("browser.toolbars.bookmarks.visibility", "always");
'@

$userChromeBlock = @'
:root {
  --zen-primary-color: #000000 !important;
  --zen-colors-primary: #000000 !important;
  --zen-main-browser-background: #000000 !important;
  --zen-themed-toolbar-bg: #090909 !important;

  --toolbar-bgcolor: #090909 !important;
  --toolbar-color: #e8e8e8 !important;
  --toolbar-field-background-color: #1a1a1a !important;
  --toolbar-field-color: #ffffff !important;

  --lwt-accent-color: #000000 !important;
  --lwt-text-color: #e8e8e8 !important;
  --lwt-toolbar-field-background-color: #1a1a1a !important;
  --lwt-toolbar-field-color: #ffffff !important;
}

#navigator-toolbox,
#nav-bar,
#PersonalToolbar,
#TabsToolbar,
#zen-sidebar,
#browser,
browser {
  background-color: #000000 !important;
}

#urlbar-background,
#searchbar {
  background-color: #1a1a1a !important;
  color: #ffffff !important;
}
'@

Set-ManagedBlock -Path $UserJsPath -BlockName 'Max Zen Browser Preferences' -Content $userJsBlock
Set-ManagedBlock -Path $UserChromePath -BlockName 'Max Zen Browser Black Theme' -Content $userChromeBlock

if ($AlsoDisableWindowsAccentBorders) {
    $dwmKey = 'HKCU:\Software\Microsoft\Windows\DWM'
    New-Item -Path $dwmKey -Force | Out-Null
    Set-ItemProperty -Path $dwmKey -Name 'ColorPrevalence' -Type DWord -Value 0
    Write-Step "Disabled Windows accent colour on title bars/window borders for the current user."
}

Write-Step "Backup created: $BackupFolder"
Write-Step "Updated: $UserJsPath"
Write-Step "Updated: $UserChromePath"
Write-Step "Start Zen Browser to apply the changes."