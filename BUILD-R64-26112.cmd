@echo off
setlocal EnableExtensions DisableDelayedExpansion
where py >nul 2>nul
if errorlevel 1 (
    python "%~dp0kits\r64-26.11.2\build.py" %*
) else (
    py -3 "%~dp0kits\r64-26.11.2\build.py" %*
)
exit /b %ERRORLEVEL%
