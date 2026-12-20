import 'dart:convert';
import 'dart:ui';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import '../data/app_settings.dart';

/// Real weather from Open-Meteo. Nothing is ever estimated or invented: when
/// the weather can't be read, [WeatherResult.problem] says why.
class WeatherResult {
  final String? text;
  final String problem;
  const WeatherResult.ok(String this.text) : problem = '';
  const WeatherResult.failed(this.problem) : text = null;
}

class Weather {
  Weather._();

  /// Replaceable in tests.
  static http.Client client = http.Client();

  static const locationOff = 'Turn on location';
  static const notAllowed = 'Allow location access';

  /// Weather where the device is, at [when].
  static Future<WeatherResult> here(DateTime when) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return const WeatherResult.failed(locationOff);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const WeatherResult.failed(notAllowed);
      }
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)),
      );
      return at(p.latitude, p.longitude, when);
    } catch (_) {
      return const WeatherResult.failed('Couldn’t find your location');
    }
  }

  /// Weather at a named town or city (for events held somewhere else).
  static Future<WeatherResult> inTown(String town, DateTime when) async {
    try {
      final r = await client
          .get(Uri.https('geocoding-api.open-meteo.com', '/v1/search',
              {'name': town.trim(), 'count': '1'}))
          .timeout(const Duration(seconds: 10));
      final hits = (jsonDecode(r.body) as Map)['results'] as List?;
      if (hits == null || hits.isEmpty) {
        return const WeatherResult.failed('Town not found');
      }
      final hit = hits.first as Map;
      return at((hit['latitude'] as num).toDouble(),
          (hit['longitude'] as num).toDouble(), when);
    } catch (_) {
      return const WeatherResult.failed('No connection');
    }
  }

  static Future<WeatherResult> at(double lat, double lon, DateTime when) async {
    final now = DateTime.now();
    final age = now.difference(when).inDays;
    if (when.difference(now).inDays > 15) {
      return const WeatherResult.failed('Forecast not available yet');
    }
    // The saved country wins; otherwise the phone's region.
    final country = AppSettings.instance.country;
    final fahrenheit = country.isEmpty
        ? PlatformDispatcher.instance.locale.countryCode == 'US'
        : country == 'United States' || country == 'US';
    final day = when.toIso8601String().substring(0, 10);
    try {
      final r = await client
          .get(Uri.https(
              age > 80 ? 'archive-api.open-meteo.com' : 'api.open-meteo.com',
              age > 80 ? '/v1/archive' : '/v1/forecast', {
            // Two decimals (about 1 km) is plenty for weather.
            'latitude': lat.toStringAsFixed(2),
            'longitude': lon.toStringAsFixed(2),
            'hourly': 'temperature_2m,weather_code',
            'timezone': 'auto',
            'start_date': day,
            'end_date': day,
            if (fahrenheit) 'temperature_unit': 'fahrenheit',
          }))
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200) {
        return const WeatherResult.failed('Weather service didn’t answer');
      }
      final hourly = (jsonDecode(r.body) as Map)['hourly'] as Map;
      final temp = (hourly['temperature_2m'] as List)[when.hour] as num?;
      final code = (hourly['weather_code'] as List)[when.hour] as num?;
      if (temp == null || code == null) {
        return const WeatherResult.failed('No weather for this time');
      }
      return WeatherResult.ok(
          '${temp.round()}°${fahrenheit ? 'F' : 'C'} · ${describe(code.toInt())}');
    } catch (_) {
      return const WeatherResult.failed('No connection');
    }
  }

  /// WMO weather codes.
  static String describe(int code) => switch (code) {
        0 => 'Clear',
        1 => 'Mostly clear',
        2 => 'Partly cloudy',
        3 => 'Overcast',
        45 || 48 => 'Fog',
        >= 51 && <= 57 => 'Drizzle',
        >= 61 && <= 67 => 'Rain',
        >= 71 && <= 77 => 'Snow',
        >= 80 && <= 82 => 'Rain showers',
        85 || 86 => 'Snow showers',
        >= 95 => 'Thunderstorm',
        _ => 'Cloudy',
      };
}
