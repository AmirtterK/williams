import 'package:flutter/widgets.dart';

import '../core/motion.dart';

/// A snapshot of one screen: a left group, a centre and a right group.
///
/// [key] decides when the two side groups swap (they slide out to the screen
/// edges, then the new ones slide in). While [centerKey] stays the same the
/// centre is never animated and always shows live data.
class EdgeLayout {
  const EdgeLayout({
    required this.key,
    this.centerKey,
    this.left,
    this.center,
    this.right,
    this.leftWidth = 0,
    this.rightWidth = 0,
  });

  final Object key;
  final Object? centerKey;
  final WidgetBuilder? left;
  final WidgetBuilder? center;
  final WidgetBuilder? right;
  final double leftWidth;
  final double rightWidth;
}

/// Swaps whole control groups with a "high tech" edge transition:
///
///  out: the left group slides off the left edge, the right group off the
///       right edge, both fading to 0 (the right one starts a few ms later)
///  in:  the new groups slide in from the same edges and fade up
///
/// Touches are ignored while anything is moving, so a half-faded button can
/// never be pressed. All timings are in motion.dart.
class EdgeSwap extends StatefulWidget {
  const EdgeSwap({super.key, required this.layout, this.reduceMotion = false});

  final EdgeLayout layout;
  final bool reduceMotion;

  @override
  State<EdgeSwap> createState() => _EdgeSwapState();
}

class _EdgeSwapState extends State<EdgeSwap>
    with SingleTickerProviderStateMixin {
  // 1 = fully shown, 0 = gone
  late final AnimationController _c = AnimationController(vsync: this, value: 1);
  late EdgeLayout _shown = widget.layout;
  bool _busy = false;

  bool get _keysDiffer =>
      widget.layout.key != _shown.key ||
      widget.layout.centerKey != _shown.centerKey;

  Duration _d(Duration d) => widget.reduceMotion ? Duration.zero : d;

  @override
  void didUpdateWidget(EdgeSwap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_keysDiffer) {
      _run();
    } else {
      // same screen: keep the newest builders so live data stays live
      _shown = widget.layout;
    }
  }

  Future<void> _run() async {
    if (_busy) return;
    _busy = true;
    while (mounted && _keysDiffer) {
      await _c.animateTo(0, duration: _d(Motion.swapOut), curve: Motion.outCurve);
      if (!mounted) return;
      setState(() => _shown = widget.layout);
      await _c.animateTo(1, duration: _d(Motion.swapIn), curve: Motion.inCurve);
    }
    if (mounted && _c.value < 1) {
      await _c.animateTo(1, duration: _d(Motion.swapIn), curve: Motion.inCurve);
    }
    _busy = false;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  Widget _slide(double dir, double v, bool locked, Widget child) {
    return IgnorePointer(
      ignoring: locked,
      child: Opacity(
        opacity: v.clamp(0.0, 1.0).toDouble(),
        child: FractionalTranslation(
          translation: Offset(dir * (1 - v) * 1.4, 0),
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final centerLive = widget.layout.centerKey == _shown.centerKey;
    final centerB = centerLive ? widget.layout.center : _shown.center;
    return ClipRect(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = _c.value;
          final lv = const Interval(0, 1 - Motion.stagger).transform(v);
          final rv = const Interval(Motion.stagger, 1).transform(v);
          // Only block touches while the controls are mostly faded out, so a
          // half-visible button can't be hit but the new ones are usable sooner.
          final locked = v < 0.7;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_shown.left != null)
                SizedBox(
                  width: _shown.leftWidth,
                  child: _slide(-1, lv, locked, _shown.left!(context)),
                ),
              Expanded(
                child: centerB == null
                    ? const SizedBox.shrink()
                    : centerLive
                        ? centerB(context)
                        : Opacity(
                            opacity: v.clamp(0.0, 1.0).toDouble(),
                            child: IgnorePointer(
                              ignoring: locked,
                              child: centerB(context),
                            ),
                          ),
              ),
              if (_shown.right != null)
                SizedBox(
                  width: _shown.rightWidth,
                  child: _slide(1, rv, locked, _shown.right!(context)),
                ),
            ],
          );
        },
      ),
    );
  }
}
