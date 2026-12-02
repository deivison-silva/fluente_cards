import 'package:fluent_cards/features/cards/data/default_cards.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 2, 10, 30);
  final cards = defaultCards(now);

  test('has unique ids and no empty text', () {
    expect(cards.map((c) => c.id).toSet(), hasLength(cards.length));
    for (final card in cards) {
      expect(card.front.trim(), isNotEmpty);
      expect(card.back.trim(), isNotEmpty);
      expect(card.tag, isNotNull);
    }
  });

  test('releases starterCardsPerDay cards per day, first batch due now', () {
    final dueNow = cards.where((c) => c.isDueAt(now));
    expect(dueNow, hasLength(starterCardsPerDay));
    expect(
      cards[starterCardsPerDay].nextReviewAt,
      DateTime(2026, 12, 3, 10, 30),
    );
  });
}
