import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import '../core/motion.dart';
import '../core/protocol.dart';
import '../core/settings.dart';
import '../services/drive_controller.dart';
import '../widgets/buttons.dart';
import '../widgets/edge_swap.dart';
import '../widgets/page_shell.dart';
import 'page_model.dart';

/// Emotes tab: tap to play, long-press to pin an emote to the Drive screen.
class EmotesPageModel extends PageModel {
  EmotesPageModel({required this.drive, required this.settings});

  final DriveController drive;
  final AppSettings settings;

  /// 0 = pinned, 1 = classic, 2 = moods, 3 = fun
  int group = 1;

  static const _titles = ['Pinned', 'Classic', 'Moods', 'Fun'];
  static const _icons = [
    LucideIcons.star,
    LucideIcons.eye,
    LucideIcons.smile,
    LucideIcons.partyPopper,
  ];

  @override
  String get title => 'Emotes';

  @override
  IconData get icon => LucideIcons.smile;

  @override
  EdgeLayout layout(BuildContext context) => EdgeLayout(
        key: 'emotes',
        centerKey: 'emotes',
        leftWidth: 150,
        left: _left,
        center: _center,
      );

  Widget _left(BuildContext c) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
      child: Column(
        children: [
          for (var i = 0; i < _titles.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            Expanded(
              child: PanelButton(
                icon: _icons[i],
                label: _titles[i],
                selected: group == i,
                onTap: () {
                  group = i;
                  notifyListeners();
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<EmoteInfo> _items() {
    switch (group) {
      case 0:
        return [for (final i in settings.favorites) kEmotes[i]];
      case 1:
        return kEmotes.where((e) => e.group == EmoteGroup.classic).toList();
      case 2:
        return kEmotes.where((e) => e.group == EmoteGroup.mood).toList();
      default:
        return kEmotes.where((e) => e.group == EmoteGroup.fun).toList();
    }
  }

  Widget _center(BuildContext c) {
    final items = _items();
    final Widget body;
    if (items.isEmpty) {
      body = Center(
        child: Text(
          'Nothing pinned yet.\nLong-press any emote to pin it to the Drive screen.',
          textAlign: TextAlign.center,
          style: c.mutedStyle,
        ),
      );
    } else {
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(6, 8, 10, 8),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final e in items) _tile(c, e)],
        ),
      );
    }
    return AnimatedSwitcher(
      duration: settings.reduceMotion ? Duration.zero : Motion.quick,
      child: KeyedSubtree(key: ValueKey(group), child: body),
    );
  }

  Widget _tile(BuildContext c, EmoteInfo e) {
    final cs = c.cs;
    final pinned = settings.favorites.contains(e.index);
    return _EmoteTile(
      emote: e,
      pinned: pinned,
      fg: cs.foreground,
      border: cs.border,
      card: cs.card,
      onTap: () {
        if (settings.haptics) HapticFeedback.selectionClick();
        drive.playEmote(e.index);
      },
      onLongPress: () {
        if (settings.haptics) HapticFeedback.mediumImpact();
        settings.toggleFavorite(e.index);
      },
    );
  }
}

class _EmoteTile extends StatefulWidget {
  const _EmoteTile({
    required this.emote,
    required this.pinned,
    required this.fg,
    required this.border,
    required this.card,
    required this.onTap,
    required this.onLongPress,
  });

  final EmoteInfo emote;
  final bool pinned;
  final Color fg;
  final Color border;
  final Color card;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  State<_EmoteTile> createState() => _EmoteTileState();
}

class _EmoteTileState extends State<_EmoteTile> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final inv = _down;
    final fg = inv ? cs.primaryForeground : widget.fg;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      onLongPress: () {
        setState(() => _down = false);
        widget.onLongPress();
      },
      child: AnimatedContainer(
        duration: Motion.quick,
        width: 104,
        height: 76,
        decoration: BoxDecoration(
          color: inv ? cs.primary : widget.card,
          border: Border.all(color: inv ? cs.primary : widget.border),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(widget.emote.icon, size: 24, color: fg),
                  const SizedBox(height: 6),
                  Text(
                    widget.emote.label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: fg,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ),
            if (widget.pinned)
              Positioned(
                top: 6,
                right: 6,
                child: Icon(LucideIcons.pin, size: 12, color: fg),
              ),
          ],
        ),
      ),
    );
  }
}
