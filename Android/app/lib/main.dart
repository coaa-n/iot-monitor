import 'dart:async';
import 'dart:math' as math;
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'iot_controller.dart';
import 'models.dart';

const bg = Color(0xFF0B1020);
const panel = Color(0xFF151D30);
const cyan = Color(0xFF65A9FF);
const green = Color(0xFF31D9A4);
const dim = Color(0xFFA2B4CA);
const red = Color(0xFFFF667B);
const amber = Color(0xFFFFD84D);

Color sensorStatusColor(String status) {
  switch (status) {
    case 'ONLINE': return green;
    case 'SLEEP': return amber;
    case 'OFFLINE': return red;
    default: return dim;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final model = IoTController.instance;
  await model.initialize();
  runApp(const IoTMonitorApp());
}

class IoTMonitorApp extends StatelessWidget {
  const IoTMonitorApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(
    title: 'IoT Monitor', debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(
      scaffoldBackgroundColor: bg,
      colorScheme: ColorScheme.fromSeed(seedColor: cyan, brightness: Brightness.dark),
      appBarTheme: const AppBarTheme(backgroundColor: bg),
      cardTheme: CardThemeData(color: panel, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder(), isDense: true),
    ),
    home: const MainShell(),
  );
}

void notice(BuildContext context, String message) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int selected = 0;
  @override Widget build(BuildContext context) {
    final model = IoTController.instance;
    return AnimatedBuilder(animation: model, builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('IoT Monitor'), actions: [
        Icon(model.connected ? Icons.wifi : Icons.wifi_off,
            color: model.connected ? green : Colors.orange),
        const SizedBox(width: 18),
      ]),
      body: IndexedStack(index: selected, children: const [SensorsScreen(), SetupScreen(), BrokerScreen()]),
      bottomNavigationBar: NavigationBar(selectedIndex: selected,
        onDestinationSelected: (index) => setState(() => selected = index),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), label: 'Senzori'),
          NavigationDestination(icon: Icon(Icons.add_circle_outline), label: 'Dodaj senzor'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), label: 'Veza'),
        ]),
    ));
  }
}

class SensorsScreen extends StatelessWidget {
  const SensorsScreen({super.key});
  @override Widget build(BuildContext context) {
    final model = IoTController.instance;
    return AnimatedBuilder(animation: model, builder: (context, _) => ListView(
      padding: const EdgeInsets.all(16), children: [
        Text(model.connectionStatus, style: TextStyle(color: model.connected ? green : dim)),
        const SizedBox(height: 16),
        if (model.registered.isEmpty) const Card(child: Padding(
          padding: EdgeInsets.all(24), child: Column(children: [
            Icon(Icons.sensors, size: 46, color: cyan), SizedBox(height: 12),
            Text('Još nema dodatih senzora', style: TextStyle(fontSize: 18)), SizedBox(height: 8),
            Text('Idi na „Dodaj senzor“, poveži ESP32 i prihvati uređaj nakon uparivanja.',
                 textAlign: TextAlign.center, style: TextStyle(color: dim)),
          ]))),
        ...model.registered.map((n) => Card(child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => SensorScreen(id: n.id))),
          title: Text(n.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          subtitle: Padding(padding: const EdgeInsets.only(top: 12), child: Text(
            '${n.temp?.toStringAsFixed(1) ?? '-'} °C     ${n.hum?.toStringAsFixed(1) ?? '-'} %\n${n.id} · ${n.liveStatus}',
            style: const TextStyle(height: 1.65))),
          trailing: Icon(Icons.circle, color: sensorStatusColor(n.liveStatus), size: 13),
        ))),
      ],
    ));
  }
}

class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});
  @override State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  final name = TextEditingController(text: 'Dnevna soba');
  final ssid = TextEditingController();
  final pass = TextEditingController();
  bool portal = false;
  bool sending = false;
  bool hidePassword = true;
  String result = '';

  @override void dispose() { name.dispose(); ssid.dispose(); pass.dispose(); super.dispose(); }

  Future<void> findPortal() async {
    setState(() => result = 'Proveravam ESP32 na 192.168.4.1...');
    final ok = await IoTController.instance.checkPortal();
    if (mounted) {
      setState(() {
        portal = ok;
        result = ok ? 'ESP32 pronađen. Unesi kućni Wi-Fi.'
            : 'Nije pronađen. Poveži telefon na IoTMonitor-Setup-XXXXXX (ne na kućni Wi-Fi).';
      });
    }
  }

  Future<void> sendWifi() async {
    setState(() => sending = true);
    try {
      final outcome = await IoTController.instance.configureEsp32(name.text, ssid.text, pass.text);
      pass.clear();
      if (mounted) setState(() { result = '$outcome\n\nSada vrati telefon na kućni Wi-Fi i pritisni „Pronađi desktop“. '; portal = false; });
    } catch (e) { if (mounted) notice(context, 'Greška: $e'); }
    finally { if (mounted) setState(() => sending = false); }
  }

  @override Widget build(BuildContext context) {
    final model = IoTController.instance;
    return AnimatedBuilder(animation: model, builder: (context, _) => ListView(
      padding: const EdgeInsets.all(16), children: [
        const Text('Dodavanje preko Wi-Fi-ja', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 14),
        const _Step(label: '1', message: 'Na ESP32 drži BOOT 5 sekundi, dok je uključen. LED signalizira setup.'),
        const _Step(label: '2', message: 'Poveži telefon na Wi-Fi „IoTMonitor-Setup-XXXXXX“. Telefon može prijaviti da nema interneta - ostani na toj mreži.'),
        ElevatedButton.icon(onPressed: () async {
          try { await model.openWifiSettings(); } catch (e) { if (context.mounted) notice(context, '$e'); }
        }, icon: const Icon(Icons.wifi), label: const Text('Otvori Wi-Fi podešavanja telefona')),
        const SizedBox(height: 8),
        OutlinedButton.icon(onPressed: findPortal, icon: const Icon(Icons.search), label: const Text('Proveri vezu sa ESP32')),
        const SizedBox(height: 18),
        const _Step(label: '3', message: 'Unesi kućnu Wi-Fi mrežu na koju će se ESP32 povezati (2.4 GHz).'),
        TextField(controller: name, maxLength: 40, decoration: const InputDecoration(labelText: 'Naziv senzora')),
        TextField(controller: ssid, maxLength: 32, decoration: const InputDecoration(labelText: 'Kućni Wi-Fi (SSID)')),
        TextField(controller: pass, obscureText: hidePassword, decoration: InputDecoration(
          labelText: 'Wi-Fi lozinka', suffixIcon: IconButton(icon: Icon(hidePassword ? Icons.visibility : Icons.visibility_off),
            onPressed: () => setState(() => hidePassword = !hidePassword)))),
        FilledButton.icon(onPressed: portal && !sending ? sendWifi : null,
          icon: const Icon(Icons.send), label: Text(sending ? 'Proveravam mrežu...' : 'Pošalji podešavanja ESP32')),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: portal ? () async {
          try { final msg = await model.rePair(name.text); if (context.mounted) notice(context, msg); }
          catch (e) { if (context.mounted) notice(context, '$e'); }
        } : null, icon: const Icon(Icons.sync),
          label: const Text('Ponovo upari - bez promene Wi-Fi-ja')),
        if (result.isNotEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 15),
          child: Text(result, style: const TextStyle(color: cyan, height: 1.45))),
        const Divider(height: 30),
        const _Step(label: '4', message: 'Vrati telefon na kućni Wi-Fi. Desktop IoT Monitor mora biti pokrenut na računaru na istoj mreži.'),
        FilledButton.tonalIcon(onPressed: () async {
          final ip = await model.discoverBroker();
          if (!context.mounted) return;
          notice(context, ip == null ? 'Desktop nije pronađen. U kartici Veza unesi IP računara ručno.' : 'Pronađen desktop: $ip');
        }, icon: const Icon(Icons.radar), label: const Text('Pronađi desktop i poveži MQTT')),
        const SizedBox(height: 14),
        const _Step(label: '5', message: 'Kada se pojavi ESP32 ispod, pritisni „Dodaj“. Uparivanje traje 5 minuta nakon Wi-Fi podešavanja.'),
        if (!model.connected) const Padding(padding: EdgeInsets.all(10),
          child: Text('Prvo se poveži na desktop MQTT broker.', style: TextStyle(color: Colors.orange))),
        if (model.pairing.isEmpty) const Padding(padding: EdgeInsets.all(10),
          child: Text('Još nema uređaja u režimu uparivanja.', style: TextStyle(color: dim))),
        ...model.pairing.map((p) => Card(child: ListTile(
          title: Text(p.name.isNotEmpty ? p.name : p.id),
          subtitle: Text('${p.id} · ID pločice ${p.hwid}'),
          trailing: FilledButton(onPressed: () async {
            try {
              await model.register(p, p.name.trim().isNotEmpty ? p.name : name.text);
              if (context.mounted) notice(context, 'Senzor ${p.id} je dodat.');
            } catch (e) { if (context.mounted) notice(context, '$e'); }
          }, child: const Text('Dodaj')),
        ))),
        const SizedBox(height: 24),
      ],
    ));
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.message});
  final String label, message;
  @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      CircleAvatar(radius: 13, backgroundColor: cyan, child: Text(label, style: const TextStyle(color: bg))),
      const SizedBox(width: 12), Expanded(child: Text(message, style: const TextStyle(height: 1.45))),
    ]));
}

class BrokerScreen extends StatefulWidget {
  const BrokerScreen({super.key});
  @override State<BrokerScreen> createState() => _BrokerScreenState();
}
class _BrokerScreenState extends State<BrokerScreen> {
  final ip = TextEditingController();
  final syncCode = TextEditingController();
  @override void initState() {
    super.initState();
    ip.text = IoTController.instance.brokerHost;
    final savedCode = IoTController.instance.syncToken;
    syncCode.text = savedCode.length == 5 ? savedCode : '';
  }
  @override void dispose() { ip.dispose(); syncCode.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final model = IoTController.instance;
    return AnimatedBuilder(animation: model, builder: (context, _) => ListView(padding: const EdgeInsets.all(18), children: [
      const Text('Povezivanje sa desktopom', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 14), Text(model.connectionStatus),
      const SizedBox(height: 18),
      FilledButton.tonalIcon(onPressed: () async {
        final found = await model.discoverBroker();
        if (found != null) ip.text = found;
        if (context.mounted) notice(context, found == null ? 'Nije pronađen broker preko UDP discovery-ja.' : 'Pronađen $found');
      }, icon: const Icon(Icons.radar), label: const Text('Automatski pronađi desktop')),
      const SizedBox(height: 20),
      TextField(controller: ip, keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'IP računara / MQTT brokera', hintText: '192.168.1.20')),
      const SizedBox(height: 12),
      FilledButton(onPressed: () async {
        try { await model.setBroker(ip.text.trim());
          if (context.mounted) notice(context, model.connectionStatus); }
        catch (e) { if (context.mounted) notice(context, '$e'); }
      }, child: const Text('Sačuvaj i poveži')),
      const SizedBox(height: 25),
      const Divider(),
      const Text('Zajednička lista i istorija', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 9),
      const Text('Na desktop aplikaciji klikni POVEŽI TELEFON, pa ovde unesi pristupni kod. Telefon i računar moraju biti na istoj mreži.',
        style: TextStyle(color: dim, height: 1.45)),
      const SizedBox(height: 14),
      TextField(controller: syncCode, obscureText: false, autocorrect: false, maxLength: 5,
        decoration: const InputDecoration(labelText: 'Pristupni kod sa desktopa')),
      const SizedBox(height: 10),
      FilledButton.icon(onPressed: () async {
        try {
          // Koristi istu IP adresu kao MQTT - promena IP-a zahteva Sačuvaj i poveži.
          await model.pairDesktop(syncCode.text);
          if (context.mounted) notice(context, 'Desktop i Android su povezani za sinhronizaciju.');
        } catch (e) { if (context.mounted) notice(context, '$e'); }
      }, icon: const Icon(Icons.link), label: const Text('Poveži sinhronizaciju')),
      const SizedBox(height: 8),
      OutlinedButton.icon(onPressed: model.syncEnabled ? () async {
        await model.syncFromDesktop();
        if (context.mounted) notice(context, model.syncStatus);
      } : null, icon: const Icon(Icons.sync), label: const Text('Sinhronizuj sada')),
      Padding(padding: const EdgeInsets.only(top: 6), child: Text(model.syncStatus,
        style: const TextStyle(color: dim, height: 1.4))),
      const SizedBox(height: 25),
      const Text('Lokalna mreža', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      const Text('Desktop IoT Monitor mora biti otvoren. MQTT koristi TCP 1884, a sinhronizacija TCP 8765 na lokalnoj mreži. Android i računar moraju biti na istom ruteru.\n\nOva prva APK verzija još ne koristi cloud: kada je računar ugašen, nema novih MQTT podataka.',
        style: TextStyle(color: dim, height: 1.5)),
      const SizedBox(height: 22),
      const Text('IoT Monitor · Android 0.2.1', style: TextStyle(color: dim)),
    ]));
  }
}

class SensorScreen extends StatefulWidget {
  const SensorScreen({super.key, required this.id});
  final String id;
  @override State<SensorScreen> createState() => _SensorScreenState();
}
class _SensorScreenState extends State<SensorScreen> {
  final intervals = [5, 15, 30, 60, 360, 720, 1440, 10080];
  final labels = ['5 min', '15 min', '30 min', '1 sat', '6 sati', '12 sati', '24 sata', '7 dana'];
  int periodIndex = 1; // 15 minuta je citljiv podrazumevani prikaz.
  List<Reading> readings = [];
  bool loading = true;
  String? historyError;
  DailyStats daily = const DailyStats();
  DateTime graphEnd = DateTime.now();
  DateTime? statsFetched;
  int _requestId = 0;
  Timer? timer;

  @override void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 12), (_) => refresh());
  }
  @override void dispose() { timer?.cancel(); super.dispose(); }

  Future<void> refresh() async {
    final requestId = ++_requestId;
    final now = DateTime.now();
    final interval = Duration(minutes: intervals[periodIndex]);
    try {
      final history = await IoTController.instance.readTrendHistory(widget.id, interval);
      DailyStats? stats;
      if (statsFetched == null || now.difference(statsFetched!) >= const Duration(seconds: 35)) {
        try { stats = await IoTController.instance.readDailyStats(widget.id); }
        catch (_) { /* Istorija i dalje treba da se vidi. */ }
      }
      if (!mounted || requestId != _requestId) return;
      setState(() {
        readings = history;
        graphEnd = now;
        loading = false;
        historyError = null;
        if (stats != null) { daily = stats; statsFetched = now; }
      });
    } catch (e) {
      if (!mounted || requestId != _requestId) return;
      setState(() { loading = false; historyError = 'Greška pri učitavanju istorije: $e'; });
    }
  }

  void selectPeriod(int index) {
    setState(() { periodIndex = index; loading = true; historyError = null; });
    refresh();
  }

  Future<void> exportCsv() async {
    final full = await IoTController.instance.readHistory(widget.id,
        Duration(minutes: intervals[periodIndex]), limit: 5000);
    final buffer = StringBuffer('timestamp_utc,node_id,temperature_c,humidity_percent\n');
    for (final item in full) { buffer.writeln(item.csv(widget.id)); }
    final directory = await getTemporaryDirectory();
    final file = File('${directory.path}/iot_${widget.id}_${DateTime.now().millisecondsSinceEpoch}.csv');
    await file.writeAsString(buffer.toString());
    await Share.shareXFiles([XFile(file.path)], text: 'IoT Monitor - istorija ${widget.id}');
  }

  Future<void> changeOptions(SensorNode node) async {
    final interval = TextEditingController(text: '${node.info['interval'] ?? 5}');
    bool sleep = node.info['sleep'] == true;
    await showDialog<void>(context: context, builder: (dialog) => StatefulBuilder(builder: (context, setDialog) => AlertDialog(
      title: const Text('Interval i Deep Sleep'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: interval, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Interval u sekundama')),
        SwitchListTile(title: const Text('Deep Sleep'), value: sleep, onChanged: (v) => setDialog(() => sleep = v)),
        const Text('ESP32 proverava podešavanja i javlja rezultat. Uređaj se može restartovati.', style: TextStyle(color: dim)),
      ]), actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Otkaži')),
        FilledButton(onPressed: () async {
          final seconds = int.tryParse(interval.text);
          if (seconds == null) { notice(context, 'Unesi broj sekundi.'); return; }
          Navigator.pop(dialog);
          try { final result = await IoTController.instance.changeMeasurementOptions(widget.id, seconds, sleep);
            if (mounted) notice(this.context, result); }
          catch (e) { if (mounted) notice(this.context, '$e'); }
        }, child: const Text('Primeni')),
      ],
    )));
    interval.dispose();
  }

  Future<void> rename(SensorNode node) async {
    final ctrl = TextEditingController(text: node.name);
    final result = await showDialog<String>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Naziv senzora'),
      content: TextField(controller: ctrl, maxLength: 40), actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Otkaži')),
        FilledButton(onPressed: () => Navigator.pop(dialog, ctrl.text), child: const Text('Sačuvaj')),
      ]));
    ctrl.dispose();
    if (result != null) {
      try { await IoTController.instance.rename(node.id, result); }
      catch (e) { if (mounted) notice(context, '$e'); }
    }
  }

  Future<void> remove(SensorNode node) async {
    final yes = await showDialog<bool>(context: context, builder: (dialog) => AlertDialog(
      title: const Text('Ukloniti senzor?'),
      content: const Text('Ako je uključena sinhronizacija, senzor se uklanja sa desktopa i telefona. Istorija ostaje sačuvana; ESP32 nije resetovan.'),
      actions: [TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Odustani')),
        FilledButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Ukloni'))],
    ));
    if (yes == true) {
      try {
        await IoTController.instance.remove(node.id);
        if (mounted) Navigator.pop(context);
      } catch (e) { if (mounted) notice(context, '$e'); }
    }
  }

  @override Widget build(BuildContext context) {
    final model = IoTController.instance;
    return AnimatedBuilder(animation: model, builder: (context, _) {
      final node = model.nodes[widget.id];
      if (node == null) return const Scaffold(body: Center(child: Text('Senzor je uklonjen.')));
      return Scaffold(appBar: AppBar(title: Text(node.name), actions: [
        PopupMenuButton<String>(onSelected: (value) {
          if (value == 'rename') rename(node);
          if (value == 'remove') remove(node);
        }, itemBuilder: (_) => const [
          PopupMenuItem(value: 'rename', child: Text('Promeni naziv')),
          PopupMenuItem(value: 'remove', child: Text('Ukloni iz aplikacije')),
        ]),
      ]), body: ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          Expanded(child: _ValueCard(icon: Icons.thermostat, title: 'Temperatura',
            number: node.temp?.toStringAsFixed(1) ?? '-', unit: '°C', color: green)),
          const SizedBox(width: 12),
          Expanded(child: _ValueCard(icon: Icons.water_drop, title: 'Vlažnost',
            number: node.hum?.toStringAsFixed(1) ?? '-', unit: '%', color: cyan)),
        ]),
        Card(child: ListTile(leading: Icon(Icons.circle, color: sensorStatusColor(node.liveStatus)),
          title: Text('Status: ${node.liveStatus}'), subtitle: Text('ESP32 ${node.id}  ·  ${node.info['ip'] ?? 'IP nepoznat'}'))),
        const SizedBox(height: 12),
        const Text('Dnevni minimum i maksimum', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 10),
        _DailyExtremes(stats: daily),
        const SizedBox(height: 7),
        Text('Izvor statistike: ${daily.source}', style: const TextStyle(color: dim, fontSize: 11)),
        const SizedBox(height: 22),
        const Text('Istorija merenja', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(key: ValueKey(periodIndex), initialValue: periodIndex,
          items: List.generate(labels.length, (i) => DropdownMenuItem(value: i, child: Text(labels[i]))),
          onChanged: (i) { if (i != null) selectPeriod(i); },
          decoration: const InputDecoration(labelText: 'Prikaži posljednjih')),
        const SizedBox(height: 6),
        Text('Izabrani period: ${labels[periodIndex]}',
          style: const TextStyle(color: dim, fontSize: 12)),
        if (historyError != null) Padding(padding: const EdgeInsets.only(top: 10),
          child: Text(historyError!, style: const TextStyle(color: red))),
        const SizedBox(height: 10),
        _HistoryChartCard(title: 'Temperatura', unit: '°C', color: green,
          readings: readings, temperature: true, period: Duration(minutes: intervals[periodIndex]),
          until: graphEnd, loading: loading),
        const SizedBox(height: 10),
        _HistoryChartCard(title: 'Vlažnost', unit: '%', color: cyan,
          readings: readings, temperature: false, period: Duration(minutes: intervals[periodIndex]),
          until: graphEnd, loading: loading),
        const SizedBox(height: 6),
        OutlinedButton.icon(onPressed: exportCsv, icon: const Icon(Icons.file_download_outlined),
          label: const Text('Izvezi CSV / podeli')),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(onPressed: () => changeOptions(node), icon: const Icon(Icons.tune),
          label: const Text('Interval merenja / Deep Sleep')),
        const SizedBox(height: 15),
        const Text('Informacije o uređaju', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _info('Node ID', node.id), _info('HW ID', node.hwid),
            ...['device','sensor','ssid','ip','interval','sleep','broker_active','gateway','subnet','dns']
              .map((k) => _info(k, '${node.info[k] ?? '-'}')),
          ]))),
      ]));
    });
  }

  Widget _info(String k, String v) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(children: [SizedBox(width: 110, child: Text(k, style: const TextStyle(color: dim))),
      Expanded(child: Text(v, overflow: TextOverflow.ellipsis))]));
}

class _ValueCard extends StatelessWidget {
  const _ValueCard({required this.icon, required this.title, required this.number,
    required this.unit, required this.color});
  final IconData icon;
  final String title, number, unit;
  final Color color;
  @override Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(18),
    child: Column(children: [Icon(icon, color: color, size: 27), const SizedBox(height: 7),
      Text(title, style: const TextStyle(color: dim)), const SizedBox(height: 12),
      FittedBox(child: Text('$number $unit', style: TextStyle(fontSize: 26, color: color, fontWeight: FontWeight.bold))),
    ])));
}


class _DailyExtremes extends StatefulWidget {
  const _DailyExtremes({required this.stats});
  final DailyStats stats;
  @override State<_DailyExtremes> createState() => _DailyExtremesState();
}

class _DailyExtremesState extends State<_DailyExtremes> with SingleTickerProviderStateMixin {
  late final AnimationController shimmer;
  @override void initState() {
    super.initState();
    shimmer = AnimationController(vsync: this, duration: const Duration(seconds: 7))..repeat(reverse: true);
  }
  @override void dispose() { shimmer.dispose(); super.dispose(); }
  @override Widget build(BuildContext context) {
    final s = widget.stats;
    return AnimatedBuilder(animation: shimmer, builder: (_, __) => Column(children: [
      Row(children: [
        Expanded(child: _gradientValue('TEMP · MIN', s.tempMin, '°C',
            const Color(0xFF4A9DFF), const Color(0xFF2DED91))),
        const SizedBox(width: 10),
        Expanded(child: _gradientValue('TEMP · MAX', s.tempMax, '°C',
            const Color(0xFFFF667B), const Color(0xFF2DED91))),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        Expanded(child: _gradientValue('VLAGA · MIN', s.humMin, '%',
            const Color(0xFF4A9DFF), const Color(0xFFFFD84D))),
        const SizedBox(width: 10),
        Expanded(child: _gradientValue('VLAGA · MAX', s.humMax, '%',
            const Color(0xFFFF667B), const Color(0xFFFFD84D))),
      ]),
    ]));
  }

  Widget _gradientValue(String label, double? value, String unit, Color a, Color b) {
    final t = shimmer.value;
    return Container(
      height: 91,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          begin: Alignment(-1.0 + t * 1.25, -0.75),
          end: Alignment(1.0 + t * 1.25, 0.75),
          colors: [a, b])),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(color: Color(0xFF0B1020),
          fontWeight: FontWeight.bold, fontSize: 11)),
        const Spacer(),
        FittedBox(fit: BoxFit.scaleDown, child: Text(
          value == null ? '-' : '${value.toStringAsFixed(1)} $unit',
          style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Color(0xFF0B1020)))),
      ]),
    );
  }
}

class _HistoryChartCard extends StatelessWidget {
  const _HistoryChartCard({required this.title, required this.unit, required this.color,
    required this.readings, required this.temperature, required this.period,
    required this.until, required this.loading});
  final String title, unit;
  final Color color;
  final List<Reading> readings;
  final bool temperature, loading;
  final Duration period;
  final DateTime until;

  @override Widget build(BuildContext context) => Card(child: Padding(
    padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Text('$title ($unit)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: color)),
        Text('${readings.length} tačaka', style: const TextStyle(color: dim, fontSize: 11)),
      ]),
      const SizedBox(height: 10),
      SizedBox(height: 260, child: loading
        ? const Center(child: CircularProgressIndicator())
        : TrendChart(readings: readings, temperature: temperature, period: period, until: until)),
    ])));
}

class TrendChart extends StatelessWidget {
  const TrendChart({super.key, required this.readings, required this.temperature,
    required this.period, required this.until});
  final List<Reading> readings;
  final bool temperature;
  final Duration period;
  final DateTime until;
  @override Widget build(BuildContext context) => CustomPaint(
    painter: _TrendPainter(readings, temperature, period, until),
    child: const SizedBox.expand(),
  );
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter(this.readings, this.temperature, this.period, this.until);
  final List<Reading> readings;
  final bool temperature;
  final Duration period;
  final DateTime until;

  String _pad(int n) => n.toString().padLeft(2, '0');
  String _timeLabel(DateTime time) {
    final d = time.toLocal();
    if (period.inHours > 24) return '${_pad(d.day)}.${_pad(d.month)}';
    return '${_pad(d.hour)}:${_pad(d.minute)}';
  }

  void _text(Canvas canvas, String value, Offset where,
      {double size = 10, Color color = dim, TextAlign align = TextAlign.center}) {
    final tp = TextPainter(
      text: TextSpan(text: value, style: TextStyle(fontSize: size, color: color)),
      textAlign: align, textDirection: TextDirection.ltr, maxLines: 1,
    )..layout();
    tp.paint(canvas, Offset(where.dx - (align == TextAlign.center ? tp.width / 2 :
      align == TextAlign.right ? tp.width : 0), where.dy));
  }

  @override void paint(Canvas canvas, Size size) {
    final left = 54.0, right = size.width - 12.0;
    final top = 12.0, bottom = size.height - 38.0;
    if (right <= left || bottom <= top) return;
    final plot = Rect.fromLTRB(left, top, right, bottom);
    final end = until.millisecondsSinceEpoch;
    final start = end - period.inMilliseconds;
    final span = math.max(1, end - start);
    final samples = readings.where((r) => r.timestamp.millisecondsSinceEpoch >= start &&
      r.timestamp.millisecondsSinceEpoch <= end).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    final values = samples.map((r) => temperature ? r.temp : r.hum)
      .where((v) => v.isFinite).toList();

    double yMin, yMax;
    if (values.isEmpty) {
      yMin = temperature ? 15 : 0;
      yMax = temperature ? 35 : 100;
    } else {
      final low = values.reduce(math.min);
      final high = values.reduce(math.max);
      final padding = math.max(temperature ? .7 : 2.0, (high - low) * .18);
      yMin = low - padding;
      yMax = high + padding;
      if (!temperature) { yMin = math.max(0, yMin); yMax = math.min(100, yMax); }
      if (yMax <= yMin) { yMin -= 1; yMax += 1; }
    }

    final gridPaint = Paint()..color = const Color(0xFF354259)..strokeWidth = .8;
    for (var i = 0; i <= 4; i++) {
      final y = top + plot.height * i / 4;
      canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
      final value = yMax - (yMax - yMin) * i / 4;
      _text(canvas, temperature ? value.toStringAsFixed(1) : '${value.toStringAsFixed(0)}%',
        Offset(left - 8, y - 7), align: TextAlign.right);
    }
    for (var i = 0; i <= 4; i++) {
      final x = left + plot.width * i / 4;
      canvas.drawLine(Offset(x, top), Offset(x, bottom), gridPaint);
      final time = DateTime.fromMillisecondsSinceEpoch(start + (span * i / 4).round());
      _text(canvas, _timeLabel(time), Offset(x, bottom + 9), size: 9);
    }
    if (samples.isEmpty) {
      _text(canvas, 'Nema mjerenja u izabranom periodu',
        Offset(plot.center.dx, plot.center.dy - 8), size: 12);
      return;
    }
    final line = Paint()..color = (temperature ? green : cyan)
      ..strokeWidth = 2.4..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round;
    final path = Path();
    final coords = <Offset>[];
    for (final sample in samples) {
      final value = temperature ? sample.temp : sample.hum;
      if (!value.isFinite) continue;
      final x = left + plot.width *
          (sample.timestamp.millisecondsSinceEpoch - start) / span;
      final y = bottom - plot.height * (value - yMin) / (yMax - yMin);
      final point = Offset(x.clamp(left, right).toDouble(), y.clamp(top, bottom).toDouble());
      if (coords.isEmpty) { path.moveTo(point.dx, point.dy); }
      else { path.lineTo(point.dx, point.dy); }
      coords.add(point);
    }
    canvas.save();
    canvas.clipRect(plot.inflate(2));
    if (coords.length >= 2) canvas.drawPath(path, line);
    if (coords.length <= 24) {
      final dot = Paint()..color = (temperature ? green : cyan);
      for (final p in coords) {
        canvas.drawCircle(p, 3.3, dot);
      }
    }
    canvas.restore();
  }

  @override bool shouldRepaint(covariant _TrendPainter oldDelegate) =>
      !identical(oldDelegate.readings, readings) ||
      oldDelegate.temperature != temperature ||
      oldDelegate.period != period || oldDelegate.until != until;
}
