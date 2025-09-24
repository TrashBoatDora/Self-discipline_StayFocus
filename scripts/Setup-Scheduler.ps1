param(
    [switch]$Remove = $false,
    [switch]$Force = $false
)

$TaskName = "SelfDisciplineMonitor"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$MonitorScript = Join-Path $ScriptDir "Monitor.ps1"
$ConfigPath = Join-Path (Split-Path -Parent $ScriptDir) "config\settings.json"

function Test-IsAdmin {
    $currentUser = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentUser)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-MonitorInterval {
    if (Test-Path $ConfigPath) {
        try {
            $config = Get-Content $ConfigPath -Raw | ConvertFrom-Json -ErrorAction Stop
            return [int]$config.settings.monitoring.checkIntervalSeconds
        } catch {
            return 30
        }
    }
    return 30
}

function Reset-DailyUsage {
    $usagePath = Join-Path (Split-Path -Parent $ScriptDir) "logs\daily_usage.json"
    try {
        $today = Get-Date -Format "yyyy-MM-dd"
        $defaultUsage = @{
            date = $today
            programUsage = @()
            websiteBlocked = $false
            programsBlocked = $false
            lastReset = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
        }
        
        $defaultUsage | ConvertTo-Json -Depth 10 | Set-Content $usagePath -Encoding UTF8
        Write-Host "Reset daily usage data." -ForegroundColor Green
    } catch {
        Write-Host ("Warning: Failed to reset daily usage: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
    }
}

function Remove-ExistingTask {
    try {
        $existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
        if ($existingTask) {
            Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
            Write-Host "Removed existing scheduled task." -ForegroundColor Green
            return $true
        }
        return $false
    } catch {
        Write-Host ("Failed to remove scheduled task: {0}" -f $_.Exception.Message) -ForegroundColor Red
        return $false
    }
}

function Create-ScheduledTask {
    $intervalSeconds = Get-MonitorInterval
    try {
        # Reset daily usage when setting up monitoring
        Reset-DailyUsage
        
        $action = New-ScheduledTaskAction -Execute "PowerShell.exe" -Argument "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$MonitorScript`""
        $trigger = New-ScheduledTaskTrigger -Once -At (Get-Date) -RepetitionInterval (New-TimeSpan -Seconds $intervalSeconds) -RepetitionDuration (New-TimeSpan -Days 3650)
        $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RunOnlyIfNetworkAvailable:$false -DontStopOnIdleEnd
        $principal = New-ScheduledTaskPrincipal -UserId "SYSTEM" -LogonType ServiceAccount -RunLevel Highest
        Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $trigger -Settings $settings -Principal $principal -Description ("Self-Discipline monitor, checks every {0} seconds" -f $intervalSeconds)
        Write-Host ("Created scheduled task '{0}'." -f $TaskName) -ForegroundColor Green
        Write-Host ("Interval: {0} seconds" -f $intervalSeconds) -ForegroundColor Cyan
        Write-Host ("Script:   {0}" -f $MonitorScript) -ForegroundColor Cyan
        return $true
    } catch {
        Write-Host ("Failed to create scheduled task: {0}" -f $_.Exception.Message) -ForegroundColor Red
        return $false
    }
}

function Show-TaskStatus {
    try {
        $task = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
        if ($task) {
            $taskInfo = Get-ScheduledTaskInfo -TaskName $TaskName
            Write-Host ""
            Write-Host "=== Scheduled Task Status ===" -ForegroundColor Yellow
            Write-Host ("Name:   {0}" -f $task.TaskName) -ForegroundColor Cyan
            $stateColor = if ($task.State -eq "Ready") { 'Green' } else { 'Yellow' }
            Write-Host ("State:  {0}" -f $task.State) -ForegroundColor $stateColor
            Write-Host ("Last:   {0}" -f $taskInfo.LastRunTime) -ForegroundColor Cyan
            Write-Host ("Next:   {0}" -f $taskInfo.NextRunTime) -ForegroundColor Cyan
            $resultColor = if ($taskInfo.LastTaskResult -eq 0) { 'Green' } else { 'Red' }
            Write-Host ("Result: {0}" -f $taskInfo.LastTaskResult) -ForegroundColor $resultColor
            $trigger = $task.Triggers[0]
            if ($trigger.Repetition.Interval) {
                $interval = [System.Xml.XmlConvert]::ToTimeSpan($trigger.Repetition.Interval)
                Write-Host ("Interval: {0} seconds" -f $interval.TotalSeconds) -ForegroundColor Cyan
            }
        } else {
            Write-Host ("Scheduled task '{0}' not found." -f $TaskName) -ForegroundColor Red
        }
    } catch {
        Write-Host ("Failed to get task status: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
}

function Start-StopTask($action) {
    try {
        if ($action -eq "start") {
            Start-ScheduledTask -TaskName $TaskName
            Write-Host "Task started." -ForegroundColor Green
        } elseif ($action -eq "stop") {
            Stop-ScheduledTask -TaskName $TaskName
            Write-Host "Task stopped." -ForegroundColor Green
        }
    } catch {
        Write-Host ("Error when trying to {0} task: {1}" -f $action, $_.Exception.Message) -ForegroundColor Red
    }
}

Write-Host "Self-Discipline - Scheduler Setup" -ForegroundColor Green
Write-Host "================================" -ForegroundColor Green
Write-Host ""

if (-not (Test-IsAdmin)) {
    Write-Host "This script must be run as Administrator." -ForegroundColor Red
    Write-Host "Right-click PowerShell and select 'Run as administrator', then run this script again." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Press any key to exit..." -ForegroundColor Gray
    $null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")
    exit 1
}

if (-not (Test-Path $MonitorScript)) {
    Write-Host ("Monitor script not found: {0}" -f $MonitorScript) -ForegroundColor Red
    Write-Host "Ensure the file exists and try again." -ForegroundColor Yellow
    exit 1
}

if ($Remove) {
    Write-Host "Removing scheduled task..." -ForegroundColor Yellow
    if (Remove-ExistingTask) {
        Write-Host "Task removed." -ForegroundColor Green
    }
    exit 0
}

Show-TaskStatus


$existingTask = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
Write-Host ""; Write-Host "Setting up scheduled task..." -ForegroundColor Yellow
if ($existingTask) { Remove-ExistingTask | Out-Null }

if (Create-ScheduledTask) {
    Write-Host ""; Write-Host "Setup completed." -ForegroundColor Green
    Write-Host ("The monitor will run every {0} seconds." -f (Get-MonitorInterval)) -ForegroundColor Cyan
    Write-Host "You can view and manage this task in Task Scheduler." -ForegroundColor Cyan
    Write-Host ""; Write-Host "Helpful commands:" -ForegroundColor Yellow
    Write-Host ("- Get status: Get-ScheduledTask -TaskName '{0}'" -f $TaskName) -ForegroundColor Gray
    Write-Host ("- Run now:   Start-ScheduledTask -TaskName '{0}'" -f $TaskName) -ForegroundColor Gray
    Write-Host ("- Stop:      Stop-ScheduledTask -TaskName '{0}'" -f $TaskName) -ForegroundColor Gray
    Write-Host ("- Remove:    & '{0}' -Remove" -f $PSCommandPath) -ForegroundColor Gray
    Write-Host ""; Show-TaskStatus
} else {
    Write-Host ""; Write-Host "Setup failed." -ForegroundColor Red
    exit 1
}

Write-Host ""; Write-Host "Press any key to exit..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")