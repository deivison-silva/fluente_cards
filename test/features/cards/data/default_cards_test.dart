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

  test('about 80 phrases for people in tech, the daily first', () {
    expect(cards, hasLength(80));
    expect(
      cards.map((c) => c.tag).toSet(),
      containsAll(['Daily', 'Code review', 'Entrevista']),
    );
    // The daily opens the deck: most of the first day, and of the first
    // two, is daily status.
    final firstBatch = cards.take(starterCardsPerDay);
    expect(firstBatch.first.tag, 'Daily');
    expect(firstBatch.where((c) => c.tag == 'Daily'), hasLength(3));
    final firstTwoDays = cards.take(starterCardsPerDay * 2);
    expect(firstTwoDays.where((c) => c.tag == 'Daily'), hasLength(6));
  });

  test('no phrase is repeated', () {
    final fronts = cards.map((c) => c.front.toLowerCase().trim());
    expect(fronts.toSet(), hasLength(cards.length));
  });
}
