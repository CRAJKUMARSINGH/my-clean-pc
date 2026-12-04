# Smoke test for My Clean PC repo.
# Non-destructive static checks only: syntax, safety regression, portability,
# uninstall coverage, and repo hygiene. Safe to run on any PC and in CI.
# Exit code 0 = PASS, 1 = FAIL.

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$failures = New-Object System.Collections.Generic.List[string]

function Add-Failure([string]$Message) { [void]$failures.Add($Message) }

function Get-RepoFiles([string]$Filter) {
    Get-ChildItem -LiteralPath $root -Recurse -Filter $Filter -File -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -notmatch '\\\.git\\' }
}

# ── 1. PowerShell syntax check for every .ps1 in the repo ───────────────────
$ps1Files = Get-RepoFiles '*.ps1'
if (-not $ps1Files) { Add-Failure 'No .ps1 files found in repo' }
foreach ($f in $ps1Files) {
    $errs = $null
    [void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs)
    if ($errs -and $errs.Count) {
        Add-Failure "Syntax error in $($f.FullName): $($errs[0].Message)"
    }
}

# ── 2. Path safety regression test ──────────────────────────────────────────
$safetyTest = Join-Path $PSScriptRoot 'Test-PathSafety.ps1'
if (Test-Path -LiteralPath $safetyTest) {
    # Run in a child process: Test-PathSafety.ps1 calls 'exit', which would
    # otherwise terminate this smoke test before the remaining checks run.
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $safetyTest
    if ($LASTEXITCODE -ne 0) { Add-Failure "Test-PathSafety.ps1 failed (exit $LASTEXITCODE)" }
} else {
    Add-Failure 'tests/Test-PathSafety.ps1 missing'
}

# ── 3. Portability: no hardcoded user profile paths in scripts ──────────────
# Allows placeholders/variables (C:\Users\<you>, C:\Users\*, C:\Users\$env:...)
# and the bare C:\Users fallback; flags concrete user folders like C:\Users\Name.
$self = $PSCommandPath
foreach ($f in $ps1Files) {
    if ($f.FullName -eq $self) { continue }
    $text = Get-Content -LiteralPath $f.FullName -Raw -ErrorAction SilentlyContinue
    if (-not $text) { continue }
    if ($text -match 'C:\\Users\\(?![<*$])|C:/Users/(?![<*$])') {
        Add-Failure "$($f.FullName): hardcoded user profile path found"
    }
}

# ── 4. Uninstall coverage: every scheduled task name must be removable ──────
$uninstallPath = Join-Path $root 'uninstall.ps1'
if (Test-Path -LiteralPath $uninstallPath) {
    $uninstallText = Get-Content -LiteralPath $uninstallPath -Raw
    $taskNames = New-Object System.Collections.Generic.HashSet[string] ([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($f in (Get-RepoFiles '*.ps1') + (Get-RepoFiles '*.bat')) {
        $text = Get-Content -LiteralPath $f.FullName -Raw -ErrorAction SilentlyContinue
        if (-not $text) { continue }
        foreach ($m in [regex]::Matches($text, 'MyCleanPC-[A-Za-z0-9-]+')) { [void]$taskNames.Add($m.Value) }
        foreach ($m in [regex]::Matches($text, '24-Silent-Cleaner')) { [void]$taskNames.Add($m.Value) }
    }
    foreach ($name in $taskNames) {
        if ($uninstallText -notmatch [regex]::Escape($name)) {
            Add-Failure "uninstall.ps1 does not remove scheduled task '$name'"
        }
    }
} else {
    Add-Failure 'uninstall.ps1 missing'
}

# ── 5. Repo hygiene: no reserved device-name files at repo root ──────────────
$reserved = Get-ChildItem -LiteralPath $root -File -Force -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^(nul|con|aux|prn|com[1-9]|lpt[1-9])(\..*)?$' }
foreach ($f in $reserved) {
    Add-Failure "Reserved device-name file present at repo root: $($f.Name)"
}

# ── 6. Secret guards present in .gitignore ──────────────────────────────────
$gitignorePath = Join-Path $root '.gitignore'
if (Test-Path -LiteralPath $gitignorePath) {
    $gi = Get-Content -LiteralPath $gitignorePath -Raw
    foreach ($needle in @('*password*', 'CODE JUNCTION')) {
        if ($gi -notmatch [regex]::Escape($needle)) {
            Add-Failure ".gitignore missing secret guard '$needle'"
        }
    }
} else {
    Add-Failure '.gitignore missing'
}

# ── Result ──────────────────────────────────────────────────────────────────
if ($failures.Count -gt 0) {
    Write-Error ($failures -join "`n")
    exit 1
}

Write-Host "Test-Smoke: PASS ($($ps1Files.Count) scripts checked)" -ForegroundColor Green
exit 0
