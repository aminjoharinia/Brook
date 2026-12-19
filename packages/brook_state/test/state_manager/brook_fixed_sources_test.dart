import 'package:flutter_test/flutter_test.dart';
import 'package:brook_state/brook_state.dart';

void main() {
  group('Computed(fixedSources: true), release path', () {
    setUp(() => Computed.debugCheckFixedSources = false);
    tearDown(() => Computed.debugCheckFixedSources = true);

    test('a sum over fixed cells follows every write, listened', () {
      final cells = List.generate(20, (_) => 0.obs);
      var runs = 0;
      final sum = Computed(() {
        runs++;
        var s = 0;
        for (final c in cells) {
          s += c.value;
        }
        return s;
      }, fixedSources: true);
      var calls = 0;
      sum.addListener(() => calls++);
      expect(sum.value, 0);
      for (var i = 0; i < cells.length; i++) {
        cells[i].value = i + 1;
        expect(sum.value, (i + 1) * (i + 2) ~/ 2);
      }
      expect(calls, 20);
      expect(runs, 21);
      cells[3].value = cells[3].peek; // no change: no run
      expect(runs, 21);
    });

    test('unlistened: reads see writes (versions kept up to date)', () {
      final a = 1.obs, b = 2.obs;
      var runs = 0;
      final sum = Computed(() {
        runs++;
        return a.value + b.value;
      }, fixedSources: true);
      expect(sum.value, 3);
      expect(sum.value, 3);
      expect(runs, 1);
      b.value = 5;
      expect(sum.value, 6);
      expect(runs, 2);
      expect(sum.value, 6);
      expect(runs, 2, reason: 'no source changed since');
    });

    test('over Computed sources: glitch-free, cut off when unchanged', () {
      final a = 1.obs;
      final parity = Computed(() => a.value.isEven);
      final doubled = Computed(() => a.value * 2);
      var runs = 0;
      final label = Computed(() {
        runs++;
        return '${parity.value} ${doubled.value}';
      }, fixedSources: true);
      final seen = <String>[];
      label.addListener(() => seen.add(label.peek));
      expect(label.value, 'false 2');
      a.value = 2;
      a.value = 3;
      expect(seen, ['true 4', 'false 6']);
      expect(runs, 3);
      // Listener gone (asleep), then woken again.
      final remove = label.addListener(() {});
      remove();
      a.value = 4;
      expect(label.value, 'true 8');
    });

    test('goes to sleep and wakes with the right value', () {
      final a = 1.obs;
      final c = Computed(() => a.value + 1, fixedSources: true);
      final remove = c.addListener(() {});
      a.value = 2;
      expect(c.value, 3);
      remove();
      a.value = 10;
      expect(c.value, 11);
      c.addListener(() {});
      a.value = 20;
      expect(c.value, 21);
    });
  });

  group('Computed(fixedSources: true), debug check', () {
    test('a run reading different values throws at the read', () {
      final useB = false.obs;
      final a = 1.obs, b = 2.obs;
      final c = Computed(
        () => useB.value ? b.value : a.value,
        fixedSources: true,
      );
      c.addListener(() {});
      expect(c.value, 1);
      a.value = 3;
      expect(c.value, 3, reason: 'same values read: fine');
      useB.value = true;
      expect(() => c.value, throwsA(isA<StateError>()));
    });

    test('same values in another order are fine', () {
      final flip = false.obs;
      final a = 1.obs, b = 2.obs;
      final c = Computed(
        () => flip.value ? b.value - a.value : -a.value + b.value,
        fixedSources: true,
      );
      expect(c.value, 1);
      flip.value = true;
      expect(c.value, 1);
    });
  });
}
