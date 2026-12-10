import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';
import '../theme/typography.dart';
import 'ok_card.dart';

/// Progress block: large percentage, thin track, current step and timing.
class OkProgress extends StatelessWidget {
  const OkProgress({
    super.key,
    required this.percent,
    required this.label,
    this.detail,
    this.eta,
  });

  /// Progress in the `0..1` range.
  final double percent;
  final String label;
  final String? detail;
  final String? eta;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final pct = (percent.clamp(0.0, 1.0) * 100).floor();
    return OkCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: '$pct',
                  style: TextStyle(
                    fontSize: 38,
                    height: 1.0,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kMonoFallback,
                    fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
                  ),
                ),
                TextSpan(
                  text: '%',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                    color: c.text2,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: Container(
              height: 6,
              color: c.well,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: percent.clamp(0.0, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: c.accent,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: c.text,
              fontFamily: 'monospace',
              fontFamilyFallback: kMonoFallback,
            ),
          ),
          if (detail != null || eta != null)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Row(
                children: <Widget>[
                  if (detail != null)
                    // Detail and eta are free-form labels; let the detail give
                    // way so a long pair never overflows a narrow card.
                    Expanded(
                      child: Text(
                        detail!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: c.text2,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  if (eta != null)
                    Text(eta!, style: TextStyle(fontSize: 11.5, color: c.text2)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
