@echo off
title Fix Edge Passkey / Email Passcode Issue

:: Try to get admin rights
net session >nul 2>&1
if %errorlevel% == 0 goto :run

echo  Requesting administrator rights for full fix...
powershell -Command "Start-Process '%~f0' -Verb RunAs"
exit /b

:run
echo.
echo  =========================================================
echo   FIX: Edge wrongly using passkey for email passcodes
echo  =========================================================
echo.
echo  IMPORTANT: Please close Microsoft Edge before continuing!
echo.
pause

powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Fix-Edge-Passkey-Issue.ps1"

echo.
pause
