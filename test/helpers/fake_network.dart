import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:harvestly/network/connection_watcher.dart';
import 'package:harvestly/weather/farm_locations.dart';
import 'package:harvestly/weather/weather_client.dart';

/// A connection the test drives, so no test needs connectivity_plus.
class FakeConnectivity implements ConnectivitySource {
  FakeConnectivity({this.startOnline = true});

  /// What the first check answers.
  final bool startOnline;

  final StreamController<List<ConnectivityResult>> _changes =
      StreamController<List<ConnectivityResult>>.broadcast();

  @override
  Future<List<ConnectivityResult>> checkNow() async =>
      startOnline ? _online : _offline;

  @override
  Stream<List<ConnectivityResult>> get changes => _changes.stream;

  /// Says the phone lost its network.
  void goOffline() => _changes.add(_offline);

  /// Says the phone has a network again.
  void goOnline() => _changes.add(_online);

  /// Says the list is empty, which also counts as offline.
  void sendNothing() => _changes.add(const <ConnectivityResult>[]);

  Future<void> close() => _changes.close();

  static const List<ConnectivityResult> _online = <ConnectivityResult>[
    ConnectivityResult.wifi,
  ];
  static const List<ConnectivityResult> _offline = <ConnectivityResult>[
    ConnectivityResult.none,
  ];
}

/// A weather client the test fills in, so no test calls the internet.
class FakeWeatherClient implements WeatherClient {
  FakeWeatherClient({this.answer, this.failWith});

  /// What the next call gives back. Null with [failWith] set means every
  /// call fails.
  Map<String, dynamic>? answer;

  /// What the next call throws, or null when it should work.
  Object? failWith;

  /// How long the call takes, so a test can check what is on screen while
  /// it is still running.
  Duration takes = Duration.zero;

  /// Every place the client was asked about, newest last.
  final List<FarmLocation> asked = <FarmLocation>[];

  /// How many calls were made.
  int get calls => asked.length;

  @override
  Future<Map<String, dynamic>> fetch(FarmLocation place) async {
    asked.add(place);
    if (takes > Duration.zero) await Future<void>.delayed(takes);
    final Object? failure = failWith;
    if (failure != null) throw failure;
    return answer ?? sampleWeather();
  }
}

/// One Open-Meteo answer, in the shape the real service sends.
///
/// The numbers are written out here rather than fetched, so the tests mean
/// the same thing on any day.
Map<String, dynamic> sampleWeather({
  double temperature = 27.4,
  int code = 2,
  double wind = 11.2,
  List<int> rainChances = const <int>[10, 20, 30],
  List<int> codes = const <int>[2, 3, 61],
  String firstDay = '2026-11-25',
}) {
  final DateTime first = DateTime.parse(firstDay);
  return <String, dynamic>{
    'current': <String, dynamic>{
      'temperature_2m': temperature,
      'weather_code': code,
      'wind_speed_10m': wind,
    },
    'daily': <String, dynamic>{
      'time': <String>[
        for (int day = 0; day < 3; day++)
          first.add(Duration(days: day)).toIso8601String().substring(0, 10),
      ],
      'weather_code': codes,
      'temperature_2m_max': <double>[29.1, 28.4, 27.0],
      'temperature_2m_min': <double>[17.2, 16.8, 18.1],
      'precipitation_probability_max': rainChances,
    },
  };
}
