

from __future__ import annotations
import hashlib
import io
from pathlib import Path
import urllib.request
from urllib.parse import urlsplit
import zipfile

OFFICIAL = 'https://www.silabs.com/documents/public/software/CP210x_Universal_Windows_Driver.zip'
ROOT = Path(__file__).resolve().parent
TARGET = ROOT / 'drivers' / 'CP210x_Universal_Windows_Driver.zip'


# Preuzimanje originalnog CP210x drajvera
def download():
    print('Silicon Labs CP210x Universal Windows Driver')
    print('Izvor: ' + OFFICIAL)
    print('VAZNO: Paket mozete ukljuciti u svoj instalater samo uz odgovarajuca prava')
    print('na redistribuciju prema vazecoj licenci proizvodjaca.')
    print('Windows instalacija drajvera zahteva posebnu potvrdu korisnika/UAC.')
    if input('Proverio sam uslove i zelim preuzimanje sa silabs.com [DA/ne]: ').strip().upper() != 'DA':
        print('Preuzimanje otkazano. Koristi zvanicni link iz aplikacije.'); return 1
    req = urllib.request.Request(OFFICIAL,headers={'User-Agent': 'IoTMonitorBetaBuilder/0.9.1'})
    with urllib.request.urlopen(req, timeout=45) as response:
        parsed = urlsplit(response.geturl())
        if parsed.scheme != 'https' or parsed.hostname not in ('www.silabs.com', 'silabs.com'):
            raise RuntimeError('HTTPS preuzimanje sa silabs.com je obavezno.')
        max_size = 50*1024*1024
        data = response.read(max_size+1)
    if len(data)>max_size:
        raise RuntimeError('Drajver je neocekivano veliki (>50MB).')
    if not zipfile.is_zipfile(io.BytesIO(data)):
        raise RuntimeError('Preuzet fajl nije ZIP. Mozda je Silicon Labs promenio stranicu.')
    with zipfile.ZipFile(io.BytesIO(data)) as f:
        names=[Path(i.filename.replace('\\','/')).name.lower() for i in f.infolist()]
        if not any(n in ('silabser.inf','slabvcp.inf') for n in names) or not any(n.endswith('.cat') for n in names):
            raise RuntimeError('ZIP nema ocekivani drajver INF i CAT.')
    TARGET.parent.mkdir(exist_ok=True)
    part=TARGET.with_suffix('.part')
    part.write_bytes(data)
    part.replace(TARGET)
    print('[OK] Preuzet originalni paket:',TARGET)
    print('SHA256:', hashlib.sha256(data).hexdigest())
    print('Pokreni sada NAPRAVI_TEST_INSTALER.bat; u Setup ce biti opcija za drajver.')
    return 0


if __name__=='__main__':
    try:
        raise SystemExit(download())
    except (OSError, RuntimeError, zipfile.BadZipFile) as exc:
        print('[GRESKA]',exc)
        print('Alternativa: otvori zvanicnu Silicon Labs stranicu i rucno postavi ZIP u drivers folder.')
        raise SystemExit(1)
