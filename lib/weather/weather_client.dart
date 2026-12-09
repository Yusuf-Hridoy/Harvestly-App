import 'dart:convert';
import 'dart:io';

import 'farm_locations.dart';

/// Asks someone for the weather.
///
/// The app uses [OpenMeteoClient]. Tests use a fake, so no test ever
/// touches the internet.
abstract class WeatherClient {
  /// The raw answer for one place.
  ///
  /// Throws when the request fails, times out, or comes back as anything
  /// other than a good answer.
  Future<Map<String, dynamic>> fetch(FarmLocation place);
}

/// Gets the weather from Open-Meteo.
///
/// Open-Meteo is free for non-commercial use and needs no key. Its data is
/// under CC BY 4.0, so the Forecast screen credits it.
///
/// Dart's own [HttpClient] does the call. Harvestly adds no HTTP package
/// for one GET.
class OpenMeteoClient implements WeatherClient {
  const OpenMeteoClient();

  /// The address the request goes to. One place, so Phase 7 can swap it.
  static const String host = 'api.open-meteo.com';
  static const String path = '/v1/forecast';

  /// How long to wait for the connection to open.
  static const Duration connectTimeout = Duration(seconds: 10);

  /// How long the whole call may take, connection included.
  static const Duration wholeTimeout = Duration(seconds: 15);

  /// The full address for one place, also used in the test notes.
  static Uri urlFor(FarmLocation place) =>
      Uri.https(host, path, <String, String>{
        'latitude': place.latitude.toString(),
        'longitude': place.longitude.toString(),
        'current': 'temperature_2m,weather_code,wind_speed_10m',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,'
            'precipitation_probability_max',
        'timezone': 'auto',
        'forecast_days': '3',
      });

  @override
  Future<Map<String, dynamic>> fetch(FarmLocation place) async {
    final HttpClient client = HttpClient()..connectionTimeout = connectTimeout;
    try {
      return await _get(client, urlFor(place)).timeout(wholeTimeout);
    } finally {
      // Always let the socket go, even when the call threw.
      client.close(force: true);
    }
  }

  Future<Map<String, dynamic>> _get(HttpClient client, Uri url) async {
    final HttpClientRequest request = await client.getUrl(url);
    final HttpClientResponse response = await request.close();
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException(
        'Weather request answered ${response.statusCode}',
        uri: url,
      );
    }
    final String body = await response.transform(utf8.decoder).join();
    return jsonDecode(body) as Map<String, dynamic>;
  }
}
