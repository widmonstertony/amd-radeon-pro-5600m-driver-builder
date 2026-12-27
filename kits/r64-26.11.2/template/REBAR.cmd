@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules;%ProgramFiles%\WindowsPowerShell\Modules"
echo Radeon Pro 5600M  /  Optional ReBAR recovery
echo.
echo   C  Check current settings or verify after restart
echo   E  Enable with a firmware-configured large BAR (administrator)
echo   T  Test SAM on R6.4 for an 8 GiB BAR with flags 1/1/0 (experimental)
echo   R  Restore saved ReBAR settings (administrator)
echo   Q  Return
echo.
choice /C CERTQ /N /M "Select C, E, R, T or Q: "
if errorlevel 5 exit /b 0
if errorlevel 4 goto test
if errorlevel 3 goto restore
if errorlevel 2 goto enable
if errorlevel 1 goto check
exit /b 2
:test
echo Experimental. This may affect workstation features. Keep your current R6.4 kernel.
echo Only for disabled SAM after a confirmed ControlMode reset. Use R to undo.
choice /C YN /N /M "Back up four values and test DisableWorkstation=1 plus ReBAR flags? [Y/N] "
if errorlevel 2 exit /b 0
if not errorlevel 1 exit /b 2
set "ACTION=TestSAM"
goto run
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
