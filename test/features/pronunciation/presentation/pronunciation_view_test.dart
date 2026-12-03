import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';
import 'package:fluent_cards/features/pronunciation/presentation/pronunciation_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(PronunciationService service, Widget child) => MaterialApp(
  home: RepositoryProvider.value(
    value: service,
    child: Scaffold(body: child),
  ),
);

PronunciationService _service() => PronunciationService(
  () async => const MapPronunciationLexicon({
    'i': 'AY1',
    'am': 'AE1 M',
    'tired': 'T AY1 ER0 D',
    'want': 'W AA1 N T',
    'to': 'T UW1',
    'go': 'G OW1',
  }),
);

void main() {
  testWidgets('shows IPA and the Brazilian reading', (tester) async {
    await tester.pumpWidget(
      _host(_service(), const PronunciationView('I am tired')),
    );
    await tester.pumpAndSettle();

    expect(find.text('/aɪ æm ˈtaɪɚd/'), findsOneWidget);
    expect(find.text('ái ém TÁI-ârd'), findsOneWidget);
  });

  testWidgets('follows the text as it changes', (tester) async {
    final text = ValueNotifier('I am');
    await tester.pumpWidget(
      _host(
        _service(),
        ValueListenableBuilder(
          valueListenable: text,
          builder: (_, value, _) => PronunciationView(value),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('/aɪ æm/'), findsOneWidget);

    text.value = 'I am tired';
    await tester.pumpAndSettle();
    expect(find.text('/aɪ æm ˈtaɪɚd/'), findsOneWidget);
  });

  testWidgets('names the words it could not transcribe', (tester) async {
    await tester.pumpWidget(
      _host(_service(), const PronunciationView('I am Kubo')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Sem pronúncia no dicionário: Kubo'), findsOneWidget);
  });

  testWidgets('"?" explains how to read it', (tester) async {
    await tester.pumpWidget(_host(_service(), const PronunciationView('I am')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Como ler a pronúncia'));
    await tester.pumpAndSettle();
    expect(find.text('Como ler a pronúncia'), findsOneWidget);
    expect(find.text('Linha de cima: IPA'), findsOneWidget);
  });

  testWidgets('nothing without a dictionary', (tester) async {
    await tester.pumpWidget(
      _host(
        PronunciationService.unavailable(),
        const PronunciationView('I am'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNothing);
    expect(find.byTooltip('Como ler a pronúncia'), findsNothing);
  });

  testWidgets('shows how it sounds at natural speed', (tester) async {
    await tester.pumpWidget(
      _host(_service(), const PronunciationView('I want to go')),
    );
    await tester.pumpAndSettle();
    expect(find.text('Na fala rápida'), findsOneWidget);
    expect(find.text('want to → wanna'), findsOneWidget);
  });
}
