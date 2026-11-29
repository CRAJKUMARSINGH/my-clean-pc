# My Clean PC

[![License: MIT](https://img.shields.io/badge/license-MIT-blue?style=for-the-badge)](LICENSE)

Silent, prompt-free Windows cache, cookie, and AI tool cleaner â€” passwords, autofill, bookmarks, and Downloads are **never** touched.

---

## ðŸ“¥ How to Download and Install

### Step 1: Download the Repository

Choose **Method A** or **Method B**:

#### Method A â€” Using Git (Recommended)
Open PowerShell or Command Prompt and run:
```powershell
git clone https://github.com/CRAJKUMARSINGH/my-clean-pc.git
cd my-clean-pc
```

#### Method B â€” Direct ZIP Download (Without Git)
1. Click the green **Code** button on GitHub and select **Download ZIP** (or download from the repository page).
2. Extract the ZIP archive to a folder on your computer (e.g., `E:\my-clean-pc` or `C:\my-clean-pc`).
3. Open PowerShell or Command Prompt in that extracted folder.

---

### Step 2: Choose Installation Option

**âš ï¸ IMPORTANT: Must be run with Administrator Privileges**

You can install **Both Cleaners**, the **7-Minute Cleaner ONLY**, the **24-Minute Cleaner ONLY**, or the **Weekly Cleaner ONLY**:

| Desired Setup | 1-Click Batch File | PowerShell Command (Run as Admin) |
|---|---|---|
| **Install BOTH Cleaners** | Double-click `Launch-Install-Both.bat` | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task Both` |
| **Install 7-Min Cleaner ONLY** | Double-click `Launch-Install-7Min-Only.bat` | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task 7Min` |
| **Install 24-Min Cleaner ONLY** | Double-click `Launch-Install-24Min-Only.bat` | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task 24Min` |
| **Install Weekly Cleaner ONLY** | Double-click `Launch-Install-Weekly-Only.bat` | `powershell -ExecutionPolicy Bypass -File Install-Cleaners-Admin.ps1 -Task Weekly` |

---

## âš™ï¸ Installed Cleaner Sets

- **`MyCleanPC-7Min`**
  - **Interval**: Repeats automatically **every 7 minutes** when PC is ON.
  - **Behavior**: Runs completely hidden, cleaning caches & temp files without closing any running browsers or AI tools.
- **`MyCleanPC-24Min`**
  - **Interval**: Repeats automatically **every 24 minutes** when PC is ON.
  - **Behavior**: Runs completely hidden without closing any running browsers or AI tools.
- **`MyCleanPC-Weekly`**
  - **Interval**: Repeats automatically **every Week (Monday at 9:00 AM)** when PC is ON.
  - **Behavior**: Runs background cleanup using the exact same shared engine.

---

## ðŸ“‹ Cleaner Log Files

| Log File | Script / Source | Description |
|---|---|---|
| **`ai_cleaner_log.txt`** | `scripts/ai-cache-cleaner.ps1` | Logs AI tools & browser cache cleaning runs (runs on 7-min / 24-min schedule). |
| **`temp_cleaner_log.txt`** | `scripts/clean-pc-core.ps1` | Logs deep temporary files, AppData junk sweeps, Prefetch, Recycle Bin, and Disk Cleanup operations. |
| **`cleanup_log.txt`** | `scripts/cleanup_task.ps1` | Logs weekly scheduled full cleanup operations. |

*Note: Log files are automatically generated and saved in `%LOCALAPPDATA%\MyCleanPC\` (when installed) as well as the script folder.*

---

## ðŸ“‚ Repository Script Breakdown & Functions

| File / Script Path | Type | Function & Description |
|---|---|---|
| **[`Install-Cleaners-Admin.ps1`](Install-Cleaners-Admin.ps1)** | PowerShell Universal Installer | **Universal Installer**: Auto-elevates to Administrator and registers `Both` tasks (7Min + Weekly), `7Min` task only, `24Min` task only, or `Weekly` task only based on `-Task` parameter. |
| **[`Install-Both-Cleaners-Admin.ps1`](Install-Both-Cleaners-Admin.ps1)** | PowerShell Wrapper | **Both Task Installer Wrapper**: Backward-compatible script executing `Install-Cleaners-Admin.ps1 -Task Both`. |
| **[`Launch-Install-Both.bat`](Launch-Install-Both.bat)** | Batch Launcher | **1-Click Launcher (Both)**: Triggers UAC elevation and installs both `MyCleanPC-7Min` and `MyCleanPC-Weekly`. |
| **[`Launch-Install-7Min-Only.bat`](Launch-Install-7Min-Only.bat)** | Batch Launcher | **1-Click Launcher (7Min Only)**: Triggers UAC elevation and installs only `MyCleanPC-7Min`. |
| **[`Launch-Install-24Min-Only.bat`](Launch-Install-24Min-Only.bat)** | Batch Launcher | **1-Click Launcher (24Min Only)**: Triggers UAC elevation and installs only `MyCleanPC-24Min`. |
| **[`Launch-Install-Weekly-Only.bat`](Launch-Install-Weekly-Only.bat)** | Batch Launcher | **1-Click Launcher (Weekly Only)**: Triggers UAC elevation and installs only `MyCleanPC-Weekly`. |
| File / Script Path | Type | Function & Description |
|---|---|---|
| **[`scripts/Safe-Cleanup-Engine.ps1`](scripts/Safe-Cleanup-Engine.ps1)** | Core Safety Engine | **Evidence-Based Safe Engine**: Implements strict path whitelist validation, dry-run auditing, running process detection, byte-accurate space accounting, and non-destructive cache cleaning. |
| **[`scripts/ai-cache-cleaner.ps1`](scripts/ai-cache-cleaner.ps1)** | Cleaner Wrapper | **Interval Cleaner**: Invokes `Safe-Cleanup-Engine.ps1` safely for user-session background tasks without touching cookies, passwords, history, or roaming configs. |
| **[`scripts/clean-pc-core.ps1`](scripts/clean-pc-core.ps1)** | Shared Core Utility | **Shared Core Engine**: Manages deep temporary file cleanup, sanitized CleanMgr presets (with Downloads and rollback protection), and DNS cache flushing. |
| **[`scripts/cleanup_task.ps1`](scripts/cleanup_task.ps1)** | Task Runner | **Weekly Task Runner**: Invoked by the weekly scheduled task to execute full safe cleaning. |
| **[`scripts/startup-guard.ps1`](scripts/startup-guard.ps1)** | Startup Guard | **On-Demand Startup Guard**: Neutralises autostart vectors for AnyDesk and Bentley stack (services, Run registry, startup shortcuts, scheduled tasks). |
| **[`scripts/start-on-demand.ps1`](scripts/start-on-demand.ps1)** | On-Demand Launcher | **On-Demand Launcher**: Launches AnyDesk or Bentley suite on demand only after starting required services. |
| **[`scripts/create-startup-guard-task.ps1`](scripts/create-startup-guard-task.ps1)** | Task Installer | **Policy Re-assert Task Installer**: Registers scheduled task to re-apply on-demand policy after vendor updates. |
| **[`tests/Test-PathSafety.ps1`](tests/Test-PathSafety.ps1)** | Automated Test Suite | **Path Safety & Integrity Tests**: Verifies rejection of protected directories (Downloads, credentials, history, system roots) and approval of valid cache paths. |
| **[`uninstall.ps1`](uninstall.ps1)** | PowerShell Uninstaller | **Uninstaller Script**: Unregisters all `MyCleanPC` scheduled tasks and removes installation directories from `%LOCALAPPDATA%\MyCleanPC`. |
| **[`uninstall.bat`](uninstall.bat)** | Batch Uninstaller | **1-Click Batch Uninstaller**: Launches `uninstall.ps1` with Administrator privileges. |

---

## ðŸ§¹ What It Cleans

| Target Area | Scope & Details |
|---|---|
| **Modern Browser Caches** | Chrome (all profiles), Edge, Firefox, Brave, Vivaldi, Opera<br>â€¢ `Cache`, `Code Cache` (js/wasm), `GPUCache`, `ShaderCache`, `DawnCache`<br>â€¢ Firefox `cache2`, `startupCache`, `jumpListCache`, `thumbnails` |
| **AI Tools & Developer Caches** | Cursor, Windsurf, VS Code, Devin, Trae, Antigravity IDE<br>â€¢ Local `%LOCALAPPDATA%` cache subdirectories only |
| **Windows Temporary Files** | `%TEMP%`, `%LOCALAPPDATA%\Temp` (preserving files modified in the last 24h)<br>â€¢ `C:\Windows\Temp` (unlocked temp files with Admin rights) |
| **Windows System Caches** | Thumbnail Cache, Icon Cache, safe CleanMgr preset (sanitized) |

---

## ðŸ›¡ï¸ What It Never Touches (Safeguards)

- **Downloads Folder** â€” `%USERPROFILE%\Downloads` is 100% PRESERVED with strict path barriers.
- **Passwords & Vaults** â€” `Login Data`, `key4.db`, `logins.json`, credential stores are NEVER touched.
- **Bookmarks & Favorites** â€” `Bookmarks`, `places.sqlite`, bookmarks HTML are NEVER touched.
- **Cookies & Sessions** â€” `Cookies`, `Network\Cookies`, `cookies.sqlite` are NEVER touched.
- **Browsing History** â€” `History`, `Visited Links`, `places.sqlite` are NEVER touched.
- **Autofill / Form Data** â€” `Web Data`, `formhistory.sqlite`, `Autofill` are NEVER touched.
- **Roaming Profiles & Settings** â€” `%APPDATA%\Cursor`, `%APPDATA%\Windsurf`, `%APPDATA%\Antigravity IDE` configurations and chats are NEVER touched.
- **Windows Prefetch & Event Logs** â€” Preserved intact to prevent performance degradation and maintain system diagnostic logs.
- **Registry MachineGuid** â€” Strictly off-limits to preserve Windows activation and licensing integrity.
- **Windows Update Rollback Files** â€” `Previous Installations` (`Windows.old`) and restore points are NEVER deleted.

---

## ðŸš€ On-Demand Startup Guard

Stops AnyDesk and the Bentley stack from starting with Windows. They launch **only when you launch them.**

### Targets:

| App | Executable | Path |
|---|---|---|
| AnyDesk | `AnyDesk.exe` | `C:\Program Files (x86)\AnyDesk\` |
| Bentley CONNECTION Client | `Bentley.Connect.Client.exe` | `C:\Program Files\Common Files\Bentley Shared\CONNECTION Client\` |
| Bentley Licensing Service | `Bentley.Licensing.Service.exe` | `C:\Program Files\Common Files\Bentley Shared\CONNECTION Client\LicenseService\` |
| Bentley SPC Server | `Bentley.Structural.PropertyCatalog.Server.exe` | `C:\Program Files (x86)\Bentley\Engineering\SPC Server v8i SS4\` |

Neutralised autostart vectors: services (`StartMode` -> Manual), `Run`/`RunOnce` values, Startup-folder shortcuts, and scheduled tasks. All changes are backed up to `%ProgramData%\My-Clean-PC\startup-guard.json`.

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

## ðŸ—‘ï¸ How to Uninstall

To remove scheduled tasks and delete installed files:

```powershell
powershell -ExecutionPolicy Bypass -File uninstall.ps1
```

*Or double-click `uninstall.bat` as Administrator.*

---

## ðŸ—’ï¸ Session Log

> Auto-updated every 12 minutes. Full log in [`creat.md`](creat.md).

### 2026-11-03

| Time | Action |
|------|--------|
| 2026-11-29 | Session log auto-updated at 2026-11-29 09:12 via `session-log-12min` hook |
| 2026-11-28 | Session log auto-updated at 2026-11-28 07:00 via `session-log-12min` hook |
| 2026-11-27 | Session log auto-updated at 2026-11-27 23:48 via `session-log-12min` hook |
| 10:00 | Read `DUE-TASKS.txt` â€” identified 6 AI IDE Roaming paths to clean (Antigravity IDE, Cursor, DEVIN, TRAE, WINDSURF, KIRO) |
| 10:05 | Updated `Safe-Cleanup-Engine.ps1` + `clean-pc-core.ps1` to cover all 6 paths; committed `9715629`; pushed to `origin/main`; installed to `%LOCALAPPDATA%\MyCleanPC` |
| 10:15 | Created `creat.md` session log; set up 12-min auto-update hook (`session-log-12min`); standing order: `creat.md` + `README.md Â§Session Log` stay in sync |

---

## ðŸ“„ License

MIT â€” see [LICENSE](LICENSE).
