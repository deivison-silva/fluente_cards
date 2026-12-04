import 'dart:developer';

import 'package:fluent_cards/features/notifications/domain/reminder_scheduler.dart';
import 'package:fluent_cards/features/notifications/domain/review_notifier.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/profile/domain/profile_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ProfileCubit extends Cubit<ProfileSettings> {
  ProfileCubit({
    required this._store,
    required this._scheduler,
    required this._notifier,
    ProfileSettings initial = const ProfileSettings(),
  }) : super(initial);

  final ProfileStore _store;
  final ReminderScheduler _scheduler;
  final ReviewNotifier _notifier;

  Future<void> _apply(ProfileSettings next) async {
    if (next == state) return;
    emit(next);
    try {
      await _store.save(next);
    } catch (error) {
      log('FluentCards: failed to save profile', error: error);
    }
    await _scheduler.updateSettings(next);
  }

  Future<void> setDisplayName(String name) =>
      _apply(state.copyWith(displayName: name.trim()));

  Future<void> setThemeMode(ThemeMode mode) =>
      _apply(state.copyWith(themeMode: mode));

  Future<void> setAccent(int index) =>
      _apply(state.copyWith(accentIndex: index));

  Future<void> setDailyGoal(int goal) => _apply(
    state.copyWith(
      dailyGoal: goal.clamp(
        ProfileSettings.minDailyGoal,
        ProfileSettings.maxDailyGoal,
      ),
    ),
  );

  Future<void> setAutoSpeak(bool enabled) =>
      _apply(state.copyWith(autoSpeak: enabled));

  Future<void> setVoicePace(VoicePace pace) =>
      _apply(state.copyWith(voicePace: pace));

  Future<void> setReviewMode(ReviewMode mode) =>
      _apply(state.copyWith(reviewMode: mode));

  /// Hides Início's backup reminder until [until].
  Future<void> snoozeBackupNudge(DateTime until) =>
      _apply(state.copyWith(backupNudgeSnoozedUntil: until));

  Future<void> markOnboardingSeen() =>
      _apply(state.copyWith(onboardingSeen: true));

  /// Turns reminders on or off. Turning on asks for the OS permission first
  /// and returns `false` (leaving them off) when it is denied.
  Future<bool> setNotificationsEnabled(bool enabled) async {
    if (enabled) {
      final granted = await _notifier.requestPermission();
      if (!granted) return false;
    }
    await _apply(state.copyWith(notificationsEnabled: enabled));
    return true;
  }

  Future<void> setReminderMode(ReminderMode mode) =>
      _apply(state.copyWith(reminderMode: mode));

  Future<void> setDailyReminderMinutes(int minutes) =>
      _apply(state.copyWith(dailyReminderMinutes: minutes));

  Future<void> setQuietHoursEnabled(bool enabled) =>
      _apply(state.copyWith(quietHoursEnabled: enabled));

  Future<void> setQuietHours({int? startMinutes, int? endMinutes}) => _apply(
    state.copyWith(
      quietStartMinutes: startMinutes,
      quietEndMinutes: endMinutes,
    ),
  );

  Future<void> openNotificationSettings() =>
      _notifier.openNotificationSettings();

  Future<void> openBatterySettings() => _notifier.openBatterySettings();
}
