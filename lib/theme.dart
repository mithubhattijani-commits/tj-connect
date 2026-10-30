import 'package:flutter/material.dart';

/// TJ Connect visual identity: deep-green WhatsApp-like theme.
/// No custom font assumptions — system fonts render Urdu correctly.
class AppTheme {
  static const Color waDarkGreen = Color(0xFF075E54);
  static const Color waGreen = Color(0xFF128C7E);
  static const Color waLightGreen = Color(0xFF25D366);
  static const Color waTealDark = Color(0xFF00A884);
  static const Color chatBgLight = Color(0xFFEFEAE2);
  static const Color chatBgDark = Color(0xFF0B141A);
  static const Color bubbleMineLight = Color(0xFFD9FDD3);
  static const Color bubbleMineDark = Color(0xFF005C4B);
  static const Color bubbleTheirsLight = Colors.white;
  static const Color bubbleTheirsDark = Color(0xFF1F2C34);
  static const Color tickBlue = Color(0xFF53BDEB);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(
      seedColor: waDarkGreen,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme.copyWith(
        primary: waDarkGreen,
        secondary: waGreen,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: waDarkGreen,
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      scaffoldBackgroundColor: Colors.white,
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: waGreen,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        selectedItemColor: waDarkGreen,
        unselectedItemColor: Colors.grey,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
      ),
    );
  }

  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: waDarkGreen,
      brightness: Brightness.dark,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme.copyWith(
        primary: waTealDark,
        secondary: waGreen,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFF1F2C34),
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      scaffoldBackgroundColor: chatBgDark,
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: waTealDark,
        foregroundColor: Colors.white,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: Color(0xFF1F2C34),
        selectedItemColor: waTealDark,
        unselectedItemColor: Colors.grey,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFF2A3942),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
      ),
    );
  }

  /// Bubble background depending on ownership + brightness.
  static Color bubbleColor(bool isMine, Brightness brightness) {
    if (isMine) {
      return brightness == Brightness.dark
          ? bubbleMineDark
          : bubbleMineLight;
    }
    return brightness == Brightness.dark
        ? bubbleTheirsDark
        : bubbleTheirsLight;
  }
}
