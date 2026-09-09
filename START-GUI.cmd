@echo off
setlocal
cd /d "%~dp0"
set "AMD5600M_EXTRA="
if /I "%~1"=="--smoke-test" set "AMD5600M_EXTRA=-SmokeTest"
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File "%~dp0scripts\Start-AMD5600M-GUI-2691.ps1" -InitialKitPath "%~dp0." %AMD5600M_EXTRA%
set "AMD5600M_EXIT=%ERRORLEVEL%"
if not "%AMD5600M_EXIT%"=="0" (
  echo.
  echo GUI failed to start. Startup log:
  echo %LOCALAPPDATA%\AMD5600MFalcon2691\GUI-STARTUP.log
  echo.
  if exist "%LOCALAPPDATA%\AMD5600MFalcon2691\GUI-STARTUP.log" type "%LOCALAPPDATA%\AMD5600MFalcon2691\GUI-STARTUP.log"
  echo.
  echo Please capture this window or send the log above. This window will remain open.
  pause
)
exit /b %AMD5600M_EXIT%
