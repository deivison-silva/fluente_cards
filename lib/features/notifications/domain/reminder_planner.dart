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
///
/// The daily goal is honoured like on Início: once [reviewedToday] reaches
/// it, nothing more is announced today, and the count never exceeds what
/// is left of the goal on the reminder's day.
ReminderPlan? planReminder({
  required Iterable<DateTime> dueTimes,
  required DateTime now,
  required ProfileSettings settings,
  int reviewedToday = 0,
}) {
  if (!settings.notificationsEnabled) return null;

  final times = dueTimes.toList()..sort();
  if (times.isEmpty) return null;

  final goal = settings.dailyGoal;
  final goalMetToday = reviewedToday >= goal;
  final tomorrow = DateTime(now.year, now.month, now.day + 1);

  DateTime? at;
  switch (settings.reminderMode) {
    case ReminderMode.immediate:
      if (goalMetToday) {
        // Done for today. Cards waiting (or coming due overnight) are
        // announced in the morning, never at midnight.
        final morning = _atMinutes(tomorrow, settings.quietEndMinutes);
        at = times.first.isAfter(morning) ? times.first : morning;
        break;
      }
      // Cards already due need no reminder (the user is looking at the app
      // or the daily reminder covers it); wait for the next one to come due.
      for (final time in times) {
        if (time.isAfter(now)) {
          at = time;
          break;
        }
      }
    case ReminderMode.daily:
      // First reminder time that is in the future (tomorrow on, when the
      // goal is already met) and has cards due by then.
      final after = goalMetToday ? tomorrow : now;
      final earliest = times.first;
      final floor = earliest.isAfter(after) ? earliest : after;
      var candidate = _atMinutes(after, settings.dailyReminderMinutes);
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

  final due = times.where((time) => !time.isAfter(at!)).length;
  // Quiet hours never move a reminder back into today, so `at` is today
  // only while the goal is not met yet.
  final room = _sameDay(at, now) ? goal - reviewedToday : goal;
  return ReminderPlan(at: at, dueCount: due < room ? due : room);
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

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
