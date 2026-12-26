@echo off
chcp 65001 >nul
cd /d "%~dp0"
rem 새로 넣은 동물 모델을 읽은 뒤, 비둘기 옆에 세워 보는 창을 띄운다.
echo Importing new models...
"C:\Users\john9\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" --headless --path "." --import
"C:\Users\john9\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" --path "." res://tools/companion_check.tscn
