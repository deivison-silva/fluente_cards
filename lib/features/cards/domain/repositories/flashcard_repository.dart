import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

abstract interface class FlashcardRepository {
  /// Returns cards whose `nextReviewAt` is on or before `reference`
  /// (defaults to now), ordered oldest-first so the most overdue cards
  /// are reviewed first.
  Future<List<Flashcard>> getDueCards({DateTime? reference});

  Future<List<Flashcard>> getAllCards();

  Future<void> saveCard(Flashcard card);

  /// Restores a deck backup atomically: every card in [cards] is inserted or
  /// updated and every log in [reviews] not stored yet is added — or, if
  /// anything fails, nothing changes.
  ///
  /// A review is already stored when it has the same card, rating and time
  /// (to the second), so importing the same backup twice adds nothing.
  /// Returns how many reviews were added.
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  });

  Future<void> deleteCard(String id);

  /// Records a completed review event for streak and daily progress tracking.
  ///
  /// Returns the id of the stored review so it can be removed by
  /// [deleteReview] (e.g. when the user undoes the rating).
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  });

  /// Removes a review previously stored by [recordReview].
  Future<void> deleteReview(int reviewId);

  /// Returns timestamps of all recorded reviews, ordered newest-first.
  Future<List<DateTime>> getReviewTimestamps();

  /// Returns every recorded review, oldest-first (used by deck export).
  Future<List<ReviewLog>> getReviewLogs();
}
