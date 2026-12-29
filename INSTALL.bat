@echo off
setlocal DisableDelayedExpansion
title NetFix FriendPack 2.2.2 - Install
set "BASE=%~dp0"
if exist "%SystemRoot%" (cd /d "%SystemRoot%")
set "ps=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "ps=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%BASE%scripts\NetFix.ps1" goto missing
"%ps%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%BASE%scripts\NetFix.ps1" -Action Install -Interactive
set "rc=%errorlevel%"
exit /b %rc%
:missing
echo Please extract the entire ZIP into a normal folder first.
pause
exit /b 2
