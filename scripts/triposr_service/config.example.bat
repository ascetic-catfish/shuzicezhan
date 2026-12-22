@echo off
rem ===== TripoSR local service configuration example =====
rem Copy this file to config.bat and edit the values below.
rem config.bat is gitignored so local secrets stay out of the repository.

rem ---- Existing TripoSR deployment (weights + py3.10 env + compiled torchmcubes) ----
set TRIPOSR_HOME=D:\triposr
set TSREPO_DIR=%TRIPOSR_HOME%\repo

rem ---- Access token (must match TRIPOSR_AUTH_TOKEN in the project .env) ----
set AUTH_TOKEN=

rem ---- Local service port ----
set LOCAL_PORT=7861

rem ---- SSH reverse tunnel to Server A (leave SSH_HOST as-is to test locally only) ----
rem After you fill these in, start.bat will also open the tunnel so the
rem cloud backend can reach this machine through 127.0.0.1:7861 on Server A.
set SSH_HOST=your-server-a-ip
set SSH_USER=root
set SSH_PORT=22
set REMOTE_PORT=7861
