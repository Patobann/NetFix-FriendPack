@echo off
setlocal DisableDelayedExpansion
chcp 65001 >nul
:menu
cls
echo NetFix FriendPack 2.1 / Zapret 2.0.0 (Windows x64)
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
call "%~dp0INSTALL.bat"
goto menu
:chk
call "%~dp0CHECK.bat"
goto menu
:opts
call "%~dp0OPTIONS.bat"
goto menu
:undo
call "%~dp0UNDO.bat"
goto menu
:upd
call "%~dp0UPDATE.bat"
goto menu
