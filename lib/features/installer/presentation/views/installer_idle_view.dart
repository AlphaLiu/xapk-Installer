import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/ok_colors.dart';
import '../../../../core/widgets/ok_button.dart';
import '../../../../core/widgets/ok_card.dart';
import '../../../../core/widgets/ok_screen.dart';
import '../../../../core/widgets/ok_title.dart';
import '../view_models/installer_view_model.dart';

/// Landing view: pick a package file.
class InstallerIdleView extends StatelessWidget {
  const InstallerIdleView({super.key, required this.viewModel});

  final InstallerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return OkScreen(
      pinActions: false,
      <Widget>[
        const OkTitle(
          title: '把安装包装上手机',
          lede: '选 .xapk / .apks / 单包 .apk，原样交给系统安装器。签名不变，可以覆盖已安装的应用。',
        ),
        _DropZone(busy: viewModel.busy, onTap: viewModel.pickPackage),
        OkCard(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _HintRow(Icons.verified_user_outlined, '保留原签名', '不重新打包，装完仍是官方包'),
              _HintRow(Icons.inventory_2_outlined, '分卷自动合并', 'base + ABI + 语言 + 密度一次装完'),
              _HintRow(Icons.sd_storage_outlined, 'OBB 一并落盘', '有数据包的 XAPK 会自动写入'),
            ],
          ),
        ),
        Text(
          '支持 .xapk / .apks / .apkm 分卷包，单包 APK 也可以直接选。',
          style: TextStyle(fontSize: 11.5, height: 1.5, color: c.text2),
        ),
      ],
      actions: <Widget>[
        OkButton.primary(
          label: viewModel.busy ? '导入中…' : '选择安装包',
          icon: Icons.folder_open_rounded,
          busy: viewModel.busy,
          onTap: viewModel.busy ? null : viewModel.pickPackage,
        ),
      ],
      footnote: '文件只在本机解包，不上传任何服务器。',
    );
  }
}

class _DropZone extends StatelessWidget {
  const _DropZone({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return GestureDetector(
      onTap: busy ? null : onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: c.line2, width: 1),
        ),
        child: Column(
          children: <Widget>[
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: c.accentSoft,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(Icons.unarchive_outlined, size: 24, color: c.accentText),
            ),
            const SizedBox(height: 12),
            Text(
              '点这里挑选文件',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: c.text,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '从「下载」里选 .xapk / .apk，或让文件管理器打开',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, height: 1.45, color: c.text2),
            ),
          ],
        ),
      ),
    );
  }
}

class _HintRow extends StatelessWidget {
  const _HintRow(this.icon, this.title, this.body);

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, size: 15, color: c.text2),
          const SizedBox(width: 9),
          Expanded(
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '$title　',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.text,
                    ),
                  ),
                  TextSpan(
                    text: body,
                    style: TextStyle(fontSize: 12.5, color: c.text2),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
