import 'package:bloc_test/bloc_test.dart';
import 'package:fluent_cards/features/cards/data/card_id_generator.dart';
import 'package:fluent_cards/features/cards/data/deck_json_codec.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/repositories/flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_cubit.dart';
import 'package:fluent_cards/features/cards/presentation/cubit/cards_library_state.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:flutter_test/flutter_test.dart';

class _FailingLoadRepository implements FlashcardRepository {
  @override
  Future<void> deleteCard(String id) async => throw Exception('db error');

  @override
  Future<List<Flashcard>> getAllCards() async => throw Exception('db error');

  @override
  Future<List<Flashcard>> getDueCards({DateTime? reference}) async =>
      throw Exception('db error');

  @override
  Future<void> saveCard(Flashcard card) async => throw Exception('db error');

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async => throw Exception('db error');

  @override
  Future<int> recordReview({
    required String cardId,
    required ReviewRating rating,
    DateTime? reviewedAt,
  }) async => throw Exception('db error');

  @override
  Future<void> deleteReview(int reviewId) async => throw Exception('db error');

  @override
  Future<List<DateTime>> getReviewTimestamps() async =>
      throw Exception('db error');

  @override
  Future<List<ReviewLog>> getReviewLogs() async => throw Exception('db error');
}

/// Fails bulk writes so imports can be checked for all-or-nothing behavior.
class _FailingBulkSaveRepository extends InMemoryFlashcardRepository {
  _FailingBulkSaveRepository({super.clock}) : super(seed: []);

  int singleSaves = 0;

  @override
  Future<void> saveCard(Flashcard card) {
    singleSaves++;
    return super.saveCard(card);
  }

  @override
  Future<int> importDeck({
    required List<Flashcard> cards,
    List<ReviewLog> reviews = const [],
  }) async => throw Exception('db error');
}

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  Flashcard makeCard({
    required String id,
    String? front,
    String? back,
    String? tag,
    int repetitions = 0,
    int intervalDays = 0,
    double easeFactor = 2.5,
    int lapses = 0,
    DateTime? nextReviewAt,
  }) {
    return Flashcard(
      id: id,
      front: front ?? 'front $id',
      back: back ?? 'back $id',
      tag: tag,
      repetitions: repetitions,
      intervalDays: intervalDays,
      easeFactor: easeFactor,
      lapses: lapses,
      nextReviewAt: nextReviewAt ?? fixedNow,
    );
  }

  group('CardsLibraryCubit', () {
    blocTest<CardsLibraryCubit, CardsLibraryState>(
      'emits [CardsLibraryLoading, CardsLibraryFailure] when repository throws',
      build: () => CardsLibraryCubit(repository: _FailingLoadRepository()),
      act: (cubit) => cubit.loadCards(),
      expect: () => [
        const CardsLibraryLoading(),
        const CardsLibraryFailure(
          message: 'Não foi possível carregar a biblioteca de cards.',
        ),
      ],
    );

    test('loads cards and filters by search query and tag', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [
          makeCard(
            id: '1',
            front: 'Follow through',
            back: 'Levar até o fim',
            tag: 'Trabalho',
          ),
          makeCard(
            id: '2',
            front: 'Run into a crash',
            back: 'Encontrar um crash',
            tag: 'Tech',
          ),
        ],
        clock: () => fixedNow,
      );
      final cubit = CardsLibraryCubit(
        repository: repository,
        clock: () => fixedNow,
      );
      addTearDown(cubit.close);

      await cubit.loadCards();
      var state = cubit.state as CardsLibraryLoaded;
      expect(state.availableTags, ['Tech', 'Trabalho']);
      expect(state.filteredCards, hasLength(2));

      cubit.selectTag('Tech');
      state = cubit.state as CardsLibraryLoaded;
      expect(state.filteredCards.map((c) => c.id), ['2']);

      cubit.selectTag(null);
      cubit.setSearchQuery('fim');
      state = cubit.state as CardsLibraryLoaded;
      expect(state.filteredCards.map((c) => c.id), ['1']);
    });

    test(
      'creates, updates (preserving SM-2 and clearing tag), and deletes',
      () async {
        final repository = InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        );
        final cubit = CardsLibraryCubit(
          repository: repository,
          clock: () => fixedNow,
          idGenerator: () => 'generated-1',
        );
        addTearDown(cubit.close);

        await cubit.loadCards();
        final created = await cubit.createCard(
          front: '  Touch base  ',
          back: '  Alinhar rapidamente  ',
          tag: '  Reunião  ',
        );
        expect(created, isTrue);

        final loadedAfterCreate = cubit.state as CardsLibraryLoaded;
        expect(loadedAfterCreate.allCards, hasLength(1));
        final saved = loadedAfterCreate.allCards.single;
        expect(saved.id, 'generated-1');
        expect(saved.front, 'Touch base');
        expect(saved.back, 'Alinhar rapidamente');
        expect(saved.tag, 'Reunião');

        // Simulate a card that already has SM-2 history and update it, clearing tag.
        final reviewed = saved.copyWith(
          repetitions: 3,
          intervalDays: 15,
          easeFactor: 2.65,
          lapses: 1,
          nextReviewAt: fixedNow.add(const Duration(days: 15)),
        );
        await repository.saveCard(reviewed);
        await cubit.loadCards();
        cubit.selectTag('Reunião');

        final updated = await cubit.updateCard(
          reviewed,
          front: 'Touch base tomorrow',
          back: 'Alinhar amanhã',
          tag: '   ',
        );
        expect(updated, isTrue);

        final loadedAfterUpdate = cubit.state as CardsLibraryLoaded;
        final edited = loadedAfterUpdate.allCards.single;
        expect(edited.front, 'Touch base tomorrow');
        expect(edited.back, 'Alinhar amanhã');
        expect(edited.tag, isNull);
        expect(edited.repetitions, 3);
        expect(edited.intervalDays, 15);
        expect(edited.easeFactor, 2.65);
        expect(edited.lapses, 1);
        expect(edited.nextReviewAt, fixedNow.add(const Duration(days: 15)));
        // Selected tag was cleared because no card uses 'Reunião' anymore.
        expect(loadedAfterUpdate.selectedTag, isNull);

        final deleted = await cubit.deleteCard(edited.id);
        expect(deleted, isTrue);
        expect((cubit.state as CardsLibraryLoaded).allCards, isEmpty);
      },
    );

    test('exports and imports deck JSON preserving SM-2 state and rejecting invalid JSON', () async {
      final sourceRepo = InMemoryFlashcardRepository(
        seed: [
          makeCard(
            id: 'card-1',
            front: 'Circle back',
            back: 'Retomar depois',
            tag: 'Reunião',
            repetitions: 2,
            intervalDays: 6,
            easeFactor: 2.6,
            lapses: 0,
          ),
        ],
        clock: () => fixedNow,
      );
      final sourceCubit = CardsLibraryCubit(
        repository: sourceRepo,
        clock: () => fixedNow,
      );
      addTearDown(sourceCubit.close);

      final exportedJson = await sourceCubit.exportDeckJson();
      expect(exportedJson, isNotNull);

      final targetRepo = InMemoryFlashcardRepository(
        seed: [],
        clock: () => fixedNow,
      );
      final targetCubit = CardsLibraryCubit(
        repository: targetRepo,
        clock: () => fixedNow,
      );
      addTearDown(targetCubit.close);

      await targetCubit.loadCards();
      final importedCount = await targetCubit.importDeckJson(exportedJson!);
      expect(importedCount?.cards, 1);

      final loaded = targetCubit.state as CardsLibraryLoaded;
      expect(loaded.allCards.single.front, 'Circle back');
      expect(loaded.allCards.single.repetitions, 2);
      expect(loaded.allCards.single.intervalDays, 6);

      final failedImport = await targetCubit.importDeckJson('{invalid json');
      expect(failedImport, isNull);
      expect((targetCubit.state as CardsLibraryLoaded).errorMessage, isNotNull);
    });

    test('re-importing a pack without scheduling data preserves existing SM-2 progress', () async {
      final futureReview = fixedNow.add(const Duration(days: 12));
      final repository = InMemoryFlashcardRepository(
        seed: [
          makeCard(
            id: 'pack1-01',
            front: 'Old front',
            back: 'Old back',
            tag: 'Reunião',
            repetitions: 4,
            intervalDays: 12,
            easeFactor: 2.7,
            lapses: 1,
            nextReviewAt: futureReview,
          ),
        ],
        clock: () => fixedNow,
      );
      final cubit = CardsLibraryCubit(
        repository: repository,
        clock: () => fixedNow,
      );
      addTearDown(cubit.close);

      await cubit.loadCards();
      final imported = await cubit.importDeckJson('''
{
  "version": 1,
  "cards": [
    {
      "id": "pack1-01",
      "front": "Could you repeat that, please?",
      "back": "Você poderia repetir isso, por favor?",
      "tag": "Reunião"
    }
  ]
}
''');
      expect(imported?.cards, 1);

      final saved = (cubit.state as CardsLibraryLoaded).allCards.single;
      expect(saved.front, 'Could you repeat that, please?');
      expect(saved.repetitions, 4);
      expect(saved.intervalDays, 12);
      expect(saved.easeFactor, 2.7);
      expect(saved.lapses, 1);
      expect(saved.nextReviewAt, futureReview);
    });

    test('generateCardId produces unique RFC 4122 UUID v4 strings', () {
      final uuidV4Pattern = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      final ids = {for (var i = 0; i < 50; i++) generateCardId()};

      expect(ids, hasLength(50));
      for (final id in ids) {
        expect(uuidV4Pattern.hasMatch(id), isTrue);
      }
    });

    test('export writes UTC dates that import back to the same instant', () {
      final local = DateTime(2026, 11, 24, 12, 30);
      final json = DeckJsonCodec.encode([
        Flashcard(id: '1', front: 'a', back: 'b', nextReviewAt: local),
      ]);

      expect(json, contains(local.toUtc().toIso8601String()));
      expect(DeckJsonCodec.decode(json).single.nextReviewAt, local);
    });

    test('import counts repeated ids only once', () async {
      final repository = InMemoryFlashcardRepository(
        seed: [],
        clock: () => fixedNow,
      );
      final cubit = CardsLibraryCubit(
        repository: repository,
        clock: () => fixedNow,
      );
      addTearDown(cubit.close);
      await cubit.loadCards();

      final count = await cubit.importDeckJson('''
        {"cards": [
          {"id": "x", "front": "one", "back": "um"},
          {"id": "x", "front": "one (fixed)", "back": "um"}
        ]}
      ''');

      expect(count?.cards, 1);
      expect((await repository.getAllCards()).single.front, 'one (fixed)');
    });

    test('a failed import leaves the deck untouched', () async {
      final repository = _FailingBulkSaveRepository(clock: () => fixedNow);
      final cubit = CardsLibraryCubit(
        repository: repository,
        clock: () => fixedNow,
      );
      addTearDown(cubit.close);
      await cubit.loadCards();

      final count = await cubit.importDeckJson('''
        {"cards": [
          {"id": "a", "front": "one", "back": "um"},
          {"id": "b", "front": "two", "back": "dois"}
        ]}
      ''');

      expect(count, isNull);
      expect(repository.singleSaves, 0);
      expect(await repository.getAllCards(), isEmpty);
      expect(
        cubit.state,
        isA<CardsLibraryLoaded>().having(
          (s) => s.errorMessage,
          'errorMessage',
          'Erro ao importar o deck.',
        ),
      );
    });

    test(
      'export and import carry the review history (streak survives)',
      () async {
        final source = InMemoryFlashcardRepository(
          seed: [
            Flashcard(
              id: 'c1',
              front: 'Keep me posted',
              back: 'Me mantenha informado',
              nextReviewAt: fixedNow,
            ),
          ],
          clock: () => fixedNow,
        );
        await source.recordReview(
          cardId: 'c1',
          rating: ReviewRating.good,
          reviewedAt: fixedNow.subtract(const Duration(days: 1)),
        );
        await source.recordReview(
          cardId: 'c1',
          rating: ReviewRating.again,
          reviewedAt: fixedNow,
        );
        final sourceCubit = CardsLibraryCubit(
          repository: source,
          clock: () => fixedNow,
        );
        addTearDown(sourceCubit.close);
        final backup = await sourceCubit.exportDeckJson();

        final target = InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        );
        final targetCubit = CardsLibraryCubit(
          repository: target,
          clock: () => fixedNow,
        );
        addTearDown(targetCubit.close);
        await targetCubit.loadCards();

        final first = await targetCubit.importDeckJson(backup!);
        final again = await targetCubit.importDeckJson(backup);

        expect(first, (cards: 1, reviews: 2, corrections: 0));
        expect(again, (cards: 1, reviews: 0, corrections: 0));
        expect(await target.getReviewLogs(), await source.getReviewLogs());
      },
    );
  });

  test('backup carries the translation corrections across devices', () async {
    final fixedNow = DateTime(2026, 12, 3, 12);
    final sourceMemory = InMemoryPhraseMemory([
      PhraseCorrection.create(
        portuguese: 'tô de boa',
        english: "I'm good",
        updatedAt: DateTime(2026, 12, 3, 10),
      ),
    ]);
    final source = CardsLibraryCubit(
      repository: InMemoryFlashcardRepository(seed: [], clock: () => fixedNow),
      phraseMemory: sourceMemory,
      clock: () => fixedNow,
    );
    addTearDown(source.close);
    final json = (await source.exportDeckJson())!;

    final targetMemory = InMemoryPhraseMemory();
    final target = CardsLibraryCubit(
      repository: InMemoryFlashcardRepository(seed: [], clock: () => fixedNow),
      phraseMemory: targetMemory,
      clock: () => fixedNow,
    );
    addTearDown(target.close);
    await target.loadCards();

    expect((await target.importDeckJson(json))?.corrections, 1);
    expect((await targetMemory.all()).single.english, "I'm good");
    // Importing the same backup again changes nothing.
    expect((await target.importDeckJson(json))?.corrections, 0);
  });
}
