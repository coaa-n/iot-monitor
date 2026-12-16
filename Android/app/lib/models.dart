import 'dart:convert';

class SensorNode {
  SensorNode({required this.id, required this.name, this.hwid = ''});

  final String id;
  String name;
  String hwid;
  String status = 'unknown';
  double? temp;
  double? hum;
  DateTime? lastSeen;
  DateTime? sleepStartedAt; // Lokalni trenutak kada je prijavljen ulazak u san.
  Map<String, dynamic> info = {};

  bool get online => lastSeen != null && DateTime.now().difference(lastSeen!).inSeconds < 90;
  String get liveStatus {
    final raw = status.toLowerCase();
    // LWT "offline" moze stici odmah posle "sleeping".
    // Zadrzi SLEEP samo tokom ocekivanog intervala + kratke tolerancije.
    final started = sleepStartedAt;
    if (started != null && (raw == 'sleeping' || raw == 'offline')) {
      final seconds = (num.tryParse('${info['interval'] ?? 5}') ?? 5).toInt().clamp(1, 86400).toInt();
      if (DateTime.now().difference(started) <= Duration(seconds: seconds + 45)) {
        return 'SLEEP';
      }
    }
    if (raw == 'offline' || raw == 'sleeping') return 'OFFLINE';
    if (raw == 'online' && online) return 'ONLINE';
    if (online) return 'ONLINE';
    return 'ČEKANJE';
  }

  Map<String, dynamic> serialize() => {'id': id, 'name': name, 'hwid': hwid};
  factory SensorNode.fromJson(Map<String, dynamic> m) => SensorNode(
    id: (m['id'] ?? '').toString(),
    name: (m['name'] ?? '').toString(),
    hwid: (m['hwid'] ?? '').toString(),
  );
}

class PairCandidate {
  PairCandidate({required this.id, required this.hwid, required this.name, required this.seen});
  final String id;
  final String hwid;
  final String name;
  final DateTime seen;
}

class Reading {
  Reading({required this.timestamp, required this.temp, required this.hum});
  final DateTime timestamp;
  final double temp;
  final double hum;
  String csv(String id) => '${timestamp.toUtc().toIso8601String()},$id,$temp,$hum';
  factory Reading.fromMap(Map<String, Object?> m) => Reading(
    timestamp: DateTime.fromMillisecondsSinceEpoch(m['ts'] as int),
    temp: (m['temp'] as num).toDouble(),
    hum: (m['hum'] as num).toDouble(),
  );
}

List<SensorNode> decodeNodes(String raw) {
  try {
    final list = jsonDecode(raw) as List;
    return list.map((e) => SensorNode.fromJson(Map<String, dynamic>.from(e as Map)))
      .where((n) => RegExp(r'^[a-zA-Z0-9_-]{1,32}$').hasMatch(n.id)).toList();
  } catch (_) { return []; }
}

/// Minimum i maksimum od lokalne ponoci do sada.
class DailyStats {
  const DailyStats({this.tempMin, this.tempMax, this.humMin, this.humMax,
    this.source = 'Lokalna istorija'});
  final double? tempMin, tempMax, humMin, humMax;
  final String source;

  bool get hasData => tempMin != null && tempMax != null && humMin != null && humMax != null;
  factory DailyStats.fromApi(Map<String, dynamic> j) => DailyStats(
    tempMin: (j['tmin'] as num?)?.toDouble(),
    tempMax: (j['tmax'] as num?)?.toDouble(),
    humMin: (j['hmin'] as num?)?.toDouble(),
    humMax: (j['hmax'] as num?)?.toDouble(),
    source: 'Desktop / MongoDB',
  );
}
