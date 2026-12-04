import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/features/cards/data/in_memory_flashcard_repository.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedNow = DateTime(2026, 11, 24, 12);

  testWidgets(
    'creates a card in Biblioteca and shows it when switching back to Revisar',
    (tester) async {
      final repository = InMemoryFlashcardRepository(
        seed: [],
        clock: () => fixedNow,
      );

      await tester.pumpWidget(
        FluentCardsApp(
          repository: repository,
          clock: () => fixedNow,
          initialTabIndex: 1,
        ),
      );
      await tester.pumpAndSettle();

      // Review starts empty.
      expect(
        find.text('Seu deck está vazio. Cria uns cards na Biblioteca! ✍️'),
        findsOneWidget,
      );

      // Navigate to Biblioteca.
      await tester.tap(find.text('Biblioteca'));
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Nenhum card cadastrado ainda.\nToque em "Novo card" para começar.',
        ),
        findsOneWidget,
      );

      // Open editor and create a card.
      await tester.tap(find.text('Novo card'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Frente (inglês)'),
        'Keep me in the loop.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Verso (tradução)'),
        'Me mantenha informado.',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Tag (opcional)'),
        'Trabalho',
      );

      // The Portuguese panel sits above the form: scroll to the button.
      await tester.ensureVisible(find.text('Criar card'));
      await tester.tap(find.text('Criar card'));
      await tester.pumpAndSettle();

      expect(find.text('Keep me in the loop.'), findsOneWidget);
      expect(find.text('Me mantenha informado.'), findsOneWidget);

      // Switch back to Revisar: the new card must be loaded immediately.
      await tester.tap(find.text('Revisar'));
      await tester.pumpAndSettle();

      expect(find.text('Keep me in the loop.'), findsOneWidget);
    },
  );

  testWidgets('edits and deletes a card in Biblioteca', (tester) async {
    final repository = InMemoryFlashcardRepository(
      seed: [
        Flashcard(
          id: '1',
          front: 'Break down the task',
          back: 'Dividir a tarefa',
          tag: 'Tech',
          nextReviewAt: fixedNow,
        ),
      ],
      clock: () => fixedNow,
    );

    await tester.pumpWidget(
      FluentCardsApp(repository: repository, clock: () => fixedNow),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Biblioteca'));
    await tester.pumpAndSettle();

    // Edit the existing card.
    await tester.tap(find.byTooltip('Editar card'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Frente (inglês)'),
      'Break down the feature',
    );
    await tester.ensureVisible(find.text('Salvar alterações'));
    await tester.tap(find.text('Salvar alterações'));
    await tester.pumpAndSettle();

    expect(find.text('Break down the feature'), findsOneWidget);

    // Delete the card with confirmation.
    await tester.tap(find.byTooltip('Excluir card'));
    await tester.pumpAndSettle();

    expect(find.text('Excluir card?'), findsOneWidget);
    await tester.tap(find.text('Excluir'));
    await tester.pumpAndSettle();

    expect(find.text('Break down the feature'), findsNothing);
    expect(
      find.text(
        'Nenhum card cadastrado ainda.\nToque em "Novo card" para começar.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'keeps the search text when leaving and returning to Biblioteca',
    (tester) async {
      final repository = InMemoryFlashcardRepository(
        seed: [
          Flashcard(
            id: '1',
            front: 'Break down',
            back: 'Dividir',
            nextReviewAt: fixedNow,
          ),
          Flashcard(
            id: '2',
            front: 'Follow up',
            back: 'Acompanhar',
            nextReviewAt: fixedNow,
          ),
        ],
        clock: () => fixedNow,
      );

      await tester.pumpWidget(
        FluentCardsApp(
          repository: repository,
          clock: () => fixedNow,
          initialTabIndex: 2,
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), 'break');
      await tester.pumpAndSettle();
      expect(find.text('Follow up'), findsNothing);

      await tester.tap(find.text('Início'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Biblioteca'));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'break');
      expect(find.text('Break down'), findsOneWidget);
      expect(find.text('Follow up'), findsNothing);
    },
  );
}
