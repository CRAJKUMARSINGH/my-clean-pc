# My Clean PC

Silent, prompt-free Windows cache, cookie, and AI tool cleaner — passwords, autofill, bookmarks, and Downloads are **never** touched.

---

## How to Download and Install

### Step 1: Download the Repository

**Method A — Using Git (Recommended)**
```powershell
git clone https://github.com/CRAJKUMARSINGH/my-clean-pc.git
cd my-clean-pc
```

**Method B — Direct ZIP Download**
1. Click the green **Code** button on GitHub and select **Download ZIP**.
2. Extract the ZIP to a folder (e.g., `C:\my-clean-pc`).
3. Open PowerShell or Command Prompt in that folder.

### Step 2: Install

**⚠️ Run as Administrator.**

| Desired Setup | 1-Click Batch File | PowerShell Command (Run as Admin) |
|---|---|---|
| **Install scheduled cleaners** | Double-click `Launch-Install-Both.bat` | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task Both` |
| **7-Min Cleaner only** | — | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task 7Min` |
| **24-Min Cleaner only** | — | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task 24Min` |
| **Weekly Cleaner only** | — | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task Weekly` |
| **Space Recovery (every 10 days)** | Double-click `Install-SpaceRecovery-Schedule.bat` | `powershell -ExecutionPolicy Bypass -File Install-SpaceRecovery-Schedule.ps1` |
| **Run Space Recovery now** | Double-click `RUN-SpaceRecovery.bat` | `powershell -ExecutionPolicy Bypass -File scripts\Recover-CDriveSpace-User.ps1` |
| **Run Space Recovery (Admin)** | Double-click `RUN-SpaceRecovery-ADMIN.bat` | `powershell -ExecutionPolicy Bypass -File scripts\Recover-CDriveSpace.ps1` |

---

## Installed Scheduled Tasks

| Task | Interval | Behavior |
|---|---|---|
| `MyCleanPC-7Min` | Every 7 minutes | Hidden AI-tool & browser cache cleaning; never closes running apps. |
| `MyCleanPC-24Min` | Every 24 minutes | Same engine, alternate interval option. |
| `MyCleanPC-Weekly` | Every Monday 9:00 AM | Full cleanup via `clean-pc-core.ps1`. |
| `MyCleanPC-SpaceRecovery` | Every 10 days at 3:00 AM | C: drive space recovery (temp, caches, AI IDE Roaming deep-clean). Runs as the installing user (S4U/interactive) so the correct profile is cleaned. Installed automatically by `Install-Cleaners-Admin.ps1`. |
| `MyCleanPC-SessionLog-12Min` | Every 12 minutes | Updates `creat.md` and this README's session log. |
| `MyCleanPC-NoBrowserOneDriveAutoUpdates` | At logon + daily 09:15 | Re-disables browser/OneDrive updater tasks, services, and startup entries. |
| `MyCleanPC-Browser-OneDrive-MonthlyUpdate` | Monthly (default 1st, 10:00 AM) | Runs winget/updater updates once per month, then re-disables auto-updaters. |

---

## Cleaner Log Files

| Log File | Source | Description |
|---|---|---|
| `ai_cleaner_log.txt` | `scripts/ai-cache-cleaner.ps1` | AI tools & browser cache cleaning (7-min / 24-min schedule). |
| `temp_cleaner_log.txt` | `scripts/clean-pc-core.ps1` | Deep temp files, AppData junk sweeps, Recycle Bin, Disk Cleanup. |
| `cleanup_log.txt` | `scripts/cleanup_task.ps1` | Weekly scheduled full cleanup. |
| `safe_cleaner_log.txt` | `scripts/Safe-Cleanup-Engine.ps1` | Safe engine audit/clean details. |

*Logs are written to `%LOCALAPPDATA%\MyCleanPC\` (installed) and the script folder.*

---

## Repository Script Breakdown

### Installers & Launchers (root)

| File | Function |
|---|---|
| `Install-Cleaners-Admin.ps1` | Universal installer — registers `Both`/`7Min`/`24Min`/`Weekly` tasks via `-Task`. |
| `Launch-Install-Both.bat` | 1-click UAC launcher for the standard install. |
| `Install-SpaceRecovery-Schedule.ps1` / `.bat` | Registers the every-10-days Space Recovery task (admin). |
| `RUN-SpaceRecovery.bat` | Runs user-level space recovery on demand. |
| `RUN-SpaceRecovery-ADMIN.bat` | Runs admin space recovery on demand. |
| `Fix-Edge-Passkey.bat` | 1-click launcher for the Edge passkey fix. |
| `uninstall.ps1` / `uninstall.bat` | Removes all `MyCleanPC` scheduled tasks and `%LOCALAPPDATA%\MyCleanPC`. |

### Core Scripts (`scripts/`)

| File | Function |
|---|---|
| `Safe-Cleanup-Engine.ps1` | Safety engine: path whitelist, dry-run audit, process detection, byte-accurate accounting. |
| `ai-cache-cleaner.ps1` | Interval cleaner wrapper for the 7/24-min tasks. |
| `clean-pc-core.ps1` | Shared core: temp files, AppData sweeps, browsers, Recycle Bin, CleanMgr. |
| `cleanup_task.ps1` | Weekly task runner. |
| `Recover-CDriveSpace-User.ps1` | No-admin space recovery: temp, caches, browsers, AI IDE Roaming deep-clean; read-only Delivery Optimisation size audit with admin-script pointer. |
| `Recover-CDriveSpace.ps1` | Admin space recovery: adds Windows Update cache, DISM cleanup, Delivery Optimisation purge, uninstall menu, large-file scan. |
| `Clean-DeliveryOptimizationCache.ps1` | Admin DO cache cleaner: measures cache, runs `Delete-DeliveryOptimizationCache` or falls back to stop-`DoSvc`/purge/restart. Self-elevates. |
| `Prevent-DeliveryOptimization-Bloat.ps1` | Caps DO cache size (`DOAbsoluteMaxCacheSize`, default 2 GB), sets HTTP-only download mode, optional `-Remove` to restore defaults. Self-elevates. |
| `Audit-LargeFolders.ps1` | Read-only top-N largest folder audit across `C:\Windows`, `ProgramData`, and AppData roots. |
| `Master-PC-Cleanup.ps1` | One-shot deep cleaner: user profile dot-folders, Program Files stubs, ProgramData, Windows junk. |
| `Disable-Browser-OneDrive-AutoUpdates.ps1` | Disables browser/OneDrive updater tasks, services, Run entries, and Firefox policies; optional guard task. |
| `Update-Browser-OneDrive-Monthly.ps1` | Monthly controlled updates via winget/updater executables; installs the monthly scheduled task. |
| `Fix-Edge-Passkey-Issue.ps1` | Repairs Windows Hello / passkey sign-in issues in Edge. |
| `startup-guard.ps1` | On-demand startup enforcer for AnyDesk + Bentley stack. |
| `start-on-demand.ps1` | Launches the guarded apps only when you want them. |
| `create-startup-guard-task.ps1` | Re-assert scheduled task for the startup policy. |

---

## What It Cleans

| Target Area | Scope & Details |
|---|---|
| **Modern Browser Caches** | Chrome (all profiles), Edge, Firefox, Brave, Vivaldi, Opera, Yandex, etc.<br>• `Cache`, `Code Cache`, `GPUCache`, `ShaderCache`, `DawnCache`<br>• Firefox `cache2`, `startupCache`, `jumpListCache` |
| **AI Tools & Developer Caches** | Cursor, Windsurf, Kiro, Qoder, Trae, Devin, Codex, Antigravity IDE, Replit, VS Code<br>• Cache subdirectories in both `%LOCALAPPDATA%` and `%APPDATA%`<br>• Codex desktop CEF profile (`%APPDATA%\Codex\web\Codex`) incl. `component_crx_cache`, model caches, `sentry` |
| **AI IDE Roaming Deep-Clean** | Space Recovery scripts empty all non-settings folders inside `%APPDATA%\<AI IDE>` roots (IndexedDB, Local Storage, Service Worker, logs, Crashpad, etc.) |
| **Windows Temporary Files** | `%TEMP%`, `%LOCALAPPDATA%\Temp`, `C:\Windows\Temp`, INetCache, WER reports |
| **Windows System** | Thumbnail/Icon caches, Recycle Bin, CleanMgr preset, Windows Update download cache, Delivery Optimisation cache (admin script), DISM component cleanup (admin script) |
| **Dev Tool Caches** | pip, npm, yarn, NuGet, Steam shader/depot cache, Teams/Zoom/Discord/Slack caches |

---

## What It Never Touches (Safeguards)

- **Downloads Folder** — `%USERPROFILE%\Downloads` is 100% PRESERVED.
- **Passwords & Vaults** — `Login Data`, `key4.db`, `logins.json`, credential stores are NEVER touched.
- **Bookmarks & Favorites** — `Bookmarks`, `places.sqlite`, bookmarks HTML are NEVER touched.
- **Browsing History** — `History`, `Visited Links`, `places.sqlite` are NEVER touched.
- **App Settings & IDE Appearance** — `%APPDATA%\<AI IDE>\User`, `Backups`, root config files (`Preferences`, `Local State`, `config.json`), and appearance/theme state (`settings.json`, `state.vscdb`, `globalStorage`, `workspaceStorage`, `CachedConfigurations`, `CachedProfilesData`, `languagepacks.json`, storage partitions) are preserved by the Roaming deep-clean.
- **Windows Prefetch & Event Logs** — Preserved for performance and diagnostics.
- **Registry MachineGuid** — Off-limits to preserve Windows activation integrity.
- **Windows Update Rollback** — `Windows.old` and restore points are NEVER deleted.

---

## PC Copy (clone apps to another PC)

`tools/pc-copy/` exports this PC's Browsers, PowerShell, AI tools, and Dev tools to a winget manifest, then installs them on another desktop.

```powershell
# on the reference PC
powershell -ExecutionPolicy Bypass -File tools\pc-copy\Export-PC-Copy.ps1
# copy tools\pc-copy\ to the target PC, then:
powershell -ExecutionPolicy Bypass -File tools\pc-copy\Install-PC-Copy.ps1 -DryRun   # preview
powershell -ExecutionPolicy Bypass -File tools\pc-copy\Install-PC-Copy.ps1           # install
```

See [`tools/pc-copy/README.md`](tools/pc-copy/README.md) for details. `pc-copy-manifest.json` is committed and reflects this PC's inventory (25 winget packages; Genspark Browser has no winget package and is listed as unmatched).

A landing page for the tool lives in [`site/`](site/index.html) — a self-contained static page deployable to Netlify (repo-root `netlify.toml` sets `publish = "site"`).

pc-copy also snapshots **browser configuration** (preferences, extensions — not passwords/bookmarks/history, which stay guarded and must go through browser sync) into `browser-config.zip`, restored on the target with `.pccopy-bak` backups. See [`tools/pc-copy/README.md`](tools/pc-copy/README.md).

---

## On-Demand Startup Guard

Stops AnyDesk and the Bentley stack from starting with Windows. They launch **only when you launch them.**

| App | Executable |
|---|---|
| AnyDesk | `AnyDesk.exe` |
| Bentley CONNECTION Client | `Bentley.Connect.Client.exe` |
| Bentley Licensing Service | `Bentley.Licensing.Service.exe` |
| Bentley SPC Server | `Bentley.Structural.PropertyCatalog.Server.exe` |

Neutralised autostart vectors: services (`StartMode` → Manual), `Run`/`RunOnce` values, Startup-folder shortcuts, and scheduled tasks. Changes are backed up to `%ProgramData%\My-Clean-PC\startup-guard.json`.

```powershell
cd scripts

# see what is currently auto-starting
powershell -ExecutionPolicy Bypass -File startup-guard.ps1 -Action Status

# turn autostart OFF (run elevated)
powershell -ExecutionPolicy Bypass -File startup-guard.ps1 -Action Disable -StopNow

# start the apps manually whenever you need them
powershell -ExecutionPolicy Bypass -File start-on-demand.ps1 -App AnyDesk
powershell -ExecutionPolicy Bypass -File start-on-demand.ps1 -App Bentley

# keep it that way after AnyDesk/Bentley updates
powershell -ExecutionPolicy Bypass -File create-startup-guard-task.ps1

# roll everything back to stock behaviour
powershell -ExecutionPolicy Bypass -File startup-guard.ps1 -Action Enable
```

Use `-Target AnyDesk` or `-Target Bentley` to scope it, and `-Hard` to set services to `Disabled` instead of `Manual`.

---

## Testing

Non-destructive smoke and safety checks (no cleanup is performed):

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-PathSafety.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File tests\Test-Smoke.ps1
```

`tests\Test-Smoke.ps1` also runs on every push/PR via `.github/workflows/smoke.yml` (Windows runner): PowerShell syntax check, safety regression, portability (no hardcoded user paths), uninstall task coverage, and repo hygiene.

---

## How to Uninstall

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

*Or double-click `uninstall.bat` as Administrator.*

---

## Session Log

> Auto-updated every 12 minutes. Full log in [`creat.md`](creat.md).

### 2026-11-03

| Time | Action |
|------|--------|
| 2026-12-18 | Removed dead/redundant scripts: `Startup-Cleaner.ps1` (shim for nonexistent launcher bat), `Disable-AutoStart-Updates.ps1` (superseded by `Disable-Browser-OneDrive-AutoUpdates.ps1` guard task), `Export-BrowserSignIns.ps1` (orphan utility), and untracked runtime logs `ai_cleaner_log.txt`/`safe_cleaner_log.txt`. Updated `Test-PathSafety.ps1`, `AGENTS.md`, README table. Tests pass. |
| 2026-12-18 | Added Delivery Optimisation tooling after user found 1.33 GB DO cache via cleanmgr: new `Clean-DeliveryOptimizationCache.ps1` (cmdlet + DoSvc fallback), `Prevent-DeliveryOptimization-Bloat.ps1` (cache cap + HTTP-only mode), `Audit-LargeFolders.ps1`; user-level recovery now audits DO size; admin recovery delegates DO purge to the new script. Parse-check + smoke tests pass. |
| 2026-12-18 | Session log auto-updated at 2026-12-18 20:55 via `session-log-12min` hook |
| 2026-12-17 | Session log auto-updated at 2026-12-17 23:43 via `session-log-12min` hook |
| 2026-12-16 | Session log auto-updated at 2026-12-16 22:19 via `session-log-12min` hook |
| 2026-12-15 | Session log auto-updated at 2026-12-15 23:55 via `session-log-12min` hook |
| 2026-12-14 | Session log auto-updated at 2026-12-14 23:55 via `session-log-12min` hook |
| 2026-12-13 | Session log auto-updated at 2026-12-13 23:55 via `session-log-12min` hook |
| 2026-12-11 | Session log auto-updated at 2026-12-11 09:19 via `session-log-12min` hook |
| 2026-12-10 | Session log auto-updated at 2026-12-10 23:19 via `session-log-12min` hook |
| 2026-12-09 | Session log auto-updated at 2026-12-09 23:31 via `session-log-12min` hook |
| 2026-12-08 | Session log auto-updated at 2026-12-08 18:07 via `session-log-12min` hook |
| 2026-12-07 | Session log auto-updated at 2026-12-07 23:43 via `session-log-12min` hook |
| 2026-12-06 | Session log auto-updated at 2026-12-06 22:55 via `session-log-12min` hook |
| 2026-12-05 | Session log auto-updated at 2026-12-05 20:07 via `session-log-12min` hook |
| 2026-12-04 | Session log auto-updated at 2026-12-04 23:55 via `session-log-12min` hook |
| 2026-12-03 | Session log auto-updated at 2026-12-03 23:07 via `session-log-12min` hook |
| 2026-12-01 | Session log auto-updated at 2026-12-01 22:31 via `session-log-12min` hook |
| 2026-11-30 | Session log auto-updated at 2026-11-30 20:31 via `session-log-12min` hook |
| 2026-11-29 | Session log auto-updated at 2026-11-29 09:12 via `session-log-12min` hook |
| 2026-11-28 | Session log auto-updated at 2026-11-28 07:00 via `session-log-12min` hook |
| 2026-11-27 | Session log auto-updated at 2026-11-27 23:48 via `session-log-12min` hook |
| 10:00 | Read `DUE-TASKS.txt` — identified 6 AI IDE Roaming paths to clean (Antigravity IDE, Cursor, DEVIN, TRAE, WINDSURF, KIRO) |
| 10:05 | Updated `Safe-Cleanup-Engine.ps1` + `clean-pc-core.ps1` to cover all 6 paths; committed `9715629`; pushed to `origin/main`; installed to `%LOCALAPPDATA%\MyCleanPC` |
| 10:15 | Created `creat.md` session log; set up 12-min auto-update hook (`session-log-12min`); standing order: `creat.md` + `README.md §Session Log` stay in sync |
