import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// `Brook.changeTheme` shows the theme it is given: in an app with a
/// `darkTheme`, a light theme set while the dark one showed did nothing.
void main() {
  tearDown(Brook.reset);

  late BuildContext ctx;
  const lightColor = Color(0xFF111111);
  const darkColor = Color(0xFF222222);
  const newColor = Color(0xFF333333);

  ThemeData theme(Brightness brightness, Color primary) =>
      ThemeData(brightness: brightness, primaryColor: primary);
  final newLight = theme(Brightness.light, newColor);
  final newDark = theme(Brightness.dark, newColor);

  // The same instances each time: a rebuild with other themes applies them.
  final appLight = theme(Brightness.light, lightColor);
  final appDark = theme(Brightness.dark, darkColor);
  Widget app({ThemeMode mode = ThemeMode.system, bool withDark = true}) =>
      BrookApp(
        theme: appLight,
        darkTheme: withDark ? appDark : null,
        themeMode: mode,
        home: Builder(
          builder: (context) {
            ctx = context;
            return const SizedBox();
          },
        ),
      );

  void device(WidgetTester tester, Brightness brightness) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  void expectShown(Brightness brightness, Color primary) {
    expect(Theme.of(ctx).brightness, brightness);
    expect(Theme.of(ctx).primaryColor, primary);
  }

  testWidgets('a light theme shows in dark mode', (tester) async {
    await tester.pumpWidget(app(mode: ThemeMode.dark));
    expectShown(Brightness.dark, darkColor);
    Brook.changeTheme(newLight);
    await tester.pumpAndSettle();
    expectShown(Brightness.light, newColor);
  });

  testWidgets('a dark theme shows in light mode', (tester) async {
    await tester.pumpWidget(app(mode: ThemeMode.light));
    Brook.changeTheme(newDark);
    await tester.pumpAndSettle();
    expectShown(Brightness.dark, newColor);
  });

  testWidgets('a light theme shows on a dark device', (tester) async {
    device(tester, Brightness.dark);
    await tester.pumpWidget(app());
    expectShown(Brightness.dark, darkColor);
    Brook.changeTheme(newLight);
    await tester.pumpAndSettle();
    expectShown(Brightness.light, newColor);

    // Until the app is told to follow the device again.
    Brook.changeThemeMode(ThemeMode.system);
    await tester.pumpAndSettle();
    expectShown(Brightness.dark, darkColor);
  });

  testWidgets('a dark theme shows on a light device', (tester) async {
    device(tester, Brightness.light);
    await tester.pumpWidget(app());
    Brook.changeTheme(newDark);
    await tester.pumpAndSettle();
    expectShown(Brightness.dark, newColor);
  });

  testWidgets('a theme as bright as the one shown keeps following the device', (
    tester,
  ) async {
    device(tester, Brightness.light);
    await tester.pumpWidget(app());
    Brook.changeTheme(newLight);
    await tester.pumpAndSettle();
    expectShown(Brightness.light, newColor);

    device(tester, Brightness.dark);
    await tester.pumpAndSettle();
    expectShown(Brightness.dark, darkColor);
  });

  testWidgets('without a darkTheme the mode stays', (tester) async {
    device(tester, Brightness.dark);
    await tester.pumpWidget(app(withDark: false));
    for (final (value, brightness) in [
      (newDark, Brightness.dark),
      (newLight, Brightness.light),
    ]) {
      Brook.changeTheme(value);
      await tester.pumpAndSettle();
      expectShown(brightness, newColor);
      final built = tester.widget<MaterialApp>(find.byType(MaterialApp));
      expect(built.themeMode, ThemeMode.system);
    }
  });

  testWidgets('the switch stays when the app is rebuilt', (tester) async {
    await tester.pumpWidget(app(mode: ThemeMode.dark));
    Brook.changeTheme(newLight);
    await tester.pumpWidget(app(mode: ThemeMode.dark));
    await tester.pumpAndSettle();
    expectShown(Brightness.light, newColor);
  });

  testWidgets('switchMode: false keeps the theme for its mode', (tester) async {
    device(tester, Brightness.dark);
    await tester.pumpWidget(app());
    Brook.changeTheme(newLight, switchMode: false);
    await tester.pumpAndSettle();
    expectShown(Brightness.dark, darkColor);

    device(tester, Brightness.light);
    await tester.pumpAndSettle();
    expectShown(Brightness.light, newColor);
  });

  testWidgets('before the app is mounted, the mode stays', (tester) async {
    device(tester, Brightness.dark);
    Brook.changeTheme(newLight);
    await tester.pumpWidget(app());
    expectShown(Brightness.dark, darkColor);

    Brook.changeThemeMode(ThemeMode.light);
    await tester.pumpAndSettle();
    expectShown(Brightness.light, newColor);
  });
}
