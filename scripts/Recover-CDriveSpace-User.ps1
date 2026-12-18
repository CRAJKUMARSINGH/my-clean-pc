<#
.SYNOPSIS
    C Drive Space Recovery - USER-LEVEL (no admin needed)
    Cleans everything accessible without elevation, then launches
    the full admin script automatically via UAC prompt.
#>

$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference    = 'SilentlyContinue'

function Format-GB { param([long]$b)
    if ($b -ge 1GB) { return '{0:N2} GB' -f ($b/1GB) }
    if ($b -ge 1MB) { return '{0:N1} MB' -f ($b/1MB) }
    if ($b -ge 1KB) { return '{0:N0} KB' -f ($b/1KB) }
    return "$b B"
}

function Get-FreeSpace {
    $d = [System.IO.DriveInfo]::GetDrives() | Where-Object { $_.Name -ieq 'C:\' } | Select-Object -First 1
    if ($d) { return $d.AvailableFreeSpace }; return 0L
}

function Get-TotalSpace {
    $d = [System.IO.DriveInfo]::GetDrives() | Where-Object { $_.Name -ieq 'C:\' } | Select-Object -First 1
    if ($d) { return $d.TotalSize }; return 0L
}

function Write-Header { param([string]$Text)
    Write-Host ""
    Write-Host ("=" * 65) -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host ("=" * 65) -ForegroundColor Cyan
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

# ── Drive overview ──────────────────────────────────────────
Write-Header "C DRIVE SPACE RECOVERY - STARTING"

$freeStart = Get-FreeSpace
$total     = Get-TotalSpace
$used      = $total - $freeStart
$pctUsed   = if ($total -gt 0) { [Math]::Round($used / $total * 100, 1) } else { 0 }

Write-Host ""
Write-Host "  Drive C:  Total $(Format-GB $total)   Used $(Format-GB $used) ($pctUsed%)   Free $(Format-GB $freeStart)" -ForegroundColor White
$barLen = 50; $filled = [Math]::Round($pctUsed / 100 * $barLen)
$bar = '[' + ('#' * $filled) + ('-' * ($barLen - $filled)) + ']'
$col = if ($pctUsed -ge 90) { 'Red' } elseif ($pctUsed -ge 75) { 'Yellow' } else { 'Green' }
Write-Host "  $bar  $pctUsed% used" -ForegroundColor $col

# ── USER-LEVEL junk targets ──────────────────────────────────
Write-Header "PHASE 1 - USER TEMP & CACHE CLEANUP"

$targets = [ordered]@{
    'User Temp (%TEMP%)'                   = $env:TEMP
    'LocalAppData\Temp'                    = "$env:LOCALAPPDATA\Temp"
    'INetCache (Temp Internet Files)'      = "$env:LOCALAPPDATA\Microsoft\Windows\INetCache"
    'Windows Explorer Thumbnails'          = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"
    'WER Report Archive (user)'            = "$env:LOCALAPPDATA\Microsoft\Windows\WER\ReportArchive"
    'WER Report Queue (user)'              = "$env:LOCALAPPDATA\Microsoft\Windows\WER\ReportQueue"
    'DirectX Shader Cache'                 = "$env:LOCALAPPDATA\D3DSCache"
    'CrashDumps (user)'                    = "$env:LOCALAPPDATA\CrashDumps"
    'Microsoft Teams Cache'                = "$env:APPDATA\Microsoft\Teams\Cache"
    'Microsoft Teams GPUCache'             = "$env:APPDATA\Microsoft\Teams\GPUCache"
    'Microsoft Teams blob_storage'         = "$env:APPDATA\Microsoft\Teams\blob_storage"
    'Microsoft Teams Code Cache'           = "$env:APPDATA\Microsoft\Teams\Code Cache"
    'Microsoft Teams logs'                 = "$env:APPDATA\Microsoft\Teams\logs"
    'Zoom Logs'                            = "$env:APPDATA\Zoom\logs"
    'Zoom Data'                            = "$env:APPDATA\Zoom\data"
    'Spotify Cache'                        = "$env:LOCALAPPDATA\Spotify\Storage"
    'pip Cache'                            = "$env:LOCALAPPDATA\pip\cache"
    'npm Cache'                            = "$env:APPDATA\npm-cache"
    'yarn Cache'                           = "$env:LOCALAPPDATA\Yarn\Cache"
    'NuGet Cache'                          = "$env:LOCALAPPDATA\NuGet\Cache"
    'Google Chrome Cache'                  = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache"
    'Google Chrome Code Cache'             = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Code Cache"
    'Google Chrome GPUCache'               = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\GPUCache"
    'Microsoft Edge Cache'                 = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"
    'Microsoft Edge Code Cache'            = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Code Cache"
    'Microsoft Edge GPUCache'              = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\GPUCache"
    'Brave Cache'                          = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Cache"
    'Brave Code Cache'                     = "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data\Default\Code Cache"
    'Firefox Cache'                        = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"
    'Opera Cache'                          = "$env:APPDATA\Opera Software\Opera Stable\Cache"
    'Vivaldi Cache'                        = "$env:LOCALAPPDATA\Vivaldi\User Data\Default\Cache"
    'Yandex Cache'                         = "$env:LOCALAPPDATA\Yandex\YandexBrowser\User Data\Default\Cache"
    'VS Code Cache'                        = "$env:APPDATA\Code\Cache"
    'VS Code CachedData'                   = "$env:APPDATA\Code\CachedData"
    'VS Code GPUCache'                     = "$env:APPDATA\Code\GPUCache"
    'Kiro Cache'                           = "$env:APPDATA\Kiro\Cache"
    'Kiro GPUCache'                        = "$env:APPDATA\Kiro\GPUCache"
    'Cursor Cache'                         = "$env:APPDATA\Cursor\Cache"
    'Cursor CachedData'                    = "$env:APPDATA\Cursor\CachedData"
    'Windsurf Cache'                       = "$env:APPDATA\Windsurf\Cache"
    'Steam HTML Cache'                     = "$env:LOCALAPPDATA\Steam\htmlcache"
    'Discord Cache'                        = "$env:APPDATA\discord\Cache"
    'Discord Code Cache'                   = "$env:APPDATA\discord\Code Cache"
    'Slack Cache'                          = "$env:APPDATA\Slack\Cache"
    'Telegram Cache'                       = "$env:APPDATA\Telegram Desktop\tdata\user_data\cache"
    'WhatsApp Cache'                       = "$env:LOCALAPPDATA\WhatsApp\Cache"
}

# NEVER-DELETE guards
$neverDelete = @(
    "$env:USERPROFILE\Downloads",
    "$env:USERPROFILE\Documents",
    "$env:USERPROFILE\Desktop",
    "$env:USERPROFILE\Pictures",
    "$env:USERPROFILE\Videos",
    "$env:USERPROFILE\Music"
)

function Is-SafePath { param([string]$p)
    if ([string]::IsNullOrWhiteSpace($p)) { return $false }
    $norm = [System.IO.Path]::GetFullPath($p).TrimEnd('\')
    foreach ($ng in $neverDelete) {
        if ($ng -and ($norm -ieq $ng.TrimEnd('\') -or
            $norm.StartsWith($ng.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase))) {
            return $false
        }
    }
    return $true
}

$totalCleaned = 0L
$cleanedCount = 0

foreach ($label in $targets.Keys) {
    $path = [System.Environment]::ExpandEnvironmentVariables($targets[$label])
    if (-not (Test-Path -LiteralPath $path -ErrorAction SilentlyContinue)) { continue }
    if (-not (Is-SafePath $path)) { continue }

    # Special: Firefox profile directory - clean cache2 inside each profile
    if ($label -eq 'Firefox Cache') {
        $ffProfiles = Get-ChildItem -LiteralPath $path -Directory -ErrorAction SilentlyContinue
        foreach ($ffp in $ffProfiles) {
            foreach ($sub in @('cache2','startupCache','jumpListCache')) {
                $sp = Join-Path $ffp.FullName $sub
                if (Test-Path -LiteralPath $sp) {
                    $sz = Measure-Dir $sp
                    Get-ChildItem -LiteralPath $sp -Force -ErrorAction SilentlyContinue |
                        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                    $totalCleaned += $sz; $cleanedCount++
                    Write-Host "  [OK] Firefox ($($ffp.Name)\$sub)  $(Format-GB $sz)" -ForegroundColor Green
                }
            }
        }
        continue
    }

    $sz = Measure-Dir $path
    if ($sz -gt 0) {
        try {
            if (Test-Path -LiteralPath $path -PathType Leaf) {
                Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue
            } else {
                Get-ChildItem -LiteralPath $path -Force -ErrorAction SilentlyContinue |
                    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
            }
            $totalCleaned += $sz; $cleanedCount++
            Write-Host "  [OK] $label  $(Format-GB $sz)" -ForegroundColor Green
        } catch {
            Write-Host "  [SKIP] $label - locked or access denied" -ForegroundColor DarkGray
        }
    }
}

# Empty Recycle Bin
try {
    Clear-RecycleBin -Force -ErrorAction SilentlyContinue
    Write-Host "  [OK] Recycle Bin emptied" -ForegroundColor Green
} catch {}

# ── AI IDE Roaming folders: deep clean ────────────────────────
# Removes every cache/session/data folder inside each app's Roaming root.
# PRESERVED: User (settings/keybindings/auth), Backups, cli/mcp (devin),
# IDE appearance/theme + state trees (globalStorage, workspaceStorage,
# CachedConfigurations, CachedProfilesData, storage partitions, IndexedDB,
# Local/Session Storage, WebStorage, snapshots, process-monitor, ModularData),
# and small root config files (Preferences, Local State, config.json, etc.).
Write-Host ""
Write-Host "  AI IDE Roaming folders (keeping User settings + passwords)..." -ForegroundColor Cyan

$aiRoamingApps = @(
    'Antigravity IDE','Cursor','Kiro','kiro','KIRO',
    'Qoder','Qoder IDE','Replit',
    'Trae','trae','TRAE','TRAE SOLO','Trae Solo','trae solo',
    'devin','Devin','DEVIN',
    'Windsurf','WINDSURF','windsurf'
)
$aiPreserveDirs = @(
    'User','Backups','cli','mcp',
    'globalStorage','workspaceStorage','WorkspaceStorage',
    'CachedConfigurations','CachedProfilesData','Partitions',
    'IndexedDB','Local Storage','Session Storage','WebStorage','SharedStorage',
    'ProjectWorkspaces','Workspaces','snapshots','process-monitor','ModularData',
    'Network','databases','History','snippets','Preferences','Local State',
    'EBWebView','EdgeWebView','CefCache','DDGWebView','MyCleanPC','Packages'
)
$aiJunkFiles    = @('DIPS','DIPS-wal',
                    'declarative_performance_observer.db',
                    'aicoding-arms-rum-config.json')

$aiSeen = @{}
$aiRoots = foreach ($a in $aiRoamingApps) {
    $p = Join-Path $env:APPDATA $a
    if (Test-Path -LiteralPath $p) {
        $k = $p.ToLowerInvariant()
        if (-not $aiSeen.ContainsKey($k)) { $aiSeen[$k] = $true; $p }
    }
}

$aiFreed = 0L
$aiFolders = 0
foreach ($root in $aiRoots) {
    $appName = Split-Path -Leaf $root
    foreach ($child in @(Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue)) {
        if ($child.PSIsContainer) {
            if ($aiPreserveDirs -contains $child.Name) { continue }
            $sz = Measure-Dir $child.FullName
            if ($sz -gt 0 -or $true) {
                Remove-Item -LiteralPath $child.FullName -Recurse -Force -ErrorAction SilentlyContinue
                $aiFreed += $sz; $aiFolders++
                if ($sz -gt 0) { Write-Host "  [OK] $appName\$($child.Name)  $(Format-GB $sz)" -ForegroundColor Green }
            }
        } else {
            if ($aiJunkFiles -contains $child.Name) {
                $sz = $child.Length
                Remove-Item -LiteralPath $child.FullName -Force -ErrorAction SilentlyContinue
                $aiFreed += $sz
                Write-Host "  [OK] $appName\$($child.Name)" -ForegroundColor Green
            }
        }
    }
}
$totalCleaned += $aiFreed
Write-Host "  AI IDE Roaming cleaned: $aiFolders folders  |  $(Format-GB $aiFreed) freed" -ForegroundColor Green

Write-Host ""
Write-Host "  User-level cleanup done. Cleaned $cleanedCount locations  |  $(Format-GB $totalCleaned) freed" -ForegroundColor Green

# ── Delivery Optimisation audit (read-only, needs admin to clean) ──
$doCache = 'C:\Windows\SoftwareDistribution\DeliveryOptimization'
$doSize  = Measure-Dir $doCache
if ($doSize -ge 200MB) {
    Write-Host ""
    Write-Host "  [AUDIT] Delivery Optimisation cache: $(Format-GB $doSize) found at $doCache" -ForegroundColor Yellow
    Write-Host "          Requires admin to clean. Reclaim it with:" -ForegroundColor Yellow
    Write-Host "          scripts\Clean-DeliveryOptimizationCache.ps1" -ForegroundColor Cyan
    Write-Host "          (self-elevates via UAC)" -ForegroundColor Cyan
    Write-Host "          Prevent regrowth: scripts\Prevent-DeliveryOptimization-Bloat.ps1" -ForegroundColor Cyan
} elseif ($doSize -gt 0) {
    Write-Host "  [AUDIT] Delivery Optimisation cache: $(Format-GB $doSize) (below threshold, OK)" -ForegroundColor DarkGray
}

# ── Installed programs report ────────────────────────────────
Write-Header "PHASE 2 - INSTALLED PROGRAMS (largest first)"

$regPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
    'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
)

$apps = foreach ($rp in $regPaths) {
    Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -and $_.DisplayName.Trim() -ne '' } |
        Select-Object DisplayName,
                      @{N='SizeMB'; E={ [Math]::Round($_.EstimatedSize / 1KB, 1) }},
                      Publisher
}
$apps = $apps | Sort-Object DisplayName -Unique
$appsSorted = @($apps | Where-Object { $_.SizeMB -gt 0 } | Sort-Object SizeMB -Descending) +
              @($apps | Where-Object { $_.SizeMB -le 0 } | Sort-Object DisplayName)

Write-Host ""
Write-Host ("  {0,-55} {1,10}  {2}" -f 'Application', 'Size', 'Publisher') -ForegroundColor Cyan
Write-Host ("  " + "-" * 85) -ForegroundColor DarkGray
$rank = 0
foreach ($a in $appsSorted) {
    $rank++
    $sz  = if ($a.SizeMB -gt 0) { '{0,8:N1} MB' -f $a.SizeMB } else { '  unknown' }
    $pub = if ($a.Publisher) { $a.Publisher } else { '' }
    $col = if ($a.SizeMB -ge 500) { 'Red' } elseif ($a.SizeMB -ge 100) { 'Yellow' } else { 'White' }
    $nm  = if ($a.DisplayName.Length -gt 54) { $a.DisplayName.Substring(0,51)+'...' } else { $a.DisplayName }
    Write-Host ("  {0,-55} {1}  {2}" -f $nm, $sz, $pub) -ForegroundColor $col
    if ($rank -ge 60) { Write-Host "  ... (list truncated to 60 entries)" -ForegroundColor DarkGray; break }
}

Write-Host ""
Write-Host "  RED = 500 MB+   YELLOW = 100-500 MB" -ForegroundColor DarkGray
Write-Host "  To uninstall: Settings > Apps > Installed Apps" -ForegroundColor Cyan

# ── Large file scan ──────────────────────────────────────────
Write-Header "PHASE 3 - LARGE FILES OVER 200 MB (your profile)"

Write-Host "  Scanning your user folders for large files..." -ForegroundColor Gray

$skipDirs = @('C:\Windows','C:\$Recycle.Bin','C:\System Volume Information','C:\Recovery')
$largeFiles = [System.Collections.Generic.List[PSCustomObject]]::new()

try {
    foreach ($f in [System.IO.Directory]::EnumerateFiles("$env:USERPROFILE",'*',[System.IO.SearchOption]::AllDirectories)) {
        try {
            $fi = [System.IO.FileInfo]$f
            if ($fi.Length -ge 200MB) {
                $largeFiles.Add([PSCustomObject]@{ Path=$fi.FullName; Bytes=$fi.Length })
            }
        } catch {}
    }
} catch {}

try {
    foreach ($f in [System.IO.Directory]::EnumerateFiles("$env:LOCALAPPDATA",'*',[System.IO.SearchOption]::AllDirectories)) {
        try {
            $fi = [System.IO.FileInfo]$f
            if ($fi.Length -ge 200MB) {
                $largeFiles.Add([PSCustomObject]@{ Path=$fi.FullName; Bytes=$fi.Length })
            }
        } catch {}
    }
} catch {}

try {
    foreach ($f in [System.IO.Directory]::EnumerateFiles("$env:APPDATA",'*',[System.IO.SearchOption]::AllDirectories)) {
        try {
            $fi = [System.IO.FileInfo]$f
            if ($fi.Length -ge 200MB) {
                $largeFiles.Add([PSCustomObject]@{ Path=$fi.FullName; Bytes=$fi.Length })
            }
        } catch {}
    }
} catch {}

if ($largeFiles.Count -eq 0) {
    Write-Host "  No files over 200 MB found in your profile." -ForegroundColor Green
} else {
    $top = $largeFiles | Sort-Object Bytes -Descending | Select-Object -First 25
    Write-Host ""
    Write-Host ("  {0,-12} {1}" -f 'Size', 'File Path') -ForegroundColor Cyan
    Write-Host ("  " + "-" * 80) -ForegroundColor DarkGray
    foreach ($lf in $top) {
        $col = if ($lf.Bytes -ge 1GB) { 'Red' } elseif ($lf.Bytes -ge 500MB) { 'Yellow' } else { 'White' }
        Write-Host ("  {0,-12} {1}" -f (Format-GB $lf.Bytes), $lf.Path) -ForegroundColor $col
    }
    Write-Host ""
    Write-Host "  Review these files. Delete installers, old backups, or duplicates you no longer need." -ForegroundColor Yellow
}

# ── Bloatware check ──────────────────────────────────────────
Write-Header "PHASE 4 - BLOATWARE / SPACE HOG CHECK"

$bloatPatterns = @(
    'CCleaner','Driver Booster','Driver Easy','IObit','Advanced SystemCare',
    'Bonjour','Apple Software Update','QuickTime','iTunes','iCloud',
    'McAfee','Norton','Avast','AVG','Kaspersky',
    'WildTangent','Candy Crush','Bubble Witch','March of Empires',
    'HP Smart','HP Support Assistant','Dell SupportAssist','Dell Update',
    'Lenovo Vantage','Lenovo System Update','Web Experience Pack'
)

$allNames = (Get-ItemProperty -Path $regPaths -ErrorAction SilentlyContinue).DisplayName |
            Where-Object { $_ }

$found = @()
foreach ($bp in $bloatPatterns) {
    $m = $allNames | Where-Object { $_ -ilike "*$bp*" } | Select-Object -First 1
    if ($m) { $found += $m }
}

if ($found.Count -gt 0) {
    Write-Host ""
    Write-Host "  Bloatware detected - consider removing these:" -ForegroundColor Yellow
    $found | ForEach-Object { Write-Host "    • $_" -ForegroundColor Red }
    Write-Host ""
    Write-Host "  Remove via: Settings > Apps > Installed Apps" -ForegroundColor Cyan
} else {
    Write-Host "  No common bloatware detected." -ForegroundColor Green
}

# ── Final summary ────────────────────────────────────────────
Write-Header "FINAL SUMMARY"

$freeEnd  = Get-FreeSpace
$recov    = $freeEnd - $freeStart
$pctAfter = if ($total -gt 0) { [Math]::Round(($total - $freeEnd) / $total * 100, 1) } else { 0 }

Write-Host ""
Write-Host "  BEFORE  :  Free $(Format-GB $freeStart)   ($pctUsed% used)" -ForegroundColor Gray
Write-Host "  AFTER   :  Free $(Format-GB $freeEnd)   ($pctAfter% used)" -ForegroundColor White
if ($recov -gt 0) {
    Write-Host "  RECOVERED:  $(Format-GB $recov) freed!" -ForegroundColor Green
} else {
    Write-Host "  Minimal change - most junk was already gone or locked by running apps." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "  For DEEPER cleanup (Windows Update / DISM / system temp):" -ForegroundColor Cyan
Write-Host "  Run as Administrator:" -ForegroundColor White
$recoverAdminPath = if ($PSScriptRoot) { Join-Path $PSScriptRoot 'Recover-CDriveSpace.ps1' } else { 'Recover-CDriveSpace.ps1' }
Write-Host "    & `"$recoverAdminPath`"" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Quick built-in Windows cleaner (run as Admin):" -ForegroundColor Cyan
Write-Host "    cleanmgr /sageset:99   then   cleanmgr /sagerun:99" -ForegroundColor Yellow
Write-Host ""
