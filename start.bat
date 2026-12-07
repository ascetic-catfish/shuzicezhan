@echo off
setlocal
cd /d "%~dp0"
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\start.ps1" %*
if errorlevel 1 (
  echo.
  echo Startup failed. Review data\backend.err.log and data\frontend.err.log.
  pause
  exit /b 1
)
endlocal

