import 'package:flutter/services.dart';

import '../../domain/entities/device_info_entity.dart';
import '../../domain/entities/install_result_entity.dart';
import '../../domain/entities/inspection_entity.dart';
import '../../domain/entities/installer_event_entity.dart';
import '../../domain/entities/permission_status_entity.dart';
import '../../domain/entities/pick_result_entity.dart';
import '../../domain/errors/installer_exception.dart';
import '../../domain/repositories/installer_repository.dart';
import '../datasources/installer_platform_data_source.dart';
import '../models/inspection_model.dart';

/// Translates platform payloads into domain entities and domain errors.
class InstallerRepositoryImpl implements InstallerRepository {
  InstallerRepositoryImpl(this._dataSource);

  final InstallerPlatformDataSource _dataSource;

  @override
  Stream<InstallerEvent> get events => _dataSource.events
      .map(_eventFrom)
      .where((InstallerEvent? event) => event != null)
      .cast<InstallerEvent>();

  @override
  Future<DeviceInfo> getDeviceInfo() => _guard('读取设备信息', () async {
        final map = await _dataSource.deviceInfo();
        return DeviceInfo(
          release: (map['release'] ?? map['android'])?.toString(),
          sdk: (map['sdk'] as num?)?.toInt(),
        );
      });

  @override
  Future<PermissionStatus> getPermissions() => _guard('读取权限状态', () async {
        final map = await _dataSource.permissions();
        return PermissionStatus(
          installAllowed:
              map['installAllowed'] == true || map['install'] == true,
          storageAllowed:
              map['storageAllowed'] == true || map['storage'] == true,
        );
      });

  @override
  Future<void> openInstallSettings() =>
      _guard('打开安装权限设置', _dataSource.openInstallSettings);

  @override
  Future<void> openStorageSettings() =>
      _guard('打开存储权限设置', _dataSource.openStorageSettings);

  @override
  Future<PickResult> pickPackage() => _guard('选择文件', () async {
        final map = await _dataSource.pick();
        final error = map['error']?.toString();
        if (error != null && error.isNotEmpty) return PickFailed(error);
        if (map['cancelled'] == true) return const PickCancelled();
        return PickSucceeded(
          PickedFile(
            name: map['name']?.toString() ?? '',
            bytes: (map['bytes'] as num?)?.toInt() ?? 0,
            path: map['path']?.toString() ?? '',
          ),
        );
      });

  @override
  Future<Inspection> inspectPickedPackage() =>
      _guard('解析安装包', () async {
        final map = await _dataSource.inspect();
        return InspectionModel.fromMap(map).toEntity();
      });

  @override
  Future<void> install({required bool writeObbs}) =>
      _guard('提交安装', () => _dataSource.install(obbs: writeObbs));

  @override
  Future<void> writeObbs() => _guard('写入 OBB', () async {
        final map = await _dataSource.writeObbs();
        if (map['ok'] == false) {
          final reason = map['reason']?.toString() ?? '未知原因';
          throw InstallerException('写入 OBB 失败：$reason');
        }
      });

  @override
  Future<bool> launch(String packageName) =>
      _guard('启动应用', () => _dataSource.launch(packageName));

  @override
  Future<InstallResult?> getLastResult() => _guard('读取安装结果', () async {
        final map = await _dataSource.lastResult();
        if (map == null) return null;
        final status = (map['status'] ?? '').toString();
        return InstallResult(
          succeeded: status == 'success',
          status: status,
          message: (map['message'] ?? '').toString(),
        );
      });

  @override
  Future<bool> retryConfirmation() =>
      _guard('重试系统确认', _dataSource.retryConfirm);

  @override
  Future<void> keepScreenOn(bool on) =>
      _guard('设置屏幕常亮', () => _dataSource.keepScreen(on: on));

  InstallerEvent? _eventFrom(Map<String, dynamic> raw) {
    return switch (raw['type']) {
      'progress' => InstallProgress(
          stage: _stageFrom((raw['phase'] ?? '').toString()),
          percent: (raw['percent'] as num?)?.toDouble() ?? 0,
          file: (raw['file'] ?? '').toString(),
        ),
      'log' => InstallLog(
          phase: (raw['phase'] ?? 'app').toString(),
          message: (raw['message'] ?? '').toString(),
        ),
      'confirm' => InstallConfirmationBlocked(blocked: raw['blocked'] == true),
      'result' => InstallCompleted(
          InstallResult(
            succeeded: raw['status'] == 'success',
            status: (raw['status'] ?? '').toString(),
            message: (raw['message'] ?? '').toString(),
          ),
        ),
      _ => null,
    };
  }

  static InstallStage _stageFrom(String phase) => switch (phase) {
        'import' => InstallStage.import,
        'extract' => InstallStage.extract,
        'session' => InstallStage.session,
        'obbs' => InstallStage.obbs,
        _ => InstallStage.unknown,
      };

  Future<T> _guard<T>(String action, Future<T> Function() body) async {
    try {
      return await body();
    } on InstallerException {
      rethrow;
    } on PlatformException catch (error) {
      throw InstallerException('$action失败：${error.message ?? error.code}');
    } on MissingPluginException {
      throw InstallerException('$action失败：当前设备不支持该操作');
    } catch (_) {
      throw InstallerException('$action失败');
    }
  }
}
