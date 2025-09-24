param(
    [int]$Days = 1
)

# Paths
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$rootDir = Split-Path -Parent $scriptDir
$usagePath = Join-Path $rootDir "logs\daily_usage.json"
$configPath = Join-Path $rootDir "config\settings.json"

function Load-JsonSafely {
    param(
        [string]$Path
    )
    if (-not (Test-Path -LiteralPath $Path)) { return $null }
    try {
        return (Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -ErrorAction Stop)
    } catch {
        Write-Host "Failed to parse JSON: $Path" -ForegroundColor Red
        return $null
    }
}

function Format-Minutes {
    param([int]$minutes)
    if ($minutes -lt 0) { $minutes = 0 }
    $hours = [Math]::Floor($minutes / 60)
    $mins = $minutes % 60
    if ($hours -gt 0) { return ("{0}h {1}m" -f $hours, $mins) }
    return ("{0}m" -f $mins)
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
        return @{ Enabled = $true; InWindow = $false; CrossMidnight = $false; Error = "Invalid time format. Use HH:mm." }
    }

    $now = Get-Date
    $today = $now.Date
    $yesterday = $today.AddDays(-1)

    $startToday = $today.Add($startTime.TimeOfDay)
    $endToday   = $today.Add($endTime.TimeOfDay)
    $cross = $false
    if ($endToday -le $startToday) {
        # crosses midnight
        $endToday = $today.AddDays(1).Add($endTime.TimeOfDay)
        $cross = $true
    }

    # Also consider yesterday's window if crossing midnight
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

function Show-TodayStatistics {
    $config = Load-JsonSafely -Path $configPath
    $usage = Load-JsonSafely -Path $usagePath

    if (-not $usage) {
        Write-Host "Usage log file not found: $usagePath" -ForegroundColor Red
        return
    }

    Write-Host ("=== Today Usage ({0}) ===" -f $usage.date) -ForegroundColor Yellow
    Write-Host ""

    if (-not $usage.programUsage -or $usage.programUsage.Count -eq 0) {
        Write-Host "No monitored programs used today." -ForegroundColor Green
    } else {
        $totalMinutes = 0
        foreach ($program in $usage.programUsage) {
            $programName = ($program.programName -replace '\.exe$', '')
            $timeStr = Format-Minutes -minutes ([int]$program.totalMinutes)
            Write-Host ("{0}: {1}" -f $programName, $timeStr) -ForegroundColor Cyan
            $totalMinutes += [int]$program.totalMinutes
        }

        Write-Host ""
        Write-Host ("Total: {0}" -f (Format-Minutes -minutes $totalMinutes)) -ForegroundColor Green

        if ($config -and $config.settings -and $config.settings.dailyTimeLimit -and $config.settings.dailyTimeLimit.enabled) {
            $limitMinutes = [int]($config.settings.dailyTimeLimit.maxHoursPerDay * 60)
            if ($limitMinutes -gt 0) {
                $remaining = $limitMinutes - $totalMinutes
                Write-Host ("Daily limit: {0}" -f (Format-Minutes -minutes $limitMinutes)) -ForegroundColor Blue
                if ($remaining -gt 0) {
                    Write-Host ("Remaining: {0}" -f (Format-Minutes -minutes $remaining)) -ForegroundColor Blue
                } else {
                    Write-Host "Daily limit exceeded." -ForegroundColor Red
                }
                $percentage = [double]0
                if ($limitMinutes -gt 0) { $percentage = [Math]::Round(($totalMinutes / [double]$limitMinutes) * 100, 1) }
                $color = if ($percentage -gt 100) { 'Red' } elseif ($percentage -gt 80) { 'Yellow' } else { 'Green' }
                Write-Host ("Usage: {0}%" -f $percentage) -ForegroundColor $color
            } else {
                Write-Host "Daily limit is enabled but set to 0." -ForegroundColor Yellow
            }
        } else {
            Write-Host "Daily limit: not enabled." -ForegroundColor Gray
        }
    }

    Write-Host ""
    $webBlocked = if ($usage.websiteBlocked) { 'Blocked' } else { 'Not blocked' }
    $progBlocked = if ($usage.programsBlocked) { 'Blocked' } else { 'Not blocked' }
    $webColor = if ($usage.websiteBlocked) { 'Red' } else { 'Green' }
    $progColor = if ($usage.programsBlocked) { 'Red' } else { 'Green' }
    Write-Host ("Websites: {0}" -f $webBlocked) -ForegroundColor $webColor
    Write-Host ("Programs: {0}" -f $progBlocked) -ForegroundColor $progColor

    if ($config -and $config.settings -and $config.settings.timeRestrictions) {
        Write-Host ""
        Write-Host "=== Restriction Settings ===" -ForegroundColor Yellow
        if ($config.settings.timeRestrictions.enabled) {
            $startTime = $config.settings.timeRestrictions.blockStartTime
            $endTime = $config.settings.timeRestrictions.blockEndTime
            Write-Host ("Time window: {0} - {1}" -f $startTime, $endTime) -ForegroundColor Blue
            $state = Get-TimeRestrictionState -StartHHmm $startTime -EndHHmm $endTime
            if ($state.Error) {
                Write-Host $state.Error -ForegroundColor Red
            } else {
                $status = if ($state.InWindow) { 'IN restricted window' } else { 'Allowed now' }
                $statusColor = if ($state.InWindow) { 'Red' } else { 'Green' }
                $crossTxt = if ($state.CrossMidnight) { 'Yes' } else { 'No' }
                Write-Host ("Crosses midnight: {0}" -f $crossTxt) -ForegroundColor Gray
                Write-Host ("Current state: {0}" -f $status) -ForegroundColor $statusColor
            }
        } else {
            Write-Host "Time window: disabled" -ForegroundColor Gray
        }
    }
}

# Main
Clear-Host
Write-Host "Self-Discipline - Usage Stats" -ForegroundColor Green
Write-Host "================================" -ForegroundColor Green
Write-Host ""

Show-TodayStatistics

if ($Days -gt 1) {
    Write-Host "Weekly trend is not implemented yet." -ForegroundColor Gray
}

Write-Host ""
Write-Host "Press any key to exit..." -ForegroundColor Gray
$null = $Host.UI.RawUI.ReadKey("NoEcho,IncludeKeyDown")