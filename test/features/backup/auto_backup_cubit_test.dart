import 'package:fluent_cards/features/backup/domain/backup_storage.dart';
import 'package:fluent_cards/features/backup/presentation/cubit/auto_backup_cubit.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// A folder in memory: name → content.
class _FakeStorage implements BackupStorage {
  final files = <String, String>{};
  String? picked = 'content://tree/Documents';
  String? label = 'Documents';
  bool failWrites = false;
  final shared = <String>[];

  @override
  Future<String?> pickFolder() async => picked;

  @override
  Future<String?> folderLabel(String folder) async => label;

  @override
  Future<void> write(String folder, String name, String content) async {
    if (failWrites) throw PlatformException(code: 'io', message: 'disk full');
    files[name] = content;
  }

  @override
  Future<List<String>> list(String folder, String prefix) async =>
      files.keys.where((n) => n.startsWith(prefix)).toList()..sort();

  @override
  Future<void> delete(String folder, String name) async => files.remove(name);

  @override
  Future<String?> pickAndReadFile() async => files.values.lastOrNull;

  @override
  Future<void> share(String name, String content) async => shared.add(name);
}

void main() {
  late _FakeStorage storage;
  late InMemoryBackupSettingsStore settings;
  late DateTime now;
  var exports = 0;

  AutoBackupCubit build() => AutoBackupCubit(
    storage: storage,
    settings: settings,
    exportJson: () async => '{"export":${++exports}}',
    clock: () => now,
  );

  setUp(() {
    storage = _FakeStorage();
    settings = InMemoryBackupSettingsStore();
    now = DateTime(2026, 12, 3, 9);
    exports = 0;
  });

  test('off until a folder is chosen; then backs up at once', () async {
    final cubit = build();
    await cubit.start();
    expect(cubit.state.isOn, isFalse);
    expect(storage.files, isEmpty);

    expect(await cubit.chooseFolder(), isTrue);
    expect(cubit.state.folderLabel, 'Documents');
    expect(storage.files.keys, ['fluent_cards_2026-12-03.json']);
    expect(cubit.state.lastBackupAt, now);
    expect((await settings.load()).folder, 'content://tree/Documents');
  });

  test('cancelling the picker changes nothing', () async {
    storage.picked = null;
    final cubit = build();
    await cubit.start();
    expect(await cubit.chooseFolder(), isFalse);
    expect(cubit.state.isOn, isFalse);
  });

  test('on launch: once a day', () async {
    await settings.save(
      BackupSettings(folder: 'f', lastBackupAt: DateTime(2026, 12, 3, 7)),
    );
    await build().start();
    expect(storage.files, isEmpty, reason: 'already backed up today');

    now = DateTime(2026, 12, 4, 8);
    await build().start();
    expect(storage.files.keys, ['fluent_cards_2026-12-04.json']);
  });

  test('leaving the app refreshes today\'s file, not too often', () async {
    final cubit = build();
    await cubit.start();
    await cubit.chooseFolder();
    expect(exports, 1);

    now = now.add(const Duration(minutes: 5));
    await cubit.onAppHidden();
    expect(exports, 1, reason: 'less than 10 minutes since the last one');

    now = now.add(const Duration(minutes: 30));
    await cubit.onAppHidden();
    expect(exports, 2);
    expect(storage.files['fluent_cards_2026-12-03.json'], '{"export":2}');
    expect(storage.files, hasLength(1));
  });

  test('keeps only the last 7 days', () async {
    final cubit = build();
    await cubit.start();
    await cubit.chooseFolder();
    for (var day = 4; day <= 12; day++) {
      now = DateTime(2026, 12, day, 9);
      await cubit.backupNow();
    }
    expect(storage.files.keys.toList()..sort(), [
      for (var day = 6; day <= 12; day++)
        'fluent_cards_2026-12-${day.toString().padLeft(2, '0')}.json',
    ]);
  });

  test('a failed write is reported and retried later', () async {
    final cubit = build();
    await cubit.start();
    await cubit.chooseFolder();
    storage.failWrites = true;
    now = DateTime(2026, 12, 4, 9);
    expect(await cubit.backupNow(), isFalse);
    expect(cubit.state.problem, 'O backup falhou: disk full');
    expect(cubit.state.lastBackupAt, DateTime(2026, 12, 3, 9));
    expect(cubit.state.busy, isFalse);

    storage.failWrites = false;
    expect(await cubit.backupNow(), isTrue);
    expect(cubit.state.problem, isNull);
  });

  test('lost access to the folder: asks to choose it again', () async {
    await settings.save(const BackupSettings(folder: 'gone'));
    storage.label = null;
    final cubit = build();
    await cubit.start();
    expect(cubit.state.problem, contains('Escolha a pasta de novo'));
    expect(storage.files, isEmpty);
  });

  test('turning off forgets the folder', () async {
    final cubit = build();
    await cubit.start();
    await cubit.chooseFolder();
    await cubit.turnOff();
    expect(cubit.state.isOn, isFalse);
    expect((await settings.load()).folder, isNull);
    await cubit.onAppHidden();
    expect(exports, 1);
  });

  test('sharing sends a dated copy', () async {
    final cubit = build();
    await cubit.share();
    expect(storage.shared, ['fluent_cards_2026-12-03.json']);
  });
}
