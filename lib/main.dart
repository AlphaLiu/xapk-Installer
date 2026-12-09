import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'src/home_page.dart';
import 'src/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Palette.bg,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const XapkApp());
}

class XapkApp extends StatelessWidget {
  const XapkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'XAPK 安装器',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const HomePage(),
    );
  }
}
