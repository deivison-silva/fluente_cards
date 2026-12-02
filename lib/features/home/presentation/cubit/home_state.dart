import 'package:equatable/equatable.dart';

sealed class HomeState extends Equatable {
  const HomeState();

  @override
  List<Object?> get props => [];
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

final class HomeLoaded extends HomeState {
  const HomeLoaded({
    required this.dueCount,
    required this.totalCount,
    required this.upToDateCount,
    required this.dueByTag,
    this.reviewedTodayCount = 0,
    this.currentStreakDays = 0,
    this.nextScheduledReviewAt,
  });

  final int dueCount;
  final int totalCount;
  final int upToDateCount;
  final Map<String, int> dueByTag;
  final int reviewedTodayCount;
  final int currentStreakDays;
  final DateTime? nextScheduledReviewAt;

  @override
  List<Object?> get props => [
    dueCount,
    totalCount,
    upToDateCount,
    dueByTag,
    reviewedTodayCount,
    currentStreakDays,
    nextScheduledReviewAt,
  ];
}

final class HomeFailure extends HomeState {
  const HomeFailure({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
