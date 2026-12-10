import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/ok_colors.dart';
import '../../../../core/widgets/ok_button.dart';
import '../../../../core/widgets/ok_card.dart';
import '../../../../core/widgets/ok_chip.dart';
import '../../../../core/widgets/ok_key_value.dart';
import '../../../../core/widgets/ok_screen.dart';
import '../../../../core/widgets/ok_title.dart';
import '../view_models/installer_view_model.dart';

/// Shown before "install unknown apps" is granted.
class InstallerGateView extends StatelessWidget {
  const InstallerGateView({super.key, required this.viewModel});

  final InstallerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final ready = viewModel.installAllowed;
    return OkScreen(
      <Widget>[
        const OkTitle(
          title: '先开启安装权限',
          lede: 'Android 要求单独授权。没有这项权限，本应用无法安装任何应用。',
        ),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.accentSoft,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            children: <Widget>[
              Icon(Icons.lock_outline_rounded, size: 18, color: c.accentText),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '开启后返回本应用即可开始，选文件和安装都在本机完成。',
                  style: TextStyle(fontSize: 12, height: 1.5, color: c.accentText),
                ),
              ),
            ],
          ),
        ),
        OkCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: <Widget>[
              _PermTile(
                icon: Icons.verified_user_outlined,
                title: '安装未知应用',
                sub: '允许把安装包交给系统安装器',
                allowed: viewModel.installAllowed,
                onTap: viewModel.openInstallSettings,
              ),
              _PermTile(
                icon: Icons.sd_storage_outlined,
                title: '读写 OBB 目录',
                sub: '仅带数据包的应用需要',
                allowed: viewModel.storageAllowed,
                optional: true,
                showDivider: true,
                onTap: viewModel.openStorageSettings,
              ),
            ],
          ),
        ),
        OkKeyValue(
          pairs: <(String, String)>[
            ('当前状态', ready ? '已授权，可以安装' : '缺少必填权限'),
            ('设置路径', '应用管理 → 特殊权限'),
            ('说明', '装的时候系统还会再问一次'),
          ],
        ),
        OkCard(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _StepRow(1, '选择 .xapk / .apks / 单包 .apk 文件'),
              _StepRow(2, '在系统弹窗里点「安装」'),
              _StepRow(3, '装完可直接打开，数据保留'),
            ],
          ),
        ),
      ],
      actions: <Widget>[
        OkButton.primary(
          label: viewModel.installAllowed ? '已开启，继续' : '去开启安装权限',
          icon: viewModel.installAllowed
              ? Icons.check_rounded
              : Icons.settings_outlined,
          onTap: () async {
            if (viewModel.installAllowed) {
              await viewModel.refreshPermissions();
              return;
            }
            await viewModel.openInstallSettings();
            viewModel.showMessage('开启后返回本应用即可');
          },
        ),
        OkButton.outline(
          label: '刷新状态',
          onTap: () async {
            await viewModel.refreshPermissions();
            viewModel.showMessage(
              viewModel.installAllowed ? '权限已就绪' : '还没有授权',
            );
          },
        ),
      ],
      footnote: '开启后返回本应用会自动继续，不需要重新选文件。',
      pinActions: false,
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow(this.index, this.text);

  final int index;
  final String text;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.fill, shape: BoxShape.circle),
            child: Text(
              '$index',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: c.text2,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: TextStyle(fontSize: 12.5, color: c.text2)),
          ),
        ],
      ),
    );
  }
}

class _PermTile extends StatelessWidget {
  const _PermTile({
    required this.icon,
    required this.title,
    required this.sub,
    required this.allowed,
    required this.onTap,
    this.optional = false,
    this.showDivider = false,
  });

  final IconData icon;
  final String title;
  final String sub;
  final bool allowed;
  final VoidCallback onTap;
  final bool optional;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 13, 10, 13),
          decoration: showDivider
              ? BoxDecoration(border: Border(top: BorderSide(color: c.line)))
              : null,
          child: Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: c.fill,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 17, color: c.text2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: c.text,
                          ),
                        ),
                        if (optional) ...<Widget>[
                          const SizedBox(width: 6),
                          Text(
                            '可选',
                            style: TextStyle(fontSize: 11, color: c.text2),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(fontSize: 11.5, color: c.text2)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OkChip(
                label: allowed ? '已允许' : '未允许',
                tone: allowed ? OkChipTone.ok : OkChipTone.neutral,
                dot: true,
              ),
              Icon(Icons.chevron_right_rounded, size: 18, color: c.text2),
            ],
          ),
        ),
      ),
    );
  }
}
