@echo off
cd /d "%~dp0"
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found here: %GODOT%
  echo Open this file in Notepad and change the path after GODOT=
  pause
  exit /b
)
echo Loading new models...
"%GODOT%" --headless --path . --import >nul 2>&1
start "" "%GODOT%" --path .
