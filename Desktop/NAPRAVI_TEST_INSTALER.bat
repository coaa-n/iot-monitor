@echo off
setlocal
chcp 65001 >nul
cd /d "%~dp0"
echo ===============================================
echo  IoT Monitor 0.9.2 Beta - Windows Setup Builder
echo ===============================================
where py >nul 2>&1
if %ERRORLEVEL% EQU 0 (
    py -3 build_beta_installer.py
) else (
    python build_beta_installer.py
)
if errorlevel 1 (
    echo.
    echo [GRESKA] Procitaj tekst iznad. Ne salji stari installer!
) else (
    echo.
    echo [USPEH] dist\setup\IoT_Monitor_Setup_Beta_0.9.2.exe
)
pause
