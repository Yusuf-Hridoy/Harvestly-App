import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../weather/weather_models.dart';
import '../../weather/weather_service.dart';
import '../testing/test_id_wrapper.dart';
import '../testing/test_ids.dart';
import 'app_snackbar.dart';

/// Today's weather on Home, in whichever of the four states it is in.
///
/// Loading, Loaded, Couldn't load and Old data all live here, so the card
/// and the Forecast screen can never disagree about what the weather is.
class WeatherCard extends StatelessWidget {
  const WeatherCard({super.key});

  /// The icon that goes with one kind of weather.
  static IconData iconFor(WeatherLook look) => switch (look) {
    WeatherLook.clear => Icons.wb_sunny_outlined,
    WeatherLook.cloud => Icons.cloud_outlined,
    WeatherLook.fog => Icons.foggy,
    WeatherLook.rain => Icons.water_drop_outlined,
    WeatherLook.snow => Icons.ac_unit_rounded,
    WeatherLook.storm => Icons.thunderstorm_outlined,
    WeatherLook.unknown => Icons.help_outline_rounded,
  };

  /// Asks for the weather again, or says the phone is offline.
  ///
  /// Shared with the Forecast screen, so Try again and pull to refresh
  /// behave the same.
  static Future<void> loadOrSayOffline(BuildContext context) async {
    final WeatherService weather = context.read<WeatherService>();
    if (weather.isOffline) {
      AppSnackbar.show(context, WeatherService.offlineMessage);
      return;
    }
    await weather.load();
  }

  @override
  Widget build(BuildContext context) {
    final WeatherService weather = context.watch<WeatherService>();

    return TestId(
      TestIds.homeWeatherCard,
      container: true,
      child: Card(
        child: InkWell(
          onTap: () => context.push(AppRoutes.weather),
          borderRadius: BorderRadius.circular(AppSizes.cardRadius),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: switch (weather.state) {
              WeatherState.loading => const _Loading(),
              WeatherState.failed => const _Failed(),
              WeatherState.loaded => _Weather(weather: weather, faded: false),
              WeatherState.stale => _Weather(weather: weather, faded: true),
            },
          ),
        ),
      ),
    );
  }
}

/// Grey shapes while the first load is on its way.
class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;

    return TestId(
      TestIds.homeWeatherLoading,
      container: true,
      child: Row(
        children: <Widget>[
          _Shape(width: 44, height: 44, radius: 12, color: colors.border),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _Shape(width: 140, height: 18, radius: 6, color: colors.border),
                const SizedBox(height: 10),
                _Shape(width: 90, height: 12, radius: 6, color: colors.border),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Shape extends StatelessWidget {
  const _Shape({
    required this.width,
    required this.height,
    required this.radius,
    required this.color,
  });

  final double width;
  final double height;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

/// Nothing saved and the load did not work.
class _Failed extends StatelessWidget {
  const _Failed();

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(Icons.cloud_off_rounded, size: 28, color: colors.textMuted),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(WeatherService.failedTitle, style: textTheme.titleMedium),
              const SizedBox(height: 4),
              TestId(
                TestIds.homeWeatherErrorText,
                child: Text(
                  WeatherService.failedMessage,
                  style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
                ),
              ),
              const SizedBox(height: 8),
              TestId(
                TestIds.homeWeatherRetryButton,
                merge: true,
                child: OutlinedButton(
                  onPressed: () => WeatherCard.loadOrSayOffline(context),
                  child: const Text('Try again'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The weather itself, faded when it is the saved one.
class _Weather extends StatelessWidget {
  const _Weather({required this.weather, required this.faded});

  final WeatherService weather;

  /// True in the Old data state, which the brief shows faded.
  final bool faded;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final WeatherReport report = weather.report!;
    final String? warning = report.warning;

    return Opacity(
      opacity: faded ? 0.6 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: colors.secondarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              WeatherCard.iconFor(WeatherCodes.look(report.current.code)),
              color: colors.onSecondarySoft,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: <Widget>[
                    TestId(
                      TestIds.homeWeatherTempText,
                      child: Text(
                        report.current.temperatureText,
                        style: textTheme.headlineSmall,
                      ),
                    ),
                    Text(' · ', style: textTheme.headlineSmall),
                    Flexible(
                      child: TestId(
                        TestIds.homeWeatherSummaryText,
                        child: Text(
                          report.current.words,
                          style: textTheme.headlineSmall,
                        ),
                      ),
                    ),
                  ],
                ),
                if (warning != null) ...<Widget>[
                  const SizedBox(height: 6),
                  TestId(
                    TestIds.homeWeatherWarningText,
                    child: Text(
                      warning,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.warningText,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    TestId(
                      TestIds.homeWeatherForecastLink,
                      merge: true,
                      child: TextButton(
                        onPressed: () => context.push(AppRoutes.weather),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, AppSizes.minTapTarget),
                        ),
                        child: const Text('3 days ›'),
                      ),
                    ),
                  ],
                ),
                TestId(
                  TestIds.homeWeatherUpdatedText,
                  child: Text(
                    weather.placeAndUpdatedText,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
