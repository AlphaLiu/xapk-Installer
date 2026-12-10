import 'package:material_ui/material_ui.dart';

import '../../../../core/utils/byte_format.dart';
import '../../../../core/widgets/ok_app_tile.dart';
import '../../../../core/widgets/ok_button.dart';
import '../../../../core/widgets/ok_chip.dart';
import '../../../../core/widgets/ok_log_panel.dart';
import '../../../../core/widgets/ok_progress.dart';
import '../../../../core/widgets/ok_screen.dart';
import '../../../../core/widgets/ok_title.dart';
import '../installer_messages.dart';
import '../view_models/installer_view_model.dart';

/// Live install progress and native logs.
class InstallerInstallingView extends StatelessWidget {
  const InstallerInstallingView({
    super.key,
    required this.viewModel,
    required this.onCopyLogs,
  });

  final InstallerViewModel viewModel;
  final VoidCallback onCopyLogs;

  @override
  Widget build(BuildContext context) {
    final ins = viewModel.inspection;
    final total = viewModel.totalBytes > 0
        ? viewModel.totalBytes
        : (ins?.totalApkBytes ?? 0);
    final written = (viewModel.percent * total).round();
    final stage = stageLabel(viewModel.stage);
    return OkScreen(
      <Widget>[
        const OkTitle(
          title: '正在安装',
          lede: '已交给系统安装器，请保持屏幕常亮。',
        ),
        if (ins != null)
          OkAppTile(
            name: ins.displayName,
            packageName: ins.packageName ?? '',
            iconBytes: ins.icon,
            chip: ins.isUpdate ? const OkChip(label: '覆盖') : null,
          ),
        OkProgress(
          percent: viewModel.percent,
          label: viewModel.progressFile.isEmpty
              ? stage
              : '$stage · ${viewModel.progressFile}',
          detail: total == 0
              ? null
              : '${formatBytes(written)} / ${formatBytes(total)}',
          eta: viewModel.percent >= 1.0 ? '等待系统确认' : '系统确认窗口关闭后会自动继续',
        ),
        if (viewModel.logs.isNotEmpty)
          Expanded(
            child: OkLogPanel(
              lines: viewModel.logs,
              fill: true,
              anchorBottom: true,
              maxHeight: MediaQuery.sizeOf(context).height * 0.34,
              onCopy: onCopyLogs,
            ),
          ),
      ],
      scrollable: false,
      actions: <Widget>[
        OkButton.primary(label: '安装中…', busy: true, onTap: null),
        OkButton.outline(label: '复制日志', onTap: onCopyLogs),
      ],
      footnote: '系统弹窗关闭后会自动接着装，不用重新选文件。',
    );
  }
}
