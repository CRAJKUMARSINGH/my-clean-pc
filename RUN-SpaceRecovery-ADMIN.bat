@echo off
title C Drive Space Recovery (Full Admin)
echo.
echo  =========================================================
echo   C DRIVE SPACE RECOVERY (FULL — Admin)
echo  =========================================================
echo.
echo  This window will request Admin access via UAC...
echo.

:: Re-launch self as administrator if not already elevated
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo  Requesting Admin rights...
    powershell -Command "Start-Process '%~f0' -Verb RunAs"
    exit /b
)

:: Now running as admin — run full script
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Recover-CDriveSpace.ps1" -AutoCleanJunk -SkipUninstallMenu -SkipLargeFiles

echo.
echo  =========================================================
echo   Full admin cleanup done!
echo  =========================================================
pause
