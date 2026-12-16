from __future__ import annotations

import hashlib
import json
import shutil
import sys
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parent
FIRMWARE = ROOT / "firmware"
IMAGE = FIRMWARE / "IoTMonitor.factory.bin"
MANIFEST = FIRMWARE / "manifest.json"


def main():
    if len(sys.argv) != 2:
        raise ValueError("Izaberi jedan Arduino .merged.bin fajl.")

    source = Path(sys.argv[1].strip().strip('"')).expanduser().resolve()
    if not source.is_file():
        raise ValueError("Arduino BIN ne postoji: " + str(source))
    if not source.name.lower().endswith(".merged.bin"):
        raise ValueError("Potreban je .merged.bin, a ne obicni .ino.bin fajl.")

    data = source.read_bytes()
    if not 65536 <= len(data) <= 8 * 1024 * 1024:
        raise ValueError("Neocekivana velicina ESP32 firmwarea.")
    if len(data) <= 0x10000 or data[0x1000] != 0xE9:
        raise ValueError("Nedostaje ESP32 bootloader na adresi 0x1000.")
    if data[0x8000:0x8002] != b"\xAA\x50":
        raise ValueError("Nedostaje tabela particija na adresi 0x8000.")
    if data[0x10000] != 0xE9:
        raise ValueError("Nedostaje ESP32 aplikacija na adresi 0x10000.")

    sha = hashlib.sha256(data).hexdigest()
    current_sha = hashlib.sha256(IMAGE.read_bytes()).hexdigest() if IMAGE.is_file() else None
    if current_sha == sha and MANIFEST.is_file():
        print("[INFO] Ovaj firmware je vec upakovan. BIN nije mijenjan.")
        print("SHA-256:", sha)
        return

    info = {
        "schema": 1,
        "chip": "esp32",
        "offset": "0x0",
        "image": IMAGE.name,
        "size_bytes": len(data),
        "sha256": sha,
        "board": "ESP32 DevKit / ESP32-WROOM-32",
        "version": "USB-setup-v1",
    }

    FIRMWARE.mkdir(parents=True, exist_ok=True)
    backup = None
    if IMAGE.exists() or MANIFEST.exists():
        name = datetime.now().strftime("firmware_backup_%Y%m%d_%H%M%S")
        backup = ROOT / name
        suffix = 1
        while backup.exists():
            backup = ROOT / f"{name}_{suffix}"
            suffix += 1
        backup.mkdir()
        if IMAGE.exists():
            shutil.copy2(IMAGE, backup / IMAGE.name)
        if MANIFEST.exists():
            shutil.copy2(MANIFEST, backup / MANIFEST.name)
        print("[OK] Rezervna kopija sacuvana u:", backup)

    staged_image = FIRMWARE / (IMAGE.name + ".new")
    staged_manifest = FIRMWARE / (MANIFEST.name + ".new")
    try:
        staged_image.write_bytes(data)
        staged_manifest.write_text(
            json.dumps(info, indent=2, ensure_ascii=False) + "\n", encoding="utf-8"
        )
        if hashlib.sha256(staged_image.read_bytes()).hexdigest() != sha:
            raise OSError("Firmware kopija nije prosla SHA-256 provjeru.")
        staged_image.replace(IMAGE)
        staged_manifest.replace(MANIFEST)
    except Exception:
        if backup is not None:
            for item in (IMAGE, MANIFEST):
                old = backup / item.name
                if old.exists():
                    shutil.copy2(old, item)
                elif item.exists():
                    item.unlink()
        else:
            for item in (IMAGE, MANIFEST):
                if item.exists():
                    item.unlink()
        raise
    finally:
        staged_image.unlink(missing_ok=True)
        staged_manifest.unlink(missing_ok=True)

    print("[OK] Firmware:", IMAGE)
    print("[OK] Manifest:", MANIFEST)
    print("[OK] Velicina:", len(data), "bajta")
    print("[OK] SHA-256:", sha)
    print("[INFO] Ovo jos nije dokaz da su ESP32 i desktop instalater testirani zajedno.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as exc:
        print("[GRESKA]", exc)
        sys.exit(1)
