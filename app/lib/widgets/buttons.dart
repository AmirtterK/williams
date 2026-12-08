import 'package:flutter/widgets.dart';

import '../core/motion.dart';
import 'page_shell.dart';

/// The shared look of every big button: bordered card, inverts when pressed.
class ButtonFace extends StatelessWidget {
  const ButtonFace({
    super.key,
    required this.icon,
    required this.label,
    required this.inverted,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final bool inverted;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    final fg = inverted ? cs.primaryForeground : cs.foreground;
    final text = TextStyle(
      fontSize: compact ? 13 : 12,
      fontWeight: FontWeight.w600,
      letterSpacing: 0.3,
      color: fg,
      decoration: TextDecoration.none,
    );
    final Widget content = compact
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: fg),
              if (label.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(label, style: text, maxLines: 1),
              ],
            ],
          )
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 26, color: fg),
              const SizedBox(height: 6),
              Text(label, style: text, textAlign: TextAlign.center),
            ],
          );
    return AnimatedContainer(
      duration: Motion.quick,
      alignment: Alignment.center,
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 6, vertical: 6),
      decoration: BoxDecoration(
        color: inverted ? cs.primary : cs.card,
        border: Border.all(color: inverted ? cs.primary : cs.border),
        borderRadius: BorderRadius.circular(10),
      ),
      child: content,
    );
  }
}

/// Tap button. Fills the space it is given.
class PanelButton extends StatefulWidget {
  const PanelButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.enabled = true,
    this.compact = false,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool enabled;
  final bool compact;
  final bool selected;

  @override
  State<PanelButton> createState() => _PanelButtonState();
}

class _PanelButtonState extends State<PanelButton> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: widget.enabled ? 1 : 0.35,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.enabled ? (_) => _set(true) : null,
        onTapCancel: () => _set(false),
        onTapUp: widget.enabled
            ? (_) {
                _set(false);
                widget.onTap();
              }
            : null,
        child: ButtonFace(
          icon: widget.icon,
          label: widget.label,
          compact: widget.compact,
          inverted: _down || widget.selected,
        ),
      ),
    );
  }
}

/// Hold button: [onChanged] gets true on touch down and false on release.
/// Pointer events (not taps), so it reacts instantly and releases reliably.
class HoldButton extends StatefulWidget {
  const HoldButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onChanged,
    this.compact = false,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final ValueChanged<bool> onChanged;
  final bool compact;
  final bool enabled;

  @override
  State<HoldButton> createState() => _HoldButtonState();
}

class _HoldButtonState extends State<HoldButton> {
  bool _held = false;

  void _set(bool v) {
    if (_held == v) return;
    setState(() => _held = v);
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: widget.enabled ? 1 : 0.35,
      child: IgnorePointer(
        ignoring: !widget.enabled,
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (_) => _set(true),
          onPointerUp: (_) => _set(false),
          onPointerCancel: (_) => _set(false),
          child: ButtonFace(
            icon: widget.icon,
            label: widget.label,
            compact: widget.compact,
            inverted: _held,
          ),
        ),
      ),
    );
  }
}

/// Small segmented control (Manual | Auto | RL).
class Seg<T> extends StatelessWidget {
  const Seg({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<(T, String)> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = context.cs;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        border: Border.all(color: cs.border),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (v, label) in items)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(v),
              child: AnimatedContainer(
                duration: Motion.quick,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: v == value ? cs.primary : const Color(0x00000000),
                  borderRadius: BorderRadius.circular(7),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.none,
                    color: v == value ? cs.primaryForeground : cs.mutedForeground,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
