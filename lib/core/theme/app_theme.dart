import 'package:flutter/material.dart';

class InstitutionColors extends ThemeExtension<InstitutionColors> {
  final Color campusPrimary;
  final Color campusContainer;
  final Color kykPrimary;
  final Color kykContainer;
  final Color accentGradientStart;
  final Color accentGradientEnd;

  const InstitutionColors({
    required this.campusPrimary,
    required this.campusContainer,
    required this.kykPrimary,
    required this.kykContainer,
    required this.accentGradientStart,
    required this.accentGradientEnd,
  });

  @override
  InstitutionColors copyWith({
    Color? campusPrimary,
    Color? campusContainer,
    Color? kykPrimary,
    Color? kykContainer,
    Color? accentGradientStart,
    Color? accentGradientEnd,
  }) {
    return InstitutionColors(
      campusPrimary: campusPrimary ?? this.campusPrimary,
      campusContainer: campusContainer ?? this.campusContainer,
      kykPrimary: kykPrimary ?? this.kykPrimary,
      kykContainer: kykContainer ?? this.kykContainer,
      accentGradientStart: accentGradientStart ?? this.accentGradientStart,
      accentGradientEnd: accentGradientEnd ?? this.accentGradientEnd,
    );
  }

  @override
  InstitutionColors lerp(ThemeExtension<InstitutionColors>? other, double t) {
    if (other is! InstitutionColors) return this;
    return InstitutionColors(
      campusPrimary: Color.lerp(campusPrimary, other.campusPrimary, t)!,
      campusContainer: Color.lerp(campusContainer, other.campusContainer, t)!,
      kykPrimary: Color.lerp(kykPrimary, other.kykPrimary, t)!,
      kykContainer: Color.lerp(kykContainer, other.kykContainer, t)!,
      accentGradientStart: Color.lerp(
        accentGradientStart,
        other.accentGradientStart,
        t,
      )!,
      accentGradientEnd: Color.lerp(
        accentGradientEnd,
        other.accentGradientEnd,
        t,
      )!,
    );
  }
}

class AppTheme {
  static const Color _deepPine = Color(0xFF163020);
  static const Color _sageGreen = Color(0xFF306B47);
  static const Color _mintGlow = Color(0xFF6EE7B7);
  static const Color _stoneBg = Color(0xFFF5F5F3);
  static const Color _obsidianBg = Color(0xFF0E1110);
  static const Color _charcoalCard = Color(0xFF171B19);

  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _deepPine,
        primary: _deepPine,
        secondary: const Color(0xFF52525B),
        brightness: Brightness.light,
        surface: Colors.white,
      ),
      scaffoldBackgroundColor: _stoneBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: _stoneBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: Color(0xFFE7E5E4), width: 1),
        ),
      ),
      extensions: const [
        InstitutionColors(
          campusPrimary: Color(0xFF163020),
          campusContainer: Color(0xFFE4EFE8),
          kykPrimary: Color(0xFF3F3F46),
          kykContainer: Color(0xFFE4E4E7),
          accentGradientStart: Color(0xFF163020),
          accentGradientEnd: _sageGreen,
        ),
      ],
    );
  }

  static ThemeData get darkTheme {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.fromSeed(
        seedColor: _mintGlow,
        primary: _mintGlow,
        secondary: const Color(0xFFA1A1AA),
        brightness: Brightness.dark,
        surface: _charcoalCard,
      ),
      scaffoldBackgroundColor: _obsidianBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: _obsidianBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: _charcoalCard,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(28),
          side: const BorderSide(color: Color(0xFF262B28), width: 1),
        ),
      ),
      extensions: const [
        InstitutionColors(
          campusPrimary: Color(0xFF6EE7B7),
          campusContainer: Color(0xFF1A3626),
          kykPrimary: Color(0xFFD4D4D8),
          kykContainer: Color(0xFF27272A),
          accentGradientStart: Color(0xFF163020),
          accentGradientEnd: Color(0xFF275439),
        ),
      ],
    );
  }
}
