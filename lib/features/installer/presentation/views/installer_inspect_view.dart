import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/ok_colors.dart';
import '../../../../core/theme/typography.dart';
import '../../../../core/utils/byte_format.dart';
import '../../../../core/widgets/ok_app_tile.dart';
import '../../../../core/widgets/ok_button.dart';
import '../../../../core/widgets/ok_card.dart';
import '../../../../core/widgets/ok_chip.dart';
import '../../../../core/widgets/ok_key_value.dart';
import '../../../../core/widgets/ok_log_panel.dart';
import '../../../../core/widgets/ok_screen.dart';
import '../../../../core/widgets/ok_title.dart';
import '../../domain/entities/inspection_entity.dart';
import '../view_models/installer_view_model.dart';
import '../widgets/installer_permissions_card.dart';
import '../widgets/split_parts_card.dart';

/// Review of the parsed package before handing it to the system installer.
class InstallerInspectView extends StatelessWidget {
  const InstallerInspectView({
    super.key,
    required this.viewModel,
    required this.onCopyLogs,
  });

  final InstallerViewModel viewModel;
  final VoidCallback onCopyLogs;

  @override
  Widget build(BuildContext context) {
    final ins = viewModel.inspection!;
    final canWriteObbs = ins.obbs.isNotEmpty;
    final blocked = !viewModel.installAllowed;

    return OkScreen(
      <Widget>[
        OkTitle(
          title: blocked ? '还差一步' : '准备安装',
          lede: blocked
              ? '允许本应用安装未知应用后，就能把 XAPK 交给系统。'
              : '确认无误后交给系统安装器，签名与原应用保持一致。',
        ),
        OkAppTile(
          name: ins.displayName,
          packageName: ins.packageName ?? '',
          iconBytes: ins.icon,
          chip: ins.installed
              ? OkChip(
                  label: '已安装 ${ins.installedVersionName ?? ''}',
                  tone: OkChipTone.ok,
                  dot: true,
                )
              : null,
        ),
        if (blocked) InstallerPermissionsCard(viewModel: viewModel, inspection: ins),
        if (blocked) PermissionHintWell('开启后返回本应用，会继续刚才那次安装，不用重新选文件。'),
        if (blocked && ins.splits.isNotEmpty)
          OkKeyValue(
            pairs: <(String, String)>[
              ('待安装', '${ins.displayName} ${ins.versionName ?? ''}'),
              ('包名', ins.packageName ?? '未知'),
              ('已安装', ins.installedVersionName == null
                  ? '未安装'
                  : '${ins.installedVersionName} (${ins.installedVersionCode})'),
              ('安装包', '${ins.splits.length} 个 · ${formatBytes(ins.totalApkBytes)}'),
            ],
          ),
        if (!blocked) ...<Widget>[
          _FactsRow(inspection: ins),
          if (canWriteObbs) _ObbToggle(viewModel: viewModel, inspection: ins),
          SplitPartsCard(inspection: ins),
          _StatusLine(canWriteObbs: canWriteObbs, obbCount: ins.obbs.length),
          if (viewModel.logs.isNotEmpty)
            OkLogPanel(lines: viewModel.logs, maxHeight: 220, onCopy: onCopyLogs),
        ],
      ],
      actions: blocked
          ? <Widget>[
              OkButton.primary(
                label: '去开启',
                icon: Icons.settings_outlined,
                onTap: () async {
                  await viewModel.openInstallSettings();
                  viewModel.showMessage('打开后请允许「安装未知应用」');
                },
              ),
              OkButton.outline(
                label: '稍后',
                onTap: () => viewModel.showMessage('系统会在安装时再次确认'),
              ),
            ]
          : <Widget>[
              OkButton.primary(
                label: ins.isUpdate ? '覆盖安装' : '安装到设备',
                icon: Icons.arrow_downward_rounded,
                busy: viewModel.busy,
                onTap: viewModel.busy ? null : viewModel.install,
              ),
              OkButton.outline(
                label: canWriteObbs && !viewModel.storageAllowed
                    ? '仅写 OBB（先授权）'
                    : '换一个安装包',
                onTap: canWriteObbs && !viewModel.storageAllowed
                    ? viewModel.writeObbsOnly
                    : viewModel.pickPackage,
              ),
            ],
      footnote: blocked
          ? '设置路径：应用管理 → 特殊权限 → 安装未知应用'
          : (ins.isUpdate
              ? '将覆盖安装 ${ins.installedVersionName} · 签名保持一致'
              : '安装后由系统弹窗确认，请保持屏幕常亮'),
    );
  }
}

class _FactsRow extends StatelessWidget {
  const _FactsRow({required this.inspection});

  final Inspection inspection;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    Widget cell(String label, String value) => Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(label, style: TextStyle(fontSize: 11, color: c.text2)),
                const SizedBox(height: 3),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                    fontFamily: 'monospace',
                    fontFamilyFallback: kMonoFallback,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures()
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

    return OkCard(
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            cell(
              '版本',
              '${inspection.versionName ?? '未知'} (${inspection.versionCode})',
            ),
            VerticalDivider(width: 1, thickness: 1, color: c.line),
            cell('大小', formatBytes(inspection.totalApkBytes)),
            VerticalDivider(width: 1, thickness: 1, color: c.line),
            cell(
              '最低系统',
              inspection.minSdk == 0 ? '未知' : 'SDK ${inspection.minSdk}',
            ),
          ],
        ),
      ),
    );
  }
}

class _ObbToggle extends StatelessWidget {
  const _ObbToggle({required this.viewModel, required this.inspection});

  final InstallerViewModel viewModel;
  final Inspection inspection;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return OkCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
      child: Row(
        children: <Widget>[
          Icon(Icons.sd_storage_outlined, size: 16, color: c.text2),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'OBB 数据包 ${inspection.obbs.length} 个 · ${formatBytes(inspection.totalObbBytes)}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: c.text,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  viewModel.storageAllowed
                      ? '安装时一并写入 /sdcard/Android/obb'
                      : '需要「所有文件访问」权限才能写入',
                  style: TextStyle(fontSize: 11.5, color: c.text2),
                ),
              ],
            ),
          ),
          Switch(
            value: viewModel.withObbs,
            onChanged: viewModel.setWithObbs,
            activeThumbColor: const Color(0xFF1B1C22),
            activeTrackColor: c.accent,
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.canWriteObbs, required this.obbCount});

  final bool canWriteObbs;
  final int obbCount;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    final text = canWriteObbs
        ? '将写入 $obbCount 个 OBB 数据包'
        : '无 OBB 数据包，由系统安装器直接接管';
    return Row(
      children: <Widget>[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: canWriteObbs ? c.accent : c.ok,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Text(text, style: TextStyle(fontSize: 11.5, color: c.text2)),
        ),
      ],
    );
  }
}