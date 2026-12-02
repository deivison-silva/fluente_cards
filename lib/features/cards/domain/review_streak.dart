/// Daily-activity numbers derived from the review history.
class ReviewActivity {
  const ReviewActivity({required this.streakDays, required this.reviewedToday});

  /// Consecutive calendar days with at least one review, ending today (or
  /// yesterday, so the streak is not lost before today's session).
  final int streakDays;
  final int reviewedToday;

  static ReviewActivity from(
    Iterable<DateTime> reviewTimestamps,
    DateTime now,
  ) {
    final today = _dateOnly(now);
    final reviewedDays = <DateTime>{};
    var reviewedToday = 0;
    for (final ts in reviewTimestamps) {
      final day = _dateOnly(ts);
      reviewedDays.add(day);
      if (day == today) reviewedToday++;
    }

    var streak = 0;
    if (reviewedDays.isNotEmpty) {
      var cursor = reviewedDays.contains(today) ? today : _previousDay(today);
      while (reviewedDays.contains(cursor)) {
        streak++;
        cursor = _previousDay(cursor);
      }
    }
    return ReviewActivity(streakDays: streak, reviewedToday: reviewedToday);
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Calendar-based (not 24 h) so days with a DST shift still map to the
  /// previous local midnight.
  static DateTime _previousDay(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);
}
