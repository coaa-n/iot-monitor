# \# IoT Monitor

# 

# \### ESP32-based wireless sensor monitoring system | Bachelor's thesis project

# 

# !\[ESP32](https://img.shields.io/badge/Hardware-ESP32-E7352C)

# !\[Python](https://img.shields.io/badge/Python-Desktop-3776AB)

# !\[Flutter](https://img.shields.io/badge/Flutter-Android-02569B)

# !\[Dart](https://img.shields.io/badge/Language-Dart-0175C2)

# !\[C++](https://img.shields.io/badge/Language-C++-00599C)

# !\[MQTT](https://img.shields.io/badge/Protocol-MQTT-660066)

# !\[Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Android-blue)

# !\[Release](https://img.shields.io/badge/Release-Beta-orange)

# 

# IoT Monitor is a local-network IoT system for monitoring temperature and relative humidity.

# 

# It combines ESP32 wireless sensor nodes, Wi-Fi and MQTT communication, a Windows desktop application and a Flutter-based Android application.

# 

# Developed as part of my bachelor's thesis, the project covers embedded firmware, network communication, sensor integration, application development, device configuration, software testing and deployment.

# 

# \---

# 

# \## Download

# 

# Prebuilt applications and compiled ESP32 firmware are available through GitHub Releases.

# 

# | Application | Version | Download |

# |---|---|---|

# | Windows Desktop | 0.9.2 Beta | \[Download EXE](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoT\_Monitor\_Setup\_Beta\_0.9.2.exe) |

# | Android | 0.2.1 | \[Download APK](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoT\_Monitor\_Android\_0.2.1.apk) |

# | ESP32 Firmware | Factory image | \[Download BIN](https://github.com/coaa-n/iot-monitor/releases/download/v0.9.2-beta/IoTMonitor.factory.bin) |

# 

# \[View release notes and all available downloads](https://github.com/coaa-n/iot-monitor/releases)

# 

# The applications are provided as an academic beta release for demonstration and testing on a trusted local network.

# 

# \---

# 

# \## Features

# 

# \### Embedded firmware

# 

# \- ESP32-based wireless sensor nodes.

# \- SHT3x temperature and humidity sensors over I2C.

# \- Wi-Fi and MQTT communication.

# \- Automatic MQTT broker discovery.

# \- Configurable measurement intervals.

# \- Optional ESP32 deep sleep mode.

# \- Persistent device configuration.

# \- USB and Wi-Fi device provisioning.

# 

# \### Windows desktop application

# 

# \- Real-time temperature and humidity monitoring.

# \- Support for multiple sensor nodes.

# \- Device status monitoring.

# \- Historical data visualization.

# \- Temperature and humidity graphs.

# \- Measurement history export.

# \- Remote sensor configuration.

# \- ESP32 firmware installation over USB.

# \- Local synchronization service for Android devices.

# \- Windows installer and portable build workflows.

# 

# \### Android application

# 

# \- Real-time sensor monitoring.

# \- Temperature and humidity graphs.

# \- Device status monitoring.

# \- Automatic desktop discovery.

# \- Desktop synchronization using a pairing code.

# \- Adding and configuring ESP32 devices over Wi-Fi.

# \- Remote measurement interval and deep sleep configuration.

# 

# This repository contains the local-network (LAN) edition. The desktop-side services must be available for normal mobile monitoring. This edition does not require a cloud service.

# 

# \---

# 

# \## System architecture

# 

# ```mermaid

# flowchart LR

# &#x20;   S\[SHT3x sensor] -->|I2C| E\[ESP32 node]

# &#x20;   E <-->|Wi-Fi / MQTT| B\[Local MQTT broker]

# &#x20;   B <--> D\[Python desktop application]

# &#x20;   D <--> Y\[Local sync server]

# &#x20;   Y <-->|HTTP / LAN| M\[Flutter Android application]

# ```

# 

# The ESP32 reads temperature and humidity measurements from the SHT3x sensor and publishes the data over MQTT.

# 

# The desktop application provides the local monitoring environment, device management, historical data visualization and synchronization services.

# 

# The Android application allows users to monitor and configure sensor nodes from a mobile device connected to the same local network.

# 

# \### Communication interfaces

# 

# | Interface | Purpose |

# |---|---|

# | I2C | Communication between ESP32 and SHT3x |

# | UART / USB | Firmware installation and device configuration |

# | Wi-Fi | Wireless network connectivity |

# | MQTT | Sensor measurements, device status and configuration messages |

# | HTTP | Local device provisioning and desktop synchronization |

# | UDP | Automatic network discovery |

# 

# \---

# 

# \## Application screenshots

# 

# \### Windows desktop application

# 

# \#### Real-time monitoring

# 

# !\[Desktop dashboard](assets/images/desktop-dashboard.png)

# 

# \#### Historical temperature and humidity graphs

# 

# !\[Desktop graphs](assets/images/desktop-graphs.png)

# 

# \#### Device configuration and USB setup

# 

# | Device configuration | USB setup |

# |---|---|

# | !\[Device configuration](assets/images/desktop-configuration.png) | !\[USB setup](assets/images/desktop-usb-setup.png) |

# 

# \#### Firmware installation and data export

# 

# | Firmware installation | Historical data export |

# |---|---|

# | !\[Firmware installation](assets/images/desktop-firmware.png) | !\[Data export](assets/images/desktop-export.png) |

# 

# \### Android application

# 

# <p align="center">

# &#x20; <img src="assets/images/android-dashboard.jpg" alt="Android dashboard" width="230">

# &#x20; <img src="assets/images/android-graphs.jpg" alt="Android historical graphs" width="230">

# </p>

# 

# <p align="center">

# &#x20; <em>Real-time monitoring and historical graphs</em>

# </p>

# 

# <p align="center">

# &#x20; <img src="assets/images/android-pairing.jpg" alt="Wi-Fi sensor pairing" width="200">

# &#x20; <img src="assets/images/android-configuration.jpg" alt="Android device configuration" width="200">

# &#x20; <img src="assets/images/android-sync.jpg" alt="Desktop synchronization" width="200">

# </p>

# 

# <p align="center">

# &#x20; <em>Sensor pairing, device configuration and desktop synchronization</em>

# </p>

# 

# \---

# 

# \## Hardware

# 

# <p align="center">

# &#x20; <img src="assets/images/hardware.jpg" alt="ESP32 development board with SHT3x sensor" width="320">

# </p>

# 

# <p align="center">

# &#x20; <em>ESP32 wireless sensor node with an SHT3x temperature and humidity sensor</em>

# </p>

# 

# \### Hardware components

# 

# | Component | Purpose |

# |---|---|

# | ESP32 | Embedded processing and wireless communication |

# | SHT3x | Temperature and relative humidity measurement |

# | USB cable | Power supply, programming and serial communication |

# | Connecting wires | Sensor-to-microcontroller connection |

# 

# The system supports multiple independent ESP32 sensor nodes connected to the same local monitoring environment.

# 

# \---

# 

# \## Hardware and technologies

# 

# | Layer | Technology |

# |---|---|

# | Embedded platform | ESP32 |

# | Embedded programming | Arduino C++ |

# | Sensor | SHT3x |

# | Sensor interface | I2C |

# | Serial communication | UART / USB |

# | Wireless communication | Wi-Fi |

# | Messaging protocol | MQTT |

# | Network discovery | UDP |

# | Local API | HTTP / JSON |

# | Desktop application | Python, Tkinter |

# | Mobile application | Flutter, Dart, Android |

# | Software testing | Python tests, Flutter tests |

# | Firmware deployment | ESP32 flashing tools |

# | Windows packaging | Inno Setup |

# | Android packaging | Flutter APK build |

# | Version control | Git, GitHub |

# 

# \---

# 

# \## Repository structure

# 

# ```text

# IoT-Monitor/

# ├── Firmware/

# │   └── Firmware.ino

# │

# ├── Desktop/

# │   ├── app.py

# │   ├── sync\_server.py

# │   ├── flash\_worker.py

# │   ├── firmware/

# │   │   └── manifest.json

# │   ├── requirements-build.txt

# │   ├── build\_beta\_installer.py

# │   ├── build\_portable.py

# │   ├── IoT\_Monitor\_Beta.iss

# │   ├── pripremi\_firmware.py

# │   ├── azuriraj\_firmware.py

# │   ├── preuzmi\_cp210x.py

# │   ├── NAPRAVI\_TEST\_INSTALER.bat

# │   ├── napravi\_portable.bat

# │   ├── test\_sync\_server.py

# │   └── test\_sync\_graph\_api.py

# │

# ├── Android/

# │   ├── source/

# │   ├── app/

# │   ├── NAPRAVI\_APK.bat

# │   └── test\_protocol.py

# │

# ├── assets/

# │   └── images/

# │

# ├── .gitignore

# └── README.md

# ```

# 

# \### Source code organization

# 

# \- `Firmware/` - ESP32 embedded firmware.

# \- `Desktop/` - Windows desktop application, synchronization server, firmware flashing tools and installer scripts.

# \- `Android/source/` - Maintained Android application source files.

# \- `Android/app/` - Complete Flutter project used for application builds.

# \- `assets/images/` - Application screenshots and hardware photographs.

# 

# The Android build script copies maintained Dart, Kotlin, manifest, test and dependency files from `source/` into `app/`.

# 

# Both directories are retained to preserve the existing build workflow.

# 

# \---

# 

# \## Getting started

# 

# \### Option 1 - Install prebuilt applications

# 

# The easiest way to evaluate the system is to download the prebuilt applications from the \[Releases](https://github.com/coaa-n/iot-monitor/releases) section.

# 

# 1\. Download and install the Windows desktop application.

# 2\. Connect an ESP32 development board to the computer.

# 3\. Install the required USB driver if necessary.

# 4\. Install or update the ESP32 firmware using the desktop application.

# 5\. Configure the sensor node for the local Wi-Fi network.

# 6\. Start monitoring temperature and humidity.

# 7\. Install the Android APK on a compatible Android device.

# 8\. Connect the phone to the same local network.

# 9\. Pair the mobile application with the desktop application.

# 

# The Android device may require permission to install applications from external sources.

# 

# \### Option 2 - Build from source

# 

# Clone the repository:

# 

# ```bash

# git clone https://github.com/coaa-n/iot-monitor.git

# cd iot-monitor

# ```

# 

# \### ESP32 firmware

# 

# Open `Firmware/Firmware.ino` in Arduino IDE.

# 

# Requirements:

# 

# \- ESP32 board support.

# \- Required Arduino libraries.

# \- ESP32 development board.

# \- SHT3x temperature and humidity sensor.

# \- USB connection.

# 

# Select the board and serial port corresponding to your hardware.

# 

# Compile and upload the firmware, then configure the device for your own Wi-Fi network and local MQTT environment.

# 

# Do not store personal network credentials in the source code.

# 

# \### Windows desktop application

# 

# The `Desktop/` directory contains the Python source code, dependency file and build scripts.

# 

# The Windows installer build workflow is provided through:

# 

# ```powershell

# cd Desktop

# .\\NAPRAVI\_TEST\_INSTALER.bat

# ```

# 

# The portable application build workflow is provided through:

# 

# ```powershell

# .\\napravi\_portable.bat

# ```

# 

# Review the scripts and install the required build tools and dependencies before running them.

# 

# Compiled firmware images and third-party driver archives are not tracked in Git.

# 

# The compiled factory firmware is distributed through GitHub Releases. Obtain the appropriate USB driver from its official vendor and prepare the firmware artifact required by the desktop flashing workflow before building a complete installer.

# 

# See the firmware preparation and driver scripts in the `Desktop/` directory.

# 

# \### Android application

# 

# Install the Flutter SDK and Android build toolchain on Windows.

# 

# Ensure that the `flutter` command is available on `PATH`.

# 

# Check the development environment:

# 

# ```powershell

# flutter doctor

# ```

# 

# From the repository root:

# 

# ```powershell

# cd Android

# .\\NAPRAVI\_APK.bat

# ```

# 

# The build script:

# 

# 1\. Prepares the Flutter Android project.

# 2\. Copies maintained application source files.

# 3\. Copies Android network permissions and native configuration.

# 4\. Resolves project dependencies.

# 5\. Performs static code analysis.

# 6\. Executes Flutter tests.

# 7\. Generates the release APK.

# 8\. Calculates the SHA-256 hash of the generated APK.

# 

# The validation and build process includes:

# 

# ```text

# flutter pub get

# flutter analyze

# flutter test

# flutter build apk --release

# ```

# 

# If all steps succeed, the generated application is saved as:

# 

# ```text

# Android/IoT\_Monitor\_Android\_0.2.1.apk

# ```

# 

# \---

# 

# \## Testing and validation

# 

# The repository includes software tests covering desktop synchronization, graph API functionality, Android application models and communication protocol compatibility.

# 

# | Test file | Purpose |

# |---|---|

# | `Desktop/test\_sync\_server.py` | Local synchronization API and access validation |

# | `Desktop/test\_sync\_graph\_api.py` | Historical data, graph API and parameter validation |

# | `Android/test\_protocol.py` | Communication protocol compatibility |

# | `models\_test.dart` | Android application data models |

# | `status\_graph\_test.dart` | Android device status and graph functionality |

# 

# The Android build workflow also includes Flutter static analysis and automated testing.

# 

# No test pass count is claimed for this repository version without a recorded test execution.

# 

# \---

# 

# \## Related project - Embedded Software Testing

# 

# A separate hardware-based testing extension was developed to demonstrate embedded software testing and validation using a physical ESP32 device.

# 

# \### \[IoT Module Testing \& Validation](https://github.com/coaa-n/iot-module-testing)

# 

# The testing project includes:

# 

# \- Custom AT command interface.

# \- UART serial communication.

# \- Manual AT command testing.

# \- Python-based automated testing.

# \- pySerial and pytest.

# \- Functional, negative and boundary testing.

# \- MQTT end-to-end validation.

# \- Automated HTML test reports.

# \- Test plans and bug reports.

# \- Git-based version control.

# 

# The separate testing project achieved \*\*14 out of 14 passing hardware-based tests\*\* in a recorded test run.

# 

# It extends the original IoT system for testing purposes without replacing the original thesis firmware.

# 

# Together, the two repositories demonstrate both embedded IoT system development and embedded software testing.

# 

# \---

# 

# \## Release versions

# 

# | Component | Version |

# |---|---|

# | Windows desktop application | 0.9.2 Beta |

# | Android application | 0.2.1 |

# | Repository release | v0.9.2-beta |

# | Project status | Academic prototype |

# 

# \[Browse GitHub Releases](https://github.com/coaa-n/iot-monitor/releases)

# 

# \---

# 

# \## Scope and limitations

# 

# \- Designed for local-network monitoring rather than Internet-wide remote access.

# \- The Android application depends on the local desktop-side services in this edition.

# \- Deep sleep trades continuous device availability for reduced active time.

# \- Sensor measurements are not presented as laboratory-calibrated measurements.

# \- The setup access point uses a shared demonstration password.

# \- The local synchronization interface uses a five-character pairing code over HTTP.

# \- These security mechanisms are intended for demonstration on trusted local networks, not production deployment.

# \- Do not expose the local synchronization interface directly to the Internet.

# \- Local credentials, private configuration files, databases, build caches and generated packages should be excluded from source control.

# 

# \---

# 

# \## Author

# 

# \*\*Aleksandar Nikolic\*\*

# 

# Bachelor's thesis project

# 

# Faculty of Technical Sciences  

# University of Novi Sad

# 

# Field of study: Measurement and Control Engineering

# 

# Areas of interest:

# 

# \- Embedded systems

# \- Internet of Things

# \- Wireless communication

# \- Software testing and validation

# \- Test automation

# \- Industrial automation

# 

# \*\*GitHub:\*\* \[coaa-n](https://github.com/coaa-n)

