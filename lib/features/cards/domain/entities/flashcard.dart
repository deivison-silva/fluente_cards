import 'package:equatable/equatable.dart';

class Flashcard extends Equatable {
  const Flashcard({
    required this.id,
    required this.front,
    required this.back,
    required this.nextReviewAt,
    this.tag,
    this.repetitions = 0,
    this.intervalDays = 0,
    this.easeFactor = 2.5,
    this.lapses = 0,
  });

  final String id;
  final String front;
  final String back;
  final String? tag;
  final int repetitions;
  final int intervalDays;
  final double easeFactor;

  /// Number of consecutive intraday "again" answers in the current cycle.
  /// Drives the learning steps (10 minutes, then 1 hour) before the card
  /// is rescheduled into daily intervals.
  final int lapses;
  final DateTime nextReviewAt;

  bool isDueAt(DateTime reference) => !nextReviewAt.isAfter(reference);

  Flashcard copyWith({
    String? id,
    String? front,
    String? back,
    String? tag,
    int? repetitions,
    int? intervalDays,
    double? easeFactor,
    int? lapses,
    DateTime? nextReviewAt,
  }) {
    return Flashcard(
      id: id ?? this.id,
      front: front ?? this.front,
      back: back ?? this.back,
      tag: tag ?? this.tag,
      repetitions: repetitions ?? this.repetitions,
      intervalDays: intervalDays ?? this.intervalDays,
      easeFactor: easeFactor ?? this.easeFactor,
      lapses: lapses ?? this.lapses,
      nextReviewAt: nextReviewAt ?? this.nextReviewAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    front,
    back,
    tag,
    repetitions,
    intervalDays,
    easeFactor,
    lapses,
    nextReviewAt,
  ];
}
