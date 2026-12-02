import 'package:fluent_cards/app/copy/fun_copy.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('sessionCheer', () {
    String? cheer({
      required int done,
      int total = 10,
      int combo = 0,
      ReviewRating? last = ReviewRating.good,
    }) => FunCopy.sessionCheer(
      done: done,
      total: total,
      combo: combo,
      lastRating: last,
    );

    test('silent on the first card and on ordinary moments', () {
      expect(cheer(done: 0, last: null), isNull);
      expect(cheer(done: 2, combo: 2), isNull);
    });

    test('encourages after a miss', () {
      expect(cheer(done: 2, last: ReviewRating.again), isNotNull);
    });

    test('celebrates combos of 3, 5 and multiples of 10 only', () {
      expect(cheer(done: 3, combo: 3), contains('3'));
      expect(cheer(done: 5, combo: 5), contains('5'));
      expect(cheer(done: 7, combo: 4, total: 30), isNull);
      expect(cheer(done: 10, combo: 10, total: 30), contains('10'));
    });

    test('halfway and last card', () {
      expect(cheer(done: 5, combo: 1), isNotNull);
      expect(cheer(done: 9, combo: 1), isNotNull);
      // Short sessions skip the halfway cheer.
      expect(cheer(done: 2, total: 4, combo: 1), isNull);
    });

    test('same inputs always give the same text', () {
      expect(
        cheer(done: 4, last: ReviewRating.again),
        cheer(done: 4, last: ReviewRating.again),
      );
    });
  });

  test('completion title depends on accuracy', () {
    const perfect = FunCopy.perfectTitles;
    expect(
      perfect,
      contains(FunCopy.completionTitle(correct: 5, again: 0, seed: 1)),
    );
    expect(
      perfect,
      isNot(contains(FunCopy.completionTitle(correct: 1, again: 3, seed: 1))),
    );
  });

  test('streak milestones and goal line', () {
    expect(FunCopy.streakLine(7), contains('semana'));
    expect(FunCopy.streakLine(4), allOf(startsWith('🔥'), contains('4 dias')));
    expect(FunCopy.goalLine(reviewedToday: 20, goal: 20), contains('batida'));
    expect(
      FunCopy.goalLine(reviewedToday: 19, goal: 20),
      'Falta 1 card pra meta de hoje 👀',
    );
  });

  test('greeting follows the time of day', () {
    expect(
      FunCopy.greeting('Ana', DateTime(2026, 1, 1, 8)),
      'Bom dia, Ana! 👋',
    );
    expect(
      FunCopy.greeting('Ana', DateTime(2026, 1, 1, 14)),
      'Boa tarde, Ana! 👋',
    );
    expect(
      FunCopy.greeting('Ana', DateTime(2026, 1, 1, 21)),
      'Boa noite, Ana! 👋',
    );
  });

  test('formatUntil', () {
    final now = DateTime(2026, 12, 2, 10);
    expect(
      formatUntil(now.add(const Duration(seconds: 20)), now),
      'em instantes',
    );
    expect(formatUntil(now.add(const Duration(minutes: 10)), now), 'em 10 min');
    expect(formatUntil(DateTime(2026, 12, 2, 14, 5), now), 'hoje às 14:05');
    expect(formatUntil(DateTime(2026, 12, 3, 9), now), 'amanhã às 09:00');
    expect(formatUntil(DateTime(2026, 12, 6, 9), now), 'em 4 dias (06/12)');
  });

  test('notification texts vary with the seed and keep the count', () {
    expect(FunCopy.notificationBody(4, 0), contains('4'));
    expect(
      FunCopy.notificationBody(4, 0),
      isNot(FunCopy.notificationBody(4, 1)),
    );
  });

  test('every situation has a broad repertoire', () {
    expect(FunCopy.missCheers.length, greaterThanOrEqualTo(6));
    expect(FunCopy.comboCheers(5).length, greaterThanOrEqualTo(6));
    expect(FunCopy.lastCardCheers.length, greaterThanOrEqualTo(6));
    expect(FunCopy.halfwayCheers.length, greaterThanOrEqualTo(6));
    expect(FunCopy.perfectTitles.length, greaterThanOrEqualTo(6));
    expect(FunCopy.goodTitles.length, greaterThanOrEqualTo(6));
    expect(FunCopy.effortTitles.length, greaterThanOrEqualTo(6));
    expect(FunCopy.nothingNewLines.length, greaterThanOrEqualTo(6));
    expect(
      {for (var i = 0; i < 20; i++) FunCopy.emptyTitle(i)}.length,
      greaterThanOrEqualTo(6),
    );
    expect(
      {for (var i = 0; i < 20; i++) FunCopy.notificationTitle(i)}.length,
      greaterThanOrEqualTo(6),
    );
  });

  test('late-night greeting', () {
    expect(
      FunCopy.greeting('Ana', DateTime(2026, 1, 1, 2)),
      'Boa madrugada, Ana! 👋',
    );
  });
}
