param([switch]$TestMode = $false)

$PSVersionTable.PSVersion | Out-File -FilePath D:\ReturnCS\MyCodes\Self-discipline_StayFocus\logs\psver.txt

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path (Split-Path -Parent $scriptDir) "config\settings.json"
$usagePath = Join-Path (Split-Path -Parent $scriptDir) "logs\daily_usage.json"
$logPath = Join-Path (Split-Path -Parent $scriptDir) "logs\monitor.log"
$hostsPath = "$env:SystemRoot\System32\drivers\etc\hosts"

function Load-JsonSafely {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -ErrorAction Stop)
    } catch {
        Write-Log "ERROR" "Failed to parse JSON: $Path"
        return $null
    }
}

function Save-JsonSafely {
    param([object]$Object, [string]$Path)
    try {
        $Object | ConvertTo-Json -Depth 10 | Set-Content -LiteralPath $Path -Encoding UTF8
    } catch {
        Write-Log "ERROR" "Failed to write JSON: $Path. $($_.Exception.Message)"
    }
}

function Write-Log($level, $message) {
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $logEntry = "[$timestamp] [$level] $message"
    Add-Content -Path $logPath -Value $logEntry -Encoding UTF8
    if ($TestMode) { Write-Host $logEntry }
}


function Load-Config {
    $config = Load-JsonSafely -Path $configPath
    if (-not $config) {
        Write-Log "ERROR" "Config file not found or invalid: $configPath"
        exit 1
    }
    return $config
}

function Load-Usage {
    $usage = Load-JsonSafely -Path $usagePath
    $today = Get-Date -Format "yyyy-MM-dd"
    if (-not $usage) {
        $usage = @{
            date = $today
            programUsage = @()
            websiteBlocked = $false
            programsBlocked = $false
            lastReset = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
        }
        Save-JsonSafely -Object $usage -Path $usagePath
        return $usage
    }
    if ($usage.date -ne $today) {
        $usage.date = $today
        $usage.programUsage = @()
        $usage.websiteBlocked = $false
        $usage.programsBlocked = $false
        $usage.lastReset = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
        Save-JsonSafely -Object $usage -Path $usagePath
    }
    return $usage
}

function Get-TimeRestrictionState {
    param(
        [string]$StartHHmm,
        [string]$EndHHmm
    )
    try {
        $culture = [System.Globalization.CultureInfo]::InvariantCulture
        $startTime = [DateTime]::ParseExact($StartHHmm, 'HH:mm', $culture)
        $endTime   = [DateTime]::ParseExact($EndHHmm,   'HH:mm', $culture)
    } catch {
        return @{ Enabled = $true; InWindow = $false; CrossMidnight = $false; Error = "Invalid time format." }
    }

    $now = Get-Date
    $today = $now.Date
    $yesterday = $today.AddDays(-1)

    $startToday = $today.Add($startTime.TimeOfDay)
    $endToday   = $today.Add($endTime.TimeOfDay)
    $cross = $false
    if ($endToday -le $startToday) {
        $endToday = $today.AddDays(1).Add($endTime.TimeOfDay)
        $cross = $true
    }

    $inWindow = $false
    if ($cross) {
        $startY = $yesterday.Add($startTime.TimeOfDay)
        $endY = $today.Add($endTime.TimeOfDay)
        if ($now -ge $startY -and $now -lt $endY) { $inWindow = $true }
    }
    if (-not $inWindow) {
        if ($now -ge $startToday -and $now -lt $endToday) { $inWindow = $true }
    }

    return @{ Enabled = $true; InWindow = $inWindow; CrossMidnight = $cross; Error = $null }
}

function Test-TimeRestriction($config) {
    if (-not ($config.settings -and $config.settings.timeRestrictions -and $config.settings.timeRestrictions.enabled)) { return $false }
    $state = Get-TimeRestrictionState -StartHHmm $config.settings.timeRestrictions.blockStartTime -EndHHmm $config.settings.timeRestrictions.blockEndTime
    if ($state.Error) { Write-Log "ERROR" "Time restriction parse error: $($state.Error)"; return $false }
    return $state.InWindow
}

function Test-DailyTimeLimit($config, $usage) {
    if (-not ($config.settings -and $config.settings.dailyTimeLimit -and $config.settings.dailyTimeLimit.enabled)) { return $false }
    $totalMinutes = 0
    foreach ($program in $usage.programUsage) { $totalMinutes += [double]$program.totalMinutes }
    $maxMinutes = [double]($config.settings.dailyTimeLimit.maxHoursPerDay * 60)
    return ($totalMinutes -ge $maxMinutes)
}

function Monitor-Programs($config, $usage) {
    $blockedProcesses = @()
    $shouldBlock = (Test-TimeRestriction $config) -or (Test-DailyTimeLimit $config $usage)

    foreach ($program in $config.settings.blockedPrograms) {
        if (-not $program.enabled) { continue }
        $processName = $program.executable -replace '\.exe$', ''
        $processes = Get-Process -Name $processName -ErrorAction SilentlyContinue
        if ($processes) {
            Write-Log "INFO" ("Process detected: {0}" -f $program.name)
            $programUsage = $usage.programUsage | Where-Object { $_.programName -eq $program.executable }
            if (-not $programUsage) {
                $programUsage = @{
                    programName = $program.executable
                    totalMinutes = 0
                    sessions = @()
                }
                $usage.programUsage += $programUsage
            }
            if ($shouldBlock) {
                try {
                    $processes | Stop-Process -Force
                    Write-Log "WARNING" ("Terminated restricted process: {0}" -f $program.name)
                    $blockedProcesses += $program.name
                } catch {
                    Write-Log "ERROR" ("Failed to terminate {0}: {1}" -f $program.name, $_.Exception.Message)
                }
            } else {
                $intervalMinutes = [double]$config.settings.monitoring.checkIntervalSeconds / 60
                $programUsage.totalMinutes += $intervalMinutes
            }
        }
    }
    if ($blockedProcesses.Count -gt 0) {
        $usage.programsBlocked = $true
        Save-JsonSafely -Object $usage -Path $usagePath
    }
    return $blockedProcesses
}

function Block-Websites($config, $usage) {
    $shouldBlock = (Test-TimeRestriction $config) -or (Test-DailyTimeLimit $config $usage)
    
    # Check if there are any enabled websites to block
    $hasEnabledWebsites = $false
    foreach ($website in $config.settings.blockedWebsites) {
        if ($website.enabled) {
            $hasEnabledWebsites = $true
            break
        }
    }
    
    # Check if hosts file currently contains blocking
    $hostsContent = @()
    if (Test-Path -LiteralPath $hostsPath) { $hostsContent = Get-Content -LiteralPath $hostsPath }
    $marker = "# SelfDiscipline Block Start"
    $markerEnd = "# SelfDiscipline Block End"
    $currentlyBlocked = ($hostsContent -contains $marker)
    
    if ($shouldBlock -and $hasEnabledWebsites -and -not $usage.websiteBlocked) {
        $hostsEntries = @()
        foreach ($website in $config.settings.blockedWebsites) {
            if ($website.enabled) {
                $hostsEntries += ("127.0.0.1 {0}" -f $website.url)
                $hostsEntries += ("127.0.0.1 www.{0}" -f $website.url)
            }
        }
        if ($hostsEntries.Count -gt 0) {
            try {
                $backupPath = "$hostsPath.backup"
                if (-not (Test-Path -LiteralPath $backupPath)) {
                    Copy-Item -LiteralPath $hostsPath -Destination $backupPath -Force
                }
                $hostsContent = @()
                if (Test-Path -LiteralPath $hostsPath) { $hostsContent = Get-Content -LiteralPath $hostsPath }
                $marker = "# SelfDiscipline Block Start"
                $markerEnd = "# SelfDiscipline Block End"
                $newContent = @()
                $inBlock = $false
                foreach ($line in $hostsContent) {
                    if ($line -eq $marker) { $inBlock = $true; continue }
                    if ($line -eq $markerEnd) { $inBlock = $false; continue }
                    if (-not $inBlock) { $newContent += $line }
                }
                $newContent += $marker
                $newContent += $hostsEntries
                $newContent += $markerEnd
                Set-Content -LiteralPath $hostsPath -Value $newContent -Encoding ASCII
                
                # Verify the write was successful
                $verifyContent = Get-Content -LiteralPath $hostsPath -ErrorAction SilentlyContinue
                if ($verifyContent -and $verifyContent -contains $marker) {
                    $usage.websiteBlocked = $true
                    Save-JsonSafely -Object $usage -Path $usagePath
                    Write-Log "INFO" "Websites blocked via hosts file."
                    ipconfig /flushdns | Out-Null
                } else {
                    Write-Log "ERROR" "Failed to verify hosts file write - content may not have been written correctly."
                }
            } catch {
                Write-Log "ERROR" ("Failed to modify hosts file: {0}" -f $_.Exception.Message)
                Write-Log "ERROR" ("Exception details: {0}" -f $_.Exception.ToString())
            }
        }
    } elseif ((-not $shouldBlock -or -not $hasEnabledWebsites) -and ($usage.websiteBlocked -or $currentlyBlocked)) {
        # Unblock if: not in restriction time OR no enabled websites, AND (marked as blocked OR actually blocked in hosts)
        Unblock-Websites $usage
    }
}

function Unblock-Websites($usage) {
    try {
        $hostsContent = @()
        if (Test-Path -LiteralPath $hostsPath) { $hostsContent = Get-Content -LiteralPath $hostsPath }
        $marker = "# SelfDiscipline Block Start"
        $markerEnd = "# SelfDiscipline Block End"
        $newContent = @()
        $inBlock = $false
        foreach ($line in $hostsContent) {
            if ($line -eq $marker) { $inBlock = $true; continue }
            if ($line -eq $markerEnd) { $inBlock = $false; continue }
            if (-not $inBlock) { $newContent += $line }
        }
        Set-Content -LiteralPath $hostsPath -Value $newContent -Encoding ASCII
        $usage.websiteBlocked = $false
        Save-JsonSafely -Object $usage -Path $usagePath
        Write-Log "INFO" "Websites unblocked."
        ipconfig /flushdns | Out-Null
    } catch {
        Write-Log "ERROR" ("Failed to restore hosts file: {0}" -f $_.Exception.Message)
    }
}

function Show-Statistics($config, $usage) {
    if (-not $TestMode) { return }
    Write-Host "`n=== Today Stats ===" -ForegroundColor Yellow
    $totalMinutes = [double]0
    foreach ($program in $usage.programUsage) {
        $hours = [Math]::Floor([double]$program.totalMinutes / 60)
        $minutes = [Math]::Floor([double]$program.totalMinutes % 60)
        Write-Host ("{0}: {1}h {2}m" -f $program.programName, $hours, $minutes) -ForegroundColor Cyan
        $totalMinutes += [double]$program.totalMinutes
    }
    $totalHours = [Math]::Floor($totalMinutes / 60)
    $totalMins = [Math]::Floor($totalMinutes % 60)
    Write-Host ("Total: {0}h {1}m" -f $totalHours, $totalMins) -ForegroundColor Green
    if ($config.settings.dailyTimeLimit.enabled) {
        $remaining = ($config.settings.dailyTimeLimit.maxHoursPerDay * 60) - $totalMinutes
        if ($remaining -gt 0) {
            $remHours = [Math]::Floor($remaining / 60)
            $remMins = [Math]::Floor($remaining % 60)
            Write-Host ("Remaining: {0}h {1}m" -f $remHours, $remMins) -ForegroundColor Blue
        } else {
            Write-Host "Daily limit exceeded." -ForegroundColor Red
        }
    }
    $webColor = if ($usage.websiteBlocked) { 'Red' } else { 'Green' }
    $progColor = if ($usage.programsBlocked) { 'Red' } else { 'Green' }
    Write-Host ("Websites blocked: {0}" -f $usage.websiteBlocked) -ForegroundColor $webColor
    Write-Host ("Programs blocked this cycle: {0}" -f $usage.programsBlocked) -ForegroundColor $progColor
}

function Start-Monitoring {
    try {
        $config = Load-Config
        $usage = Load-Usage
        Write-Log "INFO" "Monitor cycle start."
        $blockedPrograms = Monitor-Programs $config $usage
        Block-Websites $config $usage
        Save-JsonSafely -Object $usage -Path $usagePath
        Show-Statistics $config $usage
        if ($blockedPrograms.Count -gt 0) {
            Write-Log "WARNING" ("Blocked programs this cycle: {0}" -f ($blockedPrograms -join ', '))
        }
        Write-Log "INFO" "Monitor cycle end."
    } catch {
        Write-Log "ERROR" ("Unexpected error in monitoring: {0}" -f $_.Exception.Message)
    }
}

if ($TestMode) {
    Write-Host "=== Self-Discipline Monitor - Test Mode ===" -ForegroundColor Green
    Write-Host ("Config: {0}" -f $configPath) -ForegroundColor Gray
    Write-Host ("Usage: {0}" -f $usagePath) -ForegroundColor Gray
    Write-Host ("Log:   {0}" -f $logPath) -ForegroundColor Gray
    Write-Host ""
}

Start-Monitoring

if ($TestMode) {
    Write-Host "`nTest finished." -ForegroundColor Green
}