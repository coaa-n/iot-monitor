
import json
import threading
import unittest
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from sync_server import serve

# Automatski testovi grafikona i statistike
class GraphApiTests(unittest.TestCase):
    # Pokretanje probnog servera sa unaprijed zadanim mjerenjima
    def setUp(self):
        self.calls=[]
        self.server=serve('local-test-token', lambda: [], lambda *a:None,
            lambda *a:None, lambda *a:None,
            lambda nid, since, limit:[], port=0,
            trend=lambda nid,since,points:[{'ts':since+1000,'temp':22.5,'hum':46.5}],
            stats=lambda nid:{'tmin':18.0,'tmax':25.0,'hmin':40.0,'hmax':60.0})
        threading.Thread(target=self.server.serve_forever,daemon=True).start()
        self.base=f'http://127.0.0.1:{self.server.server_port}/api/v1'
    # Zaustavljanje probnog servera
    def tearDown(self):
        self.server.shutdown();self.server.server_close()
    # Slanje probnog HTTP zahtjeva
    def request(self,path,token='local-test-token'):
        r=Request(self.base+path,headers={'Authorization':'Bearer '+token})
        try:
            with urlopen(r,timeout=3) as response:return response.status,json.load(response)
        except HTTPError as e:return e.code,json.load(e)
    # Provjera statistike i prikaza vremenskih podataka
    def test_stats_and_trend(self):
        code,d=self.request('/nodes/node1/stats');self.assertEqual(code,200)
        self.assertEqual(d['tmin'],18.0)
        code,d=self.request('/nodes/node1/trend?since_ms=1700000000000&max_points=100')
        self.assertEqual(code,200);self.assertEqual(len(d['readings']),1)
        self.assertEqual(d['readings'][0]['temp'],22.5)
    # Provjera tokena i neispravnih parametara
    def test_auth_and_validation(self):
        self.assertEqual(self.request('/nodes/node1/stats',token='incorrect')[0],401)
        self.assertEqual(self.request('/nodes/node1/trend?since_ms=0&max_points=601')[0],400)
        self.assertEqual(self.request('/nodes/node1/trend?since_ms=abc&max_points=100')[0],400)
        self.assertEqual(self.request('/nodes/node1/../bad')[0],404)

if __name__=='__main__': unittest.main()
