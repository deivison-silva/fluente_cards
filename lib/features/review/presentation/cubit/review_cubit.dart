import 'dart:developer';

import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/review_streak.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/review/domain/daily_queue.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class _UndoSnapshot {
  const _UndoSnapshot({
    required this.previousState,
    required this.previousCard,
    required this.reviewId,
  });

  /// Session state right before the rating (answer visible), so undo also
  /// restores the session counters.
  final ReviewInProgress previousState;
  final Flashcard previousCard;

  /// Id of the review log stored for the rating, removed on undo so the
  /// daily count and streak stay accurate.
  final int reviewId;
}

class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit({
    required this._repository,
    this._scheduler = const SpacedRepetitionScheduler(),
    this._dailyGoal,
  }) : super(const ReviewLoading());

  final FlashcardRepository _repository;
  final SpacedRepetitionScheduler _scheduler;

  /// Reads the current daily goal (it can change in the profile at any
  /// time); `null` means no cap.
  final int Function()? _dailyGoal;
  _UndoSnapshot? _lastUndo;

  /// Guards against a second rating/undo starting while one is still being
  /// written (e.g. a double tap), which would record the review twice.
  bool _isBusy = false;

  /// Bumped on every load, so a reloaded session is a new one on screen.
  int _session = 0;

  /// Starts a session with today's share of the due cards. With [extra]
  /// the daily goal is already met and the user asked for another round.
  ///
  /// Reloads keep the current screen until the new one is ready: coming
  /// back to the tab must not flash a spinner for a query that takes a few
  /// milliseconds. Only the first load (and a retry after a failure) shows
  /// the spinner.
  Future<void> loadDueCards({bool extra = false}) async {
    _lastUndo = null;
    if (state is! ReviewInProgress &&
        state is! ReviewEmpty &&
        state is! ReviewCompleted) {
      emit(const ReviewLoading());
    }
    try {
      emit(await _nextSessionState(extra: extra));
    } catch (error) {
      log('FluentCards: failed to load due cards', error: error);
      emit(
        const ReviewFailure(
          message: 'Não foi possível carregar os cards de revisão.',
        ),
      );
    }
  }

  /// Re-checks for due cards without leaving the empty screen (no loading
  /// flash). Returns `true` when new cards were found and the session started.
  Future<bool> refreshDueCards() async {
    if (state is! ReviewEmpty) {
      await loadDueCards();
      return state is ReviewInProgress;
    }
    try {
      final next = await _nextSessionState();
      emit(next);
      return next is ReviewInProgress;
    } catch (error) {
      log('FluentCards: failed to refresh due cards', error: error);
      emit(
        const ReviewFailure(
          message: 'Não foi possível carregar os cards de revisão.',
        ),
      );
      return false;
    }
  }

  Future<ReviewState> _nextSessionState({bool extra = false}) async {
    final dueCards = await _repository.getDueCards();
    final goal = _dailyGoal?.call();
    final queue = goal == null
        ? dueCards
        : planDailyQueue(
            due: dueCards,
            goal: goal,
            reviewedToday: (await _activity(_scheduler.clock())).reviewedToday,
            extra: extra,
            upcoming: extra ? const [] : await _upcomingNewCards(),
          );
    if (queue.isEmpty) {
      return ReviewEmpty(
        nextDueAt: await _nextDueAt(),
        pendingBeyondGoal: dueCards.length,
      );
    }
    return ReviewInProgress(
      session: ++_session,
      queue: queue,
      currentIndex: 0,
      isAnswerVisible: false,
    );
  }

  Future<List<Flashcard>> _upcomingNewCards() async {
    try {
      return upcomingNewCards(
        cards: await _repository.getAllCards(),
        reviewedIds: {
          for (final log in await _repository.getReviewLogs()) log.cardId,
        },
        now: _scheduler.clock(),
      );
    } catch (error) {
      // Only fills the goal; the due cards still make a session.
      log('FluentCards: failed to load upcoming cards', error: error);
      return const [];
    }
  }

  /// Next card to become due in the future. Cards already due but held back
  /// by the daily goal don't count: the empty screen would reload forever.
  Future<DateTime?> _nextDueAt() async {
    final now = _scheduler.clock();
    DateTime? next;
    for (final card in await _repository.getAllCards()) {
      if (card.isDueAt(now)) continue;
      if (next == null || card.nextReviewAt.isBefore(next)) {
        next = card.nextReviewAt;
      }
    }
    return next;
  }

  Future<ReviewActivity> _activity(DateTime now) async {
    try {
      return ReviewActivity.from(await _repository.getReviewTimestamps(), now);
    } catch (error) {
      // Only decorates the summary; never fail the session over it.
      log('FluentCards: failed to load review activity', error: error);
      return const ReviewActivity(streakDays: 0, reviewedToday: 0);
    }
  }

  String previewIntervalFor(Flashcard card, ReviewRating rating) =>
      _scheduler.previewIntervalLabel(card, rating);

  void revealAnswer() {
    final current = state;
    if (current is! ReviewInProgress || current.isAnswerVisible) return;
    emit(current.copyWith(isAnswerVisible: true));
  }

  Future<void> rateCurrentCard(ReviewRating rating) async {
    final current = state;
    if (current is! ReviewInProgress || !current.isAnswerVisible) return;
    if (_isBusy) return;
    _isBusy = true;

    try {
      // A single reference instant: reading the clock again after the
      // awaits below would make a 1-day fallback look shorter than a day.
      final now = _scheduler.clock();
      final previousCard = current.currentCard;
      final updatedCard = _scheduler.schedule(previousCard, rating, now: now);
      await _repository.saveCard(updatedCard);
      final reviewId = await _repository.recordReview(
        cardId: previousCard.id,
        rating: rating,
        reviewedAt: now,
      );

      _lastUndo = _UndoSnapshot(
        previousState: current,
        previousCard: previousCard,
        reviewId: reviewId,
      );

      final isCorrect = rating != ReviewRating.again;
      final correctCount = current.correctCount + (isCorrect ? 1 : 0);
      final againCount = current.againCount + (isCorrect ? 0 : 1);

      // Cards that fell into an intraday learning step (10 min / 1 h) go back
      // to the end of this session's queue instead of waiting for a reload.
      final nextQueue = _isIntradayStep(rating, updatedCard, now)
          ? [...current.queue, updatedCard]
          : current.queue;

      final nextIndex = current.currentIndex + 1;
      if (nextIndex >= nextQueue.length) {
        final activity = await _activity(now);
        emit(
          ReviewCompleted(
            reviewedCount: nextQueue.map((card) => card.id).toSet().length,
            canUndo: true,
            correctCount: correctCount,
            againCount: againCount,
            streakDays: activity.streakDays,
            reviewedToday: activity.reviewedToday,
          ),
        );
        return;
      }

      emit(
        current.copyWith(
          queue: nextQueue,
          currentIndex: nextIndex,
          isAnswerVisible: false,
          canUndo: true,
          lastRating: rating,
          combo: isCorrect ? current.combo + 1 : 0,
          correctCount: correctCount,
          againCount: againCount,
        ),
      );
    } catch (error) {
      // Keep the session alive so the rating can be retried; surface the
      // failure inline instead of discarding the whole queue.
      log('FluentCards: failed to save rating', error: error);
      emit(
        current.copyWith(
          errorMessage: 'Erro ao salvar sua avaliação. Tente novamente.',
        ),
      );
    } finally {
      _isBusy = false;
    }
  }

  bool _isIntradayStep(ReviewRating rating, Flashcard updated, DateTime now) =>
      rating == ReviewRating.again &&
      updated.nextReviewAt.difference(now) <
          SpacedRepetitionScheduler.againFallbackDaily;

  /// Reverts the last rating. Returns `true` when it was undone.
  Future<bool> undoLastRating() async {
    final snapshot = _lastUndo;
    if (snapshot == null || _isBusy) return false;
    _isBusy = true;

    try {
      await _repository.saveCard(snapshot.previousCard);
      await _repository.deleteReview(snapshot.reviewId);
      _lastUndo = null;
      emit(snapshot.previousState.copyWith(canUndo: false));
      return true;
    } catch (error) {
      log('FluentCards: failed to undo rating', error: error);
      final current = state;
      if (current is ReviewInProgress) {
        emit(
          current.copyWith(
            errorMessage: 'Não foi possível desfazer a última avaliação.',
          ),
        );
      }
      return false;
    } finally {
      _isBusy = false;
    }
  }
}
