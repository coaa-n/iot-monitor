import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'models.dart';

class HistoryStore {
  Database? _db;

  Future<void> open() async {
    final path = p.join(await getDatabasesPath(), 'iot_monitor_android_v1.db');
    _db = await openDatabase(path, version: 1, onCreate: (db, version) async {
      await db.execute('CREATE TABLE samples (id INTEGER PRIMARY KEY AUTOINCREMENT, node_id TEXT NOT NULL, ts INTEGER NOT NULL, temp REAL NOT NULL, hum REAL NOT NULL)');
      await db.execute('CREATE INDEX samples_node_ts ON samples(node_id, ts)');
    });
  }

  Future<void> add(String id, double temp, double hum) async {
    await _db!.insert('samples', {'node_id': id, 'ts': DateTime.now().millisecondsSinceEpoch,
      'temp': temp, 'hum': hum});
  }

  Future<List<Reading>> read(String id, Duration period, {int limit = 2000}) async {
    final since = DateTime.now().subtract(period).millisecondsSinceEpoch;
    final records = await _db!.query('samples', where: 'node_id = ? AND ts >= ?',
      whereArgs: [id, since], orderBy: 'ts DESC', limit: limit);
    return records.reversed.map(Reading.fromMap).toList();
  }

  /// Grupisani uzorci kroz ceo trazeni period; izbegavamo 5.000 najnovijih
  /// uzoraka koji bi na grafikonu za 7 dana izgledali kao jedan zbiti deo.
  Future<List<Reading>> trend(String id, Duration period, {int maxPoints = 350}) async {
    final until = DateTime.now().millisecondsSinceEpoch;
    final since = until - period.inMilliseconds;
    final bucket = (period.inMilliseconds / maxPoints).ceil().clamp(1000, 86400000);
    final records = await _db!.rawQuery('''
      SELECT MIN(ts) AS ts, AVG(temp) AS temp, AVG(hum) AS hum
      FROM samples WHERE node_id = ? AND ts >= ? AND ts <= ?
      GROUP BY CAST((ts - ?) / ? AS INTEGER)
      ORDER BY ts ASC
    ''', [id, since, until, since, bucket]);
    return records.map(Reading.fromMap).toList();
  }

  Future<DailyStats> dailyStats(String id) async {
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final rows = await _db!.rawQuery('''
      SELECT MIN(temp) AS tmin, MAX(temp) AS tmax,
             MIN(hum) AS hmin, MAX(hum) AS hmax
      FROM samples WHERE node_id = ? AND ts >= ?
    ''', [id, midnight]);
    if (rows.isEmpty) return const DailyStats();
    final m = rows.first;
    return DailyStats(tempMin: (m['tmin'] as num?)?.toDouble(),
      tempMax: (m['tmax'] as num?)?.toDouble(),
      humMin: (m['hmin'] as num?)?.toDouble(),
      humMax: (m['hmax'] as num?)?.toDouble());
  }

}
