@echo off
setlocal
set "GODOT_EXE=%USERPROFILE%\Desktop\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT_EXE%" (
  echo Godot executable not found: "%GODOT_EXE%"
  echo Edit GODOT_EXE in start-game.cmd to match your Godot installation.
  pause
  exit /b 1
)
pushd "%~dp0" || exit /b 1
start "" "%GODOT_EXE%" --path "." --resolution 1280x720
popd
exit /b 0
