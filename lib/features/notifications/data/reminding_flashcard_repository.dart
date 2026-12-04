import 'dart:async';

import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/notifications/domain/reminder_scheduler.dart';

/// Wraps a repository and re-plans the reminder whenever the deck changes,
/// so no cubit has to know about notifications.
///
/// Writes made while reviewing (a rating saves the card and logs the
/// review, card after card) re-plan once, [settleDelay] after the last one:
/// re-planning reads the whole deck and history and calls the notification
/// plugin, which runs on the UI thread on Android, and doing it twice per
/// rating made the next card stutter on low-end phones.
class RemindingFlashcardRepository implements FlashcardRepository {
  RemindingFlashcardRepository(
    this._inner,
    this._scheduler, {
    this.settleDelay = const Duration(seconds: 2),
  });

  final FlashcardRepository _inner;
  final ReminderScheduler _scheduler;
  final Duration settleDelay;
  Timer? _pending;

  void _rescheduleSoon() {
    _pending?.cancel();
    _pending = Timer(settleDelay, _rescheduleNow);
  }

  void _rescheduleNow() {
    _pending?.cancel();
    _pending = null;
    _scheduler.reschedule();
  }

  /// Re-plans now if a write is still waiting (e.g. the app is being
  /// left right after a rating).
  void flush() {
    if (_pending != null) _rescheduleNow();
  }

  /// Drops a pending re-plan (the app is going away).
  void dispose() {
    _pending?.cancel();
    _pending = null;
  }

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) =>
      _inner.getDueCards(reference: reference);

  @override
  Future<List<Flashcard>> getAllCards() => _inner.getAllCards();

  @override
  Future<void> saveCard(Flashcard card) async {
    await _inner.saveCard(card);
    _rescheduleSoon();
  }

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async {
    final added = await _inner.importDeck(cards: cards, reviews: reviews);
    _rescheduleNow();
    return added;
  }

  @override
  Future<void> deleteCard(String id) async {
    await _inner.deleteCard(id);
    _rescheduleNow();
  }

  // Reviews count towards the daily goal, which the reminder honours.
  @override
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  }) async {
    final id = await _inner.recordReview(
      cardId: cardId,
      rating: rating,
      reviewedAt: reviewedAt,
    );
    _rescheduleSoon();
    return id;
  }

  @override
  Future<void> deleteReview(int reviewId) async {
    await _inner.deleteReview(reviewId);
    _rescheduleSoon();
  }

  @override
  Future<List<DateTime>> getReviewTimestamps() => _inner.getReviewTimestamps();

  @override
  Future<List<ReviewLog>> getReviewLogs() => _inner.getReviewLogs();
}
