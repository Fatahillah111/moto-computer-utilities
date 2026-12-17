@echo off
setlocal
set "APP=%~dp0MOTO-Computer-Utilities.ps1"
if not exist "%APP%" (
  echo MOTO Computer Utilities was not found beside this launcher.
  pause
  exit /b 1
)
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -STA -File "%APP%"
if errorlevel 1 (
  echo.
  echo The application exited with an error. Check the console output above.
  pause
)
endlocal
