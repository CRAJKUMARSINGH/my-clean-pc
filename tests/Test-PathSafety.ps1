# Safety regression checks for My Clean PC cleanup scripts.
# Fails if a cleaner can stop running AI tools/browsers or delete IDE appearance/theme state.

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$failures = New-Object System.Collections.Generic.List[string]

function Add-Failure([string]$Message) { [void]$failures.Add($Message) }

function Get-RepoFile([string]$RelativePath) {
    return Join-Path $root $RelativePath
}

function Assert-NoMatch {
    param(
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][string]$Pattern,
        [Parameter(Mandatory)][string]$Label
    )
    $path = Get-RepoFile $RelativePath
    $text = Get-Content -LiteralPath $path -Raw -ErrorAction Stop
    if ($text -match $Pattern) {
        Add-Failure "$RelativePath : $Label matched /$Pattern/"
    }
}

function Assert-Match {
    param(
        [Parameter(Mandatory)][string]$RelativePath,
        [Parameter(Mandatory)][string]$Pattern,
        [Parameter(Mandatory)][string]$Label
    )
    $path = Get-RepoFile $RelativePath
    $text = Get-Content -LiteralPath $path -Raw -ErrorAction Stop
    if ($text -notmatch $Pattern) {
        Add-Failure "$RelativePath : $Label missing /$Pattern/"
    }
}

$cleanerScripts = @(
    'scripts\clean-pc-core.ps1',
    'scripts\Safe-Cleanup-Engine.ps1',
    'scripts\ai-cache-cleaner.ps1',
    'scripts\Master-PC-Cleanup.ps1',
    'scripts\Recover-CDriveSpace.ps1',
    'scripts\Recover-CDriveSpace-User.ps1',
    'scripts\cleanup_task.ps1',
    'scripts\startup-guard.ps1',
    'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1',
    'scripts\Update-Browser-OneDrive-Monthly.ps1',
    'scripts\start-on-demand.ps1',
    'scripts\Clean-DeliveryOptimizationCache.ps1',
    'scripts\Prevent-DeliveryOptimization-Bloat.ps1'
)

foreach ($script in $cleanerScripts) {
    Assert-NoMatch $script 'Stop-Process|taskkill|CloseMainWindow' 'process termination'
    Assert-NoMatch $script 'Close-AiToolProcesses|Close-NamedProcesses|Close-BrowserProcesses|Close-TargetBrowsers' 'browser/AI close helper'
}

# Appearance/theme state must be protected in the core engines.
Assert-Match 'scripts\clean-pc-core.ps1' 'CachedConfigurations' 'AI cache skip list'
Assert-Match 'scripts\clean-pc-core.ps1' 'CachedProfilesData' 'AI cache skip list'
Assert-Match 'scripts\clean-pc-core.ps1' 'globalStorage' 'AppData sweep skip list'
Assert-Match 'scripts\clean-pc-core.ps1' 'workspaceStorage' 'AppData sweep skip list'
Assert-Match 'scripts\clean-pc-core.ps1' 'Local State' 'skip path fragments'
Assert-Match 'scripts\clean-pc-core.ps1' 'languagepacks\.json' 'skip path fragments'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'settings\.json' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'state\.vscdb' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'globalStorage' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'workspaceStorage' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'CachedConfigurations' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'CachedProfilesData' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'Local State' 'strict forbidden patterns'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'languagepacks\.json' 'strict forbidden patterns'
Assert-Match 'scripts\Recover-CDriveSpace.ps1' 'CachedConfigurations' 'AI IDE preserve dirs'
Assert-Match 'scripts\Recover-CDriveSpace-User.ps1' 'CachedConfigurations' 'AI IDE preserve dirs'

# Dangerous cache names must not remain AI cache clean targets.
$coreText = Get-Content -LiteralPath (Get-RepoFile 'scripts\clean-pc-core.ps1') -Raw
if ($coreText -match '(?s)\$script:AiCacheDirNames\s*=\s*@\((.*?)\)') {
    $aiCacheBlock = $Matches[1]
    foreach ($badName in @('CachedConfigurations', 'CachedProfilesData', 'Partitions', 'Session Storage', 'Network')) {
        if ($aiCacheBlock -match [regex]::Escape("'$badName'")) {
            Add-Failure "scripts\clean-pc-core.ps1 : AiCacheDirNames still contains '$badName'"
        }
    }
} else {
    Add-Failure 'scripts\clean-pc-core.ps1 : AiCacheDirNames block not found'
}

Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'OneDrive \(Reporting\|Standalone\)' 'OneDrive updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'Genspark.*Update|GensparkUpdate' 'Genspark updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'YandexBrowserService|Update for Yandex' 'Yandex updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'MozillaMaintenance|Firefox \(Background Update' 'Firefox updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'BraveSoftwareUpdate|BraveUpdate' 'Brave updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'VivaldiUpdate|Vivaldi.*Update' 'Vivaldi updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'Opera.*(Autoupdate|Update)|Opera scheduled' 'Opera updater coverage'
Assert-Match 'scripts\Disable-Browser-OneDrive-AutoUpdates.ps1' 'MicrosoftEdge.*Update|EdgeUpdate' 'Edge updater coverage'
Assert-Match 'scripts\Update-Browser-OneDrive-Monthly.ps1' 'winget' 'winget monthly updates'
Assert-Match 'scripts\Update-Browser-OneDrive-Monthly.ps1' 'Microsoft\.OneDrive' 'OneDrive monthly update'
Assert-Match 'scripts\Update-Browser-OneDrive-Monthly.ps1' 'GensparkUpdateOnDemand|GensparkUpdate' 'Genspark monthly updater'

# AI IDE Roaming coverage must include every requested app on all PCs.
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'Qoder IDE' 'Qoder IDE app coverage'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'Replit' 'Replit app coverage'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'Cursor' 'Cursor app coverage'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'Kiro' 'Kiro app coverage'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'Trae' 'Trae app coverage'
Assert-Match 'scripts\Recover-CDriveSpace-User.ps1' 'Qoder' 'Recover Qoder coverage'
Assert-Match 'scripts\Recover-CDriveSpace-User.ps1' 'Replit' 'Recover Replit coverage'

# Space recovery must be installed by the universal installer and run in user context.
Assert-Match 'Install-Cleaners-Admin.ps1' 'MyCleanPC-SpaceRecovery' 'space recovery task install'
Assert-Match 'Install-Cleaners-Admin.ps1' 'Recover-CDriveSpace-User\.ps1' 'space recovery script copy'
Assert-Match 'Install-SpaceRecovery-Schedule.ps1' 'S4U' 'space recovery user context'
Assert-NoMatch 'Install-SpaceRecovery-Schedule.ps1' 'C:\\Users\\Rajkumar' 'hardcoded user path'

# Temp cleaning must not delete files modified in the last 60 minutes (protects in-progress app updates like Kiro).
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'TEMP-GUARD' 'temp recent-file guard'
Assert-Match 'scripts\Safe-Cleanup-Engine.ps1' 'AddMinutes\(-60\)' 'temp 60-minute cutoff'

if ($failures.Count -gt 0) {
    Write-Error ($failures -join "`n")
    exit 1
}

Write-Host "Test-PathSafety: PASS" -ForegroundColor Green
exit 0
