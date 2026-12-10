import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xapk_installer/core/theme/app_theme.dart';
import 'package:xapk_installer/core/theme/theme_mode_store.dart';
import 'package:xapk_installer/core/theme/theme_view_model.dart';
import 'package:xapk_installer/core/widgets/ok_log_panel.dart';
import 'package:xapk_installer/core/widgets/ok_progress.dart';
import 'package:xapk_installer/features/installer/domain/entities/device_info_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/inspection_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/install_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/installer_event_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/permission_status_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/pick_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/repositories/installer_repository.dart';
import 'package:xapk_installer/features/installer/presentation/views/installer_installing_view.dart';
import 'package:xapk_installer/features/installer/presentation/views/installer_view.dart';

class _FakeStore implements ThemeModeStore {
  @override
  Future<ThemeMode?> read() async => null;

  @override
  Future<void> write(ThemeMode mode) async {}
}

/// A repository that reports one imported xapk and never finishes the install,
/// so the test can inspect the live "installing" screen.
class _FakeRepository implements InstallerRepository {
  final StreamController<InstallerEvent> controller =
      StreamController<InstallerEvent>.broadcast();

  @override
  Stream<InstallerEvent> get events => controller.stream;

  @override
  Future<DeviceInfo> getDeviceInfo() async =>
      const DeviceInfo(release: '14', sdk: 34);

  @override
  Future<PermissionStatus> getPermissions() async =>
      const PermissionStatus(installAllowed: true, storageAllowed: true);

  @override
  Future<void> openInstallSettings() async {}

  @override
  Future<void> openStorageSettings() async {}

  @override
  Future<PickResult> pickPackage() async => const PickSucceeded(
        PickedFile(name: 'Book.xapk', bytes: 300, path: '/tmp/Book.xapk'),
      );

  @override
  Future<Inspection> inspectPickedPackage() async => Inspection(
        displayName: 'BOOK WALKER',
        packageName: 'jp.co.bookwalker',
        versionName: '2.9.6',
        versionCode: 296,
        minSdk: 26,
        icon: null,
        splits: const <SplitPart>[
          SplitPart(
            file: 'base.apk',
            bytes: 100000,
            kind: SplitPartKind.base,
            label: '',
          ),
          SplitPart(
            file: 'config.arm64_v8a.apk',
            bytes: 200000,
            kind: SplitPartKind.abi,
            label: 'arm64-v8a',
          ),
        ],
        obbs: const <ObbPart>[
          ObbPart(file: 'main.1.jp.co.bookwalker.obb', bytes: 3000000),
        ],
        installed: false,
        installedVersionName: null,
        installedVersionCode: null,
      );

  @override
  Future<void> install({required bool writeObbs}) async {}

  @override
  Future<void> writeObbs() async {}

  @override
  Future<bool> launch(String packageName) async => true;

  @override
  Future<InstallResult?> getLastResult() async => null;

  @override
  Future<bool> retryConfirmation() async => true;

  @override
  Future<void> keepScreenOn(bool on) async {}
}

void main() {
  testWidgets('installing screen keeps progress and logs on screen',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final repository = _FakeRepository();
    addTearDown(repository.controller.close);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: InstallerView(
          repository: repository,
          themeViewModel: ThemeViewModel(_FakeStore()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('选择安装包'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('安装到设备'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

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

