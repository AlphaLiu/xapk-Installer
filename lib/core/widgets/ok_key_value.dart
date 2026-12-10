import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';
import '../theme/typography.dart';
import 'ok_card.dart';

/// Row list of label/value pairs; values render right-aligned in tabular mono.
class OkKeyValue extends StatelessWidget {
  const OkKeyValue({super.key, required this.pairs});

  final List<(String, String)> pairs;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return OkCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          for (int i = 0; i < pairs.length; i++)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                border: i == 0 ? null : Border(top: BorderSide(color: c.line)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      pairs[i].$1,
                      style: TextStyle(fontSize: 12, color: c.text2),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      pairs[i].$2,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: c.text,
                        fontFamily: 'monospace',
                        fontFamilyFallback: kMonoFallback,
                        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
