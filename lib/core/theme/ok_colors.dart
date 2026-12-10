import 'package:material_ui/material_ui.dart';

/// Oink design tokens: flat surfaces, hairline borders, ink primary actions,
/// amber used only for emphasis. Values mirror the design source; widgets read
/// colors from here instead of hard-coding literals.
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

  static const OkColors light = OkColors(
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

  static const OkColors dark = OkColors(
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
