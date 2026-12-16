

from __future__ import annotations

import os
import json
import hashlib
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

# Putanje build foldera
ROOT = Path(__file__).resolve().parent
NAME = "IoT Monitor"
DIST = ROOT / "dist"
APP_DIR = DIST / NAME
MONGO_DEST = APP_DIR / "mongodb" / "bin"
MOSQ_DEST = APP_DIR / "mosquitto"
VENV = ROOT / ".build_venv"


# Ispis poruke pri izradi aplikacije
def say(message: str) -> None:
    print(message, flush=True)


# Prijavljivanje greske u izradi
def fail(message: str) -> None:
    raise RuntimeError(message)


# Citanje putanje iz Windows podesavanja
def env_path(name: str) -> Path | None:
    value = os.environ.get(name, "").strip().strip('"')
    return Path(value) if value else None


# Pronalazenje instaliranog MongoDB servera
def find_mongod() -> Path:
    candidates = []
    custom = env_path("IOT_MONGOD_EXE")
    if custom:
        candidates.append(custom)
    for name in ("ProgramFiles", "ProgramW6432", "ProgramFiles(x86)"):
        base = env_path(name)
        if base:
            root = base / "MongoDB" / "Server"
            if root.is_dir():
                candidates.extend(sorted(root.glob("*/bin/mongod.exe"), reverse=True))
    executable = shutil.which("mongod.exe")
    if executable:
        candidates.append(Path(executable))
    found = next((p.resolve() for p in candidates if p.is_file()), None)
    if not found:
        fail("mongod.exe nije pronadjen. Postavi IOT_MONGOD_EXE na punu putanju do mongod.exe.")
    return found


# Pronalazenje instaliranog Mosquitto brokera
def find_mosquitto() -> Path:
    candidates = []
    custom = env_path("IOT_MOSQUITTO_EXE")
    if custom:
        candidates.append(custom)
    for name in ("ProgramFiles", "ProgramFiles(x86)"):
        base = env_path(name)
        if base:
            candidates.append(base / "mosquitto" / "mosquitto.exe")
    executable = shutil.which("mosquitto.exe")
    if executable:
        candidates.append(Path(executable))
    found = next((p.resolve() for p in candidates if p.is_file()), None)
    if not found:
        fail("mosquitto.exe nije pronadjen. Postavi IOT_MOSQUITTO_EXE na punu putanju do mosquitto.exe.")
    return found


# Provjera BIN i manifest fajlova
def validate_firmware():
    image = ROOT / "firmware" / "IoTMonitor.factory.bin"
    manifest = ROOT / "firmware" / "manifest.json"
    if not image.is_file() or not manifest.is_file():
        fail("Nedostaje kompajlirani firmware. U Arduino IDE-u koristi "
             "Sketch > Export Compiled Binary, pa pokreni 'py pripremi_firmware.py'. "
             "Tek zatim napravi EXE. Nije bezbedno isporuciti prazan instalater.")
    try:
        data = json.loads(manifest.read_text(encoding="utf-8"))
        blob = image.read_bytes()
        if (len(blob) < 0x10001 or blob[0x1000] != 0xe9
                or blob[0x8000:0x8002] != b"\xaa\x50"
                or blob[0x10000] != 0xe9):
            fail("Nije validan factory BIN za obicni ESP32. Proveri export/particije.")
        sha = hashlib.sha256(blob).hexdigest()
        if (data.get("chip") != "esp32" or data.get("offset") != "0x0"
                or data.get("image") != image.name
                or data.get("sha256") != sha
                or data.get("size_bytes") != image.stat().st_size):
            fail("Firmware manifest se ne slaze sa kompajliranim image-om.")
    except (ValueError, OSError) as exc:
        fail(f"Neispravan firmware paket: {exc}")
    say(f"Firmware OK: {image.name} ({image.stat().st_size} B)")


# Putanja do Python okruzenja za izradu
def exe_in_venv() -> Path:
    return VENV / "Scripts" / "python.exe"


# Pokretanje spoljne komande
def run(*args: str) -> None:
    say(" > " + " ".join(map(str, args)))
    subprocess.run([str(a) for a in args], cwd=ROOT, check=True)


# Priprema Python biblioteka za izradu EXE
def prepare_env() -> Path:
    python = exe_in_venv()
    if not python.exists():
        say("[1/5] Kreiram izolovano Python okruzenje za build...")
        run(sys.executable, "-m", "venv", str(VENV))
    if not python.exists():
        fail(f"Nije kreiran {python}")
    say("[2/5] Instaliram biblioteke samo za pravljenje EXE-a...")
    run(str(python), "-m", "pip", "install", "--disable-pip-version-check",
        "-r", str(ROOT / "requirements-build.txt"))
    return python


# Pakovanje MongoDB servera
def copy_mongo(mongod: Path) -> None:
    say(f"[4/5] Kopiram MongoDB: {mongod}")
    MONGO_DEST.mkdir(parents=True, exist_ok=True)

    source = mongod.parent
    needed = [mongod] + sorted(source.glob("*.dll"))
    for file in needed:
        shutil.copy2(file, MONGO_DEST / file.name)
    if not (MONGO_DEST / "mongod.exe").exists():
        fail("MongoDB kopiranje nije uspelo.")

    for folder in (source, source.parent, source.parent.parent):
        for pattern in ("LICENSE*", "COPYING*", "THIRD-PARTY*", "NOTICE*"):
            for file in folder.glob(pattern):
                if file.is_file() and file.stat().st_size < 5_000_000:
                    lic = APP_DIR / "legal" / "mongodb"
                    lic.mkdir(parents=True, exist_ok=True)
                    if not (lic / file.name).exists():
                        shutil.copy2(file, lic / file.name)


# Pakovanje MQTT brokera
def copy_mosquitto(mosquitto: Path) -> None:
    say(f"[4/5] Kopiram Mosquitto: {mosquitto}")
    MOSQ_DEST.mkdir(parents=True, exist_ok=True)
    source = mosquitto.parent

    needed = [mosquitto] + sorted(source.glob("*.dll"))
    for file in needed:
        shutil.copy2(file, MOSQ_DEST / file.name)
    if not (MOSQ_DEST / "mosquitto.exe").exists():
        fail("Mosquitto kopiranje nije uspelo.")
    for pattern in ("LICENSE*", "COPYING*", "EPL*", "EDL*", "NOTICE*"):
        for file in source.glob(pattern):
            if file.is_file() and file.stat().st_size < 5_000_000:
                lic = APP_DIR / "legal" / "mosquitto"
                lic.mkdir(parents=True, exist_ok=True)
                shutil.copy2(file, lic / file.name)


# Dodavanje CP210x USB drajvera ako je prisutan
def copy_optional_cp210x_driver() -> None:


    from pathlib import PurePosixPath

    archive = ROOT / "drivers" / "CP210x_Universal_Windows_Driver.zip"
    if not archive.is_file():
        say("[INFO] CP210x drajver nije dodat: klijent dobija USB pomoc i zvanicni link.")
        return

    driver_root = APP_DIR / "drivers" / "CP210x"
    allowed_extensions = {".inf", ".cat", ".sys", ".dll", ".cab"}
    known_inf_names = {"silabser.inf", "slabvcp.inf"}
    try:
        with zipfile.ZipFile(archive) as zf:
            infos = zf.infolist()
            if len(infos) > 250 or sum(i.file_size for i in infos) > 128 * 1024 * 1024:
                fail("CP210x ZIP je neocekivano velik ili ima previse fajlova.")

            selected = []
            skipped = []
            used_paths = set()
            for item in infos:


                name = item.filename.replace("\\", "/")
                rel = PurePosixPath(name)
                file_kind = (item.external_attr >> 16) & 0o170000
                if (rel.is_absolute() or ".." in rel.parts or not rel.parts
                        or ":" in name or "\x00" in name
                        or file_kind == 0o120000):
                    fail("Nepodrzana/sumnjiva putanja u CP210x ZIP-u: " + name)
                if item.is_dir():
                    continue
                if item.file_size > 32 * 1024 * 1024:
                    fail("Preveliki fajl u CP210x ZIP-u: " + name)

                ext = rel.suffix.casefold()
                if ext not in allowed_extensions or (ext == ".inf" and
                                                      rel.name.casefold() not in known_inf_names):
                    skipped.append(name)
                    continue
                normalized_path = "/".join(part.casefold() for part in rel.parts)
                if normalized_path in used_paths:
                    fail("Duplikat putanje u CP210x ZIP-u: " + name)
                used_paths.add(normalized_path)
                selected.append((item, rel))

            has_inf = any(rel.name.casefold() in known_inf_names for _, rel in selected)
            has_cat = any(rel.suffix.casefold() == ".cat" for _, rel in selected)
            has_sys = any(rel.suffix.casefold() == ".sys" for _, rel in selected)
            if not (has_inf and has_cat and has_sys):
                fail("CP210x ZIP nema potrebne Silabs INF/CAT/SYS fajlove. "
                     "Preuzmi CP210x Universal Windows Driver sa silabs.com.")

            for name in skipped:
                say("[INFO] Preskacem pomocni fajl drajvera: " + name)


            driver_root.mkdir(parents=True, exist_ok=True)
            for item, rel in selected:
                target = driver_root.joinpath(*rel.parts)
                target.parent.mkdir(parents=True, exist_ok=True)
                with zf.open(item) as source, target.open("wb") as out:
                    shutil.copyfileobj(source, out)

        (driver_root / "driver_ready.flag").write_text(
            "Originalni Silicon Labs ZIP dodat od strane autora; "
            "instalacija samo uz pristanak.\n", encoding="utf-8")
        say("[OK] CP210x INF/CAT/SYS upakovani; pomocne BAT/REG datoteke nisu ukljucene.")
        say("[OK] Offline Silicon Labs CP210x drajver ukljucen u paket (opciono).")
    except (OSError, zipfile.BadZipFile, EOFError) as exc:
        fail("CP210x ZIP nije ispravan: " + str(exc))


# Pakovanje portable foldera u ZIP
def zip_distribution() -> Path:
    say("[5/5] Kreiram ZIP koji klijent dobija...")
    out = DIST / "IoT_Monitor_Portable_Windows.zip"
    if out.exists():
        out.unlink()
    with zipfile.ZipFile(out, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=6,
                         allowZip64=True) as zf:
        for file in APP_DIR.rglob("*"):
            if file.is_file():
                zf.write(file, file.relative_to(DIST))
    return out


# Redoslijed koraka za izradu portable programa
def main() -> int:
    if sys.platform != "win32":
        fail("Windows EXE mora se graditi na Windows racunaru. Pokreni napravi_portable.bat.")
    if sys.version_info < (3, 10):
        fail("Za build je potreban Python 3.10 ili noviji.")

    required_sources = ["app.py", "sync_server.py", "flash_worker.py",
                        "requirements-build.txt", "iot_monitor.ico"]
    missing = [name for name in required_sources if not (ROOT / name).is_file()]
    if missing:
        fail("Nedostaju fajlovi u Desktop 0.9.2 builder folderu: " +
             ", ".join(missing) + ". Raspakuj ispravljeni paket.")
    validate_firmware()


    mongo = find_mongod()
    mosq = find_mosquitto()
    say("MongoDB izvor: " + str(mongo))
    say("Mosquitto izvor: " + str(mosq))
    python = prepare_env()
    say("[3/5] Pravim Windows aplikaciju (PyInstaller onedir/windowed)...")
    run(str(python), "-m", "PyInstaller", "--noconfirm", "--clean",
        "--onedir", "--windowed", "--icon", str(ROOT / "iot_monitor.ico"), "--name", NAME,
        "--distpath", str(DIST), "--workpath", str(ROOT / ".build" / "work"),
        "--specpath", str(ROOT / ".build"), str(ROOT / "app.py"))

    result = APP_DIR / (NAME + ".exe")
    if not result.is_file():
        fail(f"EXE nije napravljen: {result}")
    say("[3/5] Pravim prateci flash worker (esptool, bez zasebnog Pythona)...")
    run(str(python), "-m", "PyInstaller", "--noconfirm", "--clean",
        "--onefile", "--console", "--name", "iot_flash_worker",
        "--collect-all", "esptool",
        "--distpath", str(APP_DIR), "--workpath", str(ROOT / ".build" / "worker"),
        "--specpath", str(ROOT / ".build"), str(ROOT / "flash_worker.py"))
    worker = APP_DIR / "iot_flash_worker.exe"
    if not worker.is_file():
        fail("Flash worker nije napravljen.")
    firmware_dest = APP_DIR / "firmware"
    firmware_dest.mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "firmware" / "IoTMonitor.factory.bin", firmware_dest)
    shutil.copy2(ROOT / "firmware" / "manifest.json", firmware_dest)
    copy_mongo(mongo)
    copy_mosquitto(mosq)
    shutil.copy2(ROOT / "iot_monitor.ico", APP_DIR / "iot_monitor.ico")
    copy_optional_cp210x_driver()
    if (ROOT / "UPUTSTVO_KLIJENT.txt").is_file():
        shutil.copy2(ROOT / "UPUTSTVO_KLIJENT.txt", APP_DIR / "PROČITAJ_ME.txt")
    result_zip = zip_distribution()

    say("\nUSPEH! Portable paket je spreman za testiranje na cistom Windows-u:")
    say("  Folder: " + str(APP_DIR))
    say("  EXE:    " + str(result))
    say("  ZIP:    " + str(result_zip))
    say("\nVAZNO: Proveri potrebne VC++ runtime DLL-ove i licence pre slanja klijentima.")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (RuntimeError, OSError, subprocess.CalledProcessError) as exc:
        say("\nGRESKA: " + str(exc))
        sys.exit(1)
