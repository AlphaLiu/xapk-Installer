import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

/// Page-level title with an optional supporting paragraph.
class OkTitle extends StatelessWidget {
  const OkTitle({super.key, required this.title, this.lede});

  final String title;
  final String? lede;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final compact = MediaQuery.sizeOf(context).height < 780;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          title,
          style: TextStyle(
            fontSize: compact ? 26 : 30,
            height: 1.15,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.8,
            color: c.text,
          ),
        ),
        if (lede != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              lede!,
              style: TextStyle(fontSize: 13.5, height: 1.45, color: c.text2),
            ),
          ),
      ],
    );
  }
}
