import 'dart:async';

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../camera/camera_permission.dart';
import '../camera/camera_service.dart';
import '../camera/photo_picker.dart';
import '../data/demo_accounts.dart';
import '../data/farm_repository.dart';
import '../data/task_models.dart';
import '../features/login/login_controller.dart';
import '../features/money/money_screen.dart';
import '../features/settings/theme_controller.dart';
import '../network/connection_watcher.dart';
import '../notifications/notification_service.dart';
import '../shared/logic/app_clock.dart';
import '../shared/app_info/app_version_reader.dart';
import '../shared/widgets/offline_banner.dart';
import '../weather/weather_service.dart';
import 'app_router.dart';
import 'app_theme.dart';
import 'deep_links.dart';

/// The root widget: themes, providers and the router.
class HarvestlyApp extends StatefulWidget {
  const HarvestlyApp({
    super.key,
    required this.loginController,
    required this.themeController,
    required this.farmRepository,
    required this.notifications,
    required this.cameraService,
    required this.cameraPermission,
    required this.photoPicker,
    required this.appVersion,
    required this.weatherService,
    required this.connectionWatcher,
    this.initialLocation,
  });

  final LoginController loginController;
  final ThemeController themeController;
  final FarmRepository farmRepository;
  final NotificationService notifications;

  /// The camera, the flag that remembers whether Android has been asked,
  /// and the gallery picker. All three are swapped for fakes in tests.
  final CameraService cameraService;
  final CameraPermissionGate cameraPermission;
  final PhotoPicker photoPicker;

  final AppVersion appVersion;

  /// The weather, and the one place that says whether the phone has a
  /// network. Both are swapped for fakes in tests, so no test ever calls
  /// out to the internet.
  final WeatherService weatherService;
  final ConnectionWatcher connectionWatcher;

  /// Where the app opens, for a test that needs to start on one screen the
  /// way a deep link does. The app itself always starts at Home.
  final String? initialLocation;

  @override
  State<HarvestlyApp> createState() => _HarvestlyAppState();
}

class _HarvestlyAppState extends State<HarvestlyApp>
    with WidgetsBindingObserver {
  /// Lets the router show a snackbar when a link points at nothing.
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  late final GoRouter _router = createAppRouter(
    loginController: widget.loginController,
    messengerKey: _messengerKey,
    initialLocation: widget.initialLocation,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // The data layer knows nothing about notifications, so the app is what
    // joins them: every task change here books the reminders again.
    widget.farmRepository.onRemindersChanged = _syncReminders;
    widget.notifications.onOpenTask = _openTask;
    widget.notifications.onForegroundAction = _runAction;

    _syncFarmData();
    widget.loginController.addListener(_syncFarmData);

    // The weather needs to know whether there is a network, so it can stop
    // asking while offline and load again when the phone comes back.
    widget.connectionWatcher.addListener(_syncConnection);
    _syncConnection();
    unawaited(widget.weatherService.loadIfOld());

    WidgetsBinding.instance.addPostFrameCallback((_) {
      // A notification that started the app opens its task.
      unawaited(widget.notifications.handleLaunch());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.loginController.removeListener(_syncFarmData);
    widget.connectionWatcher.removeListener(_syncConnection);
    widget.farmRepository.onRemindersChanged = null;
    widget.notifications.onOpenTask = null;
    widget.notifications.onForegroundAction = null;
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // A notification button may have changed the saved data from another
    // isolate while Harvestly was closed, so the data is read again.
    unawaited(widget.farmRepository.reloadFromDisk());
    // Weather older than half an hour is loaded again, and fresh weather
    // is left alone, so coming back to the app does not call out every
    // time.
    unawaited(widget.weatherService.loadIfOld());
  }

  /// Books the reminders for the tasks the account has now.
  void _syncReminders(String? email, List<FarmTask> tasks) {
    widget.notifications.setLinkNames(<String, String>{
      for (final FarmTask task in tasks)
        task.id: widget.farmRepository.linkNameFor(task),
    });
    unawaited(widget.notifications.rescheduleAll(email: email, tasks: tasks));
  }

  /// Opens the task a notification points at, through the deep link rules.
  void _openTask(NotificationPayload payload) {
    final String? path = DeepLinks.safePath(payload.route);
    if (path == null) return;
    // The router sends the user to login first when they are logged out,
    // and comes back here once they are in.
    _router.go(path);
  }

  /// Runs a notification button pressed while Harvestly is open.
  Future<void> _runAction(String actionId, NotificationPayload payload) async {
    final FarmRepository repository = widget.farmRepository;
    if (repository.accountEmail != payload.email) return;

    if (actionId == NotificationService.markDoneActionId) {
      await repository.completeTask(payload.taskId);
    } else if (actionId == NotificationService.snoozeActionId) {
      await repository.snoozeTask(
        taskId: payload.taskId,
        until: AppClock.now().add(NotificationService.snoozeFor),
      );
    }
  }

  /// Passes the connection on to the weather.
  void _syncConnection() =>
      widget.weatherService.setOffline(widget.connectionWatcher.isOffline);

  /// Keeps the loaded farm data on the account that is logged in.
  void _syncFarmData() {
    final DemoAccount? account = widget.loginController.account;
    if (account == null) {
      widget.farmRepository.closeAccount();
      // The month Money is showing belongs to the account that was open,
      // so the next one starts on its own month again.
      MoneyScreen.chosenMonth = null;
    } else {
      widget.farmRepository.openAccount(
        email: account.email,
        accountId: account.id,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<LoginController>.value(
          value: widget.loginController,
        ),
        ChangeNotifierProvider<ThemeController>.value(
          value: widget.themeController,
        ),
        ChangeNotifierProvider<FarmRepository>.value(
          value: widget.farmRepository,
        ),
        Provider<NotificationService>.value(value: widget.notifications),
        Provider<CameraService>.value(value: widget.cameraService),
        Provider<CameraPermissionGate>.value(value: widget.cameraPermission),
        Provider<PhotoPicker>.value(value: widget.photoPicker),
        Provider<AppVersion>.value(value: widget.appVersion),
        ChangeNotifierProvider<WeatherService>.value(
          value: widget.weatherService,
        ),
        ChangeNotifierProvider<ConnectionWatcher>.value(
          value: widget.connectionWatcher,
        ),
      ],
      child: Consumer<ThemeController>(
        builder: (BuildContext context, ThemeController theme, Widget? _) {
          return MaterialApp.router(
            title: 'Harvestly',
            scaffoldMessengerKey: _messengerKey,
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: theme.mode,
            routerConfig: _router,
            builder: (BuildContext context, Widget? child) {
              // Keeps the status bar icons readable in both themes.
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value: AppTheme.overlayStyle(Theme.of(context).brightness),
                // The offline bar goes above every screen at once, so it
                // is here rather than on each one.
                child: OfflineBannerHost(
                  child: child ?? const SizedBox.shrink(),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
