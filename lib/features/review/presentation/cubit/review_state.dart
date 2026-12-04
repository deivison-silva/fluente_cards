import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

sealed class ReviewState extends Equatable {
  const ReviewState();

  @override
  List<Object?> get props => [];
}

final class ReviewLoading extends ReviewState {
  const ReviewLoading();
}

final class ReviewEmpty extends ReviewState {
  const ReviewEmpty({this.nextDueAt, this.pendingBeyondGoal = 0});

  /// When the next card becomes due; `null` when the deck is empty.
  final DateTime? nextDueAt;

  /// Due cards held back because today's goal is already met; an extra
  /// round can still take them.
  final int pendingBeyondGoal;

  bool get goalReached => pendingBeyondGoal > 0;

  @override
  List<Object?> get props => [nextDueAt, pendingBeyondGoal];
}

final class ReviewInProgress extends ReviewState {
  const ReviewInProgress({
    required this.queue,
    required this.currentIndex,
    required this.isAnswerVisible,
    this.session = 0,
    this.canUndo = false,
    this.errorMessage,
    this.lastRating,
    this.combo = 0,
    this.correctCount = 0,
    this.againCount = 0,
  });

  /// Which load started this session; a reload gives a new one.
  final int session;
  final List<Flashcard> queue;
  final int currentIndex;
  final bool isAnswerVisible;
  final bool canUndo;

  /// Transient message shown above the rating buttons when saving the
  /// previous rating failed; the session is kept so it can be retried.
  final String? errorMessage;

  /// Rating given to the previous card in this session, if any.
  final ReviewRating? lastRating;

  /// Consecutive "good"/"easy" ratings in this session.
  final int combo;
  final int correctCount;
  final int againCount;

  Flashcard get currentCard => queue[currentIndex];
  int get totalCards => queue.length;
  int get reviewedCount => currentIndex;

  ReviewInProgress copyWith({
    List<Flashcard>? queue,
    int? currentIndex,
    bool? isAnswerVisible,
    bool? canUndo,
    String? errorMessage,
    ReviewRating? lastRating,
    int? combo,
    int? correctCount,
    int? againCount,
  }) {
    return ReviewInProgress(
      session: session,
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isAnswerVisible: isAnswerVisible ?? this.isAnswerVisible,
      canUndo: canUndo ?? this.canUndo,
      errorMessage: errorMessage,
      lastRating: lastRating ?? this.lastRating,
      combo: combo ?? this.combo,
      correctCount: correctCount ?? this.correctCount,
      againCount: againCount ?? this.againCount,
    );
  }

  @override
  // [session] is left out on purpose: a reload that finds exactly the same
  // session is not emitted, so the screen (and the card being read) stays.
  List<Object?> get props => [
    queue,
    currentIndex,
    isAnswerVisible,
    canUndo,
    errorMessage,
    lastRating,
    combo,
    correctCount,
    againCount,
  ];
}

final class ReviewCompleted extends ReviewState {
  const ReviewCompleted({
    required this.reviewedCount,
    this.canUndo = false,
    this.correctCount = 0,
    this.againCount = 0,
    this.streakDays = 0,
    this.reviewedToday = 0,
  });

  /// Distinct cards reviewed in the session.
  final int reviewedCount;
  final bool canUndo;

  /// Ratings given in the session (a card rated "again" and then "good"
  /// counts once in each).
  final int correctCount;
  final int againCount;
  final int streakDays;
  final int reviewedToday;

  @override
  List<Object?> get props => [
    reviewedCount,
    canUndo,
    correctCount,
    againCount,
    streakDays,
    reviewedToday,
  ];
}

final class ReviewFailure extends ReviewState {
  const ReviewFailure({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
