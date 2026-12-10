import '../domain/entities/device_info_entity.dart';
import '../domain/entities/installer_event_entity.dart';

/// Chinese description of an installer pipeline stage.
String stageLabel(InstallStage stage) => switch (stage) {
      InstallStage.import => '导入文件',
      InstallStage.extract => '解包 split APK',
      InstallStage.session => '写入安装会话',
      InstallStage.obbs => '写入 OBB',
      InstallStage.unknown => '处理中',
    };

/// Android version line under the app title.
String formatDeviceLabel(DeviceInfo? info) {
  if (info == null || !info.isKnown) return 'Android · 未知版本';
  return 'Android ${info.release} · SDK ${info.sdk}';
}

/// Normalizes native log phases for display: long phases map to short tags.
String normalizeLogPhase(String phase) => switch (phase) {
      'installer' => 'session',
      'permit' => 'perm',
      _ => phase.toUpperCase(),
    };

/// Wall-clock stamp for a log line, e.g. `14:03:27`.
String formatClock(DateTime time) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(time.hour)}:${two(time.minute)}:${two(time.second)}';
}

/// Duration summary used on the result screen.
String formatDuration(Duration duration) {
  if (duration.inSeconds < 60) {
    return '${(duration.inMilliseconds / 1000).toStringAsFixed(1)} s';
  }
  return '${duration.inMinutes} 分 ${duration.inSeconds % 60} 秒';
}

/// Short diagnostic code for a failed install.
String failureCode(String status, String message) {
  if (message.contains('ABORTED')) return 'INSTALL_FAILED_ABORTED';
  if (message.contains('NO_MATCHING_ABIS')) {
    return 'INSTALL_FAILED_NO_MATCHING_ABIS';
  }
  if (message.contains('CONFLICT') || message.contains('UPDATE_INCOMPATIBLE')) {
    return 'INSTALL_FAILED_UPDATE_INCOMPATIBLE';
  }
  if (message.contains('INCOMPATIBLE')) {
    return 'INSTALL_FAILED_INCOMPATIBLE';
  }
  return status.isEmpty ? 'INSTALL_FAILED' : status.toUpperCase();
}

/// Headline for a failed install.
String failureTitle(String message) {
  if (message.contains('ABORTED')) return '用户拒绝了本次安装';
  if (message.contains('NO_MATCHING_ABIS')) return '与当前设备不兼容';
  if (message.contains('UPDATE_INCOMPATIBLE')) return '签名冲突，需要先卸载';
  if (message.contains('INCOMPATIBLE')) return '系统版本或架构不匹配';
  return message.isEmpty ? '安装没有完成' : message;
}

/// Actionable hint below the failure headline.
String failureAdvice(String message) {
  if (message.contains('ABORTED')) {
    return '允许「后台弹出界面」后重试；或在系统弹窗里点「安装」而不是返回。';
  }
  if (message.contains('NO_MATCHING_ABIS')) {
    return '这个包只带了别的 CPU 架构（如 armeabi-v7a），模拟器或本机装不上。';
  }
  if (message.contains('UPDATE_INCOMPATIBLE')) {
    return '已安装的应用签名不同。先卸载旧版，再装这个包。';
  }
  return '可以点上面的日志「复制」把原文发出来，便于定位。';
}

/// Whether the failure looks like a ROM/confirmation-page block.
bool isRomBlocked(String message, bool confirmationBlocked) =>
    confirmationBlocked ||
    message.contains('ABORTED') ||
    message.contains('BLOCKED');
