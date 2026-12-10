import 'package:material_ui/material_ui.dart';

import 'core/theme/theme_view_model.dart';
import 'features/installer/domain/repositories/installer_repository.dart';
import 'features/installer/presentation/views/installer_view.dart';

/// Route identifiers. Keep every path here so navigation has one source.
abstract final class AppRoutes {
  static const String installer = '/';
}

/// Composition root for the route table: builds screens from their dependencies.
Map<String, WidgetBuilder> buildAppRoutes({
  required InstallerRepository repository,
  required ThemeViewModel themeViewModel,
}) {
  return <String, WidgetBuilder>{
    AppRoutes.installer: (_) => InstallerView(
          repository: repository,
          themeViewModel: themeViewModel,
        ),
  };
}
