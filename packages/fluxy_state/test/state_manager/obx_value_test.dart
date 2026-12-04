import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fluxy_state/fluxy_state.dart';

/// A parent that rebuilds on demand and makes a new `false.obs` every build,
/// as in ObxValue's documented sample.
class _Parent extends StatefulWidget {
  const _Parent({this.childKey});
  final Key? childKey;

  @override
  State<_Parent> createState() => _ParentState();
}

class _ParentState extends State<_Parent> {
  static RxBool? lastSeen;

  void rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) => ObxValue<RxBool>(
        (data) {
          lastSeen = data;
          return Text('${data.value}', textDirection: TextDirection.ltr);
        },
        false.obs,
        key: widget.childKey,
      );
}

void main() {
  testWidgets('a parent rebuild keeps the first data', (tester) async {
    await tester.pumpWidget(const _Parent());
    final first = _ParentState.lastSeen!;
    first.value = true;
    await tester.pump();
    expect(find.text('true'), findsOneWidget);

    tester.state<_ParentState>(find.byType(_Parent)).rebuild();
    await tester.pump();
    expect(find.text('true'), findsOneWidget);
    expect(_ParentState.lastSeen, same(first));

    // Still listening to the kept Rx after the rebuild.
    first.value = false;
    await tester.pump();
    expect(find.text('false'), findsOneWidget);
  });

  testWidgets('a new key starts over with the new data', (tester) async {
    await tester.pumpWidget(const _Parent(childKey: ValueKey(1)));
    final first = _ParentState.lastSeen!..value = true;
    await tester.pump();
    expect(find.text('true'), findsOneWidget);

    await tester.pumpWidget(const _Parent(childKey: ValueKey(2)));
    expect(find.text('false'), findsOneWidget);
    expect(_ParentState.lastSeen, isNot(same(first)));
  });

  testWidgets('an Rx passed from outside is used and not closed',
      (tester) async {
    final count = 0.obs;
    await tester.pumpWidget(ObxValue<RxInt>(
      (n) => Text('${n.value}', textDirection: TextDirection.ltr),
      count,
    ));
    count.value = 3;
    await tester.pump();
    expect(find.text('3'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    expect(count.isDisposed, isFalse);
    count.value = 4; // throws in debug if it was closed
    expect(count.value, 4);
  });
}
