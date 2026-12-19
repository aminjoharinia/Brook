import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_nav/brook_nav.dart';

import 'utils/wrapper.dart';

void main() {
  testWidgets("Brook.bottomSheet smoke test", (tester) async {
    await tester.pumpWidget(Wrapper(child: Container()));

    await tester.pump();

    Brook.bottomSheet(
      Wrap(
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.music_note),
            title: const Text('Music'),
            onTap: () {},
          ),
        ],
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.music_note), findsOneWidget);
  });

  testWidgets("Brook.bottomSheet close test", (tester) async {
    await tester.pumpWidget(Wrapper(child: Container()));

    await tester.pump();

    Brook.bottomSheet(
      Wrap(
        children: <Widget>[
          ListTile(
            leading: const Icon(Icons.music_note),
            title: const Text('Music'),
            onTap: () {},
          ),
        ],
      ),
    );

    await tester.pumpAndSettle();

    expect(Brook.isBottomSheetOpen, true);

    Brook.back();
    await tester.pumpAndSettle();

    expect(Brook.isBottomSheetOpen, false);

    // expect(() => Brook.bottomSheet(Container(), isScrollControlled: null),
    //     throwsAssertionError);

    // expect(() => Brook.bottomSheet(Container(), isDismissible: null),
    //     throwsAssertionError);

    // expect(() => Brook.bottomSheet(Container(), enableDrag: null),
    //     throwsAssertionError);

    await tester.pumpAndSettle();
  });

  // testWidgets(
  //   "BrookApp with debugShowMaterialGrid null",
  //   (tester) async {
  //     expect(
  //       () => BrookApp(
  //         debugShowMaterialGrid: null,
  //       ),
  //       throwsAssertionError,
  //     );
  //   },
  // );
}
