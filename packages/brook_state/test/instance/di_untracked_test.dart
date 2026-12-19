// A controller made inside an Obx or a Computed: what its constructor,
// onInit and onClose read is its own, not the observer's.
import 'dart:async';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

final _source = 1.obs;
final _events = StreamController<int>.broadcast();

class _Controller extends BrookController {
  _Controller() {
    fromConstructor = _source.value;
  }
  late final int fromConstructor;
  final shown = 0.obs;
  final internal = 0.obs;
  final streamed = 0.obs;

  @override
  void onInit() {
    super.onInit();
    if (internal.value == 0) internal.value = 5;
    streamed.bindStream(_events.stream);
  }

  @override
  void onClose() {
    _source.value;
    super.onClose();
  }
}

Widget _app(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

void main() {
  tearDown(Brook.resetInstance);

  for (final (name, read)
      in <(String, _Controller Function(Dep<_Controller>, BuildContext))>[
        ('handle()', (dep, _) => dep()),
        ('handle.of(context)', (dep, context) => dep.of(context)),
        (
          'handle.put()',
          (dep, _) => dep.isRegistered ? dep() : dep.put(_Controller()),
        ),
      ]) {
    testWidgets('$name in an Obx subscribes it only to what it reads', (
      tester,
    ) async {
      final dep = Dep(_Controller.new);
      var builds = 0;
      await tester.pumpWidget(
        _app(
          Observer(
            builder: (context) {
              builds++;
              return Text('${read(dep, context).shown.value}');
            },
          ),
        ),
      );
      await tester.pump();
      expect(builds, 1, reason: 'onInit wrote a value it had read');

      dep().internal.value++;
      await tester.pump();
      expect(builds, 1);

      dep().shown.value++;
      await tester.pump();
      expect(builds, 2);
      expect(find.text('1'), findsOneWidget);
    });
  }

  testWidgets('a stream bound in onInit outlives the widget that made it', (
    tester,
  ) async {
    final dep = Dep(_Controller.new);
    await tester.pumpWidget(_app(Obx(() => Text('${dep().shown.value}'))));
    await tester.pumpWidget(_app(const SizedBox()));
    _events.add(7);
    await tester.pump();
    expect(dep().streamed.value, 7);
  });

  test('made in a Computed: not its source', () {
    final dep = Dep(_Controller.new);
    var runs = 0;
    final shown = Computed(() {
      runs++;
      return dep().shown.value;
    });
    expect(shown.value, 0);
    dep().internal.value++;
    _source.value++;
    expect(shown.value, 0);
    expect(runs, 1);
    dep().shown.value = 3;
    expect(shown.value, 3);
    shown.dispose();
  });

  testWidgets('closed in an Obx: what onClose reads is not subscribed', (
    tester,
  ) async {
    final dep = Dep(_Controller.new)..call();
    final other = 0.obs;
    var builds = 0;
    await tester.pumpWidget(
      _app(
        Obx(() {
          builds++;
          dep.delete();
          return Text('${other.value}');
        }),
      ),
    );
    _source.value++;
    await tester.pump();
    expect(builds, 1);
  });
}
