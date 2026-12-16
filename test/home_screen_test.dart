import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/data/animal_models.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/features/home/widgets/empty_farm_card.dart';
import 'package:harvestly/features/home/widgets/harvest_soon_card.dart';
import 'package:harvestly/features/home/widgets/stat_card.dart';
import 'package:harvestly/shared/widgets/weather_card.dart';
import 'package:harvestly/shared/logic/app_clock.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/pump_harvestly_app.dart';

/// Reads the style of the first Text widget that shows [text].
TextStyle? _styleOf(WidgetTester tester, String text) {
  return tester.widget<Text>(find.text(text).first).style;
}

void main() {
  testWidgets('the farmer account shows 4 stat cards and the harvest card', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    expect(find.byType(StatCard), findsNWidgets(4));
    expect(find.byType(HarvestSoonCard), findsOneWidget);
    expect(find.byType(WeatherCard), findsOneWidget);
    expect(find.text('Tk 12,400'), findsOneWidget);
    expect(find.text('12 days left'), findsOneWidget);
  });

  testWidgets('the poultry account hides the harvest card', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.poultry);

    expect(find.byType(StatCard), findsNWidgets(4));
    expect(find.byType(HarvestSoonCard), findsNothing);
    // Phase 6 works the profit out from the real money entries: the
    // poultry sample sells Tk 3,900 of eggs and buys Tk 1,600 of feed.
    expect(find.text('Tk 2,300'), findsOneWidget);
  });

  testWidgets('the new account shows the empty farm card and no stat cards', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.newFarm);

    expect(find.byType(EmptyFarmCard), findsOneWidget);
    expect(find.byType(StatCard), findsNothing);
    // The weather is about the farm's place, not its data, so an empty
    // farm gets the card too.
    expect(find.byType(WeatherCard), findsOneWidget);
    expect(find.byType(HarvestSoonCard), findsNothing);
    expect(find.text('Welcome to Harvestly'), findsOneWidget);
  });

  testWidgets('the greeting uses the first name only', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    expect(find.textContaining('Rahim'), findsOneWidget);
    expect(find.textContaining('Rahim Uddin'), findsNothing);
  });

  testWidgets('ticking a task strikes it through', (WidgetTester tester) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    const String title = 'Water tomato beds';
    expect(
      _styleOf(tester, title)?.decoration,
      isNot(TextDecoration.lineThrough),
    );

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();

    expect(_styleOf(tester, title)?.decoration, TextDecoration.lineThrough);
  });

  // Phase 4 turned the Home tasks into real saved tasks, so this now reads
  // a task that was really done today instead of a fixed flag. The poultry
  // account is used because its two open tasks leave room for the done one;
  // the farmer's three open tasks fill the card on their own.
  testWidgets('a task done today is struck through', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.poultry);

    expect(
      _styleOf(tester, 'Check the hatching tray')?.decoration,
      TextDecoration.lineThrough,
    );
  });

  testWidgets('the bell shows the later phase message', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Notifications come in a later phase.'), findsOneWidget);
  });

  // Phase 4 replaced the Tasks placeholder with the real list.
  testWidgets('See all opens the Tasks tab', (WidgetTester tester) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();

    expect(byTestId(TestIds.tasksScreen), findsOneWidget);
  });

  testWidgets('Add your first field opens the Fields tab', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.newFarm);

    await tester.tap(find.text('Add your first field'));
    await tester.pumpAndSettle();

    // Phase 2 replaced the Fields placeholder with the real, empty list.
    expect(find.text('No fields yet'), findsOneWidget);
  });
  group('animals on Home', () {
    setUp(() => AppClock.useFixed(DateTime(2026, 11, 24)));
    tearDown(AppClock.useRealClock);

    testWidgets('Eggs today adds up every flock\'s log for today', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      // Flock A logged 18 and the duck pond 4.
      expect(
        find.descendant(
          of: byTestId(TestIds.homeStatEggsCard),
          matching: find.text('22'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the poultry account has its own eggs count', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.poultry);

      expect(
        find.descendant(
          of: byTestId(TestIds.homeStatEggsCard),
          matching: find.text('26'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('the animal health card shows the most late task', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      expect(byTestId(TestIds.homeAnimalHealthCard), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.homeAnimalHealthTitleText),
        'Foot-and-mouth vaccine · Cow shed',
      );
      expect(
        textOfTestId(tester, TestIds.homeAnimalHealthStateText),
        'Late by 4 days',
      );
    });

    testWidgets('with nothing late it shows the next task inside a week', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.poultry);

      expect(
        textOfTestId(tester, TestIds.homeAnimalHealthTitleText),
        'Fowl pox vaccine · Backyard flock',
      );
      expect(
        textOfTestId(tester, TestIds.homeAnimalHealthStateText),
        'Coming up · 27 Nov 2026',
      );
    });

    testWidgets('tapping the card opens that group on its Health tab', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      await tester.tap(byTestId(TestIds.homeAnimalHealthCard));
      await tester.pumpAndSettle();

      expect(textOfTestId(tester, TestIds.groupDetailTitleText), 'Cow shed');
      expect(byTestId(TestIds.healthTab), findsOneWidget);
      expect(
        textOfTestId(tester, TestIds.healthTaskItemTitle(1)),
        'Foot-and-mouth vaccine',
      );
    });

    testWidgets('the card hides when nothing needs attention soon', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.poultry,
      );

      await parts.farm.markTaskDone(groupId: 'group-1', taskId: 'task-1');
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.homeAnimalHealthCard), findsNothing);
    });

    testWidgets('the welcome card needs no fields, no groups and no tasks', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.newFarm,
      );

      expect(find.byType(EmptyFarmCard), findsOneWidget);

      await parts.farm.addGroup(
        name: 'First flock',
        type: AnimalType.hens,
        count: 6,
        startedOn: AppClock.today(),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EmptyFarmCard), findsNothing);
      expect(find.byType(WeatherCard), findsOneWidget);
    });
  });

  testWidgets('the bell has no made up count beside it', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    expect(byTestId(TestIds.homeNotificationsButton), findsOneWidget);
    // The badge used to read "3" whatever had happened. No stat on the
    // farmer's Home is a bare 3, so nothing should carry that text.
    expect(find.text('3'), findsNothing);
  });

  testWidgets('the fields card and the crops card open the Fields tab', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    await tester.tap(byTestId(TestIds.homeStatFieldsCard));
    await tester.pumpAndSettle();
    expect(byTestId(TestIds.fieldsScreen), findsOneWidget);

    await tester.tap(byTestId(TestIds.tabHomeButton));
    await tester.pumpAndSettle();
    await tester.tap(byTestId(TestIds.homeStatCropsCard));
    await tester.pumpAndSettle();
    expect(byTestId(TestIds.fieldsScreen), findsOneWidget);
  });

  testWidgets('the eggs card opens the Animals tab', (
    WidgetTester tester,
  ) async {
    await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

    await tester.tap(byTestId(TestIds.homeStatEggsCard));
    await tester.pumpAndSettle();

    expect(byTestId(TestIds.animalsScreen), findsOneWidget);
  });
}
