import 'package:flutter_test/flutter_test.dart';
import 'package:iot_monitor_mobile/models.dart';

void main() {
  test('registracije prihvataju samo bezbedne node ID-jeve', () {
    final nodes = decodeNodes('[{"id":"node1","name":"Soba","hwid":"123ABC"},{"id":"bad/topic","name":"Loš"}]');
    expect(nodes.length, 1);
    expect(nodes.first.name, 'Soba');
    expect(nodes.first.id, 'node1');
  });
  test('status nije ONLINE bez svežeg merenja', () {
    final n = SensorNode(id: 'node2', name: 'Senzor');
    n.status = 'online';
    expect(n.liveStatus, 'ČEKANJE');
  });
}
