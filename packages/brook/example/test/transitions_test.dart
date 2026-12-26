import 'package:brook/brook.dart';
import 'package:brook_example/demos/transitions/transitions_page.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers.dart';

void main() {
  Future<void> openGallery(WidgetTester t) async {
    // Tall enough for every card.
    await pumpApp(t, size: const Size(400, 3400));
    await open(t, 'Page transitions');
  }

  testWidgets('every transition opens its page and goes back', (t) async {
    await openGallery(t);
    for (final transition in Transition.values) {
      await open(t, transition.name);
      expect(find.byType(TransitionPreviewPage), findsOneWidget);
      expect(Brook.currentRoute, '/transitions/${transition.name}');
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.byType(TransitionPreviewPage), findsNothing);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('pages open through the logo and the icons and go back', (
    t,
  ) async {
    await openGallery(t);
    expect(outlines, hasLength(4 + OutlineIcon.values.length));
    for (final name in outlines.keys) {
      await open(t, name);
      expect(find.byType(TransitionPreviewPage), findsOneWidget);
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      expect(find.byType(TransitionPreviewPage), findsNothing);
      expect(find.byType(TransitionsPage), findsOneWidget);
      expect(t.takeException(), isNull);
    }
  });

  testWidgets('slow motion ends when the gallery is left', (t) async {
    await openGallery(t);
    await t.tap(find.text('Slow'));
    await t.pump();
    expect(timeDilation, 3);
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(timeDilation, 1);
  });
}
