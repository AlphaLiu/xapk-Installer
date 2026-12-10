import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:xapk_installer/core/theme/app_theme.dart';
import 'package:xapk_installer/core/widgets/ok_toast.dart';

void main() {
  /// Hosts a page whose action button sits in the thumb zone, like OkScreen,
  /// and reports a context that lives under the app's Overlay.
  Future<BuildContext> pumpPage(WidgetTester tester) async {
    late BuildContext pageContext;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildLightTheme(),
        home: Builder(
          builder: (BuildContext context) {
            pageContext = context;
            return Scaffold(
              body: Column(
                children: <Widget>[
                  const SizedBox(height: 52),
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: FilledButton(
                        onPressed: () {},
                        child: const Text('安装到设备'),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
    return pageContext;
  }

  testWidgets('shows above the action buttons and clears itself',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final context = await pumpPage(tester);

    showOkToast(context, '日志已复制');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('日志已复制'), findsOneWidget);
    final toast = tester.getRect(find.text('日志已复制'));
    final action = tester.getRect(find.text('安装到设备'));
    expect(toast.bottom, lessThan(action.top));

    // Lifetime: fade in + hold, then the fade out needs a few more frames.
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.text('日志已复制'), findsNothing);
  });

  testWidgets('a newer message replaces the visible one', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final context = await pumpPage(tester);

    showOkToast(context, '第一条');
    await tester.pump();
    showOkToast(context, '第二条');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('第一条'), findsNothing);
    expect(find.text('第二条'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  });

  testWidgets('a toast also replaces one that is already fading', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    final context = await pumpPage(tester);

    showOkToast(context, '第一条');
    await tester.pump();
    // Far enough in that the old toast is already fading out.
    await tester.pump(const Duration(milliseconds: 2100));
    showOkToast(context, '第二条');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    expect(find.text('第一条'), findsNothing);
    expect(find.text('第二条'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
  });
}

