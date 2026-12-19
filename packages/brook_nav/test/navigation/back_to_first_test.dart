import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';
import 'package:material_ui/material_ui.dart';

// Brook.backToFirst() and the nullable Brook.navigator.
void main() {
  testWidgets(
    'backToFirst closes dialogs and sheets, then pops to the first page',
    (tester) async {
      await tester.pumpWidget(BrookApp(home: const Text('home')));
      Brook.to(() => const Text('second'));
      await tester.pumpAndSettle();
      Brook.to(() => const Text('third'));
      await tester.pumpAndSettle();
      Brook.bottomSheet(const Material(child: Text('sheet')));
      await tester.pumpAndSettle();
      Brook.dialog(const Material(child: Text('dialog')));
      await tester.pumpAndSettle();
      expect(Brook.isDialogOpen, isTrue);
      expect(Brook.isBottomSheetOpen, isTrue);

      Brook.backToFirst();
      await tester.pumpAndSettle();

      expect(find.text('home'), findsOneWidget);
      for (final gone in ['second', 'third', 'sheet', 'dialog']) {
        expect(find.text(gone), findsNothing, reason: gone);
      }
      expect(Brook.isDialogOpen, isFalse);
      expect(Brook.isBottomSheetOpen, isFalse);
    },
  );

  testWidgets('backToFirst on the first page does nothing', (tester) async {
    await tester.pumpWidget(BrookApp(home: const Text('home')));
    Brook.backToFirst();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(Brook.navigator?.canPop(), isFalse);
  });

  testWidgets(
    'Brook.navigator is null without an app, the root navigator with one',
    (tester) async {
      await tester.pumpWidget(
        const Text('no app', textDirection: TextDirection.ltr),
      );
      expect(Brook.navigator, isNull);
      expect(navigator, isNull);

      await tester.pumpWidget(BrookApp(home: const Text('home')));
      expect(Brook.navigator, same(Brook.key.currentState));
      expect(navigator, same(Brook.key.currentState));
    },
  );
}
