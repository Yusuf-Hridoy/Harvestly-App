import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/network/connection_watcher.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:harvestly/weather/farm_locations.dart';
import 'package:harvestly/weather/weather_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_network.dart';
import 'helpers/pump_harvestly_app.dart';

/// Now for every test here, unless a test moves it on.
DateTime _now = DateTime(2026, 11, 25, 9);

/// What the app had saved for Dhaka, loaded [old] ago.
Map<String, Object> _savedWeather(Duration old) {
  final DateTime at = _now.subtract(old);
  return <String, Object>{
    'weather_data_dhaka':
        '{"at":"${at.toIso8601String()}","body":'
        '${_sampleBody()}}',
  };
}

String _sampleBody() =>
    '{"current":{"temperature_2m":27.4,"weather_code":2,'
    '"wind_speed_10m":11.2},"daily":{"time":["2026-11-25","2026-11-26",'
    '"2026-11-27"],"weather_code":[2,3,61],'
    '"temperature_2m_max":[29.1,28.4,27.0],'
    '"temperature_2m_min":[17.2,16.8,18.1],'
    '"precipitation_probability_max":[10,20,30]}}';

void main() {
  setUp(() {
    _now = DateTime(2026, 11, 25, 9);
    AppClock.useFixed(_now);
  });
  tearDown(AppClock.useRealClock);

  testWidgets('Loading: grey shapes while the first load is out', (
    WidgetTester tester,
  ) async {
    final FakeWeatherClient client = FakeWeatherClient()
      ..takes = const Duration(seconds: 2);

    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: client,
    );

    expect(byTestId(TestIds.homeWeatherLoading), findsOneWidget);
    expect(byTestId(TestIds.homeWeatherTempText), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(byTestId(TestIds.homeWeatherLoading), findsNothing);
  });

  testWidgets('Loaded: the weather, the place and when it came in', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: FakeWeatherClient(),
    );
    await tester.pumpAndSettle();

    expect(textOfTestId(tester, TestIds.homeWeatherTempText), '27°C');
    expect(
      textOfTestId(tester, TestIds.homeWeatherSummaryText),
      'Partly cloudy',
    );
    expect(
      textOfTestId(tester, TestIds.homeWeatherUpdatedText),
      'Dhaka · Updated just now',
    );
    expect(byTestId(TestIds.homeWeatherForecastLink), findsOneWidget);
  });

  testWidgets('Loaded: the rain warning shows at 60 percent', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: FakeWeatherClient(
        answer: sampleWeather(rainChances: <int>[0, 60, 0]),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      textOfTestId(tester, TestIds.homeWeatherWarningText),
      'Rain tomorrow. Delay spraying.',
    );
  });

  testWidgets("Couldn't load: the message and Try again", (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: FakeWeatherClient(
        failWith: const SocketException('no route to host'),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      textOfTestId(tester, TestIds.homeWeatherErrorText),
      WeatherService.failedMessage,
    );
    expect(byTestId(TestIds.homeWeatherRetryButton), findsOneWidget);
    expect(byTestId(TestIds.homeWeatherTempText), findsNothing);
  });

  testWidgets('Old data: the saved weather, with how old it is', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      savedSettings: _savedWeather(const Duration(hours: 3)),
      weatherClient: FakeWeatherClient(
        failWith: const SocketException('no route to host'),
      ),
    );
    await tester.pumpAndSettle();

    expect(textOfTestId(tester, TestIds.homeWeatherTempText), '27°C');
    expect(
      textOfTestId(tester, TestIds.homeWeatherUpdatedText),
      'Dhaka · Updated 3 hours ago',
    );
  });

  testWidgets('Old data: offline is said on the same line', (
    WidgetTester tester,
  ) async {
    final TestAppParts parts = await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      savedSettings: _savedWeather(const Duration(minutes: 5)),
      weatherClient: FakeWeatherClient(),
    );
    await tester.pumpAndSettle();

    parts.connection.goOffline();
    await tester.pump(ConnectionWatcher.settleFor * 2);
    await tester.pumpAndSettle();

    expect(
      textOfTestId(tester, TestIds.homeWeatherUpdatedText),
      "Dhaka · Updated 5 minutes ago · You're offline",
    );
  });

  testWidgets('Try again while offline says so and asks for nothing', (
    WidgetTester tester,
  ) async {
    final FakeWeatherClient client = FakeWeatherClient(
      failWith: const SocketException('no route to host'),
    );
    final TestAppParts parts = await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: client,
    );
    await tester.pumpAndSettle();

    parts.connection.goOffline();
    await tester.pump(ConnectionWatcher.settleFor * 2);
    await tester.pumpAndSettle();

    final int before = client.calls;
    await tester.tap(byTestId(TestIds.homeWeatherRetryButton));
    await tester.pumpAndSettle();

    expect(find.text(WeatherService.offlineMessage), findsOneWidget);
    expect(client.calls, before);
  });

  testWidgets('saved weather is still shown while a new load runs', (
    WidgetTester tester,
  ) async {
    final FakeWeatherClient client = FakeWeatherClient()
      ..takes = const Duration(seconds: 2);

    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      savedSettings: _savedWeather(const Duration(hours: 2)),
      weatherClient: client,
    );

    // The load is still out, and the card shows the saved weather rather
    // than flashing the grey shapes.
    expect(byTestId(TestIds.homeWeatherLoading), findsNothing);
    expect(byTestId(TestIds.homeWeatherTempText), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('the Forecast screen shows the three days and the credit', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: FakeWeatherClient(
        answer: sampleWeather(
          rainChances: <int>[10, 80, 30],
          firstDay: '2026-11-25',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(byTestId(TestIds.homeWeatherForecastLink));
    await tester.pumpAndSettle();

    expect(byTestId(TestIds.forecastScreen), findsOneWidget);
    expect(find.text('Weather · Dhaka'), findsOneWidget);
    expect(textOfTestId(tester, TestIds.forecastCurrentTempText), '27°C');
    expect(textOfTestId(tester, TestIds.forecastWindText), 'Wind 11 km/h');
    expect(textOfTestId(tester, TestIds.forecastDayName(1)), 'Today');
    expect(textOfTestId(tester, TestIds.forecastDayName(2)), 'Tomorrow');
    expect(textOfTestId(tester, TestIds.forecastDayName(3)), 'Fri 27 Nov');
    expect(textOfTestId(tester, TestIds.forecastDayRain(2)), 'Rain 80%');
    expect(textOfTestId(tester, TestIds.forecastDayHigh(1)), '29°');
    expect(textOfTestId(tester, TestIds.forecastDayLow(1)), '17°');
    expect(byTestId(TestIds.forecastCreditLink), findsOneWidget);
    expect(
      textOfTestId(tester, TestIds.forecastWarningText),
      'Rain tomorrow. Delay spraying.',
    );
  });

  testWidgets('picking another place reloads and the line follows', (
    WidgetTester tester,
  ) async {
    final FakeWeatherClient client = FakeWeatherClient();
    final TestAppParts parts = await pumpHarvestlyApp(
      tester,
      startAccount: DemoAccounts.farmer,
      weatherClient: client,
    );
    await tester.pumpAndSettle();

    await parts.weather.setPlace(FarmLocations.byId('savar'));
    await tester.pumpAndSettle();

    expect(client.asked.last.id, 'savar');
    expect(
      textOfTestId(tester, TestIds.homeWeatherUpdatedText),
      'Savar · Updated just now',
    );
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(WeatherService.placeKey), 'savar');
  });
}
