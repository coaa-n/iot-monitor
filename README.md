\# IoT Monitor



\*\*ESP32-based wireless sensor monitoring system\*\*  

\*Bachelor's thesis project\*



!\[ESP32](https://img.shields.io/badge/Hardware-ESP32-E7352C)

!\[Python](https://img.shields.io/badge/Python-Desktop-3776AB)

!\[Flutter](https://img.shields.io/badge/Flutter-Android-02569B)

!\[Dart](https://img.shields.io/badge/Language-Dart-0175C2)

!\[C++](https://img.shields.io/badge/Language-C%2B%2B-00599C)

!\[MQTT](https://img.shields.io/badge/Protocol-MQTT-660066)

!\[Release](https://img.shields.io/badge/Release-Beta-orange)



IoT Monitor is a local-network IoT system for monitoring \*\*temperature\*\* and \*\*relative humidity\*\* using ESP32-based wireless sensor nodes.



The project combines:



\- \*\*ESP32 + SHT3x\*\* embedded sensor nodes

\- \*\*Wi-Fi + MQTT\*\* communication

\- a \*\*Python desktop application\*\*

\- a \*\*Flutter Android application\*\*

\- device setup, monitoring, synchronization and firmware update workflows



\---



\## Downloads



| Application | Version | Download |

|---|---|---|

| Windows Desktop | 0.9.2 Beta | \[Download EXE](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoT\_Monitor\_Setup\_Beta\_0.9.2.exe) |

| Android App | 0.2.1 | \[Download APK](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoT\_Monitor\_Android\_0.2.1.apk) |

| ESP32 Firmware | Factory image | \[Download BIN](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoTMonitor.factory.bin) |



\[View all releases](https://github.com/coaa-n/iot-monitor/releases)



\---



\## Key Features



\### Embedded firmware

\- ESP32-based wireless sensor node

\- SHT3x temperature and humidity sensing over I2C

\- Wi-Fi and MQTT communication

\- Configurable measurement interval

\- Optional deep sleep mode

\- Persistent local configuration

\- USB and Wi-Fi provisioning



\### Desktop application

\- Real-time monitoring of multiple nodes

\- Temperature and humidity history

\- Graph visualization

\- Sensor configuration

\- Firmware flashing over USB

\- Measurement export

\- Local sync service for Android



\### Android application

\- Real-time monitoring

\- Historical graphs

\- Sensor pairing over Wi-Fi

\- Desktop synchronization

\- Remote device configuration

\- Mobile access on the same LAN



\---



\## System Architecture



```mermaid

flowchart LR

&#x20;   S\[SHT3x sensor] -->|I2C| E\[ESP32 node]

&#x20;   E <-->|Wi-Fi / MQTT| B\[Local MQTT broker]

&#x20;   B <--> D\[Python desktop application]

&#x20;   D <--> Y\[Local sync server]

&#x20;   Y <-->|HTTP / LAN| M\[Flutter Android application]

```



The ESP32 reads temperature and humidity data from the SHT3x sensor and publishes measurements via MQTT.



The desktop application acts as the local monitoring center, while the Android application connects through the desktop-side sync interface on the same local network.



\---



\## Screenshots



\### Desktop application



\#### Dashboard

!\[Desktop dashboard](assets/images/desktop-dashboard.png)



\#### Historical graphs

!\[Desktop graphs](assets/images/desktop-graphs.png)



\#### Configuration and USB setup



| Configuration | USB setup |

|---|---|

| !\[Desktop configuration](assets/images/desktop-configuration.png) | !\[Desktop USB setup](assets/images/desktop-usb-setup.png) |



\#### Firmware update and export



| Firmware update | Export |

|---|---|

| !\[Desktop firmware](assets/images/desktop-firmware.png) | !\[Desktop export](assets/images/desktop-export.png) |



\### Android application



<p align="center">

&#x20; <img src="assets/images/android-dashboard.jpg" alt="Android dashboard" width="220">

&#x20; <img src="assets/images/android-graphs.jpg" alt="Android graphs" width="220">

</p>



<p align="center"><em>Real-time monitoring and historical graphs</em></p>



<p align="center">

&#x20; <img src="assets/images/android-pairing.jpg" alt="Android pairing" width="180">

&#x20; <img src="assets/images/android-configuration.jpg" alt="Android configuration" width="180">

&#x20; <img src="assets/images/android-sync.jpg" alt="Android sync" width="180">

</p>



<p align="center"><em>Sensor pairing, configuration and desktop synchronization</em></p>



\---



\## Hardware



<p align="center">

&#x20; <img src="assets/images/hardware.jpg" alt="ESP32 with SHT3x sensor" width="320">

</p>



<p align="center"><em>ESP32 wireless sensor node with an SHT3x temperature and humidity sensor</em></p>



\---



\## Technologies



| Layer | Technologies |

|---|---|

| Embedded | ESP32, Arduino C++, SHT3x, I2C |

| Communication | Wi-Fi, MQTT, HTTP, UDP, UART |

| Desktop | Python, Tkinter |

| Mobile | Flutter, Dart, Android |

| Packaging | Inno Setup, Flutter build tools |

| Version Control | Git, GitHub |



\---



\## Repository Structure



```text

IoT-Monitor/

├── Firmware/

│   └── Firmware.ino

├── Desktop/

│   ├── app.py

│   ├── sync\_server.py

│   ├── flash\_worker.py

│   ├── firmware/

│   │   └── manifest.json

│   ├── build\_beta\_installer.py

│   ├── build\_portable.py

│   ├── IoT\_Monitor\_Beta.iss

│   ├── requirements-build.txt

│   ├── test\_sync\_server.py

│   └── test\_sync\_graph\_api.py

├── Android/

│   ├── source/

│   ├── app/

│   ├── NAPRAVI\_APK.bat

│   └── test\_protocol.py

├── assets/

│   └── images/

├── .gitignore

└── README.md

```



\---



\## Getting Started



\### Option 1 - Use prebuilt applications

1\. Download the desktop installer from the Releases section.

2\. Install the Windows desktop application.

3\. Connect an ESP32 device over USB.

4\. Flash or update firmware if needed.

5\. Configure the device for your local Wi-Fi network.

6\. Start monitoring measurements.

7\. Install the Android APK on a phone connected to the same network.

8\. Pair the mobile app with the desktop app.



\### Option 2 - Build from source



\#### Firmware

Open `Firmware/Firmware.ino` in Arduino IDE, install ESP32 board support and required libraries, then compile and upload to the ESP32 board.



\#### Desktop

The `Desktop/` folder contains the Python application and build scripts.



\#### Android

From the repository root:



```powershell

cd Android

.\\NAPRAVI\_APK.bat

```



The script performs:



```text

flutter pub get

flutter analyze

flutter test

flutter build apk --release

```



\---



\## Testing



This repository includes desktop and Android-side tests such as:



\- `Desktop/test\_sync\_server.py`

\- `Desktop/test\_sync\_graph\_api.py`

\- `Android/test\_protocol.py`

\- `Android/source/test/models\_test.dart`

\- `Android/source/test/status\_graph\_test.dart`



The Android build workflow also runs static analysis and Flutter tests.



\---



\## Related Project



A separate project extends this system with embedded software testing and validation features:



\### \[IoT Module Testing](https://github.com/coaa-n/iot-module-testing)



It demonstrates:



\- custom AT commands

\- UART serial testing

\- Python automation with pytest

\- functional, negative and boundary testing

\- MQTT end-to-end validation

\- HTML test reports



Together, the two repositories demonstrate both \*\*IoT system development\*\* and \*\*embedded software testing\*\*.



\---



\## Scope and Limitations



\- Designed for \*\*local-network use\*\*

\- Android app depends on desktop-side services in this version

\- Not intended for production deployment

\- Deep sleep reduces device availability while saving power

\- Local setup uses prototype-level security suitable for trusted LAN environments

\- Do not expose the local sync interface directly to the Internet



\---



\## Author



\*\*Aleksandar Nikolic\*\*  

Bachelor's thesis project  

Faculty of Technical Sciences, University of Novi Sad



\*\*Areas of interest:\*\*

\- Embedded systems

\- Internet of Things

\- Wireless communication

\- Software testing and validation

\- Test automation

\- Industrial automation



\*\*GitHub:\*\* \[coaa-n](https://github.com/coaa-n)

