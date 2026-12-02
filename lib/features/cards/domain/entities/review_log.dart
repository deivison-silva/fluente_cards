import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';

/// A completed review, kept for the streak, the daily count and backups.
class ReviewLog extends Equatable {
  const ReviewLog({
    required this.cardId,
    required this.rating,
    required this.reviewedAt,
  });

  final String cardId;
  final ReviewRating rating;
  final DateTime reviewedAt;

  @override
  List<Object?> get props => [cardId, rating, reviewedAt];
}
