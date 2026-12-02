import 'package:fluent_cards/features/profile/domain/profile_settings.dart';

/// A single reminder to be shown at [at], covering [dueCount] cards.
class ReminderPlan {
  const ReminderPlan({required this.at, required this.dueCount});

  final DateTime at;
  final int dueCount;
}

/// Decides when the next reminder should fire. Pure Dart so the rules are
/// easy to test.
///
/// [dueTimes] holds the `nextReviewAt` of every card. Returns `null` when
/// nothing should be scheduled (notifications off, or no card will ever be
/// due after [now]).
ReminderPlan? planReminder({
  required Iterable<DateTime> dueTimes,
  required DateTime now,
  required ProfileSettings settings,
}) {
  if (!settings.notificationsEnabled) return null;

  final times = dueTimes.toList()..sort();
  if (times.isEmpty) return null;

  DateTime? at;
  switch (settings.reminderMode) {
    case ReminderMode.immediate:
      // Cards already due need no reminder (the user is looking at the app
      // or the daily reminder covers it); wait for the next one to come due.
      for (final time in times) {
        if (time.isAfter(now)) {
          at = time;
          break;
        }
      }
    case ReminderMode.daily:
      // First reminder time that is in the future and has cards due by then.
      final earliest = times.first;
      final floor = earliest.isAfter(now) ? earliest : now;
      var candidate = _atMinutes(now, settings.dailyReminderMinutes);
      while (!candidate.isAfter(now) || candidate.isBefore(floor)) {
        candidate = _atMinutes(
          DateTime(candidate.year, candidate.month, candidate.day + 1),
          settings.dailyReminderMinutes,
        );
      }
      at = candidate;
  }
  if (at == null) return null;

  if (settings.quietHoursEnabled) {
    at = _afterQuietHours(
      at,
      settings.quietStartMinutes,
      settings.quietEndMinutes,
    );
  }

  final dueCount = times.where((time) => !time.isAfter(at!)).length;
  return ReminderPlan(at: at, dueCount: dueCount);
}

DateTime _atMinutes(DateTime day, int minutes) =>
    DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);

/// Moves [at] to the end of the quiet window when it falls inside it.
/// The window may wrap past midnight (e.g. 22:00 → 08:00).
DateTime _afterQuietHours(DateTime at, int startMinutes, int endMinutes) {
  if (startMinutes == endMinutes) return at;
  final minute = at.hour * 60 + at.minute;
  final wraps = startMinutes > endMinutes;
  final inside = wraps
      ? (minute >= startMinutes || minute < endMinutes)
      : (minute >= startMinutes && minute < endMinutes);
  if (!inside) return at;

  // After midnight inside a wrapping window the end is still today.
  final endsNextDay = wraps && minute >= startMinutes;
  final day = endsNextDay ? DateTime(at.year, at.month, at.day + 1) : at;
  return _atMinutes(day, endMinutes);
}
