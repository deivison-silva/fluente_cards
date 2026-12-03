import 'package:fluent_cards/features/phrase_assist/domain/phrase_assistant.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_key.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_translator.dart';
import 'package:flutter_test/flutter_test.dart';

/// Translates from a fixed table and records what it was asked.
class _TableTranslator implements PhraseTranslator {
  _TableTranslator(this.table);

  final Map<String, PhraseTranslation> table;
  final List<String> asked = [];

  @override
  Future<TranslatorStatus> status() async => TranslatorStatus.ready;

  @override
  String? get lastError => null;

  @override
  Future<bool> download() async => true;

  @override
  Future<PhraseTranslation> translate(String portuguese) async {
    asked.add(portuguese);
    return table[portuguese] ?? (throw StateError('not in table'));
  }
}

void main() {
  final t0 = DateTime(2026, 12, 3, 10);
  final t1 = DateTime(2026, 12, 3, 11);

  late _TableTranslator translator;
  late InMemoryPhraseMemory memory;
  late DateTime now;
  late PhraseAssistant assistant;

  setUp(() {
    translator = _TableTranslator({
      'estou de boa': const PhraseTranslation(
        english: 'I am of good',
        backToPortuguese: 'eu sou de bom',
      ),
      'hoje estou de boa': const PhraseTranslation(
        english: 'today I am of good',
        backToPortuguese: 'hoje eu sou de bom',
      ),
      'você pode me ajudar?': const PhraseTranslation(
        english: 'Can you help me?',
        backToPortuguese: 'Você pode me ajudar?',
      ),
    });
    memory = InMemoryPhraseMemory();
    now = t0;
    assistant = PhraseAssistant(
      translator: translator,
      memory: memory,
      clock: () => now,
    );
  });

  group('translate', () {
    test('sends the standard form, keeps what the user said', () async {
      final s = await assistant.translate('tô de boa');
      expect(translator.asked, ['estou de boa']);
      expect(s.portuguese, 'tô de boa');
      expect(s.normalized.text, 'estou de boa');
      expect(s.origin, SuggestionOrigin.machine);
      expect(s.english, 'I am of good');
    });

    test(
      'meaning is confirmed when the round trip comes back the same',
      () async {
        final ok = await assistant.translate('vc pode me ajudar?');
        expect(ok.meaningConfirmed, isTrue);

        final literal = await assistant.translate('tô de boa');
        expect(literal.meaningConfirmed, isFalse);
      },
    );
  });

  group('learn', () {
    test('keeping the suggestion teaches nothing', () async {
      final s = await assistant.translate('tô de boa');
      expect(
        await assistant.learn(s, finalEnglish: '  i am OF good.  '),
        LearnOutcome.none,
      );
      expect(await memory.all(), isEmpty);
    });

    test('a corrected front is saved, then recalled first', () async {
      final s = await assistant.translate('tô de boa');
      expect(
        await assistant.learn(s, finalEnglish: "I'm good"),
        LearnOutcome.learned,
      );

      final saved = (await memory.all()).single;
      expect(saved.portuguese, 'tô de boa');
      expect(saved.english, "I'm good");
      expect(saved.machineEnglish, 'I am of good');
      expect(saved.updatedAt, t0);

      // Any spelling of the same phrase finds it, without the translator.
      translator.asked.clear();
      final recalled = await assistant.recall('Estou de boa!');
      expect(recalled?.origin, SuggestionOrigin.memory);
      expect(recalled?.english, "I'm good");
      expect(translator.asked, isEmpty);
    });

    test('changing a recalled version updates it', () async {
      await assistant.learn(
        await assistant.translate('tô de boa'),
        finalEnglish: "I'm good",
      );
      now = t1;
      final recalled = (await assistant.recall('tô de boa'))!;
      expect(
        await assistant.learn(recalled, finalEnglish: "I'm chill"),
        LearnOutcome.updated,
      );

      final saved = (await memory.all()).single;
      expect(saved.english, "I'm chill");
      expect(saved.machineEnglish, 'I am of good');
      expect(saved.updatedAt, t1);
    });

    test('going back to the saved version after viewing the machine one '
        'changes nothing', () async {
      await assistant.learn(
        await assistant.translate('tô de boa'),
        finalEnglish: "I'm good",
      );
      final machine = await assistant.translate('tô de boa');
      expect(machine.saved?.english, "I'm good");
      expect(
        await assistant.learn(machine, finalEnglish: "I'm good"),
        LearnOutcome.none,
      );
    });

    test('a blank front teaches nothing', () async {
      final s = await assistant.translate('tô de boa');
      expect(await assistant.learn(s, finalEnglish: '  '), LearnOutcome.none);
    });
  });

  group('related corrections', () {
    test('expressions inside the phrase show up as hints', () async {
      await assistant.learn(
        await assistant.translate('tô de boa'),
        finalEnglish: "I'm good",
      );
      final s = await assistant.translate('hoje tô de boa');
      expect(s.related.map((c) => c.english), ["I'm good"]);
      expect(s.origin, SuggestionOrigin.machine);
    });

    test('the phrase itself and single words are not hints', () async {
      await memory.save(
        PhraseCorrection.create(
          portuguese: 'hoje',
          english: 'today',
          updatedAt: t0,
        ),
      );
      final s = await assistant.translate('hoje estou de boa');
      expect(s.related, isEmpty);
    });
  });

  group('corrections screen', () {
    test('edit, forget and restore', () async {
      await assistant.learn(
        await assistant.translate('tô de boa'),
        finalEnglish: "I'm good",
      );
      final saved = (await memory.all()).single;

      now = t1;
      final edited = await assistant.edit(saved, ' I am fine ');
      expect(edited.english, 'I am fine');
      expect(edited.updatedAt, t1);
      expect(await assistant.edit(edited, '   '), edited);

      await assistant.forget(edited);
      expect(await assistant.recall('tô de boa'), isNull);
      await assistant.restore(edited);
      expect((await assistant.recall('tô de boa'))?.english, 'I am fine');
    });
  });

  group('phraseKey', () {
    test('ignores case, accents, hyphens, apostrophes and punctuation', () {
      expect(phraseKey('  Você,  PODE me-ajudar?! '), 'voce pode meajudar');
      expect(samePhrase('e-mail', 'email'), isTrue);
      expect(samePhrase("I'm good.", 'im good'), isTrue);
      expect(samePhrase('estou bem', 'estou de boa'), isFalse);
    });

    test('keyContains matches whole words only', () {
      expect(keyContains('hoje estou de boa', 'estou de boa'), isTrue);
      expect(keyContains('praia', 'pra'), isFalse);
      expect(keyContains('qualquer', ''), isFalse);
    });

    test('a correction key is the standard form', () {
      expect(
        PhraseCorrection.keyFor('Tô de boa!'),
        PhraseCorrection.keyFor('estou de boa'),
      );
    });
  });

  group('merge', () {
    test(
      'the most recent version wins and re-importing changes nothing',
      () async {
        final old = PhraseCorrection.create(
          portuguese: 'tô de boa',
          english: 'old',
          updatedAt: t0,
        );
        final newer = PhraseCorrection.create(
          portuguese: 'tô de boa',
          english: 'new',
          updatedAt: t1,
        );
        expect(await memory.merge([newer]), 1);
        expect(await memory.merge([old]), 0);
        expect(await memory.merge([newer]), 0);
        expect((await memory.all()).single.english, 'new');
      },
    );
  });
}
