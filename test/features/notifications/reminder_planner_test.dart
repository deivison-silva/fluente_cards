import 'package:fluent_cards/features/notifications/domain/reminder_planner.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 2, 10);
  const on = ProfileSettings(notificationsEnabled: true);

  test('nothing when notifications are off or the deck is empty', () {
    expect(
      planReminder(
        dueTimes: [now.add(const Duration(hours: 1))],
        now: now,
        settings: const ProfileSettings(),
      ),
      isNull,
    );
    expect(planReminder(dueTimes: [], now: now, settings: on), isNull);
  });

  group('immediate', () {
    test('uses the nearest future due time and counts cards due by then', () {
      final soon = now.add(const Duration(minutes: 10));
      final plan = planReminder(
        dueTimes: [
          now.subtract(const Duration(days: 1)),
          soon,
          soon,
          now.add(const Duration(days: 3)),
        ],
        now: now,
        settings: on,
      )!;
      expect(plan.at, soon);
      // The overdue card and both cards due at [soon].
      expect(plan.dueCount, 3);
    });

    test('nothing when every card is already due', () {
      expect(
        planReminder(
          dueTimes: [now.subtract(const Duration(hours: 1))],
          now: now,
          settings: on,
        ),
        isNull,
      );
    });

    test('quiet hours push a night-time reminder to the morning', () {
      final night = DateTime(2026, 12, 2, 23, 30);
      final plan = planReminder(
        dueTimes: [night],
        now: now,
        settings: on.copyWith(quietHoursEnabled: true),
      )!;
      expect(plan.at, DateTime(2026, 12, 3, 8));
    });

    test('quiet hours after midnight end the same day', () {
      final early = DateTime(2026, 12, 3, 3);
      final plan = planReminder(
        dueTimes: [early],
        now: now,
        settings: on.copyWith(quietHoursEnabled: true),
      )!;
      expect(plan.at, DateTime(2026, 12, 3, 8));
    });

    test('outside the quiet window the time is untouched', () {
      final afternoon = DateTime(2026, 12, 2, 15);
      final plan = planReminder(
        dueTimes: [afternoon],
        now: now,
        settings: on.copyWith(quietHoursEnabled: true),
      )!;
      expect(plan.at, afternoon);
    });
  });

  group('daily', () {
    final daily = on.copyWith(
      reminderMode: ReminderMode.daily,
      dailyReminderMinutes: 19 * 60,
    );

    test('today at the reminder time when it is still ahead', () {
      final plan = planReminder(
        dueTimes: [now.subtract(const Duration(hours: 2))],
        now: now,
        settings: daily,
      )!;
      expect(plan.at, DateTime(2026, 12, 2, 19));
      expect(plan.dueCount, 1);
    });

    test('tomorrow when today\'s time has passed', () {
      final plan = planReminder(
        dueTimes: [now.subtract(const Duration(hours: 2))],
        now: DateTime(2026, 12, 2, 20),
        settings: daily,
      )!;
      expect(plan.at, DateTime(2026, 12, 3, 19));
    });

    test('skips days on which no card is due yet', () {
      final plan = planReminder(
        dueTimes: [DateTime(2026, 12, 6, 9)],
        now: now,
        settings: daily,
      )!;
      expect(plan.at, DateTime(2026, 12, 6, 19));
      expect(plan.dueCount, 1);
    });
  });
}
