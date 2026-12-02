import 'package:fluent_cards/features/cards/data/deck_json_codec.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  Matcher formatError(String message) => throwsA(
    isA<FormatException>().having((e) => e.message, 'message', message),
  );

  group('DeckJsonCodec', () {
    test('v2 round trip keeps cards and the review history', () {
      final cards = [
        Flashcard(
          id: 'c1',
          front: 'Keep me posted',
          back: 'Me mantenha informado',
          tag: 'Trabalho',
          repetitions: 2,
          intervalDays: 6,
          easeFactor: 2.65,
          lapses: 0,
          nextReviewAt: fixedNow.add(const Duration(days: 6)),
        ),
      ];
      final reviews = [
        ReviewLog(
          cardId: 'c1',
          rating: ReviewRating.good,
          reviewedAt: fixedNow.subtract(const Duration(days: 1)),
        ),
        ReviewLog(
          cardId: 'c1',
          rating: ReviewRating.easy,
          reviewedAt: fixedNow,
        ),
      ];

      final backup = DeckJsonCodec.decodeBackup(
        DeckJsonCodec.encode(cards, reviews: reviews, exportedAt: fixedNow),
      );

      expect(backup.entries.map((entry) => entry.card), cards);
      expect(backup.reviews, reviews);
    });

    test('still reads v1 backups (no history)', () {
      final backup = DeckJsonCodec.decodeBackup('''
{
  "version": 1,
  "cards": [
    {"id": "1", "front": "Follow through", "back": "Levar até o fim",
     "repetitions": 1, "intervalDays": 1, "easeFactor": 2.5, "lapses": 0,
     "nextReviewAt": "2026-11-25T15:00:00.000Z"}
  ]
}
''');

      expect(backup.entries.single.card.repetitions, 1);
      expect(backup.reviews, isEmpty);
    });

    test('rejects a field with the wrong type, naming card and field', () {
      expect(
        () => DeckJsonCodec.decodeBackup(
          '{"cards": [{"front": 123, "back": "x"}]}',
        ),
        formatError('Card #1: campo "front" inválido.'),
      );
      expect(
        () => DeckJsonCodec.decodeBackup(
          '{"cards": [{"front": "a", "back": "b"}, '
          '{"front": "c", "back": "d", "repetitions": "3"}]}',
        ),
        formatError('Card #2: campo "repetitions" inválido.'),
      );
    });

    test('rejects scheduling values out of range', () {
      expect(
        () => DeckJsonCodec.decodeBackup(
          '{"cards": [{"front": "a", "back": "b", "easeFactor": -4}]}',
        ),
        formatError('Card #1: campo "easeFactor" inválido.'),
      );
      expect(
        () => DeckJsonCodec.decodeBackup(
          '{"cards": [{"front": "a", "back": "b", "intervalDays": -10}]}',
        ),
        formatError('Card #1: campo "intervalDays" inválido.'),
      );
    });

    test('rejects malformed reviews and backups from a newer app', () {
      expect(
        () => DeckJsonCodec.decodeBackup(
          '{"version": 2, "cards": [], "reviews": [["c1", "great", 1]]}',
        ),
        formatError('Revisão #1 inválida no JSON.'),
      );
      expect(
        () => DeckJsonCodec.decodeBackup('{"version": 3, "cards": []}'),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
