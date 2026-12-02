import 'package:fluent_cards/app/widgets/live_clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('rebuilds every interval with the current time', (tester) async {
    var now = DateTime(2026, 12, 2, 10);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LiveClock(
          clock: () => now,
          builder: (context, time) => Text('${time.minute}'),
        ),
      ),
    );
    expect(find.text('0'), findsOneWidget);

    now = now.add(const Duration(minutes: 1));
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('fires onDue once, right after dueAt', (tester) async {
    final start = DateTime(2026, 12, 2, 10);
    var calls = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LiveClock(
          clock: () => start,
          dueAt: start.add(const Duration(minutes: 5)),
          onDue: () => calls++,
          builder: (context, _) => const SizedBox(),
        ),
      ),
    );

    await tester.pump(const Duration(minutes: 4));
    expect(calls, 0);
    await tester.pump(const Duration(minutes: 1, seconds: 2));
    expect(calls, 1);
    await tester.pump(const Duration(minutes: 10));
    expect(calls, 1);
  });

  testWidgets('ignores a dueAt already in the past', (tester) async {
    final start = DateTime(2026, 12, 2, 10);
    var calls = 0;
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: LiveClock(
          clock: () => start,
          dueAt: start.subtract(const Duration(minutes: 1)),
          onDue: () => calls++,
          builder: (context, _) => const SizedBox(),
        ),
      ),
    );
    await tester.pump(const Duration(minutes: 5));
    expect(calls, 0);
  });
}
