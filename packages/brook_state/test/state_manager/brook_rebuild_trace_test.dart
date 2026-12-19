import 'package:brook_core/brook_core.dart';
import 'package:brook_state/brook_state.dart';
import 'package:brook_state/src/rx_flutter/rebuild_trace.dart'
    show RebuildTracer;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _Counter extends BrookController {
  final count = 0.obs;
  final other = 0.obs.named('other');

  void increment() => count.value++;
  Future<void> incrementLater() async {
    await Future<void>.delayed(const Duration(seconds: 1));
    count.value++;
  }

  void touch() => update();
}

Widget _app(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

void main() {
  /// Runs [body] with tracing on and debugPrint captured.
  Future<void> traced(
    Future<void> Function(List<String> log) body, {
    bool enable = true,
    RebuildTrace level = RebuildTrace.changes,
  }) async {
    final log = <String>[];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => log.add(message!);
    if (enable) Brook.traceRebuilds = level;
    try {
      await body(log);
    } finally {
      Brook.traceRebuilds = .off;
      Brook.traceRebuildsOnly = {};
      debugPrint = print;
    }
  }

  testWidgets('shows the value, what it was, and who wrote it', (tester) async {
    await traced((log) async {
      final c = _Counter();
      c.count.named('count');
      await tester.pumpWidget(_app(Obx(() => Text('${c.count.value}'))));
      expect(log, isEmpty, reason: 'the first build is not a rebuild');

      c.increment();
      await tester.pump();
      expect(log, hasLength(1));
      expect(
        log.single,
        matches(
          RegExp(
            r'^↻ Obx \(test/state_manager/brook_rebuild_trace_test\.dart:\d+:\d+\) rebuilt\n'
            r'    count: 0 → 1\n'
            r'      written by _Counter\.increment \(test/state_manager/brook_rebuild_trace_test\.dart:\d+:\d+\)$',
          ),
        ),
      );
    });
  });

  testWidgets('without a name: the type and where it was created', (
    tester,
  ) async {
    await traced((log) async {
      final c = _Counter();
      await tester.pumpWidget(_app(Obx(() => Text('${c.count.value}'))));
      c.increment();
      await tester.pump();
      expect(
        log.single,
        contains(
          RegExp(
            r'    RxInt from _Counter \(test/\S+trace_test\.dart:\d+:\d+\): 0 → 1',
          ),
        ),
      );
    });
  });

  testWidgets('only what changed, and how many writes', (tester) async {
    await traced((log) async {
      final a = 1.obs.named('a'), b = 1.obs.named('b');
      await tester.pumpWidget(_app(Obx(() => Text('${a.value} ${b.value}'))));
      a.value = 2;
      a.value = 3;
      await tester.pump();
      expect(log.single, contains('a: 1 → 3'));
      expect(log.single, contains(', the last of 2 writes'));
      expect(log.single, isNot(contains('b:')));
    });
  });

  testWidgets('a write after an await, and one inside a batch', (tester) async {
    await traced((log) async {
      final c = _Counter();
      await tester.pumpWidget(
        _app(Obx(() => Text('${c.count.value} ${c.other.value}'))),
      );
      c.incrementLater();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(log.single, contains('written by _Counter.incrementLater ('));

      log.clear();
      Brook.batch(() {
        c.increment();
        c.other.value = 5;
      });
      await tester.pump();
      expect(log.single, contains('written by _Counter.increment ('));
      expect(log.single, contains('other: 0 → 5'));
    });
  });

  testWidgets('a Computed: the values written behind it', (tester) async {
    await traced((log) async {
      final price = 2.obs.named('price'), qty = 3.obs.named('qty');
      final sum = Computed(() => price.value * qty.value).named('sum');
      final label = Computed(() => 'total ${sum.value}').named('label');
      await tester.pumpWidget(_app(Obx(() => Text(label.value))));
      qty.value = 4;
      await tester.pump();
      expect(log.single, contains("label: 'total 6' → 'total 8'"));
      expect(log.single, contains('because qty changed (now 4)'));
      expect(log.single, contains('        written by main'));
      expect(log.single, isNot(contains('price')));

      // Same result: no rebuild to explain.
      log.clear();
      Brook.batch(() {
        price.value = 4;
        qty.value = 2;
      });
      await tester.pump();
      expect(log, isEmpty);
      label.dispose();
      sum.dispose();
    });
  });

  testWidgets('collections edited through the Rx', (tester) async {
    await traced((log) async {
      final items = ['milk'].obs.named('items');
      await tester.pumpWidget(_app(Obx(() => Text('${items.length}'))));
      items.add('bread');
      await tester.pump();
      expect(log.single, contains('items: [milk] → [milk, bread]'));

      log.clear();
      items.addAll(List.filled(100, 'x'));
      await tester.pump();
      expect(log.single, contains('items: [milk, bread] → a List of 102'));

      log.clear();
      items[0] = 'tea';
      await tester.pump();
      expect(log.single, contains('changed, still shown as a List of 102'));
    });
  });

  testWidgets('a long value is shown from where it differs', (tester) async {
    await traced((log) async {
      Map<String, Object> audio(int volume) => {
        'Name': 'x' * 100,
        'Volume': volume,
        'Station': 'y' * 100,
      };
      final a = Rx(audio(40)).named('a');
      await tester.pumpWidget(_app(Obx(() => Text('${a.value.length}'))));
      a.value = audio(55);
      await tester.pump();
      expect(
        log.single,
        contains(RegExp(r'a: ….*Volume: 40.*… → ….*Volume: 55.*…')),
      );
    });
  });

  testWidgets('a parent rebuild, and an inherited widget', (tester) async {
    await traced(level: .all, (log) async {
      final a = 1.obs.named('a');
      await tester.pumpWidget(_app(Obx(() => Text('${a.value}'))));
      await tester.pumpWidget(_app(Obx(() => Text('${a.value}'))));
      expect(
        log.single,
        endsWith('rebuilt with its parent (no Rx it read changed)'),
      );

      log.clear();
      a.value++;
      await tester.pumpWidget(_app(Obx(() => Text('${a.value}'))));
      expect(log.single, contains('a: 1 → 2'));
      expect(log.single, endsWith('its parent rebuilt too'));

      log.clear();
      final child = Observer(
        builder: (context) => Text('${a.value} ${Directionality.of(context)}'),
      );
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.ltr, child: child),
      );
      log.clear();
      await tester.pumpWidget(
        Directionality(textDirection: TextDirection.rtl, child: child),
      );
      expect(
        log.single,
        contains('rebuilt: no Rx it read changed, but an inherited'),
      );
    });
  });

  testWidgets('values filled in by the build that creates them are no reason', (
    tester,
  ) async {
    await traced((log) async {
      final status = 'a'.obs.named('status');
      late final lazy = () {
        final rx = Rx<int>(0).named('lazy');
        rx.value = 2; // like a controller's onInit
        return rx;
      }();
      await tester.pumpWidget(
        _app(Obx(() => Text('${status.value} ${lazy.value}'))),
      );
      status.value = 'b';
      await tester.pump();
      expect(log.single, contains("status: 'a' → 'b'"));
      expect(log.single, isNot(contains('lazy')));

      // Also beside a write that does count.
      log.clear();
      final seen = 0.obs.named('seen');
      late final other = () {
        final rx = Rx<int>(0).named('other');
        rx.value = 2;
        return rx;
      }();
      await tester.pumpWidget(
        _app(
          Obx(key: const Key('2'), () {
            if (seen.value == 0) seen.value = 1;
            return Text('${other.value}');
          }),
        ),
      );
      await tester.pump();
      expect(log.single, contains('seen: '));
      expect(log.single, isNot(contains('other')));
    });
  });

  testWidgets('a value the build itself writes after reading it', (
    tester,
  ) async {
    await traced((log) async {
      final a = 0.obs.named('a');
      await tester.pumpWidget(
        _app(
          Obx(() {
            final now = a.value;
            if (now < 2) a.value++;
            return Text('$now');
          }),
        ),
      );
      await tester.pump();
      expect(log.first, contains('a: '));
      expect(log.first, contains('written by main'));
    });
  });

  testWidgets('a controller that calls update()', (tester) async {
    await traced((log) async {
      final c = _Status();
      await tester.pumpWidget(
        _app(Observer(builder: (_) => Text('${c.status}'))),
      );
      c.load();
      await tester.pump();
      expect(log.single, contains('_Status: changed'));
      expect(log.single, contains('written by _Status.load ('));
    });
  });

  testWidgets('turned on later, it explains the next rebuild', (tester) async {
    await traced(enable: false, (log) async {
      final a = 1.obs.named('a');
      final twice = Computed(() => a.value * 2).named('twice');
      a.value = 5;
      await tester.pumpWidget(
        _app(Obx(() => Text('${a.value} ${twice.value}'))),
      );
      a.value++;
      await tester.pump();
      expect(log, isEmpty);

      Brook.traceRebuilds = .changes;
      a.value++;
      await tester.pump();
      expect(log.single, contains('    a: now 7'));
      expect(log.single, contains('    twice: now 14'));
      twice.dispose();
    });
  });

  group('changes counts', () {
    testWidgets('the Obx below the one that changed', (tester) async {
      Widget page(RxInt a) => _app(
        Obx(() {
          a.value;
          return Column(
            children: [
              for (var i = 0; i < 3; i++) Obx(() => Text('${_other.value}')),
            ],
          );
        }),
      );
      await traced((log) async {
        final a = 0.obs.named('a');
        await tester.pumpWidget(page(a));
        a.value++;
        await tester.pump();
        expect(log, hasLength(1));
        expect(log.single, contains('a: 0 → 1'));
        expect(log.single, endsWith('\n    + 3 Obx below it'));
      });
      await traced(level: .all, (log) async {
        final a = 0.obs.named('a');
        await tester.pumpWidget(page(a));
        log.clear();
        a.value++;
        await tester.pump();
        expect(log, hasLength(4));
      });
    });

    testWidgets('those that rebuilt with a setState', (tester) async {
      await traced((log) async {
        late StateSetter setState;
        await tester.pumpWidget(
          _app(
            StatefulBuilder(
              builder: (_, set) {
                setState = set;
                return Column(
                  children: [
                    Obx(() => Text('${_other.value}')),
                    Obx(() => Text('${_other.value}')),
                  ],
                );
              },
            ),
          ),
        );
        setState(() {});
        await tester.pump();
        expect(log, [
          '↻ 2 Obx rebuilt with their parents (no Rx they read changed)',
        ]);
      });
    });

    testWidgets('equal ones, like the tiles of a list', (tester) async {
      await traced((log) async {
        final a = 0.obs.named('a');
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                for (var i = 0; i < 4; i++) Obx(() => Text('${a.value}')),
              ],
            ),
          ),
        );
        a.value++;
        await tester.pump();
        expect(log.single, startsWith('↻ 4 × Obx ('));
      });
    });

    testWidgets('one that keeps rebuilding', (tester) async {
      await traced((log) async {
        final a = 0.obs.named('a');
        await tester.pumpWidget(_app(Obx(() => Text('${a.value}'))));
        Future<void> frames(int count) async {
          for (var i = 0; i < count; i++) {
            a.value++;
            await tester.pump();
          }
        }

        await frames(60);
        expect(log, hasLength(3));
        log.clear();
        RebuildTracer.flushRepeats();
        expect(
          log.single,
          contains('rebuilt 57 more times in the last second'),
        );
        expect(log.single, contains('    a: now 60\n      written by main'));

        // Still going: only counted.
        log.clear();
        await frames(5);
        expect(log, isEmpty);
        RebuildTracer.flushRepeats();
        expect(log.single, contains('rebuilt 5 more times'));

        // A quiet second: in full again.
        RebuildTracer.flushRepeats();
        log.clear();
        await frames(1);
        expect(log.single, contains('a: 65 → 66'));

        // Turned off: what was held back is printed.
        await frames(4);
        log.clear();
        Brook.traceRebuilds = .off;
        expect(log.single, contains('rebuilt 2 more times'));
      });
    });
  });

  group('traceRebuildsOnly', () {
    testWidgets('a page', (tester) async {
      await traced((log) async {
        Brook.traceRebuildsOnly = {_PageA};
        final a = 0.obs.named('a');
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                _PageA(Obx(() => Text('A ${a.value}'))),
                _PageB(Obx(() => Text('B ${a.value} ${_other.value}'))),
              ],
            ),
          ),
        );
        a.value++;
        await tester.pump();
        expect(log, hasLength(1));
        expect(log.single, startsWith('↻ Obx ('));
        _other.value++;
        await tester.pump();
        expect(log, hasLength(1));
      });
    });

    testWidgets('a controller, through a Computed and not its neighbours', (
      tester,
    ) async {
      addTearDown(Brook.resetInstance);
      await traced((log) async {
        Brook.traceRebuildsOnly = {_Cart};
        final cart = Dep(_Cart.new), counter = Dep(_Counter.new);
        final double = Computed(() => cart().count.value * 2).named('double');
        await tester.pumpWidget(
          _app(
            Column(
              children: [
                Obx(() => Text('${cart().count.value}')),
                Obx(() => Text('${double.value}')),
                Obx(() => Text('${cart().late.value}')),
                // Left out, and so is what rebuilds with it.
                Obx(() {
                  counter().count.value;
                  return Obx(() => Text('${_other.value}'));
                }),
              ],
            ),
          ),
        );
        counter().increment();
        await tester.pump();
        expect(log, isEmpty);

        cart().count.value++;
        await tester.pump();
        expect(log, hasLength(2));
        expect(log.join(), contains('double: 0 → 2'));

        log.clear();
        cart().late.value++;
        await tester.pump();
        expect(log.single, contains('late: 1 → 2'));
      });
    });

    testWidgets('a controller given with put', (tester) async {
      addTearDown(Brook.resetInstance);
      await traced((log) async {
        Brook.traceRebuildsOnly = {_Counter};
        final counter = Dep(_Counter.new)..put(_Counter());
        await tester.pumpWidget(
          _app(Obx(() => Text('${counter().count.value}'))),
        );
        counter().increment();
        await tester.pump();
        expect(log, hasLength(1));
      });
    });
  });

  test('the stack traces of a web debug build', () {
    String? writer(String appFrame) => RebuildTracer.debugAppFrame(
      StackTrace.fromString('''
dart-sdk/lib/_internal/js_dev_runtime/patch/core_patch.dart 749:28       get current
package:brook_state/src/simple/list_notifier.dart 242:5                  [_notifyUpdate]
package:brook_state/src/rx/rx_types/rx_core/rx_impl.dart 107:5           set value
$appFrame
dart-sdk/lib/async/future.dart 448:42                                    <fn>
'''),
    );
    expect(
      writer('package:app/counter.dart 43:65      increment'),
      'increment (package:app/counter.dart:43:65)',
    );
    expect(
      writer('package:app/counter.dart 43:65      [_load]'),
      '_load (package:app/counter.dart:43:65)',
    );
    expect(
      writer('package:app/main.dart 43:65      <fn>'),
      'package:app/main.dart:43:65',
    );
    // No app code in it: the outermost Brook call.
    expect(
      writer('package:flutter/src/a.dart 1:2      tap'),
      startsWith('set value (package:brook_state/'),
    );
  });

  testWidgets('describing a value subscribes nothing and never throws', (
    tester,
  ) async {
    await traced((log) async {
      final inner = 0.obs;
      final a = Rx(_Model(inner)).named('a');
      final bad = Rx(_Bad()).named('bad');
      await tester.pumpWidget(
        _app(
          Obx(() {
            a.value;
            bad.value;
            return const SizedBox();
          }),
        ),
      );
      inner.value++;
      await tester.pump();
      expect(log, isEmpty);

      bad.value = _Bad();
      await tester.pump();
      expect(log.single, contains('bad: changed, still shown as an error'));
      expect(tester.takeException(), isNull);
    });
  });
}

final _other = 0.obs;

class _PageA extends StatelessWidget {
  const _PageA(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

class _PageB extends _PageA {
  const _PageB(super.child);
}

class _Cart extends BrookController {
  final count = 0.obs;
  late final RxInt late;

  @override
  void onInit() {
    super.onInit();
    late = 1.obs.named('late');
  }
}

class _Status extends StateController<int> {
  void load() => setSuccess(1);
}

class _Model {
  _Model(this.inner);
  final RxInt inner;
  @override
  String toString() => 'model ${inner.value}';
}

class _Bad {
  @override
  String toString() => throw StateError('no text');
}
