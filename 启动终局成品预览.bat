@echo off
pushd "%~dp0"
set "GODOT=%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64.exe"
if exist "%GODOT%" (
    start "" "%GODOT%" --path . -- --demo
) else (
    echo Godot 4.7.2 not found.
    pause
)
popd
