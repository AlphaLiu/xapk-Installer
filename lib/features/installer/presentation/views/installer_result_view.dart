import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/ok_app_tile.dart';
import '../../../../core/widgets/ok_button.dart';
import '../../../../core/widgets/ok_chip.dart';
import '../../../../core/widgets/ok_key_value.dart';
import '../../../../core/widgets/ok_log_panel.dart';
import '../../../../core/widgets/ok_notice.dart';
import '../../../../core/widgets/ok_screen.dart';
import '../../../../core/widgets/ok_title.dart';
import '../installer_messages.dart';
import '../view_models/installer_view_model.dart';

/// Terminal state: success, failure, or the restored result of a past session.
class InstallerResultView extends StatelessWidget {
  const InstallerResultView({
    super.key,
    required this.viewModel,
    required this.success,
    required this.onCopyLogs,
  });

  final InstallerViewModel viewModel;
  final bool success;
  final VoidCallback onCopyLogs;

  @override
  Widget build(BuildContext context) {
    final ins = viewModel.inspection;
    final files = ins?.splits.length ?? 0;
    final writeObbs = viewModel.withObbs && (ins?.obbs.isNotEmpty ?? false);
    final restored = ins == null;
    final blockedByRom =
        isRomBlocked(viewModel.resultMessage, viewModel.confirmationBlocked);

    return OkScreen(
      <Widget>[
        OkTitle(
          title: restored
              ? (success ? '上次安装成功' : '上次安装失败')
              : (success ? '安装完成' : '安装失败'),
          lede: restored
              ? (success ? '这是上一次的结果，换个安装包就能继续。' : viewModel.resultMessage)
              : success
                  ? '${ins.displayName} 已更新。'
                  : blockedByRom
                      ? '系统拒绝了安装，多半是后台弹窗被限制。'
                      : '系统拒绝了这个安装，原因见下。',
        ),
        if (ins != null)
          OkAppTile(
            name: ins.displayName,
            packageName: ins.packageName ?? '',
            iconBytes: ins.icon,
            chip: success
                ? OkChip(
                    label: ins.isUpdate
                        ? '${ins.installedVersionName ?? '?'} → ${ins.versionName ?? '?'}'
                        : (ins.versionName ?? ''),
                    tone: OkChipTone.ok,
                    dot: true,
                  )
                : null,
          ),
        success
            ? const OkNotice(
                tone: OkChipTone.ok,
                code: 'INSTALL_SUCCEEDED',
                title: '覆盖安装成功',
                body: '签名与原应用一致，数据保留。',
              )
            : OkNotice(
                code: failureCode(viewModel.resultStatus, viewModel.resultMessage),
                title: failureTitle(viewModel.resultMessage),
                body: failureAdvice(viewModel.resultMessage),
              ),
        if (!restored && success)
          OkKeyValue(
            pairs: <(String, String)>[
              if (viewModel.elapsedText != '—') ('耗时', viewModel.elapsedText),
              (
                '安装包',
                '$files 个${writeObbs ? ' · OBB ${ins.obbs.length} 个' : ''}',
              ),
              (
                '当前版本',
                '${ins.versionName ?? '未知'} (${ins.versionCode})',
              ),
            ],
          )
        else if (!restored)
          OkKeyValue(
            pairs: <(String, String)>[
              ('发生时间', formatClock(DateTime.now())),
              ('已写入', '$files 个安装包'),
              ('尝试次数', '1 / 3'),
            ],
          ),
        if (viewModel.logs.isNotEmpty)
          OkLogPanel(
            lines: viewModel.logs.length > 4
                ? viewModel.logs.sublist(viewModel.logs.length - 4)
                : viewModel.logs,
            maxHeight: 220,
            onCopy: onCopyLogs,
          ),
      ],
      actions: success
          ? (restored
              ? <Widget>[
                  OkButton.primary(
                    label: '换个安装包',
                    icon: Icons.folder_open_rounded,
                    onTap: () async {
                      viewModel.reset();
                      await viewModel.pickPackage();
                    },
                  ),
                  OkButton.outline(label: '完成', onTap: viewModel.reset),
                ]
              : <Widget>[
                  OkButton.primary(
                    label: '打开应用',
                    icon: Icons.open_in_new_rounded,
                    onTap: viewModel.launchApp,
                  ),
                  OkButton.outline(label: '完成', onTap: viewModel.reset),
                ])
          : <Widget>[
              OkButton.primary(
                label: '再试一次',
                icon: Icons.refresh_rounded,
                onTap: () async {
                  if (!viewModel.installAllowed) {
                    await viewModel.openInstallSettings();
                    return;
                  }
                  await viewModel.install();
                },
              ),
              OkButton.outline(
                label: blockedByRom ? '打开系统设置' : '换一个安装包',
                onTap: () async {
                  if (blockedByRom) {
                    await viewModel.openInstallSettings();
                  } else {
                    viewModel.reset();
                    await viewModel.pickPackage();
                  }
                },
              ),
            ],
      footnote: success
          ? (restored
              ? '这是上一次的结果，换个安装包就能继续。'
              : ins.obbs.isNotEmpty
                  ? '数据包已就位，可以直接启动。'
                  : '安装已完成，可以直接启动。')
          : blockedByRom
              ? '设置路径：应用管理 → 特殊权限 → 安装未知应用'
              : '换一个安装包再试，或换一台真机。',
    );
  }
}
