import 'package:fluent_cards/app/widgets/confetti_burst.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Finder get _confetti => find.descendant(
  of: find.byType(ConfettiBurst),
  matching: find.byType(CustomPaint),
);

Widget _host({bool reduceMotion = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: reduceMotion),
    child: const ConfettiBurst(child: Text('Parabéns')),
  ),
);

void main() {
  testWidgets('falls once, after the screen has come in, then goes away', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    expect(find.text('Parabéns'), findsOneWidget);
    expect(_confetti, findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 900));
    expect(_confetti, findsOneWidget);

    await tester.pumpAndSettle();
    expect(_confetti, findsNothing);
    expect(find.text('Parabéns'), findsOneWidget);
  });

  testWidgets('no confetti when the system reduces motion', (tester) async {
    await tester.pumpWidget(_host(reduceMotion: true));
    await tester.pump();
    expect(_confetti, findsNothing);
    expect(find.text('Parabéns'), findsOneWidget);
  });

  testWidgets('leaving early cancels it cleanly', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    await tester.pump(const Duration(seconds: 1));
  });
}
