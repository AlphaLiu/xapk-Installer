import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/ok_colors.dart';
import '../../../../core/widgets/ok_card.dart';
import '../../../../core/widgets/ok_chip.dart';
import '../../domain/entities/inspection_entity.dart';
import '../view_models/installer_view_model.dart';

/// Permission checklist shown before the installer may hand off to the system.
class InstallerPermissionsCard extends StatelessWidget {
  const InstallerPermissionsCard({
    super.key,
    required this.viewModel,
    required this.inspection,
  });

  final InstallerViewModel viewModel;
  final Inspection inspection;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final hasObbs = inspection.obbs.isNotEmpty;
    final granted =
        (viewModel.installAllowed ? 1 : 0) + (viewModel.storageAllowed ? 1 : 0);
    return OkCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: <Widget>[
                Text(
                  '所需权限',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                const Spacer(),
                Text(
                  '$granted / ${1 + (hasObbs ? 1 : 0)}',
                  style: TextStyle(fontSize: 11.5, color: c.text2),
                ),
              ],
            ),
          ),
          _PermissionRow(
            icon: Icons.android_rounded,
            title: '安装未知应用',
            sub: '用于把多包安装交给系统安装器',
            chip: OkChip(
              label: viewModel.installAllowed ? '已允许' : '未允许',
              tone: viewModel.installAllowed ? OkChipTone.ok : OkChipTone.warn,
              dot: true,
            ),
          ),
          if (hasObbs)
            _PermissionRow(
              icon: Icons.sd_storage_outlined,
              title: '读写 OBB 目录',
              sub: '仅有数据包的游戏需要',
              chip: OkChip(
                label: viewModel.storageAllowed ? '已允许' : '未允许',
                tone:
                    viewModel.storageAllowed ? OkChipTone.ok : OkChipTone.warn,
                dot: true,
              ),
            ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.sub,
    required this.chip,
  });

  final IconData icon;
  final String title;
  final String sub;
  final Widget chip;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 16, color: c.text2),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sub,
                  style: TextStyle(fontSize: 11.5, height: 1.4, color: c.text2),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          chip,
        ],
      ),
    );
  }
}

/// Inline hint used while the required permissions are still missing.
class PermissionHintWell extends StatelessWidget {
  const PermissionHintWell(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: c.well,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, height: 1.5, color: c.text2),
      ),
    );
  }
}
