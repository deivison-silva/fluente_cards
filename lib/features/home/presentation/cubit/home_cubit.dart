import 'dart:developer';

import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class HomeCubit extends Cubit<HomeState> {
  HomeCubit({required this._repository, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const HomeLoading());

  final FlashcardRepository _repository;
  final DateTime Function() _clock;

  Future<void> loadSummary() async {
    if (state is! HomeLoaded) {
      emit(const HomeLoading());
    }

    try {
      final now = _clock();
      final allCards = await _repository.getAllCards();
      final reviewTimestamps = await _repository.getReviewTimestamps();

      var dueCount = 0;
      DateTime? nextScheduled;
      final tagCounts = <String, int>{};

      for (final card in allCards) {
        if (card.isDueAt(now)) {
          dueCount++;
          final tag = card.tag?.trim();
          if (tag != null && tag.isNotEmpty) {
            tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
          }
        } else if (nextScheduled == null ||
            card.nextReviewAt.isBefore(nextScheduled)) {
          nextScheduled = card.nextReviewAt;
        }
      }

      final today = _dateOnly(now);
      final reviewedDays = <DateTime>{};
      var reviewedTodayCount = 0;
      for (final ts in reviewTimestamps) {
        final day = _dateOnly(ts);
        reviewedDays.add(day);
        if (day == today) {
          reviewedTodayCount++;
        }
      }

      final streak = _calculateStreak(reviewedDays, today);

      final sortedTagKeys = tagCounts.keys.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final orderedTags = {
        for (final key in sortedTagKeys) key: tagCounts[key]!,
      };

      emit(
        HomeLoaded(
          dueCount: dueCount,
          totalCount: allCards.length,
          upToDateCount: allCards.length - dueCount,
          dueByTag: Map<String, int>.unmodifiable(orderedTags),
          reviewedTodayCount: reviewedTodayCount,
          currentStreakDays: streak,
          nextScheduledReviewAt: nextScheduled,
        ),
      );
    } catch (error) {
      log('FluentCards: failed to load home summary', error: error);
      emit(
        const HomeFailure(
          message: 'Não foi possível carregar o resumo diário.',
        ),
      );
    }
  }

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  /// Calendar-based (not 24 h) so days with a DST shift still map to the
  /// previous local midnight.
  static DateTime _previousDay(DateTime day) =>
      DateTime(day.year, day.month, day.day - 1);

  static int _calculateStreak(Set<DateTime> reviewedDays, DateTime today) {
    if (reviewedDays.isEmpty) return 0;

    var cursor = reviewedDays.contains(today) ? today : _previousDay(today);
    var streak = 0;
    while (reviewedDays.contains(cursor)) {
      streak++;
      cursor = _previousDay(cursor);
    }
    return streak;
  }
}
