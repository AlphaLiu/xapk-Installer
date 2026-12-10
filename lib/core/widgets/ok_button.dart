import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';

enum _Kind { primary, outline }

/// Stadium-shaped action button with primary/accent/outline variants.
class OkButton extends StatelessWidget {
  const OkButton.primary({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 48,
    this.busy = false,
  })  : _kind = _Kind.primary,
        accent = false;

  const OkButton.accent({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 48,
    this.busy = false,
  })  : _kind = _Kind.primary,
        accent = true;

  const OkButton.outline({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.height = 44,
    this.busy = false,
  })  : _kind = _Kind.outline,
        accent = false;

  final _Kind _kind;
  final bool accent;
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final double height;
  final bool busy;

  bool get _enabled => onTap != null && !busy;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final isPrimary = _kind == _Kind.primary;
    final bg = isPrimary ? (accent ? c.accent : c.ink) : c.card;
    final fg = isPrimary ? (accent ? const Color(0xFF1B1C22) : c.onInk) : c.text;

    return Opacity(
      opacity: _enabled ? 1 : 0.42,
      child: Material(
        color: bg,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _enabled ? onTap : null,
          child: Container(
            height: height,
            alignment: Alignment.center,
            decoration: isPrimary
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(height / 2),
                    border: Border.all(color: c.line),
                  )
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(height / 2),
                    border: Border.all(color: c.line2),
                  ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (busy)
                  SizedBox(
                    width: 15,
                    height: 15,
                    child: CircularProgressIndicator(strokeWidth: 1.8, color: fg),
                  )
                else if (icon != null)
                  Icon(icon, size: 17, color: fg),
                if (busy || icon != null) const SizedBox(width: 8),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isPrimary ? 15 : 14,
                    fontWeight: isPrimary ? FontWeight.w600 : FontWeight.w500,
                    color: fg,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
