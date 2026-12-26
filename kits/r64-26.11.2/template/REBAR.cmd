@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules;%ProgramFiles%\WindowsPowerShell\Modules"
echo Radeon Pro 5600M  /  Optional ReBAR recovery
echo.
echo   C  Check current settings or verify after restart
echo   E  Enable with a firmware-configured large BAR (administrator)
echo   R  Restore saved ReBAR settings (administrator)
echo   Q  Return
echo.
choice /C CERQ /N /M "Select C, E, R or Q: "
if errorlevel 4 exit /b 0
if errorlevel 3 goto restore
if errorlevel 2 goto enable
if errorlevel 1 goto check
exit /b 2
:enable
echo Only continue if your UEFI already enables ReBAR and AMD Software shows it disabled.
choice /C YN /N /M "Back up and change the three driver settings? [Y/N] "
if errorlevel 2 exit /b 0
if not errorlevel 1 exit /b 2
set "ACTION=Enable"
goto run
:restore
set "ACTION=Restore"
goto run
:check
set "ACTION=Check"
:run
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\ReBAR.ps1" -Action %ACTION%
set "KIT_EXIT=%ERRORLEVEL%"
echo Exit code: %KIT_EXIT%
pause
exit /b %KIT_EXIT%
