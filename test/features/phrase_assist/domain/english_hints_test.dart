import 'package:fluent_cards/features/cards/data/default_cards.dart';
import 'package:fluent_cards/features/phrase_assist/domain/english_hints.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<EnglishHintKind> kinds(String english) =>
      englishHints(english).map((hint) => hint.kind).toList();

  group('indirect questions keep statement order', () {
    for (final phrase in [
      // Seen from the on-device translator, on the phone.
      'Could you explain step by step how does this endpoint work?',
      'Can you tell me where is the bathroom?',
      "I don't know what time is it.",
      'Do you know how much does it cost?',
      'I wonder why did they cancel the meeting.',
      'Let me check when is the deadline.',
      'Could you show me how do you deploy it?',
    ]) {
      test('flags: $phrase', () {
        expect(kinds(phrase), [EnglishHintKind.indirectQuestion]);
      });
    }

    test('names the words to check', () {
      final hint = englishHints(
        'Could you explain step by step how does this endpoint work?',
      ).single;
      expect(hint.excerpt, 'how does this endpoint work');
      expect(hint.message, contains('“how does this endpoint work”'));
    });

    for (final phrase in [
      'Could you explain how this endpoint works?',
      'Can you tell me where the bathroom is?',
      'How does this endpoint work?',
      'Where is the bathroom?',
      'I know what is happening.',
      'Tell me who is coming tomorrow.',
      'Do you know what happened?',
      'I wonder whether it works.',
      'Explain it to me again, please.',
    ]) {
      test('leaves alone: $phrase', () {
        expect(kinds(phrase), isEmpty);
      });
    }
  });

  group('a subject is required', () {
    for (final phrase in [
      'Is raining.',
      'Is very important to test it.',
      'Was great to meet you.',
    ]) {
      test('flags: $phrase', () {
        expect(kinds(phrase), [EnglishHintKind.missingSubject]);
      });
    }

    for (final phrase in [
      'It is raining.',
      'Is it raining?',
      'Is there any news?',
      'Is everything OK?',
      'This is important.',
    ]) {
      test('leaves alone: $phrase', () {
        expect(kinds(phrase), isEmpty);
      });
    }
  });

  group('age uses be', () {
    for (final phrase in [
      'I have 30 years.',
      'She has twenty-five years.',
      'My son has 8 years',
    ]) {
      test('flags: $phrase', () {
        expect(kinds(phrase), [EnglishHintKind.ageWithHave]);
      });
    }

    for (final phrase in [
      'I am 30 years old.',
      'I have 10 years of experience with Java.',
      'We have 2 years to finish it.',
      'I had 3 years working there.',
      'They have three years in the company.',
    ]) {
      test('leaves alone: $phrase', () {
        expect(kinds(phrase), isEmpty);
      });
    }
  });

  test('no hint on any phrase of the starter deck', () {
    final flagged = [
      for (final card in defaultCards(DateTime(2026)))
        if (englishHints(card.front).isNotEmpty) card.front,
    ];
    expect(flagged, isEmpty);
  });
}
