@echo off
setlocal
cd /d "%~dp0\.."
where pwsh.exe >nul 2>nul
if errorlevel 1 (
  echo PowerShell 7 gerekli. ONCE-OKU-WINDOWS.txt dosyasini okuyun.
  pause
  exit /b 1
)
pwsh.exe -NoProfile -File "%~dp0build-flutter-windows.ps1" %*
if errorlevel 1 (
  echo.
  echo Derleme tamamlanamadi. Yukaridaki hata bilgisini Codex'e gonderin.
  pause
  exit /b 1
)
echo.
echo Derleme tamamlandi. Kurulum dosyasi dist-release\flutter\windows altinda.
explorer.exe "%cd%\dist-release\flutter\windows"
pause
