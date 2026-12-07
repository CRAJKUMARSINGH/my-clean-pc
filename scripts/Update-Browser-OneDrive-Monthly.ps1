[CmdletBinding()]
param(
    [ValidateSet('Update', 'Status', 'InstallTask', 'UninstallTask')]
    [string]$Action = 'Update',

    [ValidateRange(1, 28)]
    [int]$Day = 1,

    [ValidatePattern('^([01]?\d|2[0-3]):[0-5]\d$')]
    [string]$Time = '10:00',

    [switch]$Quiet,
    [switch]$DryRun,
    [switch]$NoSelfElevate,

    [string]$LogPath
)

$ErrorActionPreference = 'Continue'

$script:TaskName = 'MyCleanPC-Browser-OneDrive-MonthlyUpdate'
$script:WingetIds = @(
    'Brave.Brave',
    'Google.Chrome',
    'Microsoft.Edge',
    'Mozilla.Firefox',
    'Opera.Opera',
    'Vivaldi.Vivaldi',
    'Yandex.Browser',
    'Microsoft.OneDrive',
    'Google.AntigravityIDE',
    'Amazon.Kiro',
    'Anysphere.Cursor',
    'Microsoft.VisualStudioCode'
)

if ([string]::IsNullOrWhiteSpace($LogPath)) {
    $LogPath = Join-Path $env:ProgramData 'My-Clean-PC\browser-onedrive-monthly-update.log'
}

function Test-IsAdmin {
    $id = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object System.Security.Principal.WindowsPrincipal($id)
    return $principal.IsInRole([System.Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-MonthlyLog {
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

function Get-TimeParts {
    $parts = $Time -split ':'
    $hour = [int]$parts[0]
    $minute = if ($parts.Count -gt 1) { [int]$parts[1] } else { 0 }
    return @{ Hour = $hour; Minute = $minute }
}

function New-MonthlyTrigger {
    $tp = Get-TimeParts
    $startBoundary = (Get-Date).Date.AddHours($tp.Hour).AddMinutes($tp.Minute).ToString('yyyy-MM-ddTHH:mm:ss')
    try {
        return New-CimInstance -Namespace 'Root/Microsoft/Windows/TaskScheduler' -ClassName 'MSFT_TaskMonthlyTrigger' -Property @{
            Enabled             = $true
            StartBoundary       = $startBoundary
            DaysOfMonth         = [byte[]]@($Day)
            MonthOfYear         = [byte[]]@(1..12)
            RunOnLastDayOfMonth = $false
        } -ErrorAction Stop
    } catch {
        Write-MonthlyLog "Monthly trigger CIM creation failed: $($_.Exception.Message)" 'WARN'
        return $null
    }
}

function Install-MonthlyTask {
    $scriptPath = $PSCommandPath
    $actionArgs = "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$scriptPath`" -Action Update -Quiet -NoSelfElevate"
    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $actionArgs
    $settings = New-ScheduledTaskSettingsSet -ExecutionTimeLimit (New-TimeSpan -Hours 2) `
        -MultipleInstances IgnoreNew -StartWhenAvailable `
        -DontStopIfGoingOnBatteries -AllowStartIfOnBatteries -Priority 7

    $currentUser = [System.Security.Principal.WindowsIdentity]::GetCurrent().Name
    $registered = $false

    foreach ($logonType in @('S4U', 'Interactive')) {
        try {
            $principal = New-ScheduledTaskPrincipal -UserId $currentUser -LogonType $logonType -RunLevel Highest
            $trigger = New-MonthlyTrigger
            if ($null -eq $trigger) { throw 'Monthly trigger unavailable' }
            Unregister-ScheduledTask -TaskName $script:TaskName -Confirm:$false -ErrorAction SilentlyContinue
            Register-ScheduledTask -TaskName $script:TaskName -Action $action -Trigger $trigger `
                -Settings $settings -Principal $principal -Force -ErrorAction Stop | Out-Null
            $registered = $true
            Write-MonthlyLog "Installed monthly task as $currentUser ($logonType): day $Day at $Time" 'OK'
            break
        } catch {
            Write-MonthlyLog "Register-ScheduledTask failed for $logonType`: $($_.Exception.Message)" 'WARN'
        }
    }

    if (-not $registered) {
        $tp = Get-TimeParts
        $st = (Get-Date).Date.AddHours($tp.Hour).AddMinutes($tp.Minute).ToString('HH:mm')
        $tr = "powershell.exe $actionArgs"
        & schtasks.exe /Create /TN $script:TaskName /TR $tr /SC MONTHLY /D $Day /ST $st /RU $currentUser /RL HIGHEST /F | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-MonthlyLog "Installed monthly task via schtasks.exe: day $Day at $Time" 'OK'
        } else {
            Write-MonthlyLog "Failed to install monthly task via schtasks.exe (exit $LASTEXITCODE)" 'ERROR'
        }
    }
}

function Remove-MonthlyTask {
    Unregister-ScheduledTask -TaskName $script:TaskName -Confirm:$false -ErrorAction SilentlyContinue
    & schtasks.exe /Delete /TN $script:TaskName /F 2>$null | Out-Null
    Write-MonthlyLog "Removed monthly task: $($script:TaskName)" 'OK'
}

function Get-GensparkUpdaterCandidates {
    $roots = @(
        'C:\Program Files (x86)\GensparkSoftware\Update',
        (Join-Path $env:LOCALAPPDATA 'GensparkSoftware\Update')
    )
    $found = @()
    foreach ($root in $roots) {
        if (-not (Test-Path -LiteralPath $root)) { continue }
        $latest = Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        $dirs = @($root)
        if ($latest) { $dirs += $latest.FullName }
        foreach ($dir in $dirs) {
            foreach ($name in @('GensparkUpdateOnDemand.exe', 'GensparkUpdate.exe', 'GensparkUpdateCore.exe')) {
                $exe = Join-Path $dir $name
                if (Test-Path -LiteralPath $exe) { $found += $exe }
            }
        }
    }
    return $found | Select-Object -Unique
}

function Invoke-GensparkUpdate {
    $candidates = @(Get-GensparkUpdaterCandidates)
    if ($candidates.Count -eq 0) {
        Write-MonthlyLog 'Genspark updater executable not found; skipped.' 'WARN'
        return
    }

    $onDemand = $candidates | Where-Object { $_ -match 'GensparkUpdateOnDemand\.exe$' } | Select-Object -First 1
    $standard = $candidates | Where-Object { $_ -match 'GensparkUpdate\.exe$|GensparkUpdateCore\.exe$' } | Select-Object -First 1

    if ($onDemand) {
        Write-MonthlyLog "Running Genspark on-demand updater: $onDemand"
        $p = Start-Process -FilePath $onDemand -Wait -PassThru -WindowStyle Hidden
        Write-MonthlyLog "Genspark on-demand updater exit code: $($p.ExitCode)" $(if ($p.ExitCode -eq 0) { 'OK' } else { 'WARN' })
    } elseif ($standard) {
        Write-MonthlyLog "Running Genspark updater: $standard /update"
        $p = Start-Process -FilePath $standard -ArgumentList '/update' -Wait -PassThru -WindowStyle Hidden
        Write-MonthlyLog "Genspark updater exit code: $($p.ExitCode)" $(if ($p.ExitCode -eq 0) { 'OK' } else { 'WARN' })
    }
}

function Invoke-WingetUpgrades {
    $winget = Get-Command winget.exe -ErrorAction SilentlyContinue
    if (-not $winget) {
        Write-MonthlyLog 'winget.exe not found; skipping winget upgrades.' 'WARN'
        return
    }

    foreach ($id in $script:WingetIds) {
        Write-MonthlyLog "Checking winget upgrade: $id"
        $output = & $winget.Source upgrade --id $id --silent --accept-source-agreements --accept-package-agreements --disable-interactivity 2>&1 | Out-String
        $code = $LASTEXITCODE
        if ($code -eq 0) {
            Write-MonthlyLog "winget upgrade completed: $id" 'OK'
        } else {
            $summary = ($output -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -First 3) -join ' | '
            Write-MonthlyLog "winget upgrade returned $code for ${id}: $summary" 'WARN'
        }
    }
}

function Invoke-MonthlyUpdate {
    Write-MonthlyLog "Monthly browser/OneDrive update started (day $Day at $Time)."

    if ($DryRun) {
        foreach ($id in $script:WingetIds) { Write-MonthlyLog "DRYRUN would run: winget upgrade --id $id" }
        foreach ($exe in (Get-GensparkUpdaterCandidates)) { Write-MonthlyLog "DRYRUN would run Genspark updater: $exe" }
        Write-MonthlyLog 'DRYRUN complete; no changes made.' 'OK'
        return
    }

    Invoke-WingetUpgrades
    Invoke-GensparkUpdate

    $disableScript = Join-Path $PSScriptRoot 'Disable-Browser-OneDrive-AutoUpdates.ps1'
    if (Test-Path -LiteralPath $disableScript) {
        Write-MonthlyLog 'Re-asserting browser/OneDrive auto-update disable policy.'
        & $disableScript -Action Disable -Quiet -NoSelfElevate
    } else {
        Write-MonthlyLog "Disable script not found next to monthly script: $disableScript" 'WARN'
    }

    Write-MonthlyLog 'Monthly browser/OneDrive update pass completed.' 'OK'
}

function Show-Status {
    $task = Get-ScheduledTask -TaskName $script:TaskName -ErrorAction SilentlyContinue
    Write-Host "`nMonthly browser/OneDrive update status" -ForegroundColor Cyan
    if (-not $task) {
        Write-Host "Task $($script:TaskName): not installed"
    } else {
        Write-Host "Task $($script:TaskName): $($task.State)"
        try {
            $info = $task | Get-ScheduledTaskInfo -ErrorAction Stop
            Write-Host "Next run: $($info.NextRunTime)"
            Write-Host "Last run: $($info.LastRunTime)  Result: $($info.LastTaskResult)"
        } catch {}
        foreach ($trigger in @($task.Triggers)) {
            Write-Host "Trigger: $($trigger.CimClass.CimClassName) Start=$($trigger.StartBoundary)"
        }
    }
    Write-Host "Schedule: day $Day of every month at $Time"
    Write-Host "Log: $LogPath"
    if (Test-Path -LiteralPath $LogPath) {
        Write-Host "`nLast log lines:"
        Get-Content -LiteralPath $LogPath -Tail 15 | ForEach-Object { Write-Host "  $_" }
    }
}

if ((Test-IsAdmin -eq $false) -and ($Action -ne 'Status') -and (-not $DryRun) -and (-not $NoSelfElevate)) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Action', $Action)
    if ($Quiet) { $argList += '-Quiet' }
    if ($DryRun) { $argList += '-DryRun' }
    $argList += '-NoSelfElevate'
    if ($Day -ne 1) { $argList += @('-Day', "$Day") }
    if ($Time -ne '10:00') { $argList += @('-Time', "`"$Time`"") }
    if ($LogPath) { $argList += @('-LogPath', "`"$LogPath`"") }
    Start-Process powershell.exe -ArgumentList ($argList -join ' ') -Verb RunAs -Wait
    exit
}

switch ($Action) {
    'Update'       { Invoke-MonthlyUpdate }
    'Status'       { Show-Status }
    'InstallTask'  { Install-MonthlyTask }
    'UninstallTask'{ Remove-MonthlyTask }
}
