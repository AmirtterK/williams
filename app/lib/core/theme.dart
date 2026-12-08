import 'package:flutter/widgets.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

/// Strict black & white shadcn theme (zinc scale, pure black background).
ShadThemeData buildTankTheme() {
  return ShadThemeData(
    brightness: Brightness.dark,
    radius: BorderRadius.circular(10),
    colorScheme: const ShadZincColorScheme.dark(
      background: Color(0xFF000000),
      foreground: Color(0xFFFAFAFA),
      card: Color(0xFF0A0A0A),
      cardForeground: Color(0xFFFAFAFA),
      popover: Color(0xFF0A0A0A),
      popoverForeground: Color(0xFFFAFAFA),
      primary: Color(0xFFFAFAFA),
      primaryForeground: Color(0xFF0A0A0A),
      secondary: Color(0xFF171717),
      secondaryForeground: Color(0xFFFAFAFA),
      muted: Color(0xFF171717),
      mutedForeground: Color(0xFFA3A3A3),
      accent: Color(0xFF262626),
      accentForeground: Color(0xFFFAFAFA),
      destructive: Color(0xFFE5E5E5),
      destructiveForeground: Color(0xFF0A0A0A),
      border: Color(0xFF262626),
      input: Color(0xFF262626),
      ring: Color(0xFFD4D4D4),
      selection: Color(0x40FFFFFF),
    ),
  );
}
