#Requires -RunAsAdministrator
<#
.SYNOPSIS
    C Drive Space Recovery Tool
    Finds and removes what is eating your C drive - unwanted installations,
    Windows junk, temp files, update leftovers, and large forgotten files.

.HOW TO RUN
    Right-click PowerShell → Run as Administrator, then:
        Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
        powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Recover-CDriveSpace.ps1

    Flags:
        -AutoCleanJunk      Clean junk/temp automatically (no prompt for junk phase)
        -SkipUninstallMenu  Skip the interactive uninstall list
        -SkipLargeFiles     Skip the large-file scanner
#>

param(
    [switch]$AutoCleanJunk,
    [switch]$SkipUninstallMenu,
    [switch]$SkipLargeFiles
)

$ErrorActionPreference = 'SilentlyContinue'
$ProgressPreference    = 'SilentlyContinue'

# ─────────────────────────────────────────────────────────────
# HELPERS
# ─────────────────────────────────────────────────────────────

function Format-GB { param([long]$b)
    if ($b -ge 1GB) { return '{0:N2} GB' -f ($b/1GB) }
    if ($b -ge 1MB) { return '{0:N1} MB' -f ($b/1MB) }
    if ($b -ge 1KB) { return '{0:N0} KB' -f ($b/1KB) }
    return "$b B"
}

function Get-FreeSpace {
    $d = [System.IO.DriveInfo]::GetDrives() | Where-Object { $_.Name -ieq 'C:\' } | Select-Object -First 1
    if ($d) { return $d.AvailableFreeSpace }
    return 0L
}

function Get-TotalSpace {
    $d = [System.IO.DriveInfo]::GetDrives() | Where-Object { $_.Name -ieq 'C:\' } | Select-Object -First 1
    if ($d) { return $d.TotalSize }
    return 0L
}

function Write-Header { param([string]$Text)
    Write-Host ""
    Write-Host ("=" * 65) -ForegroundColor Cyan
    Write-Host "  $Text" -ForegroundColor Cyan
    Write-Host ("=" * 65) -ForegroundColor Cyan
}

function Write-Step { param([string]$Text)
    Write-Host ""
    Write-Host "▶  $Text" -ForegroundColor Yellow
}

# ─────────────────────────────────────────────────────────────
# SECTION 0 - DRIVE OVERVIEW
# ─────────────────────────────────────────────────────────────

Write-Header "C DRIVE SPACE RECOVERY TOOL"

$freeStart = Get-FreeSpace
$total     = Get-TotalSpace
$used      = $total - $freeStart
$pctUsed   = if ($total -gt 0) { [Math]::Round($used / $total * 100, 1) } else { 0 }

Write-Host ""
Write-Host "  Drive C:  Total $(Format-GB $total)   Used $(Format-GB $used) ($pctUsed%)   Free $(Format-GB $freeStart)" -ForegroundColor White

# Simple ASCII bar
$barLen = 50
$filled = [Math]::Round($pctUsed / 100 * $barLen)
$bar    = '[' + ('#' * $filled) + ('-' * ($barLen - $filled)) + ']'
$color  = if ($pctUsed -ge 90) { 'Red' } elseif ($pctUsed -ge 75) { 'Yellow' } else { 'Green' }
Write-Host "  $bar  $pctUsed% used" -ForegroundColor $color

# ─────────────────────────────────────────────────────────────
# SECTION 1 - JUNK / TEMP FILE CLEANUP
# ─────────────────────────────────────────────────────────────

Write-Header "PHASE 1 - JUNK & TEMP FILE CLEANUP"

$junkTargets = [ordered]@{

    # Windows temp folders
    'User Temp (%TEMP%)'                     = $env:TEMP
    'LocalAppData Temp'                      = "$env:LOCALAPPDATA\Temp"
    'Windows Temp (C:\Windows\Temp)'         = 'C:\Windows\Temp'

    # Windows Update & Delivery Optimisation
    'Windows Update Download Cache'          = 'C:\Windows\SoftwareDistribution\Download'
    'Delivery Optimisation Cache'            = 'C:\Windows\SoftwareDistribution\DeliveryOptimization'

    # Windows Prefetch (safe - Windows rebuilds it)
    'Windows Prefetch'                       = 'C:\Windows\Prefetch'

    # IE / Edge legacy / Windows Explorer caches
    'INetCache (Temporary Internet Files)'   = "$env:LOCALAPPDATA\Microsoft\Windows\INetCache"
    'Windows Explorer Thumbnail Cache'       = "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"

    # Windows Error Reporting dumps
    'Windows Error Reporting (user)'         = "$env:LOCALAPPDATA\Microsoft\Windows\WER\ReportArchive"
    'Windows Error Reporting (queue)'        = "$env:LOCALAPPDATA\Microsoft\Windows\WER\ReportQueue"
    'Windows Error Reporting (system)'       = 'C:\ProgramData\Microsoft\Windows\WER\ReportArchive'

    # Windows Installer patch cache (old patches only - does NOT break installed software)
    'Windows Installer Patch Cache'          = 'C:\Windows\Installer\$PatchCache$'

    # Font / icon caches
    'Icon Cache DB'                          = "$env:LOCALAPPDATA\IconCache.db"

    # Teams / old Office temp
    'Microsoft Teams Cache'                  = "$env:APPDATA\Microsoft\Teams\Cache"
    'Microsoft Teams GPU Cache'              = "$env:APPDATA\Microsoft\Teams\GPUCache"
    'Microsoft Teams blob_storage'           = "$env:APPDATA\Microsoft\Teams\blob_storage"
    'Microsoft Teams Code Cache'             = "$env:APPDATA\Microsoft\Teams\Code Cache"

    # Zoom residuals
    'Zoom Logs'                              = "$env:APPDATA\Zoom\logs"
    'Zoom Data'                              = "$env:APPDATA\Zoom\data"

    # pip / npm / yarn / nuget caches (safe to clear)
    'pip Cache'                              = "$env:LOCALAPPDATA\pip\cache"
    'npm Cache'                              = "$env:APPDATA\npm-cache"
    'yarn Cache'                             = "$env:LOCALAPPDATA\Yarn\Cache"
    'NuGet Cache'                            = "$env:LOCALAPPDATA\NuGet\Cache"

    # Spotify cache
    'Spotify Cache'                          = "$env:LOCALAPPDATA\Spotify\Storage"

    # Steam download cache (shader/depotcache - not game files)
    'Steam Depot Cache'                      = 'C:\Program Files (x86)\Steam\depotcache'
    'Steam Shader Cache'                     = "$env:LOCALAPPDATA\Steam\htmlcache"

    # Thumbnail & system caches
    'DirectX Shader Cache'                   = "$env:LOCALAPPDATA\D3DSCache"
    'CrashDumps'                             = "$env:LOCALAPPDATA\CrashDumps"
    'Windows Crash Dumps'                    = 'C:\Windows\Minidump'
    'User Crash Dumps'                       = "$env:USERPROFILE\AppData\Local\Temp\*.dmp"
}

# NEVER-DELETE safety guards (always enforced)
$neverDelete = @(
    $env:USERPROFILE + '\Downloads',
    $env:SystemRoot + '\System32',
    $env:SystemRoot + '\SysWOW64',
    $env:ProgramFiles,
    ${env:ProgramFiles(x86)},
    $env:USERPROFILE + '\Documents',
    $env:USERPROFILE + '\Desktop'
)

function Is-SafePath { param([string]$p)
    if ([string]::IsNullOrWhiteSpace($p)) { return $false }
    $norm = [System.IO.Path]::GetFullPath($p).TrimEnd('\')
    foreach ($ng in $neverDelete) {
        if ($ng -and ($norm -ieq $ng.TrimEnd('\') -or $norm.StartsWith($ng.TrimEnd('\') + '\', [System.StringComparison]::OrdinalIgnoreCase))) {
            return $false
        }
    }
    return $true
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

# Scan sizes first
Write-Step "Scanning junk targets..."

$junkReport = @()
foreach ($label in $junkTargets.Keys) {
    $path = $junkTargets[$label]
    $expand = [System.Environment]::ExpandEnvironmentVariables($path)
    if (-not (Test-Path -LiteralPath $expand -ErrorAction SilentlyContinue)) { continue }
    if (-not (Is-SafePath $expand)) { continue }
    $sz = Measure-Dir $expand
    if ($sz -eq 0) {
        # Could be a file (like IconCache.db)
        try { $sz = ([System.IO.FileInfo]$expand).Length } catch { $sz = 0 }
    }
    if ($sz -gt 0) {
        $junkReport += [PSCustomObject]@{ Label=$label; Path=$expand; Bytes=$sz }
    }
}

$junkTotal = ($junkReport | Measure-Object Bytes -Sum).Sum
if (-not $junkTotal) { $junkTotal = 0L }

if ($junkReport.Count -eq 0) {
    Write-Host "  No measurable junk found - already clean!" -ForegroundColor Green
} else {
    Write-Host ""
    Write-Host "  Junk found:" -ForegroundColor White
    $junkReport | Sort-Object Bytes -Descending | Format-Table `
        @{L='Size';     E={Format-GB $_.Bytes};  W=10; A='Right'},
        @{L='Category'; E={$_.Label};             W=50} `
        -AutoSize
    Write-Host "  TOTAL JUNK: $(Format-GB $junkTotal)" -ForegroundColor Red

    $doClean = $AutoCleanJunk
    if (-not $AutoCleanJunk) {
        $ans = Read-Host "`n  Clean ALL junk now? (Y/N)"
        $doClean = ($ans -imatch '^y')
    }

    if ($doClean) {
        Write-Step "Cleaning junk files..."
        $cleaned = 0L
        foreach ($item in $junkReport) {
            $p = $item.Path
            if (-not (Is-SafePath $p)) { continue }
            try {
                if (Test-Path -LiteralPath $p -PathType Leaf) {
                    Remove-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
                } else {
                    # Delete contents, keep folder
                    Get-ChildItem -LiteralPath $p -Force -ErrorAction SilentlyContinue |
                        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                }
                $cleaned += $item.Bytes
                Write-Host "  [OK] $($item.Label)" -ForegroundColor Green
            } catch {
                Write-Host "  [SKIP] $($item.Label) - $($_.Exception.Message)" -ForegroundColor DarkGray
            }
        }

        # Empty Recycle Bin
        try {
            Clear-RecycleBin -Force -ErrorAction SilentlyContinue
            Write-Host "  [OK] Recycle Bin emptied" -ForegroundColor Green
        } catch {}

        Write-Host ""
        Write-Host "  Junk cleaned: $(Format-GB $cleaned)" -ForegroundColor Green
    }
}

# ── AI IDE Roaming folders: deep clean ────────────────────────
# Removes every cache/session/data folder inside each app's Roaming root.
# PRESERVED: User (settings/keybindings/auth), Backups, cli/mcp (devin),
# IDE appearance/theme + state trees (globalStorage, workspaceStorage,
# CachedConfigurations, CachedProfilesData, storage partitions, IndexedDB,
# Local/Session Storage, WebStorage, snapshots, process-monitor, ModularData),
# and small root config files (Preferences, Local State, config.json, etc.).
Write-Step "Scanning AI IDE Roaming folders (Antigravity, Cursor, Kiro, Qoder, Replit, Trae, Devin, Windsurf)..."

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

$aiItems = [System.Collections.Generic.List[PSCustomObject]]::new()
foreach ($root in $aiRoots) {
    $appName = Split-Path -Leaf $root
    foreach ($child in @(Get-ChildItem -LiteralPath $root -Force -ErrorAction SilentlyContinue)) {
        if ($child.PSIsContainer) {
            if ($aiPreserveDirs -contains $child.Name) { continue }
            $sz = Measure-Dir $child.FullName
            $aiItems.Add([PSCustomObject]@{ App=$appName; Name=$child.Name; Path=$child.FullName; Bytes=$sz; IsDir=$true })
        } elseif ($aiJunkFiles -contains $child.Name) {
            $aiItems.Add([PSCustomObject]@{ App=$appName; Name=$child.Name; Path=$child.FullName; Bytes=$child.Length; IsDir=$false })
        }
    }
}

if ($aiItems.Count -eq 0) {
    Write-Host "  AI IDE Roaming folders already clean (or not installed)." -ForegroundColor Green
} else {
    $aiTotal = ($aiItems | Measure-Object Bytes -Sum).Sum
    if (-not $aiTotal) { $aiTotal = 0L }
    Write-Host "  AI IDE Roaming data found: $(Format-GB $aiTotal) across $($aiItems.Count) folders/files" -ForegroundColor White
    $aiItems | Sort-Object Bytes -Descending | Select-Object -First 15 |
        Format-Table @{L='Size';E={Format-GB $_.Bytes};W=10;A='Right'},
                      @{L='App';E={$_.App};W=18},
                      @{L='Item';E={$_.Name};W=30} -AutoSize

    $aiClean = $AutoCleanJunk
    if (-not $AutoCleanJunk) {
        $ans = Read-Host "`n  Clean AI IDE Roaming data now? (Y/N)"
        $aiClean = ($ans -imatch '^y')
    }

    if ($aiClean) {
        $aiFreed = 0L
        foreach ($item in $aiItems) {
            if (-not (Is-SafePath $item.Path)) { continue }
            try {
                if ($item.IsDir) {
                    Remove-Item -LiteralPath $item.Path -Recurse -Force -ErrorAction SilentlyContinue
                } else {
                    Remove-Item -LiteralPath $item.Path -Force -ErrorAction SilentlyContinue
                }
                $aiFreed += $item.Bytes
                Write-Host "  [OK] $($item.App)\$($item.Name)" -ForegroundColor Green
            } catch {
                Write-Host "  [SKIP] $($item.App)\$($item.Name) - locked or access denied" -ForegroundColor DarkGray
            }
        }
        Write-Host "  AI IDE Roaming cleaned: $(Format-GB $aiFreed) freed" -ForegroundColor Green
    }
}

# ─────────────────────────────────────────────────────────────
# SECTION 2 - WINDOWS COMPONENT STORE (WinSxS) CLEANUP
# ─────────────────────────────────────────────────────────────

Write-Header "PHASE 2 - WINDOWS UPDATE & COMPONENT STORE CLEANUP"
Write-Step "Running DISM cleanup (removes old Windows Update components)..."
Write-Host "  This may take 2–5 minutes. Please wait..." -ForegroundColor Gray

$dism1 = & dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase 2>&1
$dism2 = & dism.exe /Online /Cleanup-Image /SPSuperseded 2>&1

if ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq 3010) {
    Write-Host "  [OK] DISM component cleanup complete" -ForegroundColor Green
} else {
    Write-Host "  [INFO] DISM reported: $($dism1 | Select-String 'Error|error' | Select-Object -First 1)" -ForegroundColor Yellow
}

# Delivery Optimisation - dedicated cleaner (cmdlet + service-stop fallback)
Write-Step "Clearing Delivery Optimisation cache..."
$doScript = Join-Path $PSScriptRoot 'Clean-DeliveryOptimizationCache.ps1'
if (Test-Path -LiteralPath $doScript) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $doScript -NoElevate
} else {
    try {
        $deofn = Get-Command 'Delete-DeliveryOptimizationCache' -ErrorAction SilentlyContinue
        if ($deofn) {
            Delete-DeliveryOptimizationCache -Force
            Write-Host "  [OK] Delivery Optimisation cache cleared" -ForegroundColor Green
        }
    } catch {}
}

# Windows Update Download folder
$wuDl = 'C:\Windows\SoftwareDistribution\Download'
if (Test-Path $wuDl) {
    try {
        Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
        Get-ChildItem -LiteralPath $wuDl -Force | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        Start-Service -Name wuauserv -ErrorAction SilentlyContinue
        Write-Host "  [OK] Windows Update download cache cleared" -ForegroundColor Green
    } catch {}
}

# ─────────────────────────────────────────────────────────────
# SECTION 3 - INSTALLED PROGRAMS (sorted by size)
# ─────────────────────────────────────────────────────────────

if (-not $SkipUninstallMenu) {

    Write-Header "PHASE 3 - INSTALLED PROGRAMS (sorted by size)"
    Write-Step "Enumerating installed programs..."

    $regPaths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    $apps = foreach ($rp in $regPaths) {
        Get-ItemProperty -Path $rp -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -and $_.DisplayName.Trim() -ne '' } |
            Select-Object DisplayName,
                          DisplayVersion,
                          Publisher,
                          @{N='SizeMB'; E={ [Math]::Round($_.EstimatedSize / 1KB, 1) }},
                          UninstallString,
                          QuietUninstallString
    }

    # De-duplicate by name
    $apps = $apps | Sort-Object DisplayName -Unique

    # Sort by size descending
    $appsSorted = $apps | Where-Object { $_.SizeMB -gt 0 } | Sort-Object SizeMB -Descending
    $appsNoSize = $apps | Where-Object { $_.SizeMB -le 0 } | Sort-Object DisplayName

    $allApps = @($appsSorted) + @($appsNoSize)

    # Build indexed list
    $indexed = @()
    $i = 1
    foreach ($a in $allApps) {
        $indexed += [PSCustomObject]@{
            Num       = $i
            Name      = $a.DisplayName
            Version   = $a.DisplayVersion
            SizeMB    = $a.SizeMB
            Publisher = $a.Publisher
            Uninstall = if ($a.QuietUninstallString) { $a.QuietUninstallString } else { $a.UninstallString }
        }
        $i++
    }

    Write-Host ""
    Write-Host ("  {0,-4} {1,-50} {2,10}  {3}" -f '#', 'Application', 'Size', 'Publisher') -ForegroundColor Cyan
    Write-Host ("  " + "-" * 80) -ForegroundColor DarkGray
    foreach ($a in $indexed) {
        $sz = if ($a.SizeMB -gt 0) { '{0,8:N1} MB' -f $a.SizeMB } else { '  unknown' }
        $pub = if ($a.Publisher) { $a.Publisher } else { '' }
        $col = if ($a.SizeMB -ge 500) { 'Red' } elseif ($a.SizeMB -ge 100) { 'Yellow' } else { 'White' }
        Write-Host ("  {0,-4} {1,-50} {2}  {3}" -f $a.Num, ($a.Name -replace '.{47}$(.+)','...'), $sz, $pub) -ForegroundColor $col
    }

    Write-Host ""
    Write-Host "  RED = 500 MB+   YELLOW = 100-500 MB   WHITE = under 100 MB" -ForegroundColor DarkGray
    Write-Host ""

    $sel = Read-Host "  Enter numbers to UNINSTALL (comma-separated, e.g. 3,7,12) or ENTER to skip"
    if ($sel -and $sel.Trim() -ne '') {
        $nums = $sel -split '[,\s]+' | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\d+$' }
        foreach ($n in $nums) {
            $app = $indexed | Where-Object { $_.Num -eq [int]$n } | Select-Object -First 1
            if (-not $app) { Write-Host "  [SKIP] No item #$n" -ForegroundColor Gray; continue }
            Write-Host ""
            Write-Host "  Uninstalling: $($app.Name) ..." -ForegroundColor Yellow
            if (-not $app.Uninstall) {
                Write-Host "  [ERROR] No uninstall string found for $($app.Name)" -ForegroundColor Red
                continue
            }
            # Try quiet uninstall
            $cmd = $app.Uninstall
            try {
                if ($cmd -match '^msiexec') {
                    $args = ($cmd -replace 'msiexec\.exe\s*', '') + ' /quiet /norestart'
                    Start-Process 'msiexec.exe' -ArgumentList $args -Wait -NoNewWindow
                } elseif ($cmd -match '\.exe') {
                    # Try common silent flags
                    $exe  = ($cmd | Select-String '("[^"]+\.exe"|[^\s]+\.exe)').Matches[0].Value.Trim('"')
                    $rest = $cmd -replace [regex]::Escape($exe), '' | ForEach-Object { $_.Trim() }
                    $silent = "$rest /S /SILENT /quiet /norestart"
                    Start-Process -FilePath $exe -ArgumentList $silent -Wait -NoNewWindow -ErrorAction SilentlyContinue
                } else {
                    Start-Process 'cmd.exe' -ArgumentList "/c $cmd" -Wait -NoNewWindow
                }
                Write-Host "  [DONE] $($app.Name) uninstall command ran." -ForegroundColor Green
                Write-Host "         Verify it's gone in Add/Remove Programs if needed." -ForegroundColor DarkGray
            } catch {
                Write-Host "  [ERROR] $($_.Exception.Message)" -ForegroundColor Red
                Write-Host "  Tip: Open Settings > Apps and uninstall '$($app.Name)' manually." -ForegroundColor Yellow
            }
        }
    } else {
        Write-Host "  Skipped uninstall step." -ForegroundColor DarkGray
    }
}

# ─────────────────────────────────────────────────────────────
# SECTION 4 - LARGE FILES SCANNER (top 30 files > 100 MB)
# ─────────────────────────────────────────────────────────────

if (-not $SkipLargeFiles) {

    Write-Header "PHASE 4 - LARGE FILE SCANNER (files over 100 MB)"
    Write-Step "Scanning C drive for large files (this may take 1-2 minutes)..."

    $skipDirs = @(
        'C:\Windows\',
        'C:\$Recycle.Bin',
        'C:\System Volume Information',
        'C:\Recovery'
    )

    $largeFiles = [System.Collections.Generic.List[PSCustomObject]]::new()

    function Scan-Large { param([string]$Root)
        try {
            foreach ($f in [System.IO.Directory]::EnumerateFiles($Root,'*',[System.IO.SearchOption]::AllDirectories)) {
                try {
                    $skip = $false
                    foreach ($sd in $skipDirs) {
                        if ($f.StartsWith($sd, [System.StringComparison]::OrdinalIgnoreCase)) { $skip = $true; break }
                    }
                    if ($skip) { continue }
                    $fi = [System.IO.FileInfo]$f
                    if ($fi.Length -ge 100MB) {
                        $largeFiles.Add([PSCustomObject]@{
                            Path  = $fi.FullName
                            Bytes = $fi.Length
                            Ext   = $fi.Extension.ToLower()
                        })
                    }
                } catch {}
            }
        } catch {}
    }

    Scan-Large 'C:\Users'
    Scan-Large 'C:\ProgramData'

    if ($largeFiles.Count -eq 0) {
        Write-Host "  No files over 100 MB found outside Windows folder." -ForegroundColor Green
    } else {
        $top = $largeFiles | Sort-Object Bytes -Descending | Select-Object -First 30
        Write-Host ""
        Write-Host ("  {0,-12} {1,-70}" -f 'Size', 'Path') -ForegroundColor Cyan
        Write-Host ("  " + "-" * 85) -ForegroundColor DarkGray
        foreach ($lf in $top) {
            $col = if ($lf.Bytes -ge 1GB) { 'Red' } elseif ($lf.Bytes -ge 500MB) { 'Yellow' } else { 'White' }
            Write-Host ("  {0,-12} {1}" -f (Format-GB $lf.Bytes), $lf.Path) -ForegroundColor $col
        }
        Write-Host ""
        Write-Host "  These are your biggest files. Review them and delete manually if not needed." -ForegroundColor Yellow
        Write-Host "  Common culprits: old .iso installers, .zip archives, game installers, VM disk files." -ForegroundColor DarkGray
    }
}

# ─────────────────────────────────────────────────────────────
# SECTION 5 - QUICK WINS: KNOWN BLOATWARE CHECK
# ─────────────────────────────────────────────────────────────

Write-Header "PHASE 5 - KNOWN BLOATWARE / SPACE HOGS CHECK"

$bloatPatterns = @(
    'CCleaner', 'Driver Booster', 'Driver Easy', 'IObit', 'Advanced SystemCare',
    'Bonjour', 'Apple Software Update', 'QuickTime', 'iTunes', 'iCloud',
    'McAfee', 'Norton', 'Avast', 'AVG', 'Kaspersky',
    'WildTangent', 'Candy Crush', 'Bubble Witch', 'March of Empires',
    'Dolby Access', 'Xbox Game Bar', 'Xbox',
    'Skype', 'OneDrive',
    'Adobe Acrobat', 'Adobe Reader', 'Adobe Creative Cloud',
    'HP Smart', 'HP Support Assistant',
    'Dell SupportAssist', 'Dell Update',
    'Lenovo Vantage', 'Lenovo System Update',
    'Microsoft OneDrive', 'Web Experience Pack',
    'Realtek Audio', 'Realtek HD Audio'
)

$installedNames = (Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
                                         'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
                                         'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*' `
                                    -ErrorAction SilentlyContinue).DisplayName |
                  Where-Object { $_ }

$found = @()
foreach ($pattern in $bloatPatterns) {
    $match = $installedNames | Where-Object { $_ -and $_ -ilike "*$pattern*" } | Select-Object -First 1
    if ($match) { $found += $match }
}

if ($found.Count -gt 0) {
    Write-Host ""
    Write-Host "  Potential bloatware / space hogs detected:" -ForegroundColor Yellow
    $found | ForEach-Object { Write-Host "    • $_" -ForegroundColor Red }
    Write-Host ""
    Write-Host "  Remove these via: Settings > Apps > Installed Apps" -ForegroundColor Cyan
} else {
    Write-Host "  No common bloatware found." -ForegroundColor Green
}

# ─────────────────────────────────────────────────────────────
# FINAL SUMMARY
# ─────────────────────────────────────────────────────────────

Write-Header "SUMMARY"

$freeEnd  = Get-FreeSpace
$recov    = $freeEnd - $freeStart
$pctAfter = if ($total -gt 0) { [Math]::Round(($total - $freeEnd) / $total * 100, 1) } else { 0 }

Write-Host ""
Write-Host "  Before : Free $(Format-GB $freeStart)  |  Used $pctUsed%" -ForegroundColor Gray
Write-Host "  After  : Free $(Format-GB $freeEnd)  |  Used $pctAfter%" -ForegroundColor White

if ($recov -gt 0) {
    Write-Host "  RECOVERED: $(Format-GB $recov) freed!" -ForegroundColor Green
} elseif ($recov -eq 0) {
    Write-Host "  No space was recovered in this run (junk may have been skipped)." -ForegroundColor Yellow
} else {
    Write-Host "  Space usage unchanged - run with -AutoCleanJunk to auto-clean." -ForegroundColor Yellow
}

Write-Host ""
Write-Host "  Next steps if C drive is still low:" -ForegroundColor Cyan
Write-Host "    1. Run:  cleanmgr /sageset:99  then  cleanmgr /sagerun:99  (Windows built-in cleaner)" -ForegroundColor White
Write-Host "    2. Move large files (photos, videos, installers) to another drive or external disk" -ForegroundColor White
Write-Host "    3. Uninstall programs you don't use (Phase 3 above)" -ForegroundColor White
Write-Host "    4. Consider enabling Storage Sense: Settings > System > Storage > Storage Sense" -ForegroundColor White
Write-Host "    5. For extreme cases: move the page file or hibernation file (hiberfile.sys) to D:" -ForegroundColor White
Write-Host ""
Write-Host "  Reboot recommended after a major cleanup." -ForegroundColor DarkGray
Write-Host ""
