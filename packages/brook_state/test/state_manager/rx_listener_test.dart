import 'dart:async';

import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<Object?> heard;
  setUp(() => heard = []);

  Widget listen<T>(
    ValueListenable<T> rx, {
    bool Function(T, T)? when,
    Widget child = const SizedBox(),
  }) => RxListener<T>(
    rx,
    when: when,
    listener: (_, value) => heard.add(value),
    child: child,
  );

  testWidgets('runs for a change, not for the first value', (tester) async {
    final count = 0.obs;
    await tester.pumpWidget(listen(count));
    await tester.pump();
    expect(heard, isEmpty);
    count.value = 1;
    expect(heard, [1]); // at once, without a frame
    count.value = 1;
    count.value = 2;
    expect(heard, [1, 2]);
  });

  testWidgets('never rebuilds its child', (tester) async {
    final count = 0.obs;
    var builds = 0;
    final child = Builder(
      builder: (_) {
        builds++;
        return const SizedBox();
      },
    );
    await tester.pumpWidget(listen(count, child: child));
    count.value = 1;
    await tester.pump();
    expect(builds, 1);
    expect(heard, [1]);
  });

  testWidgets('a Computed, a list, a ValueNotifier', (tester) async {
    final count = 1.obs;
    final isBig = Computed(() => count.value > 5);
    addTearDown(isBig.dispose);
    await tester.pumpWidget(listen(isBig));
    count.value = 2;
    expect(heard, isEmpty); // the result stayed the same
    count.value = 9;
    expect(heard, [true]);

    heard.clear();
    final list = <int>[].obs;
    await tester.pumpWidget(listen<List<int>>(list));
    list.add(1);
    expect(heard, [
      [1],
    ]);

    heard.clear();
    final notifier = ValueNotifier('a');
    addTearDown(notifier.dispose);
    await tester.pumpWidget(listen(notifier));
    notifier.value = 'b';
    expect(heard, ['b']);
  });

  testWidgets('an AsyncComputed: loading, then the data', (tester) async {
    final id = 1.obs;
    final answers = <Completer<String>>[];
    final user = AsyncComputed((ref) {
      id.value;
      return (answers..add(Completer())).last.future;
    });
    addTearDown(user.close);
    await tester.pumpWidget(listen(user));
    answers.single.complete('Ann');
    await tester.pump();
    expect(heard, [const SuccessStatus('Ann')]);
    id.value = 2;
    await tester.pump();
    answers.last.complete('Bob');
    await tester.pump();
    expect(heard.skip(1), [
      const LoadingStatus<String>(),
      const SuccessStatus('Bob'),
    ]);
  });

  testWidgets('once after a batch', (tester) async {
    final count = 0.obs;
    await tester.pumpWidget(listen(count));
    Brook.batch(() {
      count.value = 1;
      count.value = 2;
      expect(heard, isEmpty);
    });
    expect(heard, [2]);
  });

  testWidgets('when: gets the value before, also if it was skipped', (
    tester,
  ) async {
    final count = 0.obs;
    final asked = <(int, int)>[];
    await tester.pumpWidget(
      listen(
        count,
        when: (previous, current) {
          asked.add((previous, current));
          return current.isEven;
        },
      ),
    );
    count.value = 1;
    count.value = 2;
    count.value = 5;
    expect(asked, [(0, 1), (1, 2), (2, 5)]);
    expect(heard, [2]);
  });

  testWidgets('when: a list edited in place, compared with the one before', (
    tester,
  ) async {
    final list = [1].obs;
    // The first build has no `when`: nothing was copied yet.
    await tester.pumpWidget(listen<List<int>>(list));
    list.add(2);
    heard.clear();
    final lengths = <(int, int)>[];
    await tester.pumpWidget(
      listen<List<int>>(
        list,
        when: (previous, current) {
          lengths.add((previous.length, current.length));
          return current.length > previous.length;
        },
      ),
    );
    list.add(3);
    list.removeLast();
    list.addAll([4, 5]);
    expect(lengths, [(2, 3), (3, 2), (2, 4)]);
    expect(heard, hasLength(2));
  });

  testWidgets('stops when it leaves the tree', (tester) async {
    final count = 0.obs;
    await tester.pumpWidget(listen(count));
    await tester.pumpWidget(const SizedBox());
    count.value = 1;
    expect(heard, isEmpty);
    expect(count.subscribersLength, 0);
  });

  testWidgets('an Rx closed before the widget leaves', (tester) async {
    final count = 0.obs;
    await tester.pumpWidget(listen(count));
    count.close();
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });

  testWidgets('another Rx: listens to that one, no call for its value', (
    tester,
  ) async {
    // Equal values, so the two are `==`.
    final a = 1.obs, b = 1.obs;
    await tester.pumpWidget(listen(a));
    await tester.pumpWidget(listen(b));
    expect(heard, isEmpty);
    a.value = 5;
    expect(heard, isEmpty);
    b.value = 6;
    expect(heard, [6]);
    expect(a.subscribersLength, 0);
  });

  testWidgets('a rebuild with another listener uses the new one', (
    tester,
  ) async {
    final count = 0.obs;
    Widget app(String name) => RxListener(
      count,
      listener: (_, value) => heard.add('$name $value'),
      child: const SizedBox(),
    );
    await tester.pumpWidget(app('a'));
    await tester.pumpWidget(app('b'));
    count.value = 1;
    expect(heard, ['b 1']);
  });

  testWidgets('a change during a build waits for the end of the frame', (
    tester,
  ) async {
    final count = 0.obs;
    final phases = <bool>[];
    var building = false;
    Widget app({required bool write}) => RxListener(
      count,
      listener: (_, value) {
        heard.add(value);
        phases.add(building);
      },
      child: Builder(
        builder: (_) {
          building = true;
          if (write) {
            count.value = 1;
            count.value = 2;
          }
          building = false;
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(app(write: false));
    await tester.pumpWidget(app(write: true));
    expect(heard, [2]);
    expect(phases, [false]);
  });

  testWidgets('that change is dropped if the widget left meanwhile', (
    tester,
  ) async {
    final count = 0.obs;
    await tester.pumpWidget(listen(count));
    await tester.pumpWidget(
      Builder(
        builder: (_) {
          count.value = 1; // the listener is unmounted in this frame
          return const SizedBox();
        },
      ),
    );
    expect(heard, isEmpty);
  });

  testWidgets('reads in listener and when subscribe nothing', (tester) async {
    final count = 0.obs, other = 0.obs;
    var runs = 0;
    await tester.pumpWidget(
      RxListener(
        count,
        when: (_, _) => other.value >= 0,
        listener: (_, value) => heard.add(value + other.value),
        child: const SizedBox(),
      ),
    );
    final source = 0.obs;
    final stop = effect(() {
      runs++;
      count.value = source.value;
    });
    addTearDown(stop.dispose);
    source.value = 3;
    expect(heard, [3]);
    expect(runs, 2);
    other.value = 1;
    expect(heard, [3]);
    expect(runs, 2);
  });

  testWidgets('one failing listener does not stop the next change', (
    tester,
  ) async {
    final count = 0.obs;
    await tester.pumpWidget(
      RxListener(
        count,
        listener: (_, value) {
          if (value == 1) throw StateError('one');
          heard.add(value);
        },
        child: const SizedBox(),
      ),
    );
    count.value = 1;
    expect(tester.takeException(), isStateError);
    count.value = 2;
    expect(heard, [2]);
  });

  testWidgets('a change waiting for the end of the frame never comes after a '
      'newer one', (tester) async {
    final count = 0.obs;
    final change = ValueNotifier(false);
    addTearDown(change.dispose);
    await tester.pumpWidget(
      listen(
        count,
        child: ValueListenableBuilder(
          valueListenable: change,
          builder: (_, on, _) {
            if (on) {
              // Runs before the callback of the RxListener.
              WidgetsBinding.instance.addPostFrameCallback(
                (_) => count.value = 2,
              );
              count.value = 1;
            }
            return const SizedBox();
          },
        ),
      ),
    );
    change.value = true;
    await tester.pump();
    await tester.pump();
    expect(heard, [2]);
    count.value = 3;
    expect(heard, [2, 3]);
  });
}
