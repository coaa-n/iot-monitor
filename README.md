# IoT Monitor

**ESP32-based wireless sensor monitoring system**  
Bachelor's thesis project · Faculty of Technical Sciences, University of Novi Sad

![ESP32](https://img.shields.io/badge/Hardware-ESP32-E7352C) ![Python](https://img.shields.io/badge/Python-Desktop-3776AB) ![Flutter](https://img.shields.io/badge/Flutter-Android-02569B) ![MQTT](https://img.shields.io/badge/Protocol-MQTT-660066) ![Beta](https://img.shields.io/badge/Release-Beta-orange)

IoT Monitor is a local-network IoT system for monitoring temperature and relative humidity. It combines ESP32 sensor nodes, Wi-Fi and MQTT communication, a Windows desktop application and a Flutter-based Android application. The project covers embedded firmware, network communication, application development, device configuration and software packaging.

## Downloads

| Application | Version | Download |
| --- | --- | --- |
| Windows Desktop | 0.9.2 Beta | [EXE installer](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoT_Monitor_Setup_Beta_0.9.2.exe) |
| Android | 0.2.1 | [APK installer](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoT_Monitor_Android_0.2.1.apk) |
| ESP32 firmware | Factory image | [BIN file](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoTMonitor.factory.bin) |

[Release notes and all assets](https://github.com/coaa-n/iot-monitor/releases/tag/v0.9.2-beta)

Academic beta release for demonstration on a trusted local network.

## Features

- ESP32 sensor nodes with SHT3x temperature and humidity sensors over I²C.
- Wireless communication over Wi-Fi using MQTT.
- Real-time monitoring and historical data visualization.
- Configurable measurement intervals and optional ESP32 deep sleep.
- Device configuration and management through the desktop and mobile applications.
- Automatic broker discovery and local application synchronization.
- Windows installer and Android APK build workflows.

This repository contains the local-network (LAN) edition. The desktop-side services must be available for normal mobile monitoring; this edition is not a standalone cloud service.

## System architecture

```mermaid
flowchart LR
    S[SHT3x sensor] -->|I2C| E[ESP32 node]
    E <-->|Wi-Fi / MQTT| B[Local MQTT broker]
    B <--> D[Python desktop application]
    D <--> Y[Local sync server]
    Y <-->|LAN| M[Flutter Android application]
```

The ESP32 reads the sensor, publishes measurements over MQTT and supports configurable device operation. The desktop application provides the local monitoring environment. The Android application uses the local synchronization interface to access the system from a phone on the same network.

## Application screenshots

### Windows desktop application

#### Real-time monitoring

<p align="center">
  <img src="assets/images/desktop-dashboard.png" alt="Desktop dashboard" width="720">
</p>

#### Historical temperature and humidity graphs

<p align="center">
  <img src="assets/images/desktop-graphs.png" alt="Desktop graphs" width="720">
</p>

#### Device configuration and USB setup

| Device configuration | USB setup |
| --- | --- |
| <img src="assets/images/desktop-configuration.png" alt="Device configuration" width="340"> | <img src="assets/images/desktop-usb-setup.png" alt="USB setup" width="340"> |

#### Firmware installation and data export

| Firmware installation | Historical data export |
| --- | --- |
| <img src="assets/images/desktop-firmware.png" alt="Firmware installation" width="340"> | <img src="assets/images/desktop-export.png" alt="Data export" width="340"> |

### Android application

<p align="center">
  <img src="assets/images/android-dashboard.jpg" alt="Android dashboard" width="215">
  <img src="assets/images/android-graphs.jpg" alt="Android historical graphs" width="215">
</p>
<p align="center"><em>Real-time monitoring and historical graphs</em></p>

<p align="center">
  <img src="assets/images/android-pairing.jpg" alt="Wi-Fi sensor pairing" width="185">
  <img src="assets/images/android-configuration.jpg" alt="Android device configuration" width="185">
  <img src="assets/images/android-sync.jpg" alt="Desktop synchronization" width="185">
</p>
<p align="center"><em>Sensor pairing, device configuration and desktop synchronization</em></p>

### Hardware

<p align="center">
  <img src="assets/images/hardware.jpg" alt="ESP32 development board with SHT3x sensor" width="300">
</p>
<p align="center"><em>ESP32 wireless sensor node with an SHT3x temperature and humidity sensor</em></p>

## Repository structure

```text
IoT-Monitor/
├── Firmware/
│   └── Firmware.ino              # ESP32 firmware
├── Desktop/
│   ├── app.py                    # Desktop application
│   ├── sync_server.py            # Local synchronization service
│   ├── flash_worker.py           # Device flashing support
│   ├── firmware/                 # Firmware packaging manifest
│   ├── requirements-build.txt    # Build dependencies
│   ├── build_beta_installer.py   # Windows installer build script
│   ├── build_portable.py         # Portable build script
│   ├── IoT_Monitor_Beta.iss      # Inno Setup configuration
│   └── test_*.py                 # Desktop-side tests
├── Android/
│   ├── source/                   # Maintained Android source files
│   ├── app/                      # Flutter project used for builds
│   ├── NAPRAVI_APK.bat           # APK build and validation script
│   └── test_protocol.py          # Protocol tests
├── assets/
│   └── images/                   # Application and hardware screenshots
├── .gitignore
└── README.md
```

The Android build script copies maintained Dart, Kotlin, manifest, test and dependency files from `source/` into `app/`. Both directories are retained to preserve the existing build workflow.

## Hardware and technologies

| Layer | Technology |
| --- | --- |
| Embedded | ESP32, Arduino C++, SHT3x, I²C |
| Communication | Wi-Fi, MQTT, local networking |
| Desktop | Python, Windows |
| Mobile | Flutter, Dart, Android |
| Packaging | Windows installer scripts, Inno Setup, Flutter APK build |
| Version control | Git, GitHub |

## Getting started

For a quick demonstration, install the Windows application from Releases, connect an ESP32 sensor node over USB, install the firmware if needed and configure the node for your Wi-Fi network. Install the Android APK and pair the phone with the desktop application on the same LAN.

To build from source, follow the component-specific instructions below.

### Firmware

Open `Firmware/Firmware.ino` in Arduino IDE with ESP32 board support and the required libraries installed. Select the board and serial port corresponding to your hardware. Configure the device for your own Wi-Fi network and local MQTT environment. Do not use production credentials in source files.

### Windows desktop application

The `Desktop/` folder contains the source code, dependency file and build scripts. The existing Windows installer workflow is provided through `NAPRAVI_TEST_INSTALER.bat`; the portable build workflow is provided through `napravi_portable.bat`. Review the scripts and install the required build tools before running them.

Compiled firmware images and third-party driver archives are not tracked in Git. Obtain the appropriate driver from its official vendor and prepare the firmware artifact required by the desktop flashing workflow before building a complete installer. See the firmware preparation and driver scripts in `Desktop/`.

### Android application

On Windows, install the Flutter SDK and Android build toolchain, then ensure `flutter` is available on `PATH`.

From the repository root:

```powershell
cd Android
.\NAPRAVI_APK.bat
```

The script prepares the Flutter project, copies the application source files, resolves dependencies and runs:

```text
flutter analyze
flutter test
flutter build apk --release
```

If all steps succeed, it writes `IoT_Monitor_Android_0.2.1.apk` in the `Android/` directory and prints its SHA-256 hash.

## Testing and validation

The repository includes desktop synchronization, graph API and Android protocol test files. The Android build workflow also includes Flutter static analysis and unit/widget testing. No test pass count is claimed here without a recorded run for this repository version.

A separate hardware-based testing extension demonstrates custom AT commands over UART, manual serial testing, automated Python/pytest tests and MQTT end-to-end validation:

**[IoT Module Testing & Validation](https://github.com/coaa-n/iot-module-testing)**

That extension is a separate project and does not replace the original thesis firmware.

## Release versions

- Windows desktop: **0.9.2 Beta**
- Android: **0.2.1**

The release tag is `v0.9.2-beta`. See [GitHub Releases](https://github.com/coaa-n/iot-monitor/releases) for the distribution packages.

## Scope and limitations

- Designed for local-network monitoring rather than Internet-wide remote access.
- The mobile application depends on the local desktop-side services in this edition.
- Deep sleep trades continuous availability for reduced active time.
- Sensor measurements are not presented as laboratory-calibrated measurements.
- The setup access point uses a shared demonstration password and the local sync interface uses a five-character pairing code over HTTP. These are prototype mechanisms for trusted local networks, not production-grade security. Do not expose the sync interface to the Internet.
- Local credentials, private configuration, databases, build caches and generated packages should be excluded from source control.

## Author

Aleksandar Nikolic — Bachelor's thesis project, Faculty of Technical Sciences, University of Novi Sad.
