import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_i18n/brook_i18n.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _changeDeviceLocale(WidgetTester tester) async {
  tester.binding.platformDispatcher
    ..localeTestValue = const Locale('de')
    ..localesTestValue = const [Locale('de')];
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    TestWidgetsFlutterBinding.instance.platformDispatcher
      ..clearLocaleTestValue()
      ..clearLocalesTestValue();
    Brook.reset();
    Brook.locale = null;
  });

  testWidgets('an app that sets its own locale keeps it', (tester) async {
    await tester.pumpWidget(
      BrookApp(locale: const Locale('persian', 'US'), home: const SizedBox()),
    );
    await tester.pumpAndSettle();
    await _changeDeviceLocale(tester);
    expect(Brook.locale, const Locale('persian', 'US'));
  });

  testWidgets('an app without a locale follows the device', (tester) async {
    await tester.pumpWidget(const BrookApp(home: SizedBox()));
    await tester.pumpAndSettle();
    await _changeDeviceLocale(tester);
    expect(Brook.locale, const Locale('de'));
  });

  testWidgets('followDeviceLocale: true follows even with a locale', (
    tester,
  ) async {
    await tester.pumpWidget(
      BrookApp(
        locale: const Locale('persian', 'US'),
        followDeviceLocale: true,
        home: const SizedBox(),
      ),
    );
    await tester.pumpAndSettle();
    await _changeDeviceLocale(tester);
    expect(Brook.locale, const Locale('de'));
  });

  testWidgets('followDeviceLocale: false never follows', (tester) async {
    await tester.pumpWidget(
      const BrookApp(followDeviceLocale: false, home: SizedBox()),
    );
    await tester.pumpAndSettle();
    final before = Brook.locale;
    await _changeDeviceLocale(tester);
    expect(Brook.locale, before);
  });
}
