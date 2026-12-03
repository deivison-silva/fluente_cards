import 'package:drift/native.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/cards/data/drift/drift_flashcard_repository.dart';
import 'package:fluent_cards/features/phrase_assist/data/drift_phrase_memory.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // SQLite keeps whole seconds: test times have none below that.
  final t0 = DateTime(2026, 12, 3, 10);
  final t1 = DateTime(2026, 12, 3, 11);

  PhraseCorrection correction(
    String portuguese,
    String english,
    DateTime at, {
    String? machine,
  }) => PhraseCorrection.create(
    portuguese: portuguese,
    english: english,
    machineEnglish: machine,
    updatedAt: at,
  );

  group('DriftPhraseMemory', () {
    late AppDatabase db;
    late DriftPhraseMemory memory;

    setUp(() {
      db = createInMemoryAppDatabase();
      memory = DriftPhraseMemory(db);
    });
    tearDown(() => db.close());

    test('save, find and replace by key', () async {
      final first = correction('tô de boa', "I'm good", t0, machine: 'x');
      await memory.save(first);
      expect(await memory.find(first.key), first);

      final replaced = first.copyWith(english: "I'm chill", updatedAt: t1);
      await memory.save(replaced);
      expect(await memory.find(first.key), replaced);
      expect(await memory.all(), [replaced]);
    });

    test('all is most recent first; delete removes one', () async {
      final a = correction('pode crer', 'you bet', t0);
      final b = correction('tô de boa', "I'm good", t1);
      await memory.save(a);
      await memory.save(b);
      expect(await memory.all(), [b, a]);

      await memory.delete(b.key);
      expect(await memory.all(), [a]);
      expect(await memory.find(b.key), isNull);
    });

    test('merge keeps the newest per key and is idempotent', () async {
      await memory.save(correction('tô de boa', 'local', t1));
      final changed = await memory.merge([
        correction('tô de boa', 'older backup', t0),
        correction('pode crer', 'you bet', t0),
      ]);
      expect(changed, 1);
      expect(
        (await memory.find(PhraseCorrection.keyFor('tô de boa')))?.english,
        'local',
      );
      expect(await memory.merge([correction('pode crer', 'you bet', t0)]), 0);
    });
  });

  test(
    'upgrading from v3 keeps the deck and adds the corrections table',
    () async {
      final db = AppDatabase(
        NativeDatabase.memory(
          setup: (raw) {
            // Schema exactly as shipped in v3 (1.3.0 – 1.5.0).
            raw.execute('''
            CREATE TABLE flashcards (
              id TEXT NOT NULL, front TEXT NOT NULL, back TEXT NOT NULL,
              tag TEXT NULL, repetitions INTEGER NOT NULL,
              interval_days INTEGER NOT NULL, ease_factor REAL NOT NULL,
              lapses INTEGER NOT NULL, next_review_at INTEGER NOT NULL,
              PRIMARY KEY (id)
            );
          ''');
            raw.execute('''
            CREATE TABLE review_logs (
              id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
              card_id TEXT NOT NULL, rating TEXT NOT NULL,
              reviewed_at INTEGER NOT NULL
            );
          ''');
            raw.execute('''
            CREATE TABLE app_meta (
              "key" TEXT NOT NULL, value TEXT NOT NULL, PRIMARY KEY ("key")
            );
          ''');
            raw.execute('''
            INSERT INTO flashcards VALUES
              ('c1', 'Keep me posted', 'Me avise', NULL, 0, 0, 2.5, 0, 0);
          ''');
            raw.execute(
              "INSERT INTO app_meta VALUES ('starter_deck_seeded', 'true');",
            );
            raw.userVersion = 3;
          },
        ),
      );
      addTearDown(db.close);

      final cards = await DriftFlashcardRepository(db).getAllCards();
      expect(cards.map((c) => c.id), ['c1']);

      final memory = DriftPhraseMemory(db);
      final saved = correction('tô de boa', "I'm good", t0);
      await memory.save(saved);
      expect(await memory.all(), [saved]);
    },
  );
}
