import 'package:material_ui/material_ui.dart';
import '../models/waste_models.dart';

class AppTheme {
  static const Color brandPrimary = Color(0xFF0F766E);
  static const Color brandSecondary = Color(0xFF14B8A6);
  static const Color brandDarkBg = Color(0xFF0D1418);
  static const Color brandDarkCard = Color(0xFF152026);
  static const Color brandLightBg = Color(0xFFF5F7F6);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: brandPrimary,
      brightness: Brightness.light,
      primary: brandPrimary,
      surface: brandLightBg,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: brandLightBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: brandLightBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFF0F172A),
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: brandPrimary.withValues(alpha: 0.14),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? brandPrimary : const Color(0xFF64748B),
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: brandPrimary, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandPrimary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: brandSecondary,
      brightness: Brightness.dark,
      primary: brandSecondary,
      surface: brandDarkBg,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: brandDarkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: brandDarkBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Color(0xFFF1F5F9),
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: brandDarkCard,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFF24343D)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF111B20),
        surfaceTintColor: Colors.transparent,
        indicatorColor: brandSecondary.withValues(alpha: 0.20),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? brandSecondary : const Color(0xFF94A3B8),
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: brandDarkCard,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF2B3D47)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFF24343D)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: brandSecondary, width: 1.8),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandSecondary,
          foregroundColor: const Color(0xFF042F2E),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
      ),
    );
  }

  static FractionPalette paletteFor(WasteFraction fraction, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    switch (fraction) {
      case WasteFraction.mixed:
        return FractionPalette(
          dot: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
          fg: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF334155),
          bg: isDark ? const Color(0xFF94A3B8).withValues(alpha: 0.18) : const Color(0xFF475569).withValues(alpha: 0.11),
          border: isDark ? const Color(0xFF94A3B8).withValues(alpha: 0.36) : const Color(0xFF475569).withValues(alpha: 0.25),
        );
      case WasteFraction.segregated:
        return FractionPalette(
          dot: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
          fg: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
          bg: isDark ? const Color(0xFF10B981).withValues(alpha: 0.18) : const Color(0xFF059669).withValues(alpha: 0.11),
          border: isDark ? const Color(0xFF34D399).withValues(alpha: 0.36) : const Color(0xFF059669).withValues(alpha: 0.26),
        );
      case WasteFraction.bio:
        return FractionPalette(
          dot: isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706),
          fg: isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E),
          bg: isDark ? const Color(0xFFF59E0B).withValues(alpha: 0.20) : const Color(0xFFD97706).withValues(alpha: 0.13),
          border: isDark ? const Color(0xFFFBBF24).withValues(alpha: 0.38) : const Color(0xFFD97706).withValues(alpha: 0.28),
        );
      case WasteFraction.trees:
        return FractionPalette(
          dot: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
          fg: isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1),
          bg: isDark ? const Color(0xFF0EA5E9).withValues(alpha: 0.20) : const Color(0xFF0284C7).withValues(alpha: 0.12),
          border: isDark ? const Color(0xFF38BDF8).withValues(alpha: 0.38) : const Color(0xFF0284C7).withValues(alpha: 0.28),
        );
      case WasteFraction.bulky:
        return FractionPalette(
          dot: isDark ? const Color(0xFFFB923C) : const Color(0xFFEA580C),
          fg: isDark ? const Color(0xFFFDBA74) : const Color(0xFF9A3412),
          bg: isDark ? const Color(0xFFF97316).withValues(alpha: 0.20) : const Color(0xFFEA580C).withValues(alpha: 0.12),
          border: isDark ? const Color(0xFFFB923C).withValues(alpha: 0.38) : const Color(0xFFEA580C).withValues(alpha: 0.28),
        );
    }
  }
}

class FractionPalette {
  const FractionPalette({
    required this.dot,
    required this.fg,
    required this.bg,
    required this.border,
  });

  final Color dot;
  final Color fg;
  final Color bg;
  final Color border;
}
