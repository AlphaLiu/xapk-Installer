import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

/// Section heading with an optional trailing counter.
class OkSectionHead extends StatelessWidget {
  const OkSectionHead({super.key, required this.title, this.count});

  final String title;
  final String? count;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: <Widget>[
          Text(
            title,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: c.text),
          ),
          const Spacer(),
          if (count != null)
            Text(
              count!,
              style: TextStyle(
                fontSize: 11.5,
                color: c.text2,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    );
  }
}
