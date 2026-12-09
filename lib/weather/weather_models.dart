import '../shared/logic/app_clock.dart';
import '../shared/logic/date_text.dart';

/// What one WMO weather code means in plain words.
///
/// Open-Meteo answers with a number. The groups below are the ones the WMO
/// list uses, kept short so the card reads at a glance.
class WeatherCodes {
  const WeatherCodes._();

  /// Shown when a code is not one Harvestly knows.
  static const String unknown = 'Unknown';

  /// The words for one code, for example "Partly cloudy".
  static String words(int code) {
    if (code == 0) return 'Clear';
    if (code == 1 || code == 2) return 'Partly cloudy';
    if (code == 3) return 'Cloudy';
    if (code >= 45 && code <= 48) return 'Fog';
    if (code >= 51 && code <= 57) return 'Drizzle';
    if (code >= 61 && code <= 67) return 'Rain';
    if (code >= 71 && code <= 77) return 'Snow';
    if (code >= 80 && code <= 86) return 'Showers';
    if (code >= 95 && code <= 99) return 'Thunderstorm';
    return unknown;
  }

  /// Which picture goes with one code. The screens turn this into an icon.
  static WeatherLook look(int code) {
    if (code == 0) return WeatherLook.clear;
    if (code >= 1 && code <= 3) return WeatherLook.cloud;
    if (code >= 45 && code <= 48) return WeatherLook.fog;
    if (code >= 51 && code <= 67) return WeatherLook.rain;
    if (code >= 71 && code <= 77) return WeatherLook.snow;
    if (code >= 80 && code <= 86) return WeatherLook.rain;
    if (code >= 95 && code <= 99) return WeatherLook.storm;
    return WeatherLook.unknown;
  }
}

/// The picture a weather code gets.
enum WeatherLook { clear, cloud, fog, rain, snow, storm, unknown }

/// The weather right now.
class CurrentWeather {
  const CurrentWeather({
    required this.temperatureC,
    required this.code,
    required this.windKph,
  });

  final double temperatureC;
  final int code;
  final double windKph;

  /// "27°C", with the temperature rounded to a whole degree.
  String get temperatureText => '${temperatureC.round()}°C';

  /// "Partly cloudy".
  String get words => WeatherCodes.words(code);

  /// "5 km/h".
  String get windText => '${windKph.round()} km/h';
}

/// One day of the forecast.
class DayForecast {
  const DayForecast({
    required this.date,
    required this.code,
    required this.highC,
    required this.lowC,
    required this.rainChance,
  });

  final DateTime date;
  final int code;
  final double highC;
  final double lowC;

  /// The highest chance of rain that day, 0 to 100.
  final int rainChance;

  String get words => WeatherCodes.words(code);

  /// "28°", the high as the rows show it.
  String get highText => '${highC.round()}°';

  /// "17°", the low as the rows show it.
  String get lowText => '${lowC.round()}°';

  /// "Rain 80%".
  String get rainText => 'Rain $rainChance%';

  /// "Today", "Tomorrow", or a date like "Fri 11 Dec".
  String get dayName {
    final int days = AppClock.daysBetween(AppClock.today(), date);
    if (days == 0) return 'Today';
    if (days == 1) return 'Tomorrow';
    return DateText.weekdayDayMonth(date);
  }
}

/// One whole answer from the weather service: now, plus three days.
class WeatherReport {
  const WeatherReport({required this.current, required this.days});

  /// Reads one Open-Meteo answer.
  ///
  /// Throws when a field it needs is missing, which the service turns into
  /// the "Couldn't load" state.
  factory WeatherReport.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> current =
        json['current'] as Map<String, dynamic>;
    final Map<String, dynamic> daily = json['daily'] as Map<String, dynamic>;

    final List<dynamic> times = daily['time'] as List<dynamic>;
    final List<dynamic> codes = daily['weather_code'] as List<dynamic>;
    final List<dynamic> highs = daily['temperature_2m_max'] as List<dynamic>;
    final List<dynamic> lows = daily['temperature_2m_min'] as List<dynamic>;
    final List<dynamic> rain =
        daily['precipitation_probability_max'] as List<dynamic>? ??
        const <dynamic>[];

    return WeatherReport(
      current: CurrentWeather(
        temperatureC: (current['temperature_2m'] as num).toDouble(),
        code: (current['weather_code'] as num).toInt(),
        windKph: (current['wind_speed_10m'] as num).toDouble(),
      ),
      days: <DayForecast>[
        for (int day = 0; day < times.length; day++)
          DayForecast(
            date: DateTime.parse(times[day] as String),
            code: (codes[day] as num).toInt(),
            highC: (highs[day] as num).toDouble(),
            lowC: (lows[day] as num).toDouble(),
            // A day with no rain figure counts as no rain.
            rainChance: day < rain.length
                ? ((rain[day] as num?) ?? 0).toInt()
                : 0,
          ),
      ],
    );
  }

  final CurrentWeather current;

  /// Today first, then the next two days.
  final List<DayForecast> days;

  /// When tomorrow's chance of rain is this high, the warning line shows.
  static const int rainWarningAt = 60;

  /// "Rain tomorrow. Delay spraying." when tomorrow looks wet, else null.
  String? get warning {
    if (days.length < 2) return null;
    return days[1].rainChance >= rainWarningAt
        ? 'Rain tomorrow. Delay spraying.'
        : null;
  }

  /// "27°C · Partly cloudy", the line on Home.
  String get summaryLine => '${current.temperatureText} · ${current.words}';
}

/// How long ago the weather came in, in words.
class WeatherAge {
  const WeatherAge._();

  /// "just now", "5 minutes ago", "1 hour ago", "3 hours ago", "2 days ago".
  static String ago(DateTime when) {
    final Duration old = AppClock.now().difference(when);
    if (old.inMinutes < 1) return 'just now';
    if (old.inHours < 1) return _count(old.inMinutes, 'minute');
    if (old.inDays < 1) return _count(old.inHours, 'hour');
    return _count(old.inDays, 'day');
  }

  static String _count(int many, String unit) =>
      '$many $unit${many == 1 ? '' : 's'} ago';
}
