import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

/// The basics: `.obs` values, a `Computed`, and an `Obx` that rebuilds when
/// what it read changes.
class CounterController extends BrookController {
  final count = 0.obs;
  final step = 1.obs;

  /// Recomputed only when `count` changes; disposed with the controller
  /// because it is made while the controller starts.
  late final Computed<String> parity;

  @override
  void onInit() {
    super.onInit();
    parity = Computed(() => count.value.isEven ? 'even' : 'odd');
  }

  void increment() => count.value += step.value;
  void decrement() => count.value -= step.value;
  void reset() => count.value = 0;
}

/// Page-owned: the binding registers it when the page opens and it is
/// closed when the page leaves, so the count starts at 0 on each visit.
final counterController = Dep(() => CounterController());

class CounterBinding extends Binding {
  @override
  void dependencies() => counterController.register();
}

class CounterPage extends StatelessWidget {
  const CounterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = counterController.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('demo_counter'.tr),
        actions: [
          IconButton(
            tooltip: 'reset'.tr,
            onPressed: c.reset,
            icon: const Icon(Icons.restart_alt),
          ),
        ],
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Obx(() => Text('${c.count.value}', style: text.displayLarge)),
            Obx(() => Text(c.parity.value.tr, style: text.titleMedium)),
            const SizedBox(height: 24),
            Obx(
              () => SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 1, label: Text('×1')),
                  ButtonSegment(value: 5, label: Text('×5')),
                  ButtonSegment(value: 10, label: Text('×10')),
                ],
                selected: {c.step.value},
                onSelectionChanged: (s) => c.step.value = s.first,
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                FilledButton.tonal(
                  onPressed: c.decrement,
                  child: const Icon(Icons.remove),
                ),
                const SizedBox(width: 16),
                FilledButton(
                  onPressed: c.increment,
                  child: const Icon(Icons.add),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
