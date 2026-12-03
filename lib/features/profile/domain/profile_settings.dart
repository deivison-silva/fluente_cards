import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

/// How reminders are triggered.
enum ReminderMode {
  /// Notify when the next card becomes due.
  immediate,

  /// One reminder per day, at a fixed time.
  daily,
}

/// How fast cards are read aloud (Android's text-to-speech scale, where
/// 0.5 is the engine's normal speed).
enum VoicePace {
  slow(0.32, 'Devagar'),
  calm(0.45, 'Calma'),
  natural(0.55, 'Natural');

  const VoicePace(this.rate, this.label);

  final double rate;
  final String label;

  /// The "ouvir devagar" button: slower than any setting.
  static const double slowerRate = 0.25;
}

/// Accent colors the user can pick; index 0 is the original brand color.
const List<Color> accentPalette = [
  Color(0xFF0F766E),
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFDB2777),
  Color(0xFFEA580C),
  Color(0xFF4D7C0F),
];

/// Personal preferences kept on the device (no account involved).
class ProfileSettings extends Equatable {
  const ProfileSettings({
    this.displayName = '',
    this.themeMode = ThemeMode.system,
    this.accentIndex = 0,
    this.dailyGoal = defaultDailyGoal,
    this.notificationsEnabled = false,
    this.reminderMode = ReminderMode.immediate,
    this.dailyReminderMinutes = 19 * 60,
    this.quietHoursEnabled = false,
    this.quietStartMinutes = 22 * 60,
    this.quietEndMinutes = 8 * 60,
    this.autoSpeak = true,
    this.voicePace = VoicePace.calm,
    this.listeningMode = false,
  });

  static const int defaultDailyGoal = 20;
  static const int minDailyGoal = 5;
  static const int maxDailyGoal = 100;

  final String displayName;
  final ThemeMode themeMode;
  final int accentIndex;
  final int dailyGoal;
  final bool notificationsEnabled;
  final ReminderMode reminderMode;

  /// Minutes since local midnight.
  final int dailyReminderMinutes;
  final bool quietHoursEnabled;
  final int quietStartMinutes;
  final int quietEndMinutes;

  /// Reads each card's phrase aloud as soon as it shows up in a review.
  final bool autoSpeak;

  final VoicePace voicePace;

  /// Reviews start by ear: the phrase plays with its text hidden until
  /// the answer is shown.
  final bool listeningMode;

  Color get accentColor => accentPalette[accentIndex % accentPalette.length];

  /// One or two letters for the avatar; empty when no name is set.
  String get initials {
    final parts = displayName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1))
        .toUpperCase();
  }

  ProfileSettings copyWith({
    String? displayName,
    ThemeMode? themeMode,
    int? accentIndex,
    int? dailyGoal,
    bool? notificationsEnabled,
    ReminderMode? reminderMode,
    int? dailyReminderMinutes,
    bool? quietHoursEnabled,
    int? quietStartMinutes,
    int? quietEndMinutes,
    bool? autoSpeak,
    VoicePace? voicePace,
    bool? listeningMode,
  }) {
    return ProfileSettings(
      displayName: displayName ?? this.displayName,
      themeMode: themeMode ?? this.themeMode,
      accentIndex: accentIndex ?? this.accentIndex,
      dailyGoal: dailyGoal ?? this.dailyGoal,
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      reminderMode: reminderMode ?? this.reminderMode,
      dailyReminderMinutes: dailyReminderMinutes ?? this.dailyReminderMinutes,
      quietHoursEnabled: quietHoursEnabled ?? this.quietHoursEnabled,
      quietStartMinutes: quietStartMinutes ?? this.quietStartMinutes,
      quietEndMinutes: quietEndMinutes ?? this.quietEndMinutes,
      autoSpeak: autoSpeak ?? this.autoSpeak,
      voicePace: voicePace ?? this.voicePace,
      listeningMode: listeningMode ?? this.listeningMode,
    );
  }

  @override
  List<Object?> get props => [
    displayName,
    themeMode,
    accentIndex,
    dailyGoal,
    notificationsEnabled,
    reminderMode,
    dailyReminderMinutes,
    quietHoursEnabled,
    quietStartMinutes,
    quietEndMinutes,
    autoSpeak,
    voicePace,
    listeningMode,
  ];
}
