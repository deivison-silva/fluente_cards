import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/notifications/domain/reminder_scheduler.dart';

/// Wraps a repository and re-plans the reminder whenever the deck changes,
/// so no cubit has to know about notifications.
class RemindingFlashcardRepository implements FlashcardRepository {
  RemindingFlashcardRepository(this._inner, this._scheduler);

  final FlashcardRepository _inner;
  final ReminderScheduler _scheduler;

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) =>
      _inner.getDueCards(reference: reference);

  @override
  Future<List<Flashcard>> getAllCards() => _inner.getAllCards();

  @override
  Future<void> saveCard(Flashcard card) async {
    await _inner.saveCard(card);
    _scheduler.reschedule();
  }

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async {
    final added = await _inner.importDeck(cards: cards, reviews: reviews);
    _scheduler.reschedule();
    return added;
  }

  @override
  Future<void> deleteCard(String id) async {
    await _inner.deleteCard(id);
    _scheduler.reschedule();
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
    _scheduler.reschedule();
    return id;
  }

  @override
  Future<void> deleteReview(int reviewId) async {
    await _inner.deleteReview(reviewId);
    _scheduler.reschedule();
  }

  @override
  Future<List<DateTime>> getReviewTimestamps() => _inner.getReviewTimestamps();

  @override
  Future<List<ReviewLog>> getReviewLogs() => _inner.getReviewLogs();
}
