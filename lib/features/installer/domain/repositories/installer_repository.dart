import '../entities/device_info_entity.dart';
import '../entities/install_result_entity.dart';
import '../entities/inspection_entity.dart';
import '../entities/installer_event_entity.dart';
import '../entities/permission_status_entity.dart';
import '../entities/pick_result_entity.dart';

/// Contract the presentation layer uses to drive the native installer.
abstract interface class InstallerRepository {
  /// Progress/log/confirmation/result events emitted by the platform.
  Stream<InstallerEvent> get events;

  Future<DeviceInfo> getDeviceInfo();

  Future<PermissionStatus> getPermissions();

  Future<void> openInstallSettings();

  Future<void> openStorageSettings();

  Future<PickResult> pickPackage();

  Future<Inspection> inspectPickedPackage();

  /// Hands the picked package to the system installer.
  Future<void> install({required bool writeObbs});

  Future<void> writeObbs();

  Future<bool> launch(String packageName);

  /// Result of the most recent session, restored after a cold start or resume.
  Future<InstallResult?> getLastResult();

  Future<bool> retryConfirmation();

  Future<void> keepScreenOn(bool on);
}
