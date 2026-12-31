import 'package:brook/brook.dart';
import 'package:material_ui/material_ui.dart';

import 'routes.dart';

class _Demo {
  const _Demo(this.route, this.icon, this.title, this.subtitle);
  final String route;
  final IconData icon;
  final String title;
  final String subtitle;
}

const _demos = [
  _Demo(
    Routes.counter,
    Icons.exposure_plus_1,
    'demo_counter',
    'demo_counter_sub',
  ),
  _Demo(Routes.todos, Icons.checklist, 'demo_todos', 'demo_todos_sub'),
  _Demo(Routes.shop, Icons.storefront, 'demo_shop', 'demo_shop_sub'),
  _Demo(
    Routes.weather,
    Icons.cloud_outlined,
    'demo_weather',
    'demo_weather_sub',
  ),
  _Demo(Routes.account, Icons.lock_outline, 'demo_account', 'demo_account_sub'),
  _Demo(Routes.settings, Icons.translate, 'demo_settings', 'demo_settings_sub'),
  _Demo(
    Routes.transitions,
    Icons.animation,
    'demo_transitions',
    'demo_transitions_sub',
  ),
  _Demo(
    Routes.messages,
    Icons.notifications_outlined,
    'demo_messages',
    'demo_messages_sub',
  ),
];

/// The list of demos: one column on a phone, two on a tablet, three on a
/// desktop window (brook_ui's `context.responsive`).
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final columns = context.responsive(phone: 1, tablet: 2, desktop: 3);
    return Scaffold(
      appBar: AppBar(title: Text('app_title'.tr)),
      body: GridView(
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: 112,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
        ),
        padding: const EdgeInsets.all(12),
        children: [
          for (final demo in _demos)
            Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Brook.toNamed(demo.route),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(demo.icon, size: 32),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              demo.title.tr,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              demo.subtitle.tr,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
