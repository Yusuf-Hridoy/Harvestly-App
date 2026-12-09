import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:harvestly/app/harvestly_app.dart';
import 'package:harvestly/data/demo_accounts.dart';
import 'package:harvestly/data/farm_repository.dart';
import 'package:harvestly/features/login/login_controller.dart';
import 'package:harvestly/camera/camera_permission.dart';
import 'package:harvestly/data/photo_store.dart';
import 'package:harvestly/features/settings/theme_controller.dart';
import 'package:harvestly/notifications/notification_service.dart';
import 'package:harvestly/shared/app_info/app_version_reader.dart';
import 'package:harvestly/shared/session/session_store.dart';
import 'package:harvestly/network/connection_watcher.dart';
import 'package:harvestly/shared/testing/test_id_wrapper.dart';
import 'package:harvestly/weather/weather_service.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_camera.dart';
import 'fake_network.dart';
import 'fake_notifications.dart';

/// The controllers a pumped test app is built from, so a test can read them.
class TestAppParts {
  const TestAppParts({
    required this.login,
    required this.theme,
    required this.farm,
    required this.prefs,
    required this.notifications,
    required this.plugin,
    required this.settings,
    required this.camera,
    required this.picker,
    required this.cameraSettings,
    required this.photos,
    required this.weather,
    required this.weatherClient,
    required this.connection,
  });

  final LoginController login;
  final ThemeController theme;
  final FarmRepository farm;
  final SharedPreferences prefs;

  /// The real service, driving a fake plugin.
  final NotificationService notifications;

  /// What the app asked Android to do.
  final FakeNotificationPlugin plugin;

  /// The pretend Android version and settings page.
  final FakeSettingsChannel settings;

  /// The pretend camera, gallery and Android camera permission.
  final FakeCameraService camera;
  final FakePhotoPicker picker;
  final FakeCameraSettings cameraSettings;

  /// Where diary photos go. A folder of its own per test.
  final PhotoStore photos;

  /// The real weather service, driving a fake client, and the fake
  /// connection the test can switch on and off.
  final WeatherService weather;
  final FakeWeatherClient weatherClient;
  final FakeConnectivity connection;
}

/// Starts Harvestly inside a test, the same way main.dart does.
///
/// Pass [startAccount] to begin already logged in, and [startLocation] to
/// open on one screen the way a deep link does, with nothing behind it.
Future<TestAppParts> pumpHarvestlyApp(
  WidgetTester tester, {
  DemoAccount? startAccount,
  Map<String, Object> savedSettings = const <String, Object>{},
  bool notificationsAllowed = true,
  bool grantOnRequest = true,
  int androidVersion = 33,
  bool cameraAllowed = true,
  bool cameraAskedBefore = false,
  Directory? photoRoot,
  bool startOnline = true,
  FakeWeatherClient? weatherClient,
  String? startLocation,
}) async {
  SharedPreferences.setMockInitialValues(savedSettings);

  // A tall phone-sized screen, so a whole screen is built in one go.
  // Home grew another card in Phase 4, so the window grew with it.
  tester.view.physicalSize = const Size(1200, 5200);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final SharedPreferences prefs = await SharedPreferences.getInstance();
  if (cameraAskedBefore) {
    await prefs.setBool(CameraPermissionGate.askedKey, true);
  }
  final LoginController login = LoginController(
    SessionStore(prefs),
    startAccount: startAccount,
  );
  final ThemeController theme = ThemeController(prefs);

  // Photos go in a folder of this test's own, so nothing is written where
  // the real app would put it.
  final Directory root =
      photoRoot ?? Directory.systemTemp.createTempSync('harvestly-test');
  if (photoRoot == null) {
    addTearDown(() {
      if (root.existsSync()) root.deleteSync(recursive: true);
    });
  }
  final PhotoStore photos = PhotoStore(root: root);
  final FarmRepository farm = FarmRepository(prefs, photos: photos);

  final FakeNotificationPlugin plugin = FakeNotificationPlugin()
    ..enabled = notificationsAllowed
    ..grantOnRequest = grantOnRequest;
  final FakeSettingsChannel settings = FakeSettingsChannel(
    version: androidVersion,
  );
  final NotificationService notifications = NotificationService(
    plugin: plugin,
    prefs: prefs,
    settings: settings,
  );
  await notifications.start();

  final FakeWeatherClient fakeWeather = weatherClient ?? FakeWeatherClient();
  final WeatherService weather = WeatherService(prefs, fakeWeather);
  final FakeConnectivity connection = FakeConnectivity(
    startOnline: startOnline,
  );
  final ConnectionWatcher watcher = ConnectionWatcher(source: connection);
  addTearDown(connection.close);

  final FakeCameraService camera = FakeCameraService();
  final FakePhotoPicker picker = FakePhotoPicker();
  final FakeCameraSettings cameraSettings = FakeCameraSettings(
    granted: cameraAllowed,
    version: androidVersion,
  );

  await tester.pumpWidget(
    HarvestlyApp(
      loginController: login,
      themeController: theme,
      farmRepository: farm,
      notifications: notifications,
      cameraService: camera,
      cameraPermission: CameraPermissionGate(
        prefs: prefs,
        settings: cameraSettings,
      ),
      photoPicker: picker,
      appVersion: const AppVersion(name: '0.2.0', code: '2'),
      weatherService: weather,
      connectionWatcher: watcher,
      initialLocation: startLocation,
    ),
  );
  await tester.pumpAndSettle();

  return TestAppParts(
    login: login,
    theme: theme,
    farm: farm,
    prefs: prefs,
    notifications: notifications,
    plugin: plugin,
    settings: settings,
    camera: camera,
    picker: picker,
    cameraSettings: cameraSettings,
    photos: photos,
    weather: weather,
    weatherClient: fakeWeather,
    connection: connection,
  );
}

/// Finds the widget carrying a test ID, the same ID Appium uses on Android.
Finder byTestId(String id) => find.byWidgetPredicate(
  (Widget widget) => widget is TestId && widget.id == id,
);

/// The text inside the widget carrying a test ID.
String textOfTestId(WidgetTester tester, String id) => tester
    .widget<Text>(
      find.descendant(of: byTestId(id), matching: find.byType(Text)),
    )
    .data!;
