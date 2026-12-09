import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app/app_colors.dart';
import '../../app/app_routes.dart';
import '../../app/app_theme.dart';
import '../../shared/testing/test_id_wrapper.dart';
import '../../shared/testing/test_ids.dart';
import '../../weather/farm_locations.dart';
import '../../weather/weather_service.dart';

/// Picks which of the ten places the weather is shown for.
class FarmLocationScreen extends StatelessWidget {
  const FarmLocationScreen({super.key});

  /// The line above the list, so nobody waits for a location pop-up.
  static const String note =
      'Weather is shown for this place. '
      "Your phone's location is not used.";

  @override
  Widget build(BuildContext context) {
    final WeatherService weather = context.watch<WeatherService>();
    final AppColorSet colors = context.colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          onPressed: () => context.go(AppRoutes.more),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: const Text('Farm location'),
      ),
      body: TestId(
        TestIds.locationScreen,
        container: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.screenPadding,
            12,
            AppSizes.screenPadding,
            28,
          ),
          children: <Widget>[
            Text(
              note,
              style: textTheme.bodyMedium?.copyWith(color: colors.textMuted),
            ),
            const SizedBox(height: 12),
            // One RadioGroup holds the chosen place, which is how Flutter
            // wants radio buttons grouped now.
            RadioGroup<String>(
              groupValue: weather.place.id,
              onChanged: (String? id) {
                if (id != null) weather.setPlace(FarmLocations.byId(id));
              },
              child: Column(children: _options(weather)),
            ),
          ],
        ),
      ),
    );
  }

  /// One tappable row per place.
  List<Widget> _options(WeatherService weather) => <Widget>[
    for (final FarmLocation place in FarmLocations.all)
      TestId(
        TestIds.locationOption(place.id),
        merge: true,
        child: InkWell(
          // Picking saves at once and loads that place's weather.
          onTap: () => weather.setPlace(place),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: <Widget>[
                Radio<String>(value: place.id),
                const SizedBox(width: 4),
                Builder(
                  builder: (BuildContext context) => Text(
                    place.name,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
  ];
}
