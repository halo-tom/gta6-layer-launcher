@echo off
rem Starts the VIctory-NVIDIA launcher.
rem ASCII only (cmd reads this file in the OEM code page).
setlocal EnableExtensions
set "HERE=%~dp0"
set "PS1=%HERE%launcher.ps1"

if exist "%PS1%" goto run

rem The script may sit here under another name: an extraction tool or an
rem antivirus can rename launcher.ps1. Take the only .ps1 in this folder.
set "ALT="
set "COUNT=0"
for %%F in ("%HERE%*.ps1") do (
  if exist "%%~fF" (
    set "ALT=%%~fF"
    set /a COUNT+=1
  )
)
if "%COUNT%"=="1" if defined ALT goto runalt

rem The extension may have been dropped altogether: a file named launcher.
if exist "%HERE%launcher" goto runbare

echo.
echo launcher.ps1 is not next to this launcher.cmd.
echo.
echo this cmd is running from:
echo    %HERE%
echo.
echo what is in that folder:
dir /b "%HERE%"
echo.
echo what to do:
echo   1. Do not run launcher.cmd from inside a ZIP window (360, WinRAR,
echo      Explorer's ZIP view). Those run a temporary copy of this one file.
echo      Right-click the ZIP, "Extract All", then run launcher.cmd from
echo      the extracted folder.
echo   2. If the folder above has no launcher.ps1, an antivirus may have
echo      removed or renamed it. Restore it from quarantine, or extract the
echo      ZIP again.
echo   3. If you ran it as administrator, the window's folder may differ.
echo      Run it normally: a launcher does not need administrator rights.
echo.
pause
exit /b 1

:runalt
echo launcher.ps1 was not found; using:
echo    %ALT%
set "PS1=%ALT%"
goto run

:runbare
rem No extension at all: give PowerShell a .ps1 to run.
copy /y "%HERE%launcher" "%TEMP%\vic-nv-launcher.ps1" >nul
if errorlevel 1 goto notfound
set "PS1=%TEMP%\vic-nv-launcher.ps1"
goto run

:notfound
echo.
echo Could not start the launcher.
echo.
pause
exit /b 1

:run
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%PS1%"
set "RC=%ERRORLEVEL%"
if not "%RC%"=="0" (
  echo.
  echo The launcher exited with code %RC%.
  echo.
  pause
)
exit /b %RC%
