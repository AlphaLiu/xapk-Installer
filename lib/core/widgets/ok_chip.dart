import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

enum OkChipTone { neutral, ok, warn, danger }

/// Inline status pill; [dot] prepends a tone-colored indicator.
class OkChip extends StatelessWidget {
  const OkChip({
    super.key,
    required this.label,
    this.tone = OkChipTone.neutral,
    this.dot = false,
  });

  final String label;
  final OkChipTone tone;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final (Color fg, Color bg) = switch (tone) {
      OkChipTone.ok => (c.okText, c.okSoft),
      OkChipTone.warn => (c.accentText, c.accentSoft),
      OkChipTone.danger => (c.badText, c.badSoft),
      OkChipTone.neutral => (c.text2, c.fill),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (dot) ...<Widget>[
            Container(
              width: 5,
              height: 5,
              decoration: BoxDecoration(
                color: switch (tone) {
                  OkChipTone.ok => c.ok,
                  OkChipTone.warn => c.accent,
                  OkChipTone.danger => c.bad,
                  OkChipTone.neutral => c.text2,
                },
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: fg),
          ),
        ],
      ),
    );
  }
}
