import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../app/speech/fake_card_speaker.dart';
import '../notifications/reminder_scheduler_test.dart' show FakeNotifier;

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  Future<void> openProfile(
    WidgetTester tester, {
    FakeNotifier? notifier,
    InMemoryFlashcardRepository? repository,
    CardSpeaker speaker = const NoopCardSpeaker(),
  }) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      FluentCardsApp(
        repository:
            repository ??
            InMemoryFlashcardRepository(seed: [], clock: () => fixedNow),
        clock: () => fixedNow,
        notifier: notifier ?? FakeNotifier(),
        speaker: speaker,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();
  }

  testWidgets('name shows as a greeting on Início', (tester) async {
    await openProfile(tester);

    await tester.tap(find.byTooltip('Editar nome'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Deivison');
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Deivison'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.textContaining(', Deivison! 👋'), findsOneWidget);
  });

  testWidgets('theme choice is applied to the app', (tester) async {
    await openProfile(tester);

    await tester.tap(find.text('Escuro'));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });

  testWidgets('daily goal drives the Início progress', (tester) async {
    await openProfile(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Meta diária: 0 de 20'), findsOneWidget);
  });

  testWidgets('notifications: denied permission leaves them off', (
    tester,
  ) async {
    final notifier = FakeNotifier()..permission = false;
    await openProfile(tester, notifier: notifier);

    await tester.tap(find.text('Lembretes de revisão'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<SwitchListTile>(
            find.widgetWithText(SwitchListTile, 'Lembretes de revisão'),
          )
          .value,
      isFalse,
    );
    expect(
      find.textContaining('Permissão de notificações negada'),
      findsOneWidget,
    );
    expect(find.text('Assim que houver'), findsNothing);
  });

  testWidgets('notifications: granted permission reveals the options', (
    tester,
  ) async {
    await openProfile(tester);

    await tester.tap(find.text('Lembretes de revisão'));
    await tester.pumpAndSettle();

    expect(find.text('Assim que houver'), findsOneWidget);
    await tester.tap(find.text('Uma vez por dia'));
    await tester.pumpAndSettle();
    expect(find.text('Horário do lembrete'), findsOneWidget);
    expect(find.text('19:00'), findsOneWidget);
  });

  testWidgets('imports a backup typed into the dialog field', (tester) async {
    await openProfile(tester);

    await tester.scrollUntilVisible(find.text('Restaurar backup'), 300);
    await tester.ensureVisible(find.text('Restaurar backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar backup'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Ou cole aqui o JSON exportado...'),
      '[{"front": "Keep me posted", "back": "Me mantenha informado"}]',
    );
    await tester.tap(find.text('Importar'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('1 card importado.'), findsOneWidget);
  });

  testWidgets('"Colar e importar" imports straight from the clipboard', (
    tester,
  ) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, Object?>{
          'text': '[{"front": "Circle back", "back": "Retomar o assunto"}]',
        };
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );

    await openProfile(tester);
    await tester.scrollUntilVisible(find.text('Restaurar backup'), 300);
    await tester.ensureVisible(find.text('Restaurar backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restaurar backup'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Colar e importar'));
    await tester.pumpAndSettle();

    expect(find.text('1 card importado.'), findsOneWidget);

    // The imported card is in the library.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();
    expect(find.text('Circle back'), findsOneWidget);
  });

  testWidgets('voice ready: status and a test button', (tester) async {
    final speaker = FakeCardSpeaker(VoiceStatus.ready);
    await openProfile(tester, speaker: speaker);

    expect(find.text('Voz em inglês pronta'), findsOneWidget);
    await tester.tap(find.byTooltip('Testar voz'));
    expect(speaker.spoken, hasLength(1));
  });

  testWidgets('voice missing: guides to the download, rechecks on return', (
    tester,
  ) async {
    final speaker = FakeCardSpeaker(VoiceStatus.needsDownload);
    await openProfile(tester, speaker: speaker);

    expect(find.text('Voz em inglês não instalada'), findsOneWidget);
    await tester.ensureVisible(find.text('Baixar voz em inglês'));
    await tester.tap(find.text('Baixar voz em inglês'));
    await tester.pumpAndSettle();
    expect(speaker.setupOpened, [VoiceStatus.needsDownload]);

    speaker.status = VoiceStatus.ready;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Voz em inglês pronta'), findsOneWidget);
  });

  testWidgets('no screen opens: tells where to go by hand', (tester) async {
    final speaker = FakeCardSpeaker(VoiceStatus.noEngine)..canOpenSetup = false;
    await openProfile(tester, speaker: speaker);

    await tester.ensureVisible(find.text('Instalar leitor de voz'));
    await tester.tap(find.text('Instalar leitor de voz'));
    await tester.pump();
    expect(find.textContaining('procure por "Texto para voz"'), findsOneWidget);
  });
}
