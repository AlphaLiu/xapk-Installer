import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xapk_installer/core/theme/theme_mode_store.dart';
import 'package:xapk_installer/core/theme/theme_view_model.dart';

class _FakeThemeModeStore implements ThemeModeStore {
  ThemeMode? saved;
  int writes = 0;

  @override
  Future<ThemeMode?> read() async => saved;

  @override
  Future<void> write(ThemeMode mode) async {
    saved = mode;
    writes++;
  }
}

void main() {
  group('ThemeViewModel', () {
    test('defaults to system mode', () {
      final viewModel = ThemeViewModel(_FakeThemeModeStore());
      expect(viewModel.mode, ThemeMode.system);
      expect(viewModel.label, '跟随系统');
    });

    test('load applies the saved mode', () async {
      final store = _FakeThemeModeStore()..saved = ThemeMode.dark;
      final viewModel = ThemeViewModel(store);

      await viewModel.load();

      expect(viewModel.mode, ThemeMode.dark);
      expect(viewModel.icon, Icons.dark_mode_outlined);
    });

    test('setMode notifies listeners and persists', () async {
      final store = _FakeThemeModeStore();
      final viewModel = ThemeViewModel(store);
      var notifications = 0;
      viewModel.addListener(() => notifications++);

      await viewModel.setMode(ThemeMode.light);

      expect(viewModel.mode, ThemeMode.light);
      expect(notifications, 1);
      expect(store.saved, ThemeMode.light);
    });

    test('cycle walks system, light, dark and back', () async {
      final viewModel = ThemeViewModel(_FakeThemeModeStore());

      await viewModel.cycle();
      expect(viewModel.mode, ThemeMode.light);

      await viewModel.cycle();
      expect(viewModel.mode, ThemeMode.dark);

      await viewModel.cycle();
      expect(viewModel.mode, ThemeMode.system);
    });
  });
}
