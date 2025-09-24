@echo off
title Self-Discipline - Test Mode
echo Starting test mode...
echo This will print detailed monitor information.
echo.
cd /d "%~dp0"
powershell.exe -NoProfile -WindowStyle Normal -ExecutionPolicy Bypass -File "scripts\Monitor.ps1" -TestMode
echo.
echo Test finished.
pause