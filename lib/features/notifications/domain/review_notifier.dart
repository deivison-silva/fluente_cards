/// Shows or schedules the "cards ready" notification.
///
/// Kept behind an interface so the plugin never leaks into logic or tests.
abstract interface class ReviewNotifier {
  /// Asks the OS for permission to post notifications. Returns whether it was
  /// granted (always `true` when the platform needs no permission).
  Future<bool> requestPermission();

  Future<bool> hasPermission();

  /// Replaces any pending reminder with one at [at].
  Future<void> schedule({required DateTime at, required int dueCount});

  Future<void> cancel();

  /// Opens the system's notification settings for this app.
  Future<void> openNotificationSettings();

  /// Opens the system's battery-optimization list, where the app can be
  /// exempted so alarms are not delayed or dropped.
  Future<void> openBatterySettings();
}

class NoopReviewNotifier implements ReviewNotifier {
  const NoopReviewNotifier();

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<bool> hasPermission() async => true;

  @override
  Future<void> schedule({required DateTime at, required int dueCount}) async {}

  @override
  Future<void> cancel() async {}

  @override
  Future<void> openNotificationSettings() async {}

  @override
  Future<void> openBatterySettings() async {}
}
