import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';
import '../theme/typography.dart';
import 'ok_section_head.dart';

/// Runtime log panel: inset well, monospace lines, bottom fade.
class OkLogPanel extends StatefulWidget {
  const OkLogPanel({
    super.key,
    required this.lines,
    this.maxHeight = 300,
    this.anchorBottom = false,
    this.onCopy,
    this.label = '运行日志',
    this.fill = false,
  });

  /// Rows of `(phase label, timestamp, message)`.
  final List<(String, String, String)> lines;
  final double maxHeight;
  final bool anchorBottom;
  final VoidCallback? onCopy;
  final String label;
  final bool fill;

  @override
  State<OkLogPanel> createState() => _OkLogPanelState();
}

class _OkLogPanelState extends State<OkLogPanel> {
  final ScrollController _scroll = ScrollController();

  @override
  void didUpdateWidget(covariant OkLogPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.anchorBottom && widget.lines.length != oldWidget.lines.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.jumpTo(_scroll.position.maxScrollExtent);
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final lines = widget.lines;
    final box = Container(
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Stack(
        children: <Widget>[
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: widget.maxHeight),
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (Rect rect) => LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: <Color>[
                  Colors.white.withValues(alpha: widget.anchorBottom ? 0.0 : 1.0),
                  Colors.white,
                  Colors.white,
                  Colors.white.withValues(alpha: 0.0),
                ],
                stops: const <double>[0.0, 0.16, 0.86, 1.0],
              ).createShader(rect),
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(12, 10, 34, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (int i = 0; i < lines.length; i++)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.2),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            SizedBox(
                              width: 60,
                              child: Text(
                                lines[i].$2,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: c.text2,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: kMonoFallback,
                                  fontFeatures: const <FontFeature>[
                                    FontFeature.tabularFigures()
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 62,
                              child: Text(
                                lines[i].$1,
                                maxLines: 1,
                                softWrap: false,
                                overflow: TextOverflow.clip,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: c.accentText,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: kMonoFallback,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                lines[i].$3,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  height: 1.55,
                                  color: i == lines.length - 1 ? c.text : c.text2,
                                  fontFamily: 'monospace',
                                  fontFamilyFallback: kMonoFallback,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (widget.onCopy != null)
            Positioned(
              right: 6,
              top: 6,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: widget.onCopy,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: Icon(Icons.copy_rounded, size: 13, color: c.text2),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
      children: <Widget>[
        OkSectionHead(title: widget.label, count: '${lines.length} 条'),
        if (widget.fill) Flexible(child: box) else box,
      ],
    );
  }
}
