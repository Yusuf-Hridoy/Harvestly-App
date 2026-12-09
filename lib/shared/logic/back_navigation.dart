import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_routes.dart';

/// Leaving a screen that can be reached in two ways.
///
/// Money and the Forecast are opened from Home, from More and from the
/// weather card, and they are also reachable on their own through a deep
/// link. When the user walked in, there is a screen to pop back to; when
/// the link brought them straight here, there is nothing behind, and
/// Android's back would close the app. These helpers pop when they can and
/// fall back to a route when they cannot.
class BackTo {
  const BackTo._();

  /// Pops, or goes to [route] when there is nothing to pop.
  static void popOr(BuildContext context, String route) {
    final GoRouter router = GoRouter.of(context);
    if (router.canPop()) {
      router.pop();
    } else {
      router.go(route);
    }
  }

  /// Pops, or goes Home when there is nothing to pop.
  static void popOrHome(BuildContext context) => popOr(context, AppRoutes.home);

  /// Pops, or goes to Money when there is nothing to pop.
  ///
  /// The money form and the charts belong to Money, so that is where they
  /// go when they were opened straight from a link.
  static void popOrMoney(BuildContext context) =>
      popOr(context, AppRoutes.money);
}
