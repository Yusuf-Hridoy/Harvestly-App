import 'package:flutter/semantics.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/network/connection_watcher.dart';
import 'package:harvestly/shared/testing/test_ids.dart';
import 'package:harvestly/shared/widgets/offline_banner.dart';

import 'helpers/fake_network.dart';
import 'helpers/pump_harvestly_app.dart';

import 'package:harvestly/data/demo_accounts.dart';

void main() {
  group('the watcher on its own', () {
    test('an empty list counts as offline', () async {
      final FakeConnectivity connection = FakeConnectivity();
      final ConnectionWatcher watcher = ConnectionWatcher(source: connection);
      addTearDown(watcher.dispose);
      addTearDown(connection.close);

      connection.sendNothing();
      await Future<void>.delayed(ConnectionWatcher.settleFor * 2);

      expect(watcher.isOffline, isTrue);
    });

    test('the change waits out its second before it counts', () async {
      final FakeConnectivity connection = FakeConnectivity();
      final ConnectionWatcher watcher = ConnectionWatcher(source: connection);
      addTearDown(watcher.dispose);
      addTearDown(connection.close);

      connection.goOffline();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      expect(watcher.isOffline, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 900));
      expect(watcher.isOffline, isTrue);
    });

    test('a flicker back and forth changes nothing', () async {
      final FakeConnectivity connection = FakeConnectivity();
      final ConnectionWatcher watcher = ConnectionWatcher(source: connection);
      addTearDown(watcher.dispose);
      addTearDown(connection.close);

      connection.goOffline();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      connection.goOnline();
      await Future<void>.delayed(ConnectionWatcher.settleFor * 2);

      expect(watcher.isOffline, isFalse);
    });
  });

  group('the banner on screen', () {
    testWidgets('it is not there while the phone is online', (
      WidgetTester tester,
    ) async {
      await pumpHarvestlyApp(tester, startAccount: DemoAccounts.farmer);

      expect(byTestId(TestIds.offlineBanner), findsNothing);
    });

    testWidgets('it shows a second after the network goes', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );

      parts.connection.goOffline();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(byTestId(TestIds.offlineBanner), findsNothing);

      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump();
      expect(byTestId(TestIds.offlineBanner), findsOneWidget);
      expect(find.text(OfflineBanner.message), findsOneWidget);
    });

    testWidgets('it goes again when the network comes back', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );

      parts.connection.goOffline();
      await tester.pump(ConnectionWatcher.settleFor * 2);
      await tester.pump();
      expect(byTestId(TestIds.offlineBanner), findsOneWidget);

      parts.connection.goOnline();
      await tester.pump(ConnectionWatcher.settleFor * 2);
      await tester.pump();
      expect(byTestId(TestIds.offlineBanner), findsNothing);
    });

    testWidgets('a flicker never flashes the banner', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );

      parts.connection.goOffline();
      await tester.pump(const Duration(milliseconds: 400));
      parts.connection.goOnline();
      await tester.pump(ConnectionWatcher.settleFor * 2);
      await tester.pump();

      expect(byTestId(TestIds.offlineBanner), findsNothing);
    });

    testWidgets('the farm still works with the banner up', (
      WidgetTester tester,
    ) async {
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );

      parts.connection.goOffline();
      await tester.pump(ConnectionWatcher.settleFor * 2);
      await tester.pumpAndSettle();

      expect(byTestId(TestIds.offlineBanner), findsOneWidget);
      // Home is still there under it, money and all.
      expect(byTestId(TestIds.homeScreen), findsOneWidget);
      expect(byTestId(TestIds.homeStatProfitCard), findsOneWidget);
    });

    testWidgets('Appium can see the bar in the accessibility tree', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle semantics = tester.ensureSemantics();
      final TestAppParts parts = await pumpHarvestlyApp(
        tester,
        startAccount: DemoAccounts.farmer,
      );

      parts.connection.goOffline();
      await tester.pump(ConnectionWatcher.settleFor * 2);
      await tester.pumpAndSettle();

      // The open screen would otherwise block everything drawn before it,
      // and the bar would be on the phone but not in the tree Appium
      // reads, so this looks at the tree itself and not the widgets.
      final List<String> ids = <String>[];
      void walk(SemanticsNode node) {
        ids.add(node.identifier);
        node.visitChildren((SemanticsNode child) {
          walk(child);
          return true;
        });
      }

      walk(tester.semantics.find(find.byType(MaterialApp)));

      expect(ids, contains(TestIds.offlineBanner));
      expect(ids, contains(TestIds.homeScreen));
      semantics.dispose();
    });
  });
}
