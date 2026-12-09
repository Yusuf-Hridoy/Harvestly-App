import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../shared/logic/back_navigation.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../shared/widgets/weather_card.dart';
import '../../weather/weather_models.dart';
import '../../weather/weather_service.dart';

/// The weather now and for the next two days.
class ForecastScreen extends StatelessWidget {
  const ForecastScreen({super.key});

  /// What Open-Meteo's licence asks the app to show.
  static const String creditText = 'Weather data by Open-Meteo.com';

  /// The page the credit opens, inside the app.
  static const String creditUrl = 'https://open-meteo.com/';

  @override
  Widget build(BuildContext context) {
    final WeatherService weather = context.watch<WeatherService>();
    final AppColorSet colors = context.colors;

    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) return;
        BackTo.popOrHome(context);
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: () => BackTo.popOrHome(context),
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          title: Text('Weather · ${weather.place.name}'),
        ),
        body: TestId(
          TestIds.forecastScreen,
          container: true,
          child: RefreshIndicator(
            onRefresh: () => WeatherCard.loadOrSayOffline(context),
            color: colors.secondary,
            backgroundColor: colors.surface,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(
                AppSizes.screenPadding,
                12,
                AppSizes.screenPadding,
                28,
              ),
              children: switch (weather.state) {
                WeatherState.loading => const <Widget>[_Loading()],
                WeatherState.failed => <Widget>[const _Failed()],
                WeatherState.loaded => _weatherParts(context, weather, false),
                WeatherState.stale => _weatherParts(context, weather, true),
              },
            ),
          ),
        ),
      ),
    );
  }

  /// The current card, the three days, the credit and the updated line.
  List<Widget> _weatherParts(
    BuildContext context,
    WeatherService weather,
    bool faded,
  ) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final WeatherReport report = weather.report!;

    return <Widget>[
      Opacity(
        opacity: faded ? 0.6 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _CurrentCard(report: report),
            const SizedBox(height: 18),
            for (int day = 0; day < report.days.length; day++)
              _DayRow(number: day + 1, day: report.days[day]),
          ],
        ),
      ),
      const SizedBox(height: 20),
      TestId(
        TestIds.forecastCreditLink,
        merge: true,
        child: TextButton(
          onPressed: () => context.push(AppRoutes.tips, extra: creditUrl),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text(creditText),
        ),
      ),
      TestId(
        TestIds.forecastUpdatedText,
        child: Text(
          weather.updatedText,
          style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
        ),
      ),
    ];
  }
}

/// The big card: the temperature now, the words, the wind, the warning.
class _CurrentCard extends StatelessWidget {
  const _CurrentCard({required this.report});

  final WeatherReport report;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final String? warning = report.warning;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSizes.cardRadius),
        border: Border.all(color: colors.border, width: AppSizes.borderWidth),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                WeatherCard.iconFor(WeatherCodes.look(report.current.code)),
                size: 44,
                color: colors.secondary,
              ),
              const SizedBox(width: 14),
              TestId(
                TestIds.forecastCurrentTempText,
                child: Text(
                  report.current.temperatureText,
                  style: textTheme.displaySmall,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TestId(
            TestIds.forecastCurrentSummaryText,
            child: Text(report.current.words, style: textTheme.titleMedium),
          ),
          const SizedBox(height: 4),
          TestId(
            TestIds.forecastWindText,
            child: Text(
              'Wind ${report.current.windText}',
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
          ),
          if (warning != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colors.warningText,
                  width: AppSizes.borderWidth,
                ),
              ),
              child: TestId(
                TestIds.forecastWarningText,
                child: Text(
                  warning,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.warningText,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// One of the three days.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.number, required this.day});

  final int number;
  final DayForecast day;

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return TestId(
      TestIds.forecastDay(number),
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: <Widget>[
            Icon(
              WeatherCard.iconFor(WeatherCodes.look(day.code)),
              size: 22,
              color: colors.secondary,
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 96,
              child: TestId(
                TestIds.forecastDayName(number),
                child: Text(day.dayName, style: textTheme.bodyLarge),
              ),
            ),
            Expanded(
              child: Text(
                day.words,
                style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
              ),
            ),
            TestId(
              TestIds.forecastDayRain(number),
              child: Text(
                day.rainText,
                style: textTheme.bodySmall?.copyWith(color: colors.textMuted),
              ),
            ),
            const SizedBox(width: 12),
            TestId(
              TestIds.forecastDayHigh(number),
              child: Text(day.highText, style: textTheme.bodyLarge),
            ),
            const SizedBox(width: 6),
            TestId(
              TestIds.forecastDayLow(number),
              child: Text(
                day.lowText,
                style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
              ),
            ),
          ],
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          height: 150,
          decoration: BoxDecoration(
            color: colors.border,
            borderRadius: BorderRadius.circular(AppSizes.cardRadius),
          ),
        ),
        const SizedBox(height: 18),
        for (int row = 0; row < 3; row++)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Container(
              height: 24,
              decoration: BoxDecoration(
                color: colors.border,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
      ],
    );
  }
}

/// Nothing saved and the load did not work.
class _Failed extends StatelessWidget {
  const _Failed();

  @override
  Widget build(BuildContext context) {
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.only(top: 60),
      child: Column(
        children: <Widget>[
          Icon(Icons.cloud_off_rounded, size: 48, color: colors.textMuted),
          const SizedBox(height: 16),
          Text(WeatherService.failedTitle, style: textTheme.titleMedium),
          const SizedBox(height: 6),
          TestId(
            TestIds.forecastErrorText,
            child: Text(
              WeatherService.failedMessage,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
          ),
          const SizedBox(height: 20),
          TestId(
            TestIds.forecastRetryButton,
            merge: true,
            child: FilledButton(
              onPressed: () => WeatherCard.loadOrSayOffline(context),
              child: const Text('Try again'),
            ),
          ),
        ],
      ),
    );
  }
}
