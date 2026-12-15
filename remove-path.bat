@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0path.ps1" Remove
exit /b %ERRORLEVEL%
