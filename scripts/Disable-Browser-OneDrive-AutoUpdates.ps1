[CmdletBinding()]
param(
    [ValidateSet('Disable', 'Enable', 'Status', 'InstallGuard', 'UninstallGuard')]
    [string]$Action = 'Disable',

    [switch]$Quiet,
    [switch]$NoSelfElevate,
    [switch]$ForceRestorePoint,

    [string]$RestorePointPath,
    [string]$LogPath
)

$ErrorActionPreference = 'Continue'

$script:GuardTaskName = 'MyCleanPC-NoBrowserOneDriveAutoUpdates'
$script:MonthlyTaskName = 'MyCleanPC-Browser-OneDrive-MonthlyUpdate'

if ([string]::IsNullOrWhiteSpace($RestorePointPath)) {
    $RestorePointPath = Join-Path $env:ProgramData 'My-Clean-PC\browser-onedrive-auto-update-guard.json'
}
if ([string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath = Join-Path $env:ProgramData 'My-Clean-PC\browser-onedrive-auto-update.log'
}

$script:TaskPatterns = @(
    '(?i)MicrosoftEdge.*Update|EdgeUpdate',
    '(?i)BraveSoftwareUpdate|BraveUpdate',
    '(?i)VivaldiUpdate|Vivaldi.*Update',
    '(?i)Opera.*(Autoupdate|Update)|Opera scheduled',
    '(?i)Yandex.*Update|Update for Yandex',
    '(?i)Firefox (Background Update|.*Update)|Mozilla.*Update',
    '(?i)Genspark.*Update|GensparkUpdate',
    '(?i)OneDrive (Reporting|Standalone)',
    '(?i)GoogleUpdate|Chrome.*Update|GoogleUpdater'
)

$script:ServicePatterns = @(
    '^(?i)edgeupdate$', '^(?i)edgeupdatem$',
    '^(?i)genspark$', '^(?i)gensparkm$',
    '^(?i)gupdate$', '^(?i)gupdatem$',
    '^(?i)GoogleUpdaterService.*$', '^(?i)GoogleUpdaterInternalService.*$',
    '^(?i)MozillaMaintenance$',
    '^(?i)YandexBrowserService$', '^(?i)YandexBrowserUpdate$',
    '^(?i)brave$', '^(?i)BraveUpdate$', '^(?i)bravem$',
    '^(?i)VivaldiUpdate$', '^(?i)opera_autoupdate$'
)

$script:RunEntryPatterns = @(
    '(?i)Brave.*Update|BraveSoftware Update|BraveUpdate',
    '(?i)Opera (Browser Assistant|.*Autoupdate)|opera_autoupdate',
    '(?i)Vivaldi.*Update|vivaldi_update',
    '(?i)Yandex.*Update|browser_update|service_update',
    '(?i)Firefox.*Update|Mozilla.*Update|Firefox Background',
    '(?i)Genspark.*Update|GensparkUpdate',
    '(?i)OneDrive.*Update|OneDriveStandaloneUpdater|OneDriveUpdaterService',
    '(?i)EdgeUpdate|MicrosoftEdgeUpdate|edgeupdate',
    '(?i)GoogleUpdate|Chrome.*Update|GoogleUpdater|gupdate'
)

function Test-IsAdmin {
    $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-McpLog {
    param([string]$Message, [string]$Level = 'INFO')
    $line = '{0} [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    try {
        $dir = Split-Path -Parent $LogPath
        if ($dir -and -not (Test-Path -LiteralPath $dir)) {
            New-Item -ItemType Directory -Path $dir -Force -ErrorAction Stop | Out-Null
        }
        Add-Content -LiteralPath $LogPath -Value $line -Encoding UTF8 -ErrorAction Stop
    } catch {
        try {
            $altDir = Join-Path $env:LOCALAPPDATA 'MyCleanPC'
            if (-not (Test-Path -LiteralPath $altDir)) {
                New-Item -ItemType Directory -Path $altDir -Force -ErrorAction Stop | Out-Null
            }
            Add-Content -LiteralPath (Join-Path $altDir (Split-Path -Leaf $LogPath)) -Value $line -Encoding UTF8 -ErrorAction Stop
        } catch {}
    }
    if (-not $Quiet) { Write-Host $line }
}

function Test-PatternMatch {
    param([string]$Value, [string[]]$Patterns)
    if ([string]::IsNullOrEmpty($Value)) { return $false }
    foreach ($pattern in $Patterns) {
        if ($Value -match $pattern) { return $true }
    }
    return $false
}

function Get-TargetTasks {
    $all = Get-ScheduledTask -ErrorAction SilentlyContinue
    $matched = @()
    foreach ($task in $all) {
        $name = $task.TaskName
        if ($name -match 'MyCleanPC-') { continue }
        if (Test-PatternMatch -Value $name -Patterns $script:TaskPatterns) {
            $matched += $task
        }
    }
    return $matched
}

function Get-TargetServices {
    $all = Get-Service -ErrorAction SilentlyContinue
    $matched = @()
    foreach ($svc in $all) {
        if (Test-PatternMatch -Value $svc.Name -Patterns $script:ServicePatterns) {
            $matched += $svc
        }
    }
    return $matched
}

function Get-RunKeyPaths {
    $paths = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\RunOnce',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run',
        'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\RunOnce'
    )

    if (Test-IsAdmin) {
        $currentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $userSids = Get-ChildItem 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue |
            Where-Object { $_.PSChildName -match '^S-1-5-21-' -and $_.PSChildName -ne $currentSid }
        foreach ($sidKey in $userSids) {
            $sid = $sidKey.PSChildName
            $paths += "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\Run"
            $paths += "Registry::HKEY_USERS\$sid\Software\Microsoft\Windows\CurrentVersion\RunOnce"
        }
    }

    return $paths | Select-Object -Unique
}

function Get-MatchingRunEntries {
    $entries = @()
    foreach ($keyPath in (Get-RunKeyPaths)) {
        if (-not (Test-Path -LiteralPath $keyPath)) { continue }
        $item = Get-Item -LiteralPath $keyPath -ErrorAction SilentlyContinue
        if (-not $item) { continue }
        foreach ($prop in $item.Property) {
            $value = $item.GetValue($prop)
            $valueText = if ($null -eq $value) { '' } else { [string]$value }
            if ((Test-PatternMatch -Value $prop -Patterns $script:RunEntryPatterns) -or
                (Test-PatternMatch -Value $valueText -Patterns $script:RunEntryPatterns)) {
                $entries += [pscustomobject]@{
                    KeyPath = $keyPath
                    Name    = $prop
                    Value   = $valueText
                }
            }
        }
    }
    return $entries
}

function Get-FirefoxPolicyPaths {
    $paths = @()
    $candidates = @(
        (Join-Path ${env:ProgramFiles} 'Mozilla Firefox\distribution\policies.json'),
        (Join-Path ${env:ProgramFiles(x86)} 'Mozilla Firefox\distribution\policies.json')
    )
    foreach ($file in $candidates) {
        $installRoot = Split-Path -Parent (Split-Path -Parent $file)
        if (Test-Path -LiteralPath (Join-Path $installRoot 'firefox.exe')) {
            $paths += $file
        }
    }
    return $paths | Select-Object -Unique
}

function Save-RestorePoint {
    $tasks = @(Get-TargetTasks | ForEach-Object {
        [pscustomobject]@{ TaskName = $_.TaskName; TaskPath = $_.TaskPath; State = $_.State.ToString() }
    })

    $services = @(Get-TargetServices | ForEach-Object {
        [pscustomobject]@{
            Name      = $_.Name
            Status    = $_.Status.ToString()
            StartType = $_.StartType.ToString()
        }
    })

    $runEntries = @(Get-MatchingRunEntries)

    $policies = @()
    foreach ($policyFile in (Get-FirefoxPolicyPaths)) {
        $content = $null
        $existed = Test-Path -LiteralPath $policyFile
        if ($existed) { $content = Get-Content -LiteralPath $policyFile -Raw -ErrorAction SilentlyContinue }
        $policies += [pscustomobject]@{ Path = $policyFile; Existed = $existed; Content = $content }
    }

    $point = [pscustomobject]@{
        CreatedUtc   = (Get-Date).ToUniversalTime().ToString('o')
        Tasks        = $tasks
        Services     = $services
        RunEntries   = $runEntries
        FirefoxPolicy = $policies
    }

    $dir = Split-Path -Parent $RestorePointPath
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $point | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $RestorePointPath -Encoding UTF8
    Write-McpLog "Restore point saved: $RestorePointPath"
}

function Disable-TargetTasks {
    foreach ($task in (Get-TargetTasks)) {
        if ($task.State -eq 'Disabled') { continue }
        try {
            Disable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null
            Write-McpLog "Disabled task: $($task.TaskPath)$($task.TaskName)" 'OK'
        } catch {
            Write-McpLog "Failed to disable task $($task.TaskPath)$($task.TaskName): $($_.Exception.Message)" 'WARN'
        }
    }
}

function Disable-TargetServices {
    foreach ($svc in (Get-TargetServices)) {
        try {
            if ($svc.Status -eq 'Running') {
                Stop-Service -Name $svc.Name -Force -ErrorAction Stop
            }
            if ($svc.StartType -ne 'Disabled') {
                Set-Service -Name $svc.Name -StartupType Disabled -ErrorAction Stop
            }
            Write-McpLog "Disabled service: $($svc.Name)" 'OK'
        } catch {
            Write-McpLog "Failed to disable service $($svc.Name): $($_.Exception.Message)" 'WARN'
        }
    }
}

function Remove-TargetRunEntries {
    foreach ($entry in (Get-MatchingRunEntries)) {
        try {
            Remove-ItemProperty -LiteralPath $entry.KeyPath -Name $entry.Name -Force -ErrorAction Stop
            Write-McpLog "Removed startup entry: $($entry.KeyPath) -> $($entry.Name)" 'OK'
        } catch {
            Write-McpLog "Failed to remove startup entry $($entry.KeyPath) -> $($entry.Name): $($_.Exception.Message)" 'WARN'
        }
    }
}

function Write-FirefoxDisablePolicies {
    $policyJson = '{ "policies": { "DisableAppUpdate": true, "DisableTelemetry": true } }'
    foreach ($policyFile in (Get-FirefoxPolicyPaths)) {
        try {
            $dir = Split-Path -Parent $policyFile
            if (-not (Test-Path -LiteralPath $dir)) {
                New-Item -ItemType Directory -Path $dir -Force | Out-Null
            }
            $policyJson | Set-Content -LiteralPath $policyFile -Encoding UTF8
            Write-McpLog "Wrote Firefox policy: $policyFile" 'OK'
        } catch {
            Write-McpLog "Failed to write Firefox policy $policyFile`: $($_.Exception.Message)" 'WARN'
        }
    }
}

function Apply-DisableChanges {
    if ($ForceRestorePoint -or -not (Test-Path -LiteralPath $RestorePointPath)) {
        Save-RestorePoint
    }
    Disable-TargetTasks
    Disable-TargetServices
    Remove-TargetRunEntries
    Write-FirefoxDisablePolicies
    Write-McpLog 'Browser/OneDrive auto-update disable pass completed.' 'OK'
}

function Restore-RunEntry {
    param([string]$KeyPath, [string]$Name, [string]$Value)
    if (-not (Test-Path -LiteralPath $KeyPath)) {
        New-Item -Path $KeyPath -Force | Out-Null
    }
    $existing = (Get-Item -LiteralPath $KeyPath -ErrorAction SilentlyContinue).GetValue($Name, $null)
    if ($null -eq $existing) {
        Set-ItemProperty -LiteralPath $KeyPath -Name $Name -Value $Value -ErrorAction SilentlyContinue
    }
}

function Enable-FromRestorePoint {
    if (-not (Test-Path -LiteralPath $RestorePointPath)) {
        Write-McpLog 'No restore point found; enabling matching tasks/services only.' 'WARN'
        foreach ($task in (Get-TargetTasks)) {
            if ($task.State -eq 'Disabled') {
                try { Enable-ScheduledTask -TaskPath $task.TaskPath -TaskName $task.TaskName -ErrorAction Stop | Out-Null } catch {}
            }
        }
        foreach ($svc in (Get-TargetServices)) {
            try { Set-Service -Name $svc.Name -StartupType Automatic -ErrorAction Stop } catch {}
        }
        return
    }

    $point = Get-Content -LiteralPath $RestorePointPath -Raw | ConvertFrom-Json

    foreach ($saved in @($point.Tasks)) {
        $task = Get-ScheduledTask -TaskPath $saved.TaskPath -TaskName $saved.TaskName -ErrorAction SilentlyContinue
        if ($task -and $task.State -eq 'Disabled' -and $saved.State -ne 'Disabled') {
            try {
                Enable-ScheduledTask -TaskPath $saved.TaskPath -TaskName $saved.TaskName -ErrorAction Stop | Out-Null
                Write-McpLog "Re-enabled task: $($saved.TaskPath)$($saved.TaskName)" 'OK'
            } catch {
                Write-McpLog "Failed to re-enable task $($saved.TaskPath)$($saved.TaskName): $($_.Exception.Message)" 'WARN'
            }
        }
    }

    foreach ($saved in @($point.Services)) {
        $svc = Get-Service -Name $saved.Name -ErrorAction SilentlyContinue
        if (-not $svc) { continue }
        try {
            if ($svc.StartType.ToString() -ne $saved.StartType) {
                Set-Service -Name $saved.Name -StartupType $saved.StartType -ErrorAction Stop
            }
            if ($saved.Status -eq 'Running' -and $svc.Status -ne 'Running') {
                Start-Service -Name $saved.Name -ErrorAction Stop
            }
            Write-McpLog "Restored service: $($saved.Name)" 'OK'
        } catch {
            Write-McpLog "Failed to restore service $($saved.Name): $($_.Exception.Message)" 'WARN'
        }
    }

    foreach ($entry in @($point.RunEntries)) {
        try {
            Restore-RunEntry -KeyPath $entry.KeyPath -Name $entry.Name -Value $entry.Value
            Write-McpLog "Restored startup entry: $($entry.KeyPath) -> $($entry.Name)" 'OK'
        } catch {
            Write-McpLog "Failed to restore startup entry $($entry.KeyPath) -> $($entry.Name): $($_.Exception.Message)" 'WARN'
        }
    }

    foreach ($policy in @($point.FirefoxPolicy)) {
        try {
            if ($policy.Existed) {
                $dir = Split-Path -Parent $policy.Path
                if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                if ($null -eq $policy.Content) { '' | Set-Content -LiteralPath $policy.Path -Encoding UTF8 }
                else { $policy.Content | Set-Content -LiteralPath $policy.Path -Encoding UTF8 }
            } elseif (Test-Path -LiteralPath $policy.Path) {
                Remove-Item -LiteralPath $policy.Path -Force -ErrorAction SilentlyContinue
            }
            Write-McpLog "Restored Firefox policy state: $($policy.Path)" 'OK'
        } catch {
            Write-McpLog "Failed to restore Firefox policy $($policy.Path): $($_.Exception.Message)" 'WARN'
        }
    }
}

function Install-GuardTask {
    $scriptPath = $PSCommandPath
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' `
        -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$scriptPath`" -Action Disable -Quiet -NoSelfElevate"
    $triggers = @(
        (New-ScheduledTaskTrigger -AtLogOn),
        (New-ScheduledTaskTrigger -Daily -At '09:15AM')
    )
    $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Minutes 10) `
        -MultipleInstances IgnoreNew -StartWhenAvailable `
        -DontStopIfGoingOnBatteries -AllowStartIfOnBatteries -Priority 7
    $principal = New-ScheduledTaskPrincipal -UserId 'SYSTEM' -LogonType ServiceAccount -RunLevel Highest

    Unregister-ScheduledTask -TaskName $script:GuardTaskName -Confirm:$false -ErrorAction SilentlyContinue
    Register-ScheduledTask -TaskName $script:GuardTaskName -Action $action -Trigger $triggers `
        -Settings $settings -Principal $principal -Force | Out-Null
    Write-McpLog "Installed guard task: $($script:GuardTaskName)" 'OK'
}

function Remove-GuardTask {
    Unregister-ScheduledTask -TaskName $script:GuardTaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-McpLog "Removed guard task: $($script:GuardTaskName)" 'OK'
}

function Show-Status {
    $tasks = @(Get-TargetTasks)
    $services = @(Get-TargetServices)
    $runEntries = @(Get-MatchingRunEntries)
    $guard = Get-ScheduledTask -TaskName $script:GuardTaskName -ErrorAction SilentlyContinue
    $monthly = Get-ScheduledTask -TaskName $script:MonthlyTaskName -ErrorAction SilentlyContinue

    Write-Host "`nBrowser/OneDrive auto-update status" -ForegroundColor Cyan
    Write-Host "Matched tasks: $($tasks.Count)"
    $tasks | Group-Object State | ForEach-Object { Write-Host "  $($_.Name): $($_.Count)" }
    Write-Host "Matched services: $($services.Count)"
    $services | Group-Object { "$($_.Status)/$($_.StartType)" } | ForEach-Object { Write-Host "  $($_.Name): $($_.Count)" }
    Write-Host "Matched startup entries: $($runEntries.Count)"
    Write-Host "Restore point: $(if (Test-Path -LiteralPath $RestorePointPath) { $RestorePointPath } else { 'none' })"
    Write-Host "Guard task: $(if ($guard) { "$($guard.State)" } else { 'not installed' })"
    Write-Host "Monthly update task: $(if ($monthly) { "$($monthly.State)" } else { 'not installed' })"
}

if ((Test-IsAdmin -eq $false) -and ($Action -ne 'Status') -and (-not $NoSelfElevate)) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Action', $Action)
    if ($Quiet) { $argList += '-Quiet' }
    $argList += '-NoSelfElevate'
    if ($ForceRestorePoint) { $argList += '-ForceRestorePoint' }
    if ($RestorePointPath) { $argList += @('-RestorePointPath', "`"$RestorePointPath`"") }
    if ($LogPath) { $argList += @('-LogPath', "`"$LogPath`"") }
    Start-Process powershell.exe -ArgumentList ($argList -join ' ') -Verb RunAs -Wait
    exit
}

switch ($Action) {
    'Disable'        { Apply-DisableChanges }
    'Enable'         { Enable-FromRestorePoint }
    'Status'         { Show-Status }
    'InstallGuard'   { Apply-DisableChanges; Install-GuardTask }
    'UninstallGuard' { Remove-GuardTask }
}
