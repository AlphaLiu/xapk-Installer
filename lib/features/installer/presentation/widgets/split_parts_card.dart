import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/ok_colors.dart';
import '../../../../core/theme/typography.dart';
import '../../../../core/utils/byte_format.dart';
import '../../../../core/widgets/ok_section_head.dart';
import '../../domain/entities/inspection_entity.dart';

/// Scrollable list of the split APKs that make up the install set.
class SplitPartsCard extends StatelessWidget {
  const SplitPartsCard({super.key, required this.inspection});

  final Inspection inspection;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final splits = List<SplitPart>.of(inspection.splits);
    splits.sort(
      (a, b) => a.kind == SplitPartKind.base
          ? -1
          : (b.kind == SplitPartKind.base ? 1 : a.kind.index - b.kind.index),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        OkSectionHead(title: '安装内容', count: '${splits.length} 个安装包'),
        Container(
          decoration: BoxDecoration(
            color: c.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.line),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 148),
            child: SingleChildScrollView(
              child: Column(
                children: <Widget>[
                  for (int i = 0; i < splits.length; i++)
                    _SplitRow(
                      part: splits[i],
                      showDivider: i != 0,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SplitRow extends StatelessWidget {
  const _SplitRow({required this.part, required this.showDivider});

  final SplitPart part;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final (String tag, Color color) = switch (part.kind) {
      SplitPartKind.base => ('BASE', c.accentText),
      SplitPartKind.abi => ('ABI', c.okText),
      SplitPartKind.density => ('DPI', c.text2),
      SplitPartKind.locale => ('LANG', c.text2),
      SplitPartKind.feature => ('FEAT', c.text2),
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: showDivider
          ? BoxDecoration(border: Border(top: BorderSide(color: c.line)))
          : null,
      child: Row(
        children: <Widget>[
          Container(
            width: 42,
            height: 19,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.fill,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              tag,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: color,
                fontFamily: 'monospace',
                fontFamilyFallback: kMonoFallback,
              ),
            ),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              part.shortName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: c.text,
                fontFamily: 'monospace',
                fontFamilyFallback: kMonoFallback,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatBytes(part.bytes),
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
