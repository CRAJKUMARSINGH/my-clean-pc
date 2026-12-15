@echo off
title PC-Copy - Export installed apps to winget manifest
echo.
echo  =========================================================
echo   PC-COPY EXPORT (run on the REFERENCE PC)
echo  =========================================================
echo.
echo  Scans this PC for Browsers, PowerShell, AI tools and Dev tools,
echo  resolves winget IDs, and writes pc-copy-manifest.json.
echo.

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0Export-PC-Copy.ps1" %*

echo.
echo  Done. Copy the whole pc-copy folder to the target PC
echo  and run Install-PC-Copy.bat there.
pause
