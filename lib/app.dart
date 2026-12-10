import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_view_model.dart';
import 'features/installer/domain/repositories/installer_repository.dart';

/// App root: wires the theme controller and the route table.
class XapkInstallerApp extends StatelessWidget {
  const XapkInstallerApp({
    super.key,
    required this.repository,
    required this.themeViewModel,
  });

  final InstallerRepository repository;
  final ThemeViewModel themeViewModel;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeViewModel,
      builder: (BuildContext context, Widget? child) {
        return MaterialApp(
          title: 'XAPK 安装器',
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: themeViewModel.mode,
          themeAnimationDuration: const Duration(milliseconds: 240),
          themeAnimationCurve: Curves.easeOutCubic,
          initialRoute: AppRoutes.installer,
          routes: buildAppRoutes(
            repository: repository,
            themeViewModel: themeViewModel,
          ),
          builder: (BuildContext context, Widget? child) {
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: buildSystemOverlayStyle(context),
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}
