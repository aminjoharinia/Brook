import 'package:brook/brook.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:material_ui/material_ui.dart';

/// How many times slower than normal the transitions play.
class TransitionsController extends BrookController {
  final slower = 1.obs;

  void play(int times) => timeDilation = (slower.value = times).toDouble();

  @override
  void onClose() {
    timeDilation = 1; // it slows down the whole app
    super.onClose();
  }
}

final transitionsController = Dep(() => TransitionsController());

class TransitionsBinding extends Binding {
  @override
  void dependencies() => transitionsController.register();
}

const _newest = [Transition.tapReveal, Transition.liquid, Transition.depth];

/// Every [Transition], to try: tap a card, then go back.
class TransitionsPage extends StatelessWidget {
  const TransitionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = transitionsController.of(context);
    final all = [
      ..._newest,
      for (final t in Transition.values)
        if (!_newest.contains(t)) t,
    ];
    return Scaffold(
      appBar: AppBar(title: Text('demo_transitions'.tr)),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Obx(
              () => SegmentedButton<int>(
                segments: [
                  ButtonSegment(value: 1, label: Text('speed_normal'.tr)),
                  ButtonSegment(value: 3, label: Text('speed_slow'.tr)),
                  ButtonSegment(value: 8, label: Text('speed_slowest'.tr)),
                ],
                selected: {c.slower.value},
                onSelectionChanged: (s) => c.play(s.first),
              ),
            ),
          ),
          Expanded(
            child: GridView.extent(
              maxCrossAxisExtent: 200,
              childAspectRatio: 1.5,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              children: [for (final t in all) _TransitionCard(t)],
            ),
          ),
        ],
      ),
    );
  }
}

Color _colorOf(Transition t) =>
    HSLColor.fromAHSL(1, t.index * 137.5 % 360, .55, .45).toColor();

class _TransitionCard extends StatelessWidget {
  const _TransitionCard(this.transition);
  final Transition transition;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => Brook.to(
        () => TransitionPreviewPage(transition),
        routeName: '/transitions/${transition.name}',
        transition: transition,
        popGesture: true, // the swipe back, on every platform
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(radius: 12, backgroundColor: _colorOf(transition)),
                const Spacer(),
                if (_newest.contains(transition)) Badge(label: Text('new'.tr)),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                transition.name,
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The page that comes in: in one strong color, so its edges show.
class TransitionPreviewPage extends StatelessWidget {
  const TransitionPreviewPage(this.transition, {super.key});
  final Transition transition;

  @override
  Widget build(BuildContext context) {
    final color = _colorOf(transition);
    return Scaffold(
      backgroundColor: color,
      appBar: AppBar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        title: Text(transition.name),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          for (var i = 0; i < 7; i++)
            Container(
              height: i == 0 ? 180 : 64,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: i == 0 ? .3 : .18),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
        ],
      ),
    );
  }
}
