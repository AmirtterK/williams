import 'package:flutter/widgets.dart';

import '../core/protocol.dart';
import '../core/settings.dart';
import '../services/drive_controller.dart';
import '../services/robot_link.dart';
import '../widgets/edge_swap.dart';
import '../widgets/page_shell.dart';
import 'drive_page.dart';
import 'emotes_page.dart';
import 'page_model.dart';
import 'radar_page.dart';
import 'settings_page.dart';

/// Connected: top bar (status + tabs) and the current tab's controls.
/// Changing tab uses the same edge transition as changing mode.
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.link,
    required this.settings,
    required this.drive,
  });

  final RobotLink link;
  final AppSettings settings;
  final DriveController drive;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final List<PageModel> _pages;
  late final Listenable _merged;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    final drive = widget.drive;
    final link = widget.link;
    final settings = widget.settings;
    _pages = [
      DrivePageModel(drive: drive, link: link, settings: settings),
      EmotesPageModel(drive: drive, settings: settings),
      RadarPageModel(drive: drive, link: link, settings: settings),
      SettingsPageModel(
        drive: drive,
        link: link,
        settings: settings,
        onDisconnect: _disconnect,
      ),
    ];
    _merged = Listenable.merge([link, settings, ..._pages]);
  }

  @override
  void dispose() {
    for (final p in _pages) {
      p.dispose();
    }
    super.dispose();
  }

  void _disconnect() {
    widget.drive.releaseAll();
    widget.link.disconnect();
  }

  void _go(int i) {
    if (i == _i) return;
    widget.drive.releaseAll(); // nothing keeps driving or honking across tabs
    setState(() => _i = i);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _merged,
      builder: (context, _) {
        final page = _pages[_i];
        return PageShell(
          child: Column(
            children: [
              _TopBar(
                link: widget.link,
                pages: _pages,
                index: _i,
                onSelect: _go,
              ),
              Expanded(
                child: EdgeSwap(
                  layout: page.layout(context),
                  reduceMotion: widget.settings.reduceMotion,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.link,
    required this.pages,
    required this.index,
    required this.onSelect,
  });

  final RobotLink link;
  final List<PageModel> pages;
  final int index;
  final ValueChanged<int> onSelect;

  String _status() {
    final t = link.telemetry;
    if (!link.telemetryFresh) return 'waiting for tank…';
    final mode = switch (t.mode) {
      RobotMode.manual => 'MANUAL',
      RobotMode.auto => 'AUTO',
      RobotMode.rl => 'RL',
    };
    final d = t.noEcho ? 'clear' : '${t.distanceCm} cm';
    return '$mode  ·  $d${t.limiting ? '  ·  LIMIT ${t.limitPct}%' : ''}${t.governorOff ? '  ·  GOVERNOR OFF' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: cs.border)),
      ),
      child: Row(
        children: [
          // the status line shrinks (and gets an ellipsis) instead of overflowing
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  link.deviceName.isEmpty ? 'WILLIAMS' : link.deviceName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.6,
                    color: cs.foreground,
                    decoration: TextDecoration.none,
                  ),
                ),
                Text(
                  _status(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: context.mutedStyle.copyWith(fontSize: 11),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          for (var i = 0; i < pages.length; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            _Tab(
              icon: pages[i].icon,
              label: pages[i].title,
              selected: i == index,
              onTap: () => onSelect(i),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final fg = selected ? cs.primaryForeground : cs.mutedForeground;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? cs.primary : const Color(0x00000000),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: fg,
                decoration: TextDecoration.none,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
