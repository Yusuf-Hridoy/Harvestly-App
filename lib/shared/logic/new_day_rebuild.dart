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

  @override
  void initState() {
    super.initState();
    _waitForNewDay();
  }

  @override
  void dispose() {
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
      setState(() {});
      _waitForNewDay();
    });
  }
}
