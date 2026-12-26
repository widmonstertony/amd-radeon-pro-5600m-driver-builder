@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Radeon Pro 5600M - R6.4 + 26.11.2
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules;%ProgramFiles%\WindowsPowerShell\Modules"

:menu
echo.
echo Radeon Pro 5600M  /  Boot Camp R6.4 + AMD Adrenalin 26.11.2
echo.
echo   1  Install display driver and AMD Software 26.11.2
echo   2  Install display driver only
echo   3  Install or repair AMD Software 26.11.2
echo   4  Check installed driver after normal restart
echo   5  Restore previous display driver
echo   6  Restore official AMD R6.4 (requires original recovery ZIP)
echo   7  Verify offline package files
echo   8  ReBAR check, enable or restore (optional)
echo   Q  Exit
echo.
choice /C 12345678Q /N /M "Select 1-8 or Q: "
if errorlevel 9 exit /b 0
if errorlevel 8 goto rebar
if errorlevel 7 goto verify
if errorlevel 6 goto stock
if errorlevel 5 goto restore
if errorlevel 4 goto check
if errorlevel 3 goto software
if errorlevel 2 goto driver
if errorlevel 1 goto install
exit /b 2

:rebar
call "%~dp0REBAR.cmd"
goto menu

:install
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action Install
goto result
:driver
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action Install -DriverOnly
goto result
:software
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action RepairApp
goto result
:check
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action Check
goto result
:restore
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action Restore
goto result
:stock
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action RestoreOfficial
goto result
:verify
"%PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Verify-Package.ps1"
:result
echo Exit code: %ERRORLEVEL%
echo.
pause
goto menu
