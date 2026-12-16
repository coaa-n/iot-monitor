

from __future__ import annotations

from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import hmac
import ipaddress
import json
import re
from urllib.parse import parse_qs, urlsplit

# Port i pravila za ID senzora
API_PORT = 8765
NODE_RE = re.compile(r"[A-Za-z0-9_-]{1,32}\Z")
HWID_RE = re.compile(r"[A-Fa-f0-9]{12}\Z")


# Greske HTTP servera
class ApiError(Exception):
    # Cuvanje sifre greske i poruke
    def __init__(self, status: int, detail: str):
        super().__init__(detail)
        self.status = status


# Pravila obrade Android HTTP zahtjeva
def make_handler(token: str, list_nodes, register, rename, remove, history, *, trend=None, stats=None):


    # Obrada zahtjeva sa telefona
    class Handler(BaseHTTPRequestHandler):
        server_version = 'IoTMonitorSync/0.2'
        sys_version = ''

        # Kontrola ispisivanja HTTP logova
        def log_message(self, fmt, *args):
            pass

        # Slanje JSON odgovora telefonu
        def _send(self, code, data):
            raw = json.dumps(data, ensure_ascii=False, separators=(',', ':')).encode('utf-8')
            self.send_response(code)
            self.send_header('Content-Type', 'application/json; charset=utf-8')
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Content-Type-Options', 'nosniff')
            self.send_header('Content-Length', str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        # Provjera pristupnog koda i lokalne adrese
        def _authenticated(self):
            try:
                address = ipaddress.ip_address(self.client_address[0])
                if not (address.is_private or address.is_loopback):
                    raise ApiError(403, 'Dozvoljen je samo pristup iz privatne lokalne mreze.')
            except ValueError:
                raise ApiError(403, 'Nedozvoljena adresa.') from None
            bearer = self.headers.get('Authorization', '')
            if not bearer.startswith('Bearer ') or not hmac.compare_digest(bearer[7:], token):
                raise ApiError(401, 'Pogresan pristupni kod. Proveri kod u desktop aplikaciji.')

        # Citanje i provjera JSON podataka
        def _body(self):
            try:
                n = int(self.headers.get('Content-Length', '-1'))
            except ValueError:
                raise ApiError(400, 'Neispravna velicina zahteva.') from None
            if n < 2 or n > 4096:
                raise ApiError(413, 'Neispravna velicina zahteva.')
            try:
                value = json.loads(self.rfile.read(n))
                if not isinstance(value, dict):
                    raise ValueError('Expected JSON object')
                return value
            except (ValueError, UnicodeDecodeError):
                raise ApiError(400, 'Zahtev mora biti JSON objekat.') from None

        # Provjera ID oznake senzora
        def _id(self, value):
            if not NODE_RE.fullmatch(value):
                raise ApiError(400, 'Neispravan Node ID.')
            return value

        # Izvrsavanje odgovarajuce HTTP operacije
        def _run(self, method):
            try:
                self._authenticated()
                u = urlsplit(self.path)
                path = u.path
                if method == 'GET' and path == '/api/v1/health':
                    return self._send(200, {'ok': True, 'version': 2})
                if method == 'GET' and path == '/api/v1/nodes':
                    return self._send(200, {'nodes': list_nodes()})
                if method == 'POST' and path == '/api/v1/nodes':
                    body = self._body()
                    nid = self._id(str(body.get('id', '')))
                    name = body.get('name', '')
                    hwid = body.get('hwid', '')
                    if not isinstance(name, str) or not 1 <= len(name.strip()) <= 40:
                        raise ApiError(400, 'Naziv mora imati 1 do 40 znakova.')
                    if not isinstance(hwid, str) or not HWID_RE.fullmatch(hwid):
                        raise ApiError(400, 'Nedostaje validan HW ID senzora.')
                    register(nid, name.strip(), hwid)
                    return self._send(201, {'ok': True})
                m = re.fullmatch(r'/api/v1/nodes/([^/]+)(/history|/trend|/stats)?', path)
                if m:
                    nid = self._id(m.group(1))
                    if method == 'GET' and m.group(2) == '/history':
                        params = parse_qs(u.query)
                        try:
                            since = int(params.get('since_ms', ['0'])[0])
                            limit = int(params.get('limit', ['1000'])[0])
                        except ValueError:
                            raise ApiError(400, 'Neispravan parametar istorije.') from None
                        if not 0 <= since <= 4102444800000 or not 1 <= limit <= 5000:
                            raise ApiError(400, 'Period ili limit je izvan opsega.')
                        return self._send(200, {'readings': history(nid, since, limit)})
                    if method == 'GET' and m.group(2) == '/trend':
                        if trend is None:
                            raise ApiError(404, 'Grafikon nije podrzan u ovoj verziji.')
                        params = parse_qs(u.query)
                        try:
                            since = int(params.get('since_ms', ['0'])[0])
                            max_points = int(params.get('max_points', ['350'])[0])
                        except ValueError:
                            raise ApiError(400, 'Neispravan parametar grafikona.') from None
                        if not 0 <= since <= 4102444800000 or not 2 <= max_points <= 600:
                            raise ApiError(400, 'Period ili broj tacaka je izvan opsega.')
                        return self._send(200, {'readings': trend(nid, since, max_points)})
                    if method == 'GET' and m.group(2) == '/stats':
                        if stats is None:
                            raise ApiError(404, 'Dnevna statistika nije podrzana u ovoj verziji.')
                        return self._send(200, stats(nid))
                    if method == 'PUT' and m.group(2) is None:
                        body = self._body()
                        name = body.get('name', '')
                        if not isinstance(name, str) or not 1 <= len(name.strip()) <= 40:
                            raise ApiError(400, 'Neispravan naziv senzora.')
                        rename(nid, name.strip())
                        return self._send(200, {'ok': True})
                    if method == 'DELETE' and m.group(2) is None:
                        remove(nid)
                        return self._send(200, {'ok': True})
                raise ApiError(404, 'Nepostojeca ruta.')
            except ApiError as exc:
                self._send(exc.status, {'error': str(exc)})
            except TimeoutError:
                self._send(503, {'error': 'Desktop GUI trenutno nije dostupan.'})
            except Exception as exc:

                print('SYNC API greska:', type(exc).__name__, str(exc))
                self._send(500, {'error': 'Interna greska desktop servisa.'})

        # Obrada GET zahtjeva
        def do_GET(self):
            self._run('GET')

        # Obrada POST zahtjeva
        def do_POST(self):
            self._run('POST')

        # Obrada PUT zahtjeva
        def do_PUT(self):
            self._run('PUT')

        # Obrada DELETE zahtjeva
        def do_DELETE(self):
            self._run('DELETE')

    return Handler


# Pokretanje HTTP servera za telefon
def serve(token, list_nodes, register, rename, remove, history, port=API_PORT, *, trend=None, stats=None):
    server = ThreadingHTTPServer(('0.0.0.0', port), make_handler(
        token, list_nodes, register, rename, remove, history, trend=trend, stats=stats))
    server.daemon_threads = True
    return server
