import 'package:fluxy/fluxy.dart';

class Forecast {
  const Forecast(this.city, this.celsius, this.condition);
  final String city;
  final int celsius;
  final String condition; // a translation key: sunny, cloudy, rainy
}

abstract class WeatherApi {
  Future<Forecast> forecast(String city);
}

/// Made-up weather after a short delay; 'Atlantis' fails, to show the
/// error state.
class FakeWeatherApi implements WeatherApi {
  FakeWeatherApi({this.delay = const Duration(milliseconds: 700)});
  final Duration delay;

  static const _data = {
    'Tehran': (24, 'sunny'),
    'Berlin': (11, 'cloudy'),
    'London': (9, 'rainy'),
  };

  @override
  Future<Forecast> forecast(String city) async {
    await Future<void>.delayed(delay);
    final entry = _data[city];
    if (entry == null) throw StateError('No station in $city');
    return Forecast(city, entry.$1, entry.$2);
  }
}

final weatherApi = Dep<WeatherApi>(() => FakeWeatherApi());
