import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Oink UI 的语言：平面表面 + 发丝线 + 墨色主操作，amber 只做强调。
/// 所有色值都来自 docs 的 tokens.css，组件只引用这里，不写字面量。
@immutable
class OkColors extends ThemeExtension<OkColors> {
  const OkColors({
    required this.bg,
    required this.card,
    required this.well,
    required this.fill,
    required this.fillHover,
    required this.text,
    required this.text2,
    required this.line,
    required this.line2,
    required this.hi,
    required this.ink,
    required this.onInk,
    required this.accent,
    required this.accentText,
    required this.accentSoft,
    required this.accentHover,
    required this.ok,
    required this.okSoft,
    required this.okText,
    required this.bad,
    required this.badSoft,
    required this.badText,
  });

  final Color bg;
  final Color card;
  final Color well;
  final Color fill;
  final Color fillHover;
  final Color text;
  final Color text2;
  final Color line;
  final Color line2;
  final Color hi;
  final Color ink;
  final Color onInk;
  final Color accent;
  final Color accentText;
  final Color accentSoft;
  final Color accentHover;
  final Color ok;
  final Color okSoft;
  final Color okText;
  final Color bad;
  final Color badSoft;
  final Color badText;

  static const light = OkColors(
    bg: Color(0xFFF6F6F8),
    card: Color(0xFFFFFFFF),
    well: Color(0xFFECECEF),
    fill: Color(0xFFECECEF),
    fillHover: Color(0xFFE3E3E7),
    text: Color(0xFF1B1C22),
    text2: Color(0xFF5F606A),
    line: Color(0x141B1C22),
    line2: Color(0x261B1C22),
    hi: Color(0xE6FFFFFF),
    ink: Color(0xFF1B1C22),
    onInk: Color(0xFFFFFFFF),
    accent: Color(0xFFFFBE3B),
    accentText: Color(0xFF7A4E05),
    accentSoft: Color(0xFFFFF3DA),
    accentHover: Color(0xFFE9A828),
    ok: Color(0xFF1F9D63),
    okSoft: Color(0xFFE4F4EC),
    okText: Color(0xFF146B45),
    bad: Color(0xFFC0392B),
    badSoft: Color(0xFFFCEBEA),
    badText: Color(0xFF9B2C20),
  );

  static const dark = OkColors(
    bg: Color(0xFF1B1A18),
    card: Color(0xFF232220),
    well: Color(0xFF181716),
    fill: Color(0xFF33322E),
    fillHover: Color(0xFF3B3A35),
    text: Color(0xFFF4F4F6),
    text2: Color(0xFFAEACA8),
    line: Color(0x12FFFFFF),
    line2: Color(0x26FFFFFF),
    hi: Color(0x0DFFFFFF),
    ink: Color(0xFFF4F4F6),
    onInk: Color(0xFF1B1A18),
    accent: Color(0xFFFFBE3B),
    accentText: Color(0xFFFFD98A),
    accentSoft: Color(0xFF3F3524),
    accentHover: Color(0xFFFFC954),
    ok: Color(0xFF4FD08A),
    okSoft: Color(0xFF20342A),
    okText: Color(0xFF8FE3B8),
    bad: Color(0xFFFF8A7A),
    badSoft: Color(0xFF382524),
    badText: Color(0xFFFFB4AA),
  );

  bool get isDark => bg.computeLuminance() < 0.3;

  @override
  OkColors copyWith() => this;

  @override
  OkColors lerp(ThemeExtension<OkColors>? other, double t) {
    if (other is! OkColors) return this;
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    return OkColors(
      bg: c(bg, other.bg),
      card: c(card, other.card),
      well: c(well, other.well),
      fill: c(fill, other.fill),
      fillHover: c(fillHover, other.fillHover),
      text: c(text, other.text),
      text2: c(text2, other.text2),
      line: c(line, other.line),
      line2: c(line2, other.line2),
      hi: c(hi, other.hi),
      ink: c(ink, other.ink),
      onInk: c(onInk, other.onInk),
      accent: c(accent, other.accent),
      accentText: c(accentText, other.accentText),
      accentSoft: c(accentSoft, other.accentSoft),
      accentHover: c(accentHover, other.accentHover),
      ok: c(ok, other.ok),
      okSoft: c(okSoft, other.okSoft),
      okText: c(okText, other.okText),
      bad: c(bad, other.bad),
      badSoft: c(badSoft, other.badSoft),
      badText: c(badText, other.badText),
    );
  }
}

extension OkThemeX on BuildContext {
  OkColors get ok => Theme.of(this).extension<OkColors>() ?? OkColors.light;
}

const List<String> kMonoFallback = <String>[
  'monospace',
  'Roboto Mono',
  'Menlo',
  'Consolas',
];

ThemeData buildLightTheme() => _build(OkColors.light, Brightness.light);
ThemeData buildDarkTheme() => _build(OkColors.dark, Brightness.dark);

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
      contentTextStyle: TextStyle(color: c.isDark ? c.text : Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      insetPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    ),
  );
}

/// 三档主题：跟随系统 / 浅色 / 深色，记住上次的选择。
class ThemeController extends ChangeNotifier {
  static const _key = 'ok_theme_mode';

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  String get label => switch (_mode) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };

  IconData get icon => switch (_mode) {
        ThemeMode.system => Icons.brightness_auto_outlined,
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
      };

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_key);
    _mode = ThemeMode.values.firstWhere(
      (m) => m.name == saved,
      orElse: () => ThemeMode.system,
    );
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, mode.name);
  }

  Future<void> cycle() => setMode(switch (_mode) {
        ThemeMode.system => ThemeMode.light,
        ThemeMode.light => ThemeMode.dark,
        ThemeMode.dark => ThemeMode.system,
      });
}
