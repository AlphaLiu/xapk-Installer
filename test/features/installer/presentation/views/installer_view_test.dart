import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xapk_installer/features/installer/domain/entities/install_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/installer_event_entity.dart';

import '../installer_fakes.dart';

/// The header arrow: a second escape only where the footer has none.
void main() {
  final backArrow = find.byIcon(Icons.arrow_back_ios_new_rounded);

  testWidgets('the landing screen has no back arrow', (tester) async {
    await pumpInstallerView(tester);

    expect(backArrow, findsNothing);
    expect(find.text('选择安装包'), findsOneWidget);
  });

  testWidgets('the review screen keeps the arrow: it has no way home',
      (tester) async {
    await pumpInstallerView(tester);
    await openReviewScreen(tester);

    expect(backArrow, findsOneWidget);
    expect(find.text('安装到设备'), findsOneWidget);
    expect(find.text('换一个安装包'), findsOneWidget);
  });

  testWidgets('the install progress screen keeps the arrow', (tester) async {
    await pumpInstallerView(tester);
    await openReviewScreen(tester);
    await startInstall(tester);

    expect(backArrow, findsOneWidget);
    expect(find.text('复制日志'), findsWidgets);
  });

  testWidgets('a successful result drops the arrow for "完成"', (tester) async {
    final repository = FakeInstallerRepository();
    await pumpInstallerView(tester, repository: repository);
    await openReviewScreen(tester);
    await startInstall(tester);

    repository.emit(
      const InstallCompleted(
        InstallResult(
          succeeded: true,
          status: 'INSTALL_SUCCEEDED',
          message: '安装成功',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('打开应用'), findsOneWidget);
    expect(find.text('完成'), findsOneWidget);
    expect(backArrow, findsNothing);
  });

  testWidgets('a failed result drops the arrow for "换一个安装包"',
      (tester) async {
    final repository = FakeInstallerRepository();
    await pumpInstallerView(tester, repository: repository);
    await openReviewScreen(tester);
    await startInstall(tester);

    repository.emit(
      const InstallCompleted(
        InstallResult(
          succeeded: false,
          status: 'INSTALL_FAILED_INTERNAL_ERROR',
          message: 'INSTALL_FAILED_INTERNAL_ERROR: 安装失败',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('换一个安装包'), findsOneWidget);
    expect(find.text('打开系统设置'), findsNothing);
    expect(backArrow, findsNothing);
  });

  testWidgets('a ROM-blocked failure keeps the arrow: that page has no way home',
      (tester) async {
    final repository = FakeInstallerRepository();
    await pumpInstallerView(tester, repository: repository);
    await openReviewScreen(tester);
    await startInstall(tester);

    repository.emit(
      const InstallCompleted(
        InstallResult(
          succeeded: false,
          status: 'INSTALL_FAILED_ABORTED',
          message: 'INSTALL_FAILED_ABORTED: 确认弹窗没有弹出',
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The footer offers system settings instead of a reset, so the header has
    // to stay the only escape back to the landing screen.
    expect(find.text('打开系统设置'), findsOneWidget);
    expect(find.text('换一个安装包'), findsNothing);
    expect(backArrow, findsOneWidget);
  });
}
