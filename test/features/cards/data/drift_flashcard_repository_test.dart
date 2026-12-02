import 'package:fluent_cards/features/cards/data/default_cards.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/cards/data/drift/drift_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  Flashcard card({
    required String id,
    required DateTime nextReviewAt,
    String? tag,
    int repetitions = 0,
    int intervalDays = 0,
    double easeFactor = 2.5,
    int lapses = 0,
  }) {
    return Flashcard(
      id: id,
      front: 'front $id',
      back: 'back $id',
      tag: tag,
      repetitions: repetitions,
      intervalDays: intervalDays,
      easeFactor: easeFactor,
      lapses: lapses,
      nextReviewAt: nextReviewAt,
    );
  }

  group('DriftFlashcardRepository', () {
    late AppDatabase db;

    setUp(() {
      db = createInMemoryAppDatabase();
    });

    tearDown(() async {
      await db.close();
    });

    test('seeds starter deck once when database is empty', () async {
      final repository = DriftFlashcardRepository(db, clock: () => fixedNow);

      final firstRead = await repository.getAllCards();
      expect(firstRead, defaultCards(fixedNow));

      // Deleting one card must not trigger re-seeding on subsequent reads.
      await repository.deleteCard(firstRead.first.id);
      final afterDelete = await repository.getAllCards();
      expect(afterDelete, hasLength(firstRead.length - 1));
    });

    test('getDueCards returns only cards whose review is due', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );

      await repository.saveCard(
        card(id: '1', nextReviewAt: fixedNow.subtract(const Duration(days: 1))),
      );
      await repository.saveCard(card(id: '2', nextReviewAt: fixedNow));
      await repository.saveCard(
        card(id: '3', nextReviewAt: fixedNow.add(const Duration(days: 1))),
      );

      final dueCards = await repository.getDueCards();

      expect(dueCards.map((c) => c.id), ['1', '2']);
    });

    test('getDueCards is ordered oldest-due first', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );

      await repository.saveCard(
        card(
          id: 'b',
          nextReviewAt: fixedNow.subtract(const Duration(hours: 10)),
        ),
      );
      await repository.saveCard(
        card(
          id: 'a',
          nextReviewAt: fixedNow.subtract(const Duration(hours: 30)),
        ),
      );
      await repository.saveCard(
        card(
          id: 'c',
          nextReviewAt: fixedNow.subtract(const Duration(hours: 20)),
        ),
      );

      final dueCards = await repository.getDueCards();

      expect(dueCards.map((c) => c.id), ['a', 'c', 'b']);
    });

    test('saveCard upserts all fields (including nullable tag) and deleteCard removes it', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );

      final initial = card(
        id: '1',
        nextReviewAt: fixedNow,
        tag: 'Tech',
        repetitions: 2,
        intervalDays: 6,
        easeFactor: 2.65,
        lapses: 1,
      );

      await repository.saveCard(initial);
      expect(await repository.getAllCards(), [initial]);

      final updated = Flashcard(
        id: '1',
        front: 'updated front',
        back: 'updated back',
        tag: null,
        repetitions: 3,
        intervalDays: 16,
        easeFactor: 2.8,
        lapses: 0,
        nextReviewAt: fixedNow.add(const Duration(days: 16)),
      );

      await repository.saveCard(updated);
      expect(await repository.getAllCards(), [updated]);

      await repository.deleteCard('1');
      expect(await repository.getAllCards(), isEmpty);
    });

    test(
      'recordReview stores review logs and returns timestamps newest-first',
      () async {
        final repository = DriftFlashcardRepository(
          db,
          clock: () => fixedNow,
          seedOnEmpty: false,
        );

        final earlier = fixedNow.subtract(const Duration(days: 1));
        await repository.recordReview(
          cardId: '1',
          rating: ReviewRating.good,
          reviewedAt: earlier,
        );
        await repository.recordReview(
          cardId: '1',
          rating: ReviewRating.easy,
          reviewedAt: fixedNow,
        );

        final timestamps = await repository.getReviewTimestamps();
        expect(timestamps, [fixedNow, earlier]);
      },
    );

    test('deleteReview removes only the given review log', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );

      final earlier = fixedNow.subtract(const Duration(days: 1));
      await repository.recordReview(
        cardId: '1',
        rating: ReviewRating.good,
        reviewedAt: earlier,
      );
      final latestId = await repository.recordReview(
        cardId: '1',
        rating: ReviewRating.easy,
        reviewedAt: fixedNow,
      );

      await repository.deleteReview(latestId);

      expect(await repository.getReviewTimestamps(), [earlier]);
    });

    test('importDeck inserts and updates cards in one go', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );
      await repository.saveCard(card(id: '1', nextReviewAt: fixedNow));

      final replaced = card(id: '1', nextReviewAt: fixedNow, tag: 'New');
      final added = card(id: '2', nextReviewAt: fixedNow);
      await repository.importDeck(cards: [replaced, added]);

      expect(await repository.getAllCards(), [replaced, added]);
    });

    test('saveCard updates a card in place, keeping the row order', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );
      for (final id in ['a', 'b', 'c']) {
        await repository.saveCard(card(id: id, nextReviewAt: fixedNow));
      }

      await repository.saveCard(
        card(id: 'a', nextReviewAt: fixedNow, tag: 'edited'),
      );

      final cards = await repository.getAllCards();
      expect(cards.map((c) => c.id), ['a', 'b', 'c']);
      expect(cards.first.tag, 'edited');
    });

    test('importDeck adds each review once (re-import adds nothing)', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );
      final reviews = [
        ReviewLog(
          cardId: '1',
          rating: ReviewRating.good,
          reviewedAt: fixedNow.subtract(const Duration(days: 1)),
        ),
        ReviewLog(
          cardId: '1',
          rating: ReviewRating.again,
          reviewedAt: fixedNow,
        ),
      ];
      final deck = [card(id: '1', nextReviewAt: fixedNow)];

      final firstImport = await repository.importDeck(
        cards: deck,
        reviews: reviews,
      );
      final secondImport = await repository.importDeck(
        cards: deck,
        reviews: reviews,
      );

      expect(firstImport, 2);
      expect(secondImport, 0);
      expect(await repository.getReviewLogs(), reviews);
    });

    test('importDeck rolls the cards back when a review fails', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );
      await db.customStatement('''
        CREATE TRIGGER reject_review BEFORE INSERT ON review_logs
        WHEN NEW.card_id = 'bad' BEGIN SELECT RAISE(ABORT, 'rejected'); END;
      ''');

      await expectLater(
        repository.importDeck(
          cards: [card(id: 'ok', nextReviewAt: fixedNow)],
          reviews: [
            ReviewLog(
              cardId: 'bad',
              rating: ReviewRating.good,
              reviewedAt: fixedNow,
            ),
          ],
        ),
        throwsA(anything),
      );
      expect(await repository.getAllCards(), isEmpty);
      expect(await repository.getReviewLogs(), isEmpty);
    });

    test('importDeck saves nothing when one card fails', () async {
      final repository = DriftFlashcardRepository(
        db,
        clock: () => fixedNow,
        seedOnEmpty: false,
      );
      // Make SQLite reject the second card of the batch.
      await db.customStatement('''
        CREATE TRIGGER reject_card BEFORE INSERT ON flashcards
        WHEN NEW.id = 'bad' BEGIN SELECT RAISE(ABORT, 'rejected'); END;
      ''');

      await expectLater(
        repository.importDeck(
          cards: [
            card(id: 'ok', nextReviewAt: fixedNow),
            card(id: 'bad', nextReviewAt: fixedNow),
          ],
        ),
        throwsA(anything),
      );
      expect(await repository.getAllCards(), isEmpty);
    });

    test('does not re-seed after the user deletes every card', () async {
      final firstLaunch = DriftFlashcardRepository(db, clock: () => fixedNow);
      for (final card in await firstLaunch.getAllCards()) {
        await firstLaunch.deleteCard(card.id);
      }

      // A new repository simulates the next app launch on the same file.
      final nextLaunch = DriftFlashcardRepository(db, clock: () => fixedNow);
      expect(await nextLaunch.getAllCards(), isEmpty);
    });
  });

  test('upgrading from v2 with an empty deck does not seed it again', () async {
    final db = AppDatabase(
      NativeDatabase.memory(
        setup: (raw) {
          // Schema exactly as shipped in v2 (V1.1).
          raw.execute('''
            CREATE TABLE flashcards (
              id TEXT NOT NULL, front TEXT NOT NULL, back TEXT NOT NULL,
              tag TEXT NULL, repetitions INTEGER NOT NULL,
              interval_days INTEGER NOT NULL, ease_factor REAL NOT NULL,
              lapses INTEGER NOT NULL, next_review_at INTEGER NOT NULL,
              PRIMARY KEY (id)
            );
          ''');
          raw.execute('''
            CREATE TABLE review_logs (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              card_id TEXT NOT NULL, rating TEXT NOT NULL,
              reviewed_at INTEGER NOT NULL
            );
          ''');
          raw.userVersion = 2;
        },
      ),
    );
    addTearDown(db.close);

    final repository = DriftFlashcardRepository(db, clock: () => fixedNow);
    expect(await repository.getAllCards(), isEmpty);
  });
}
