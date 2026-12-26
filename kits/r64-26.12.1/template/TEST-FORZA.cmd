@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules;%ProgramFiles%\WindowsPowerShell\Modules"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Measure.ps1" -Game forzahorizon6.exe
set "KIT_EXIT=%ERRORLEVEL%"
echo Exit code: %KIT_EXIT%
pause
exit /b %KIT_EXIT%
