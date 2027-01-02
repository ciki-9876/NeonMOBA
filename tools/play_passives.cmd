@echo off
setlocal
cd /d "%~dp0.."
if not defined GODOT set "GODOT=%CD%\..\NeonR3\runtime\godot\Godot_v4.7-stable_win64.exe"
if not exist "%GODOT%" (
  echo Set GODOT to the full path of the Godot 4.7 executable.
  exit /b 1
)
if not exist ".godot\imported" (
  echo Run Godot --headless --import in this worktree first.
  exit /b 1
)
set "APPDATA=%CD%\.godot\passive-gm"
set "LOCALAPPDATA=%APPDATA%"
set "XDG_DATA_HOME=%APPDATA%"
set "HOME=%APPDATA%"
if not exist "%APPDATA%" mkdir "%APPDATA%"
if not exist "%APPDATA%" exit /b 1
if /i "%~1"=="--smoke" (
  start "" /b /wait /low "%GODOT%" --headless --path . --log-file "%APPDATA%\smoke.log" --script res://sim/smoke_passives.gd -- --gm
) else (
  start "" /b /wait /low "%GODOT%" --path . -- --gm
)
exit /b %errorlevel%
