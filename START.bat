@echo off
setlocal DisableDelayedExpansion
chcp 65001 >nul
title NetFix FriendPack 2.3.0 - Меню и интерфейс
set "BASE=%~dp0"
if exist "%SystemRoot%" (cd /d "%SystemRoot%")
if not exist "%BASE%scripts\NetFix.ps1" goto missing
if /I "%~1"=="--cli" goto menu
set "ps=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "ps=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if exist "%BASE%scripts\NetFix.Gui.ps1" (
    "%ps%" -NoLogo -NoProfile -STA -ExecutionPolicy Bypass -File "%BASE%scripts\NetFix.ps1" -Action Gui
    if not errorlevel 1 exit /b 0
)
:menu
cls
echo NetFix FriendPack 2.3.0 / Zapret 2.0.0 (Windows x64)
echo [1] Установить обход (или проверить установленную службу)
echo [2] Проверить работу обхода и доступность сайтов
echo [3] Настройки (профиль, автопоиск ТСПУ, DNS браузеров, обновления)
echo [4] Удалить NetFix и вернуть всё как было
echo [5] Обновить NetFix с GitHub (в 1 клик, с сохранением настроек)
echo [6] Открыть графический интерфейс (GUI)
echo [Q] Выход
choice /C 123456Q /N /M "Выбор: "
set "pick=%errorlevel%"
if "%pick%"=="1" goto ins
if "%pick%"=="2" goto chk
if "%pick%"=="3" goto opts
if "%pick%"=="4" goto undo
if "%pick%"=="5" goto upd
if "%pick%"=="6" goto gui
exit /b 0
:ins
call "%%BASE%%INSTALL.bat"
goto menu
:chk
call "%%BASE%%CHECK.bat"
goto menu
:opts
call "%%BASE%%OPTIONS.bat"
goto menu
:undo
call "%%BASE%%UNDO.bat"
goto menu
:upd
call "%%BASE%%UPDATE.bat"
goto menu
:gui
call "%%BASE%%GUI.bat"
goto menu
:missing
echo Please extract the entire ZIP into a normal folder first.
pause
exit /b 2
