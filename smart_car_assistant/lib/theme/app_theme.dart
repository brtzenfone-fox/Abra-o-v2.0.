import 'package:flutter/material.dart';

class AppTheme {
  // Obsidian space background & glassmorphic surface colors
  static const Color background = Color(0xFF0A0C16);
  static const Color surface = Color(0x1E1F273E);
  static const Color surfaceBorder = Color(0x3B00E5FF); // Neon cyan outline
  
  // Neon accents
  static const Color neonCyan = Color(0xFF00E5FF);
  static const Color neonOrange = Color(0xFFFF8A00);
  static const Color neonRed = Color(0xFFFF2A6D);
  static const Color neonGreen = Color(0xFF05FF99);
  
  // Linear gradients
  static const LinearGradient premiumBgGradient = LinearGradient(
    colors: [Color(0xFF090A11), Color(0xFF13172B)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient activeMicGradient = LinearGradient(
    colors: [neonRed, Color(0xFFFF5E97)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient idleMicGradient = LinearGradient(
    colors: [neonCyan, Color(0xFF00A2FF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static ThemeData get darkTheme {
    return ThemeData.dark().copyWith(
      scaffoldBackgroundColor: background,
      colorScheme: const ColorScheme.dark().copyWith(
        surface: surface,
        primary: neonCyan,
        secondary: neonOrange,
        error: neonRed,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Colors.white,
          letterSpacing: 1.2,
        ),
      ),
      cardTheme: CardTheme(
        color: surface,
        elevation: 8,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: Color(0x1Fffffff), width: 1),
        ),
      ),
    );
  }
}
