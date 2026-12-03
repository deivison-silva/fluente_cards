import 'dart:developer';

import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/review_streak.dart';
import 'package:fluent_cards/features/notifications/domain/reminder_planner.dart';
import 'package:fluent_cards/features/notifications/domain/review_notifier.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';

/// Keeps the single pending reminder in sync with the deck and settings.
class ReminderScheduler {
  ReminderScheduler({
    required this._repository,
    required this._notifier,
    this._settings = const ProfileSettings(),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final FlashcardRepository _repository;
  final ReviewNotifier _notifier;
  final DateTime Function() _clock;
  ProfileSettings _settings;

  bool _running = false;
  bool _dirty = false;

  /// Settings changed: reschedule with the new values.
  Future<void> updateSettings(ProfileSettings settings) {
    _settings = settings;
    return reschedule();
  }

  /// Recomputes and replaces the pending reminder. Calls made while a run is
  /// in flight are coalesced into one extra run, so rapid edits never queue
  /// up or reorder.
  Future<void> reschedule() async {
    if (_running) {
      _dirty = true;
      return;
    }
    _running = true;
    try {
      do {
        _dirty = false;
        await _runOnce();
      } while (_dirty);
    } finally {
      _running = false;
    }
  }

  Future<void> _runOnce() async {
    try {
      final settings = _settings;
      if (!settings.notificationsEnabled) {
        await _notifier.cancel();
        return;
      }
      final cards = await _repository.getAllCards();
      final now = _clock();
      final activity = ReviewActivity.from(
        await _repository.getReviewTimestamps(),
        now,
      );
      final plan = planReminder(
        dueTimes: cards.map((card) => card.nextReviewAt),
        now: now,
        settings: settings,
        reviewedToday: activity.reviewedToday,
      );
      if (plan == null) {
        await _notifier.cancel();
      } else {
        await _notifier.schedule(at: plan.at, dueCount: plan.dueCount);
      }
    } catch (error) {
      // A notification failure must never break reviewing.
      log('FluentCards: failed to schedule reminder', error: error);
    }
  }
}
