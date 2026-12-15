@echo off
title PC-Copy - Install apps from manifest via winget
echo.
echo  =========================================================
echo   PC-COPY INSTALL (run on the TARGET PC)
echo  =========================================================
echo.
echo  Installs every winget package listed in pc-copy-manifest.json.
echo  Already-installed apps are skipped. Safe to re-run.
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install-PC-Copy.ps1" %*

echo.
echo  =========================================================
echo   PC-Copy install finished. See log above / %LOCALAPPDATA%\MyCleanPC\pc-copy
echo  =========================================================
pause
