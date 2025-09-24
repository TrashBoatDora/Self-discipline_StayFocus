@echo off
title Self-Discipline Assistant
chcp 65001 > nul
echo Starting Self-Discipline Assistant...
echo.
cd /d "%~dp0"
powershell.exe -NoProfile -WindowStyle Normal -ExecutionPolicy Bypass -File "ui\SettingsUI.ps1"
if %errorlevel% neq 0 (
    echo.
    echo Error occurred while running Self-Discipline Assistant.
    echo Please ensure:
    echo 1) PowerShell execution policy allows running scripts.
    echo 2) All files exist.
    echo.
    pause
)