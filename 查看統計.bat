@echo off
title Self-Discipline - Show Stats
echo Opening usage stats...
echo.
cd /d "%~dp0"
powershell.exe -NoProfile -WindowStyle Normal -ExecutionPolicy Bypass -File "scripts\ShowStats.ps1"
if %errorlevel% neq 0 (
    echo.
    echo Error occurred while showing stats.
    pause
)