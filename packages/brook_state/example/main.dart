import 'package:brook_state/brook_state.dart';
import 'package:flutter/widgets.dart';

// A top-level handle: the controller is built on first use.
final counter = Dep(() => CounterController());

class CounterController extends BrookController {
  final count = 0.obs;
  void increment() => count.value++;
}

class CounterView extends StatelessWidget {
  const CounterView({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = counter.of(context);
    return GestureDetector(
      onTap: controller.increment,
      // Rebuilds only when `count` gets a new value.
      child: Obx(() => Text('${controller.count.value}')),
    );
  }
}

void main() => runApp(
  const Directionality(textDirection: TextDirection.ltr, child: CounterView()),
);
