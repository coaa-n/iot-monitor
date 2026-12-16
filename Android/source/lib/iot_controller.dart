import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'history_store.dart';
import 'models.dart';
import 'sync_api.dart';

class IoTController extends ChangeNotifier {
  IoTController._();
  static final IoTController instance = IoTController._();

  static const _native = MethodChannel('iot_monitor/wifi');
  static const int mqttPort = 1884;
  final HistoryStore history = HistoryStore();
  SharedPreferences? _prefs;
  MqttServerClient? _mqtt;
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _events;
  Timer? _ticker;
  bool _busy = false;
  bool _ready = false;
  bool _syncBusy = false;
  String syncToken = '';
  String syncStatus = 'Nije upareno sa desktopom';
  Set<String> _serverKnown = <String>{};
  DesktopSyncApi? get syncApi => brokerHost.isNotEmpty && syncToken.isNotEmpty
      ? DesktopSyncApi(host: brokerHost, token: syncToken) : null;
  bool get syncEnabled => syncApi != null;

  String brokerHost = '';
  String connectionStatus = 'Nije povezano';
  String message = '';
  final Map<String, SensorNode> nodes = {};
  final Map<String, PairCandidate> candidates = {};
  final Map<String, Completer<String>> pending = {};
  bool get connected => _mqtt?.connectionStatus?.state == MqttConnectionState.connected;
  bool get busy => _busy;
  List<SensorNode> get registered => nodes.values.toList()..sort((a,b) => a.name.compareTo(b.name));
  List<PairCandidate> get pairing => candidates.values.where((p) => DateTime.now().difference(p.seen).inMinutes < 5).toList();

  Future<void> initialize() async {
    if (_ready) return;
    _prefs = await SharedPreferences.getInstance();
    await history.open();
    for (final sensor in decodeNodes(_prefs!.getString('registered_nodes') ?? '[]')) {
      nodes[sensor.id] = sensor;
    }
    brokerHost = _prefs!.getString('broker_host') ?? '';
    syncToken = _prefs!.getString('sync_token') ?? '';
    _serverKnown = _prefs!.getStringList('server_node_ids')?.toSet() ?? <String>{};
    _ready = true;
    _ticker = Timer.periodic(const Duration(seconds: 7), (_) async {
      // Ponovno povezivanje kada telefon napusti ESP32 AP i vrati se na ruter.
      candidates.removeWhere((_, p) => DateTime.now().difference(p.seen).inMinutes >= 5);
      if (!_busy && !connected && brokerHost.isNotEmpty) await connect();
      if (syncEnabled && !_syncBusy) {
        // Ne zaustavljamo MQTT kada lokalni HTTP API nije dostupan.
        unawaited(syncFromDesktop());
      }
      notifyListeners();
    });
    notifyListeners();
    if (brokerHost.isNotEmpty) await connect();
    if (syncEnabled) unawaited(syncFromDesktop());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _events?.cancel();
    _mqtt?.disconnect();
    super.dispose();
  }

  Future<void> saveRegistered() async {
    await _prefs!.setString('registered_nodes', jsonEncode(nodes.values.map((n) => n.serialize()).toList()));
    notifyListeners();
  }

  Future<void> pairDesktop(String code) async {
    final apiHost = brokerHost;
    if (InternetAddress.tryParse(apiHost)?.type != InternetAddressType.IPv4) {
      throw Exception('Prvo pronađi desktop ili unesi njegovu IPv4 adresu.');
    }
    final clean = code.trim().toUpperCase();
    if (clean.length != 5) throw Exception('Unesi pristupni kod od 5 karaktera iz desktop aplikacije.');
    await DesktopSyncApi(host: apiHost, token: clean).ping();
    // Sa promenom desktopa ne smeju se brisati prethodni lokalni senzori.
    if (syncToken != clean) _serverKnown = <String>{};
    syncToken = clean;
    await _prefs!.setString('sync_token', clean);
    await _prefs!.setStringList('server_node_ids', _serverKnown.toList());
    await syncFromDesktop();
  }

  Future<void> syncFromDesktop() async {
    if (_syncBusy) return;
    final api = syncApi;
    if (api == null) return;
    _syncBusy = true;
    try {
      final latest = await api.nodes();
      final seen = <String>{};
      final newlyAdded = <String>[];
      String? conflict;
      for (final item in latest) {
        final id = '${item['id'] ?? ''}';
        if (!RegExp(r'^[A-Za-z0-9_-]{1,32}$').hasMatch(id)) continue;
        final hwid = '${item['hwid'] ?? ''}';
        final previous = nodes[id];
        if (previous != null && previous.hwid.isNotEmpty && hwid.isNotEmpty && previous.hwid != hwid) {
          // Nikada ne zameni vlasnistvo nad ID-jem drugom fizickom plocicom.
          conflict = id;
          seen.add(id); // Sačuvaj lokalni zapis; ne prepisuj konfliktni HW ID.
          continue;
        }
        seen.add(id);
        if (previous == null) newlyAdded.add(id);
        final node = previous ?? SensorNode(id: id, name: '${item['name'] ?? id}', hwid: hwid);
        node.name = '${item['name'] ?? id}';
        if (hwid.isNotEmpty) node.hwid = hwid;
        // Ako telefon već prima MQTT data, ona ima prioritet nad API snimkom.
        if (!node.online) {
          node.temp = (item['temp'] as num?)?.toDouble() ?? node.temp;
          node.hum = (item['hum'] as num?)?.toDouble() ?? node.hum;
          final incoming = '${item['status'] ?? node.status}';
          if (incoming == 'sleeping') node.sleepStartedAt ??= DateTime.now();
          node.status = incoming;
        }
        nodes[id] = node;
      }
      // Uklanjamo samo ID-jeve koje je telefon ranije video na serveru.
      // Lokalne registracije iz prve APK verzije ostaju sacuvane.
      for (final id in _serverKnown.difference(seen)) {
        nodes.remove(id);
      }
      _serverKnown = seen;
      await _prefs!.setStringList('server_node_ids', seen.toList());
      await saveRegistered();
      // INFO / STATUS zadrzane MQTT poruke treba ponovo procitati za novopreuzete senzore.
      if (connected) {
        for (final id in newlyAdded) {
          _mqtt!.subscribe('diplomski/$id/info', MqttQos.atMostOnce);
          _mqtt!.subscribe('diplomski/$id/status', MqttQos.atMostOnce);
        }
      }
      syncStatus = conflict == null
          ? 'Sinhronizovano sa desktopom · ${seen.length} senzora'
          : 'Konflikt identiteta senzora $conflict - proveri HW ID.';
    } catch (e) {
      syncStatus = 'Sinhronizacija nije dostupna: $e';
      notifyListeners();
    } finally {
      _syncBusy = false;
    }
  }

  Future<List<Reading>> readHistory(String id, Duration period, {int limit = 5000}) async {
    final api = syncApi;
    if (api != null && _serverKnown.contains(id)) {
      try {
        return await api.history(id, DateTime.now().subtract(period), limit: limit);
      } catch (e) {
        syncStatus = 'Desktop istorija nije dostupna; prikazujem lokalnu.';
      }
    }
    return history.read(id, period, limit: limit);
  }

  Future<List<Reading>> readTrendHistory(String id, Duration period) async {
    final api = syncApi;
    if (api != null && _serverKnown.contains(id)) {
      try {
        return await api.trend(id, DateTime.now().subtract(period));
      } catch (e) {
        syncStatus = 'Desktop grafikon nije dostupan; koristim lokalne podatke.';
        notifyListeners();
      }
    }
    return history.trend(id, period);
  }

  Future<DailyStats> readDailyStats(String id) async {
    final api = syncApi;
    if (api != null && _serverKnown.contains(id)) {
      try {
        return await api.dailyStats(id);
      } catch (e) {
        syncStatus = 'Dnevna statistika nije dostupna sa desktopa; prikazujem lokalnu.';
        notifyListeners();
      }
    }
    return history.dailyStats(id);
  }

  Future<void> register(PairCandidate pair, String displayName) async {
    if (!RegExp(r'^[A-Za-z0-9_-]{1,32}$').hasMatch(pair.id)) throw Exception('Neispravan Node ID.');
    if (displayName.trim().isEmpty || displayName.trim().length > 40) throw Exception('Naziv mora imati 1-40 karaktera.');
    final previous = nodes[pair.id];
    if (previous != null && previous.hwid.isNotEmpty && previous.hwid != pair.hwid) {
      throw Exception('ID već pripada drugom fizičkom senzoru.');
    }
    // Desktop dozvoljava upis samo za isti HW ID u aktivnom /pair rezimu.
    // Ako je sinhronizacija uključena, ne pravi lokalno registrovan senzor
    // dok desktop ne potvrdi transakciju.
    if (syncEnabled) {
      await syncApi!.register(pair.id, displayName.trim(), pair.hwid);
      _serverKnown.add(pair.id);
      await _prefs!.setStringList('server_node_ids', _serverKnown.toList());
    }
    nodes[pair.id] = SensorNode(id: pair.id, name: displayName.trim(), hwid: pair.hwid)
      ..info = previous?.info ?? {};
    candidates.remove(pair.id);
    await saveRegistered();
    // Naknadno pojedinačno pretplaćivanje vraća retained INFO i STATUS,
    // iako je njihov prvi MQTT dolazak bio pre korisnikovog prihvatanja senzora.
    if (connected) {
      for (final kind in ['info', 'status']) {
        _mqtt!.subscribe('diplomski/${pair.id}/$kind', MqttQos.atMostOnce);
      }
    }
  }

  Future<void> rename(String id, String name) async {
    if (name.trim().isEmpty || name.trim().length > 40) throw Exception('Naziv mora imati 1-40 karaktera.');
    if (syncEnabled && _serverKnown.contains(id)) await syncApi!.rename(id, name.trim());
    nodes[id]?.name = name.trim();
    await saveRegistered();
  }

  Future<void> remove(String id) async {
    if (syncEnabled && _serverKnown.contains(id)) {
      await syncApi!.remove(id);
      _serverKnown.remove(id);
      await _prefs!.setStringList('server_node_ids', _serverKnown.toList());
    }
    nodes.remove(id);
    await saveRegistered();
    // Istoriju namerno čuvamo, kao desktop. ESP32 nije resetovan.
  }

  Future<String?> discoverBroker() async {
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      final done = Completer<String?>();
      final sub = sock.listen((event) {
        if (event != RawSocketEvent.read || done.isCompleted) return;
        final dg = sock?.receive();
        if (dg == null) return;
        try {
          final j = jsonDecode(utf8.decode(dg.data)) as Map<String, dynamic>;
          final ip = (j['ip'] ?? '').toString();
          final port = j['port'];
          if (j['service'] == 'iot-monitor-mqtt' && port == mqttPort && InternetAddress.tryParse(ip)?.type == InternetAddressType.IPv4) {
            done.complete(ip);
          }
        } catch (_) {}
      });
      sock.send(utf8.encode('IOT_MONITOR_DISCOVER_V1'), InternetAddress('255.255.255.255'), 37021);
      final value = await done.future.timeout(const Duration(seconds: 3), onTimeout: () => null);
      await sub.cancel();
      if (value != null) await setBroker(value);
      return value;
    } catch (_) { return null; }
    finally { sock?.close(); }
  }

  Future<void> setBroker(String ip) async {
    final address = InternetAddress.tryParse(ip.trim());
    if (address == null || address.type != InternetAddressType.IPv4) {
      throw Exception('Unesi ispravnu IPv4 adresu računara, npr. 192.168.1.20.');
    }
    if (brokerHost.isNotEmpty && brokerHost != address.address && syncEnabled) {
      // Nova IP adresa (DHCP) moze biti isti desktop; kod ostaje,
      // a identitet senzora server dodatno proverava preko HW ID-ja.
      syncStatus = 'Proveravam novu adresu desktopa...';
    }
    brokerHost = address.address;
    await _prefs!.setString('broker_host', brokerHost);
    disconnect();
    await connect();
    if (syncEnabled) unawaited(syncFromDesktop());
  }

  void disconnect() {
    _events?.cancel(); _events = null;
    _mqtt?.disconnect(); _mqtt = null;
    connectionStatus = 'Nije povezano';
    notifyListeners();
  }

  Future<void> connect() async {
    if (_busy || brokerHost.isEmpty || connected) return;
    _busy = true;
    connectionStatus = 'Povezujem se na $brokerHost:$mqttPort...';
    notifyListeners();
    try {
      _events?.cancel();
      _mqtt?.disconnect();
      final clientId = 'iot_android_${DateTime.now().microsecondsSinceEpoch}';
      final client = MqttServerClient.withPort(brokerHost, clientId, mqttPort);
      client.logging(on: false);
      client.keepAlivePeriod = 20;
      client.connectTimeoutPeriod = 5000;
      client.autoReconnect = false;
      client.onDisconnected = () {
        connectionStatus = 'Veza prekinuta - pokušavam ponovo';
        notifyListeners();
      };
      client.connectionMessage = MqttConnectMessage()
          .withClientIdentifier(clientId).startClean();
      _mqtt = client;
      await client.connect().timeout(const Duration(seconds: 9));
      if (client.connectionStatus?.state != MqttConnectionState.connected) throw Exception('Broker je odbio povezivanje.');
      for (final topic in ['diplomski/+/info','diplomski/+/status','diplomski/+/data',
                           'diplomski/+/response','diplomski/+/pair']) {
        client.subscribe(topic, MqttQos.atMostOnce);
      }
      _events = client.updates?.listen((messages) {
        for (final update in messages) { _onMqtt(update.topic, update.payload as MqttPublishMessage); }
      });
      connectionStatus = 'POVEZANO: $brokerHost:$mqttPort';
    } catch (e) {
      connectionStatus = 'Nema veze sa brokerom na $brokerHost:$mqttPort';
      message = '$e';
      _mqtt?.disconnect(); _mqtt = null;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void _onMqtt(String topic, MqttPublishMessage msg) {
    final parts = topic.split('/');
    if (parts.length != 3 || parts.first != 'diplomski') return;
    final id = parts[1], type = parts[2];
    if (!RegExp(r'^[a-zA-Z0-9_-]{1,32}$').hasMatch(id)) return;
    final raw = MqttPublishPayload.bytesToStringAsString(msg.payload.message);
    if (type == 'pair') {
      if (msg.header?.retain == true) return;
      try {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        final hwid = '${m['hwid'] ?? ''}';
        if (m['mode'] == 'pairing' && m['id'] == id && RegExp(r'^[A-Fa-f0-9]{12}$').hasMatch(hwid)) {
          if (!nodes.containsKey(id) || (syncEnabled && !_serverKnown.contains(id))) {
            candidates[id] = PairCandidate(id: id, hwid: hwid,
              name: '${m['name'] ?? ''}', seen: DateTime.now());
            notifyListeners();
          }
        }
      } catch (_) {}
      return;
    }
    final node = nodes[id];
    if (node == null) return; // Izbrisani i neregistrovani senzori se ne vraćaju automatski.
    if (type == 'status') {
      final state = raw.trim().toLowerCase();
      if (state == 'sleeping') node.sleepStartedAt = DateTime.now();
      if (state == 'online') node.sleepStartedAt = null;
      node.status = state;
      notifyListeners();
      return;
    }
    if (type == 'response') {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        if (j['event'] == 'options_result') {
          final request = pending.remove('${j['req']}');
          if (request != null && !request.isCompleted) {
            request.complete(j['ok'] == true ? 'Sačuvano' : 'Greška: ${j['error'] ?? 'nepoznata'}');
          }
        }
      } catch (_) {}
      return;
    }
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      if (type == 'info') {
        final hwid = '${j['hwid'] ?? ''}';
        if (node.hwid.isNotEmpty && hwid.isNotEmpty && node.hwid != hwid) return;
        node.info = j;
        notifyListeners();
      } else if (type == 'data') {
        // Retained podatak može prikazati poslednju vrednost, ali ne sme kreirati novi uzorak.
        final temp = (j['temp'] as num).toDouble();
        final hum = (j['hum'] as num).toDouble();
        node.temp = temp; node.hum = hum;
        if (msg.header?.retain != true) {
          node.lastSeen = DateTime.now();
          node.status = 'online';
          node.sleepStartedAt = null;
          unawaited(history.add(id, temp, hum).catchError((_) {}));
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<String> changeMeasurementOptions(String id, int seconds, bool sleep) async {
    final node = nodes[id];
    if (node == null || !connected) throw Exception('Senzor ili MQTT veza nisu dostupni.');
    if (seconds < 1 || seconds > 86400) throw Exception('Interval mora biti 1-86400 sekundi.');
    final info = node.info;
    final fields = <String, String>{
      'ssid': '${info['ssid'] ?? ''}',
      'broker': '${info['broker_active'] ?? info['broker'] ?? brokerHost}',
      'nodeId': id,
      'ipPlocice': '${info['ip'] ?? ''}',
      'gateway': '${info['gateway'] ?? ''}',
      'subnet': '${info['subnet'] ?? ''}',
      'dns': '${info['dns'] ?? ''}',
    };
    if (fields['ssid']!.isEmpty || fields.values.any((v) => v.isEmpty) ||
        !['broker','ipPlocice','gateway','subnet','dns'].every((k) => InternetAddress.tryParse(fields[k]!)?.type == InternetAddressType.IPv4)) {
      throw Exception('Nedostaju mrežne informacije. Sačekaj INFO poruku sa ESP32.');
    }
    final req = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    final done = Completer<String>();
    pending[req] = done;
    final obj = <String, dynamic>{'command':'set_options','req':req,...fields,
      'dhcp': info['dhcp'] == true, 'interval':seconds, 'sleepMode':sleep};
    final result = _publish('diplomski/$id/command', jsonEncode(obj), retain: true);
    if (!result) { pending.remove(req); throw Exception('Nisam uspeo da pošaljem komandu.'); }
    try {
      return await done.future.timeout(const Duration(seconds: 50), onTimeout: () =>
        'Nema potvrde sa ESP32. Nemoj pretpostaviti da je podešavanje sačuvano.');
    } finally { pending.remove(req); }
  }

  bool _publish(String topic, String raw, {bool retain = false}) {
    if (!connected) return false;
    final payload = MqttClientPayloadBuilder()..addString(raw);
    _mqtt!.publishMessage(topic, MqttQos.atLeastOnce, payload.payload!, retain: retain);
    return true;
  }

  Future<void> openWifiSettings() async => _native.invokeMethod<void>('openWifiSettings');

  Future<bool> checkPortal() async {
    try {
      final r = await http.get(Uri.parse('http://192.168.4.1/status'))
        .timeout(const Duration(seconds: 4));
      final json = jsonDecode(r.body) as Map<String, dynamic>;
      return r.statusCode == 200 && json.containsKey('state');
    } catch (_) { return false; }
  }

  Future<String> configureEsp32(String name, String ssid, String password) async {
    if (name.trim().isEmpty || name.trim().length > 80 || ssid.trim().isEmpty || ssid.trim().length > 32 ||
        password.length > 63 || (password.isNotEmpty && password.length < 8)) {
      throw Exception('Proveri naziv, SSID i lozinku (0 ili 8-63 znaka).');
    }
    final client = http.Client();
    try {
      // ESP32 prihvata application/x-www-form-urlencoded kao i HTML portal.
      final request = http.Request('POST', Uri.parse('http://192.168.4.1/save'));
      request.followRedirects = false;
      request.bodyFields = {'name':name.trim(), 'ssid':ssid.trim(), 'password':password};
      final response = await client.send(request).timeout(const Duration(seconds: 6));
      if (response.statusCode != 303) {
        final body = await response.stream.bytesToString();
        throw Exception('ESP32 je odbio podešavanja (${response.statusCode}): $body');
      }
      await response.stream.drain<void>();
      // Poll /status, dok AP ostaje aktivan tokom Wi-Fi testa.
      for (var i=0; i<23; i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        try {
          final status = await client.get(Uri.parse('http://192.168.4.1/status'))
            .timeout(const Duration(seconds: 2));
          final j = jsonDecode(status.body) as Map<String, dynamic>;
          if (j['state'] == 'success') return '${j['message'] ?? 'Wi-Fi povezan'}';
          if (j['state'] == 'failed') throw StateError('${j['message'] ?? 'Povezivanje nije uspelo'}');
        } on StateError { rethrow; }
        catch (_) { /* AP se tokom restarta može izgubiti. */ }
      }
      return 'Podešavanja su poslata. Proveri da li ESP32 uspešno prelazi na kućni Wi-Fi.';
    } finally { client.close(); }
  }

  Future<String> rePair(String name) async {
    final res = await http.post(Uri.parse('http://192.168.4.1/pair'), body: {'name':name})
      .timeout(const Duration(seconds: 6));
    if (res.statusCode != 200) throw Exception('Ponovno uparivanje nije uspelo (${res.statusCode}).');
    return 'ESP32 se restartuje i aktivira uparivanje tokom 5 minuta.';
  }
}
