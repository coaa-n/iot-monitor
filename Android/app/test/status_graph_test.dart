import 'package:flutter_test/flutter_test.dart';
import 'package:iot_monitor_mobile/models.dart';

void main() {
  test('Deep Sleep: kasni LWT offline ne prepisuje SLEEP odmah', () {
    final node = SensorNode(id: 'node1', name: 'Soba');
    node.info = {'interval': 60, 'sleep': true};
    node.sleepStartedAt = DateTime.now();
    node.status = 'sleeping';
    expect(node.liveStatus, 'SLEEP');
    node.status = 'offline';
    expect(node.liveStatus, 'SLEEP');
    node.sleepStartedAt = DateTime.now().subtract(const Duration(minutes: 3));
    expect(node.liveStatus, 'OFFLINE');
  });
  test('Stvarni OFFLINE je odvojen od SLEEP i prikazuje se crveno u UI', () {
    final node = SensorNode(id: 'node1', name: 'Soba');
    node.status = 'offline';
    expect(node.liveStatus, 'OFFLINE');
  });
  test('Dnevna statistika iz desktop API', () {
    final stats = DailyStats.fromApi({'tmin': 19.2, 'tmax': 24.4,
      'hmin': 33.2, 'hmax': 55.6});
    expect(stats.hasData, true);
    expect(stats.tempMin, 19.2);
  });
}
