// Options of a snackbar, alone and together.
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
            page: () => const Scaffold(body: Text('home')),
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> close(WidgetTester t) async {
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.text('title'), findsNothing);
  }

  for (final form in [false, true]) {
    testWidgets('borderColor alone draws a border of 1 (form: $form)', (
      t,
    ) async {
      await pump(t);
      Brook.snackbar(
        'title',
        'message',
        borderColor: Colors.red,
        userInputForm: form ? const Form(child: Text('title')) : null,
      );
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      expect(t.takeException(), isNull);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Container &&
              w.decoration is BoxDecoration &&
              (w.decoration! as BoxDecoration).border ==
                  Border.all(color: Colors.red),
        ),
        findsOneWidget,
      );
      await close(t);
    });
  }

  testWidgets('progressIndicatorController stays its owner\'s', (t) async {
    await pump(t);
    final progress = AnimationController(
      vsync: t,
      duration: const Duration(seconds: 1),
    );
    for (var i = 0; i < 2; i++) {
      Brook.snackbar(
        'title',
        'message',
        showProgressIndicator: true,
        progressIndicatorController: progress,
      );
      progress.forward(from: 0);
      await t.pump();
      await t.pump(const Duration(milliseconds: 500));
      expect(
        t
            .widget<LinearProgressIndicator>(
              find.byType(LinearProgressIndicator),
            )
            .value,
        0.5,
      );
      await close(t);
    }
    progress.dispose();
    expect(t.takeException(), isNull);
  });
}
