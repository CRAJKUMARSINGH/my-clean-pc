<#
.SYNOPSIS
    Caps Delivery Optimization cache size and disables P2P peering (admin).
.DESCRIPTION
    Writes Delivery Optimization Group Policy registry values so the cache
    cannot regrow unbounded and Windows Update / Store downloads use plain
    HTTP instead of peer-to-peer seeding.

    Registry key : HKLM\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization
      DOAbsoluteMaxCacheSize - max cache size in GB (overrides MaxCacheSize %)
      DODownloadMode        - 0 = HTTP only, no peering (default on this PC)
      DOMaxCacheAge         - seconds a cached file may be kept (default 259200 = 3 days)

    On a single PC or small LAN, peering gains nothing and only consumes
    upload bandwidth, so DODownloadMode 0 is the recommended default.

    Use -Remove to delete the policy values and restore stock behaviour.
#>

[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [switch]$Remove,
    [int]$MaxCacheGB = 2,
    [ValidateSet(0,1,2,99)]
    [int]$DownloadMode = 0,
    [int]$MaxCacheAgeSeconds = 259200,
    [switch]$NoElevate
)

$ErrorActionPreference = 'Continue'

$PolicyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization'

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $pr = New-Object Security.Principal.WindowsPrincipal($id)
    return $pr.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Header { param([string]$Text)
    Write-Host ""
    Write-Host ("=" * 65) -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host ("=" * 65) -ForegroundColor Cyan
}

# Self-elevate unless already admin or -NoElevate was passed
if (-not (Test-IsAdmin) -and -not $NoElevate) {
    Write-Host "Requesting administrator privileges..." -ForegroundColor Yellow
    $argList = @('-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"")
    if ($Remove)            { $argList += '-Remove' }
    if ($PSBoundParameters.ContainsKey('MaxCacheGB'))          { $argList += "-MaxCacheGB $MaxCacheGB" }
    if ($PSBoundParameters.ContainsKey('DownloadMode'))       { $argList += "-DownloadMode $DownloadMode" }
    if ($PSBoundParameters.ContainsKey('MaxCacheAgeSeconds')) { $argList += "-MaxCacheAgeSeconds $MaxCacheAgeSeconds" }
    if ($NoElevate)         { $argList += '-NoElevate' }
    Start-Process -FilePath 'powershell.exe' -ArgumentList $argList -Verb RunAs -ErrorAction SilentlyContinue
    exit
}
if (-not (Test-IsAdmin)) {
    Write-Host "ERROR: Administrator rights required. Re-run elevated." -ForegroundColor Red
    exit 1
}

Write-Header "DELIVERY OPTIMISATION BLOAT PREVENTION"
Write-Host "  Policy key : $PolicyKey" -ForegroundColor White
Write-Host ""

# Show current values first
$current = Get-ItemProperty -Path $PolicyKey -ErrorAction SilentlyContinue
$names = 'DOAbsoluteMaxCacheSize','DODownloadMode','DOMaxCacheAge'
foreach ($n in $names) {
    $v = if ($current -and $current.PSObject.Properties.Name -contains $n) { $current.$n } else { '(not set)' }
    Write-Host ("  {0,-25} = {1}" -f $n, $v) -ForegroundColor Gray
}
Write-Host ""

if ($Remove) {
    Write-Host "  Removing Delivery Optimization policy values..." -ForegroundColor Yellow
    foreach ($n in $names) {
        Remove-ItemProperty -Path $PolicyKey -Name $n -ErrorAction SilentlyContinue
    }
    # Remove the key entirely if it is now empty
    $remaining = Get-ItemProperty -Path $PolicyKey -ErrorAction SilentlyContinue
    if ($remaining -and @($remaining.PSObject.Properties.Name | Where-Object { $_ -notmatch '^PS' }).Count -eq 0) {
        Remove-Item -Path $PolicyKey -Force -ErrorAction SilentlyContinue
    }
    Write-Host "  [OK] Policy values removed - stock Delivery Optimisation behaviour restored" -ForegroundColor Green
    exit 0
}

if ($WhatIfPreference) {
    Write-Host "  [WhatIf] Would set:" -ForegroundColor Yellow
    Write-Host "    DOAbsoluteMaxCacheSize = $MaxCacheGB (GB)" -ForegroundColor Yellow
    Write-Host "    DODownloadMode        = $DownloadMode" -ForegroundColor Yellow
    Write-Host "    DOMaxCacheAge         = $MaxCacheAgeSeconds (sec)" -ForegroundColor Yellow
    exit 0
}

New-Item -Path $PolicyKey -Force -ErrorAction SilentlyContinue | Out-Null

Set-ItemProperty -Path $PolicyKey -Name 'DOAbsoluteMaxCacheSize' -Value $MaxCacheGB -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty -Path $PolicyKey -Name 'DODownloadMode'        -Value $DownloadMode -Type DWord -ErrorAction SilentlyContinue
Set-ItemProperty -Path $PolicyKey -Name 'DOMaxCacheAge'         -Value $MaxCacheAgeSeconds -Type DWord -ErrorAction SilentlyContinue

Write-Host "  [OK] DOAbsoluteMaxCacheSize = $MaxCacheGB GB" -ForegroundColor Green
Write-Host "  [OK] DODownloadMode        = $DownloadMode (0 = HTTP only, no peering)" -ForegroundColor Green
Write-Host "  [OK] DOMaxCacheAge         = $MaxCacheAgeSeconds sec" -ForegroundColor Green
Write-Host ""
Write-Host "  Settings take effect after the DoSvc service restarts or at next boot." -ForegroundColor Cyan
Write-Host "  To undo: run this script with -Remove" -ForegroundColor Cyan
Write-Host ""
