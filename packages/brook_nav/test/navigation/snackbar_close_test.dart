import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  tearDown(Brook.reset);

  Future<void> pump(WidgetTester t) async {
    await t.pumpWidget(
      BrookApp.router(
        getPages: [
          BrookPage(
            name: '/',
            page: () => const Scaffold(body: Text('root')),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  SnackbarController show(String title) => Brook.snackbar(
    title,
    'message',
    duration: const Duration(seconds: 2),
    animationDuration: const Duration(milliseconds: 200),
  );

  /// Lets the snackbar slide in.
  Future<void> open(WidgetTester t) async {
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));
  }

  testWidgets('without animation: gone at once, its timer too', (t) async {
    await pump(t);
    final bar = show('one');
    await open(t);
    expect(find.text('one'), findsOneWidget);
    await bar.close(withAnimations: false);
    await t.pump();
    expect(find.text('one'), findsNothing);
    expect(Brook.isSnackbarOpen, isFalse);
    await t.pump(const Duration(seconds: 5));
    expect(t.takeException(), isNull);
  });

  for (final animated in [true, false]) {
    testWidgets('one still waiting is never shown (animated: $animated)', (
      t,
    ) async {
      await pump(t);
      show('one');
      final second = show('two');
      show('three');
      await open(t);
      var closed = false;
      second.close(withAnimations: animated).then((_) => closed = true);
      await t.pump();
      expect(closed, isTrue);
      expect(find.text('one'), findsOneWidget); // not touched
      await t.pump(const Duration(seconds: 2));
      await t.pump(const Duration(milliseconds: 300));
      await open(t);
      expect(find.text('two'), findsNothing);
      expect(find.text('three'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(Brook.isSnackbarOpen, isFalse);
      expect(t.takeException(), isNull);
    });

    testWidgets('one already closed: nothing to do (animated: $animated)', (
      t,
    ) async {
      await pump(t);
      final bar = show('one');
      await open(t);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('one'), findsNothing);
      var closed = false;
      bar.close(withAnimations: animated).then((_) => closed = true);
      await t.pump();
      expect(closed, isTrue);
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('twice, and without animation while it slides out', (t) async {
    await pump(t);
    final bar = show('one');
    await open(t);
    var closed = 0;
    bar.close().then((_) => closed++);
    bar.close().then((_) => closed++);
    await t.pump(const Duration(milliseconds: 50));
    expect(find.text('one'), findsOneWidget);
    await bar.close(withAnimations: false);
    await t.pump();
    expect(closed, 2);
    expect(find.text('one'), findsNothing);
    await t.pump(const Duration(seconds: 5));
    expect(t.takeException(), isNull);
  });

  testWidgets('without animation right after a swipe', (t) async {
    await pump(t);
    final bar = show('one');
    await open(t);
    await t.fling(find.text('one'), const Offset(0, -300), 2000);
    await t.pump();
    await t.pump(const Duration(milliseconds: 250));
    await bar.close(withAnimations: false);
    await t.pump(const Duration(seconds: 5));
    expect(find.text('one'), findsNothing);
    expect(Brook.isSnackbarOpen, isFalse);
    expect(t.takeException(), isNull);
  });

  group('the app is removed', () {
    for (final (moment, wait) in [
      ('while a snackbar slides in', 50),
      ('while a snackbar shows', 300),
    ]) {
      testWidgets('$moment, with another waiting', (t) async {
        await pump(t);
        final bars = [show('one'), show('two')];
        var closed = 0;
        for (final bar in bars) {
          bar.future.then((_) => closed++);
        }
        await t.pump();
        await t.pump(Duration(milliseconds: wait));
        expect(find.text('one'), findsOneWidget);
        await t.pumpWidget(const SizedBox());
        expect(t.takeException(), isNull);
        await t.pump(const Duration(seconds: 5));
        expect(closed, 2);
        expect(t.takeException(), isNull);
      });
    }

    testWidgets('moved instead: the snackbar goes on', (t) async {
      final key = GlobalKey();
      final app = BrookApp(
        key: key,
        home: const Scaffold(body: Text('root')),
      );
      await t.pumpWidget(app);
      await t.pumpAndSettle();
      show('one');
      await t.pump();
      await t.pump(const Duration(milliseconds: 50));
      await t.pumpWidget(SizedBox(child: app));
      expect(find.text('one'), findsOneWidget);
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      expect(find.text('one'), findsNothing);
      expect(Brook.isSnackbarOpen, isFalse);
      expect(t.takeException(), isNull);
    });
  });

  group('cancelAllSnackbars', () {
    testWidgets('completes the future of one still waiting', (t) async {
      await pump(t);
      show('one');
      var closed = false;
      show('two').future.then((_) => closed = true);
      await open(t);
      SnackbarController.cancelAllSnackbars();
      await t.pumpAndSettle();
      expect(closed, isTrue);
      expect(find.text('two'), findsNothing);
      expect(Brook.isSnackbarOpen, isFalse);
    });

    testWidgets('keeps track of one shown while it closes', (t) async {
      await pump(t);
      show('one');
      await open(t);
      SnackbarController.cancelAllSnackbars();
      await t.pump(const Duration(milliseconds: 50));
      show('new');
      await t.pump(const Duration(milliseconds: 300));
      await open(t);
      expect(find.text('new'), findsOneWidget);
      expect(Brook.isSnackbarOpen, isTrue);
      SnackbarController.closeCurrentSnackbar();
      await t.pumpAndSettle();
      expect(find.text('new'), findsNothing);
      expect(Brook.isSnackbarOpen, isFalse);
    });
  });
}
