import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/theme/shared_preferences_theme_mode_store.dart';
import 'core/theme/theme_view_model.dart';
import 'features/installer/data/datasources/installer_platform_data_source.dart';
import 'features/installer/data/repositories/installer_repository_impl.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final themeViewModel =
      ThemeViewModel(SharedPreferencesThemeModeStore());
  await themeViewModel.load();

  final repository = InstallerRepositoryImpl(InstallerPlatformDataSource());
  runApp(
    XapkInstallerApp(repository: repository, themeViewModel: themeViewModel),
  );
}
