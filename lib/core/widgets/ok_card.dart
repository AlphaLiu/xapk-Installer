import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

/// Flat surface with a hairline border and a one-pixel top highlight.
class OkCard extends StatelessWidget {
  const OkCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.color,
    this.radius = 20,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? c.card,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: c.line),
        boxShadow: <BoxShadow>[
          BoxShadow(color: c.hi, offset: const Offset(0, 1), blurRadius: 0),
        ],
      ),
      child: child,
    );
  }
}
