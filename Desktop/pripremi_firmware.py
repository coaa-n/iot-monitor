

from __future__ import annotations
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parent
DEST = ROOT / 'firmware' / 'IoTMonitor.factory.bin'
MANIFEST = ROOT / 'firmware' / 'manifest.json'


# Prijavljivanje greske pri pripremi firmwarea
def fail(msg):
    print('\nGRESKA: ' + msg, file=sys.stderr)
    raise SystemExit(1)


# Pronalazenje izvezenih firmware fajlova
def candidates(root):
    if root.is_file():
        return [root]
    if not root.is_dir():
        return []
    return [p for p in root.rglob('*.merged.bin') if p.is_file()
            and '.build_' not in str(p) and 'dist' not in p.parts]


# Pronalazenje ESP32 sistemskog boot fajla
def find_boot_app0():
    roots = [Path(os.getenv('LOCALAPPDATA', '')) / 'Arduino15',
             Path.home() / 'AppData' / 'Local' / 'Arduino15',
             Path.home() / 'Documents' / 'ArduinoData']
    for root in roots:
        if not root.is_dir():
            continue
        for location in root.glob('packages/esp32/hardware/esp32/*/tools/partitions/boot_app0.bin'):
            if location.is_file():
                return location
    return None


# Spajanje bootloadera, particija i programa u BIN
def merge_export(export_dir):


    apps = [p for p in export_dir.rglob('*.ino.bin') if '.bootloader' not in p.name
            and '.partitions' not in p.name and '.merged' not in p.name]
    if len(apps) != 1:
        fail('Nije pronadjen jedan sketch.ino.bin. Izvezi kompajlirani firmware '
             'iz Arduino IDE-a, ili prosledi tacnu putanju do *.merged.bin.')
    app = apps[0]
    pre = app.name[:-len('.bin')]
    boot = app.with_name(pre + '.bootloader.bin')
    partitions = app.with_name(pre + '.partitions.bin')
    boot_app = find_boot_app0()
    if not boot.is_file() or not partitions.is_file() or boot_app is None:
        fail('Za factory image nedostaju bootloader, partitions ili boot_app0.bin. '
             'U Arduino IDE-u izaberi Sketch > Export Compiled Binary i potrazi '
             '*.merged.bin u folderu projekta.')
    DEST.parent.mkdir(parents=True, exist_ok=True)
    cmd = [sys.executable, '-m', 'esptool', '--chip', 'esp32', 'merge_bin',
           '-o', str(DEST), '--flash_mode', 'dio', '--flash_freq', '40m',
           '--flash_size', '4MB',
           '0x1000', str(boot), '0x8000', str(partitions),
           '0xe000', str(boot_app), '0x10000', str(app)]
    print('Spajam ESP32 bootloader / particije / aplikaciju ...')
    result = subprocess.run(cmd, text=True)
    if result.returncode:
        fail('Spajanje nije uspelo; proveri esptool i odgovarajucu ESP32 plocicu.')
    return DEST


# Provjera i priprema gotovog BIN i manifest fajla
def prepare(source):
    source = Path(source).expanduser().resolve()
    found = candidates(source)
    if len(found) > 1:
        fail('Pronasao sam vise *.merged.bin fajlova. Prosledi TACNU putanju do '
             'sketch.ino.merged.bin koji si upravo kompajlirao: ' +
             ', '.join(p.name for p in found[:6]))
    DEST.parent.mkdir(parents=True, exist_ok=True)
    if len(found) == 1:
        if found[0].resolve() != DEST.resolve():
            shutil.copy2(found[0], DEST)
    else:
        if not source.is_dir():
            fail('Nije pronadjen *.merged.bin. Prosledi folder sa eksportovanim firmware-om.')
        merge_export(source)
    size = DEST.stat().st_size
    if not 65536 <= size <= 8 * 1024 * 1024:
        fail(f'Neocekivana velicina factory image-a: {size} B.')


    with DEST.open('rb') as stream:
        stream.seek(0x1000)
        boot_magic = stream.read(1)
        stream.seek(0x8000)
        partition_magic = stream.read(2)
        stream.seek(0x10000)
        app_magic = stream.read(1)
    if boot_magic != b'\xe9' or partition_magic != b'\xaa\x50' or app_magic != b'\xe9':
        fail('Ovaj merged BIN nije factory image za klasicni ESP32 sa '
             'particijama na 0x8000 i aplikacijom na 0x10000. '
             'Proveri izbor plocice, eksport i partition scheme.')
    sha = hashlib.sha256(DEST.read_bytes()).hexdigest()
    info = {'schema': 1, 'chip': 'esp32', 'offset': '0x0',
            'image': DEST.name, 'size_bytes': size, 'sha256': sha,
            'board': 'ESP32 DevKit / ESP32-WROOM-32', 'version': 'USB-setup-v1'}
    MANIFEST.write_text(json.dumps(info, indent=2, ensure_ascii=False) + '\n',
                        encoding='utf-8')
    print('\nFIRMWARE PRIPREMLJEN:', DEST)
    print('Velicina: ', size, 'bajta')
    print('SHA-256: ', sha)
    print('Sledece: pokreni napravi_portable.bat. Bin se automatski pakuje u ZIP.')


if __name__ == '__main__':
    if len(sys.argv) > 2:
        fail('Koriscenje: py pripremi_firmware.py [folder_ili_merged.bin]')
    prepare(sys.argv[1] if len(sys.argv) > 1 else str(ROOT))
