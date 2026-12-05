@echo off
setlocal
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0Tools\Verify-Package.ps1"
set "KIT_EXIT=%ERRORLEVEL%"
echo Exit code: %KIT_EXIT%
pause
exit /b %KIT_EXIT%
