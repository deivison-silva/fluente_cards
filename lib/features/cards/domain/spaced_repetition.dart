import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

enum ReviewRating { again, good, easy }

/// Simplified SM-2 spaced-repetition scheduler.
///
/// Kept as pure Dart with an injectable clock so scheduling rules remain
/// deterministic and fast to unit test.
class SpacedRepetitionScheduler {
  const SpacedRepetitionScheduler({this.clock = _defaultClock});

  static const double minEaseFactor = 1.3;

  /// Intraday learning steps applied after a miss to a card in learning
  /// (brand-new, or relearning after a lapse).
  static const Duration againStepFirst = Duration(minutes: 10);
  static const Duration againStepSecond = Duration(hours: 1);

  /// After two intraday misses the card is rescheduled for the next day
  /// (daily cycle) instead of looping forever within the same session.
  static const Duration againFallbackDaily = Duration(days: 1);

  final DateTime Function() clock;

  static DateTime _defaultClock() => DateTime.now();

  /// Returns [card] rescheduled for [rating].
  ///
  /// Pass [now] when the caller needs the same reference instant (e.g. to
  /// tell whether the result is an intraday step); defaults to [clock].
  Flashcard schedule(Flashcard card, ReviewRating rating, {DateTime? now}) {
    final reference = now ?? clock();

    if (rating == ReviewRating.again) {
      final nextEase = (card.easeFactor - 0.2).clamp(minEaseFactor, 5.0);

      if (card.repetitions > 0) {
        // Mature card that lapsed: back to the daily cycle. It is in
        // learning again, so a new miss restarts the steps at 10 minutes.
        return card.copyWith(
          repetitions: 0,
          intervalDays: 0,
          easeFactor: nextEase,
          lapses: 0,
          nextReviewAt: reference.add(againFallbackDaily),
        );
      }

      // Card in learning: intraday steps (10 min, then 1 hour).
      final interval = switch (card.lapses) {
        0 => againStepFirst,
        1 => againStepSecond,
        _ => againFallbackDaily,
      };

      return card.copyWith(
        repetitions: 0,
        intervalDays: 0,
        easeFactor: nextEase,
        lapses: card.lapses + 1,
        nextReviewAt: reference.add(interval),
      );
    }

    final nextRepetitions = card.repetitions + 1;
    final easeDelta = rating == ReviewRating.easy ? 0.15 : 0.0;
    final nextEase = (card.easeFactor + easeDelta).clamp(minEaseFactor, 5.0);

    final int nextInterval;
    if (nextRepetitions == 1) {
      nextInterval = rating == ReviewRating.easy ? 4 : 1;
    } else if (nextRepetitions == 2) {
      nextInterval = rating == ReviewRating.easy ? 7 : 6;
    } else {
      final multiplier = rating == ReviewRating.easy
          ? nextEase * 1.3
          : nextEase;
      nextInterval = (card.intervalDays * multiplier).round().clamp(1, 3650);
    }

    return card.copyWith(
      repetitions: nextRepetitions,
      intervalDays: nextInterval,
      easeFactor: nextEase,
      lapses: 0,
      nextReviewAt: reference.add(Duration(days: nextInterval)),
    );
  }

  /// Human-readable preview of the next interval for a given [rating]
  /// (e.g. `10 min`, `1 h`, `1 dia`, `4 dias`).
  String previewIntervalLabel(Flashcard card, ReviewRating rating) {
    final now = clock();
    final scheduled = schedule(card, rating, now: now);
    final diff = scheduled.nextReviewAt.difference(now);

    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} min';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} h';
    }
    final days = diff.inDays;
    return days == 1 ? '1 dia' : '$days dias';
  }
}
