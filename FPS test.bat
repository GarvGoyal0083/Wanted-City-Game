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
echo Measuring. This takes about a minute. Please do not touch anything.
"%GODOT%" --path . --resolution 1920x1080 -s res://tools/fps_test.gd
type tools\fps_result.txt
pause
