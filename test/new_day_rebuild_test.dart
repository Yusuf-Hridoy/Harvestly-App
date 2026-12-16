import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/logic/new_day_rebuild.dart';

/// A screen that only ever shows the date it was built with.
class _DayScreen extends StatefulWidget {
  const _DayScreen();

  @override
  State<_DayScreen> createState() => _DayScreenState();
}

class _DayScreenState extends State<_DayScreen> with NewDayRebuild<_DayScreen> {
  @override
  Widget build(BuildContext context) {
    final DateTime today = AppClock.today();
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Text('${today.year}-${today.month}-${today.day}'),
    );
  }
}

void main() {
  tearDown(AppClock.useRealClock);

  testWidgets('a screen left open follows the new day', (
    WidgetTester tester,
  ) async {
    AppClock.useFixed(DateTime(2026, 12, 31, 23, 59, 30));
    await tester.pumpWidget(const _DayScreen());
    expect(find.text('2026-12-31'), findsOneWidget);

    // Midnight goes by with nobody touching the phone.
    AppClock.useFixed(DateTime(2027, 1, 1, 0, 0, 5));
    await tester.pump(const Duration(minutes: 1));

    expect(find.text('2027-1-1'), findsOneWidget);
  });

  testWidgets('a phone that slept through midnight catches up on resume', (
    WidgetTester tester,
  ) async {
    AppClock.useFixed(DateTime(2026, 12, 31, 23, 0));
    await tester.pumpWidget(const _DayScreen());
    expect(find.text('2026-12-31'), findsOneWidget);

    // The phone sleeps through midnight, so the timer never fires, and
    // the user picks the app up again in the morning.
    AppClock.useFixed(DateTime(2027, 1, 1, 8, 0));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(find.text('2027-1-1'), findsOneWidget);

    // The timer was started again, so the next midnight is followed too.
    AppClock.useFixed(DateTime(2027, 1, 2, 0, 0, 5));
    await tester.pump(const Duration(days: 1));
    expect(find.text('2027-1-2'), findsOneWidget);
  });

  testWidgets('it keeps following the days after that', (
    WidgetTester tester,
  ) async {
    AppClock.useFixed(DateTime(2027, 1, 1, 23, 59, 30));
    await tester.pumpWidget(const _DayScreen());

    AppClock.useFixed(DateTime(2027, 1, 2, 0, 0, 5));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('2027-1-2'), findsOneWidget);

    AppClock.useFixed(DateTime(2027, 1, 3, 0, 0, 5));
    await tester.pump(const Duration(days: 1));
    expect(find.text('2027-1-3'), findsOneWidget);
  });
}
