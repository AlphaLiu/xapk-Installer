import 'package:flutter_test/flutter_test.dart';
import 'package:xapk_installer/features/installer/domain/entities/device_info_entity.dart';
import 'package:xapk_installer/features/installer/domain/entities/installer_event_entity.dart';
import 'package:xapk_installer/features/installer/presentation/installer_messages.dart';

void main() {
  group('stageLabel', () {
    test('covers every stage', () {
      expect(stageLabel(InstallStage.import), '导入文件');
      expect(stageLabel(InstallStage.extract), '解包 split APK');
      expect(stageLabel(InstallStage.session), '写入安装会话');
      expect(stageLabel(InstallStage.obbs), '写入 OBB');
      expect(stageLabel(InstallStage.unknown), '处理中');
    });
  });

  group('formatDeviceLabel', () {
    test('describes unknown devices', () {
      expect(formatDeviceLabel(null), 'Android · 未知版本');
      expect(formatDeviceLabel(const DeviceInfo()), 'Android · 未知版本');
    });

    test('formats known devices', () {
      expect(
        formatDeviceLabel(const DeviceInfo(release: '14', sdk: 34)),
        'Android 14 · SDK 34',
      );
    });
  });

  group('normalizeLogPhase', () {
    test('shortens long native phases and uppercases the rest', () {
      expect(normalizeLogPhase('installer'), 'session');
      expect(normalizeLogPhase('permit'), 'perm');
      expect(normalizeLogPhase('app'), 'APP');
      expect(normalizeLogPhase('session'), 'SESSION');
    });
  });

  group('formatClock', () {
    test('pads every field to two digits', () {
      expect(formatClock(DateTime(2026, 1, 2, 3, 4, 5)), '03:04:05');
      expect(formatClock(DateTime(2026, 1, 2, 13, 30, 0)), '13:30:00');
    });
  });

  group('formatDuration', () {
    test('uses seconds below a minute', () {
      expect(formatDuration(const Duration(milliseconds: 4500)), '4.5 s');
    });

    test('uses minutes and seconds above a minute', () {
      expect(
        formatDuration(const Duration(minutes: 1, seconds: 30)),
        '1 分 30 秒',
      );
    });
  });

  group('failure mapping', () {
    test('maps the known platform reasons', () {
      expect(failureCode('', 'INSTALL_FAILED_ABORTED'), 'INSTALL_FAILED_ABORTED');
      expect(
        failureCode('', 'INSTALL_FAILED_NO_MATCHING_ABIS'),
        'INSTALL_FAILED_NO_MATCHING_ABIS',
      );
      expect(
        failureCode('', 'INSTALL_FAILED_UPDATE_INCOMPATIBLE'),
        'INSTALL_FAILED_UPDATE_INCOMPATIBLE',
      );
      expect(failureCode('', 'INSTALL_FAILED_INCOMPATIBLE'), 'INSTALL_FAILED_INCOMPATIBLE');
      expect(failureCode('', 'INSTALL_FAILED_CONFLICT'), 'INSTALL_FAILED_UPDATE_INCOMPATIBLE');
      expect(failureCode('', 'something else'), 'INSTALL_FAILED');
    });

    test('produces readable titles and advice', () {
      expect(failureTitle('INSTALL_FAILED_ABORTED'), '安装被中断');
      expect(failureTitle(''), '安装没有完成');
      expect(
        failureAdvice('INSTALL_FAILED_ABORTED'),
        contains('后台弹出界面'),
      );
      expect(
        failureAdvice('INSTALL_FAILED_UPDATE_INCOMPATIBLE'),
        contains('卸载'),
      );
    });

    test('separates a swallowed dialog from a real cancel', () {
      const swallowed = '安装确认弹窗没有弹出（ABORTED 3）';
      const cancelled = '安装被取消（ABORTED 3）';

      expect(failureTitle(swallowed), '安装弹窗被系统拦截');
      expect(failureAdvice(swallowed), contains('后台弹出界面'));
      expect(failureCode('failure', swallowed), 'INSTALL_FAILED_ABORTED');

      expect(failureTitle(cancelled), '用户取消了本次安装');
      expect(failureAdvice(cancelled), contains('重新发起安装'));
    });

    test('keeps a real cancel out of the ROM-block story', () {
      const cancelled = '安装被取消（ABORTED 3）';
      const swallowed = '安装确认弹窗没有弹出（ABORTED 3）';

      expect(isUserCancelled(cancelled), isTrue);
      expect(isRomBlocked(cancelled, false), isFalse);
      expect(isRomBlocked(swallowed, false), isTrue);
      expect(failureLede(cancelled, isRomBlocked(cancelled, false)), contains('点了取消'));
      expect(
        failureLede(swallowed, isRomBlocked(swallowed, false)),
        contains('后台弹窗'),
      );
      expect(failureLede('INSTALL_FAILED_NO_MATCHING_ABIS', false), contains('原因见下'));
    });

    test('explains storage and platform blocks', () {
      expect(
        failureTitle('存储空间不足：解包需要约 1.2 GB'),
        '存储空间不足',
      );
      expect(
        failureTitle('被系统阻止（BLOCKED 4）'),
        '被系统或安全应用拦截',
      );
      expect(
        failureAdvice('被系统阻止（BLOCKED 4）'),
        contains('纯净模式'),
      );
    });

    test('detects ROM confirmation blocks', () {
      expect(isRomBlocked('anything', true), isTrue);
      expect(isRomBlocked('INSTALL_FAILED_ABORTED', false), isTrue);
      expect(isRomBlocked('BLOCKED_BY_ROM', false), isTrue);
      expect(isRomBlocked('INSTALL_SUCCEEDED', false), isFalse);
    });  });
}
