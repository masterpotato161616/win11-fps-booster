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

"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0WinFPS.ps1" %*

echo.
echo   Press any key to close...
pause >nul
