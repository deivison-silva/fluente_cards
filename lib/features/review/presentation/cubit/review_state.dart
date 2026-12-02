import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

sealed class ReviewState extends Equatable {
  const ReviewState();

  @override
  List<Object?> get props => [];
}

final class ReviewLoading extends ReviewState {
  const ReviewLoading();
}

final class ReviewEmpty extends ReviewState {
  const ReviewEmpty();
}

final class ReviewInProgress extends ReviewState {
  const ReviewInProgress({
    required this.queue,
    required this.currentIndex,
    required this.isAnswerVisible,
    this.canUndo = false,
    this.errorMessage,
  });

  final List<Flashcard> queue;
  final int currentIndex;
  final bool isAnswerVisible;
  final bool canUndo;

  /// Transient message shown above the rating buttons when saving the
  /// previous rating failed; the session is kept so it can be retried.
  final String? errorMessage;

  Flashcard get currentCard => queue[currentIndex];
  int get totalCards => queue.length;
  int get reviewedCount => currentIndex;

  ReviewInProgress copyWith({
    List<Flashcard>? queue,
    int? currentIndex,
    bool? isAnswerVisible,
    bool? canUndo,
    String? errorMessage,
  }) {
    return ReviewInProgress(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isAnswerVisible: isAnswerVisible ?? this.isAnswerVisible,
      canUndo: canUndo ?? this.canUndo,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    queue,
    currentIndex,
    isAnswerVisible,
    canUndo,
    errorMessage,
  ];
}

final class ReviewCompleted extends ReviewState {
  const ReviewCompleted({required this.reviewedCount, this.canUndo = false});

  final int reviewedCount;
  final bool canUndo;

  @override
  List<Object?> get props => [reviewedCount, canUndo];
}

final class ReviewFailure extends ReviewState {
  const ReviewFailure({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
