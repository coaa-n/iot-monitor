

from __future__ import annotations
from pathlib import Path
import hashlib
import json
import os
import shutil
import subprocess
import sys
import zipfile
from datetime import datetime, timezone

ROOT = Path(__file__).resolve().parent


# Poruka o neuspjelom pravljenju instalatera
def die(msg):
    print("\n[GRESKA] " + msg, flush=True)
    return 1


# Pronalazenje Inno Setup programa
def find_iscc():


    tried = []

    # Obrada add
    def add(candidate):
        if not candidate:
            return
        p = Path(os.path.expandvars(str(candidate))).expanduser()
        if p.is_dir():
            p = p / "ISCC.exe"
        if p not in tried:
            tried.append(p)

    override = os.environ.get("IOT_ISCC_EXE", "").strip().strip('"')
    if override:
        add(override)

    for executable in ("ISCC.exe", "ISCC"):
        add(shutil.which(executable))

    for var in ("ProgramFiles(x86)", "ProgramFiles", "ProgramW6432", "LOCALAPPDATA"):
        root = os.environ.get(var)
        if not root:
            continue
        for version in ("7", "6"):
            add(Path(root) / f"Inno Setup {version}" / "ISCC.exe")
            add(Path(root) / "Programs" / f"Inno Setup {version}" / "ISCC.exe")


    try:
        import winreg
        for hive in (winreg.HKEY_CURRENT_USER, winreg.HKEY_LOCAL_MACHINE):
            for branch in (r"SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
                           r"SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"):
                try:
                    with winreg.OpenKey(hive, branch) as uninstall:
                        count = winreg.QueryInfoKey(uninstall)[0]
                        for index in range(count):
                            try:
                                key_name = winreg.EnumKey(uninstall, index)
                                with winreg.OpenKey(uninstall, key_name) as item:
                                    try:
                                        display, _ = winreg.QueryValueEx(item, "DisplayName")
                                    except OSError:
                                        display = key_name
                                    if not str(display).lower().startswith("inno setup"):
                                        continue
                                    for field in ("InstallLocation", "Inno Setup: App Path"):
                                        try:
                                            value, _ = winreg.QueryValueEx(item, field)
                                        except OSError:
                                            continue
                                        add(value)
                            except OSError:
                                continue
                except OSError:
                    pass
    except ImportError:
        pass

    for p in tried:
        if p.is_file():
            resolved = p.resolve()
            print("[OK] Inno Setup pronadjen:", resolved, flush=True)
            return resolved

    print("[INFO] Inno Setup ISCC.exe nije pronadjen automatski.", flush=True)
    print("[INFO] Proverene lokacije:", flush=True)
    for p in tried:
        print("  -", p, flush=True)
    return None


# Provjera izvornog firmware paketa
def check_source_firmware():
    from build_portable import validate_firmware
    validate_firmware()


# Provjera da li su svi fajlovi u gotovom folderu
def validate_dist():
    root = ROOT / "dist" / "IoT Monitor"
    required = [root / "IoT Monitor.exe", root / "iot_flash_worker.exe",
        root / "mongodb" / "bin" / "mongod.exe", root / "mosquitto" / "mosquitto.exe",
        root / "firmware" / "IoTMonitor.factory.bin", root / "firmware" / "manifest.json",
        root / "iot_monitor.ico"]
    missing = [str(p.relative_to(ROOT)) for p in required if not p.is_file()]
    if missing:
        raise RuntimeError("Distributivni folder je nepotpun: " + ", ".join(missing))
    from build_portable import validate_firmware
    validate_firmware()
    src_hash = hashlib.sha256((ROOT / "firmware" / "IoTMonitor.factory.bin").read_bytes()).hexdigest()
    packaged_hash = hashlib.sha256((root / "firmware" / "IoTMonitor.factory.bin").read_bytes()).hexdigest()
    if src_hash != packaged_hash:
        raise RuntimeError("Firmware hash se promenio tokom kopiranja!")
    print("[OK] Aplikacija, oba servisa, flash worker i firmware su ukljuceni.", flush=True)


# Provjera originalnog USB drajvera
def check_cp210x_source():

    archive = ROOT / "drivers" / "CP210x_Universal_Windows_Driver.zip"
    if not archive.is_file():
        print("\n[GRESKA] CP210x ZIP nije pronadjen na ocekivanoj lokaciji:", flush=True)
        print("  " + str(archive), flush=True)
        print("Preuzmi CP210x UNIVERSAL Windows Driver i stavi originalni ZIP tu.", flush=True)
        print("Pazi na ugnjezdeni folder IoT_Monitor_Beta_091_Builder i dupli .zip nastavak!", flush=True)
        print("Ne salji prethodno napravljen Setup: on NEMA opciju za drajver.", flush=True)
        if os.environ.get("IOT_ALLOW_NO_CP210X") == "1":
            print("[UPOZORENJE] Nastavljam BEZ drajvera jer je IOT_ALLOW_NO_CP210X=1.", flush=True)
            return False
        raise RuntimeError("Za nameran build bez drajvera postavi: set IOT_ALLOW_NO_CP210X=1")
    try:
        with zipfile.ZipFile(archive) as zf:
            names = [Path(info.filename.replace("\\", "/")).name.lower()
                     for info in zf.infolist() if not info.is_dir()]
            if not any(n in ("silabser.inf", "slabvcp.inf") for n in names):
                raise RuntimeError("U ZIP-u nema CP210x INF fajla. Pogresan drajver!")
            if not any(n.endswith(".cat") for n in names):
                raise RuntimeError("U ZIP-u nema potpisanog CAT fajla.")
    except (OSError, zipfile.BadZipFile) as exc:
        raise RuntimeError("Neispravan CP210x ZIP: " + str(exc)) from exc
    print("[OK] CP210x ZIP pronadjen i sadrzi INF/CAT: " + str(archive), flush=True)
    return True


# Provjera drajvera u napravljenom programu
def verify_cp210x_bundled(enabled):
    if not enabled:
        return
    driver = ROOT / "dist" / "IoT Monitor" / "drivers" / "CP210x"
    if not (driver / "driver_ready.flag").is_file():
        raise RuntimeError("CP210x flag nedostaje u dist. Instalater NECE ponuditi drajver!")
    if not list(driver.rglob("*.inf")) or not list(driver.rglob("*.cat")):
        raise RuntimeError("CP210x INF/CAT nije ukljucen u distributivni folder.")
    print("[OK] CP210x INF/CAT upakovan. Inno Setup ce prikazati opciju za USB drajver.", flush=True)


# Redoslijed pravljenja Windows instalatera
def main():
    if sys.platform != "win32":
        return die("Ovaj instalater mora da se napravi na Windows racunaru.")
    iscc = find_iscc()
    if not iscc:
        return die("Ne mogu da pronadjem ISCC.exe (Inno Setup 6 ili 7).\n"
                   "Ako je instaliran, pronadji ISCC.exe, pa u CMD unesi npr.:\n"
                   "set \"IOT_ISCC_EXE=C:\\Program Files (x86)\\Inno Setup 6\\ISCC.exe\"\n"
                   "Zatim u ISTOM CMD prozoru pokreni: NAPRAVI_TEST_INSTALER.bat")
    required_files = ("app.py", "sync_server.py", "flash_worker.py",
                      "build_portable.py",
                      "IoT_Monitor_Beta.iss", "install_cp210x.cmd",
                      "allow_sync_firewall.cmd", "requirements-build.txt")
    missing = [name for name in required_files if not (ROOT / name).is_file()]
    if missing:
        return die("Nedostaju fajlovi u Desktop 0.9.2 builder folderu: " +
                   ", ".join(missing) + ". Raspakuj ispravljeni ZIP.")
    try:
        cp210x_enabled = check_cp210x_source()
    except (Exception, SystemExit) as exc:
        return die(str(exc))
    try:
        check_source_firmware()
    except (Exception, SystemExit) as exc:
        return die("Nedostaje ili nije ispravan factory firmware. "
                   "Kopiraj IoTMonitor.factory.bin i manifest.json iz prethodnog buildera "
                   "u folder firmware. Detalji: " + str(exc))
    print("[1/3] Pravim aplikaciju i portable paket. Zatvori SVE stare IoT Monitor instance!", flush=True)
    try:
        from build_portable import main as build_portable
        result = build_portable()
        if result != 0:
            return die("Pravljenje portable paketa nije uspelo.")
        validate_dist()
        verify_cp210x_bundled(cp210x_enabled)
    except (Exception, SystemExit) as exc:
        return die("Build je prekinut: " + str(exc) + "\n"
                   "Ako je WinError 5 na mongod.exe, zatvori staru aplikaciju "
                   "i sve procese koje je pokrenula, pa pokreni ponovo.")
    print("[2/3] Inno Setup pravi JEDAN instalacioni EXE...", flush=True)
    try:
        subprocess.run([str(iscc), str(ROOT / "IoT_Monitor_Beta.iss")], cwd=ROOT, check=True)
    except (OSError, subprocess.CalledProcessError) as exc:
        return die("Inno Setup kompajliranje nije uspelo: " + str(exc))
    setup = ROOT / "dist" / "setup" / "IoT_Monitor_Setup_Beta_0.9.2.exe"
    if not setup.is_file() or setup.stat().st_size < 10_000_000:
        return die("Instalacioni EXE nije nadjen ili je neocekivano mali: " + str(setup))
    sha = hashlib.sha256()
    with setup.open("rb") as f:
        for block in iter(lambda: f.read(4 * 1024 * 1024), b""):
            sha.update(block)
    checksum = sha.hexdigest()
    (setup.parent / "SHA256.txt").write_text(f"{checksum}  {setup.name}\n", encoding="utf-8")
    metadata = {"file": setup.name, "sha256": checksum, "bytes": setup.stat().st_size,
        "created_utc": datetime.now(timezone.utc).isoformat(), "version": "0.9.2-beta",
        "signed": False, "platform": "Windows 10/11 x64", "mode": "local",
        "cp210x_driver_bundled": cp210x_enabled}
    (setup.parent / "test_release.json").write_text(json.dumps(metadata, indent=2) + "\n", encoding="utf-8")
    print("\n[3/3] USPEH! Testni instalater je spreman:", flush=True)
    print("    " + str(setup), flush=True)
    print("    SHA-256: " + checksum, flush=True)
    print("    Velicina: %.1f MB" % (setup.stat().st_size / 1048576), flush=True)
    print("\nNe salji dok ne prodjes test na cistom Windows racunaru. ", flush=True)
    print("Napomena: EXE nije digitalno potpisan, MongoDB SSPL licence i MQTT bezbednost", flush=True)
    print("moraju biti provereni pre sire distribucije.", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
