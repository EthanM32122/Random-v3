@echo off
cd /d "%~dp0"
echo Starting mock Blacket server on http://localhost:8080/
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-server.ps1"
pause
