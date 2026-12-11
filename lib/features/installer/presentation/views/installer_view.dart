import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/ok_colors.dart';
import '../../../../core/theme/theme_view_model.dart';
import '../../../../core/widgets/ok_theme_button.dart';
import '../../../../core/widgets/ok_toast.dart';
import '../../../../core/widgets/ok_top_bar.dart';
import '../../domain/repositories/installer_repository.dart';
import '../installer_messages.dart';
import '../view_models/installer_view_model.dart';
import 'installer_gate_view.dart';
import 'installer_idle_view.dart';
import 'installer_inspect_view.dart';
import 'installer_installing_view.dart';
import 'installer_result_view.dart';

/// Installer feature page: owns the view model and switches between phases.
class InstallerView extends StatefulWidget {
  const InstallerView({
    super.key,
    required this.repository,
    required this.themeViewModel,
  });

  final InstallerRepository repository;
  final ThemeViewModel themeViewModel;

  @override
  State<InstallerView> createState() => _InstallerViewState();
}

class _InstallerViewState extends State<InstallerView>
    with WidgetsBindingObserver {
  late final InstallerViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = InstallerViewModel(widget.repository)..onMessage = _showMessage;
    _viewModel.initialize();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _viewModel.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _viewModel.refreshPermissions();
    // Only a result that landed while the app was away needs recovering here.
    // Replaying an older one would toast the last success on every app switch.
    if (_viewModel.isInstalling) _viewModel.refreshLastResult();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    showOkToast(context, message);
  }

  Future<void> _copyLogs() async {
    if (_viewModel.logs.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: _viewModel.logsAsText));
    _viewModel.showMessage('日志已复制');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ok;
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (BuildContext context, Widget? child) {
        final phase = _viewModel.phase;
        final returnsHome = _screenReturnsHome(phase);
        return Scaffold(
          backgroundColor: c.bg,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                OkTopBar(
                  title: 'XAPK 安装器',
                  subtitle: _viewModel.deviceLabel,
                  onBack: returnsHome ? null : _viewModel.reset,
                  trailing: OkThemeButton(controller: widget.themeViewModel),
                ),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    child: KeyedSubtree(
                      key: ValueKey<InstallerPhase>(phase),
                      child: _screenFor(phase),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Whether the screen for [phase] already ends with an action that leads back
  /// to the first screen.
  ///
  /// The header arrow is hidden then: two escapes that do the same thing make a
  /// screen look unsure about where it leads. Keep this in sync with the action
  /// lists in the views; `installer_view_test.dart` pins the pairing.
  bool _screenReturnsHome(InstallerPhase phase) {
    return switch (phase) {
      // The first screen itself, including the gate variant shown before the
      // install permission is granted.
      InstallerPhase.idle => true,
      // "完成" resets the session.
      InstallerPhase.done => true,
      // "换一个安装包" resets before picking — except when the ROM swallowed the
      // confirm dialog, where that slot offers system settings instead.
      InstallerPhase.failed => !isRomBlocked(
          _viewModel.resultMessage,
          _viewModel.confirmationBlocked,
        ),
      // Review and progress screens only offer forward moves.
      InstallerPhase.inspected || InstallerPhase.installing => false,
    };
  }

  Widget _screenFor(InstallerPhase phase) {
    final viewModel = _viewModel;
    return switch (phase) {
      InstallerPhase.idle => viewModel.installAllowed
          ? InstallerIdleView(viewModel: viewModel)
          : InstallerGateView(viewModel: viewModel),
      InstallerPhase.inspected => InstallerInspectView(
          viewModel: viewModel,
          onCopyLogs: _copyLogs,
        ),
      InstallerPhase.installing => InstallerInstallingView(
          viewModel: viewModel,
          onCopyLogs: _copyLogs,
        ),
      InstallerPhase.done => InstallerResultView(
          viewModel: viewModel,
          success: true,
          onCopyLogs: _copyLogs,
        ),
      InstallerPhase.failed => InstallerResultView(
          viewModel: viewModel,
          success: false,
          onCopyLogs: _copyLogs,
        ),
    };
  }
}
