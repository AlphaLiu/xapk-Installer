import 'package:material_ui/material_ui.dart';

import 'theme_mode_store.dart';

/// App-level theme state: follow system / light / dark, persisted across launches.
class ThemeViewModel extends ChangeNotifier {
  ThemeViewModel(this._store);

  final ThemeModeStore _store;

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  String get label => switch (_mode) {
        ThemeMode.system => '跟随系统',
        ThemeMode.light => '浅色',
        ThemeMode.dark => '深色',
      };

  IconData get icon => switch (_mode) {
        ThemeMode.system => Icons.brightness_auto_outlined,
        ThemeMode.light => Icons.light_mode_outlined,
        ThemeMode.dark => Icons.dark_mode_outlined,
      };

  Future<void> load() async {
    final saved = await _store.read();
    if (saved == null || saved == _mode) return;
    _mode = saved;
    notifyListeners();
  }

  Future<void> setMode(ThemeMode mode) async {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
    await _store.write(mode);
  }

  Future<void> cycle() => setMode(switch (_mode) {
        ThemeMode.system => ThemeMode.light,
        ThemeMode.light => ThemeMode.dark,
        ThemeMode.dark => ThemeMode.system,
      });
}
