import 'dart:convert';

import 'package:fluent_cards/features/cards/data/card_id_generator.dart';
import 'package:fluent_cards/features/cards/domain/entities/flashcard.dart';
import 'package:fluent_cards/features/cards/domain/entities/review_log.dart';
import 'package:fluent_cards/features/cards/domain/spaced_repetition.dart';
import 'package:fluent_cards/features/phrase_assist/domain/phrase_memory.dart';

class ImportedFlashcard {
  const ImportedFlashcard({
    required this.card,
    required this.hasSchedulingData,
  });

  final Flashcard card;
  final bool hasSchedulingData;
}

/// Cards, review history and translation corrections read from a backup.
class DecodedDeck {
  const DecodedDeck({
    required this.entries,
    required this.reviews,
    this.corrections = const [],
  });

  final List<ImportedFlashcard> entries;
  final List<ReviewLog> reviews;
  final List<PhraseCorrection> corrections;
}

/// Pure Dart JSON codec for offline deck backup and restore.
///
/// Format v2 adds the review history (`reviews`), so the streak survives a
/// restore; v3 adds the user's translation corrections (`corrections`).
/// Older files and bare card lists are still accepted.
abstract final class DeckJsonCodec {
  static const int currentFormatVersion = 3;

  static String encode(
    List<Flashcard> cards, {
    List<ReviewLog> reviews = const [],
    List<PhraseCorrection> corrections = const [],
    DateTime? exportedAt,
  }) {
    final payload = {
      'version': currentFormatVersion,
      'exportedAt': (exportedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'cards': [
        for (final card in cards)
          {
            'id': card.id,
            'front': card.front,
            'back': card.back,
            if (card.tag != null) 'tag': card.tag,
            'repetitions': card.repetitions,
            'intervalDays': card.intervalDays,
            'easeFactor': card.easeFactor,
            'lapses': card.lapses,
            // UTC with offset so importing in another time zone keeps
            // the same instant.
            'nextReviewAt': card.nextReviewAt.toUtc().toIso8601String(),
          },
      ],
      // Compact rows ([cardId, rating, epoch seconds]): the history grows
      // every day and the backup travels through the clipboard.
      'reviews': [
        for (final review in reviews)
          [
            review.cardId,
            review.rating.name,
            review.reviewedAt.millisecondsSinceEpoch ~/ 1000,
          ],
      ],
      // [portuguese, english, machineEnglish or null, epoch seconds]; the
      // lookup key is derived again on import, so key rules can evolve.
      'corrections': [
        for (final correction in corrections)
          [
            correction.portuguese,
            correction.english,
            correction.machineEnglish,
            correction.updatedAt.millisecondsSinceEpoch ~/ 1000,
          ],
      ],
    };

    // No indentation, for the same reason.
    return jsonEncode(payload);
  }

  static List<Flashcard> decode(
    String source, {
    DateTime? fallbackNow,
    String Function()? idGenerator,
  }) {
    return decodeEntries(
      source,
      fallbackNow: fallbackNow,
      idGenerator: idGenerator,
    ).map((entry) => entry.card).toList(growable: false);
  }

  static List<ImportedFlashcard> decodeEntries(
    String source, {
    DateTime? fallbackNow,
    String Function()? idGenerator,
  }) {
    return decodeBackup(
      source,
      fallbackNow: fallbackNow,
      idGenerator: idGenerator,
    ).entries;
  }

  static DecodedDeck decodeBackup(
    String source, {
    DateTime? fallbackNow,
    String Function()? idGenerator,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('JSON inválido. Verifique a formatação.');
    }

    final List<Object?> rawCards;
    var rawReviews = const <Object?>[];
    var rawCorrections = const <Object?>[];
    if (decoded is Map<String, Object?> && decoded['cards'] is List<Object?>) {
      final version = decoded['version'];
      if (version is num && version > currentFormatVersion) {
        throw const FormatException(
          'Backup criado por uma versão mais nova do app. '
          'Atualize o app para importá-lo.',
        );
      }
      rawCards = decoded['cards']! as List<Object?>;

      final reviews = decoded['reviews'];
      if (reviews is List<Object?>) {
        rawReviews = reviews;
      } else if (reviews != null) {
        throw const FormatException('Campo "reviews" inválido no JSON.');
      }

      final corrections = decoded['corrections'];
      if (corrections is List<Object?>) {
        rawCorrections = corrections;
      } else if (corrections != null) {
        throw const FormatException('Campo "corrections" inválido no JSON.');
      }
    } else if (decoded is List<Object?>) {
      rawCards = decoded;
    } else {
      throw const FormatException(
        'Estrutura JSON não reconhecida. Esperado objeto com "cards".',
      );
    }

    final now = fallbackNow ?? DateTime.now();
    final nextId = idGenerator ?? generateCardId;

    return DecodedDeck(
      entries: List<ImportedFlashcard>.unmodifiable([
        for (var i = 0; i < rawCards.length; i++)
          _decodeCard(rawCards[i], i + 1, now, nextId),
      ]),
      reviews: List<ReviewLog>.unmodifiable([
        for (var i = 0; i < rawReviews.length; i++)
          _decodeReview(rawReviews[i], i + 1),
      ]),
      corrections: List<PhraseCorrection>.unmodifiable([
        for (var i = 0; i < rawCorrections.length; i++)
          _decodeCorrection(rawCorrections[i], i + 1),
      ]),
    );
  }

  static ImportedFlashcard _decodeCard(
    Object? item,
    int number,
    DateTime now,
    String Function() nextId,
  ) {
    if (item is! Map<String, Object?>) {
      throw FormatException('Card #$number inválido no JSON.');
    }

    FormatException invalid(String key) =>
        FormatException('Card #$number: campo "$key" inválido.');

    T? field<T>(String key) {
      final value = item[key];
      if (value == null || value is T) return value as T?;
      throw invalid(key);
    }

    int counter(String key) {
      final value = field<num>(key)?.toInt() ?? 0;
      if (value < 0) throw invalid(key);
      return value;
    }

    final front = field<String>('front')?.trim() ?? '';
    final back = field<String>('back')?.trim() ?? '';
    if (front.isEmpty || back.isEmpty) {
      throw FormatException('Card #$number precisa ter "front" e "back".');
    }

    final rawId = field<String>('id')?.trim();
    final id = (rawId == null || rawId.isEmpty) ? nextId() : rawId;

    final rawTag = field<String>('tag')?.trim();
    final tag = (rawTag == null || rawTag.isEmpty) ? null : rawTag;

    final easeFactor = field<num>('easeFactor')?.toDouble() ?? 2.5;
    if (easeFactor < SpacedRepetitionScheduler.minEaseFactor ||
        easeFactor > 5.0) {
      throw invalid('easeFactor');
    }

    final rawNextReview = field<String>('nextReviewAt');
    final nextReviewAt = rawNextReview != null
        ? (DateTime.tryParse(rawNextReview)?.toLocal() ?? now)
        : now;

    final hasSchedulingData =
        item.containsKey('repetitions') ||
        item.containsKey('intervalDays') ||
        item.containsKey('easeFactor') ||
        item.containsKey('lapses') ||
        item.containsKey('nextReviewAt');

    return ImportedFlashcard(
      hasSchedulingData: hasSchedulingData,
      card: Flashcard(
        id: id,
        front: front,
        back: back,
        tag: tag,
        repetitions: counter('repetitions'),
        intervalDays: counter('intervalDays'),
        easeFactor: easeFactor,
        lapses: counter('lapses'),
        nextReviewAt: nextReviewAt,
      ),
    );
  }

  /// Reads a `[cardId, rating, epochSeconds]` row.
  static ReviewLog _decodeReview(Object? item, int number) {
    if (item
        case [final String cardId, final String ratingName, final int seconds]
        when cardId.isNotEmpty) {
      final rating = ReviewRating.values.asNameMap()[ratingName];
      if (rating != null) {
        return ReviewLog(
          cardId: cardId,
          rating: rating,
          reviewedAt: DateTime.fromMillisecondsSinceEpoch(seconds * 1000),
        );
      }
    }
    throw FormatException('Revisão #$number inválida no JSON.');
  }

  /// Reads a `[portuguese, english, machineEnglish?, epochSeconds]` row.
  static PhraseCorrection _decodeCorrection(Object? item, int number) {
    if (item
        case [
          final String portuguese,
          final String english,
          final String? machineEnglish,
          final int seconds,
        ]
        when portuguese.trim().isNotEmpty && english.trim().isNotEmpty) {
      return PhraseCorrection.create(
        portuguese: portuguese,
        english: english,
        machineEnglish: machineEnglish,
        updatedAt: DateTime.fromMillisecondsSinceEpoch(seconds * 1000),
      );
    }
    throw FormatException('Correção #$number inválida no JSON.');
  }
}
