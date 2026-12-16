
import json
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen

from sync_server import ApiError, serve


# Automatski testovi Android HTTP servera
class ApiTests(unittest.TestCase):
    # Priprema laznih senzora i testnog servera
    def setUp(self):
        self.nodes = {}
        self.samples = [{'ts': 1000, 'temp': 21.5, 'hum': 45.2}]

        # Vraca listu testnih senzora
        def list_nodes():
            return list(self.nodes.values())

        # Dodaje testni senzor
        def register(nid, name, hwid):
            if hwid != 'ABCDEF012345':
                raise ApiError(409, 'HW mismatch')
            self.nodes[nid] = {'id': nid, 'name': name, 'hwid': hwid}

        # Mijenja naziv testnog senzora
        def rename(nid, name):
            if nid not in self.nodes:
                raise ApiError(404, 'Missing node')
            self.nodes[nid]['name'] = name

        # Uklanja testni senzor
        def remove(nid):
            if nid not in self.nodes:
                raise ApiError(404, 'Missing node')
            self.nodes.pop(nid)

        # Vraca unaprijed zadana testna mjerenja
        def history(nid, since, limit):
            if nid not in self.nodes:
                raise ApiError(404, 'Missing node')
            return self.samples[:limit]

        self.server = serve('test-token-123', list_nodes, register, rename, remove, history, port=0)
        threading.Thread(target=self.server.serve_forever, daemon=True).start()
        self.base = f'http://127.0.0.1:{self.server.server_port}/api/v1'

    # Zatvaranje servera nakon testa
    def tearDown(self):
        self.server.shutdown()
        self.server.server_close()

    # Slanje probnog HTTP zahtjeva
    def call(self, path, method='GET', body=None, token='test-token-123'):
        req = Request(self.base + path,
                      data=json.dumps(body).encode('utf8') if body is not None else None,
                      headers={'Authorization': 'Bearer ' + token,
                               'Content-Type': 'application/json'}, method=method)
        try:
            with urlopen(req, timeout=3) as response:
                return response.status, json.load(response)
        except HTTPError as exc:
            return exc.code, json.load(exc)

    # Provjera pristupnog koda
    def test_access_restricted_by_token(self):
        self.assertEqual(self.call('/nodes', token='wrong')[0], 401)
        self.assertEqual(self.call('/nodes')[1], {'nodes': []})

    # Test dodavanja, preimenovanja, istorije i brisanja
    def test_register_rename_read_history_remove(self):
        self.assertEqual(self.call('/nodes', method='POST', body={
            'id':'node3','name':'Soba','hwid':'ABCDEF012345'})[0], 201)
        self.assertEqual(self.call('/nodes')[1]['nodes'][0]['name'], 'Soba')
        self.assertEqual(self.call('/nodes/node3', 'PUT', {'name':'Spavaca'})[0], 200)
        self.assertEqual(self.call('/nodes/node3/history?since_ms=0&limit=10')[1]['readings'], self.samples)
        self.assertEqual(self.call('/nodes/node3', 'DELETE')[0], 200)
        self.assertEqual(self.call('/nodes')[1]['nodes'], [])

    # Test odbijanja pogresnog ID i hardverskog identifikatora
    def test_rejects_invalid_identifiers_and_hardware(self):
        self.assertEqual(self.call('/nodes', 'POST', {'id':'bad/id','name':'Bad','hwid':'ABCDEF012345'})[0], 400)
        self.assertEqual(self.call('/nodes', 'POST', {'id':'node1','name':'Bad','hwid':'BAAAAA000000'})[0], 409)
        self.assertEqual(self.call('/nodes/node1/history?limit=5001')[0], 400)


if __name__ == '__main__':
    unittest.main()
