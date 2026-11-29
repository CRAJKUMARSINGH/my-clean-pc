@echo off
title Installing Space Recovery Scheduler...

:: Check if already admin
net session >nul 2>&1
if %errorlevel% == 0 goto :run

:: Not admin — relaunch with UAC
echo  Requesting administrator rights...
powershell -Command "Start-Process '%~f0' -Verb RunAs"
exit /b

:run
echo.
echo  =========================================================
echo   Installing 10-Day Auto Space Recovery Schedule
echo  =========================================================
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-SpaceRecovery-Schedule.ps1"

echo.
echo  =========================================================
echo   Done! Press any key to close.
echo  =========================================================
pause >nul
