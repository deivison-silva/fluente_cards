import 'dart:io';

import 'package:drift/native.dart';
import 'package:fluent_cards/app/app.dart';
import 'package:fluent_cards/app/speech/card_speaker.dart';
import 'package:fluent_cards/features/cards/data/drift/app_database.dart';
import 'package:fluent_cards/features/cards/data/drift/drift_flashcard_repository.dart';
import 'package:fluent_cards/features/notifications/data/local_review_notifier.dart';
import 'package:fluent_cards/features/profile/domain/profile_settings.dart';
import 'package:fluent_cards/features/pronunciation/data/asset_pronunciation_lexicon.dart';
import 'package:fluent_cards/features/pronunciation/domain/pronunciation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'dart:developer' show Timeline;
import 'dart:ui' show FramePhase;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

/// Frame timings of a whole day of use, with the real database (in its
/// background isolate), reminders, voice and pronunciation dictionary.
/// Run in profile mode:
///   flutter drive --profile --driver=test_driver/perf_driver.dart \
///     --target=integration_test/review_perf_test.dart
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('review session, tabs and library', (tester) async {
    final dir = await Directory.systemTemp.createTemp('perf');
    final db = AppDatabase(
      NativeDatabase.createInBackground(File('${dir.path}/perf.sqlite')),
    );
    final pronunciation = PronunciationService(AssetPronunciationLexicon.load)
      ..warmUp();
    final speaker = DeviceCardSpeaker();

    await tester.pumpWidget(
      FluentCardsApp(
        repository: DriftFlashcardRepository(db),
        initialProfile: const ProfileSettings(
          notificationsEnabled: true,
          onboardingSeen: true,
        ),
        notifier: LocalReviewNotifier(),
        speaker: speaker,
        pronunciation: pronunciation,
      ),
    );
    await _settle(tester);
    // What main() does a second after launch.
    if (const bool.fromEnvironment('WARM_VOICE')) await speaker.checkVoice();
    // Launch is not what is measured: let the dictionary and voices load.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 4)),
    );

    Finder tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

    Future<void> review(String key) => _measure(binding, () async {
      _mark('open review');
      await tester.tap(tab('Revisar'));
      await _settle(tester);
      for (var i = 0; i < 10; i++) {
        if (find.text('Mostrar resposta').evaluate().isEmpty) break;
        _mark('reveal card ${i + 1}');
        await tester.tap(find.text('Mostrar resposta'));
        await _settle(tester);
        _mark('rate card ${i + 1}');
        await tester.tap(find.text(i.isEven ? 'Bom' : 'Fácil'));
        await _settle(tester);
      }
    }, key);

    await review('review_session');

    await _measure(binding, () async {
      for (var i = 0; i < 3; i++) {
        _mark('tab home $i');
        await tester.tap(tab('Início'));
        await _settle(tester);
        _mark('tab review $i');
        await tester.tap(tab('Revisar'));
        await _settle(tester);
      }
      _mark('tab library');
      await tester.tap(tab('Biblioteca'));
      await _settle(tester);
      _mark('library scroll');
      final list = find.byType(Scrollable).last;
      for (var i = 0; i < 3; i++) {
        await tester.fling(list, const Offset(0, -900), 2500);
        await _settle(tester);
      }
      await tester.fling(list, const Offset(0, 2700), 3000);
      await _settle(tester);
      await tester.tap(tab('Início'));
      await _settle(tester);
    }, 'tabs_and_library');

    await db.close();
  });
}

final _report = <String, Object>{};
final _marks = <(int, String)>[];

/// Names the step that follows, so slow frames can be traced to it.
void _mark(String label) => _marks.add((Timeline.now, label));

/// Records every frame drawn while [action] runs and reports, per phase,
/// build (UI thread) and raster (GPU thread) times and the frames over
/// budget (16.7 ms at 60 Hz).
Future<void> _measure(
  IntegrationTestWidgetsFlutterBinding binding,
  Future<void> Function() action,
  String key,
) async {
  final timings = <FrameTiming>[];
  void collect(List<FrameTiming> t) => timings.addAll(t);
  SchedulerBinding.instance.addTimingsCallback(collect);
  await action();
  // Timings arrive in batches: give the last ones time to come in.
  await Future<void>.delayed(const Duration(seconds: 1));
  SchedulerBinding.instance.removeTimingsCallback(collect);

  double ms(Duration d) => d.inMicroseconds / 1000;
  Map<String, Object> stats(List<double> v) {
    final sorted = [...v]..sort();
    double pct(double p) =>
        sorted[((sorted.length - 1) * p).round().clamp(0, sorted.length - 1)];
    return {
      'avg': sorted.reduce((a, b) => a + b) / sorted.length,
      'p90': pct(0.9),
      'p99': pct(0.99),
      'worst': sorted.last,
      'over16ms': sorted.where((x) => x > 16.7).length,
      'over33ms': sorted.where((x) => x > 33.4).length,
    };
  }

  final build = [for (final t in timings) ms(t.buildDuration)];
  final raster = [for (final t in timings) ms(t.rasterDuration)];
  final total = [for (final t in timings) ms(t.totalSpan)];
  String stepAt(int micros) {
    var label = 'start';
    for (final (at, name) in _marks) {
      if (at <= micros) label = name;
    }
    return label;
  }

  _report[key] = {
    'frames': timings.length,
    'slow_frames': [
      for (final t in timings)
        if (ms(t.totalSpan) > 33.4)
          '${stepAt(t.timestampInMicroseconds(FramePhase.vsyncStart))}: '
              'total ${ms(t.totalSpan).toStringAsFixed(0)} ms, '
              'build ${ms(t.buildDuration).toStringAsFixed(1)}, '
              'raster ${ms(t.rasterDuration).toStringAsFixed(1)}',
    ],
    'build_ms': stats(build),
    'raster_ms': stats(raster),
    'total_span_ms': stats(total),
  };
  binding.reportData = Map.of(_report);
}

Future<void> _settle(WidgetTester tester) async {
  // Real time, real frames: wait for animations (and the database) to end.
  for (var i = 0; i < 60; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (!tester.binding.hasScheduledFrame) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
      if (!tester.binding.hasScheduledFrame) return;
    }
  }
}
