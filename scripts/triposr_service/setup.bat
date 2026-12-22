@echo off
setlocal
title TripoSR env check
cd /d %~dp0
call config.bat

rem One-time sanity check of the existing D:\triposr environment.
set "PYTHON=%TRIPOSR_HOME%\.env310\python.exe"

if not exist "%PYTHON%" (
  echo [ERROR] Python env missing: %PYTHON%
  pause & exit /b 1
)

"%PYTHON%" -c "import sys; print('python', sys.version.split()[0])"
"%PYTHON%" -c "import torch; print('torch', torch.__version__, 'cuda', torch.cuda.is_available())"
"%PYTHON%" -c "import torchmcubes; print('torchmcubes OK')"
"%PYTHON%" -c "import fastapi, uvicorn, multipart; print('fastapi/uvicorn/multipart OK')"
"%PYTHON%" -c "import sys; sys.path.insert(0, r'%TSREPO_DIR%'); import tsr; print('tsr OK')"
"%PYTHON%" -c "import trimesh, rembg; print('trimesh/rembg OK')"

echo.
echo [DONE] If all lines above end with OK, run start.bat.
pause
