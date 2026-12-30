@echo off
cd /d "%~dp0.."
set "GODOT=%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Godot was not found here: %GODOT%
  echo Open this file in Notepad and change the path after GODOT=
  pause
  exit /b
)
if not exist build mkdir build
echo Taking pictures. The game opens by itself for a few minutes. Please do not touch it.
"%GODOT%" --headless --path . --import >nul 2>&1
"%GODOT%" --path . --resolution 1920x1080 --fixed-fps 30 --audio-driver Dummy -s res://tools/screenshots.gd > build\screenshots_log.txt 2>&1
echo Done. The pictures are in docs\screenshots.
