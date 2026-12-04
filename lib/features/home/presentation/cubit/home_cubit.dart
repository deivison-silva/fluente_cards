import 'dart:developer';

import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/review_streak.dart';
import 'package:fluent_cards/features/home/presentation/cubit/home_state.dart';
import 'package:fluent_cards/features/review/domain/daily_queue.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class HomeCubit extends Cubit<HomeState> {
  HomeCubit({required this._repository, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now,
      super(const HomeLoading());

  final FlashcardRepository _repository;
  final DateTime Function() _clock;

  /// The time the summary is computed against, for the page's live labels.
  DateTime Function() get clock => _clock;

  Future<void> loadSummary() async {
    if (state is! HomeLoaded) {
      emit(const HomeLoading());
    }

    try {
      final now = _clock();
      final allCards = await _repository.getAllCards();
      final reviewTimestamps = await _repository.getReviewTimestamps();
      final reviewedIds = {
        for (final log in await _repository.getReviewLogs()) log.cardId,
      };

      var dueCount = 0;
      var learningDueCount = 0;
      DateTime? nextScheduled;
      final tagCounts = <String, int>{};

      for (final card in allCards) {
        if (card.isDueAt(now)) {
          dueCount++;
          if (card.lapses > 0) learningDueCount++;
          final tag = card.tag?.trim();
          if (tag != null && tag.isNotEmpty) {
            tagCounts[tag] = (tagCounts[tag] ?? 0) + 1;
          }
        } else if (nextScheduled == null ||
            card.nextReviewAt.isBefore(nextScheduled)) {
          nextScheduled = card.nextReviewAt;
        }
      }

      final activity = ReviewActivity.from(reviewTimestamps, now);

      final sortedTagKeys = tagCounts.keys.toList()
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      final orderedTags = {
        for (final key in sortedTagKeys) key: tagCounts[key]!,
      };

      emit(
        HomeLoaded(
          dueCount: dueCount,
          learningDueCount: learningDueCount,
          upcomingNewCount: upcomingNewCards(
            cards: allCards,
            reviewedIds: reviewedIds,
            now: now,
          ).length,
          totalCount: allCards.length,
          upToDateCount: allCards.length - dueCount,
          dueByTag: Map<String, int>.unmodifiable(orderedTags),
          reviewedTodayCount: activity.reviewedToday,
          currentStreakDays: activity.streakDays,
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
}
