@echo off
rem Starts the launcher. ASCII only (cmd reads this file in the OEM code page).
setlocal
if not exist "%~dp0launcher.ps1" (
  echo.
  echo launcher.ps1 is missing next to launcher.cmd.
  echo The ZIP was probably opened without extracting it.
  echo Right-click the ZIP, choose "Extract All", then run launcher.cmd
  echo from the extracted folder.
  echo.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0launcher.ps1"
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
  echo.
  echo The launcher exited with code %RC%.
  echo If the window above shows an error, copy it into a GitHub issue.
  echo.
  pause
)
exit /b %RC%
