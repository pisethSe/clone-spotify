import 'package:material_ui/material_ui.dart';

abstract final class SidewaveColors {
  static const green = Color(0xff1ed760);
  static const canvas = Color(0xFF141215);
  static const panel = Color(0xFF242326);
  static const highlight = Color(0xFFD9BDFE);
  static const ink = Color(0xFF2A153E);
  static const text = Color(0xFFFDFBFE);
  static const muted = Color(0xFFBDBABD);
  static const line = Color(0xFF434145);
  static const gold = Color(0xFFF0DA8A);
}

ThemeData sidewaveTheme() {
  const colors = ColorScheme.dark(
    surface: SidewaveColors.canvas,
    onSurface: SidewaveColors.text,
    onSurfaceVariant: SidewaveColors.muted,
    surfaceContainer: SidewaveColors.panel,
    primary: SidewaveColors.highlight,
    onPrimary: SidewaveColors.ink,
    secondary: SidewaveColors.gold,
    onSecondary: SidewaveColors.ink,
    outline: SidewaveColors.line,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: "Inter",
    visualDensity: VisualDensity.standard,
    colorScheme: colors,
    scaffoldBackgroundColor: colors.surface,
    appBarTheme: AppBarTheme(
      backgroundColor: colors.surface,
      surfaceTintColor: Colors.transparent,
      foregroundColor: colors.onSurface,
      titleTextStyle: const TextStyle(
        fontFamily: 'Inter',
        color: SidewaveColors.text,
        fontSize: 22,
        fontWeight: FontWeight.w800,
        letterSpacing: -0.6,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: colors.surfaceContainer,
      hintStyle: const TextStyle(
        fontFamily: 'Inter',
        color: SidewaveColors.muted,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: SidewaveColors.line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: SidewaveColors.highlight, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    ),
    chipTheme: const ChipThemeData(
      secondarySelectedColor: SidewaveColors.highlight,
      backgroundColor: SidewaveColors.panel,
      side: BorderSide.none,
      shape: StadiumBorder(),
      checkmarkColor: SidewaveColors.ink,
      labelStyle: TextStyle(
        fontFamily: 'Inter',
        color: SidewaveColors.text,
        fontWeight: FontWeight.w500,
      ),
      secondaryLabelStyle: TextStyle(
        fontFamily: 'Inter',
        color: SidewaveColors.ink,
        fontWeight: FontWeight.w800,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          fontFamily: 'Inter',
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: -.25,
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : SidewaveColors.muted,
        ),
      ),
      elevation: 0,
      indicatorShape: const CircleBorder(),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => IconThemeData(
          size: 26,
          color: states.contains(WidgetState.selected)
              ? Colors.white
              : SidewaveColors.muted,
        ),
      ),
      backgroundColor: colors.surface,
      indicatorColor: const Color(0x00000000),
      height: 61,
    ),
  );
}
