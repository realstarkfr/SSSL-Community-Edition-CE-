@echo off
call "%~dp0Setup-SSSL-Windows.cmd" -Unregister
exit /b %errorlevel%
