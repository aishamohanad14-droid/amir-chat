import 'package:flutter/material.dart';

import 'design_tokens.dart';

class AppTheme {
  const AppTheme._();

  static ThemeData dark() {
    const colorScheme = ColorScheme.dark(
      primary: AmirColors.gold,
      onPrimary: Colors.black,
      secondary: AmirColors.orange,
      onSecondary: Colors.white,
      surface: AmirColors.surface,
      onSurface: AmirColors.text,
      error: AmirColors.red,
    );

    const textTheme = TextTheme(
      displaySmall: TextStyle(
        fontSize: 32,
        fontWeight: FontWeight.w800,
        color: AmirColors.text,
      ),
      headlineSmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.w700,
        color: AmirColors.text,
      ),
      titleLarge: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        color: AmirColors.text,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: AmirColors.text,
      ),
      bodyLarge: TextStyle(fontSize: 15, height: 1.4, color: AmirColors.text),
      bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: AmirColors.muted),
      labelMedium: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: AmirColors.muted,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AmirColors.background,
      fontFamily: 'Cairo',
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: AmirColors.background,
        foregroundColor: AmirColors.text,
        elevation: 0,
        centerTitle: false,
        surfaceTintColor: Colors.transparent,
        iconTheme: IconThemeData(color: AmirColors.text),
        titleTextStyle: TextStyle(
          fontFamily: 'Cairo',
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: AmirColors.text,
        ),
      ),
      dividerTheme: const DividerThemeData(color: AmirColors.line),
      cardTheme: CardThemeData(
        color: AmirColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AmirRadius.md),
          side: const BorderSide(color: AmirColors.line),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AmirColors.surface,
        hintStyle: const TextStyle(color: AmirColors.textMuted, fontSize: 14),
        prefixIconColor: AmirColors.gold,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AmirColors.goldBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AmirColors.goldBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: AmirColors.gold, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AmirColors.gold,
          foregroundColor: Colors.black,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          textStyle: const TextStyle(
            fontFamily: 'Cairo',
            fontWeight: FontWeight.bold,
            fontSize: 15,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AmirColors.surface,
        indicatorColor: AmirColors.gold.withValues(alpha: .18),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? AmirColors.gold : AmirColors.textMuted,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color: selected ? AmirColors.gold : AmirColors.textMuted,
            fontSize: 11,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          );
        }),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AmirColors.elevated,
        contentTextStyle: const TextStyle(
          color: AmirColors.text,
          fontWeight: FontWeight.w600,
        ),
        actionTextColor: AmirColors.gold,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AmirRadius.sm),
        ),
      ),
    );
  }
}
