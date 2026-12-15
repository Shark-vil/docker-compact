@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0path.ps1" Install
exit /b %ERRORLEVEL%
