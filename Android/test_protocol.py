"""Brza statička provera poklapanja sa lokalnim firmware protokolom."""
from pathlib import Path
import zipfile
ROOT = Path(__file__).resolve().parent
FIRMWARE_ZIP = Path(__file__).resolve().parent.parent / 'IoT_Monitor_Beta_0.9.1_Builder.zip'
DART = (ROOT / 'source/lib/iot_controller.dart').read_text(encoding='utf8')
MAIN = (ROOT / 'source/lib/main.dart').read_text(encoding='utf8')
for token in ['/save','/status','/pair','name', 'ssid','password','diplomski/+/pair',
              'diplomski/+/info', 'diplomski/+/data', 'diplomski/+/status',
              'set_options','options_result','IOT_MONITOR_DISCOVER_V1']:
    assert token in DART, f'Flutter protokol ne sadrži: {token}'
if FIRMWARE_ZIP.exists():
    with zipfile.ZipFile(FIRMWARE_ZIP) as z:
        name = next(n for n in z.namelist() if n.endswith('firmware_node1_usb_povezivanje.ino'))
        fw = z.read(name).decode('utf8')
    for token in ['wifiSetupWeb.on("/save"','wifiSetupWeb.on("/pair"','wifiSetupWeb.on("/status"',
                  'IOT_MONITOR_DISCOVER_V1', 'set_options','options_result']:
        assert token in fw, f'Firmware nema {token}' 
assert 'AndroidManifest.xml' in str(list(ROOT.rglob('AndroidManifest.xml')))
assert 'class MainShell' in MAIN
print('OK: Protokol i ključni Android fajlovi prisutni. Ovo NIJE Flutter compile test.')
