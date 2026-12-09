import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_theme.dart';
import '../../network/connection_watcher.dart';
import '../testing/test_id_wrapper.dart';
import '../testing/test_ids.dart';

/// The bar that says the phone has no network.
///
/// The farm data is all on the phone, so only the weather and the tips
/// pages stop working while this is up.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  /// How tall the bar is.
  static const double height = 36;

  /// What the bar says.
  static const String message = "You're offline. Your farm data still works.";

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    return TestId(
      TestIds.offlineBanner,
      container: true,
      child: Material(
        color: colors.primary,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.wifi_off_rounded, size: 16, color: colors.onPrimary),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  message,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.onPrimary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Puts the offline bar above whatever the router is showing.
///
/// The bar goes under the status bar and above the screen, so it is on
/// every screen at once and never covers Android's own pop-ups. While the
/// phone is online nothing is added at all, so no screen moves down.
class OfflineBannerHost extends StatelessWidget {
  const OfflineBannerHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final bool offline = context.watch<ConnectionWatcher>().isOffline;
    if (!offline) return child;
    return Column(
      children: <Widget>[
        const SafeArea(bottom: false, child: OfflineBanner()),
        // The screen keeps its own semantics box. Without it, the open
        // route blocks everything drawn before it, and the bar would be
        // on the phone but missing from the accessibility tree, so
        // Appium could not see it.
        Expanded(child: Semantics(container: true, child: child)),
      ],
    );
  }
}
