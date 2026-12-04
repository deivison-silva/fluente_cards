import 'package:fluent_cards/features/profile/data/shared_prefs_profile_store.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('returns defaults when nothing was saved', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPrefsProfileStore(
      await SharedPreferences.getInstance(),
    );
    expect(await store.load(), const ProfileSettings());
  });

  test('round-trips every field', () async {
    SharedPreferences.setMockInitialValues({});
    final store = SharedPrefsProfileStore(
      await SharedPreferences.getInstance(),
    );
    final settings = ProfileSettings(
      displayName: 'Ana Souza',
      themeMode: ThemeMode.dark,
      accentIndex: 3,
      dailyGoal: 35,
      notificationsEnabled: true,
      reminderMode: ReminderMode.daily,
      dailyReminderMinutes: 7 * 60 + 30,
      quietHoursEnabled: true,
      quietStartMinutes: 23 * 60,
      quietEndMinutes: 6 * 60,
      onboardingSeen: true,
      backupNudgeSnoozedUntil: DateTime(2026, 12, 11, 9),
    );
    await store.save(settings);
    expect(await store.load(), settings);
  });

  test('ignores out-of-range stored values', () async {
    SharedPreferences.setMockInitialValues({
      'profile.accent': 99,
      'profile.dailyGoal': 100000,
      'profile.dailyReminderMinutes': 5000,
      'profile.themeMode': 'bogus',
    });
    final loaded = await SharedPrefsProfileStore(
      await SharedPreferences.getInstance(),
    ).load();
    expect(loaded.accentIndex, accentPalette.length - 1);
    expect(loaded.dailyGoal, ProfileSettings.maxDailyGoal);
    expect(
      loaded.dailyReminderMinutes,
      const ProfileSettings().dailyReminderMinutes,
    );
    expect(loaded.themeMode, ThemeMode.system);
  });

  test('initials', () {
    expect(const ProfileSettings().initials, '');
    expect(const ProfileSettings(displayName: 'deivison').initials, 'D');
    expect(
      const ProfileSettings(displayName: ' ana  maria souza ').initials,
      'AS',
    );
  });
}
