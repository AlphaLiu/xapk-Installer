import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

/// Screen scaffold: scrolling sections plus actions anchored in the thumb zone.
class OkScreen extends StatelessWidget {
  const OkScreen(
    this.sections, {
    super.key,
    this.actions,
    this.footnote,
    this.scrollable = true,
    this.pinActions = true,
  });

  final List<Widget> sections;
  final List<Widget>? actions;
  final String? footnote;

  /// Whether the sections scroll. Flexible sections (`Expanded`/`Flexible`)
  /// need a bounded column, so they are only legal when this is false.
  final bool scrollable;
  final bool pinActions;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final compact = MediaQuery.sizeOf(context).height < 780;
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // Sections stay direct Column children: wrapping them in Padding would
        // turn a section that is Expanded/Flexible into invalid parent data.
        for (int i = 0; i < sections.length; i++) ...<Widget>[
          if (i > 0) const SizedBox(height: 14),
          sections[i],
        ],
      ],
    );

    final actionsBlock = actions == null
        ? null
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < actions!.length; i++)
                Padding(
                  padding: EdgeInsets.only(top: i == 0 ? 0 : 8),
                  child: actions![i],
                ),
              if (footnote != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    footnote!,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11.5, height: 1.4, color: c.text2),
                  ),
                ),
            ],
          );

    Widget scrollArea(Widget child) => scrollable
        ? SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: child,
          )
        : Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
            child: child,
          );

    if (!pinActions) {
      return Column(
        children: <Widget>[
          Expanded(
            child: scrollArea(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  body,
                  if (actionsBlock != null) ...<Widget>[
                    const SizedBox(height: 20),
                    actionsBlock,
                    SizedBox(height: compact ? 8 : 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: <Widget>[
        Expanded(child: scrollArea(body)),
        if (actionsBlock != null)
          Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, compact ? 8 : 12),
            child: actionsBlock,
          ),
      ],
    );
  }
}
