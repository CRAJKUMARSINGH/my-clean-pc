<#
.SYNOPSIS
    Installs a Windows Scheduled Task to run space recovery every 10 days

.DESCRIPTION
    Creates a task that runs:
    - Every 10 days
    - At 3:00 AM (when PC is idle)
    - Runs even if user is not logged in
    - Cleans temp files, caches, and junk automatically

.HOW TO RUN
    Right-click PowerShell, then:
        Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
        & ".\Install-SpaceRecovery-Schedule.ps1"
#>

$ErrorActionPreference = 'Stop'

$taskName    = 'MyCleanPC-SpaceRecovery'
$description = 'Automatic C: drive space recovery - runs every 10 days to clean temp files, caches, and junk'

# Prefer the installed copy so the task works on any PC, not just this repo path.
$installScript = Join-Path $env:LOCALAPPDATA 'MyCleanPC\Recover-CDriveSpace-User.ps1'
$repoScript    = Join-Path $PSScriptRoot 'scripts\Recover-CDriveSpace-User.ps1'
if (Test-Path -LiteralPath $installScript) {
    $scriptPath = $installScript
} elseif (Test-Path -LiteralPath $repoScript) {
    $scriptPath = $repoScript
} else {
    $scriptPath = $null
}

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  SPACE RECOVERY AUTO-SCHEDULER" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# ────────────────────────────────────────────────────────────
# Step 1: Verify script exists
# ────────────────────────────────────────────────────────────

if (-not $scriptPath -or -not (Test-Path -LiteralPath $scriptPath)) {
    Write-Host "  [ERROR] Script not found at:" -ForegroundColor Red
    Write-Host "          $scriptPath" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "  Make sure the script exists before scheduling." -ForegroundColor Gray
    exit 1
}

Write-Host "  ✓ Script found: $scriptPath" -ForegroundColor Green

# ────────────────────────────────────────────────────────────
# Step 2: Remove existing task if present
# ────────────────────────────────────────────────────────────

$existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "  ✓ Found existing task '$taskName' — removing it..." -ForegroundColor Yellow
    Unregister-ScheduledTask -TaskName $taskName -Confirm:$false
    Write-Host "    Old task removed." -ForegroundColor Gray
}

# ────────────────────────────────────────────────────────────
# Step 3: Create new scheduled task
# ────────────────────────────────────────────────────────────

Write-Host ""
Write-Host "  Creating new scheduled task..." -ForegroundColor Cyan

# Action: Run PowerShell with the script
$action = New-ScheduledTaskAction `
    -Execute 'powershell.exe' `
    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$scriptPath`""

# Trigger: Every 10 days at 3:00 AM
$trigger = New-ScheduledTaskTrigger -Daily -At 3:00AM -DaysInterval 10

# Settings: Run even if user is not logged in, don't stop on idle end, allow on battery
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -DontStopOnIdleEnd `
    -ExecutionTimeLimit (New-TimeSpan -Hours 2)

# Principal: run as the current user (S4U) so %APPDATA%/%LOCALAPPDATA% point at
# the real user profile. Running as SYSTEM would clean the wrong profile.
$currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
$principal = New-ScheduledTaskPrincipal `
    -UserId $currentUser `
    -LogonType S4U `
    -RunLevel Limited
$interactivePrincipal = New-ScheduledTaskPrincipal `
    -UserId $currentUser `
    -LogonType Interactive `
    -RunLevel Limited

# Register the task - prefer S4U (runs whether or not the user is logged on);
# fall back to Interactive when unelevated registration of S4U is denied.
$registered = $false
try {
    Register-ScheduledTask `
        -TaskName $taskName `
        -Description $description `
        -Action $action `
        -Trigger $trigger `
        -Settings $settings `
        -Principal $principal `
        -Force -ErrorAction Stop | Out-Null
    $registered = $true
} catch {
    Register-ScheduledTask `
        -TaskName $taskName `
        -Description $description `
        -Action $action `
        -Trigger $trigger `
        -Settings $settings `
        -Principal $interactivePrincipal `
        -Force -ErrorAction Stop | Out-Null
    $registered = $true
}

Write-Host "  ✓ Task created: '$taskName'" -ForegroundColor Green

# ────────────────────────────────────────────────────────────
# Step 4: Verify task was created
# ────────────────────────────────────────────────────────────

$verify = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
if ($verify) {
    Write-Host ""
    Write-Host "  ════════════════════════════════════════════════════════" -ForegroundColor Green
    Write-Host "  ✅  INSTALLATION COMPLETE" -ForegroundColor Green
    Write-Host "  ════════════════════════════════════════════════════════" -ForegroundColor Green
    Write-Host ""
    Write-Host "  Task Name     :  $taskName" -ForegroundColor White
    Write-Host "  Schedule      :  Every 10 days at 3:00 AM" -ForegroundColor White
    Write-Host "  Next Run      :  $($verify.Triggers[0].StartBoundary)" -ForegroundColor Cyan
    Write-Host "  What it does  :  Cleans temp files, caches, junk from browsers, IDEs, chat apps" -ForegroundColor Gray
    Write-Host ""
    Write-Host "  To view or manage the task:" -ForegroundColor Yellow
    Write-Host "    1. Press Win+R, type:  taskschd.msc" -ForegroundColor White
    Write-Host "    2. Find '$taskName' in the list" -ForegroundColor White
    Write-Host "    3. Right-click → Run / Disable / Delete" -ForegroundColor White
    Write-Host ""
    Write-Host "  To test it now:" -ForegroundColor Yellow
    Write-Host "    Start-ScheduledTask -TaskName '$taskName'" -ForegroundColor Cyan
    Write-Host ""
    Write-Host "  Logs are written to:" -ForegroundColor Gray
    Write-Host "    C:\Windows\System32\Tasks\$taskName" -ForegroundColor DarkGray
    Write-Host ""

} else {
    Write-Host ""
    Write-Host "  [ERROR] Task creation failed. Check permissions." -ForegroundColor Red
    Write-Host ""
    exit 1
}
