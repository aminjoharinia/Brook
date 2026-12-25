// Options of the app that pages, dialogs and sheets follow.
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Custom extends CustomTransition {
  static const key = Key('custom');

  @override
  Widget buildTransition(
    BuildContext context,
    Curve? curve,
    Alignment? alignment,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => KeyedSubtree(
    key: key,
    child: FadeTransition(opacity: animation, child: child),
  );
}

class _FarsiTexts extends LocalizationsDelegate<MaterialLocalizations> {
  const _FarsiTexts();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      SynchronousFuture(const _Farsi());

  @override
  bool shouldReload(_FarsiTexts old) => false;
}

class _Farsi extends DefaultMaterialLocalizations {
  const _Farsi();

  @override
  String get modalBarrierDismissLabel => 'بستن';
}

void main() {
  tearDown(Brook.reset);

  Widget text(String s) => Scaffold(body: Center(child: Text(s)));

  group('BrookCupertinoApp', () {
    for (final locale in const [Locale('en'), Locale('fa')]) {
      testWidgets('shows dialogs and sheets in $locale', (t) async {
        await t.pumpWidget(
          BrookCupertinoApp(
            locale: locale,
            supportedLocales: [locale],
            home: text('home'),
          ),
        );
        await t.pumpAndSettle();
        // CupertinoApp warns that its own texts are English only.
        t.takeException();
        Brook.dialog(const Text('dialog'));
        await t.pumpAndSettle();
        expect(find.text('dialog'), findsOneWidget);
        Brook.closeDialog();
        await t.pumpAndSettle();
        Brook.bottomSheet(const Text('sheet'));
        await t.pumpAndSettle();
        expect(find.text('sheet'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets("keeps the app's own Material texts", (t) async {
      await t.pumpWidget(
        BrookCupertinoApp(
          localizationsDelegates: const [_FarsiTexts()],
          home: text('home'),
        ),
      );
      await t.pumpAndSettle();
      expect(
        MaterialLocalizations.of(t.element(find.text('home')))
            .modalBarrierDismissLabel,
        'بستن',
      );
    });
  });

  testWidgets('transitionDuration is how long pages take', (t) async {
    await t.pumpWidget(
      BrookApp(
        transitionDuration: const Duration(seconds: 2),
        defaultTransition: Transition.fadeIn,
        getPages: [
          BrookPage(name: '/', page: () => text('home')),
          BrookPage(name: '/a', page: () => text('a')),
          BrookPage(
            name: '/quick',
            transitionDuration: const Duration(milliseconds: 100),
            page: () => text('quick'),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    bool moving(String s) =>
        ModalRoute.of(t.element(find.text(s)))!.animation!.isAnimating;

    Future<void> open(void Function() go) async {
      go();
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }

    await open(() => Brook.toNamed('/a'));
    expect(moving('a'), isTrue);
    await t.pumpAndSettle();
    await open(() => Brook.to(() => text('b')));
    expect(moving('b'), isTrue);
    await t.pumpAndSettle();
    await open(() => Brook.toNamed('/quick'));
    expect(moving('quick'), isFalse);
  });

  group('customTransition', () {
    Future<void> pump(WidgetTester t, {Transition? also}) async {
      await t.pumpWidget(
        BrookApp(
          customTransition: _Custom(),
          defaultTransition: also,
          getPages: [
            BrookPage(name: '/', page: () => text('home')),
            BrookPage(name: '/a', page: () => text('a')),
            BrookPage(
              name: '/own',
              transition: Transition.fadeIn,
              page: () => text('own'),
            ),
          ],
        ),
      );
      await t.pumpAndSettle();
    }

    Finder custom(String s) =>
        find.ancestor(of: find.text(s), matching: find.byKey(_Custom.key));

    testWidgets('is used on every platform', (t) async {
      await pump(t);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(custom('a'), findsOneWidget);
      Brook.to(() => text('b'));
      await t.pumpAndSettle();
      expect(custom('b'), findsOneWidget);
      Brook.toNamed('/own');
      await t.pumpAndSettle();
      expect(custom('own'), findsNothing);
    }, variant: TargetPlatformVariant.all());

    testWidgets('keeps the swipe back on iOS', (t) async {
      await pump(t);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      await t.dragFrom(const Offset(5, 300), const Offset(600, 0));
      await t.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(find.text('home'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('gives way to defaultTransition', (t) async {
      await pump(t, also: Transition.fadeIn);
      Brook.toNamed('/a');
      await t.pumpAndSettle();
      expect(custom('a'), findsNothing);
    });
  });
}
