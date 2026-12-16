import 'package:material_ui/material_ui.dart';

/// The moment a log out sends the open tabs to the login screen.
///
/// Logging out does not send one screen to /login: it sends every tab the
/// user had open, one after another, and each one would otherwise ask the
/// login screen to come back to it. While the sweep is on, the router drops
/// all of them and shows a plain login screen, so the next login starts on
/// Home. A link that arrives later still works, because the sweep is over
/// by the time the app is sitting on the login screen.
class LogOutSweep {
  const LogOutSweep._();

  static bool _on = false;

  /// True while the tabs left behind are still being swept away.
  static bool get isOn => _on;

  /// Starts the sweep. It ends once the app has drawn the login screen,
  /// which takes two frames: one for the log out, one for the screens that
  /// follow it.
  static void start() {
    _on = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _on = false);
    });
  }

  /// Ends the sweep at once. For tests.
  @visibleForTesting
  static void end() => _on = false;
}
