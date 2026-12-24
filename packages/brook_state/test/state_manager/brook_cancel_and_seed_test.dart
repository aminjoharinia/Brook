import 'dart:async';

import 'package:brook_state/brook_state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('RxCommand: a run after cancel()', () {
    for (final mode in [CommandMode.droppable, CommandMode.concurrent]) {
      test('$mode settles although the cancelled one still runs', () async {
        final gates = <Completer<int>>[];
        final cmd = RxCommand<int>(() {
          final gate = Completer<int>();
          gates.add(gate);
          return gate.future;
        }, mode: mode);
        cmd.run();
        cmd.cancel();
        final second = cmd.run();
        gates[1].complete(2);
        await second;
        expect(cmd.value, const SuccessStatus(2));
        expect(cmd.isRunning, isFalse);

        // The cancelled one ends later: nothing changes, and the count of
        // the runs that matter is not off for the next one.
        gates[0].complete(1);
        await pumpEventQueue();
        expect(cmd.value, const SuccessStatus(2));
        final third = cmd.run();
        expect(cmd.isRunning, isTrue);
        gates[2].complete(3);
        await third;
        expect(cmd.value, const SuccessStatus(3));
        cmd.close();
      });
    }

    test('concurrent: still loading until all the new runs are done', () async {
      final gates = <Completer<int>>[];
      final cmd = RxCommand<int>(() {
        final gate = Completer<int>();
        gates.add(gate);
        return gate.future;
      }, mode: CommandMode.concurrent);
      cmd.run();
      cmd.cancel();
      final a = cmd.run();
      final b = cmd.run();
      // The cancelled one ends while the new ones run.
      gates[0].complete(0);
      await pumpEventQueue();
      gates[1].complete(1);
      await a;
      expect(cmd.isRunning, isTrue);
      gates[2].complete(2);
      await b;
      expect(cmd.value, const SuccessStatus(2));
      cmd.close();
    });

    test('sequential: waits for the cancelled one to end', () async {
      final gates = <Completer<int>>[];
      final cmd = RxCommand<int>(() {
        final gate = Completer<int>();
        gates.add(gate);
        return gate.future;
      }, mode: CommandMode.sequential);
      cmd.run();
      cmd.cancel();
      final second = cmd.run();
      await pumpEventQueue();
      expect(gates, hasLength(1));
      gates[0].complete(1);
      await pumpEventQueue();
      expect(gates, hasLength(2));
      gates[1].complete(2);
      await second;
      expect(cmd.value, const SuccessStatus(2));
      cmd.close();
    });
  });

  group('AsyncComputed: data set before the first load', () {
    testWidgets('is shown at once, confirmed, and follows the sources', (
      t,
    ) async {
      final lang = 'en'.obs;
      var loads = 0;
      final texts = <String>[];
      final data = AsyncComputed((_) async {
        loads++;
        return 'loaded ${lang.value}';
      });
      data.setData('seed');
      await t.pumpWidget(
        MaterialApp(
          home: Obx(() {
            final text = data.when(
              loading: () => 'loading',
              success: (s) => s,
              error: (e) => 'error',
            );
            texts.add(text);
            return Text(text);
          }),
        ),
      );
      await t.pumpAndSettle();
      expect(texts, ['seed', 'loaded en']); // never a spinner
      expect(loads, 1);

      lang.value = 'fa';
      await t.pumpAndSettle();
      expect(find.text('loaded fa'), findsOneWidget);
      expect(loads, 2);
      data.close();
    });

    test('is not loaded by a plain read', () async {
      var loads = 0;
      final data = AsyncComputed((_) async => ++loads);
      data.setData(42);
      expect(data.value, const SuccessStatus(42));
      expect(await data.future, 42);
      expect(loads, 0);
      data.close();
    });

    test('set again once loaded: no load', () async {
      var loads = 0;
      final data = AsyncComputed((_) async => ++loads);
      data.setData(42);
      var stop = data.addListener(() {});
      await data.future;
      expect(loads, 1);
      data.setData(43);
      stop();
      stop = data.addListener(() {});
      expect(data.value, const SuccessStatus(43));
      expect(loads, 1);
      stop();
      data.close();
    });

    test('an AsyncFamily entry seeded from a list follows them too', () async {
      final lang = 'en'.obs;
      final items = AsyncFamily<int, String>(
        (id, _) async => '$id ${lang.value}',
      );
      items.setData(7, 'seed');
      final stop = items(7).addListener(() {});
      expect(items(7).value.data, 'seed');
      await pumpEventQueue();
      lang.value = 'fa';
      await pumpEventQueue();
      expect(items(7).value, const SuccessStatus('7 fa'));
      stop();
      items.dispose();
    });
  });
}
