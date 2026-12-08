import 'package:flutter/widgets.dart';
import 'package:flutter_bluetooth_serial/flutter_bluetooth_serial.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../services/robot_link.dart';
import '../widgets/buttons.dart';
import '../widgets/page_shell.dart';

/// Shown while the phone is not connected to the tank: pick the HC-05.
class ConnectPage extends StatefulWidget {
  const ConnectPage({super.key, required this.link});

  final RobotLink link;

  @override
  State<ConnectPage> createState() => _ConnectPageState();
}

class _ConnectPageState extends State<ConnectPage> {
  List<BluetoothDevice> _devices = const [];
  bool _loading = true;
  String? _connectingTo;
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.link.lastError;
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final bt = FlutterBluetoothSerial.instance;
      if (!(await bt.isEnabled ?? false)) await bt.requestEnable();
      final list = await bt.getBondedDevices();
      // HC-05 / HC-06 first, then alphabetical
      list.sort((a, b) {
        int rank(BluetoothDevice d) =>
            (d.name ?? '').toUpperCase().startsWith('HC') ? 0 : 1;
        final r = rank(a).compareTo(rank(b));
        return r != 0 ? r : (a.name ?? '').compareTo(b.name ?? '');
      });
      if (!mounted) return;
      setState(() {
        _devices = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not read paired devices. Is Bluetooth allowed for the app?';
      });
    }
  }

  Future<void> _connect(BluetoothDevice d) async {
    if (_connectingTo != null) return;
    setState(() {
      _connectingTo = d.address;
      _error = null;
    });
    try {
      await widget.link.connect(d);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'Could not connect. Is the tank switched on and in range?');
    }
    if (mounted) setState(() => _connectingTo = null);
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return PageShell(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Williams', style: context.titleStyle.copyWith(fontSize: 26)),
                const SizedBox(height: 4),
                Text(
                  'Pick the tank\'s Bluetooth module (HC-05) from your paired devices.',
                  style: context.mutedStyle,
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: _loading
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Text('Looking for paired devices…',
                              textAlign: TextAlign.center, style: context.mutedStyle),
                        )
                      : _devices.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 24),
                              child: Text(
                                'No paired devices. Pair the HC-05 in Bluetooth settings first (PIN 1234 or 0000).',
                                textAlign: TextAlign.center,
                                style: context.mutedStyle,
                              ),
                            )
                          : SingleChildScrollView(
                              child: Column(
                                children: [
                                  for (final d in _devices)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onTap: () => _connect(d),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 14),
                                          decoration: BoxDecoration(
                                            color: cs.card,
                                            border: Border.all(
                                              color: _connectingTo == d.address
                                                  ? cs.primary
                                                  : cs.border,
                                            ),
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(LucideIcons.bluetooth,
                                                  size: 18, color: cs.foreground),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      (d.name ?? '').isEmpty
                                                          ? d.address
                                                          : d.name!,
                                                      style: const TextStyle(
                                                        fontWeight: FontWeight.w600,
                                                        decoration: TextDecoration.none,
                                                      ),
                                                    ),
                                                    Text(d.address,
                                                        style: context.mutedStyle),
                                                  ],
                                                ),
                                              ),
                                              if (_connectingTo == d.address)
                                                Text('Connecting…',
                                                    style: context.mutedStyle),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 4),
                  Text(_error!, style: context.mutedStyle),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: PanelButton(
                          compact: true,
                          icon: LucideIcons.refreshCw,
                          label: 'Refresh',
                          onTap: _load,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: PanelButton(
                          compact: true,
                          icon: LucideIcons.settings,
                          label: 'Bluetooth settings',
                          onTap: () => FlutterBluetoothSerial.instance.openSettings(),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
