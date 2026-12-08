import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'core/motion.dart';
import 'core/settings.dart';
import 'core/theme.dart';
import 'pages/connect_page.dart';
import 'pages/home_page.dart';
import 'services/drive_controller.dart';
import 'services/robot_link.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

  final settings = await AppSettings.load();
  final link = RobotLink();
  final drive = DriveController(link: link, settings: settings);
  runApp(TankApp(settings: settings, link: link, drive: drive));
  // ask after the first frame so a denied dialog never blocks start-up
  await _requestBluetoothPermissions();
}

Future<void> _requestBluetoothPermissions() async {
  for (final p in [
    Permission.bluetoothScan,
    Permission.bluetoothConnect,
    Permission.location,
  ]) {
    if (await p.isDenied) await p.request();
  }
}

class TankApp extends StatelessWidget {
  const TankApp({
    super.key,
    required this.settings,
    required this.link,
    required this.drive,
  });

  final AppSettings settings;
  final RobotLink link;
  final DriveController drive;

  @override
  Widget build(BuildContext context) {
    final theme = buildTankTheme();
    return ShadApp(
      debugShowCheckedModeBanner: false,
      title: 'Williams',
      theme: theme,
      darkTheme: theme,
      home: ListenableBuilder(
        listenable: link,
        builder: (context, _) => AnimatedSwitcher(
          duration: settings.reduceMotion ? Duration.zero : Motion.page,
          child: link.connected
              ? HomePage(
                  key: const ValueKey('home'),
                  link: link,
                  settings: settings,
                  drive: drive,
                )
              : ConnectPage(key: const ValueKey('connect'), link: link),
        ),
      ),
    );
  }
}
