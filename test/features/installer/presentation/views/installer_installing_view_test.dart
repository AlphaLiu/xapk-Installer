import 'package:flutter_test/flutter_test.dart';
import 'package:xapk_installer/core/widgets/ok_log_panel.dart';
import 'package:xapk_installer/core/widgets/ok_progress.dart';
import 'package:xapk_installer/features/installer/presentation/views/installer_installing_view.dart';

import '../installer_fakes.dart';

void main() {
  testWidgets('installing screen keeps progress and logs on screen',
      (tester) async {
    await pumpInstallerView(tester);
    await openReviewScreen(tester);
    await startInstall(tester);

    // The header alone was the symptom of the broken layout: everything else
    // was dropped while the section column had no bounded height.
    expect(find.text('正在安装'), findsOneWidget);

    final installing = find.byType(InstallerInstallingView);
    final progress = find.descendant(
      of: installing,
      matching: find.byType(OkProgress),
    );
    final logs = find.descendant(
      of: installing,
      matching: find.byType(OkLogPanel),
    );
    expect(progress, findsOneWidget);
    expect(logs, findsOneWidget);
    expect(find.text('复制日志'), findsWidgets);
    expect(tester.getSize(logs).height, greaterThan(100));
    expect(tester.getSize(progress).height, greaterThan(80));
  });
}
