import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/app/speech/speech_input.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_key.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_translator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../app/speech/fake_card_speaker.dart';

class _FakeTranslator implements PhraseTranslator {
  _FakeTranslator(this._status, this.dictionary);

  TranslatorStatus _status;
  final Map<String, PhraseTranslation> dictionary;
  int downloads = 0;
  bool downloadWorks = true;

  @override
  Future<TranslatorStatus> status() async => _status;

  @override
  String? get lastError => null;

  @override
  Future<bool> download() async {
    downloads++;
    if (downloadWorks) _status = TranslatorStatus.ready;
    return downloadWorks;
  }

  /// Looks phrases up the way a person reads them (case and punctuation
  /// aside): the panel sends the normalised text.
  @override
  Future<PhraseTranslation> translate(String portuguese) async {
    for (final entry in dictionary.entries) {
      if (samePhrase(entry.key, portuguese)) return entry.value;
    }
    throw StateError('unknown phrase: $portuguese');
  }
}

class _FakeSpeech implements SpeechInput {
  _FakeSpeech({this.heard, this.failure});

  final String? heard;
  final SpeechFailure? failure;
  int settingsOpened = 0;
  final List<SpeechLanguage> languages = [];

  @override
  Future<bool> listen({
    required void Function(String text) onText,
    required void Function(SpeechFailure? failure) onDone,
    SpeechLanguage language = SpeechLanguage.portuguese,
  }) async {
    languages.add(language);
    if (heard != null) onText(heard!);
    onDone(failure);
    return failure == null;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> openPermissionSettings() async => settingsOpened++;
}

void main() {
  final fixedNow = DateTime(2026, 12, 3, 12);
  const phrase = 'Pode me mandar isso por e-mail?';
  const translation = PhraseTranslation(
    english: 'Can you send me this by email?',
    backToPortuguese: 'Pode me mandar isso por email?',
  );

  Future<void> openNewCard(
    WidgetTester tester, {
    required PhraseTranslator translator,
    SpeechInput speech = const NoopSpeechInput(),
    CardSpeaker speaker = const NoopCardSpeaker(),
    PhraseMemory? memory,
  }) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          seed: [],
          clock: () => fixedNow,
        ),
        clock: () => fixedNow,
        initialTabIndex: 2,
        translator: translator,
        speechInput: speech,
        speaker: speaker,
        phraseMemory: memory,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Novo card'));
    await tester.pumpAndSettle();
  }

  Future<void> typePortuguese(WidgetTester tester, String text) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Em português'),
      text,
    );
    // Enables "Traduzir" (enterText alone does not rebuild).
    await tester.pump();
  }

  String fieldText(WidgetTester tester, String label) => tester
      .widget<TextFormField>(find.widgetWithText(TextFormField, label))
      .controller!
      .text;

  testWidgets('typed Portuguese fills front and back, meaning confirmed', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await openNewCard(
      tester,
      translator: _FakeTranslator(TranslatorStatus.ready, {
        phrase: translation,
      }),
      speaker: speaker,
    );

    await typePortuguese(tester, phrase);
    await tester.tap(find.text('Traduzir para inglês'));
    await tester.pumpAndSettle();

    expect(fieldText(tester, 'Frente (inglês)'), translation.english);
    expect(fieldText(tester, 'Verso (tradução)'), phrase);
    expect(find.text('O sentido bate'), findsOneWidget);
    expect(find.textContaining('não a gramática'), findsOneWidget);
    expect(speaker.spoken, [translation.english]);

    await tester.ensureVisible(find.text('Criar card'));
    await tester.tap(find.text('Criar card'));
    await tester.pumpAndSettle();
    expect(find.text(translation.english), findsOneWidget);
  });

  testWidgets('a grammar slip the round trip misses is pointed out', (
    tester,
  ) async {
    const explain = 'Você poderia me explicar como esse endpoint funciona?';
    await openNewCard(
      tester,
      translator: _FakeTranslator(TranslatorStatus.ready, {
        explain: const PhraseTranslation(
          english: 'Could you explain how does this endpoint work?',
          backToPortuguese: explain,
        ),
      }),
    );
    await typePortuguese(tester, explain);
    await tester.tap(find.text('Traduzir para inglês'));
    await tester.pumpAndSettle();

    // The meaning came back intact, and still the English is off.
    expect(find.text('O sentido bate'), findsOneWidget);
    expect(find.text('Confira a gramática'), findsOneWidget);
    expect(
      find.textContaining('“how does this endpoint work”'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Frente (inglês)'),
      'Could you explain how this endpoint works?',
    );
    await tester.pump();
    expect(find.text('Confira a gramática'), findsNothing);
  });

  testWidgets('a changed meaning asks the user to check', (tester) async {
    await openNewCard(
      tester,
      translator: _FakeTranslator(TranslatorStatus.ready, {
        'estou de boa': const PhraseTranslation(
          english: 'I am of good',
          backToPortuguese: 'Eu sou de bom',
        ),
      }),
    );
    await typePortuguese(tester, 'Tô de boa');
    await tester.tap(find.text('Traduzir para inglês'));
    await tester.pumpAndSettle();

    expect(find.text('Confira se o sentido bate'), findsOneWidget);
  });

  testWidgets('first use downloads the packs after confirmation', (
    tester,
  ) async {
    final translator = _FakeTranslator(TranslatorStatus.needsDownload, {
      phrase: translation,
    });
    await openNewCard(tester, translator: translator);
    await typePortuguese(tester, phrase);
    await tester.tap(find.text('Traduzir para inglês'));
    await tester.pumpAndSettle();

    expect(find.text('Baixar tradução offline?'), findsOneWidget);
    await tester.tap(find.text('Baixar'));
    await tester.pumpAndSettle();

    expect(translator.downloads, 1);
    expect(fieldText(tester, 'Frente (inglês)'), translation.english);
  });

  testWidgets('a failed download explains and keeps the form', (tester) async {
    final translator = _FakeTranslator(TranslatorStatus.needsDownload, {})
      ..downloadWorks = false;
    await openNewCard(tester, translator: translator);
    await typePortuguese(tester, phrase);
    await tester.tap(find.text('Traduzir para inglês'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Baixar'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Não consegui baixar'), findsOneWidget);
    expect(fieldText(tester, 'Frente (inglês)'), isEmpty);
  });

  testWidgets('dictation goes straight to the translation', (tester) async {
    final speech = _FakeSpeech(heard: phrase);
    await openNewCard(
      tester,
      translator: _FakeTranslator(TranslatorStatus.ready, {
        phrase: translation,
      }),
      speech: speech,
    );
    await tester.tap(find.byTooltip('Falar em português'));
    await tester.pumpAndSettle();

    expect(fieldText(tester, 'Frente (inglês)'), translation.english);
    expect(speech.languages, [SpeechLanguage.portuguese]);
  });

  testWidgets('microphone denied: explains and opens the app settings', (
    tester,
  ) async {
    final speech = _FakeSpeech(failure: SpeechFailure.permissionDenied);
    await openNewCard(
      tester,
      translator: _FakeTranslator(TranslatorStatus.ready, {}),
      speech: speech,
    );
    await tester.tap(find.byTooltip('Falar em português'));
    await tester.pumpAndSettle();

    expect(find.textContaining('precisa do microfone'), findsOneWidget);
    await tester.tap(find.text('Permitir microfone'));
    expect(speech.settingsOpened, 1);
  });

  group('editing a card', () {
    const literal = PhraseTranslation(
      english: 'I am of good',
      backToPortuguese: 'Eu sou de bom',
    );

    Future<void> openEditCard(
      WidgetTester tester, {
      required PhraseTranslator translator,
      PhraseMemory? memory,
    }) async {
      tester.view.physicalSize = const Size(800, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        FluentCardsApp(
          repository: InMemoryFlashcardRepository(
            seed: [
              Flashcard(
                id: 'c1',
                front: 'I am fine',
                back: 'tô de boa',
                nextReviewAt: fixedNow,
              ),
            ],
            clock: () => fixedNow,
          ),
          clock: () => fixedNow,
          initialTabIndex: 2,
          translator: translator,
          phraseMemory: memory,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Editar card'));
      await tester.pumpAndSettle();
    }

    testWidgets('the panel starts from the card\'s back', (tester) async {
      await openEditCard(
        tester,
        translator: _FakeTranslator(TranslatorStatus.ready, {}),
      );

      expect(find.text('Refazer a partir do português'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Em português'))
            .controller!
            .text,
        'tô de boa',
      );
      // Nothing changed yet: nothing to undo.
      expect(find.text('Voltar ao original'), findsNothing);
    });

    testWidgets('translating again fills the fields and can be undone', (
      tester,
    ) async {
      await openEditCard(
        tester,
        translator: _FakeTranslator(TranslatorStatus.ready, {
          'estou de boa': literal,
        }),
      );
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();

      expect(fieldText(tester, 'Frente (inglês)'), 'I am of good');
      await tester.tap(find.text('Voltar ao original'));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'Frente (inglês)'), 'I am fine');
      expect(fieldText(tester, 'Verso (tradução)'), 'tô de boa');
      expect(find.text('Voltar ao original'), findsNothing);
    });

    testWidgets('a fixed translation is saved and learned', (tester) async {
      final memory = InMemoryPhraseMemory();
      await openEditCard(
        tester,
        translator: _FakeTranslator(TranslatorStatus.ready, {
          'estou de boa': literal,
        }),
        memory: memory,
      );
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Frente (inglês)'),
        "I'm good",
      );
      await tester.ensureVisible(find.text('Salvar alterações'));
      await tester.tap(find.text('Salvar alterações'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Alterações salvas. Guardei'), findsOneWidget);
      expect(find.text("I'm good"), findsOneWidget);
      expect((await memory.all()).single.english, "I'm good");
    });
  });

  group('learning from corrections', () {
    const literal = PhraseTranslation(
      english: 'I am of good',
      backToPortuguese: 'Eu sou de bom',
    );

    Future<void> createCard(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Criar card'));
      await tester.tap(find.text('Criar card'));
      await tester.pumpAndSettle();
    }

    testWidgets('informal Portuguese is shown as understood', (tester) async {
      await openNewCard(
        tester,
        translator: _FakeTranslator(TranslatorStatus.ready, {
          'estou de boa': literal,
        }),
      );
      await typePortuguese(tester, 'tô de boa');
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();

      expect(find.text('Entendi como: “estou de boa”'), findsOneWidget);
      // The back keeps the user's own words.
      expect(fieldText(tester, 'Verso (tradução)'), 'tô de boa');
    });

    testWidgets('a fixed front is learned and comes back next time', (
      tester,
    ) async {
      final memory = InMemoryPhraseMemory();
      final translator = _FakeTranslator(TranslatorStatus.ready, {
        'estou de boa': literal,
      });
      await openNewCard(tester, translator: translator, memory: memory);
      await typePortuguese(tester, 'tô de boa');
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Frente (inglês)'),
        "I'm good",
      );
      await createCard(tester);
      expect(find.textContaining('Guardei sua correção'), findsOneWidget);
      expect((await memory.all()).single.english, "I'm good");

      // Next card with the same phrase: the user's version, first.
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Novo card'));
      await tester.pumpAndSettle();
      await typePortuguese(tester, 'Tô de boa!');
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();

      expect(fieldText(tester, 'Frente (inglês)'), "I'm good");
      expect(find.text('Sua versão salva'), findsOneWidget);

      // The machine version is one tap away, and so is going back.
      await tester.tap(find.text('Ver tradução automática'));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'Frente (inglês)'), 'I am of good');
      await tester.tap(find.text("Usar minha versão: I'm good"));
      await tester.pumpAndSettle();
      expect(fieldText(tester, 'Frente (inglês)'), "I'm good");
    });

    testWidgets('keeping the translation as it is learns nothing', (
      tester,
    ) async {
      final memory = InMemoryPhraseMemory();
      await openNewCard(
        tester,
        translator: _FakeTranslator(TranslatorStatus.ready, {
          phrase: translation,
        }),
        memory: memory,
      );
      await typePortuguese(tester, phrase);
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();
      await createCard(tester);

      expect(find.text('Card adicionado à biblioteca.'), findsOneWidget);
      expect(await memory.all(), isEmpty);
    });

    testWidgets('a saved version needs no translation download', (
      tester,
    ) async {
      final translator = _FakeTranslator(TranslatorStatus.needsDownload, {});
      await openNewCard(
        tester,
        translator: translator,
        memory: InMemoryPhraseMemory([
          PhraseCorrection.create(
            portuguese: 'tô de boa',
            english: "I'm good",
            updatedAt: fixedNow,
          ),
        ]),
      );
      await typePortuguese(tester, 'estou de boa');
      await tester.tap(find.text('Traduzir para inglês'));
      await tester.pumpAndSettle();

      expect(find.text('Baixar tradução offline?'), findsNothing);
      expect(translator.downloads, 0);
      expect(fieldText(tester, 'Frente (inglês)'), "I'm good");
    });
  });
}
