@echo off
rem GTA VI launcher (larp) - starts the WPF UI without a console window
cd /d "%~dp0"
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0launcher.ps1"
exit /b 0
