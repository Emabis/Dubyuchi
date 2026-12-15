@echo off
setlocal
cd /d "%~dp0"
set "stage=%TEMP%\Dubyuchi-%RANDOM%-%RANDOM%"
mkdir "%stage%" || exit /b 1
copy /b "asset-pack\game.tar.xz.00"+"asset-pack\game.tar.xz.01"+"asset-pack\game.tar.xz.02"+"asset-pack\game.tar.xz.03"+"asset-pack\game.tar.xz.04"+"asset-pack\game.tar.xz.05"+"asset-pack\game.tar.xz.06"+"asset-pack\game.tar.xz.07"+"asset-pack\game.tar.xz.08"+"asset-pack\game.tar.xz.09"+"asset-pack\game.tar.xz.10"+"asset-pack\game.tar.xz.11"+"asset-pack\game.tar.xz.12"+"asset-pack\game.tar.xz.13"+"asset-pack\game.tar.xz.14"+"asset-pack\game.tar.xz.15"+"asset-pack\game.tar.xz.16" "%stage%\game.tar.xz" >nul || goto fail
powershell -NoProfile -Command "if ((Get-FileHash -Algorithm SHA256 -LiteralPath (Join-Path $env:stage 'game.tar.xz')).Hash -ne '95e5d1cc1c49a07f042b74dc430705d255718965402dbef554ad29fe72217c41') { exit 1 }" || goto fail
tar -xf "%stage%\game.tar.xz" -C "%stage%" || goto fail
robocopy "%stage%\assets" "assets" /E /XC /XN /XO /NFL /NDL /NJH /NJS
if errorlevel 8 goto fail
rmdir /s /q "%stage%"
echo Assets installed. Open project.godot in Godot 4.7.
pause
exit /b 0
:fail
echo Install failed. Check all 17 game archive parts and try again.
pause
exit /b 1
