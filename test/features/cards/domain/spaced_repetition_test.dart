import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);
  late SpacedRepetitionScheduler scheduler;

  setUp(() {
    scheduler = SpacedRepetitionScheduler(clock: () => fixedNow);
  });

  Flashcard buildCard({
    int repetitions = 0,
    int intervalDays = 0,
    double easeFactor = 2.5,
    int lapses = 0,
  }) {
    return Flashcard(
      id: 'card-1',
      front: 'Follow through',
      back: 'Levar até o fim',
      repetitions: repetitions,
      intervalDays: intervalDays,
      easeFactor: easeFactor,
      lapses: lapses,
      nextReviewAt: fixedNow,
    );
  }

  group('SpacedRepetitionScheduler', () {
    test('schedules 1 day ahead on first good review', () {
      final result = scheduler.schedule(buildCard(), ReviewRating.good);

      expect(result.repetitions, 1);
      expect(result.intervalDays, 1);
      expect(result.easeFactor, 2.5);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 1)));
    });

    test('schedules 4 days ahead and increases ease on first easy review', () {
      final result = scheduler.schedule(buildCard(), ReviewRating.easy);

      expect(result.repetitions, 1);
      expect(result.intervalDays, 4);
      expect(result.easeFactor, closeTo(2.65, 0.001));
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 4)));
    });

    test('schedules 6 days ahead on second good review', () {
      final card = buildCard(repetitions: 1, intervalDays: 1);
      final result = scheduler.schedule(card, ReviewRating.good);

      expect(result.repetitions, 2);
      expect(result.intervalDays, 6);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 6)));
    });

    test('multiplies interval by easeFactor on third+ good review', () {
      final card = buildCard(repetitions: 2, intervalDays: 6, easeFactor: 2.5);
      final result = scheduler.schedule(card, ReviewRating.good);

      expect(result.repetitions, 3);
      expect(result.intervalDays, 15);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 15)));
    });

    test('resets repetitions and lowers ease factor on again rating', () {
      final card = buildCard(repetitions: 4, intervalDays: 20);
      final result = scheduler.schedule(card, ReviewRating.again);

      expect(result.repetitions, 0);
      expect(result.intervalDays, 0);
      expect(result.easeFactor, closeTo(2.3, 0.001));
      // A mature lapse is not an intraday miss: the learning steps restart.
      expect(result.lapses, 0);
      // Mature card that lapsed goes back to the daily cycle.
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 1)));
    });

    test('a lapsed mature card restarts the learning steps on a new miss', () {
      final lapsed = scheduler.schedule(
        buildCard(repetitions: 4, intervalDays: 20),
        ReviewRating.again,
      );

      final missedAgain = scheduler.schedule(lapsed, ReviewRating.again);

      expect(
        missedAgain.nextReviewAt,
        fixedNow.add(SpacedRepetitionScheduler.againStepFirst),
      );
      expect(missedAgain.lapses, 1);
    });

    test('schedule uses the given reference instant instead of the clock', () {
      final reference = fixedNow.add(const Duration(hours: 3));
      final result = scheduler.schedule(
        buildCard(),
        ReviewRating.good,
        now: reference,
      );

      expect(result.nextReviewAt, reference.add(const Duration(days: 1)));
    });

    test('new card follows intraday learning steps on again ratings', () {
      final first = scheduler.schedule(buildCard(), ReviewRating.again);
      expect(
        first.nextReviewAt,
        fixedNow.add(SpacedRepetitionScheduler.againStepFirst),
      );
      expect(first.lapses, 1);

      final second = scheduler.schedule(first, ReviewRating.again);
      expect(
        second.nextReviewAt,
        fixedNow.add(SpacedRepetitionScheduler.againStepSecond),
      );
      expect(second.lapses, 2);

      // Third miss in the same cycle falls back to the next day.
      final third = scheduler.schedule(second, ReviewRating.again);
      expect(
        third.nextReviewAt,
        fixedNow.add(SpacedRepetitionScheduler.againFallbackDaily),
      );
      expect(third.lapses, 3);
    });

    test('a successful review resets lapses and starts the daily cycle', () {
      final card = buildCard(repetitions: 0, lapses: 2);
      final result = scheduler.schedule(card, ReviewRating.good);

      expect(result.repetitions, 1);
      expect(result.intervalDays, 1);
      expect(result.lapses, 0);
      expect(result.nextReviewAt, fixedNow.add(const Duration(days: 1)));
    });

    test('never lowers ease factor below minEaseFactor', () {
      final card = buildCard(
        repetitions: 2,
        intervalDays: 6,
        easeFactor: SpacedRepetitionScheduler.minEaseFactor,
      );
      final result = scheduler.schedule(card, ReviewRating.again);

      expect(result.easeFactor, SpacedRepetitionScheduler.minEaseFactor);
    });

    test('previewIntervalLabel formats intraday and daily intervals', () {
      final newCard = buildCard(repetitions: 0, lapses: 0);
      expect(
        scheduler.previewIntervalLabel(newCard, ReviewRating.again),
        '10 min',
      );
      expect(
        scheduler.previewIntervalLabel(newCard, ReviewRating.good),
        '1 dia',
      );
      expect(
        scheduler.previewIntervalLabel(newCard, ReviewRating.easy),
        '4 dias',
      );

      final lapsedOnce = buildCard(repetitions: 0, lapses: 1);
      expect(
        scheduler.previewIntervalLabel(lapsedOnce, ReviewRating.again),
        '1 h',
      );
    });
  });
}
