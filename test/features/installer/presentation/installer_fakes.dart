import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xapk_installer/core/theme/app_theme.dart';
import 'package:xapk_installer/core/theme/theme_mode_store.dart';
import 'package:xapk_installer/core/theme/theme_view_model.dart';
import 'package:xapk_installer/features/installer/domain/entities/device_info_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/inspection_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/install_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/installer_event_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/permission_status_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/pick_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/repositories/installer_repository.dart';
import 'package:xapk_installer/features/installer/presentation/views/installer_view.dart';

/// Remembers nothing between pumps; the shell only needs a theme to build.
class FakeThemeModeStore implements ThemeModeStore {
  @override
  Future<ThemeMode?> read() async => null;

  @override
  Future<void> write(ThemeMode mode) async {}
}

/// A platform stand-in that reports one importable xapk and lets the test drive
/// the install by pushing events through [events].
class FakeInstallerRepository implements InstallerRepository {
  FakeInstallerRepository({this.permissions = const PermissionStatus(
    installAllowed: true,
    storageAllowed: true,
  )});

  final PermissionStatus permissions;

  final StreamController<InstallerEvent> controller =
      StreamController<InstallerEvent>.broadcast();

  /// Pushes a platform event as if the native installer reported it.
  void emit(InstallerEvent event) => controller.add(event);

  @override
  Stream<InstallerEvent> get events => controller.stream;

  @override
  Future<DeviceInfo> getDeviceInfo() async =>
      const DeviceInfo(release: '14', sdk: 34);

  @override
  Future<PermissionStatus> getPermissions() async => permissions;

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

/// Pumps the installer shell in a 360x800 phone viewport and lets the initial
/// permission/device reads settle.
Future<void> pumpInstallerView(
  WidgetTester tester, {
  FakeInstallerRepository? repository,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);

  final repo = repository ?? FakeInstallerRepository();
  addTearDown(repo.controller.close);

  await tester.pumpWidget(
    MaterialApp(
      theme: buildLightTheme(),
      home: InstallerView(
        repository: repo,
        themeViewModel: ThemeViewModel(FakeThemeModeStore()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Walks the shell from the landing screen to the review screen.
Future<void> openReviewScreen(WidgetTester tester) async {
  await tester.tap(find.text('选择安装包'));
  await tester.pumpAndSettle();
}

/// Walks the shell from the review screen into the live install screen.
Future<void> startInstall(WidgetTester tester) async {
  await tester.tap(find.text('安装到设备'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 120));
}
