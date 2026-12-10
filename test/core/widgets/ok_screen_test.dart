import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xapk_installer/core/theme/app_theme.dart';
import 'package:xapk_installer/core/widgets/ok_screen.dart';

void main() {
  testWidgets('a flexible section fills the leftover height', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    const filler = Key('filler');
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: const Scaffold(
          body: OkScreen(
            <Widget>[
              SizedBox(height: 40),
              SizedBox(height: 60),
              // A flexible section must be able to take the leftover height;
              // wrapping sections in Padding makes this throw ParentDataWidget.
              Expanded(child: SizedBox.expand(key: filler)),
            ],
            scrollable: false,
            actions: <Widget>[SizedBox(height: 48)],
          ),
        ),
      ),
    );

    // Any layout exception fails the test through FlutterError.
    final size = tester.getSize(find.byKey(filler));
    expect(size.height, greaterThan(0));
    expect(size.width, greaterThan(0));
  });
}
