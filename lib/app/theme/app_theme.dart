import 'package:flutter/material.dart';

@immutable
class ReviewRatingColors extends ThemeExtension<ReviewRatingColors> {
  const ReviewRatingColors({
    required this.againForeground,
    required this.againBackground,
    required this.goodForeground,
    required this.goodBackground,
    required this.easyForeground,
    required this.easyBackground,
  });

  final Color againForeground;
  final Color againBackground;
  final Color goodForeground;
  final Color goodBackground;
  final Color easyForeground;
  final Color easyBackground;

  @override
  ReviewRatingColors copyWith({
    Color? againForeground,
    Color? againBackground,
    Color? goodForeground,
    Color? goodBackground,
    Color? easyForeground,
    Color? easyBackground,
  }) {
    return ReviewRatingColors(
      againForeground: againForeground ?? this.againForeground,
      againBackground: againBackground ?? this.againBackground,
      goodForeground: goodForeground ?? this.goodForeground,
      goodBackground: goodBackground ?? this.goodBackground,
      easyForeground: easyForeground ?? this.easyForeground,
      easyBackground: easyBackground ?? this.easyBackground,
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
    );
  }
}

abstract final class AppTheme {
  static const _brandSeed = Color(0xFF0F766E);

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
        easyForeground: Color(0xFF15803D),
        easyBackground: Color(0xFFDCFCE7),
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
        easyForeground: Color(0xFF86EFAC),
        easyBackground: Color(0xFF143A22),
      ),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required Color cardBackground,
    required ReviewRatingColors ratingColors,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
    );

    return base.copyWith(
      extensions: [ratingColors],
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        // Same scale as the page headings below it (headlineSmall), so the
        // title doesn't look smaller than the content.
        toolbarHeight: 64,
        titleSpacing: 20,
        titleTextStyle: base.textTheme.headlineSmall?.copyWith(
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
}
