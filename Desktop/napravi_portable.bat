@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
echo ===============================================
echo IoT Monitor - pravljenje portable Windows paketa
 echo ===============================================
where py >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    py -3 build_portable.py
) else (
    python build_portable.py
)
if errorlevel 1 (
    echo.
    echo [GRESKA] Paket nije napravljen. Procitaj tekst iznad.
) else (
    echo.
    echo [USPEH] ZIP je u folderu dist.
)
pause
