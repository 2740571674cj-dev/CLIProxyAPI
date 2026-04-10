@echo off
setlocal
powershell -ExecutionPolicy Bypass -File "%~dp0start-all.ps1"
if errorlevel 1 (
  echo.
  echo Startup failed. See the message above for details.
  pause
)
