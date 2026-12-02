import 'package:fluent_cards/features/cards/data/default_cards.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

/// In-memory repository used in tests and as a fast validation stand-in for
/// the data layer before persistence (Drift/SQLite) is wired in.
class InMemoryFlashcardRepository implements FlashcardRepository {
  /// [reviewTimestamps] seeds the review history with bare timestamps
  /// (stored as anonymous "good" reviews), enough for streak scenarios.
  InMemoryFlashcardRepository({
    List<Flashcard>? seed,
    List<DateTime>? reviewTimestamps,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       _cards = List<Flashcard>.from(
         seed ?? defaultCards((clock ?? DateTime.now)()),
       ) {
    for (final timestamp in reviewTimestamps ?? const <DateTime>[]) {
      _reviews[_nextReviewId++] = ReviewLog(
        cardId: '',
        rating: ReviewRating.good,
        reviewedAt: timestamp,
      );
    }
  }

  final DateTime Function() _clock;
  final List<Flashcard> _cards;
  final Map<int, ReviewLog> _reviews = {};
  int _nextReviewId = 1;

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) async {
    final now = reference ?? _clock();
    final dueCards = _cards.where((card) => card.isDueAt(now)).toList();
    dueCards.sort((a, b) => a.nextReviewAt.compareTo(b.nextReviewAt));
    return dueCards;
  }

  @override
  Future<List<Flashcard>> getAllCards() async {
    return List<Flashcard>.unmodifiable(_cards);
  }

  @override
  Future<void> saveCard(Flashcard card) async => _upsert(card);

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async {
    cards.forEach(_upsert);
    final seen = {for (final review in _reviews.values) _reviewKey(review)};
    var added = 0;
    for (final review in reviews) {
      if (seen.add(_reviewKey(review))) {
        _reviews[_nextReviewId++] = review;
        added++;
      }
    }
    return added;
  }

  void _upsert(Flashcard card) {
    final index = _cards.indexWhere((item) => item.id == card.id);
    if (index == -1) {
      _cards.add(card);
    } else {
      _cards[index] = card;
    }
  }

  /// Same identity as the SQLite repository: card, rating and second.
  static String _reviewKey(ReviewLog review) =>
      '${review.cardId}|${review.rating.name}|'
      '${review.reviewedAt.millisecondsSinceEpoch ~/ 1000}';

  @override
  Future<void> deleteCard(String id) async {
    _cards.removeWhere((card) => card.id == id);
  }

  @override
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  }) async {
    final id = _nextReviewId++;
    _reviews[id] = ReviewLog(
      cardId: cardId,
      rating: rating,
      reviewedAt: reviewedAt ?? _clock(),
    );
    return id;
  }

  @override
  Future<void> deleteReview(int reviewId) async {
    _reviews.remove(reviewId);
  }

  @override
  Future<List<DateTime>> getReviewTimestamps() async {
    final sorted = _reviews.values.map((review) => review.reviewedAt).toList()
      ..sort((a, b) => b.compareTo(a));
    return List<DateTime>.unmodifiable(sorted);
  }

  @override
  Future<List<ReviewLog>> getReviewLogs() async {
    final sorted = _reviews.values.toList()
      ..sort((a, b) => a.reviewedAt.compareTo(b.reviewedAt));
    return List<ReviewLog>.unmodifiable(sorted);
  }
}
