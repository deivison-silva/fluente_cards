import 'dart:developer';

import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/review/presentation/cubit/review_state.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class _UndoSnapshot {
  const _UndoSnapshot({
    required this.queue,
    required this.previousIndex,
    required this.previousCard,
    required this.reviewId,
  });

  final List<Flashcard> queue;
  final int previousIndex;
  final Flashcard previousCard;

  /// Id of the review log stored for the rating, removed on undo so the
  /// daily count and streak stay accurate.
  final int reviewId;
}

class ReviewCubit extends Cubit<ReviewState> {
  ReviewCubit({
    required this._repository,
    this._scheduler = const SpacedRepetitionScheduler(),
  }) : super(const ReviewLoading());

  final FlashcardRepository _repository;
  final SpacedRepetitionScheduler _scheduler;
  _UndoSnapshot? _lastUndo;

  /// Guards against a second rating/undo starting while one is still being
  /// written (e.g. a double tap), which would record the review twice.
  bool _isBusy = false;

  Future<void> loadDueCards() async {
    _lastUndo = null;
    emit(const ReviewLoading());
    try {
      final dueCards = await _repository.getDueCards();
      if (dueCards.isEmpty) {
        emit(const ReviewEmpty());
        return;
      }
      emit(
        ReviewInProgress(
          queue: dueCards,
          currentIndex: 0,
          isAnswerVisible: false,
        ),
      );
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
      final dueCards = await _repository.getDueCards();
      if (dueCards.isEmpty) return false;
      emit(
        ReviewInProgress(
          queue: dueCards,
          currentIndex: 0,
          isAnswerVisible: false,
        ),
      );
      return true;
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
        queue: current.queue,
        previousIndex: current.currentIndex,
        previousCard: previousCard,
        reviewId: reviewId,
      );

      // Cards that fell into an intraday learning step (10 min / 1 h) go back
      // to the end of this session's queue instead of waiting for a reload.
      final nextQueue = _isIntradayStep(rating, updatedCard, now)
          ? [...current.queue, updatedCard]
          : current.queue;

      final nextIndex = current.currentIndex + 1;
      if (nextIndex >= nextQueue.length) {
        emit(
          ReviewCompleted(
            reviewedCount: nextQueue.map((card) => card.id).toSet().length,
            canUndo: true,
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
      emit(
        ReviewInProgress(
          queue: snapshot.queue,
          currentIndex: snapshot.previousIndex,
          isAnswerVisible: true,
          canUndo: false,
        ),
      );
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
