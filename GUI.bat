@echo off
setlocal DisableDelayedExpansion
chcp 65001 >nul
title NetFix FriendPack 2.3.0 - Графический интерфейс
set "BASE=%~dp0"
if exist "%SystemRoot%" (cd /d "%SystemRoot%")
set "ps=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "ps=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%BASE%scripts\NetFix.ps1" goto missing
if not exist "%BASE%scripts\NetFix.Gui.ps1" goto missing
"%ps%" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%BASE%scripts\NetFix.ps1" -Action Gui
set "rc=%errorlevel%"
exit /b %rc%
:missing
echo Please extract the entire ZIP into a normal folder first.
pause
exit /b 2
