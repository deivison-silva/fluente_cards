import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

@immutable
class ReviewRatingColors extends ThemeExtension<ReviewRatingColors> {
  const ReviewRatingColors({
    required this.againForeground,
    required this.againBackground,
    required this.goodForeground,
    required this.goodBackground,
    required this.easyForeground,
    required this.easyBackground,
    required this.correctForeground,
    required this.correctBackground,
  });

  final Color againForeground;
  final Color againBackground;
  final Color goodForeground;
  final Color goodBackground;
  final Color easyForeground;
  final Color easyBackground;

  /// A word the user got right, in dictation and Fala. Green, apart from
  /// the rating buttons: "right" reads green, whatever "Fácil" looks like.
  final Color correctForeground;
  final Color correctBackground;

  @override
  ReviewRatingColors copyWith({
    Color? againForeground,
    Color? againBackground,
    Color? goodForeground,
    Color? goodBackground,
    Color? easyForeground,
    Color? easyBackground,
    Color? correctForeground,
    Color? correctBackground,
  }) {
    return ReviewRatingColors(
      againForeground: againForeground ?? this.againForeground,
      againBackground: againBackground ?? this.againBackground,
      goodForeground: goodForeground ?? this.goodForeground,
      goodBackground: goodBackground ?? this.goodBackground,
      easyForeground: easyForeground ?? this.easyForeground,
      easyBackground: easyBackground ?? this.easyBackground,
      correctForeground: correctForeground ?? this.correctForeground,
      correctBackground: correctBackground ?? this.correctBackground,
    );
  }

  @override
  ReviewRatingColors lerp(ThemeExtension<ReviewRatingColors>? other, double t) {
    if (other is! ReviewRatingColors) return this;
    return ReviewRatingColors(
      againForeground: Color.lerp(againForeground, other.againForeground, t)!,
      againBackground: Color.lerp(againBackground, other.againBackground, t)!,
      goodForeground: Color.lerp(goodForeground, other.goodForeground, t)!,
      goodBackground: Color.lerp(goodBackground, other.goodBackground, t)!,
      easyForeground: Color.lerp(easyForeground, other.easyForeground, t)!,
      easyBackground: Color.lerp(easyBackground, other.easyBackground, t)!,
      correctForeground: Color.lerp(
        correctForeground,
        other.correctForeground,
        t,
      )!,
      correctBackground: Color.lerp(
        correctBackground,
        other.correctBackground,
        t,
      )!,
    );
  }
}

/// The warm accent of the brand: streaks, the daily goal and celebrations.
/// The brand color stays calm; this one is for "you did it".
@immutable
class EnergyColors extends ThemeExtension<EnergyColors> {
  const EnergyColors({
    required this.accent,
    required this.container,
    required this.onContainer,
  });

  /// Icons, progress bars and confetti.
  final Color accent;

  /// Soft fill behind energy content.
  final Color container;

  /// Text on [container].
  final Color onContainer;

  @override
  EnergyColors copyWith({Color? accent, Color? container, Color? onContainer}) {
    return EnergyColors(
      accent: accent ?? this.accent,
      container: container ?? this.container,
      onContainer: onContainer ?? this.onContainer,
    );
  }

  @override
  EnergyColors lerp(ThemeExtension<EnergyColors>? other, double t) {
    if (other is! EnergyColors) return this;
    return EnergyColors(
      accent: Color.lerp(accent, other.accent, t)!,
      container: Color.lerp(container, other.container, t)!,
      onContainer: Color.lerp(onContainer, other.onContainer, t)!,
    );
  }
}

abstract final class AppTheme {
  static const _brandSeed = Color(0xFF0F766E);

  /// Headings and the phrase on the card; body text keeps the system font.
  /// Bundled, so it works offline.
  static const brandFont = 'PlusJakartaSans';

  static const fontLicenseAsset = 'assets/fonts/OFL.txt';

  /// Shows the font's licence on the app's licences page, as the OFL asks.
  static void registerFontLicense() {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks(const [
        'Plus Jakarta Sans',
      ], await rootBundle.loadString(fontLicenseAsset));
    });
  }

  static ThemeData light({Color seed = _brandSeed}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.light,
    );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: const Color(0xFFF6F8F8),
      cardBackground: Colors.white,
      ratingColors: const ReviewRatingColors(
        againForeground: Color(0xFFB91C1C),
        againBackground: Color(0xFFFEE2E2),
        goodForeground: Color(0xFF0F766E),
        goodBackground: Color(0xFFCCFBF1),
        easyForeground: Color(0xFF1D4ED8),
        easyBackground: Color(0xFFDCE7FD),
        correctForeground: Color(0xFF15803D),
        correctBackground: Color(0xFFDCFCE7),
      ),
      energy: const EnergyColors(
        accent: Color(0xFFE0533A),
        container: Color(0xFFFDE6E0),
        onContainer: Color(0xFF9A3520),
      ),
    );
  }

  static ThemeData dark({Color seed = _brandSeed}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: Brightness.dark,
    );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: const Color(0xFF0D1417),
      cardBackground: const Color(0xFF152025),
      ratingColors: const ReviewRatingColors(
        againForeground: Color(0xFFFCA5A5),
        againBackground: Color(0xFF451A1A),
        goodForeground: Color(0xFF5EEAD4),
        goodBackground: Color(0xFF133A38),
        easyForeground: Color(0xFF93C5FD),
        easyBackground: Color(0xFF172A4A),
        correctForeground: Color(0xFF86EFAC),
        correctBackground: Color(0xFF143A22),
      ),
      energy: const EnergyColors(
        accent: Color(0xFFFF8A70),
        container: Color(0xFF47221A),
        onContainer: Color(0xFFFFC4B5),
      ),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required Color cardBackground,
    required ReviewRatingColors ratingColors,
    required EnergyColors energy,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
    );
    final textTheme = _withBrandHeadings(base.textTheme);

    return base.copyWith(
      textTheme: textTheme,
      extensions: [ratingColors, energy],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        // Same scale as the page headings below it (headlineSmall), so the
        // title doesn't look smaller than the content.
        toolbarHeight: 64,
        titleSpacing: 20,
        titleTextStyle: textTheme.headlineSmall?.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: -0.2,
          color: scheme.onSurface,
        ),
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 26),
      ),
      cardTheme: CardThemeData(
        color: cardBackground,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: scheme.outlineVariant.withValues(alpha: 0.65),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardBackground,
        indicatorColor: scheme.primaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return base.textTheme.labelMedium?.copyWith(
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            color: isSelected ? scheme.primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBackground,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      chipTheme: base.chipTheme.copyWith(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  static TextTheme _withBrandHeadings(TextTheme t) {
    TextStyle? brand(TextStyle? style) =>
        style?.copyWith(fontFamily: brandFont);
    return t.copyWith(
      displayLarge: brand(t.displayLarge),
      displayMedium: brand(t.displayMedium),
      displaySmall: brand(t.displaySmall),
      headlineLarge: brand(t.headlineLarge),
      headlineMedium: brand(t.headlineMedium),
      headlineSmall: brand(t.headlineSmall),
      titleLarge: brand(t.titleLarge),
    );
  }
}
