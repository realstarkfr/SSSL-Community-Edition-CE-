@echo off
setlocal
if not exist "%~dp0windows\Register-SSSL.ps1" (
  echo Missing windows\Register-SSSL.ps1. Extract the whole ZIP first.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy RemoteSigned -File "%~dp0windows\Register-SSSL.ps1" %*
set "result=%errorlevel%"
if not "%result%"=="0" echo Setup failed. Read the error above and START-HERE.txt.
pause
exit /b %result%
