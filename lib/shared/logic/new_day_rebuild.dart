import 'dart:async';

import 'package:flutter/widgets.dart';

import 'app_clock.dart';

/// Builds a screen again when the day turns over.
///
/// A screen that shows today's date, or groups by today, would otherwise
/// keep yesterday on a phone left open overnight. Mix this into its State
/// and the screen follows the new day on its own.
mixin NewDayRebuild<T extends StatefulWidget> on State<T> {
  Timer? _untilNewDay;
  _ResumeWatch? _watch;

  /// The day the screen was last built for.
  late DateTime _dayShown;

  @override
  void initState() {
    super.initState();
    _dayShown = AppClock.today();
    _watch = _ResumeWatch(_followTheDay);
    WidgetsBinding.instance.addObserver(_watch!);
    _waitForNewDay();
  }

  @override
  void dispose() {
    if (_watch != null) WidgetsBinding.instance.removeObserver(_watch!);
    _untilNewDay?.cancel();
    super.dispose();
  }

  /// Sleeps until just after midnight, builds again, then waits for the
  /// next one. The extra second keeps the timer from firing a moment early
  /// and still reading yesterday.
  void _waitForNewDay() {
    final DateTime now = AppClock.now();
    final DateTime nextDay = AppClock.dateOnly(now)
        .add(const Duration(days: 1, seconds: 1));
    _untilNewDay?.cancel();
    _untilNewDay = Timer(nextDay.difference(now), () {
      if (!mounted) return;
      _followTheDay();
    });
  }

  /// Builds again when the day has turned over, and waits for the next one.
  ///
  /// A timer does not run while the phone is in deep sleep, so a phone left
  /// overnight comes back with the timer still waiting for a midnight that
  /// has already gone by. Coming back to the app reads the date itself.
  void _followTheDay() {
    if (!mounted) return;
    final DateTime today = AppClock.today();
    if (today != _dayShown) {
      setState(() => _dayShown = today);
    }
    _waitForNewDay();
  }
}

/// Tells the screen when the app comes back to the front.
class _ResumeWatch extends WidgetsBindingObserver {
  _ResumeWatch(this.onResume);

  final VoidCallback onResume;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) onResume();
  }
}
