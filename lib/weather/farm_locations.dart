/// One place the weather can be shown for.
///
/// Harvestly never asks Android where the phone is. The user picks one of
/// ten places in Settings, and that is the only location the app knows.
class FarmLocation {
  const FarmLocation({
    required this.id,
    required this.name,
    required this.latitude,
    required this.longitude,
  });

  /// The lowercase name used in storage and in test IDs, for example
  /// `savar` in `location_option_savar`.
  final String id;

  /// The name shown on screen, for example "Savar".
  final String name;

  final double latitude;
  final double longitude;
}

/// The ten places Harvestly knows.
class FarmLocations {
  const FarmLocations._();

  /// The place a new install starts with.
  static const FarmLocation dhaka = FarmLocation(
    id: 'dhaka',
    name: 'Dhaka',
    latitude: 23.81,
    longitude: 90.41,
  );

  /// Every place, in the order the Farm location screen lists them.
  static const List<FarmLocation> all = <FarmLocation>[
    dhaka,
    FarmLocation(id: 'savar', name: 'Savar', latitude: 23.86, longitude: 90.27),
    FarmLocation(
      id: 'gazipur',
      name: 'Gazipur',
      latitude: 24.00,
      longitude: 90.42,
    ),
    FarmLocation(
      id: 'mymensingh',
      name: 'Mymensingh',
      latitude: 24.75,
      longitude: 90.41,
    ),
    FarmLocation(
      id: 'rajshahi',
      name: 'Rajshahi',
      latitude: 24.37,
      longitude: 88.60,
    ),
    FarmLocation(
      id: 'bogura',
      name: 'Bogura',
      latitude: 24.85,
      longitude: 89.37,
    ),
    FarmLocation(
      id: 'rangpur',
      name: 'Rangpur',
      latitude: 25.75,
      longitude: 89.25,
    ),
    FarmLocation(
      id: 'sylhet',
      name: 'Sylhet',
      latitude: 24.90,
      longitude: 91.87,
    ),
    FarmLocation(
      id: 'khulna',
      name: 'Khulna',
      latitude: 22.82,
      longitude: 89.55,
    ),
    FarmLocation(
      id: 'chattogram',
      name: 'Chattogram',
      latitude: 22.34,
      longitude: 91.83,
    ),
  ];

  /// The place saved under this id, or Dhaka when the id is unknown.
  static FarmLocation byId(String? id) {
    for (final FarmLocation place in all) {
      if (place.id == id) return place;
    }
    return dhaka;
  }
}
