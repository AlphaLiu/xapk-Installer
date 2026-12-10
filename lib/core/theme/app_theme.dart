import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'ok_colors.dart';

ThemeData buildLightTheme() => _build(OkColors.light, Brightness.light);

ThemeData buildDarkTheme() => _build(OkColors.dark, Brightness.dark);

/// Keeps the system bars transparent and matches their icon contrast to the
/// active [OkColors] palette.
SystemUiOverlayStyle buildSystemOverlayStyle(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
    statusBarBrightness: dark ? Brightness.dark : Brightness.light,
    systemNavigationBarColor: context.ok.bg,
    systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
  );
}

ThemeData _build(OkColors c, Brightness b) {
  final scheme = ColorScheme.fromSeed(
    seedColor: c.accent,
    brightness: b,
    primary: c.ink,
    onPrimary: c.onInk,
    secondary: c.accent,
    onSecondary: const Color(0xFF1B1C22),
    surface: c.bg,
    onSurface: c.text,
    outline: c.line2,
  ).copyWith(
    surfaceContainerHighest: c.card,
    error: c.bad,
    onError: b == Brightness.dark ? const Color(0xFF2A1412) : Colors.white,
  );

  return ThemeData(
    useMaterial3: true,
    brightness: b,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    splashFactory: InkSparkle.splashFactory,
    extensions: <ThemeExtension<dynamic>>[c],
    textTheme: const TextTheme().apply(
      bodyColor: c.text,
      displayColor: c.text,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    iconTheme: IconThemeData(color: c.text2, size: 18),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.ink,
        foregroundColor: c.onInk,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        side: BorderSide(color: c.line2),
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.isDark ? c.card : const Color(0xFF2A2B31),
      contentTextStyle: TextStyle(
        color: c.isDark ? c.text : Colors.white,
        fontSize: 13,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
  );
}
