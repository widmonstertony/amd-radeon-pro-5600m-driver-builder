@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\Build-AMD5600MFalconPackage.ps1"
set "RESULT=%ERRORLEVEL%"
echo.
if not "%RESULT%"=="0" echo Build failed / 构建失败. Exit code: %RESULT%
if "%RESULT%"=="0" echo Build completed / 构建完成.
pause
exit /b %RESULT%
