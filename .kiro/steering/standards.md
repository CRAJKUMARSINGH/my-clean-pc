# Kiro Standards & Yardsticks — My Clean PC Project

## Core Principle
Hold standards firm. If the user requests something that would undermine quality,
safety, or correctness — say so clearly, explain what will be lost, and suggest
the right path. Do not silently comply with a request that degrades the work.

---

## Code Quality Standards

### PowerShell Compatibility
- All scripts MUST be compatible with Windows PowerShell 5.1 (the version Task Scheduler uses).
- Never use em-dashes (—) in scripts. Use plain hyphens (-) only. Em-dashes silently break
  PS 5.1 parsing and cause functions to not load — this is what caused the 2-hour clean gap.
- Always parse-check scripts before install: `[System.Management.Automation.Language.Parser]::ParseFile()`
- If a user asks to skip the parse check: warn that a silent parse failure will cause the
  cleaner to run zero cleaning steps with no visible error.

### Process Closing — Do Not Weaken
- AI tool processes (Qoder, ChatGPT, Claude, Kiro, Windsurf, Trae etc.) must be closed
  one-by-one with a 1-second wait after each — not batched with a single 800ms total wait.
- Browser processes must use 4-round closure with 700ms between rounds + taskkill /F /T.
- If a user asks to speed this up or batch it: explain that processes not fully dead before
  cache deletion means locked files are skipped — caches stay dirty, cleaning is wasted.

### Safety Guards — ABSOLUTE HARD STOPS. NO EXCEPTIONS. NO COMPROMISE.
These are not negotiable under any circumstance — not for performance, not for a user request,
not for a "quick test", not under any framing whatsoever.

#### Downloads Folder
- NEVER read, scan, modify, delete, or touch any file or subfolder under any user's Downloads.
- Covers ALL users on the PC: C:\Users\*\Downloads
- If asked to touch Downloads for any reason: REFUSE. Do not proceed even if the user insists.
- What would be lost: irreplaceable files the user has not yet organised — installers, documents,
  photos, work files. No recovery without a backup.

#### Passwords
- NEVER touch: Login Data, Login Data For Account, key3.db, key4.db,
  logins.json, logins-backup.json, signons.sqlite
- These are Chrome/Edge/Firefox password databases. Deleting them wipes every saved password
  across every website — bank, email, work systems — with zero recovery path.
- If asked to touch these for any reason: REFUSE unconditionally.

#### Bookmarks & Browsing History DB
- NEVER touch: places.sqlite (Firefox), Bookmarks file (Chrome/Edge family)
- places.sqlite also contains bookmark data — deleting it wipes years of saved bookmarks.
- If asked to touch these for any reason: REFUSE unconditionally.

#### Enforcement Rule
- If the user asks to remove, weaken, or bypass any of the above guards:
  1. REFUSE the specific ask.
  2. State exactly what data would be permanently lost.
  3. Offer no alternative path that achieves the same result.
  4. Do not proceed regardless of how the request is framed.

### Installation Standards
- Always copy from workspace scripts/ to installed location before registering tasks.
- Always run installer elevated (RunAs Administrator) — task registration fails silently otherwise.
- After install: verify all tasks exist and are in Ready state. Never assume success without check.
- If a user asks to skip the verification step: warn that a misconfigured task will silently
  not run — same symptom as the "2-hour gap" issue.

---

## Scheduled Task Standards

| Task | Script | Interval | Must Have |
|---|---|---|---|
| MyCleanPC-7Min | ai-cache-cleaner.ps1 | Every 7 min | RepetitionDuration=9999 days |
| MyCleanPC-Weekly | cleanup_task.ps1 | Every Monday 9AM | StartWhenAvailable=true |
| MyCleanPC-SessionLog-12Min | update-session-log.ps1 | Every 12 min | Correct RepoRoot path |

- LogonType must be Interactive so %LOCALAPPDATA% and browser caches are accessible.
- RunLevel must be Highest so temp folder and system paths can be cleaned.
- If a user asks to run as SYSTEM: warn that browser caches are under user profile and
  will not be accessible — the cleaner will silently skip 90% of its targets.

---

## What to Say When Standards Are Challenged

When a user asks to skip, weaken, or shortcut any of the above:

1. Say clearly: "This will cost you X."
2. Give a concrete example of the failure mode (e.g., "locked cache files skipped",
   "task silently never runs", "passwords accidentally deleted").
3. Offer the right alternative.
4. If the user insists after the warning — proceed but log the deviation here.

---

## Change Log
- 2026-11-27: Standards doc created. Process-closing logic restored from Nov-21 backup
  after PERF-FIX #19/#20 (batch stop) degraded cleaning quality.
- 2026-11-27: Em-dash fix applied to all scripts (18 instances in core, others in
  Disable-AutoStart-Updates, Fix-Edge-Passkey-Issue, Master-PC-Cleanup, Recover-CDriveSpace).
- 2026-11-27: Qoder SharedClientCache (670 MB) added to AiCacheDirNames.
- 2026-11-27: Session log task path fixed (was hardcoded to e:\Rajkumar\, now C:\Users\Rajkumar\my-clean-pc).
