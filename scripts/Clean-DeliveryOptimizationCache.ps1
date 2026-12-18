<#
.SYNOPSIS
    Delivery Optimization cache cleaner (admin).
.DESCRIPTION
    Measures, stops the DoSvc service, purges the Delivery Optimization
    download cache, then restarts the service.

    Cache location : C:\Windows\SoftwareDistribution\DeliveryOptimization
    cleanmgr label : "Delivery Optimization Files"

    Uses Delete-DeliveryOptimizationCache when available, then falls back
    to a manual service-stop + folder purge for builds without the cmdlet.

    SAFETY: only the contents of the DO cache folder are removed. Windows
    Update, credentials, Downloads, and user data are never touched.
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$DryRun,
    [switch]$NoElevate,
    [string]$CachePath = 'C:\Windows\SoftwareDistribution\DeliveryOptimization'
)

$ErrorActionPreference = 'Continue'
$ProgressPreference    = 'SilentlyContinue'

function Format-GB { param([long]$b)
    if ($b -ge 1GB) { return '{0:N2} GB' -f ($b/1GB) }
    if ($b -ge 1MB) { return '{0:N1} MB' -f ($b/1MB) }
    if ($b -ge 1KB) { return '{0:N0} KB' -f ($b/1KB) }
    return "$b B"
}

function Write-Header { param([string]$Text)
    Write-Host ""
    Write-Host ("=" * 65) -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host ("=" * 65) -ForegroundColor Cyan
}

function Write-Step { param([string]$Text)
    Write-Host "  >> $Text" -ForegroundColor Cyan
}

function Measure-Dir { param([string]$p)
    if (-not $p -or -not (Test-Path -LiteralPath $p)) { return 0L }
    $t = 0L
    try {
        foreach ($f in [System.IO.Directory]::EnumerateFiles($p,'*',[System.IO.SearchOption]::AllDirectories)) {
            try { $t += ([System.IO.FileInfo]$f).Length } catch {}
        }
    } catch {}
    return $t
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Self-elevate unless already admin or -NoElevate was passed
if (-not (Test-IsAdmin) -and -not $NoElevate) {
    Write-Host "Requesting administrator privileges..." -ForegroundColor Yellow
    $argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"")
    if ($DryRun)     { $argList += '-DryRun' }
    if ($NoElevate)  { $argList += '-NoElevate' }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs -ErrorAction SilentlyContinue
    exit
}
if (-not (Test-IsAdmin)) {
    Write-Host "ERROR: Administrator rights required. Re-run elevated." -ForegroundColor Red
    exit 1
}

Write-Header "DELIVERY OPTIMISATION CACHE CLEANER"

$sizeBefore = Measure-Dir $CachePath
Write-Host ""
Write-Host "  Cache path : $CachePath" -ForegroundColor White
Write-Host "  Cache size : $(Format-GB $sizeBefore)" -ForegroundColor $(if ($sizeBefore -ge 500MB) { 'Yellow' } else { 'Green' })

if ($sizeBefore -eq 0 -and -not (Test-Path -LiteralPath $CachePath)) {
    Write-Host "  [OK] Delivery Optimisation cache is already empty or absent." -ForegroundColor Green
    exit 0
}

if ($DryRun) {
    Write-Host ""
    Write-Host "  [DRY RUN] Would stop DoSvc, purge $(Format-GB $sizeBefore), restart DoSvc." -ForegroundColor Yellow
    exit 0
}

# Step 1: Try the built-in cmdlet first (cleanest path)
$cmdlet = Get-Command 'Delete-DeliveryOptimizationCache' -ErrorAction SilentlyContinue
if ($cmdlet) {
    Write-Step "Running Delete-DeliveryOptimizationCache -Force ..."
    try {
        Delete-DeliveryOptimizationCache -Force -ErrorAction Stop
        Write-Host "  [OK] Cache cleared via cmdlet" -ForegroundColor Green
    } catch {
        Write-Host "  [WARN] Cmdlet failed: $($_.Exception.Message) - falling back to manual purge" -ForegroundColor Yellow
    }
} else {
    Write-Host "  [INFO] Delete-DeliveryOptimizationCache not available on this build - using manual purge" -ForegroundColor Gray
}

# Step 2: Manual fallback - stop DoSvc (one service at a time), purge, restart
$svc = Get-Service -Name 'DoSvc' -ErrorAction SilentlyContinue
if ($svc -and $svc.Status -ne 'Stopped') {
    Write-Step "Stopping Delivery Optimization service (DoSvc)..."
    Stop-Service -Name 'DoSvc' -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
} elseif ($svc) {
    Write-Host "  [INFO] DoSvc already stopped" -ForegroundColor Gray
}

if (Test-Path -LiteralPath $CachePath) {
    Write-Step "Purging contents of $CachePath ..."
    Get-ChildItem -LiteralPath $CachePath -Force -ErrorAction SilentlyContinue |
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
}

# Restart service one at a time
if ($svc -and $svc.Status -eq 'Stopped') {
    Write-Step "Restarting DoSvc..."
    Start-Service -Name 'DoSvc' -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 1
    $svc.Refresh()
    if ($svc.Status -eq 'Running') {
        Write-Host "  [OK] DoSvc restarted" -ForegroundColor Green
    } else {
        Write-Host "  [WARN] DoSvc did not restart - it will start on demand" -ForegroundColor Yellow
    }
}

$sizeAfter = Measure-Dir $CachePath
$freed = [Math]::Max(0, $sizeBefore - $sizeAfter)

Write-Header "RESULT"
Write-Host "  Before : $(Format-GB $sizeBefore)" -ForegroundColor Gray
Write-Host "  After  : $(Format-GB $sizeAfter)" -ForegroundColor White
Write-Host "  Freed  : $(Format-GB $freed)" -ForegroundColor Green
Write-Host ""
