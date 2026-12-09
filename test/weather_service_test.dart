import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/weather/farm_locations.dart';
import 'package:harvestly/weather/weather_client.dart';
import 'package:harvestly/weather/weather_models.dart';
import 'package:harvestly/weather/weather_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_network.dart';

/// Now for every test here, unless a test moves it on.
DateTime _now = DateTime(2026, 11, 25, 9);

Future<WeatherService> _service(
  FakeWeatherClient client, {
  Map<String, Object> saved = const <String, Object>{},
}) async {
  SharedPreferences.setMockInitialValues(saved);
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return WeatherService(prefs, client);
}

void main() {
  setUp(() {
    _now = DateTime(2026, 11, 25, 9);
    AppClock.useFixed(_now);
  });
  tearDown(AppClock.useRealClock);

  /// Moves the clock on, which is how the tests age saved weather.
  void moveOn(Duration by) {
    _now = _now.add(by);
    AppClock.useFixed(_now);
  }

  group('reading one answer', () {
    test('the words and the warning come out of the codes', () {
      final WeatherReport report = WeatherReport.fromJson(
        sampleWeather(code: 2, rainChances: <int>[10, 80, 30]),
      );

      expect(report.current.temperatureText, '27°C');
      expect(report.current.words, 'Partly cloudy');
      expect(report.current.windText, '11 km/h');
      expect(report.warning, 'Rain tomorrow. Delay spraying.');
      expect(report.summaryLine, '27°C · Partly cloudy');
    });

    test('every weather code group has its words', () {
      expect(WeatherCodes.words(0), 'Clear');
      expect(WeatherCodes.words(2), 'Partly cloudy');
      expect(WeatherCodes.words(3), 'Cloudy');
      expect(WeatherCodes.words(45), 'Fog');
      expect(WeatherCodes.words(55), 'Drizzle');
      expect(WeatherCodes.words(63), 'Rain');
      expect(WeatherCodes.words(73), 'Snow');
      expect(WeatherCodes.words(81), 'Showers');
      expect(WeatherCodes.words(95), 'Thunderstorm');
      expect(WeatherCodes.words(7), 'Unknown');
    });

    test('the rain warning starts at 60 percent, not 59', () {
      final WeatherReport at59 = WeatherReport.fromJson(
        sampleWeather(rainChances: <int>[0, 59, 0]),
      );
      final WeatherReport at60 = WeatherReport.fromJson(
        sampleWeather(rainChances: <int>[0, 60, 0]),
      );

      expect(at59.warning, isNull);
      expect(at60.warning, 'Rain tomorrow. Delay spraying.');
    });
  });

  group('loading and saving', () {
    test('a good load is kept, and saved for the next start', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);

      await weather.load();

      expect(weather.state, WeatherState.loaded);
      expect(weather.report!.current.temperatureText, '27°C');
      expect(weather.updatedText, 'Updated just now');

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(WeatherService.cacheKeyFor(FarmLocations.dhaka)),
        isNotNull,
      );
    });

    test('saved weather is read back before any load', () async {
      final FakeWeatherClient first = FakeWeatherClient();
      final WeatherService weather = await _service(first);
      await weather.load();

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      final Map<String, Object> saved = <String, Object>{
        WeatherService.cacheKeyFor(FarmLocations.dhaka): prefs.getString(
          WeatherService.cacheKeyFor(FarmLocations.dhaka),
        )!,
      };

      final FakeWeatherClient second = FakeWeatherClient();
      final WeatherService again = await _service(second, saved: saved);

      expect(again.report, isNotNull);
      expect(second.calls, 0);
    });

    test('a load only happens when the saved weather is old', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);
      await weather.load();
      expect(client.calls, 1);

      moveOn(const Duration(minutes: 29));
      await weather.loadIfOld();
      expect(client.calls, 1);

      moveOn(const Duration(minutes: 2));
      await weather.loadIfOld();
      expect(client.calls, 2);
    });

    test('a failed load keeps the weather already in hand', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);
      await weather.load();

      moveOn(const Duration(hours: 3));
      client.failWith = const SocketException('no route to host');
      await weather.load();

      expect(weather.state, WeatherState.stale);
      expect(weather.report, isNotNull);
      expect(weather.updatedText, 'Updated 3 hours ago');
    });

    test('a first load that fails leaves nothing to show', () async {
      final FakeWeatherClient client = FakeWeatherClient(
        failWith: const SocketException('no route to host'),
      );
      final WeatherService weather = await _service(client);

      await weather.load();

      expect(weather.state, WeatherState.failed);
      expect(weather.report, isNull);
    });

    test('a timeout is a failed load like any other', () async {
      final FakeWeatherClient client = FakeWeatherClient(
        failWith: TimeoutException('took too long'),
      );
      final WeatherService weather = await _service(client);

      await weather.load();

      expect(weather.state, WeatherState.failed);
    });

    test('an answer that makes no sense is a failed load', () async {
      final FakeWeatherClient client = FakeWeatherClient(
        answer: <String, dynamic>{'nothing': 'useful'},
      );
      final WeatherService weather = await _service(client);

      await weather.load();

      expect(weather.state, WeatherState.failed);
    });
  });

  group('the place', () {
    test('a new install starts on Dhaka', () async {
      final WeatherService weather = await _service(FakeWeatherClient());
      expect(weather.place.id, 'dhaka');
    });

    test('picking another place saves it and loads it', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);
      await weather.load();

      await weather.setPlace(FarmLocations.byId('savar'));

      expect(weather.place.name, 'Savar');
      expect(client.asked.last.id, 'savar');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(WeatherService.placeKey), 'savar');
    });

    test('a place picked while a load is running still loads', () async {
      final FakeWeatherClient client = FakeWeatherClient()
        ..takes = const Duration(milliseconds: 50);
      final WeatherService weather = await _service(client);

      // Dhaka is on its way when the user picks Savar.
      final Future<void> first = weather.load();
      await weather.setPlace(FarmLocations.byId('savar'));
      await first;
      // The follow-up load for Savar starts as the Dhaka one lands.
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(weather.place.id, 'savar');
      expect(weather.state, WeatherState.loaded);
      expect(weather.report, isNotNull);
      expect(client.asked.last.id, 'savar');
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(
          WeatherService.cacheKeyFor(FarmLocations.byId('savar')),
        ),
        isNotNull,
      );
    });

    test('the answer for the place the user left is dropped', () async {
      final FakeWeatherClient client = FakeWeatherClient()
        ..takes = const Duration(milliseconds: 50);
      final WeatherService weather = await _service(client);

      final Future<void> first = weather.load();
      await weather.setPlace(FarmLocations.byId('savar'));
      await first;
      await Future<void>.delayed(const Duration(milliseconds: 120));

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(WeatherService.cacheKeyFor(FarmLocations.dhaka)),
        isNull,
      );
    });

    test('the saved place is used at the next start', () async {
      final WeatherService weather = await _service(
        FakeWeatherClient(),
        saved: <String, Object>{WeatherService.placeKey: 'khulna'},
      );

      expect(weather.place.name, 'Khulna');
    });

    test('the request carries that place and the fields we need', () {
      final Uri url = OpenMeteoClient.urlFor(FarmLocations.byId('savar'));

      expect(url.host, 'api.open-meteo.com');
      expect(url.queryParameters['latitude'], '23.86');
      expect(url.queryParameters['longitude'], '90.27');
      expect(
        url.queryParameters['current'],
        'temperature_2m,weather_code,wind_speed_10m',
      );
      expect(
        url.queryParameters['daily'],
        'weather_code,temperature_2m_max,temperature_2m_min,'
        'precipitation_probability_max',
      );
      expect(url.queryParameters['forecast_days'], '3');
    });
  });

  group('offline', () {
    test('nothing is asked for while the phone is offline', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);

      weather.setOffline(true);
      await weather.load();

      expect(client.calls, 0);
    });

    test('saved weather is shown as old while offline', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);
      await weather.load();

      weather.setOffline(true);

      expect(weather.state, WeatherState.stale);
      expect(weather.updatedText, "Updated just now · You're offline");
    });

    test('coming back online loads again only when it is old', () async {
      final FakeWeatherClient client = FakeWeatherClient();
      final WeatherService weather = await _service(client);
      await weather.load();
      expect(client.calls, 1);

      weather.setOffline(true);
      weather.setOffline(false);
      await Future<void>.delayed(Duration.zero);
      expect(client.calls, 1);

      moveOn(const Duration(minutes: 31));
      weather.setOffline(true);
      weather.setOffline(false);
      await Future<void>.delayed(Duration.zero);
      expect(client.calls, 2);
    });
  });

  group('how old the weather is, in words', () {
    test('every step the card shows', () {
      expect(WeatherAge.ago(_now), 'just now');
      expect(
        WeatherAge.ago(_now.subtract(const Duration(seconds: 59))),
        'just now',
      );
      expect(
        WeatherAge.ago(_now.subtract(const Duration(minutes: 1))),
        '1 minute ago',
      );
      expect(
        WeatherAge.ago(_now.subtract(const Duration(minutes: 5))),
        '5 minutes ago',
      );
      expect(
        WeatherAge.ago(_now.subtract(const Duration(hours: 1))),
        '1 hour ago',
      );
      expect(
        WeatherAge.ago(_now.subtract(const Duration(hours: 3))),
        '3 hours ago',
      );
      expect(
        WeatherAge.ago(_now.subtract(const Duration(days: 2))),
        '2 days ago',
      );
    });
  });
}
