<#
.SYNOPSIS
    PC-Copy Export - scans THIS PC and writes a winget manifest for another desktop.

.DESCRIPTION
    Detects installed Browsers, PowerShell, AI tools, and Dev tools, resolves each to
    a winget package ID, and writes pc-copy-manifest.json next to this script.
    Run this on the REFERENCE PC, then copy the whole pc-copy folder (or just the
    manifest) to the TARGET PC and run Install-PC-Copy.ps1 there.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File Export-PC-Copy.ps1
    powershell -ExecutionPolicy Bypass -File Export-PC-Copy.ps1 -Category Browsers
#>
[CmdletBinding()]
param(
    [ValidateSet('All','Browsers','PowerShell','AiTools','DevTools')]
    [string]$Category = 'All',
    [string]$OutputPath = '',
    [switch]$SkipBrowserConfig
)

if (-not $OutputPath) { $OutputPath = Join-Path $PSScriptRoot 'pc-copy-manifest.json' }

$ErrorActionPreference = 'Stop'

# ---------- Category keyword matchers (case-insensitive) ----------
$CategoryMatchers = @{
    Browsers   = 'chrome','msedge','edge','firefox','brave','vivaldi','opera','yandex','arc','genspark','thorium','waterfox','librewolf','browser','copilot'
    PowerShell = 'powershell','pwsh'
    AiTools    = 'cursor','windsurf','kiro','devin','trae','qoder','antigravity','codeium','copilot','continue','cody','tabnine','grok','claude','openai','chatgpt','visual studio code','vscode','zed','void','pearai','positron'
    DevTools   = 'python','node','git','notepad','winrar','7-zip','docker','gitkraken','putty','wireshark','nvm','rust','golang','flutter','android'
}

# ---------- Known winget IDs (checked first, fast and reliable) ----------
$KnownWingetIds = @{
    'Google Chrome'              = 'Google.Chrome'
    'Microsoft Edge'             = 'Microsoft.Edge'
    'Mozilla Firefox (x64 en-US)'= 'Mozilla.Firefox'
    'Mozilla Firefox'            = 'Mozilla.Firefox'
    'Brave'                      = 'Brave.Brave'
    'Vivaldi'                    = 'Vivaldi.Vivaldi'
    'Opera Stable 141.0.6089.67' = 'Opera.Opera'
    'Opera'                      = 'Opera.Opera'
    'Yandex'                     = 'Yandex.Browser'
    'Microsoft 365 Copilot'      = 'Microsoft.365Copilot'
    'Copilot'                    = 'Microsoft.365Copilot'
    'Devin (User)'               = 'CognitionAI.DevinDesktop'
    'Kiro (User)'                = 'Amazon.Kiro'
    'Antigravity IDE (User)'     = 'Google.AntigravityIDE'
    'Qoder IDE (User)'           = 'Alibaba.QoderIDE'
    'TRAE (User)'                = 'ByteDance.Trae'
    'Grok Build (User)'          = 'Anysphere.Cursor'
    'Microsoft Visual Studio Code (User)' = 'Microsoft.VisualStudioCode'
    'Visual Studio Code'         = 'Microsoft.VisualStudioCode'
    'Git'                        = 'Git.Git'
    'Node.js'                    = 'OpenJS.NodeJS.LTS'
    'Notepad++ (x64)'            = 'Notepad++.Notepad++'
    'WinRAR 7.23 (64-bit)'       = 'RARLab.WinRAR'
    'WinRAR'                     = 'RARLab.WinRAR'
    'Python 3.13.17 (64-bit)'    = 'Python.Python.3.13'
    'Python 3.11.9 (64-bit)'     = 'Python.Python.3.11'
    'Python Launcher'            = 'Python.Launcher'
    'AnyDesk'                    = 'AnyDesk.AnyDesk'
    'Revo Uninstaller Pro 5.3.4' = 'Revouninstaller.RevoUninstallerPro'
    'Microsoft OneDrive'         = 'Microsoft.OneDrive'
}

function Test-MatchCategory {
    param([string]$Name, [string[]]$Keywords)
    foreach ($k in $Keywords) {
        # word-boundary match so 'go' does not hit 'Google', 'git' does not hit 'digital', etc.
        if ($Name -match "\b$([regex]::Escape($k))\b") { return $true }
    }
    return $false
}

# ---------- Browser configuration sync ----------
# Copies ONLY non-sensitive profile files: preferences, settings, extension code.
# HARD EXCLUDED (repo safety guards + they cannot decrypt cross-PC anyway):
#   Login Data, key4.db, logins.json, signons.sqlite, Cookies, Web Data,
#   Bookmarks, places.sqlite, history, session/token stores (Local Storage,
#   IndexedDB, Service Worker, Sync/Local Extension Settings).
# Passwords/bookmarks/history must go through the browser's own sync instead.
$BrowserConfigRoots = @(
    @{ Key = 'Chrome';  Root = (Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data');                    Kind = 'chromium' }
    @{ Key = 'Edge';    Root = (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data');                    Kind = 'chromium' }
    @{ Key = 'Brave';   Root = (Join-Path $env:LOCALAPPDATA 'BraveSoftware\Brave-Browser\User Data');       Kind = 'chromium' }
    @{ Key = 'Vivaldi'; Root = (Join-Path $env:LOCALAPPDATA 'Vivaldi\User Data');                           Kind = 'chromium' }
    @{ Key = 'Opera';   Root = (Join-Path $env:APPDATA 'Opera Software\Opera Stable');                      Kind = 'chromium' }
    @{ Key = 'Yandex';  Root = (Join-Path $env:LOCALAPPDATA 'Yandex\YandexBrowser\User Data');             Kind = 'chromium' }
    @{ Key = 'Firefox'; Root = (Join-Path $env:APPDATA 'Mozilla\Firefox');                                  Kind = 'firefox' }
)

$ChromiumProfileFiles = @('Preferences', 'Secure Preferences')
$FirefoxProfileFiles  = @('prefs.js', 'user.js', 'extensions.json', 'handlers.json', 'mimeTypes.json')
$FirefoxRootFiles     = @('profiles.ini', 'installs.ini', 'compatibility.ini', 'times.json', 'handlers.json', 'mimeTypes.json', 'extensions.json', 'sessionCheckpoints.json')

function Export-BrowserConfig {
    param([string]$DestDir)
    $staging = Join-Path $env:TEMP ("PCCopyBrowserConfig-" + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $staging | Out-Null
    $copied = 0; $browsers = @()

    foreach ($b in $BrowserConfigRoots) {
        if (-not (Test-Path $b.Root)) { continue }
        $keyDir = Join-Path $staging $b.Key
        New-Item -ItemType Directory -Force -Path $keyDir | Out-Null
        $found = $false

        if ($b.Kind -eq 'chromium') {
            # profile dirs: Default, Profile N; plus Root itself for layouts like Opera
            $profiles = @(Get-ChildItem $b.Root -Directory -ErrorAction SilentlyContinue |
                          Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })
            $useRoot = -not $profiles -and (Test-Path (Join-Path $b.Root 'Preferences'))
            if ($useRoot) { $profiles = @([pscustomobject]@{ FullName = $b.Root; Name = '' }) }
            foreach ($p in $profiles) {
                $rel = if ($p.Name) { $p.Name } else { '.' }
                foreach ($f in $ChromiumProfileFiles) {
                    $src = Join-Path $p.FullName $f
                    if (Test-Path $src) {
                        # store as <Key>/<ProfileDir>/<file>; '.' means root-level file
                        $dst = if ($rel -eq '.') { Join-Path $keyDir $f } else { Join-Path $keyDir (Join-Path $rel $f) }
                        New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
                        Copy-Item $src $dst -Force; $copied++; $found = $true
                    }
                }
                $extSrc = Join-Path $p.FullName 'Extensions'
                if (Test-Path $extSrc) {
                    $extDst = if ($rel -eq '.') { Join-Path $keyDir 'Extensions' } else { Join-Path $keyDir (Join-Path $rel 'Extensions') }
                    Copy-Item $extSrc $extDst -Recurse -Force
                    $copied += (Get-ChildItem $extDst -Recurse -File -ErrorAction SilentlyContinue).Count
                    $found = $true
                }
            }
        } else {
            # firefox: root-level ini/json files + per-profile whitelisted files
            foreach ($f in $FirefoxRootFiles) {
                $src = Join-Path $b.Root $f
                if (Test-Path $src) { Copy-Item $src (Join-Path $keyDir $f) -Force; $copied++; $found = $true }
            }
            $profRoot = Join-Path $b.Root 'Profiles'
            if (Test-Path $profRoot) {
                foreach ($p in (Get-ChildItem $profRoot -Directory -ErrorAction SilentlyContinue)) {
                    foreach ($f in $FirefoxProfileFiles) {
                        $src = Join-Path $p.FullName $f
                        if (Test-Path $src) {
                            $dst = Join-Path $keyDir (Join-Path 'Profiles' (Join-Path $p.Name $f))
                            New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
                            Copy-Item $src $dst -Force; $copied++; $found = $true
                        }
                    }
                }
            }
        }
        if ($found) { $browsers += $b.Key }
    }

    $zipPath = Join-Path $DestDir 'browser-config.zip'
    if ($copied -gt 0) {
        Compress-Archive -Path (Join-Path $staging '*') -DestinationPath $zipPath -Force -CompressionLevel Optimal
    }
    Remove-Item $staging -Recurse -Force -ErrorAction SilentlyContinue
    return @{ Zip = $zipPath; Browsers = $browsers; Files = $copied; Created = (Test-Path $zipPath) }
}

function Get-InstalledApps {
    $paths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    $apps = Get-ItemProperty $paths -ErrorAction SilentlyContinue |
        Where-Object { $_.DisplayName -and -not $_.SystemComponent } |
        Select-Object DisplayName, DisplayVersion, Publisher
    @($apps) | Sort-Object DisplayName -Unique
}

function Resolve-WingetId {
    param([string]$Name)
    if ($KnownWingetIds.ContainsKey($Name)) { return $KnownWingetIds[$Name] }
    # strip trailing " (User)" / arch / locale decorations and retry
    $base = ($Name -replace '\s*\((User|x64|x86|en-US|64-bit|32-bit)[^)]*\)','').Trim()
    foreach ($k in $KnownWingetIds.Keys) {
        $kb = ($k -replace '\s*\((User|x64|x86|en-US|64-bit|32-bit)[^)]*\)','').Trim()
        if ($kb -ieq $base) { return $KnownWingetIds[$k] }
    }
    # fall back to winget search (first exact-ish match)
    try {
        $hit = winget search --name $Name --accept-source-agreements 2>$null |
               Select-String -Pattern '^\S+\s+\S+\.\S+' | Select-Object -First 1
        if ($hit) {
            $cols = ($hit.Line -split '\s{2,}')
            foreach ($c in $cols) { if ($c -match '^[A-Za-z0-9_]+\.[A-Za-z0-9_.]+$') { return $c.Trim() } }
        }
    } catch { }
    return $null
}

# ---------- Main ----------
Write-Host "== PC-Copy Export ==" -ForegroundColor Cyan
$apps = @(Get-InstalledApps)
Write-Host "Found $($apps.Count) installed entries. Categorising..."

$manifest = [ordered]@{
    generated   = (Get-Date -Format 'yyyy-MM-dd HH:mm')
    sourceHost  = $env:COMPUTERNAME
    categories  = [ordered]@{
        Browsers   = @()
        PowerShell = @()
        AiTools    = @()
        DevTools   = @()
    }
    unmatched   = @()
    notes       = @()
}

$seen = @{}
foreach ($app in $apps) {
    $name = $app.DisplayName.Trim()
    if ($seen[$name]) { continue }
    $seen[$name] = $true

    $cats = @()
    foreach ($cat in $CategoryMatchers.Keys) {
        if ($cat -eq 'PowerShell') { continue }   # handled explicitly below
        if (Test-MatchCategory $name $CategoryMatchers[$cat]) { $cats += $cat }
    }
    # PowerShell 7 detection (not in registry; check command)
    if (Get-Command pwsh -ErrorAction SilentlyContinue) {
        $pwshVer = (& pwsh -NoProfile -Command '$PSVersionTable.PSVersion.ToString()' 2>$null)
        $manifest.categories.PowerShell += [ordered]@{
            name = "PowerShell 7 ($pwshVer)"; wingetId = 'Microsoft.PowerShell'
            installedVersion = $pwshVer; resolvedBy = 'detection'
        }
        $seen['__pwsh__'] = $true
    }
    if ($cats.Count -eq 0) { continue }

    $wingetId = Resolve-WingetId $name
    $entry = [ordered]@{
        name              = $name
        wingetId          = $wingetId
        installedVersion  = $app.DisplayVersion
        resolvedBy        = $(if ($wingetId) { 'winget' } else { 'none' })
    }
    foreach ($cat in $cats) { $manifest.categories[$cat] += $entry }
    if (-not $wingetId) {
        $manifest.unmatched += [ordered]@{ name = $name; categories = $cats; reason = 'no winget package found - install manually' }
    }
}

# Ensure PowerShell 7 is offered even if not on this PC (cannot be winget-copied otherwise)
if (-not $seen['__pwsh__'] -and ($Category -eq 'All' -or $Category -eq 'PowerShell')) {
    $manifest.categories.PowerShell += [ordered]@{
        name = 'PowerShell 7'; wingetId = 'Microsoft.PowerShell'
        installedVersion = 'not installed on source'; resolvedBy = 'recommended'
        note = 'Windows PowerShell 5.1 is inbox; this adds PowerShell 7 to the target'
    }
    $manifest.notes += 'PowerShell 7 was not detected on the source PC; it is included as recommended.'
}

# Genspark-type unmatched browsers get a manual note
if ($manifest.unmatched | Where-Object { $_.categories -contains 'Browsers' }) {
    $manifest.notes += 'Some browsers have no winget package; see unmatched[] and install manually.'
}

# Browser configuration snapshot (preferences, settings, extensions - NOT passwords/bookmarks/history)
$bcInfo = $null
if (-not $SkipBrowserConfig -and ($Category -eq 'All' -or $Category -eq 'Browsers')) {
    Write-Host "`nSnapshotting browser configuration (no passwords/cookies/bookmarks/history)..." -ForegroundColor Cyan
    $bcInfo = Export-BrowserConfig -DestDir (Split-Path $OutputPath -Parent)
    $manifest.browserConfig = [ordered]@{
        zip            = 'browser-config.zip'
        created        = $bcInfo.Created
        browsers       = $bcInfo.Browsers
        filesCopied    = $bcInfo.Files
        syncedItems    = 'Preferences, Secure Preferences, extensions, Firefox prefs.js/extensions.json/handlers'
        excludedItems  = 'Login Data, key4.db, logins.json, Cookies, Web Data, Bookmarks, places.sqlite, history, token/session stores - use browser sync for these'
    }
    if ($bcInfo.Created) {
        Write-Host "  browser-config.zip written ($($bcInfo.Files) files from: $($bcInfo.Browsers -join ', '))" -ForegroundColor Green
    } else {
        Write-Host "  No browser profile data found to snapshot." -ForegroundColor Yellow
    }
    $manifest.notes += 'Browser passwords/bookmarks/history are NOT copied (encrypted per-PC + repo safety guards). Enable Chrome/Edge/Firefox Sync on both machines instead.'
}

$manifest | ConvertTo-Json -Depth 6 | Set-Content -Path $OutputPath -Encoding UTF8

Write-Host "`nManifest written: $OutputPath" -ForegroundColor Green
foreach ($cat in $manifest.categories.Keys) {
    $items = @($manifest.categories[$cat])
    Write-Host ("  {0,-12} {1} item(s)" -f $cat, $items.Count)
    foreach ($i in $items) {
        $mark = if ($i.wingetId) { $i.wingetId } else { 'NO WINGET ID' }
        Write-Host ("    - {0}  [{1}]" -f $i.name, $mark)
    }
}
if (@($manifest.unmatched).Count) {
    Write-Host "`nUnmatched (manual install needed):" -ForegroundColor Yellow
    $manifest.unmatched | ForEach-Object { Write-Host "  - $($_.name)" }
}
Write-Host "`nNext: copy this folder to the target PC and run Install-PC-Copy.ps1" -ForegroundColor Cyan
if ($bcInfo -and $bcInfo.Created) { Write-Host "Browser config: browser-config.zip ready" -ForegroundColor DarkGray }
