import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/backup/domain/backup_storage.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/profile/data/in_memory_profile_store.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A folder picker that hands back [folder] (`null`: the user cancelled).
class _PickingStorage extends NoopBackupStorage {
  _PickingStorage(this.folder);

  final String? folder;
  final Map<String, String> written = {};

  @override
  Future<String?> pickFolder() async => folder;

  @override
  Future<String?> folderLabel(String folder) async => 'Backups';

  @override
  Future<void> write(String folder, String name, String content) async =>
      written[name] = content;
}

void main() {
  final fixedNow = DateTime(2026, 12, 4, 10);

  Future<InMemoryProfileStore> openHome(
    WidgetTester tester, {
    List<DateTime> reviews = const [],
    BackupStorage storage = const NoopBackupStorage(),
    BackupSettingsStore? backupSettings,
    ProfileSettings profile = const ProfileSettings(),
  }) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = InMemoryProfileStore(profile);
    await tester.pumpWidget(
      FluentCardsApp(
        repository: InMemoryFlashcardRepository(
          reviewTimestamps: reviews,
          clock: () => fixedNow,
        ),
        clock: () => fixedNow,
        profileStore: store,
        initialProfile: profile,
        backupStorage: storage,
        backupSettings: backupSettings,
      ),
    );
    await tester.pumpAndSettle();
    return store;
  }

  testWidgets('not before the first review: nothing to lose yet', (
    tester,
  ) async {
    await openHome(tester);
    expect(find.text('Proteja seus cards'), findsNothing);
  });

  testWidgets('after reviewing, with backups off, it asks', (tester) async {
    await openHome(
      tester,
      reviews: [fixedNow.subtract(const Duration(hours: 1))],
    );
    expect(find.text('Proteja seus cards'), findsOneWidget);
  });

  testWidgets('"Ativar backup" picks a folder and the card goes away', (
    tester,
  ) async {
    final storage = _PickingStorage('content://backups');
    await openHome(
      tester,
      reviews: [fixedNow.subtract(const Duration(hours: 1))],
      storage: storage,
    );

    await tester.tap(find.text('Ativar backup'));
    await tester.pumpAndSettle();

    expect(find.text('Proteja seus cards'), findsNothing);
    expect(find.textContaining('Backup automático ligado'), findsOneWidget);
    expect(storage.written.keys, ['fluent_cards_2026-12-04.json']);
  });

  testWidgets('a cancelled picker keeps the card', (tester) async {
    await openHome(
      tester,
      reviews: [fixedNow.subtract(const Duration(hours: 1))],
      storage: _PickingStorage(null),
    );
    await tester.tap(find.text('Ativar backup'));
    await tester.pumpAndSettle();
    expect(find.text('Proteja seus cards'), findsOneWidget);
  });

  testWidgets('"Agora não" hides it for a week', (tester) async {
    final store = await openHome(
      tester,
      reviews: [fixedNow.subtract(const Duration(hours: 1))],
    );
    await tester.tap(find.text('Agora não'));
    await tester.pumpAndSettle();

    expect(find.text('Proteja seus cards'), findsNothing);
    expect(
      (await store.load()).backupNudgeSnoozedUntil,
      fixedNow.add(const Duration(days: 7)),
    );
  });

  testWidgets('comes back once the week is over', (tester) async {
    await openHome(
      tester,
      reviews: [fixedNow.subtract(const Duration(hours: 1))],
      profile: ProfileSettings(
        backupNudgeSnoozedUntil: fixedNow.subtract(const Duration(minutes: 1)),
      ),
    );
    expect(find.text('Proteja seus cards'), findsOneWidget);
  });

  testWidgets('not shown when backups are already on', (tester) async {
    await openHome(
      tester,
      reviews: [fixedNow.subtract(const Duration(hours: 1))],
      storage: _PickingStorage('content://backups'),
      backupSettings: InMemoryBackupSettingsStore(
        const BackupSettings(folder: 'content://backups'),
      ),
    );
    expect(find.text('Proteja seus cards'), findsNothing);
  });
}
