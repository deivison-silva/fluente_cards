import 'package:equatable/equatable.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';

sealed class CardsLibraryState extends Equatable {
  const CardsLibraryState();

  @override
  List<Object?> get props => [];
}

final class CardsLibraryLoading extends CardsLibraryState {
  const CardsLibraryLoading();
}

final class CardsLibraryLoaded extends CardsLibraryState {
  const CardsLibraryLoaded({
    required this.allCards,
    this.searchQuery = '',
    this.selectedTag,
    this.errorMessage,
  });

  final List<Flashcard> allCards;
  final String searchQuery;
  final String? selectedTag;
  final String? errorMessage;

  List<String> get availableTags {
    final tags =
        allCards
            .map((card) => card.tag?.trim())
            .whereType<String>()
            .where((tag) => tag.isNotEmpty)
            .toSet()
            .toList()
          ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
    return List<String>.unmodifiable(tags);
  }

  List<Flashcard> get filteredCards {
    final normalizedQuery = searchQuery.trim().toLowerCase();
    return allCards
        .where((card) {
          if (selectedTag != null && card.tag != selectedTag) {
            return false;
          }
          if (normalizedQuery.isEmpty) {
            return true;
          }
          return card.front.toLowerCase().contains(normalizedQuery) ||
              card.back.toLowerCase().contains(normalizedQuery) ||
              (card.tag?.toLowerCase().contains(normalizedQuery) ?? false);
        })
        .toList(growable: false);
  }

  CardsLibraryLoaded copyWith({
    List<Flashcard>? allCards,
    String? searchQuery,
    String? selectedTag,
    bool clearSelectedTag = false,
    String? errorMessage,
  }) {
    return CardsLibraryLoaded(
      allCards: allCards ?? this.allCards,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedTag: clearSelectedTag ? null : (selectedTag ?? this.selectedTag),
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [allCards, searchQuery, selectedTag, errorMessage];
}

final class CardsLibraryFailure extends CardsLibraryState {
  const CardsLibraryFailure({required this.message});

  final String message;

  @override
  List<Object?> get props => [message];
}
