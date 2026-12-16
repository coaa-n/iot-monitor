

from __future__ import annotations
import argparse
from pathlib import Path
import sys


# Upis firmwarea na ESP32 pomocu esptool alata
def main(argv=None):
    parser = argparse.ArgumentParser()
    parser.add_argument('--port', required=True)
    parser.add_argument('--image', required=True)
    parser.add_argument('--manual-boot', action='store_true',
                        help='ESP32 je vec u ROM Download Mode; bez automatskog reseta')
    args = parser.parse_args(argv)
    image = Path(args.image).resolve()
    if not image.is_file():
        print('IOT_FLASH_ERROR: Firmware image ne postoji.', flush=True)
        return 2
    try:
        import esptool
        reset_mode = 'no_reset' if args.manual_boot else 'default_reset'
        if args.manual_boot:
            print('IOT_FLASH_START: Rucni BOOT rezim, bez DTR/RTS reseta...', flush=True)
        else:
            print('IOT_FLASH_START: Pokusavam automatski ulazak u BOOT rezim...', flush=True)
        esptool.main([
            '--chip', 'esp32', '--port', args.port, '--baud', '115200',
            '--before', reset_mode, '--after', 'hard_reset',
            'write_flash', '-z', '--flash_mode', 'dio', '--flash_freq', '40m',
            '--flash_size', 'detect', '0x0', str(image),
        ])
        print('IOT_FLASH_OK: Firmware instaliran.', flush=True)
        return 0
    except BaseException as exc:
        if isinstance(exc, SystemExit) and exc.code == 0:
            print('IOT_FLASH_OK: Firmware instaliran.', flush=True)
            return 0
        print('IOT_FLASH_ERROR: ' + str(exc), flush=True)
        return 1


if __name__ == '__main__':
    sys.exit(main())
