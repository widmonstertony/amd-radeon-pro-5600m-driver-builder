@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Start-AMD5600MToolkit.ps1"
set "RESULT=%ERRORLEVEL%"
echo.
if not "%RESULT%"=="0" echo Toolkit exited with an error / 工具运行出错. Exit code: %RESULT%
pause
exit /b %RESULT%
