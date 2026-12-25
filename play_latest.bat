@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "BRANCH="
for /f "delims=" %%B in ('git branch --show-current') do set "BRANCH=%%B"
if "%BRANCH%"=="juice-local" goto launch
rem juice already contains design and implement: update it in place and play.
if "%BRANCH%"=="juice" (
  git pull --ff-only origin juice || (echo [!] 최신본을 받지 못해 지금 있는 버전으로 실행합니다. & pause)
  goto launch
)
echo ========================================================
echo   🕊️ 구구단 — 3-AI 최신 통합 빌드 동기화 및 실행
echo ========================================================
git fetch --all --prune
git checkout main
git pull origin main --ff-only
rem juice goes first: it already contains the other two, so the board file does not conflict.
git merge origin/juice --no-edit || (git merge --abort & echo [!] juice 병합 충돌 - 수동 확인 필요 & pause & exit /b 1)
git merge origin/design --no-edit || (git merge --abort & echo [!] design 병합 충돌 - 수동 확인 필요 & pause & exit /b 1)
git merge origin/implement --no-edit || (git merge --abort & echo [!] implement 병합 충돌 - 수동 확인 필요 & pause & exit /b 1)

echo.
echo ✅ design + implement + juice 최신 통합 완료! 게임을 실행합니다...
:launch
rem Re-import changed models and textures first; running the game directly keeps the old ones.
echo Importing changed assets...
"C:\Users\john9\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" --headless --path "." --import
"C:\Users\john9\Downloads\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64.exe" --path "."
