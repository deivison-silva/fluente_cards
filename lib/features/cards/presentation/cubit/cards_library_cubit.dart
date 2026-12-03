import 'dart:developer';

import 'package:fluent_cards/features/cards/data/card_id_generator.dart';
import 'package:fluent_cards/features/cards/data/deck_json_codec.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_state.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CardsLibraryCubit extends Cubit<CardsLibraryState> {
  CardsLibraryCubit({
    required this._repository,
    this._phraseMemory,
    DateTime Function()? clock,
    String Function()? idGenerator,
  }) : _clock = clock ?? DateTime.now,
       _idGenerator = idGenerator ?? generateCardId,
       super(const CardsLibraryLoading());

  final FlashcardRepository _repository;

  /// The user's translation corrections, which travel in the backup too.
  final PhraseMemory? _phraseMemory;
  final DateTime Function() _clock;
  final String Function() _idGenerator;

  Future<void> loadCards() async {
    final previous = state;
    if (previous is! CardsLibraryLoaded) {
      emit(const CardsLibraryLoading());
    }

    try {
      final cards = await _repository.getAllCards();
      final sortedCards = List<Flashcard>.from(cards)
        ..sort((a, b) => a.nextReviewAt.compareTo(b.nextReviewAt));

      if (previous is CardsLibraryLoaded) {
        final keepTag =
            previous.selectedTag != null &&
            sortedCards.any((c) => c.tag == previous.selectedTag);
        emit(
          previous.copyWith(
            allCards: List<Flashcard>.unmodifiable(sortedCards),
            clearSelectedTag: !keepTag,
          ),
        );
      } else {
        emit(
          CardsLibraryLoaded(
            allCards: List<Flashcard>.unmodifiable(sortedCards),
          ),
        );
      }
    } catch (error) {
      log('FluentCards: failed to load library cards', error: error);
      emit(
        const CardsLibraryFailure(
          message: 'Não foi possível carregar a biblioteca de cards.',
        ),
      );
    }
  }

  void setSearchQuery(String query) {
    final current = state;
    if (current is! CardsLibraryLoaded) return;
    emit(current.copyWith(searchQuery: query));
  }

  void selectTag(String? tag) {
    final current = state;
    if (current is! CardsLibraryLoaded) return;
    if (tag == null || tag == current.selectedTag) {
      emit(current.copyWith(clearSelectedTag: true));
      return;
    }
    emit(current.copyWith(selectedTag: tag));
  }

  Future<bool> createCard({
    required String front,
    required String back,
    String? tag,
  }) async {
    final normalizedTag = _normalizeTag(tag);
    final newCard = Flashcard(
      id: _idGenerator(),
      front: front.trim(),
      back: back.trim(),
      tag: normalizedTag,
      nextReviewAt: _clock(),
    );

    try {
      await _repository.saveCard(newCard);
      await loadCards();
      return true;
    } catch (error) {
      log('FluentCards: failed to create card', error: error);
      _emitInlineError('Erro ao salvar o card. Tente novamente.');
      return false;
    }
  }

  Future<bool> updateCard(
    Flashcard existing, {
    required String front,
    required String back,
    String? tag,
  }) async {
    final updatedCard = Flashcard(
      id: existing.id,
      front: front.trim(),
      back: back.trim(),
      tag: _normalizeTag(tag),
      repetitions: existing.repetitions,
      intervalDays: existing.intervalDays,
      easeFactor: existing.easeFactor,
      lapses: existing.lapses,
      nextReviewAt: existing.nextReviewAt,
    );

    try {
      await _repository.saveCard(updatedCard);
      await loadCards();
      return true;
    } catch (error) {
      log('FluentCards: failed to update card', error: error);
      _emitInlineError('Erro ao atualizar o card. Tente novamente.');
      return false;
    }
  }

  Future<bool> deleteCard(String id) async {
    try {
      await _repository.deleteCard(id);
      await loadCards();
      return true;
    } catch (error) {
      log('FluentCards: failed to delete card', error: error);
      _emitInlineError('Erro ao excluir o card. Tente novamente.');
      return false;
    }
  }

  Future<bool> restoreCard(Flashcard card) async {
    try {
      await _repository.saveCard(card);
      await loadCards();
      return true;
    } catch (error) {
      log('FluentCards: failed to restore card', error: error);
      _emitInlineError('Erro ao restaurar o card.');
      return false;
    }
  }

  /// Backup of the whole deck, including the review history (streak) and
  /// the user's translation corrections.
  Future<String?> exportDeckJson() async {
    try {
      final cards = await _repository.getAllCards();
      final reviews = await _repository.getReviewLogs();
      final corrections = await _phraseMemory?.all() ?? const [];
      return DeckJsonCodec.encode(
        cards,
        reviews: reviews,
        corrections: corrections,
        exportedAt: _clock(),
      );
    } catch (error) {
      log('FluentCards: failed to export deck', error: error);
      _emitInlineError('Erro ao exportar o deck.');
      return null;
    }
  }

  /// Imports a deck backup. Returns how many distinct cards were imported,
  /// how many reviews were added to the history and how many translation
  /// corrections were added or updated, or `null` on failure.
  Future<({int cards, int reviews, int corrections})?> importDeckJson(
    String rawJson,
  ) async {
    try {
      final backup = DeckJsonCodec.decodeBackup(
        rawJson,
        fallbackNow: _clock(),
        idGenerator: _idGenerator,
      );
      final entries = backup.entries;
      final existingCards = await _repository.getAllCards();
      final existingById = {for (final c in existingCards) c.id: c};

      final cardsToSave = <Flashcard>[];
      for (final entry in entries) {
        final existing = existingById[entry.card.id];
        cardsToSave.add(
          (existing != null && !entry.hasSchedulingData)
              ? Flashcard(
                  id: existing.id,
                  front: entry.card.front,
                  back: entry.card.back,
                  tag: entry.card.tag,
                  repetitions: existing.repetitions,
                  intervalDays: existing.intervalDays,
                  easeFactor: existing.easeFactor,
                  lapses: existing.lapses,
                  nextReviewAt: existing.nextReviewAt,
                )
              : entry.card,
        );
      }
      // All-or-nothing: a failure must not leave a half-imported deck.
      final addedReviews = await _repository.importDeck(
        cards: cardsToSave,
        reviews: backup.reviews,
      );
      final mergedCorrections = await _mergeCorrections(backup.corrections);
      await loadCards();
      // Entries repeating an id overwrite each other, so count distinct ids.
      return (
        cards: entries.map((entry) => entry.card.id).toSet().length,
        reviews: addedReviews,
        corrections: mergedCorrections,
      );
    } on FormatException catch (error) {
      _emitInlineError(error.message);
      return null;
    } catch (error) {
      log('FluentCards: failed to import deck', error: error);
      _emitInlineError('Erro ao importar o deck.');
      return null;
    }
  }

  /// Corrections are merged after the cards, which are already safe:
  /// merging is idempotent, so importing the backup again finishes the job
  /// if this step fails.
  Future<int> _mergeCorrections(List<PhraseCorrection> corrections) async {
    final memory = _phraseMemory;
    if (memory == null || corrections.isEmpty) return 0;
    try {
      return await memory.merge(corrections);
    } catch (error) {
      log('FluentCards: failed to import corrections', error: error);
      _emitInlineError(
        'Cards importados, mas as correções de tradução falharam. '
        'Importe o backup de novo.',
      );
      return 0;
    }
  }

  String? _normalizeTag(String? tag) {
    final trimmed = tag?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    return trimmed;
  }

  void _emitInlineError(String message) {
    final current = state;
    if (current is CardsLibraryLoaded) {
      emit(current.copyWith(errorMessage: message));
    }
  }
}
