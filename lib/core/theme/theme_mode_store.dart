import 'package:material_ui/material_ui.dart';

/// Persists the user's theme choice so presentation state never touches a
/// platform plugin directly.
abstract interface class ThemeModeStore {
  /// Returns the saved mode, or `null` when the user never picked one.
  Future<ThemeMode?> read();

  Future<void> write(ThemeMode mode);
}
