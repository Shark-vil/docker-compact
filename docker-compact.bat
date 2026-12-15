@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0compact-docker.ps1"
set "result=%ERRORLEVEL%"
pause
exit /b %result%
