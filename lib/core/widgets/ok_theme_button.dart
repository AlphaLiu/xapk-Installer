import 'package:material_ui/material_ui.dart';

import '../theme/ok_colors.dart';
import '../theme/theme_view_model.dart';

/// Theme switcher: the icon reflects the current mode and a tap cycles it.
class OkThemeButton extends StatelessWidget {
  const OkThemeButton({super.key, required this.controller});

  final ThemeViewModel controller;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Tooltip(
      message: '主题：${controller.label}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () async {
            await controller.cycle();
            if (context.mounted) {
              final messenger = ScaffoldMessenger.maybeOf(context);
              messenger?.hideCurrentSnackBar();
              messenger?.showSnackBar(
                SnackBar(
                  duration: const Duration(milliseconds: 1100),
                  content: Text('主题：${controller.label}'),
                ),
              );
            }
          },
          customBorder: const CircleBorder(),
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.line2),
              color: c.card,
            ),
            child: Icon(controller.icon, size: 16, color: c.text2),
          ),
        ),
      ),
    );
  }
}
