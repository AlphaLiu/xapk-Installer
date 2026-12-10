import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

/// Compact page header: back affordance, title, optional subtitle and trailing action.
class OkTopBar extends StatelessWidget {
  const OkTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Back affordance, shown only when the page has no other way back.
  ///
  /// Screens whose footer already ends the flow (a "完成" button, a reset in
  /// the secondary action) pass null: a second escape doing the same thing
  /// reads as indecision rather than a shortcut.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: <Widget>[
          if (onBack != null) ...<Widget>[
            _RoundIcon(icon: Icons.arrow_back_ios_new_rounded, onTap: onBack),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                    color: c.text2,
                  ),
                ),
                ?_subtitleLine(subtitle, c),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

Widget? _subtitleLine(String? subtitle, OkColors c) {
  if (subtitle == null) return null;
  return Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Text(
      subtitle,
      style: TextStyle(fontSize: 11, color: c.text2.withValues(alpha: 0.75)),
    ),
  );
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: c.line2),
            color: c.card,
          ),
          child: Icon(icon, size: 16, color: c.text2),
        ),
      ),
    );
  }
}
