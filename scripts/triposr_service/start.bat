@echo off
setlocal enabledelayedexpansion
title TripoSR service + tunnel (manual launch)
cd /d %~dp0

rem Nothing here is registered to auto-start on boot.
rem The service only exists while THIS window (and the service window) is open.

call config.bat

set "PYTHON=%TRIPOSR_HOME%\.env310\python.exe"
if not exist "%PYTHON%" (
  echo [ERROR] Python env not found: %PYTHON%
  pause & exit /b 1
)
if not exist "%TSREPO_DIR%\tsr" (
  echo [ERROR] TripoSR repo not found: %TSREPO_DIR%
  pause & exit /b 1
)

rem Reuse the old deployment's cached weights / rembg model, fully offline.
set "HF_HOME=%TRIPOSR_HOME%\models\huggingface"
set "U2NET_HOME=%TRIPOSR_HOME%\models\u2net"
set "HF_HUB_OFFLINE=1"
set "TRANSFORMERS_OFFLINE=1"
set "HF_HUB_DISABLE_SYMLINKS_WARNING=1"
set "PYTHONUTF8=1"
set "GRADIO_ANALYTICS_ENABLED=False"

echo ============================================
echo  TripoSR local launcher  (manual mode)
echo ============================================

echo [1/3] Starting local service on port %LOCAL_PORT% (GPU: RTX 4060) ...
start "TripoSR-service" cmd /k ""%PYTHON%" -m uvicorn app:app --host 127.0.0.1 --port %LOCAL_PORT% --app-dir "%~dp0" --timeout-keep-alive 300"

echo       Waiting for model to load (cached weights, usually under 1 minute) ...
set /a tries=0
:waitlocal
timeout /t 3 /nobreak >nul
curl -s -m 5 http://127.0.0.1:%LOCAL_PORT%/health 2>nul | findstr /c:"\"ready\": true" >nul && goto localok
set /a tries+=1
if !tries! geq 100 (
  echo [ERROR] Service not ready after 5 minutes. Check the TripoSR-service window for errors.
  pause & exit /b 1
)
echo       still loading ... (checked !tries! times)
goto waitlocal
:localok
curl -s -m 5 http://127.0.0.1:%LOCAL_PORT%/health 2>nul
echo.
echo       [OK] Local service READY on http://127.0.0.1:%LOCAL_PORT%

if "%SSH_HOST%"=="your-server-a-ip" (
  echo [2/3] Tunnel SKIPPED - config.bat still has the placeholder SSH host.
  echo       Local-only mode: the cloud server cannot reach you yet.
  echo       Fill in SSH_HOST / SSH_USER in config.bat to enable the tunnel.
  goto done
)

echo [2/3] Verifying reachability FROM Server A ...
ssh -p %SSH_PORT% %SSH_USER%@%SSH_HOST% "curl -s -m 5 http://127.0.0.1:%REMOTE_PORT%/health"
if errorlevel 1 (
  echo       [WARN] Server A cannot reach the service yet.
  echo       Check: SSH key installed on Server A? Correct SSH_USER/SSH_PORT in config.bat?
) else (
  echo       [OK] Server A CAN reach this machine through the tunnel.
)

echo [3/3] Opening SSH reverse tunnel. KEEP THIS WINDOW OPEN.
echo       Closing this window or Ctrl+C = service goes OFFLINE.
:tunnel
ssh -N -R 127.0.0.1:%REMOTE_PORT%:127.0.0.1:%LOCAL_PORT% -p %SSH_PORT% -o ServerAliveInterval=15 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes -o StrictHostKeyChecking=accept-new %SSH_USER%@%SSH_HOST%
echo.
echo [DISCONNECTED] Tunnel dropped. Retrying in 30 seconds (Ctrl+C to stop) ...
timeout /t 30 /nobreak >nul
goto tunnel

:done
echo.
echo ============================================
echo  [DONE] Local service is running for testing.
echo  Test:  curl -X POST http://127.0.0.1:%LOCAL_PORT%/generate -H "X-Auth-Token: %AUTH_TOKEN%" -F "file=@some_image.jpg" -o test.glb
echo  Close both windows (or run stop.bat) to go offline.
echo ============================================
pause
