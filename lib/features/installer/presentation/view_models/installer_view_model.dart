import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/utils/byte_format.dart';
import '../../domain/entities/device_info_entity.dart';
import '../../domain/entities/install_result_entity.dart';
import '../../domain/entities/inspection_entity.dart';
import '../../domain/entities/installer_event_entity.dart';
import '../../domain/entities/pick_result_entity.dart';
import '../../domain/errors/installer_exception.dart';
import '../../domain/repositories/installer_repository.dart';
import '../installer_messages.dart';

/// Progress/result state of the current install session.
enum InstallerPhase { idle, inspected, installing, done, failed }

/// UI state and presentation logic for the installer screen.
///
/// Never touches `BuildContext`; one-shot UI feedback is exposed through
/// [onMessage] so the view owns SnackBars and clipboard calls.
class InstallerViewModel extends ChangeNotifier {
  InstallerViewModel(this._repository);

  final InstallerRepository _repository;

  /// Transient feedback the view should show (SnackBar).
  void Function(String message)? onMessage;

  InstallerPhase phase = InstallerPhase.idle;
  Inspection? inspection;
  DeviceInfo? device;
  bool installAllowed = false;
  bool storageAllowed = false;
  bool withObbs = true;
  bool busy = false;
  InstallStage stage = InstallStage.import;
  double percent = 0;
  String progressFile = '';
  int totalBytes = 0;
  String resultMessage = '';
  String resultStatus = '';
  bool confirmationBlocked = false;
  String elapsedText = '—';
  final List<(String phase, String time, String message)> logs = [];

  StreamSubscription<InstallerEvent>? _subscription;
  Timer? _confirmRetry;

  /// Retry re-delays for a confirmation page the ROM swallowed silently.
  static const _confirmRetryDelays = [
    Duration(milliseconds: 600),
    Duration(milliseconds: 1500),
    Duration(milliseconds: 3000),
  ];
  int _confirmRetryAttempt = 0;
  DateTime? _installStartedAt;
  bool _disposed = false;

  String get deviceLabel => formatDeviceLabel(device);

  bool get isInstalling => phase == InstallerPhase.installing;

  bool get hasPackage => inspection != null;

  String get progressFileLabel => progressFile;

  String get logsAsText =>
      logs.map((line) => '${line.$2}  ${line.$1.padRight(9)}  ${line.$3}').join('\n');

  /// Subscribes to platform events and loads the initial screen state.
  Future<void> initialize() async {
    _subscription = _repository.events.listen(
      _onEvent,
      onError: (Object error) {
        _log('session', '事件通道异常：$error');
        _notify();
      },
    );
    await _refreshDevice();
    await refreshPermissions();
    await refreshLastResult();
  }

  Future<void> _refreshDevice() async {
    try {
      device = await _repository.getDeviceInfo();
    } on InstallerException catch (error) {
      _log('sys', error.message);
    }
    _notify();
  }

  Future<void> refreshPermissions() async {
    try {
      final status = await _repository.getPermissions();
      installAllowed = status.installAllowed;
      storageAllowed = status.storageAllowed;
    } on InstallerException catch (error) {
      installAllowed = false;
      storageAllowed = false;
      showMessage(error.message);
    }
    _notify();
  }

  Future<void> refreshLastResult() async {
    try {
      final result = await _repository.getLastResult();
      // A restored result already has its own screen; toasting it would repeat
      // "安装成功" every time the shell comes back to the foreground.
      if (result != null) await applyResult(result, announce: false);
    } on InstallerException catch (error) {
      showMessage(error.message);
    }
  }

  Future<void> openInstallSettings() async {
    try {
      await _repository.openInstallSettings();
    } on InstallerException catch (error) {
      showMessage(error.message);
    }
  }

  Future<void> openStorageSettings() async {
    try {
      await _repository.openStorageSettings();
    } on InstallerException catch (error) {
      showMessage(error.message);
    }
  }

  Future<void> pickPackage() async {
    if (busy) return;
    if (!installAllowed) {
      showMessage('请先开启「安装未知应用」权限');
      await openInstallSettings();
      return;
    }
    busy = true;
    _notify();
    try {
      final picked = await _repository.pickPackage();
      switch (picked) {
        case PickCancelled():
          break;
        case PickFailed(:final message):
          _log('app', '导入失败：$message');
          showMessage('导入失败：$message');
        case PickSucceeded(:final file):
          await _inspectPicked(file);
      }
    } on InstallerException catch (error) {
      _log('app', '选文件异常：${error.message}');
      showMessage('选文件异常：${error.message}');
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> _inspectPicked(PickedFile file) async {
    try {
      final inspected = await _repository.inspectPickedPackage();
      final failure = inspected.failureReason ??
          (inspected.splits.isEmpty ? 'XAPK 里没有找到 APK，可能不是有效的安装包' : null);
      inspection = inspected;
      withObbs = true;
      _installStartedAt = null;
      elapsedText = '—';
      percent = 0;
      stage = InstallStage.import;
      progressFile = '';
      resultMessage = '';
      resultStatus = '';
      confirmationBlocked = false;
      logs.clear();
      _log('app', '已导入 ${file.name}（${formatBytes(file.bytes)}）');
      if (failure != null) {
        phase = InstallerPhase.failed;
        resultStatus = 'PARSE_FAILED';
        resultMessage = failure;
      } else {
        phase = InstallerPhase.inspected;
        _log('parse', 'AndroidManifest · ${inspected.splits.length} 个安装包');
        _log('check', '${inspected.packageName ?? '未知包名'} · versionCode ${inspected.versionCode}');
        _log(
          'obb',
          inspected.obbs.isEmpty
              ? '未发现 OBB 数据包'
              : '${inspected.obbs.length} 个数据包 · ${formatBytes(inspected.totalObbBytes)}',
        );
        _log(
          'ready',
          inspected.installed
              ? '可覆盖 ${inspected.installedVersionName ?? ''}（${inspected.installedVersionCode}）'
              : '首次安装，等待确认',
        );
      }
    } on InstallerException catch (error) {
      phase = InstallerPhase.failed;
      resultStatus = 'PARSE_FAILED';
      resultMessage = error.message;
      _log('app', '选文件异常：${error.message}');
      showMessage('选文件异常：${error.message}');
    }
  }

  Future<void> install() async {
    final current = inspection;
    if (current == null || current.splits.isEmpty || busy) return;
    if (!installAllowed) {
      _log('permit', '还没有「安装未知应用」权限，正在打开系统设置');
      await openInstallSettings();
      showMessage('请允许本应用安装其他应用，然后返回');
      return;
    }
    final writeObbs = withObbs && storageAllowed && current.obbs.isNotEmpty;
    busy = true;
    phase = InstallerPhase.installing;
    stage = InstallStage.session;
    percent = 0;
    progressFile = '';
    totalBytes = current.totalApkBytes;
    confirmationBlocked = false;
    _confirmRetry?.cancel();
    _confirmRetryAttempt = 0;
    resultMessage = '';
    resultStatus = '';
    elapsedText = '—';
    _installStartedAt = DateTime.now();
    _notify();
    try {
      await _repository.keepScreenOn(true);
      final obbText = writeObbs ? ' + ${current.obbs.length} 个 OBB' : '';
      _log('installer', '提交会话：${current.splits.length} 个 APK$obbText');
      await _repository.install(writeObbs: writeObbs);
    } on InstallerException catch (error) {
      phase = InstallerPhase.failed;
      resultStatus = 'INSTALL_FAILED';
      resultMessage = error.message;
      _log('result', '安装调用失败：${error.message}');
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> writeObbsOnly() async {
    if (busy) return;
    if (!storageAllowed) {
      showMessage('需要「所有文件访问」权限才能写 OBB');
      await openStorageSettings();
      return;
    }
    busy = true;
    _notify();
    try {
      await _repository.writeObbs();
      _log('obbs', 'OBB 已写入设备');
      showMessage('OBB 已写入设备');
    } on InstallerException catch (error) {
      showMessage(error.message);
    } finally {
      busy = false;
      _notify();
    }
  }

  Future<void> launchApp() async {
    final packageName = inspection?.packageName;
    if (packageName == null || packageName.isEmpty) return;
    try {
      final launched = await _repository.launch(packageName);
      if (!launched) showMessage('系统没有找到可启动的界面');
    } on InstallerException catch (error) {
      showMessage(error.message);
    }
  }

  void setWithObbs(bool value) {
    withObbs = value;
    _notify();
  }

  void reset() {
    _confirmRetry?.cancel();
    _confirmRetryAttempt = 0;
    phase = InstallerPhase.idle;
    inspection = null;
    busy = false;
    stage = InstallStage.import;
    percent = 0;
    progressFile = '';
    totalBytes = 0;
    resultMessage = '';
    resultStatus = '';
    confirmationBlocked = false;
    elapsedText = '—';
    _installStartedAt = null;
    logs.clear();
    _notify();
  }

  Future<void> applyResult(InstallResult result, {bool announce = true}) async {
    try {
      await _repository.keepScreenOn(false);
    } on InstallerException catch (_) {
      // Keeping the screen on is best effort; never hide the result for it.
    }
    final startedAt = _installStartedAt;
    if (startedAt != null) {
      elapsedText = formatDuration(DateTime.now().difference(startedAt));
    }
    resultStatus = result.status;
    resultMessage = result.message.isEmpty
        ? (result.succeeded ? '安装成功' : '安装失败')
        : result.message;
    phase = result.succeeded ? InstallerPhase.done : InstallerPhase.failed;
    if (result.succeeded) {
      percent = 1;
      stage = InstallStage.obbs;
    }
    await refreshPermissions();
    final dedupeKey = resultMessage.length > 60
        ? resultMessage.substring(0, 60)
        : resultMessage;
    final alreadyLogged = dedupeKey.isNotEmpty &&
        logs.isNotEmpty &&
        logs.last.$3.contains(dedupeKey);
    if (!alreadyLogged) _log('result', resultMessage);
    if (announce) showMessage(resultMessage);
    _notify();
  }

  void _onEvent(InstallerEvent event) {
    if (_disposed) return;
    switch (event) {
      case InstallProgress(
          stage: final nextStage,
          percent: final nextPercent,
          file: final file,
        ):
        stage = nextStage;
        percent = (nextPercent / 100).clamp(0.0, 1.0);
        progressFile = file;
        if (phase != InstallerPhase.installing) {
          phase = InstallerPhase.installing;
        }
      case InstallLog(:final phase, :final message):
        _log(phase, message);
      case InstallConfirmationBlocked(:final blocked):
        confirmationBlocked = blocked;
        if (blocked) {
          _log('permit', '系统确认页没有弹出，正在从当前界面重试');
          _confirmRetryAttempt = 0;
          _scheduleConfirmRetry();
        } else {
          _confirmRetryAttempt = 0;
          _confirmRetry?.cancel();
        }
      case InstallCompleted(:final result):
        unawaited(applyResult(result));
    }
    _notify();
  }

  /// ROM may swallow a background activity start without raising anything, so a
  /// single retry is not enough: try a few times with growing delays.
  void _scheduleConfirmRetry() {
    if (_disposed) return;
    if (_confirmRetryAttempt >= _confirmRetryDelays.length) {
      _log('permit', '系统仍然没有弹出确认页，检查「后台弹出界面」权限后再试');
      return;
    }
    final delay = _confirmRetryDelays[_confirmRetryAttempt++];
    _confirmRetry?.cancel();
    _confirmRetry = Timer(delay, () async {
      if (_disposed) return;
      var shown = false;
      try {
        shown = await _repository.retryConfirmation();
      } on InstallerException catch (_) {
        shown = false;
      }
      if (_disposed) return;
      if (shown) {
        _confirmRetryAttempt = 0;
        confirmationBlocked = false;
        _log('permit', '系统安装确认页已重新弹出');
        _notify();
      } else {
        _scheduleConfirmRetry();
      }
    });
  }

  void _log(String phase, String message) {
    if (_disposed) return;
    logs.add((normalizeLogPhase(phase), formatClock(DateTime.now()), message));
    if (logs.length > 400) logs.removeAt(0);
  }

  void showMessage(String message) {
    if (_disposed) return;
    onMessage?.call(message);
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    _confirmRetry?.cancel();
    _repository.keepScreenOn(false).ignore();
    super.dispose();
  }
}
