import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  Flashcard card({required String id, required DateTime nextReviewAt}) {
    return Flashcard(
      id: id,
      front: 'front $id',
      back: 'back $id',
      nextReviewAt: nextReviewAt,
    );
  }

  group('InMemoryFlashcardRepository', () {
    test('getDueCards returns only cards whose review is due', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [
          card(
            id: '1',
            nextReviewAt: fixedNow.subtract(const Duration(days: 1)),
          ),
          card(id: '2', nextReviewAt: fixedNow),
          card(id: '3', nextReviewAt: fixedNow.add(const Duration(days: 1))),
        ],
        clock: () => fixedNow,
      );

      final dueCards = await repository.getDueCards();

      expect(dueCards.map((c) => c.id), ['1', '2']);
    });

    test('getDueCards is ordered oldest-due first', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [
          card(id: 'b', nextReviewAt: fixedNow.subtract(Duration(hours: 10))),
          card(id: 'a', nextReviewAt: fixedNow.subtract(Duration(hours: 30))),
          card(id: 'c', nextReviewAt: fixedNow.subtract(Duration(hours: 20))),
        ],
        clock: () => fixedNow,
      );

      final dueCards = await repository.getDueCards();

      expect(dueCards.map((c) => c.id), ['a', 'c', 'b']);
    });

    test('saveCard upserts by id and deleteCard removes it', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [],
        clock: () => fixedNow,
      );
      final newCard = card(id: '1', nextReviewAt: fixedNow);

      await repository.saveCard(newCard);
      expect(await repository.getAllCards(), [newCard]);

      await repository.saveCard(newCard.copyWith(front: 'updated'));
      expect((await repository.getAllCards()).single.front, 'updated');

      await repository.deleteCard('1');
      expect(await repository.getAllCards(), isEmpty);
    });
  });
}
