import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'models.dart';

/// Lokalni desktop API. HTTP se sme koristiti iskljucivo na privatnom LAN-u.
/// Ne izlagati ovaj port internetu niti prosledjivati preko rutera.
class DesktopSyncApi {
  DesktopSyncApi({required this.host, required this.token});
  final String host;
  final String token;
  static const int port = 8765;

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri(scheme: 'http', host: host, port: port, path: '/api/v1/$path', queryParameters: query);

  Future<Map<String, dynamic>> _send(String method, String path,
      {Map<String, dynamic>? body, Map<String, String>? query}) async {
    final r = http.Request(method, _uri(path, query));
    r.headers['Authorization'] = 'Bearer $token';
    r.headers['Accept'] = 'application/json';
    if (body != null) {
      r.headers['Content-Type'] = 'application/json; charset=utf-8';
      r.body = jsonEncode(body);
    }
    final client = http.Client();
    try {
      final streamed = await client.send(r).timeout(const Duration(seconds: 9));
      final response = await http.Response.fromStream(streamed).timeout(const Duration(seconds: 12));
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) throw const FormatException('Pogrešan API odgovor.');
      final m = Map<String, dynamic>.from(decoded);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('Desktop API ${response.statusCode}: ${m['error'] ?? 'nepoznata greška'}');
      }
      return m;
    } on SocketException {
      throw Exception('Desktop API nije dostupan. Proveri IP, TCP 8765 i Windows Firewall.');
    } finally {
      client.close();
    }
  }

  Future<void> ping() async {
    await _send('GET', 'health');
  }

  Future<List<Map<String, dynamic>>> nodes() async {
    final m = await _send('GET', 'nodes');
    return (m['nodes'] as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> register(String id, String name, String hwid) async {
    await _send('POST', 'nodes', body: {'id': id, 'name': name, 'hwid': hwid});
  }

  Future<void> rename(String id, String name) async {
    await _send('PUT', 'nodes/${Uri.encodeComponent(id)}', body: {'name': name});
  }

  Future<void> remove(String id) async {
    await _send('DELETE', 'nodes/${Uri.encodeComponent(id)}');
  }

  Future<List<Reading>> history(String id, DateTime from, {int limit = 5000}) async {
    final m = await _send('GET', 'nodes/${Uri.encodeComponent(id)}/history', query: {
      'since_ms': '${from.millisecondsSinceEpoch}', 'limit': '$limit',
    });
    return (m['readings'] as List).map((e) => Reading.fromMap({
      'ts': (e as Map)['ts'], 'temp': e['temp'], 'hum': e['hum'],
    })).toList();
  }

  /// Ogranicen broj reprezentativnih tacaka iz CELOG izabranog perioda.
  Future<List<Reading>> trend(String id, DateTime since, {int maxPoints = 350}) async {
    final m = await _send('GET', 'nodes/${Uri.encodeComponent(id)}/trend', query: {
      'since_ms': '${since.millisecondsSinceEpoch}', 'max_points': '$maxPoints',
    });
    return (m['readings'] as List).map((item) {
      final e = item as Map;
      return Reading.fromMap({'ts': e['ts'], 'temp': e['temp'], 'hum': e['hum']});
    }).toList();
  }

  Future<DailyStats> dailyStats(String id) async {
    final m = await _send('GET', 'nodes/${Uri.encodeComponent(id)}/stats');
    return DailyStats.fromApi(m);
  }

}
