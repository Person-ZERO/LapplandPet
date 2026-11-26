@echo off
cd /d "%~dp0"
if not exist "%~dp0dist\LapplandPet.exe" (
  echo 找不到 dist\LapplandPet.exe，这个压缩包可能不完整
  echo 如果拿到的是源码目录，请先运行 powershell -ExecutionPolicy Bypass -File scripts\build.ps1
  pause
  exit /b 1
)
start "" "%~dp0dist\LapplandPet.exe"
exit /b 0
