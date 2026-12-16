@echo off
setlocal enableextensions
chcp 65001 >nul
pushd "%~dp0"

echo =======================================================
echo    IOT MONITOR ANDROID - BUILD APK 0.2.1 - GRAFICI I STATUS FIX
echo =======================================================
echo.
where flutter >nul 2>nul
if errorlevel 1 (
  echo [GRESKA] Flutter nije u PATH.
  goto fail
)

if not exist "source\android\app\src\main\AndroidManifest.xml" (
  echo [GRESKA] Nedostaje source\android\app\src\main\AndroidManifest.xml
  goto fail
)
if not exist "source\android\app\src\main\kotlin\com\iotmonitor\iot_monitor_mobile\MainActivity.kt" (
  echo [GRESKA] Nedostaje source\android\app\src\main\kotlin\com\iotmonitor\iot_monitor_mobile\MainActivity.kt
  goto fail
)
findstr /C:"android.permission.INTERNET" "source\android\app\src\main\AndroidManifest.xml" >nul
if errorlevel 1 (
  echo [GRESKA] AndroidManifest.xml nema INTERNET dozvolu.
  goto fail
)

if not exist "app\android\app\src\main\AndroidManifest.xml" (
  echo [1/4] Kreiram Android projekat...
  call flutter create --platforms=android --org com.iotmonitor --project-name iot_monitor_mobile app
  if errorlevel 1 goto fail
)

echo [2/4] Dodajem IoT Monitor kod i Android mrezne dozvole...
copy /Y "source\pubspec.yaml" "app\pubspec.yaml" >nul
if errorlevel 1 goto fail
if exist "app\test\widget_test.dart" del /Q "app\test\widget_test.dart"
xcopy "source\lib\*" "app\lib\" /E /Y /I >nul
if errorlevel 2 goto fail
xcopy "source\test\*" "app\test\" /E /Y /I >nul
if errorlevel 2 goto fail
copy /Y "source\android\app\src\main\AndroidManifest.xml" "app\android\app\src\main\AndroidManifest.xml" >nul
if errorlevel 1 goto fail
if not exist "app\android\app\src\main\kotlin\com\iotmonitor\iot_monitor_mobile" mkdir "app\android\app\src\main\kotlin\com\iotmonitor\iot_monitor_mobile"
copy /Y "source\android\app\src\main\kotlin\com\iotmonitor\iot_monitor_mobile\MainActivity.kt" "app\android\app\src\main\kotlin\com\iotmonitor\iot_monitor_mobile\MainActivity.kt" >nul
if errorlevel 1 goto fail
findstr /C:"android.permission.INTERNET" "app\android\app\src\main\AndroidManifest.xml" >nul
if errorlevel 1 (
  echo [GRESKA] INTERNET dozvola nije kopirana u Android projekat.
  goto fail
)
echo [OK] INTERNET i HTTP LAN dozvole ubacene.

cd app
call flutter pub get
if errorlevel 1 goto fail

echo [3/4] Proveravam Dart kod...
call flutter analyze
if errorlevel 1 goto fail
call flutter test
if errorlevel 1 goto fail

echo [4/4] Pravim release APK...
call flutter build apk --release
if errorlevel 1 goto fail

copy /Y "build\app\outputs\flutter-apk\app-release.apk" "..\IoT_Monitor_Android_0.2.1.apk" >nul
if errorlevel 1 goto fail
cd ..
echo.
echo [USPEH] IoT_Monitor_Android_0.2.1.apk
certutil -hashfile "IoT_Monitor_Android_0.2.1.apk" SHA256
popd
pause
exit /b 0

:fail
popd
echo.
echo [GRESKA] Build nije zavrsen - pogledaj ispis iznad.
pause
exit /b 1
