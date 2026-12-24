@echo off
setlocal DisableDelayedExpansion
title NetFix FriendPack 2.1 - Install
set "ps=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "ps=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%~dp0scripts\NetFix.ps1" goto missing
"%ps%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\NetFix.ps1" -Action Install
set "rc=%errorlevel%"
echo.
if not "%rc%"=="0" echo NetFix exit code %rc%
pause
exit /b %rc%
:missing
echo Please extract the entire ZIP into a normal folder first.
pause
exit /b 2
