@echo off
setlocal
cd /d "%~dp0"
where py >nul 2>&1
if %ERRORLEVEL% EQU 0 (
  py -3 preuzmi_cp210x.py
) else (
  python preuzmi_cp210x.py
)
echo.
pause
