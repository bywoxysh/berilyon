@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
echo Berilyon +58 Windows derleme hazirligi baslatiliyor...
echo Bu pencereyi kapatmayin. Ilk kurulum buyuk indirmeler yapabilir.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0DERLE-WINDOWS.ps1"
set "BERILYON_BUILD_EXIT=%ERRORLEVEL%"
if not "%BERILYON_BUILD_EXIT%"=="0" (
  echo.
  echo Derleme durdu. Masaustundeki Berilyon-Derleme gunluk dosyasini paylasin.
)
echo.
pause
exit /b %BERILYON_BUILD_EXIT%
