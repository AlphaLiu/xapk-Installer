import 'package:material_ui/material_ui.dart';

class Palette {
  static const bg = Color(0xFF0A0C0F);
  static const panel = Color(0xFF11151B);
  static const panelAlt = Color(0xFF161B22);
  static const line = Color(0xFF232B36);
  static const text = Color(0xFFE9EEF5);
  static const muted = Color(0xFF8C97A8);
  static const amber = Color(0xFFF5A524);
  static const amberSoft = Color(0xFF3A2E14);
  static const ok = Color(0xFF3DDC97);
  static const bad = Color(0xFFFF6B6B);
  static const skip = Color(0xFF6C7686);
}

const mono = TextStyle(fontFamily: 'monospace', fontSize: 11.5, height: 1.45);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: Palette.amber,
    brightness: Brightness.dark,
  ).copyWith(
    primary: Palette.amber,
    onPrimary: const Color(0xFF1A1204),
    secondary: Palette.amber,
    surface: Palette.panel,
    onSurface: Palette.text,
    error: Palette.bad,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.bg,
    splashFactory: InkSparkle.splashFactory,
  );

  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Palette.text,
      displayColor: Palette.text,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Palette.amber,
        foregroundColor: const Color(0xFF1A1204),
        disabledBackgroundColor: Palette.line,
        disabledForegroundColor: Palette.skip,
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Palette.text,
        side: const BorderSide(color: Palette.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Palette.amber),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: Palette.amber,
      linearTrackColor: Palette.line,
    ),
    checkboxTheme: CheckboxThemeData(
      side: const BorderSide(color: Palette.skip, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? Palette.amber : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(Color(0xFF1A1204)),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: Palette.panelAlt,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Palette.line),
      ),
      textStyle: const TextStyle(color: Palette.text, fontSize: 12),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Palette.panelAlt,
      contentTextStyle: const TextStyle(color: Palette.text),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dividerTheme: const DividerThemeData(color: Palette.line, thickness: 1, space: 1),
  );
}
