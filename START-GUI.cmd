@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0scripts\AMD5600M-GUI.ps1"
if errorlevel 1 (
  echo.
  echo GUI failed to start. Please keep this window open and report the error above.
  echo GUI 启动失败，请保留上方错误信息。
  pause
)
exit /b %ERRORLEVEL%
