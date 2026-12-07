import 'package:fluxy/fluxy.dart';
import 'package:material_ui/material_ui.dart';

import 'weather_api.dart';

/// Async state: `RxFuture` is loading, then success or error, and only the
/// newest load counts, so switching cities fast never shows a stale city.
class WeatherController extends FluxyController {
  static const cities = ['Tehran', 'Berlin', 'London', 'Atlantis'];

  final city = cities.first.obs;
  late final forecast = RxFuture(() => weatherApi().forecast(city.peek));

  @override
  void onInit() {
    super.onInit();
    // A new city loads again (the worker is disposed with the controller).
    ever(city, (_) => forecast.reload());
  }

  @override
  void onClose() {
    forecast.close();
    super.onClose();
  }
}

final weatherController = Dep(() => WeatherController());

class WeatherBinding extends Binding {
  @override
  void dependencies() => weatherController.register();
}

class WeatherPage extends StatelessWidget {
  const WeatherPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = weatherController.of(context);
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text('demo_weather'.tr),
        actions: [
          IconButton(
            tooltip: 'reload'.tr,
            onPressed: c.forecast.reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          const SizedBox(height: 16),
          Obx(
            () => Wrap(
              spacing: 8,
              children: [
                for (final city in WeatherController.cities)
                  ChoiceChip(
                    label: Text(city),
                    selected: c.city.value == city,
                    onSelected: (_) => c.city.value = city,
                  ),
              ],
            ),
          ),
          Expanded(
            child: Center(
              child: Obx(
                () => c.forecast.when(
                  loading: () => const CircularProgressIndicator(),
                  error: (e) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.cloud_off, size: 48),
                      Text('$e'),
                      TextButton(
                        onPressed: c.forecast.reload,
                        child: Text('retry'.tr),
                      ),
                    ],
                  ),
                  success: (f) => Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        switch (f.condition) {
                          'sunny' => '☀️',
                          'cloudy' => '☁️',
                          _ => '🌧️',
                        },
                        style: const TextStyle(fontSize: 72),
                      ),
                      Text(
                        '${f.celsius}°C'.localDigits(),
                        style: text.displayMedium,
                      ),
                      Text('${f.city} · ${f.condition.tr}'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
