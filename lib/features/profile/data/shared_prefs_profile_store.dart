import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/domain/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedPrefsProfileStore implements ProfileStore {
  SharedPrefsProfileStore(this._prefs);

  final SharedPreferences _prefs;

  static const _name = 'profile.name';
  static const _theme = 'profile.themeMode';
  static const _accent = 'profile.accent';
  static const _goal = 'profile.dailyGoal';
  static const _notify = 'profile.notifications';
  static const _mode = 'profile.reminderMode';
  static const _dailyTime = 'profile.dailyReminderMinutes';
  static const _quiet = 'profile.quietEnabled';
  static const _quietStart = 'profile.quietStart';
  static const _quietEnd = 'profile.quietEnd';
  static const _autoSpeak = 'profile.autoSpeak';
  static const _pace = 'profile.voicePace';
  static const _reviewMode = 'profile.reviewMode';
  static const _onboarding = 'profile.onboardingSeen';
  static const _backupNudge = 'profile.backupNudgeSnoozedUntil';

  /// Before the review modes, listening was an on/off setting.
  static const _oldListening = 'profile.listeningMode';

  @override
  Future<ProfileSettings> load() async {
    const defaults = ProfileSettings();
    return ProfileSettings(
      displayName: _prefs.getString(_name) ?? defaults.displayName,
      themeMode:
          _enum(ThemeMode.values, _prefs.getString(_theme)) ??
          defaults.themeMode,
      accentIndex: (_prefs.getInt(_accent) ?? defaults.accentIndex).clamp(
        0,
        accentPalette.length - 1,
      ),
      dailyGoal: (_prefs.getInt(_goal) ?? defaults.dailyGoal).clamp(
        ProfileSettings.minDailyGoal,
        ProfileSettings.maxDailyGoal,
      ),
      notificationsEnabled:
          _prefs.getBool(_notify) ?? defaults.notificationsEnabled,
      reminderMode:
          _enum(ReminderMode.values, _prefs.getString(_mode)) ??
          defaults.reminderMode,
      dailyReminderMinutes:
          _minutes(_prefs.getInt(_dailyTime)) ?? defaults.dailyReminderMinutes,
      quietHoursEnabled: _prefs.getBool(_quiet) ?? defaults.quietHoursEnabled,
      quietStartMinutes:
          _minutes(_prefs.getInt(_quietStart)) ?? defaults.quietStartMinutes,
      quietEndMinutes:
          _minutes(_prefs.getInt(_quietEnd)) ?? defaults.quietEndMinutes,
      autoSpeak: _prefs.getBool(_autoSpeak) ?? defaults.autoSpeak,
      voicePace:
          _enum(VoicePace.values, _prefs.getString(_pace)) ??
          defaults.voicePace,
      reviewMode:
          _enum(ReviewMode.values, _prefs.getString(_reviewMode)) ??
          (_prefs.getBool(_oldListening) == true
              ? ReviewMode.listening
              : defaults.reviewMode),
      onboardingSeen: _prefs.getBool(_onboarding) ?? defaults.onboardingSeen,
      backupNudgeSnoozedUntil: switch (_prefs.getInt(_backupNudge)) {
        final int millis => DateTime.fromMillisecondsSinceEpoch(millis),
        null => null,
      },
    );
  }

  @override
  Future<void> save(ProfileSettings settings) async {
    await Future.wait([
      _prefs.setString(_name, settings.displayName),
      _prefs.setString(_theme, settings.themeMode.name),
      _prefs.setInt(_accent, settings.accentIndex),
      _prefs.setInt(_goal, settings.dailyGoal),
      _prefs.setBool(_notify, settings.notificationsEnabled),
      _prefs.setString(_mode, settings.reminderMode.name),
      _prefs.setInt(_dailyTime, settings.dailyReminderMinutes),
      _prefs.setBool(_quiet, settings.quietHoursEnabled),
      _prefs.setInt(_quietStart, settings.quietStartMinutes),
      _prefs.setInt(_quietEnd, settings.quietEndMinutes),
      _prefs.setBool(_autoSpeak, settings.autoSpeak),
      _prefs.setString(_pace, settings.voicePace.name),
      _prefs.setString(_reviewMode, settings.reviewMode.name),
      _prefs.setBool(_onboarding, settings.onboardingSeen),
      if (settings.backupNudgeSnoozedUntil case final until?)
        _prefs.setInt(_backupNudge, until.millisecondsSinceEpoch),
    ]);
  }

  static T? _enum<T extends Enum>(List<T> values, String? name) {
    for (final value in values) {
      if (value.name == name) return value;
    }
    return null;
  }

  static int? _minutes(int? value) =>
      value == null || value < 0 || value >= 24 * 60 ? null : value;
}
