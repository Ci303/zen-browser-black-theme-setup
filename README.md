# Zen Browser Black Theme Setup

PowerShell setup script for applying a black Zen Browser profile theme.

## What It Does

- Finds the default Zen Browser profile.
- Backs up existing `user.js` and `chrome/userChrome.css` files.
- Enables custom profile CSS.
- Applies black Zen Browser theme preferences.
- Keeps the URL bar attached to the top.
- Keeps the bookmarks toolbar visible.
- Adds managed CSS blocks so reruns update the same sections cleanly.

## Usage

Close Zen Browser before running the script, then run:

```powershell
.\Set-ZenBrowserBlackTheme.ps1
```

Optional Windows title-bar accent cleanup:

```powershell
.\Set-ZenBrowserBlackTheme.ps1 -AlsoDisableWindowsAccentBorders
```

## Backup

Each run creates a timestamped backup folder inside the selected Zen profile:

```text
ZenCustomBackup-yyyyMMdd-HHmmss
```

## Notes

The script writes to the current user's Zen Browser profile under `%APPDATA%\zen`.
