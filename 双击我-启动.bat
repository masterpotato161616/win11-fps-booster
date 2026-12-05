@echo off
chcp 65001 >nul
title WinFPS by Masterpotato
setlocal

net session >nul 2>&1
if not "%errorlevel%"=="0" (
    echo.
    echo   Requesting administrator privileges...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)

set "PS=powershell"
where pwsh >nul 2>&1 && set "PS=pwsh"

set "WINFPS_LAUNCHER=1"
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinFPS.ps1" %*

if errorlevel 1 (
    echo.
    echo   Something went wrong. Press any key to close...
    pause >nul
)