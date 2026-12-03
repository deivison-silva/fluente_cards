import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:fluent_cards/features/cards/data/default_cards.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'app_database.g.dart';

@DataClassName('FlashcardsData')
class Flashcards extends Table {
  TextColumn get id => text()();
  TextColumn get front => text()();
  TextColumn get back => text()();
  TextColumn get tag => text().nullable()();
  IntColumn get repetitions => integer()();
  IntColumn get intervalDays => integer()();
  RealColumn get easeFactor => real()();
  IntColumn get lapses => integer()();
  DateTimeColumn get nextReviewAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('ReviewLogRow')
class ReviewLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get cardId => text()();
  TextColumn get rating => text()();
  DateTimeColumn get reviewedAt => dateTime()();
}

/// Simple key/value store for app-level flags (e.g. whether the starter deck
/// was already seeded).
@DataClassName('AppMetaRow')
class AppMeta extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// The user's corrections of machine translations (phrase_assist), looked
/// up by the comparison key of the Portuguese phrase.
@DataClassName('PhraseCorrectionRow')
class PhraseCorrections extends Table {
  TextColumn get key => text()();
  TextColumn get portuguese => text()();
  TextColumn get english => text()();
  TextColumn get machineEnglish => text().nullable()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {key};
}

@DriftDatabase(tables: [Flashcards, ReviewLogs, AppMeta, PhraseCorrections])
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.executor);

  @override
  int get schemaVersion => 4;

  static const String starterDeckSeededKey = 'starter_deck_seeded';

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      if (from < 2) {
        await m.createTable(reviewLogs);
      }
      if (from < 3) {
        await m.createTable(appMeta);
        // Databases created before v3 were already seeded on first launch;
        // mark them so a user who deleted every card doesn't get it back.
        await _markStarterDeckSeeded();
      }
      if (from < 4) {
        await m.createTable(phraseCorrections);
      }
    },
  );

  Future<void> _markStarterDeckSeeded() => into(appMeta).insert(
    AppMetaCompanion.insert(key: starterDeckSeededKey, value: 'true'),
    mode: InsertMode.insertOrReplace,
  );

  /// Seeds the starter deck exactly once, on the first launch of a fresh
  /// database. Deleting every card later must not bring the deck back.
  Future<void> seedStarterDeckOnce({DateTime? now}) => transaction(() async {
    final marker = await (select(
      appMeta,
    )..where((row) => row.key.equals(starterDeckSeededKey))).getSingleOrNull();
    if (marker != null) return;

    final count = await flashcards.count().getSingle();
    if (count == 0) {
      await _insertStarterDeck(now ?? DateTime.now());
    }
    await _markStarterDeckSeeded();
  });

  Future<void> _insertStarterDeck(DateTime now) async {
    await batch((batch) {
      batch.insertAll(
        flashcards,
        defaultCards(now).map(
          (Flashcard card) => FlashcardsCompanion(
            id: Value(card.id),
            front: Value(card.front),
            back: Value(card.back),
            tag: Value(card.tag),
            repetitions: Value(card.repetitions),
            intervalDays: Value(card.intervalDays),
            easeFactor: Value(card.easeFactor),
            lapses: Value(card.lapses),
            nextReviewAt: Value(card.nextReviewAt),
          ),
        ),
      );
    });
  }
}

/// Opens the on-device database file (in the app's documents directory).
Future<AppDatabase> openAppDatabase() async {
  final file = File(p.join(await getAppDatabasePath(), 'fluent_cards.sqlite'));
  return AppDatabase(NativeDatabase.createInBackground(file));
}

Future<String> getAppDatabasePath() async =>
    (await getApplicationDocumentsDirectory()).path;

/// In-memory database for tests.
AppDatabase createInMemoryAppDatabase() => AppDatabase(NativeDatabase.memory());
