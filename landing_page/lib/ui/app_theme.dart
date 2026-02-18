import 'package:flutter/material.dart';

class AppTheme {
  // Brand blues
  static const Color blueA = Color(0xFF2F66F3);
  static const Color blueB = Color(0xFF5B8BFF);

  static const Color textDark = Color(0xFF0F172A);
  static const Color muted = Color(0xFF64748B);

  static const Color fieldFill = Color(0xFFF3F6FF);
  static const Color pageBg = Color(0xFFF6F8FF);

  static ThemeData light() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: blueA,
      brightness: Brightness.light,
    ).copyWith(
      primary: blueA,
      secondary: blueB,
      surface: Colors.white,
    );

    final base = ThemeData(useMaterial3: true);

    // Calm, product-style type scale
    final textTheme = base.textTheme.copyWith(
      titleLarge: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: textDark),
      titleMedium: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textDark),
      titleSmall: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textDark),
      bodyLarge: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: textDark),
      bodyMedium: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w400, color: textDark),
      bodySmall: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w400, color: muted),
      labelLarge: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: textDark),
      labelMedium: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: muted),
      labelSmall: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: muted),
    );

    return base.copyWith(
      colorScheme: colorScheme,
      scaffoldBackgroundColor: pageBg,
      textTheme: textTheme,
      dividerColor: const Color(0xFFE5E7EB),

      appBarTheme: const AppBarTheme(
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        foregroundColor: textDark,
        centerTitle: false,
      ),

      // Polished fields (works great for login + forms)
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: fieldFill,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: blueA, width: 1.2),
        ),
        hintStyle: const TextStyle(color: muted),
      ),

      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: blueA,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.2),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: blueA,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.2),
        ),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: blueA,
          side: const BorderSide(color: blueA, width: 1.2),
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w800, letterSpacing: 0.2),
        ),
      ),

      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: blueA,
          textStyle: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: blueA.withValues(alpha: 0.08),
        selectedColor: blueA.withValues(alpha: 0.12),
        side: BorderSide(color: blueA.withValues(alpha: 0.18)),
        labelStyle: const TextStyle(fontWeight: FontWeight.w700, color: textDark),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),

      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE5E7EB)),
        ),
      ),

      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: Colors.white,
        selectedIconTheme: const IconThemeData(color: blueA),
        unselectedIconTheme: IconThemeData(color: muted.withValues(alpha: 0.9)),
        selectedLabelTextStyle: const TextStyle(color: blueA, fontWeight: FontWeight.w700),
        unselectedLabelTextStyle: const TextStyle(color: muted, fontWeight: FontWeight.w600),
        indicatorColor: blueA.withValues(alpha: 0.12),
        labelType: NavigationRailLabelType.all,
      ),

      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedItemColor: blueA,
        unselectedItemColor: muted.withValues(alpha: 0.9),
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
      ),
    );
  }
}
