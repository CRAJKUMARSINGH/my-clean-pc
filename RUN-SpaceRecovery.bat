@echo off
title C Drive Space Recovery
echo.
echo  =========================================================
echo   C DRIVE SPACE RECOVERY — Starting...
echo  =========================================================
echo.

:: Run the user-level script (no admin needed)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Recover-CDriveSpace-User.ps1"

echo.
echo  =========================================================
echo   Done! Press any key to close.
echo  =========================================================
pause >nul
