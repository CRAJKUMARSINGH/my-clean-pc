#Requires -RunAsAdministrator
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
    Right-click PowerShell → Run as Administrator, then:
        Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
        & "C:\Users\Rajkumar\my-clean-pc\Install-SpaceRecovery-Schedule.ps1"
#>

$ErrorActionPreference = 'Stop'

$taskName    = 'MyCleanPC-SpaceRecovery'
$description = 'Automatic C: drive space recovery - runs every 10 days to clean temp files, caches, and junk'
$scriptPath  = 'C:\Users\Rajkumar\my-clean-pc\scripts\Recover-CDriveSpace-User.ps1'

Write-Host ""
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host "  SPACE RECOVERY AUTO-SCHEDULER" -ForegroundColor Cyan
Write-Host "═══════════════════════════════════════════════════════════" -ForegroundColor Cyan
Write-Host ""

# ────────────────────────────────────────────────────────────
# Step 1: Verify script exists
# ────────────────────────────────────────────────────────────

if (-not (Test-Path -LiteralPath $scriptPath)) {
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

# Principal: Run with highest privileges (SYSTEM account to access all temp folders)
$principal = New-ScheduledTaskPrincipal `
    -UserId 'SYSTEM' `
    -LogonType ServiceAccount `
    -RunLevel Highest

# Register the task
Register-ScheduledTask `
    -TaskName $taskName `
    -Description $description `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Principal $principal `
    -Force | Out-Null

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
