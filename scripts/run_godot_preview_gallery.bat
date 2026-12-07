@echo off
setlocal
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0preview_venue.ps1" -Venue gallery %*
set "exitCode=%errorlevel%"
if not "%exitCode%"=="0" pause
exit /b %exitCode%
