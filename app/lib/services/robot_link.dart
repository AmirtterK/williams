import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';

import '../core/protocol.dart';

/// The Bluetooth link to the HC-05 on the tank.
///
/// Writes are queued one after another. Drive packets (`droppable`) are simply
/// skipped when the previous write has not finished, so a slow link never
/// builds up a backlog (= lag).
class RobotLink extends ChangeNotifier {
  BluetoothConnection? _conn;
  StreamSubscription<Uint8List>? _sub;
  Timer? _keepAlive;
  String _rx = '';
  Future<void> _tail = Future<void>.value();
  int _pending = 0;
  int _stalls = 0; // writes in a row that timed out

  String deviceName = '';
  String address = '';
  Telemetry telemetry = const Telemetry();
  DateTime? lastTelemetryAt;
  String? lastError;

  /// Last full 360 degree scan (with BEST merged in when it has arrived).
  ScanResult? scan;

  /// Turn calibration reported by the tank, tenths of ms per degree. Null until
  /// the tank has answered a `?` or a `C,n`.
  int? turnTenths;

  /// True from the moment we ask for a scan until its result arrives or the
  /// tank reports that it is no longer scanning.
  bool scanRequested = false;
  DateTime _scanAskedAt = DateTime.fromMillisecondsSinceEpoch(0);

  bool get connected => _conn?.isConnected ?? false;

  bool get telemetryFresh =>
      lastTelemetryAt != null &&
      DateTime.now().difference(lastTelemetryAt!) <
          const Duration(milliseconds: 1500);

  Future<void> connect(BluetoothDevice device) async {
    await disconnect();
    lastError = null;
    final conn = await BluetoothConnection.toAddress(device.address);
    _conn = conn;
    address = device.address;
    final name = device.name ?? '';
    deviceName = name.isEmpty ? device.address : name;
    telemetry = const Telemetry();
    lastTelemetryAt = null;
    scan = null;
    turnTenths = null;
    scanRequested = false;
    _rx = '';

    _sub = conn.input?.listen(
      _onData,
      onDone: _onClosed,
      onError: (Object _) => _onClosed(),
    );
    _keepAlive = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => send(Cmd.keepAlive, droppable: true),
    );
    // ask for the stored calibration so the settings screen can show it
    send(Cmd.askConfig);
    notifyListeners();
  }

  Future<void> disconnect() async {
    _keepAlive?.cancel();
    _keepAlive = null;
    final conn = _conn;
    _conn = null;
    await _sub?.cancel();
    _sub = null;
    if (conn != null) {
      try {
        // the tank stops by itself within 0.4 s, but be polite
        conn.output.add(Uint8List.fromList(utf8.encode(Cmd.stop)));
        await conn.output.allSent.timeout(const Duration(milliseconds: 300));
      } catch (_) {}
      try {
        await conn.close();
      } catch (_) {}
      conn.dispose();
    }
    scanRequested = false;
    notifyListeners();
  }

  void send(String line, {bool droppable = false}) {
    final c = _conn;
    if (c == null || !c.isConnected) return;
    if (droppable && _pending > 0) return;
    _pending++;
    _tail = _tail
        .then<void>((_) async {
          if (!identical(c, _conn)) return; // link was replaced or dropped meanwhile
          c.output.add(Uint8List.fromList(utf8.encode(line)));
          // a write that never finishes would block every later one (and make
          // all drive packets get dropped): give up on it after a moment
          await c.output.allSent.timeout(const Duration(milliseconds: 1200));
          _stalls = 0;
        })
        .catchError((Object e) {
          if (e is TimeoutException && ++_stalls >= 3) _dropStalledLink(c);
        })
        .whenComplete(() => _pending--);
  }

  /// Three writes in a row timed out: the Bluetooth link is stuck. Close it so
  /// the app shows the connect screen instead of silently not sending anything.
  void _dropStalledLink(BluetoothConnection c) {
    if (!identical(c, _conn)) return;
    _conn = null;
    _keepAlive?.cancel();
    _keepAlive = null;
    _sub?.cancel();
    _sub = null;
    _stalls = 0;
    scanRequested = false;
    lastError = 'Connection stalled';
    try {
      c.dispose();
    } catch (_) {}
    notifyListeners();
  }

  void sendDrive(int left, int right) =>
      send(Cmd.drive(left, right), droppable: true);

  /// Ask for a 360 degree scan. The tank ignores it while in auto mode.
  void requestScan() {
    scanRequested = true;
    _scanAskedAt = DateTime.now();
    send(Cmd.scan);
    notifyListeners();
  }

  void rotate(int degrees) => send(Cmd.rotate(degrees));

  /// Save a new turn calibration on the tank (tenths of ms per degree).
  void setTurnCalibration(int tenths) {
    final v = tenths.clamp(10, 400);
    turnTenths = v; // show it right away; the tank answers with CFG,<n>
    send(Cmd.turnCalibration(v));
    notifyListeners();
  }

  void _onData(Uint8List data) {
    _rx += utf8.decode(data, allowMalformed: true);
    int i;
    var changed = false;
    while ((i = _rx.indexOf('\n')) >= 0) {
      final line = _rx.substring(0, i);
      _rx = _rx.substring(i + 1);
      if (_onLine(line)) changed = true;
    }
    // a SCAN line is ~60 characters, so allow for that
    if (_rx.length > 300) _rx = '';
    if (changed) notifyListeners();
  }

  /// Returns true when something the UI shows has changed.
  bool _onLine(String raw) {
    final line = raw.trim();
    if (line.isEmpty) return false;

    switch (line[0]) {
      case 'T':
        final t = Telemetry.parse(line);
        if (t == null) return false;
        telemetry = t;
        lastTelemetryAt = DateTime.now();
        // the tank ignores W in auto mode: stop waiting if it never starts
        if (scanRequested &&
            !t.scanning &&
            DateTime.now().difference(_scanAskedAt) > const Duration(milliseconds: 1500)) {
          scanRequested = false;
        }
        return true;
      case 'S':
        final s = ScanResult.parse(line);
        if (s == null) return false;
        scan = s;
        scanRequested = false;
        return true;
      case 'B':
        final p = line.split(',');
        if (p.length != 3 || p[0] != 'BEST') return false;
        final a = int.tryParse(p[1]);
        final c = int.tryParse(p[2]);
        final s = scan;
        if (a == null || c == null || s == null) return false;
        scan = s.withBest(a, c);
        return true;
      case 'C':
        final p = line.split(',');
        if (p.length != 2 || p[0] != 'CFG') return false;
        final n = int.tryParse(p[1]);
        if (n == null) return false;
        turnTenths = n;
        return true;
    }
    return false;
  }

  void _onClosed() {
    if (_conn == null) return; // we closed it ourselves
    _keepAlive?.cancel();
    _keepAlive = null;
    _conn = null;
    scanRequested = false;
    lastError = 'Connection lost';
    notifyListeners();
  }

  @override
  void dispose() {
    _keepAlive?.cancel();
    _sub?.cancel();
    _conn?.dispose();
    super.dispose();
  }
}
