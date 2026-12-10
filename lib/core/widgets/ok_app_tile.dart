import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';
import '../theme/typography.dart';
import 'ok_card.dart';

/// App identity tile: rounded icon, display name, package id, optional chip.
class OkAppTile extends StatelessWidget {
  const OkAppTile({
    super.key,
    required this.name,
    required this.packageName,
    this.iconBytes,
    this.chip,
  });

  final String name;
  final String packageName;
  final Uint8List? iconBytes;
  final Widget? chip;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final compact = MediaQuery.sizeOf(context).height < 780;
    final side = compact ? 42.0 : 46.0;
    return OkCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: <Widget>[
          Container(
            width: side,
            height: side,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.line),
            ),
            child: iconBytes == null
                ? Center(
                    child: Icon(
                      Icons.android_rounded,
                      size: 22,
                      color: c.accentText,
                    ),
                  )
                : Image.memory(iconBytes!, fit: BoxFit.cover, gaplessPlayback: true),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.2,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  packageName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: c.text2,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kMonoFallback,
                  ),
                ),
              ],
            ),
          ),
          if (chip != null) ...<Widget>[const SizedBox(width: 8), chip!],
        ],
      ),
    );
  }
}
