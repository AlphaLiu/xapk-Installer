import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:xapk_installer/features/installer/domain/entities/device_info_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/install_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/inspection_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/installer_event_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/permission_status_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/pick_result_entity.dart';
import 'package:xapk_installer/features/installer/domain/errors/installer_exception.dart';
import 'package:xapk_installer/features/installer/domain/repositories/installer_repository.dart';
import 'package:xapk_installer/features/installer/presentation/view_models/installer_view_model.dart';

Inspection _inspection({List<ObbPart> obbs = const <ObbPart>[]}) => Inspection(
      displayName: 'Example',
      packageName: 'com.example.app',
      versionName: '2.1.0',
      versionCode: 210,
      minSdk: 24,
      icon: null,
      splits: const <SplitPart>[
        SplitPart(file: 'base.apk', bytes: 100, kind: SplitPartKind.base, label: ''),
        SplitPart(
          file: 'split_arm64.apk',
          bytes: 200,
          kind: SplitPartKind.abi,
          label: 'arm64-v8a',
        ),
      ],
      obbs: obbs,
      installed: false,
      installedVersionName: null,
      installedVersionCode: null,
    );

class _FakeRepository implements InstallerRepository {
  final StreamController<InstallerEvent> controller =
      StreamController<InstallerEvent>.broadcast();
  final List<String> calls = <String>[];

  PermissionStatus permissions = const PermissionStatus(
    installAllowed: true,
    storageAllowed: true,
  );
  DeviceInfo device = const DeviceInfo(release: '14', sdk: 34);
  PickResult pickResult = const PickCancelled();
  Inspection inspection = _inspection();
  InstallResult? lastResult;
  bool launchResult = true;
  bool failInstall = false;

  @override
  Stream<InstallerEvent> get events => controller.stream;

  @override
  Future<DeviceInfo> getDeviceInfo() async {
    calls.add('getDeviceInfo');
    return device;
  }

  @override
  Future<PermissionStatus> getPermissions() async {
    calls.add('getPermissions');
    return permissions;
  }

  @override
  Future<void> openInstallSettings() async {
    calls.add('openInstallSettings');
  }

  @override
  Future<void> openStorageSettings() async {
    calls.add('openStorageSettings');
  }

  @override
  Future<PickResult> pickPackage() async {
    calls.add('pickPackage');
    return pickResult;
  }

  @override
  Future<Inspection> inspectPickedPackage() async {
    calls.add('inspectPickedPackage');
    return inspection;
  }

  @override
  Future<void> install({required bool writeObbs}) async {
    calls.add('install:$writeObbs');
    if (failInstall) throw const InstallerException('安装失败');
  }

  @override
  Future<void> writeObbs() async {
    calls.add('writeObbs');
  }

  @override
  Future<bool> launch(String packageName) async {
    calls.add('launch:$packageName');
    return launchResult;
  }

  @override
  Future<InstallResult?> getLastResult() async {
    calls.add('getLastResult');
    return lastResult;
  }

  @override
  Future<bool> retryConfirmation() async {
    calls.add('retryConfirmation');
    return true;
  }

  @override
  Future<void> keepScreenOn(bool on) async {
    calls.add('keepScreenOn:$on');
  }
}

Future<void> _flushAsync() => Future<void>.delayed(Duration.zero);

void main() {
  group('InstallerViewModel', () {
    late _FakeRepository repository;
    late InstallerViewModel viewModel;
    late List<String> messages;

    setUp(() async {
      repository = _FakeRepository();
      messages = <String>[];
      viewModel = InstallerViewModel(repository)..onMessage = messages.add;
      await viewModel.initialize();
    });

    tearDown(() {
      viewModel.dispose();
      repository.controller.close();
    });

    test('initialize loads permissions, device and empty state', () {
      expect(viewModel.installAllowed, isTrue);
      expect(viewModel.storageAllowed, isTrue);
      expect(viewModel.deviceLabel, 'Android 14 · SDK 34');
      expect(viewModel.phase, InstallerPhase.idle);
      expect(viewModel.inspection, isNull);
    });

    test('pickPackage asks for install permission first', () async {
      repository.permissions = const PermissionStatus(
        installAllowed: false,
        storageAllowed: false,
      );
      await viewModel.refreshPermissions();

      await viewModel.pickPackage();

      expect(messages, contains('请先开启「安装未知应用」权限'));
      expect(repository.calls, contains('openInstallSettings'));
      expect(repository.calls, isNot(contains('pickPackage')));
    });

    test('successful pick inspects the package', () async {
      repository.pickResult = const PickSucceeded(
        PickedFile(name: 'Example.xapk', bytes: 300, path: '/tmp/Example.xapk'),
      );

      await viewModel.pickPackage();
      await _flushAsync();

      expect(viewModel.phase, InstallerPhase.inspected);
      expect(viewModel.inspection, isNotNull);
      expect(viewModel.logs, isNotEmpty);
      expect(
        viewModel.logs.map((line) => line.$1),
        containsAll(<String>['APP', 'PARSE', 'CHECK', 'OBB', 'READY']),
      );
    });

    test('empty split list fails immediately', () async {
      repository.pickResult = const PickSucceeded(
        PickedFile(name: 'broken.xapk', bytes: 1, path: '/tmp/broken.xapk'),
      );
      repository.inspection = Inspection(
        displayName: '',
        packageName: null,
        versionName: null,
        versionCode: 0,
        minSdk: 0,
        icon: null,
        splits: const <SplitPart>[],
        obbs: const <ObbPart>[],
        installed: false,
        installedVersionName: null,
        installedVersionCode: null,
      );

      await viewModel.pickPackage();

      expect(viewModel.phase, InstallerPhase.failed);
      expect(viewModel.resultStatus, 'PARSE_FAILED');
      expect(viewModel.resultMessage, contains('没有找到 APK'));
    });

    test('install writes OBBs when storage is allowed', () async {
      repository.pickResult = const PickSucceeded(
        PickedFile(name: 'Example.xapk', bytes: 300, path: '/tmp/Example.xapk'),
      );
      repository.inspection = _inspection(
        obbs: const <ObbPart>[ObbPart(file: 'main.obb', bytes: 4096)],
      );
      await viewModel.pickPackage();

      await viewModel.install();
      await _flushAsync();

      expect(repository.calls, contains('install:true'));
      expect(repository.calls, contains('keepScreenOn:true'));
      expect(viewModel.phase, InstallerPhase.installing);
      expect(viewModel.totalBytes, 300);
    });

    test('completing with success ends in the done phase', () async {
      repository.pickResult = const PickSucceeded(
        PickedFile(name: 'Example.xapk', bytes: 300, path: '/tmp/Example.xapk'),
      );
      await viewModel.pickPackage();
      await viewModel.install();

      repository.controller.add(
        const InstallCompleted(
          InstallResult(
            succeeded: true,
            status: 'success',
            message: '安装成功',
          ),
        ),
      );
      await _flushAsync();
      await _flushAsync();

      expect(viewModel.phase, InstallerPhase.done);
      expect(viewModel.percent, 1);
      expect(viewModel.resultMessage, '安装成功');
      expect(repository.calls, contains('keepScreenOn:false'));
    });

    test('completing with failure surfaces the platform message', () async {
      repository.pickResult = const PickSucceeded(
        PickedFile(name: 'Example.xapk', bytes: 300, path: '/tmp/Example.xapk'),
      );
      await viewModel.pickPackage();
      await viewModel.install();

      repository.controller.add(
        const InstallCompleted(
          InstallResult(
            succeeded: false,
            status: 'failure',
            message: 'INSTALL_FAILED_ABORTED',
          ),
        ),
      );
      await _flushAsync();
      await _flushAsync();

      expect(viewModel.phase, InstallerPhase.failed);
      expect(viewModel.resultStatus, 'failure');
      expect(viewModel.resultMessage, 'INSTALL_FAILED_ABORTED');
    });

    test('restored result fills the screen without announcing itself', () async {
      repository.lastResult = const InstallResult(
        succeeded: true,
        status: 'success',
        message: '安装成功',
      );

      await viewModel.refreshLastResult();

      expect(viewModel.phase, InstallerPhase.done);
      expect(viewModel.resultMessage, '安装成功');
      expect(messages, isEmpty);
    });

    test('live result is announced once through the message channel', () async {
      repository.controller.add(
        const InstallCompleted(
          InstallResult(
            succeeded: true,
            status: 'success',
            message: '安装成功',
          ),
        ),
      );
      await _flushAsync();
      await _flushAsync();

      expect(messages, <String>['安装成功']);
    });

    test('progress events update the bar without restarting install', () async {
      await viewModel.install();
      repository.controller.add(
        const InstallProgress(
          stage: InstallStage.session,
          percent: 50,
          file: 'base.apk',
        ),
      );
      await _flushAsync();

      expect(viewModel.percent, 0.5);
      expect(viewModel.progressFile, 'base.apk');
      expect(viewModel.stage, InstallStage.session);
    });

    test('logs are capped at 400 lines', () async {
      for (var i = 0; i < 410; i++) {
        repository.controller.add(
          InstallLog(phase: 'app', message: 'line $i'),
        );
      }
      await _flushAsync();

      expect(viewModel.logs, hasLength(400));
      expect(viewModel.logs.last.$3, 'line 409');
    });

    test('reset clears the session and keeps permissions', () async {
      repository.pickResult = const PickSucceeded(
        PickedFile(name: 'Example.xapk', bytes: 300, path: '/tmp/Example.xapk'),
      );
      await viewModel.pickPackage();

      viewModel.reset();

      expect(viewModel.phase, InstallerPhase.idle);
      expect(viewModel.inspection, isNull);
      expect(viewModel.logs, isEmpty);
      expect(viewModel.percent, 0);
      expect(viewModel.installAllowed, isTrue);
    });

    test('writeObbsOnly asks for storage permission when missing', () async {
      repository.permissions = const PermissionStatus(
        installAllowed: true,
        storageAllowed: false,
      );
      await viewModel.refreshPermissions();

      await viewModel.writeObbsOnly();

      expect(messages, contains('需要「所有文件访问」权限才能写 OBB'));
      expect(repository.calls, contains('openStorageSettings'));
      expect(repository.calls, isNot(contains('writeObbs')));
    });
  });
}
