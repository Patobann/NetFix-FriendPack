@echo off
setlocal DisableDelayedExpansion
title NetFix FriendPack 2.1.3 - Options
set "BASE=%~dp0"
if exist "%TEMP%" (cd /d "%TEMP%") else if exist "%SystemRoot%\Temp" (cd /d "%SystemRoot%\Temp")
set "ps=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "ps=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%BASE%scripts\NetFix.ps1" goto missing
"%ps%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%BASE%scripts\NetFix.ps1" -Action Options -Interactive
set "rc=%errorlevel%"
exit /b %rc%
:missing
echo Please extract the entire ZIP into a normal folder first.
pause
exit /b 2
