import 'package:drift/drift.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';

/// [PhraseMemory] in the app's SQLite database, next to the cards.
class DriftPhraseMemory implements PhraseMemory {
  DriftPhraseMemory(this._db);

  final AppDatabase _db;

  @override
  Future<PhraseCorrection?> find(String key) async {
    final row = await (_db.select(
      _db.phraseCorrections,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<List<PhraseCorrection>> all() async {
    final rows =
        await (_db.select(_db.phraseCorrections)..orderBy([
              (t) => OrderingTerm.desc(t.updatedAt),
              (t) => OrderingTerm.asc(t.key),
            ]))
            .get();
    return rows.map(_toDomain).toList(growable: false);
  }

  @override
  Future<void> save(PhraseCorrection correction) => _db
      .into(_db.phraseCorrections)
      .insertOnConflictUpdate(_toCompanion(correction));

  @override
  Future<void> delete(String key) =>
      (_db.delete(_db.phraseCorrections)..where((t) => t.key.equals(key))).go();

  @override
  Future<int> merge(List<PhraseCorrection> corrections) => _db.transaction(
    () async {
      var changed = 0;
      for (final incoming in corrections) {
        final current = await find(incoming.key);
        if (current == null || incoming.updatedAt.isAfter(current.updatedAt)) {
          await save(incoming);
          changed++;
        }
      }
      return changed;
    },
  );

  static PhraseCorrection _toDomain(PhraseCorrectionRow row) =>
      PhraseCorrection(
        key: row.key,
        portuguese: row.portuguese,
        english: row.english,
        machineEnglish: row.machineEnglish,
        updatedAt: row.updatedAt,
      );

  static PhraseCorrectionsCompanion _toCompanion(PhraseCorrection c) =>
      PhraseCorrectionsCompanion.insert(
        key: c.key,
        portuguese: c.portuguese,
        english: c.english,
        machineEnglish: Value(c.machineEnglish),
        updatedAt: c.updatedAt,
      );
}
