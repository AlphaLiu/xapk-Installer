import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'src/home_page.dart';
import 'src/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const XapkInstallerApp());
}

class XapkInstallerApp extends StatefulWidget {
  const XapkInstallerApp({super.key});

  @override
  State<XapkInstallerApp> createState() => _XapkInstallerAppState();
}

class _XapkInstallerAppState extends State<XapkInstallerApp> {
  final ThemeController _theme = ThemeController();

  @override
  void initState() {
    super.initState();
    _theme.load();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _theme,
      builder: (BuildContext context, Widget? _) {
        return MaterialApp(
          title: 'XAPK 安装器',
          debugShowCheckedModeBanner: false,
          theme: buildLightTheme(),
          darkTheme: buildDarkTheme(),
          themeMode: _theme.mode,
          themeAnimationDuration: const Duration(milliseconds: 240),
          themeAnimationCurve: Curves.easeOutCubic,
          builder: (BuildContext context, Widget? child) {
            final dark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                statusBarBrightness: dark ? Brightness.dark : Brightness.light,
                systemNavigationBarColor:
                    Theme.of(context).extension<OkColors>()!.bg,
                systemNavigationBarIconBrightness:
                    dark ? Brightness.light : Brightness.dark,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: HomePage(themeController: _theme),
        );
      },
    );
  }
}
