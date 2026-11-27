@echo off
rem Starts the launcher. ASCII only (cmd reads this file in the OEM code page).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0launcher.ps1"
