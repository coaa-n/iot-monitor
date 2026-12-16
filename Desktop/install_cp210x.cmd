@echo off
setlocal EnableExtensions
rem IoT Monitor CP210x offline driver helper; launch via UAC from Setup.
rem Keep the original Silicon Labs INF/CAT/SYS files in this same folder.
set "DRV=%~dp0"
set "LOG=%DRV%cp210x_install.log"
>"%LOG%" echo IoT Monitor - CP210x driver installation
>>"%LOG%" echo Package folder: "%DRV%"

if not exist "%DRV%driver_ready.flag" (
  >>"%LOG%" echo ERROR: driver_ready.flag missing
  exit /b 2
)

rem A 32-bit cmd must use Sysnative; a 64-bit cmd uses System32.
set "PNP=%SystemRoot%\System32\pnputil.exe"
if exist "%SystemRoot%\Sysnative\pnputil.exe" set "PNP=%SystemRoot%\Sysnative\pnputil.exe"
if not exist "%PNP%" (
  >>"%LOG%" echo ERROR: pnputil.exe not found
  exit /b 3
)

set "FOUND_INF="
for /R "%DRV%" %%F in (*.inf) do set "FOUND_INF=1"
if not defined FOUND_INF (
  >>"%LOG%" echo ERROR: no INF file in the driver package
  exit /b 4
)

>>"%LOG%" echo Running "%PNP%" /add-driver "%DRV%*.inf" /subdirs /install
"%PNP%" /add-driver "%DRV%*.inf" /subdirs /install >>"%LOG%" 2>&1
set "DRIVER_EXIT=%ERRORLEVEL%"
>>"%LOG%" echo pnputil exit code: %DRIVER_EXIT%
exit /b %DRIVER_EXIT%
