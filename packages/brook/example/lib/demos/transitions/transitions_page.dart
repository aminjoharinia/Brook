import 'package:brook/brook.dart';
import 'package:flutter/scheduler.dart' show timeDilation;
import 'package:material_ui/material_ui.dart';

import '../../app/routes.dart';
import 'boofi_logo.dart';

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

const _orange = Color(0xFFEF7700);
const _stroke = BorderSide(color: Colors.white, width: 3);
const _shadow = Color(0xB3000000);

/// Pages that open through a shape, and their color: [OutlineTransition] takes
/// any path, here the Boofi logo, and has icons for common pages.
final outlines = <String, (OutlineTransition, Color)>{
  'Boofi logo': (OutlineTransition(boofiLogo), _orange),
  'Boofi stroke': (OutlineTransition(boofiLogo, stroke: _stroke), _orange),
  'Boofi shadow': (OutlineTransition(boofiLogo, shadow: _shadow), _orange),
  'Boofi color': (OutlineTransition(boofiLogo, color: Colors.white), _orange),
  for (final icon in OutlineIcon.values)
    icon.name: (
      OutlineTransition.icon(
        icon,
        animated: true,
        stroke: _stroke,
        shadow: _shadow,
        color: _colorAt(icon.index + 3),
      ),
      _colorAt(icon.index + 3),
    ),
};

final _newest = Transition.values.skip(Transition.tapReveal.index).toList();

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
              children: [
                for (final MapEntry(key: name, value: (_, color))
                    in outlines.entries)
                  _TransitionCard(
                    name: name,
                    color: color,
                    isNew: true,
                    onTap: () => Brook.toNamed(Routes.outline(name)),
                  ),
                for (final t in all)
                  _TransitionCard(
                    name: t.name,
                    color: _colorOf(t),
                    isNew: _newest.contains(t),
                    onTap: () => Brook.to(
                      () => TransitionPreviewPage(
                        name: t.name,
                        color: _colorOf(t),
                      ),
                      routeName: '/transitions/${t.name}',
                      transition: t,
                      popGesture: true, // the swipe back, on every platform
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _colorOf(Transition t) => _colorAt(t.index);

Color _colorAt(int index) =>
    HSLColor.fromAHSL(1, index * 137.5 % 360, .55, .45).toColor();

class _TransitionCard extends StatelessWidget {
  const _TransitionCard({
    required this.name,
    required this.color,
    required this.isNew,
    required this.onTap,
  });
  final String name;
  final Color color;
  final bool isNew;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(radius: 12, backgroundColor: color),
                const Spacer(),
                if (isNew) Badge(label: Text('new'.tr)),
              ],
            ),
            const Spacer(),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(name, style: Theme.of(context).textTheme.titleSmall),
            ),
          ],
        ),
      ),
    ),
  );
}

/// The page that comes in: in one strong color, so its edges show.
class TransitionPreviewPage extends StatelessWidget {
  const TransitionPreviewPage({
    super.key,
    required this.name,
    required this.color,
  });
  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: color,
      appBar: AppBar(
        backgroundColor: color,
        foregroundColor: Colors.white,
        title: Text(name),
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
