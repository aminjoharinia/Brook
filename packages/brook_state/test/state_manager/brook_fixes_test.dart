import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';

class _ReadyController extends BrookController {
  int ready = 0;
  @override
  void onReady() => ready++;
}

class _Model {
  int n = 0;
}

class _Futurizer extends BrookController with StateMixin<String> {
  int notifications = 0;
  _Futurizer() {
    addListener(() => notifications++);
  }
}

void main() {
  tearDown(Brook.resetInstance);

  group('Obx', () {
    testWidgets('an Rx change in the frame that unmounts it does not assert', (
      tester,
    ) async {
      final rx = 0.obs;
      await tester.pumpWidget(
        Obx(() => Text('${rx.value}', textDirection: TextDirection.ltr)),
      );
      // Replaces the Obx; the change is made in the same frame, before the
      // Obx is unmounted, so its rebuild microtask runs after unmount.
      await tester.pumpWidget(
        Builder(
          builder: (_) {
            rx.value++;
            return const SizedBox();
          },
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });

  group('Rx', () {
    test('bindStream outside a build is cancelled on close', () async {
      var cancelled = false;
      final source = StreamController<int>(onCancel: () => cancelled = true);
      final rx = 0.obs;
      final sub = rx.bindStream(source.stream);
      expect(sub, isA<StreamSubscription<int>>());
      source.add(3);
      await Future<void>.delayed(Duration.zero);
      expect(rx.value, 3);
      rx.close();
      expect(cancelled, isTrue);
    });

    test('listenAndPump pumps only the new subscriber', () async {
      final rx = 5.obs;
      final other = <int>[];
      final pumped = <int>[];
      rx.listen(other.add);
      rx.listenAndPump(pumped.add);
      await Future<void>.delayed(Duration.zero);
      expect(pumped, [5]);
      expect(other, isEmpty);
      rx.value = 6;
      await Future<void>.delayed(Duration.zero);
      expect(pumped, [5, 6]);
      expect(other, [6]);
    });

    test('call: rxn(null) sets null and returns the new value', () {
      final name = Rxn<String>('a');
      var calls = 0;
      name.addListener(() => calls++);
      expect(name(null), isNull);
      expect(name.value, isNull);
      expect(calls, 1);
      expect(name('b'), 'b');

      final count = 3.obs;
      expect(count(4), 4);

      final v = Value<int?>(1);
      v(null);
      expect(v.peek, isNull);
    });

    test('call: an Rx still works as a ValueChanged', () {
      final text = ''.obs;
      final ValueChanged<String> onChanged = text.call;
      onChanged('hi');
      expect(text.value, 'hi');
    });

    test('update that edits in place does not notify; a new value does', () {
      final rx = _Model().obs;
      var calls = 0;
      rx.addListener(() => calls++);
      rx.update((m) => m..n = 1);
      expect(calls, 0, reason: 'the same object is no new value');
      rx.update((m) => _Model()..n = 2);
      expect(calls, 1);
      expect(rx.peek.n, 2);
    });
  });

  group('workers', () {
    test('debounce dropped on dispose does not run', () async {
      final rx = 0.obs;
      var calls = 0;
      final w = debounce(
        rx,
        (_) => calls++,
        time: const Duration(milliseconds: 20),
      );
      rx.value = 1;
      await Future<void>.delayed(Duration.zero);
      w.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, 0);
    });

    test('interval dropped on dispose does not run', () async {
      final rx = 0.obs;
      var calls = 0;
      final w = interval(
        rx,
        (_) => calls++,
        time: const Duration(milliseconds: 20),
      );
      rx.value = 1;
      await Future<void>.delayed(Duration.zero);
      w.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(calls, 0);
    });

    test('interval still delivers when kept', () async {
      final rx = 0.obs;
      final got = <int>[];
      interval(rx, got.add, time: const Duration(milliseconds: 20));
      rx.value = 1;
      await Future<void>.delayed(Duration.zero);
      rx.value = 2; // inside the window: ignored
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(got, [1]);
    });
  });

  group('StateMixin.futurize', () {
    test('newest call wins and each result notifies once', () async {
      final c = _Futurizer();
      final slow = Completer<String>();
      final fast = Completer<String>();
      c.futurize(() => slow.future);
      c.futurize(() => fast.future);
      c.notifications = 0;

      fast.complete('new');
      await Future<void>.delayed(Duration.zero);
      expect(c.status.data, 'new');
      expect(c.notifications, 1);

      slow.complete('old');
      await Future<void>.delayed(Duration.zero);
      expect(c.status.data, 'new');
      expect(c.notifications, 1);
    });

    test('keeps the thrown error object', () async {
      final c = _Futurizer();
      final error = StateError('boom');
      c.futurize(() => Future<String>.error(error));
      await Future<void>.delayed(Duration.zero);
      expect(c.status.error, same(error));
    });
  });

  group('Computed', () {
    test('a throwing compute does not skip the source\'s other listeners', () {
      final src = 0.obs;
      final c = Computed(() {
        if (src.value == 1) throw StateError('bad');
        return src.value;
      });
      var computedNotified = 0;
      c.addListener(() => computedNotified++);
      expect(c.value, 0);

      var otherCalls = 0;
      src.addListener(() => otherCalls++);

      src.value = 1;
      expect(otherCalls, 1);
      expect(computedNotified, 1);
      expect(() => c.value, throwsStateError);

      src.value = 2;
      expect(c.value, 2);
    });

    test('unsubscribes from its sources when the last listener leaves', () {
      final src = 0.obs;
      final c = Computed(() => src.value * 2);
      final remove = c.addListener(() {});
      expect(c.value, 0);
      expect(src.subscribersLength, 1);

      remove();
      expect(src.subscribersLength, 0);

      src.value = 3;
      expect(c.value, 6);
    });
  });

  group('lifecycle', () {
    testWidgets('onReady is skipped when deleted before the frame', (
      tester,
    ) async {
      final ready = Dep(() => _ReadyController());
      final c = ready();
      ready.delete();
      await tester.pump();
      expect(c.ready, 0);
    });

    testWidgets('onReady runs after the next frame', (tester) async {
      final c = Dep(() => _ReadyController())();
      await tester.pump();
      expect(c.ready, 1);
    });
  });

  group('an Rx equals itself', () {
    test('collections too: an RxList is a List, compared with itself', () {
      final list = <int>[1].obs;
      final map = <String, int>{'a': 1}.obs;
      final set = <int>{1}.obs;
      final count = 0.obs;
      final maybe = Rxn<String>();
      for (final rx in <Object>[list, map, set, count, maybe]) {
        // ignore: unrelated_type_equality_checks
        expect(rx == rx, isTrue, reason: '${rx.runtimeType}');
        expect([rx].contains(rx), isTrue, reason: '${rx.runtimeType}');
        expect({rx}.contains(rx), isTrue, reason: '${rx.runtimeType}');
      }
    });

    test('value equality is unchanged', () {
      final count = 3.obs;
      expect(count == 3.obs, isTrue);
      // ignore: unrelated_type_equality_checks
      expect(count == 3, isTrue);
      expect(count == 4.obs, isFalse);
      expect(
        <int>[1].obs == <int>[1].obs,
        isFalse,
        reason: 'two lists compare by identity, as before',
      );
    });
  });
}
