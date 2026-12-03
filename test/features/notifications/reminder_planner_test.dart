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

  group('daily goal', () {
    const goal5 = ProfileSettings(notificationsEnabled: true, dailyGoal: 5);
    final manyDue = [for (var i = 0; i < 30; i++) now];

    test('the count is capped at what is left of today\'s goal', () {
      final soon = now.add(const Duration(minutes: 10));
      final plan = planReminder(
        dueTimes: [...manyDue, soon],
        now: now,
        settings: goal5,
        reviewedToday: 2,
      )!;
      expect(plan.at, soon);
      expect(plan.dueCount, 3);
    });

    test('a reminder on another day counts a full goal', () {
      final plan = planReminder(
        dueTimes: manyDue,
        now: now,
        settings: goal5.copyWith(reminderMode: ReminderMode.daily),
      )!;
      expect(plan.at, DateTime(2026, 12, 2, 19));
      expect(plan.dueCount, 5);

      final late = DateTime(2026, 12, 2, 20);
      final next = planReminder(
        dueTimes: manyDue,
        now: late,
        settings: goal5.copyWith(reminderMode: ReminderMode.daily),
      )!;
      expect(next.at, DateTime(2026, 12, 3, 19));
      expect(next.dueCount, 5);
    });

    test('goal met, immediate: nothing more today, then in the morning', () {
      final plan = planReminder(
        dueTimes: [...manyDue, now.add(const Duration(hours: 2))],
        now: now,
        settings: goal5,
        reviewedToday: 5,
      )!;
      // quietEndMinutes defaults to 08:00, even with quiet hours off.
      expect(plan.at, DateTime(2026, 12, 3, 8));
      expect(plan.dueCount, 5);
    });

    test('goal met, immediate: a card due later tomorrow waits for it', () {
      final later = DateTime(2026, 12, 3, 15);
      final plan = planReminder(
        dueTimes: [later],
        now: now,
        settings: goal5,
        reviewedToday: 5,
      )!;
      expect(plan.at, later);
      expect(plan.dueCount, 1);
    });

    test('goal met, daily: skips today\'s reminder time', () {
      final plan = planReminder(
        dueTimes: manyDue,
        now: now,
        settings: goal5.copyWith(reminderMode: ReminderMode.daily),
        reviewedToday: 7,
      )!;
      expect(plan.at, DateTime(2026, 12, 3, 19));
      expect(plan.dueCount, 5);
    });
  });
}
