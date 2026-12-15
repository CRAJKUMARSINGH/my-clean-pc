<#
.SYNOPSIS
    PC-Copy Install - installs everything in pc-copy-manifest.json on THIS PC via winget.

.DESCRIPTION
    Run this on the TARGET desktop. Reads the manifest produced by
    Export-PC-Copy.ps1 on the reference PC and runs winget install for each
    package. Already-installed packages are skipped. Safe to re-run.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File Install-PC-Copy.ps1
    powershell -ExecutionPolicy Bypass -File Install-PC-Copy.ps1 -Category AiTools -DryRun
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [string]$ManifestPath = '',
    [ValidateSet('All','Browsers','PowerShell','AiTools','DevTools')]
    [string]$Category = 'All',
    [switch]$DryRun,
    [switch]$IncludeScope,  # also install "(User)" scoped packages machine-wide where possible
    [switch]$SkipBrowserConfig,
    [switch]$ConfigOnly      # restore browser config only, skip winget installs
)

$ErrorActionPreference = 'Continue'
if (-not $ManifestPath) { $ManifestPath = Join-Path $PSScriptRoot 'pc-copy-manifest.json' }
$logDir  = Join-Path $env:LOCALAPPDATA 'MyCleanPC\pc-copy'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$logFile = Join-Path $logDir ("install-{0}.log" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))

function Write-Log([string]$msg) {
    $line = "[{0}] {1}" -f (Get-Date -Format 'HH:mm:ss'), $msg
    Write-Host $line
    Add-Content -Path $logFile -Value $line
}

function Test-WingetInstalled([string]$wingetId) {
    # returns $true if winget already sees this package installed
    $out = winget list --id $wingetId -e --accept-source-agreements 2>$null
    return ($LASTEXITCODE -eq 0 -and $out -match [regex]::Escape($wingetId))
}

# ---------- Prereqs ----------
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Log "winget not found. Attempting App Installer bootstrap..."
    try {
        Start-Process 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1' -ErrorAction Stop
        Write-Log "Opened Microsoft Store - install 'App Installer' manually, then re-run this script."
        exit 2
    } catch {
        Write-Log "Cannot bootstrap winget automatically. Install App Installer from the Store, then re-run."
        exit 2
    }
}
Write-Log "winget $((winget --version) -join '') detected"

if (-not (Test-Path $ManifestPath)) {
    Write-Log "Manifest not found: $ManifestPath"
    Write-Log "Run Export-PC-Copy.ps1 on the reference PC first, then copy pc-copy-manifest.json here."
    exit 1
}
$manifest = Get-Content $ManifestPath -Raw | ConvertFrom-Json
Write-Log "Manifest: $ManifestPath (generated $($manifest.generated) on $($manifest.sourceHost))"

# ---------- Build work list ----------
$cats = if ($Category -eq 'All') { $manifest.categories.PSObject.Properties.Name } else { @($Category) }
$items = @()
foreach ($c in $cats) {
    $items += @($manifest.categories.$c | Where-Object { $_.wingetId })
}
# de-dup by wingetId (an app can appear in two categories)
$items = $items | Sort-Object wingetId -Unique

Write-Log "Work list: $($items.Count) package(s) across categories: $($cats -join ', ')"
if ($ConfigOnly) { $items = @(); Write-Log "ConfigOnly mode - skipping winget installs." }

$results = [ordered]@{ Installed = @(); Skipped = @(); Failed = @(); NoId = @() }

foreach ($item in $items) {
    $id   = $item.wingetId
    $name = $item.name
    $scopeArgs = @()
    if ($IncludeScope -and $name -match '\(User\)') { $scopeArgs += '--scope'; $scopeArgs += 'machine' }

    if (Test-WingetInstalled $id) {
        Write-Log "SKIP (already installed): $name [$id]"
        $results.Skipped += $name; continue
    }

    if ($DryRun) {
        Write-Log "DRYRUN would install: $name [$id]"
        continue
    }

    Write-Log "INSTALL: $name [$id]"
    $argList = @('install','--id',$id,'-e','--silent','--disable-interactivity',
                 '--accept-package-agreements','--accept-source-agreements') + $scopeArgs
    & winget @argList 2>&1 | ForEach-Object { Write-Log "  winget: $_" }

    if ($LASTEXITCODE -eq 0) {
        $results.Installed += $name
        Write-Log "OK: $name"
    } else {
        $results.Failed += $name
        Write-Log "FAIL ($LASTEXITCODE): $name"
    }
    Start-Sleep -Seconds 2   # be gentle on the winget source
}

# ---------- Browser configuration restore ----------
# Target-side roots mirror Export-PC-Copy.ps1. Only whitelisted files exist inside
# browser-config.zip (no passwords, cookies, bookmarks, history, or token stores).
$BrowserTargetRoots = @{
    'Chrome'  = (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data')
    'Edge'    = (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data')
    'Brave'   = (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data')
    'Vivaldi' = (Join-Path $env:LOCALAPPDATA 'Vivaldi\User Data')
    'Opera'   = (Join-Path $env:APPDATA 'Opera Software\Opera Stable')
    'Yandex'  = (Join-Path $env:LOCALAPPDATA 'Yandex\YandexBrowser\User Data')
    'Firefox' = (Join-Path $env:APPDATA 'Mozilla\Firefox')
}

function Restore-BrowserConfig {
    param([string]$ZipPath, [bool]$WhatIfOnly)
    if (-not (Test-Path $ZipPath)) {
        Write-Log "No browser-config.zip found - skipping config restore."
        return @{ Restored = 0; SkippedBrowsers = @() }
    }
    $extract = Join-Path $env:TEMP ("PCCopyBrowserConfig-In-" + [guid]::NewGuid().ToString('N'))
    Expand-Archive -Path $ZipPath -DestinationPath $extract -Force

    $restored = 0; $skipped = @()
    foreach ($browserDir in (Get-ChildItem $extract -Directory)) {
        $key = $browserDir.Name
        if (-not $BrowserTargetRoots.ContainsKey($key)) { continue }
        $target = $BrowserTargetRoots[$key]
        if (-not (Test-Path $target)) {
            Write-Log "  $key : target profile path not found ($target) - browser not installed? skipping"
            $skipped += $key; continue
        }
        $files = Get-ChildItem $browserDir.FullName -Recurse -File
        foreach ($f in $files) {
            $rel = $f.FullName.Substring($browserDir.FullName.Length).TrimStart('\')
            $dest = Join-Path $target $rel
            if ($WhatIfOnly) { Write-Log "  DRYRUN $key : would write $rel"; continue }
            New-Item -ItemType Directory -Force -Path (Split-Path $dest) | Out-Null
            if (Test-Path $dest) {
                Copy-Item $dest ($dest + '.pccopy-bak') -Force   # backup before overwrite
            }
            Copy-Item $f.FullName $dest -Force
            $restored++
        }
        $verb = if ($WhatIfOnly) { 'would restore' } else { 'restored' }
        Write-Log "  $key : $verb $(@($files).Count) file(s) -> $target"
    }
    Remove-Item $extract -Recurse -Force -ErrorAction SilentlyContinue
    return @{ Restored = $restored; SkippedBrowsers = $skipped }
}

# ---------- Browser configuration restore ----------
if (-not $SkipBrowserConfig) {
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isAdmin) {
        Write-Log "WARNING: running elevated - profile paths resolve to the ADMIN account, not the desktop user. Re-run unelevated for correct per-user restore."
    }
    Write-Log "`nRestoring browser configuration..."
    $zipPath = Join-Path (Split-Path $ManifestPath -Parent) 'browser-config.zip'
    $cfgResult = Restore-BrowserConfig -ZipPath $zipPath -WhatIfOnly ([bool]$DryRun)
} else {
    $cfgResult = @{ Restored = 0; SkippedBrowsers = @() }
}

# ---------- Summary ----------
Write-Log "`n===== PC-COPY SUMMARY ====="
Write-Log ("Installed : {0}" -f $results.Installed.Count)
Write-Log ("Skipped   : {0}" -f $results.Skipped.Count)
Write-Log ("Failed    : {0}" -f $results.Failed.Count)
if ($results.Failed.Count) { $results.Failed | ForEach-Object { Write-Log "  failed: $_" } }
if (-not $SkipBrowserConfig) {
    Write-Log ("Browser config files restored : {0}" -f $cfgResult.Restored)
    if ($cfgResult.SkippedBrowsers.Count) { Write-Log ("Browsers skipped (not installed): {0}" -f ($cfgResult.SkippedBrowsers -join ', ')) }
}
Write-Log "Full log: $logFile"
exit ($(if ($results.Failed.Count) { 1 } else { 0 }))
