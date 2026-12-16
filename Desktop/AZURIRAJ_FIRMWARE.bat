@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul
cd /d "%~dp0"

echo.
echo Priprema ESP32 firmwarea za IoT Monitor
echo.

if not exist "%~dp0azuriraj_firmware.py" (
    echo [GRESKA] Nedostaje azuriraj_firmware.py u Desktop folderu.
    goto greska
)

set "MERGED=%~1"
if not defined MERGED (
    echo U Arduino IDE-u otvori IoT_Node_Lokalni.ino.
    echo Izaberi Sketch - Export Compiled Binary.
    echo Zatim prevuci fajl koji se zavrsava na .merged.bin na ovaj prozor.
    echo.
    set /p "MERGED=Putanja do .merged.bin fajla: "
)
if not defined MERGED goto greska

set "MERGED=%MERGED:"=%"
if not exist "%MERGED%" (
    echo [GRESKA] Ne postoji izabrani fajl: "%MERGED%"
    goto greska
)

where py >nul 2>&1
if not errorlevel 1 (
    py -3 "%~dp0azuriraj_firmware.py" "%MERGED%"
) else (
    python "%~dp0azuriraj_firmware.py" "%MERGED%"
)
if errorlevel 1 goto greska

echo.
echo [OK] Novi firmware i manifest.json su pripremljeni.
echo.
choice /c DN /n /m "Da li sada da napravim novi Windows instalater? [D/N]: "
if errorlevel 2 goto kraj
if not exist "%~dp0NAPRAVI_TEST_INSTALER.bat" (
    echo [GRESKA] Nedostaje NAPRAVI_TEST_INSTALER.bat.
    goto greska
)
call "%~dp0NAPRAVI_TEST_INSTALER.bat"
goto kraj

:greska
echo.
echo Nista nemoj slati dok ne provjeris poruku o gresci.

:kraj
echo.
pause
endlocal
