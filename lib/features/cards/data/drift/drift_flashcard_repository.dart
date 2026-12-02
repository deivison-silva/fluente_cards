import 'package:drift/drift.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

/// Production [FlashcardRepository] backed by local SQLite (Drift).
///
/// The database lives in the app's documents directory, so cards, scheduling
/// state and history survive restarts. A starter deck is seeded on first launch.
class DriftFlashcardRepository implements FlashcardRepository {
  DriftFlashcardRepository(
    this._db, {
    DateTime Function()? clock,
    this._seedOnEmpty = true,
  }) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final DateTime Function() _clock;
  final bool _seedOnEmpty;
  Future<void>? _seededFuture;

  Future<void> _ensureSeeded() async {
    if (!_seedOnEmpty) return;
    final pending = _seededFuture;
    if (pending != null) {
      await pending;
      return;
    }

    final future = _db.seedStarterDeckOnce(now: _clock());
    _seededFuture = future;
    try {
      await future;
    } catch (_) {
      _seededFuture = null;
      rethrow;
    }
  }

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) async {
    await _ensureSeeded();
    final now = reference ?? _clock();

    final query = _db.select(_db.flashcards)
      ..where((row) => row.nextReviewAt.isSmallerOrEqualValue(now))
      ..orderBy([(row) => OrderingTerm.asc(row.nextReviewAt)]);
    final rows = await query.get();
    return rows.map(_toEntity).toList(growable: false);
  }

  @override
  Future<List<Flashcard>> getAllCards() async {
    await _ensureSeeded();
    final rows = await _db.select(_db.flashcards).get();
    return rows.map(_toEntity).toList(growable: false);
  }

  @override
  Future<void> saveCard(Flashcard card) async {
    await _ensureSeeded();
    // A real upsert (ON CONFLICT DO UPDATE): INSERT OR REPLACE deletes and
    // re-inserts the row, which reorders rows and would fire ON DELETE
    // cascades if foreign keys are ever added.
    await _db.into(_db.flashcards).insertOnConflictUpdate(_toCompanion(card));
  }

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async {
    await _ensureSeeded();
    return _db.transaction(() async {
      await _db.batch((batch) {
        batch.insertAllOnConflictUpdate(
          _db.flashcards,
          cards.map(_toCompanion),
        );
      });
      if (reviews.isEmpty) return 0;

      final stored = await _db.select(_db.reviewLogs).get();
      final seen = {
        for (final row in stored)
          _reviewKey(row.cardId, row.rating, row.reviewedAt),
      };
      final fresh = [
        for (final review in reviews)
          if (seen.add(
            _reviewKey(review.cardId, review.rating.name, review.reviewedAt),
          ))
            ReviewLogsCompanion.insert(
              cardId: review.cardId,
              rating: review.rating.name,
              reviewedAt: review.reviewedAt,
            ),
      ];
      await _db.batch((batch) => batch.insertAll(_db.reviewLogs, fresh));
      return fresh.length;
    });
  }

  /// Drift stores DateTime with second precision, so reviews are compared
  /// to the second.
  static String _reviewKey(String cardId, String rating, DateTime at) =>
      '$cardId|$rating|${at.millisecondsSinceEpoch ~/ 1000}';

  FlashcardsCompanion _toCompanion(Flashcard card) => FlashcardsCompanion(
    id: Value(card.id),
    front: Value(card.front),
    back: Value(card.back),
    tag: Value(card.tag),
    repetitions: Value(card.repetitions),
    intervalDays: Value(card.intervalDays),
    easeFactor: Value(card.easeFactor),
    lapses: Value(card.lapses),
    nextReviewAt: Value(card.nextReviewAt),
  );

  @override
  Future<void> deleteCard(String id) async {
    await _ensureSeeded();
    await (_db.delete(_db.flashcards)..where((row) => row.id.equals(id))).go();
  }

  @override
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  }) async {
    await _ensureSeeded();
    return _db
        .into(_db.reviewLogs)
        .insert(
          ReviewLogsCompanion.insert(
            cardId: cardId,
            rating: rating.name,
            reviewedAt: reviewedAt ?? _clock(),
          ),
        );
  }

  @override
  Future<void> deleteReview(int reviewId) async {
    await (_db.delete(
      _db.reviewLogs,
    )..where((row) => row.id.equals(reviewId))).go();
  }

  @override
  Future<List<DateTime>> getReviewTimestamps() async {
    await _ensureSeeded();
    final query = _db.select(_db.reviewLogs)
      ..orderBy([(row) => OrderingTerm.desc(row.reviewedAt)]);
    final rows = await query.get();
    return rows.map((row) => row.reviewedAt).toList(growable: false);
  }

  @override
  Future<List<ReviewLog>> getReviewLogs() async {
    await _ensureSeeded();
    final query = _db.select(_db.reviewLogs)
      ..orderBy([
        (row) => OrderingTerm.asc(row.reviewedAt),
        (row) => OrderingTerm.asc(row.id),
      ]);
    final rows = await query.get();
    return rows
        .map(
          (row) => ReviewLog(
            cardId: row.cardId,
            rating: ReviewRating.values.byName(row.rating),
            reviewedAt: row.reviewedAt,
          ),
        )
        .toList(growable: false);
  }

  Flashcard _toEntity(FlashcardsData row) => Flashcard(
    id: row.id,
    front: row.front,
    back: row.back,
    tag: row.tag,
    repetitions: row.repetitions,
    intervalDays: row.intervalDays,
    easeFactor: row.easeFactor,
    lapses: row.lapses,
    nextReviewAt: row.nextReviewAt,
  );
}
