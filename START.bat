@echo off
setlocal DisableDelayedExpansion
chcp 65001 >nul
set "BASE=%~dp0"
if exist "%TEMP%" (cd /d "%TEMP%") else if exist "%SystemRoot%\Temp" (cd /d "%SystemRoot%\Temp")
:menu
cls
echo NetFix FriendPack 2.1.3 / Zapret 2.0.0 (Windows x64)
echo [1] Установить обход (или проверить установленную службу)
echo [2] Проверить работу обхода и доступность сайтов
echo [3] Настройки (профиль, автопоиск ТСПУ, DNS браузеров, обновления)
echo [4] Удалить NetFix и вернуть всё как было
echo [5] Обновить NetFix с GitHub (в 1 клик, с сохранением настроек)
echo [Q] Выход
choice /C 12345Q /N /M "Выбор: "
set "pick=%errorlevel%"
if "%pick%"=="1" goto ins
if "%pick%"=="2" goto chk
if "%pick%"=="3" goto opts
if "%pick%"=="4" goto undo
if "%pick%"=="5" goto upd
exit /b 0
:ins
call "%BASE%INSTALL.bat"
goto menu
:chk
call "%BASE%CHECK.bat"
goto menu
:opts
call "%BASE%OPTIONS.bat"
goto menu
:undo
call "%BASE%UNDO.bat"
goto menu
:upd
call "%BASE%UPDATE.bat"
goto menu
