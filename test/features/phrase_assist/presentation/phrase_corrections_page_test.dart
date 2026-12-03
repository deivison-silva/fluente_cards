import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../notifications/reminder_scheduler_test.dart' show FakeNotifier;

void main() {
  final fixedNow = DateTime(2026, 12, 3, 12);

  Future<void> openCorrections(WidgetTester tester, PhraseMemory memory) async {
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
        notifier: FakeNotifier(),
        phraseMemory: memory,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Perfil'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Minhas correções'));
    await tester.pumpAndSettle();
  }

  testWidgets('empty: explains how the app learns', (tester) async {
    await openCorrections(tester, InMemoryPhraseMemory());
    expect(
      find.text('Corrija uma tradução ao criar um card e o app aprende.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Minhas correções'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nenhuma correção ainda.'), findsOneWidget);
  });

  testWidgets('lists, edits, forgets and restores corrections', (tester) async {
    final memory = InMemoryPhraseMemory([
      PhraseCorrection.create(
        portuguese: 'tô de boa',
        english: "I'm good",
        machineEnglish: 'I am of good',
        updatedAt: fixedNow,
      ),
    ]);
    await openCorrections(tester, memory);
    expect(find.text('1 frase que você ensinou ao app.'), findsOneWidget);

    await tester.tap(find.text('Minhas correções'));
    await tester.pumpAndSettle();
    expect(find.text('tô de boa'), findsOneWidget);
    expect(find.text("I'm good"), findsOneWidget);
    expect(find.text('Tradução automática: I am of good'), findsOneWidget);

    // Edit.
    await tester.tap(find.text("I'm good"));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Em inglês'),
      "I'm chill",
    );
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();
    expect(find.text("I'm chill"), findsOneWidget);
    expect((await memory.all()).single.english, "I'm chill");

    // Forget, then undo.
    await tester.tap(find.byTooltip('Apagar correção'));
    await tester.pumpAndSettle();
    expect(find.text("I'm chill"), findsNothing);
    expect(await memory.all(), isEmpty);
    await tester.tap(find.text('Desfazer'));
    await tester.pumpAndSettle();
    expect(find.text("I'm chill"), findsOneWidget);

    // Back on Perfil the count is fresh.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('1 frase que você ensinou ao app.'), findsOneWidget);
  });
}
