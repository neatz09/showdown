# Showdown v5

Game class: `Showdown_v5.ShowdownGame`.

Install/upgrade with the game and server stopped:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Install-Showdown-v5.ps1 -SystemPath '<UT2004>\System'
```

The installer copies uniquely named packages, migrates old INI sections into the new namespace without overwriting existing current-version values, fills missing defaults and makes uniquely named backups before editing INIs. INI filenames stay stable because settings files are not downloaded package caches. Older package files and old setting sections are retained. No cache deletion is needed.

Server launch: `?game=Showdown_v5.ShowdownGame`.

System contains client packages and localization; Redirect contains matching versioned .u.uz2 files. Source contains the actual renamed compile inputs. Each numbered release is immutable; any changed binary needs the next version. See Docs for gameplay and validation notes.
