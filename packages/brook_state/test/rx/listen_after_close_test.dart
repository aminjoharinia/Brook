// A widget outlives the value it listens to: its removeListener, after the
// value was closed, does nothing (as with Flutter's ChangeNotifier).
import 'package:brook_state/brook_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

Widget listen(ValueListenable<int> value) => Directionality(
  textDirection: TextDirection.ltr,
  child: ValueListenableBuilder<int>(
    valueListenable: value,
    builder: (_, v, _) => Text('$v'),
  ),
);

void main() {
  testWidgets('an Rx closed before its ValueListenableBuilder goes', (t) async {
    final count = 1.obs;
    await t.pumpWidget(listen(count));
    count.close();
    await t.pumpWidget(const SizedBox());
    expect(t.takeException(), isNull);
  });

  testWidgets('a Computed disposed before its ValueListenableBuilder goes', (
    t,
  ) async {
    final count = 1.obs;
    final doubled = Computed(() => count.value * 2);
    await t.pumpWidget(listen(doubled));
    doubled.dispose();
    await t.pumpWidget(const SizedBox());
    expect(t.takeException(), isNull);
    expect(count.subscribersLength, 0);
  });

  test('adding a listener to a closed Rx still throws in debug', () {
    final count = 1.obs..close();
    expect(() => count.addListener(() {}), throwsFlutterError);
  });
}
