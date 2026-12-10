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
  if (message.contains('确认弹窗没有弹出')) return '安装弹窗被系统拦截';
  if (message.contains('安装被取消')) return '用户取消了本次安装';
  if (message.contains('存储空间不足')) return '存储空间不足';
  if (message.contains('被系统阻止')) return '被系统或安全应用拦截';
  if (message.contains('ABORTED')) return '安装被中断';
  if (message.contains('NO_MATCHING_ABIS')) return '与当前设备不兼容';
  if (message.contains('UPDATE_INCOMPATIBLE')) return '签名冲突，需要先卸载';
  if (message.contains('INCOMPATIBLE')) return '系统版本或架构不匹配';
  return message.isEmpty ? '安装没有完成' : message;
}

/// Actionable hint below the failure headline.
String failureAdvice(String message) {
  if (message.contains('确认弹窗没有弹出')) {
    return '给本应用打开「后台弹出界面」和「悬浮窗」后重试；小米/红米还要在开发者选项里打开「USB 安装」。';
  }
  if (message.contains('安装被取消')) {
    return '重新发起安装即可；若反复被取消，检查是否误触了返回键，或系统把弹窗自动收起了。';
  }
  if (message.contains('存储空间不足')) {
    return '清出和安装包差不多大的空间再试：解包时缓存目录会再存一份。';
  }
  if (message.contains('被系统阻止')) {
    return '关闭厂商的纯净模式/应用净化，再允许本应用安装未知应用。';
  }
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

/// Whether the user (not the system) cancelled the confirm dialog.
bool isUserCancelled(String message) => message.contains('安装被取消');

/// One-line explanation shown under the failure headline.
String failureLede(String message, bool blockedByRom) {
  if (blockedByRom) return '系统没有弹出安装确认页，多半是后台弹窗被限制。';
  if (isUserCancelled(message)) return '你在系统弹窗里点了取消，重新装一次就好。';
  return '系统拒绝了这个安装，原因见下。';
}

/// Whether the failure looks like a ROM/confirmation-page block.
bool isRomBlocked(String message, bool confirmationBlocked) {
  // A cancel means the dialog was actually on screen, so the ROM is not in
  // the way; reporting it as a block would send the user after a wrong fix.
  if (isUserCancelled(message)) return false;
  return confirmationBlocked ||
      message.contains('确认弹窗没有弹出') ||
      message.contains('ABORTED') ||
      message.contains('BLOCKED');
}
