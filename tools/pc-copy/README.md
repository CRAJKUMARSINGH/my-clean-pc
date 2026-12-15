# pc-copy

Clone this PC's **Browsers, PowerShell, AI tools, and Dev tools** to another Windows desktop using winget — plus a **browser configuration snapshot** (settings, preferences, extensions). Two PowerShell scripts, one manifest, one config zip, two `.bat` launchers.

## What syncs / what doesn't

| Syncs | Does NOT sync |
|---|---|
| winget package installs | **Passwords** — `Login Data`, `key4.db`, `logins.json` are hard-stopped by repo safety rules AND are encrypted per-Windows-user, so raw copies can't decrypt on another PC anyway |
| Browser `Preferences`, `Secure Preferences` | **Bookmarks & history** — `Bookmarks`, `places.sqlite`, `History` (same guards; use browser sync) |
| Browser extensions (code + manifests) | **Cookies / sessions / tokens** — `Cookies`, `Web Data`, `Local Storage`, `IndexedDB`, `Service Worker`, extension storage |
| Firefox `prefs.js`, `extensions.json`, `handlers.json`, `mimeTypes.json`, profile ini files | AI-IDE settings (`settings.json`, `state.vscdb`, `globalStorage` — guarded) |

**For passwords, bookmarks and history:** sign into Chrome Sync / Edge sync / Firefox Sync on both machines — that is the only mechanism that correctly migrates encrypted data cross-PC.

## How it works

```
REFERENCE PC                          TARGET PC
--------------                         ---------
Export-PC-Copy.ps1  --scan-->  pc-copy-manifest.json  --copy-->  Install-PC-Copy.ps1  --winget-->  apps installed
                    --snap-->  browser-config.zip    --copy-->  (same run)          --copy-->   browser profiles restored
```

1. On the **reference PC**, run `Export-PC-Copy.bat` (or the `.ps1`). It scans the registry uninstall keys, categorises apps, resolves each to a winget package ID, writes `pc-copy-manifest.json`, and snapshots whitelisted browser profile files into `browser-config.zip`.
2. Copy the whole `pc-copy` folder (or just the manifest + zip) to the **target PC** — USB, LAN share, or cloud. The zip is ~37 MB and is **git-ignored** (per-user data).
3. On the target, run `Install-PC-Copy.bat` (or the `.ps1`). It runs `winget install` for every package, skips anything already installed, restores browser config files (backing up any existing file to `*.pccopy-bak` first), and writes a log to `%LOCALAPPDATA%\MyCleanPC\pc-copy\`.

## Usage

```powershell
# Reference PC - export (optionally limit to one category)
powershell -ExecutionPolicy Bypass -File Export-PC-Copy.ps1
powershell -ExecutionPolicy Bypass -File Export-PC-Copy.ps1 -Category Browsers
powershell -ExecutionPolicy Bypass -File Export-PC-Copy.ps1 -SkipBrowserConfig   # winget manifest only

# Target PC - preview without installing or writing anything
powershell -ExecutionPolicy Bypass -File Install-PC-Copy.ps1 -DryRun

# Target PC - install everything + restore browser config
powershell -ExecutionPolicy Bypass -File Install-PC-Copy.ps1

# Target PC - restore browser config only (no winget)
powershell -ExecutionPolicy Bypass -File Install-PC-Copy.ps1 -ConfigOnly

# Target PC - install only AI tools, skip browser config
powershell -ExecutionPolicy Bypass -File Install-PC-Copy.ps1 -Category AiTools -SkipBrowserConfig
```

Categories: `All` (default), `Browsers`, `PowerShell`, `AiTools`, `DevTools`.

## Files

| File | Purpose |
|---|---|
| `Export-PC-Copy.ps1` / `.bat` | Scan source PC, write `pc-copy-manifest.json` + `browser-config.zip`. |
| `Install-PC-Copy.ps1` / `.bat` | Install manifest packages via winget + restore browser config on target PC. |
| `pc-copy-manifest.json` | Generated inventory (committed from this reference PC). |
| `browser-config.zip` | Generated browser profile snapshot — git-ignored, transfer out-of-band. |

## Post-install checklist (manual, on the target PC)

pc-copy deliberately does not carry passwords, bookmarks, or history. Finish the migration by hand:

1. **Sign into browser sync on both machines** — Chrome Sync (Google account), Edge sync (Microsoft account), or Firefox Sync (Firefox account). This is the only supported way to move passwords, bookmarks, history, and open tabs between PCs.
2. **Passwords** — once sync is on, passwords appear automatically. If sync isn't an option for a specific browser, use that browser's built-in import: `chrome://settings/importData`, `edge://settings/importData`, or Firefox `about:logins` → Import from another browser. Have the export file ready on the target (e.g. on a USB stick) — the tool never reads or copies it.
3. **Bookmarks & history** — arrive via the same sync. For a one-off move, export bookmarks to HTML from the old machine and use each browser's "Import bookmarks" option.
4. **Verify** — open each browser, confirm profile picture/account is signed in, spot-check a few passwords and bookmarks, then you can retire the old profile.

## Notes

- **Run the installer unelevated** as the desktop user — elevated runs resolve `%LOCALAPPDATA%`/`%APPDATA%` to the admin profile. The script warns if it detects this.
- **PowerShell 7** is not installed on the reference PC, so it is included as `Microsoft.PowerShell` ("recommended") - Windows PowerShell 5.1 is already inbox on every Windows PC.
- **Genspark Browser** has no winget package - it is listed under `unmatched[]` and must be installed manually.
- Apps detected but with no winget match are recorded in `unmatched[]`; they are never silently dropped.
- The installer is idempotent: safe to re-run, already-installed packages are skipped, and existing browser files are backed up to `*.pccopy-bak` before overwrite.
- `winget` must exist on the target (App Installer from the Microsoft Store). The installer attempts to open the Store page if winget is missing.
