@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "PSModulePath=%SystemRoot%\System32\WindowsPowerShell\v1.0\Modules;%ProgramFiles%\WindowsPowerShell\Modules"
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Driver-Tool.ps1" -Action RestoreOfficial
set "KIT_EXIT=%ERRORLEVEL%"
echo Exit code: %KIT_EXIT%
pause
exit /b %KIT_EXIT%
