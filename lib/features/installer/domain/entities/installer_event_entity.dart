import 'install_result_entity.dart';

/// Pipeline stage reported by the native installer.
enum InstallStage { import, extract, session, obbs, unknown }

/// Events pushed by the platform while a package is being imported/installed.
sealed class InstallerEvent {
  const InstallerEvent();
}

final class InstallProgress extends InstallerEvent {
  const InstallProgress({
    required this.stage,
    required this.percent,
    this.file = '',
  });

  final InstallStage stage;

  /// Percent in the `0..100` range as reported by the platform.
  final double percent;

  /// File currently being written; short name is shown under the bar.
  final String file;
}

final class InstallLog extends InstallerEvent {
  const InstallLog({required this.phase, required this.message});

  final String phase;
  final String message;
}

final class InstallConfirmationBlocked extends InstallerEvent {
  const InstallConfirmationBlocked({required this.blocked});

  final bool blocked;
}

final class InstallCompleted extends InstallerEvent {
  const InstallCompleted(this.result);

  final InstallResult result;
}
