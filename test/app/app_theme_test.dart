import 'package:fluent_cards/app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (name, theme) in [
    ('light', AppTheme.light()),
    ('dark', AppTheme.dark()),
  ]) {
    group('$name theme', () {
      test('headings use the brand font, body text keeps the system one', () {
        expect(theme.textTheme.headlineSmall?.fontFamily, AppTheme.brandFont);
        expect(theme.textTheme.titleLarge?.fontFamily, AppTheme.brandFont);
        expect(
          theme.appBarTheme.titleTextStyle?.fontFamily,
          AppTheme.brandFont,
        );
        expect(
          theme.textTheme.bodyMedium?.fontFamily,
          isNot(AppTheme.brandFont),
        );
        expect(
          theme.textTheme.titleMedium?.fontFamily,
          isNot(AppTheme.brandFont),
        );
      });

      test('has the energy accent', () {
        expect(theme.extension<EnergyColors>(), isNotNull);
      });

      test('Bom and Fácil differ in hue, not only in shade', () {
        final ratings = theme.extension<ReviewRatingColors>()!;
        final good = HSLColor.fromColor(ratings.goodForeground).hue;
        final easy = HSLColor.fromColor(ratings.easyForeground).hue;
        // Teal sits near 175°, blue near 220°: far enough to tell apart
        // when rating in a hurry.
        expect((easy - good).abs(), greaterThan(30));
      });

      test('a right word stays green, apart from the Fácil button', () {
        final ratings = theme.extension<ReviewRatingColors>()!;
        final right = HSLColor.fromColor(ratings.correctForeground).hue;
        expect(right, inInclusiveRange(90, 160));
        expect(ratings.correctForeground, isNot(ratings.easyForeground));
      });
    });
  }
}
