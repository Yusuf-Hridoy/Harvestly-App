import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../shared/logic/app_clock.dart';
import 'farm_locations.dart';
import 'weather_client.dart';
import 'weather_models.dart';

/// What the weather card and the Forecast screen are showing.
enum WeatherState {
  /// Nothing is saved for this place yet and a load is running.
  loading,

  /// Weather that came in and nothing has gone wrong since.
  loaded,

  /// A load failed and there is nothing saved to fall back on.
  failed,

  /// A load failed, or the phone is offline, but saved weather is there.
  /// It is shown faded, with how old it is.
  stale,
}

/// Holds the weather, saves it, and says which of the four states to show.
///
/// Farm data never leaves the phone; this is the only part of Harvestly
/// that uses the internet, apart from the Farming tips pages.
class WeatherService extends ChangeNotifier {
  WeatherService(this._prefs, this._client) {
    _place = FarmLocations.byId(_prefs.getString(placeKey));
    _readSaved();
  }

  /// Where the chosen place is saved.
  static const String placeKey = 'weather_place';

  /// The start of the key one place's saved weather is kept under.
  static const String cacheKeyPrefix = 'weather_data_';

  /// Saved weather older than this is loaded again at start-up and when the
  /// app comes back to the front.
  static const Duration freshFor = Duration(minutes: 30);

  /// Shown when a load fails and there is nothing saved.
  static const String failedTitle = "Couldn't load weather";
  static const String failedMessage = 'Something went wrong. Please try again.';

  /// Shown when the user asks for a load with no network.
  static const String offlineMessage =
      "You're offline. Try again when you're back online.";

  final SharedPreferences _prefs;
  final WeatherClient _client;

  FarmLocation _place = FarmLocations.dhaka;
  WeatherReport? _report;
  DateTime? _loadedAt;
  bool _loading = false;
  bool _failed = false;
  bool _offline = false;

  /// The place the weather is shown for.
  FarmLocation get place => _place;

  /// The weather in hand, saved or fresh. Null when there is none.
  WeatherReport? get report => _report;

  /// When the weather in hand came in. Null when there is none.
  DateTime? get loadedAt => _loadedAt;

  /// Whether a load is running now.
  bool get isLoading => _loading;

  /// Whether the phone has no network, as the connection watcher sees it.
  bool get isOffline => _offline;

  /// The storage key one place's weather is saved under.
  static String cacheKeyFor(FarmLocation place) => '$cacheKeyPrefix${place.id}';

  /// Which of the four states the screens should draw.
  WeatherState get state {
    if (_report == null) {
      if (_failed && !_loading) return WeatherState.failed;
      return _loading ? WeatherState.loading : WeatherState.failed;
    }
    return _failed || _offline ? WeatherState.stale : WeatherState.loaded;
  }

  /// "Updated just now", with " · You're offline" added when offline.
  String get updatedText {
    final DateTime? at = _loadedAt;
    if (at == null) return '';
    final String line = 'Updated ${WeatherAge.ago(at)}';
    return _offline ? "$line · You're offline" : line;
  }

  /// "Savar · Updated just now", the line under the weather on Home.
  String get placeAndUpdatedText => '${_place.name} · $updatedText';

  /// Whether the weather in hand is older than half an hour.
  bool get isStale {
    final DateTime? at = _loadedAt;
    return at == null || AppClock.now().difference(at) >= freshFor;
  }

  /// Tells the service whether the phone has a network.
  ///
  /// Coming back online loads the weather again when what is saved has gone
  /// old, which is what the brief asks for.
  void setOffline(bool offline) {
    if (_offline == offline) return;
    final bool cameBack = _offline && !offline;
    _offline = offline;
    notifyListeners();
    if (cameBack && isStale) load();
  }

  /// Loads at start-up and when the app comes back to the front.
  ///
  /// It only asks when the saved weather has gone old, so coming back to
  /// the app does not call out every time.
  Future<void> loadIfOld() async {
    if (!isStale) return;
    await load();
  }

  /// Loads now. Pull to refresh uses this.
  ///
  /// While offline it asks for nothing: the caller shows [offlineMessage]
  /// instead.
  Future<void> load() async {
    if (_offline || _loading) return;
    _loading = true;
    // Saved weather stays on screen while the new one is on its way, so
    // the card never flashes a placeholder over good data.
    notifyListeners();

    final FarmLocation asked = _place;
    // True when the user picked another place while this was in the air.
    // The answer in hand is for the place they left, so it is dropped and
    // the new place is asked for instead. Without this the new place would
    // sit on "Couldn't load" until something else asked again.
    bool placeChanged = false;
    try {
      final Map<String, dynamic> body = await _client.fetch(asked);
      final WeatherReport report = WeatherReport.fromJson(body);
      if (asked.id != _place.id) {
        placeChanged = true;
      } else {
        _report = report;
        _loadedAt = AppClock.now();
        _failed = false;
        await _prefs.setString(
          cacheKeyFor(asked),
          jsonEncode(<String, dynamic>{
            'at': _loadedAt!.toIso8601String(),
            'body': body,
          }),
        );
      }
    } catch (error) {
      debugPrint('Harvestly weather: could not load ($error)');
      if (asked.id != _place.id) {
        // The place is gone, so its failure says nothing about the new one.
        placeChanged = true;
      } else {
        // A failed load never throws away good saved weather.
        _failed = true;
      }
    } finally {
      _loading = false;
      notifyListeners();
    }

    if (placeChanged && isStale) await load();
  }

  /// Saves the chosen place and loads its weather.
  Future<void> setPlace(FarmLocation place) async {
    if (place.id == _place.id) return;
    _place = place;
    _report = null;
    _loadedAt = null;
    _failed = false;
    await _prefs.setString(placeKey, place.id);
    _readSaved();
    notifyListeners();
    // A place with nothing saved, or with old saved weather, is loaded now.
    await loadIfOld();
  }

  /// Reads whatever is saved for the chosen place, so the card has
  /// something to show before the first load answers.
  void _readSaved() {
    final String? stored = _prefs.getString(cacheKeyFor(_place));
    if (stored == null) return;
    try {
      final Map<String, dynamic> json =
          jsonDecode(stored) as Map<String, dynamic>;
      _report = WeatherReport.fromJson(json['body'] as Map<String, dynamic>);
      _loadedAt = DateTime.parse(json['at'] as String);
    } catch (error) {
      debugPrint('Harvestly weather: saved weather could not be read ($error)');
      _report = null;
      _loadedAt = null;
    }
  }
}
