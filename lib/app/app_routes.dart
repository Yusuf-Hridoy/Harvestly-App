/// Every route path in Harvestly, in one place.
///
/// Screens build their links from here, so no screen writes a path by hand.
class AppRoutes {
  const AppRoutes._();

  static const String login = '/login';
  static const String home = '/home';
  static const String fields = '/fields';
  static const String animals = '/animals';
  static const String tasks = '/tasks';
  static const String more = '/more';

  /// Add a field.
  static const String fieldNew = '/fields/new';

  /// The route parameter names used inside the Fields tab.
  static const String fieldIdParam = 'fieldId';
  static const String cropIdParam = 'cropId';

  /// One field's detail screen.
  static String fieldDetail(String fieldId) => '/fields/$fieldId';

  /// Edit one field.
  static String fieldEdit(String fieldId) => '/fields/$fieldId/edit';

  /// Add a crop to one field.
  static String cropNew(String fieldId) => '/fields/$fieldId/crops/new';

  /// One crop's detail screen.
  static String cropDetail(String fieldId, String cropId) =>
      '/fields/$fieldId/crops/$cropId';

  /// Add an animal group.
  static const String groupNew = '/animals/new';

  /// The route parameter and query name used inside the Animals tab.
  static const String groupIdParam = 'groupId';
  static const String tabQuery = 'tab';

  /// One group's detail screen.
  ///
  /// Pass [tab] to open it on that tab, for example "health". A tab name
  /// that does not fit the group's kind opens the first tab instead.
  static String groupDetail(String groupId, {String? tab}) =>
      tab == null ? '/animals/$groupId' : '/animals/$groupId?$tabQuery=$tab';

  /// Edit one group.
  static String groupEdit(String groupId) => '/animals/$groupId/edit';

  /// Add a task.
  static const String taskNew = '/tasks/new';

  /// The route parameter used inside the Tasks tab.
  static const String taskIdParam = 'taskId';

  /// The query that says where to go after logging in.
  static const String fromQuery = 'from';

  /// One task's detail screen.
  static String taskDetail(String taskId) => '/tasks/$taskId';

  /// Edit one task.
  static String taskEdit(String taskId) => '/tasks/$taskId/edit';

  /// The login screen, with the path to open once the user is in.
  static String loginFrom(String path) =>
      '$login?$fromQuery=${Uri.encodeComponent(path)}';

  /// The money record.
  static const String money = '/money';

  /// Add a money entry.
  static const String moneyNew = '/money/new';

  /// The money charts.
  static const String moneyCharts = '/money/charts';

  /// The route parameter used inside the Money screens.
  static const String entryIdParam = 'entryId';

  /// Edit one money entry.
  static String moneyEdit(String entryId) => '/money/$entryId/edit';

  /// The weather forecast.
  static const String weather = '/weather';

  /// Pick the farm the weather is shown for.
  static const String location = '/more/location';

  /// The Farming tips web pages.
  static const String tips = '/more/tips';

  /// The diary of one crop.
  static String cropDiary(String fieldId, String cropId) =>
      '/fields/$fieldId/crops/$cropId/diary';

  /// The diary of one animal group.
  static String groupDiary(String groupId) => '/animals/$groupId/diary';
}
