@echo off
setlocal
chcp 65001 > nul

:menu
cls
echo ==============================
echo      FFmpeg Toolkit Menu
echo ==============================
echo 1=img2video
echo 2=add_audio
echo 3=mute
echo 4=loop
echo 5=compress
echo 6=shorts
echo 0=exit
echo ==============================
set /p choice=Enter option (0-6): 

if "%choice%"=="1" goto img2video
if "%choice%"=="2" goto add_audio
if "%choice%"=="3" goto mute
if "%choice%"=="4" goto loop
if "%choice%"=="5" goto compress
if "%choice%"=="6" goto shorts
if "%choice%"=="0" goto end

echo Invalid option, please enter 0-6.
pause
goto menu

:img2video
powershell -ExecutionPolicy Bypass -File "%~dp0tools\img2video.ps1"
pause
goto menu

:add_audio
powershell -ExecutionPolicy Bypass -File "%~dp0tools\add_audio.ps1"
pause
goto menu

:mute
powershell -ExecutionPolicy Bypass -File "%~dp0tools\mute.ps1"
pause
goto menu

:loop
powershell -ExecutionPolicy Bypass -File "%~dp0tools\loop.ps1"
pause
goto menu

:compress
powershell -ExecutionPolicy Bypass -File "%~dp0tools\compress.ps1"
pause
goto menu

:shorts
powershell -ExecutionPolicy Bypass -File "%~dp0tools\shorts.ps1"
pause
goto menu

:end
endlocal
exit /b 0
