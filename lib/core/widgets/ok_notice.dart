import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';
import '../theme/typography.dart';
import 'ok_card.dart';
import 'ok_chip.dart';

/// Notice card: monospace code on top, then title and body, tinted by tone.
class OkNotice extends StatelessWidget {
  const OkNotice({
    super.key,
    required this.code,
    required this.title,
    this.body,
    this.tone = OkChipTone.danger,
  });

  final String code;
  final String title;
  final String? body;
  final OkChipTone tone;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final (Color bg, Color fg) = switch (tone) {
      OkChipTone.ok => (c.okSoft, c.okText),
      OkChipTone.warn => (c.accentSoft, c.accentText),
      OkChipTone.danger => (c.badSoft, c.badText),
      OkChipTone.neutral => (c.fill, c.text2),
    };
    return OkCard(
      color: bg,
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            code,
            style: TextStyle(
              fontSize: 11.5,
              letterSpacing: 0.2,
              color: fg,
              fontFamily: 'monospace',
              fontFamilyFallback: kMonoFallback,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.text),
          ),
          if (body != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                body!,
                style: TextStyle(fontSize: 12.5, height: 1.5, color: c.text2),
              ),
            ),
        ],
      ),
    );
  }
}
