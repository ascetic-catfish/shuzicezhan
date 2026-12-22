@echo off
setlocal
title TripoSR stop
cd /d %~dp0
call config.bat

rem Kill the local uvicorn service listening on LOCAL_PORT (tunnel dies with its window).
set FOUND=0
for /f "tokens=5" %%a in ('netstat -ano ^| findstr ":%LOCAL_PORT%" ^| findstr "LISTENING"') do (
  echo Killing PID %%a
  taskkill /PID %%a /F >nul 2>nul
  set FOUND=1
)
if "%FOUND%"=="0" echo No local service found on port %LOCAL_PORT%.
echo Remember to also close the tunnel window if it is open.
pause
