import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';

/// Where the connection answers come from.
///
/// The app uses [PluginConnectivity], which is connectivity_plus. Tests
/// use a fake, so no test needs the plugin.
abstract class ConnectivitySource {
  /// What the phone is connected to right now.
  Future<List<ConnectivityResult>> checkNow();

  /// Every change from now on.
  Stream<List<ConnectivityResult>> get changes;
}

/// The real source: connectivity_plus.
class PluginConnectivity implements ConnectivitySource {
  PluginConnectivity([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<List<ConnectivityResult>> checkNow() =>
      _connectivity.checkConnectivity();

  @override
  Stream<List<ConnectivityResult>> get changes =>
      _connectivity.onConnectivityChanged;
}

/// Says whether the phone has a network, as one yes or no.
///
/// connectivity_plus answers with a list, because a phone can be on Wi-Fi
/// and mobile data at once. Harvestly only cares about one thing: is there
/// anything at all. An empty list, or a list holding nothing but `none`,
/// counts as offline.
///
/// This reports a *network*, not real internet. A Wi-Fi with no way out
/// still counts as online here, and a weather load on it then fails and
/// shows "Couldn't load" or the saved weather instead.
class ConnectionWatcher extends ChangeNotifier {
  ConnectionWatcher({ConnectivitySource? source})
    : _source = source ?? PluginConnectivity() {
    _changes = _source.changes.listen(_sawResults);
    unawaited(_readNow());
  }

  /// How long one answer has to hold before the banner follows it.
  ///
  /// A phone moving from Wi-Fi to mobile data drops out for a moment.
  /// Without this wait the banner would flash for no reason.
  static const Duration settleFor = Duration(seconds: 1);

  final ConnectivitySource _source;
  StreamSubscription<List<ConnectivityResult>>? _changes;
  Timer? _settling;

  bool _offline = false;

  /// Whether the phone has no network, after the one second wait.
  bool get isOffline => _offline;

  /// Whether a change is waiting out its second.
  bool get isSettling => _settling != null;

  Future<void> _readNow() async {
    try {
      _sawResults(await _source.checkNow());
    } catch (error) {
      debugPrint('Harvestly network: could not read the connection ($error)');
    }
  }

  void _sawResults(List<ConnectivityResult> results) {
    final bool offline =
        results.isEmpty ||
        results.every(
          (ConnectivityResult result) => result == ConnectivityResult.none,
        );
    if (offline == _offline) {
      // Back where it already was, so a flicker changes nothing.
      _settling?.cancel();
      _settling = null;
      return;
    }
    _settling?.cancel();
    _settling = Timer(settleFor, () {
      _settling = null;
      _offline = offline;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _settling?.cancel();
    unawaited(_changes?.cancel());
    super.dispose();
  }
}
