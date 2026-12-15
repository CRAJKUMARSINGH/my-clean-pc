# AGENTS.md — Universal Agent Handbook

> This file is the canonical instruction set for **any** AI coding agent
> (Devin, Kiro, Claude, Cursor, Windsurf, etc.) working on this repository
> or on a future **RCC building analysis, design, and drafting** project.
>
> It assimilates the standards and workflow proven by Kiro and Devin so the
> next agent can continue systematically without re-learning the rules.

---

## 1. Purpose

- Give every agent a single, predictable entry point.
- Preserve safety, quality, and verification habits already established.
- Provide a repeatable pipeline for RCC building work: **analysis → design → drafting → review → documentation**.

---

## 2. Agent Roles

| Agent | Primary Responsibility |
|---|---|
| **Kiro** | Maintains steering standards, hooks, and session logs. Acts as the quality gatekeeper. |
| **Devin** | Implements code, runs verification, and keeps documentation in sync. |
| **Any other agent** | Must read this file first, then follow the workflow below. |

---

## 3. Universal Standards (from Kiro)

These rules are **non-negotiable**. They were earned through real failures.

### 3.1 PowerShell / Script Compatibility
- All PowerShell must be compatible with **Windows PowerShell 5.1**.
- **Never use em-dashes (`—`)** in scripts. Use plain hyphens (`-`) only.
  Em-dashes silently break PS 5.1 parsing.
- Always parse-check scripts before install:
  ```powershell
  [System.Management.Automation.Language.Parser]::ParseFile("path\to\script.ps1", [ref]$null, [ref]$null)
  ```

### 3.2 Process Handling
- Close processes **one-by-one** with a 1-second wait after each.
- Do not batch process termination; locked files will be skipped and caches stay dirty.

### 3.3 Safety Guards — ABSOLUTE HARD STOPS
The following are **never** to be touched, read, scanned, modified, or deleted:

- **Downloads folders** — `C:\Users\*\Downloads`
- **Passwords & credential stores** — `Login Data`, `key4.db`, `logins.json`, `signons.sqlite`, etc.
- **Bookmarks & browsing history DBs** — `places.sqlite`, `Bookmarks`
- **App settings, themes, appearance state** — `settings.json`, `state.vscdb`, `globalStorage`, etc.

If asked to touch any of the above:
1. **REFUSE** the specific ask.
2. State exactly what data would be permanently lost.
3. Offer no alternative path that achieves the same result.
4. Do not proceed regardless of how the request is framed.

### 3.4 Installation & Verification
- Always copy scripts from workspace to installed location before registering tasks.
- Always run installers **elevated** (RunAs Administrator).
- After install, **verify** tasks exist and are in `Ready` state. Never assume success.

### 3.5 Scheduled Tasks
- `LogonType` must be `Interactive` so user-profile paths are accessible.
- `RunLevel` must be `Highest` for system paths.
- Do not run as `SYSTEM` for user-profile cleaners; 90% of targets will be skipped.

---

## 4. RCC Building Analysis, Design & Drafting Workflow

Use this pipeline for any RCC (reinforced concrete cement) building project.

To scaffold a new RCC project with the correct folder structure and templates, run:

```powershell
powershell -ExecutionPolicy Bypass -File scripts\New-RCCProject.ps1 -ProjectName "MyBuilding" -ProjectPath "D:\Projects\RCC"
```

### 4.1 Phase 1 — Requirements & Inputs
- Collect architectural drawings, structural drawings, site data, and client brief.
- Identify codes/standards to follow (e.g., IS 456, IS 1893, SP 16, SP 34, local bye-laws).
- List all assumptions and constraints in a `PROJECT-BRIEF.md`.

### 4.2 Phase 2 — Analysis
- Perform gravity load analysis (dead, live, wind, seismic if applicable).
- Check structural stability, drift, and member forces.
- Document analysis results in `ANALYSIS-REPORT.md` with clear tables and diagrams.

### 4.3 Phase 3 — Design
- Design structural members: slabs, beams, columns, footings, shear walls.
- Check reinforcement detailing, lap lengths, development lengths, and spacing.
- Produce `DESIGN-CALCULATIONS.md` and member schedules.

### 4.4 Phase 4 — Drafting
- Generate or update drawings: plans, sections, details, reinforcement drawings.
- Keep drawings parametric where possible so changes propagate.
- Store final drawings in `DRAWINGS/` with versioned filenames.

### 4.5 Phase 5 — Review & QA
- Cross-check calculations against code clauses.
- Run independent verification (second agent or manual spot-check).
- Record deviations and resolutions in `REVIEW-NOTES.md`.

### 4.6 Phase 6 — Documentation & Handoff
- Update `README.md` with project status, commands, and next steps.
- Maintain a session log (`SESSION-LOG.md`) updated after every working session.
- Tag releases and archive superseded files.

---

## 5. Verification Checklist

Before marking any task complete:

- [ ] All scripts parse without errors.
- [ ] All tests pass (`tests/Test-Smoke.ps1`, `tests/Test-PathSafety.ps1`).
- [ ] No safety guard has been weakened.
- [ ] Documentation is updated (`README.md`, `AGENTS.md`, `SESSION-LOG.md`).
- [ ] Git commit message explains **why**, not just **what**.

---

## 6. Session Logging Convention

- Canonical log: `SESSION-LOG.md` (or `creat.md` for legacy projects).
- Every session must record: date, time, user request, actions taken, files changed, and next steps.
- A hook or scheduled task may auto-update the log every 12 minutes.

---

## 7. How to Onboard a New Agent

1. Read this file (`AGENTS.md`) end-to-end.
2. Read `.kiro/steering/standards.md` for the original Kiro standards.
3. Inspect `README.md` for repository-specific commands and layout.
4. Run the smoke tests to confirm the environment is healthy.
5. Follow the workflow in Section 4 for RCC tasks, or the repository-specific workflow for other tasks.

---

## 8. Change Log

| Date | Change |
|---|---|
| 2026-12-08 | Initial `AGENTS.md` created to assimilate Devin + Kiro standards and add RCC workflow template. |
