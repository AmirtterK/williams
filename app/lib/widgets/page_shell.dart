import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Black page with the right default text style and safe-area padding.
/// (The app has no Material Scaffold on purpose: everything is shadcn.)
class PageShell extends StatelessWidget {
  const PageShell({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = ShadTheme.of(context);
    return ColoredBox(
      color: theme.colorScheme.background,
      child: DefaultTextStyle(
        style: theme.textTheme.p.copyWith(
          color: theme.colorScheme.foreground,
          decoration: TextDecoration.none,
        ),
        child: SafeArea(child: child),
      ),
    );
  }
}

/// Small helpers so every screen uses the same text looks.
extension TankText on BuildContext {
  ShadColorScheme get cs => ShadTheme.of(this).colorScheme;

  TextStyle get mutedStyle => ShadTheme.of(this).textTheme.muted.copyWith(
        color: cs.mutedForeground,
        decoration: TextDecoration.none,
      );

  TextStyle get titleStyle => ShadTheme.of(this).textTheme.large.copyWith(
        color: cs.foreground,
        decoration: TextDecoration.none,
      );
}
