import 'package:flutter/material.dart';

import 'app_colors.dart';

class AppTheme {
  static ThemeData get lightTheme => _build(Brightness.light);
  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final canvas =
        dark ? AppColors.darkBackground : AppColors.scaffoldBackground;
    final colors = ColorScheme.fromSeed(
      seedColor: AppColors.primaryAmber,
      brightness: brightness,
    ).copyWith(
      primary: dark ? const Color(0xFFFFB29A) : AppColors.primaryAmberDark,
      onPrimary: dark ? AppColors.darkBackground : Colors.white,
      primaryContainer:
          dark ? const Color(0xFF542D23) : AppColors.primaryAmberLight,
      onPrimaryContainer:
          dark ? const Color(0xFFFFDACE) : const Color(0xFF833521),
      surface: dark ? AppColors.darkSlateCard : AppColors.surfaceLight,
      onSurface: dark ? AppColors.darkTextPrimary : AppColors.textPrimary,
      onSurfaceVariant:
          dark ? AppColors.darkTextSecondary : AppColors.textSecondary,
      outlineVariant: dark ? AppColors.darkSlateBorder : AppColors.borderGrey,
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colors,
      brightness: brightness,
      fontFamily: 'Cairo',
      scaffoldBackgroundColor: canvas,
    );
    final text = base.textTheme;
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide(color: colors.outlineVariant),
    );
    final fieldShape = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: colors.outlineVariant),
    );
    final actionShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
    );
    const actionText =
        TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.w700);
    const actionPadding = EdgeInsets.symmetric(horizontal: 18, vertical: 12);
    return base.copyWith(
      textTheme: text.copyWith(
        headlineSmall:
            text.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
        titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w800),
        titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        surfaceTintColor: Colors.transparent,
        shadowColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: text.titleLarge?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w900,
          fontSize: 19,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colors.primary,
          foregroundColor: colors.onPrimary,
          elevation: 0,
          minimumSize: const Size(48, 48),
          padding: actionPadding,
          shape: actionShape,
          textStyle: actionText,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: actionPadding,
          shape: actionShape,
          textStyle: actionText,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          foregroundColor: colors.primary,
          side: BorderSide(color: colors.outlineVariant),
          padding: actionPadding,
          shape: actionShape,
          textStyle: actionText,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surface,
        border: fieldShape,
        enabledBorder: fieldShape,
        focusedBorder: fieldShape.copyWith(
          borderSide: BorderSide(color: colors.primary, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: TextStyle(color: colors.onSurfaceVariant),
        prefixIconColor: colors.onSurfaceVariant,
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        margin: EdgeInsets.zero,
        color: colors.surface,
        shape: cardShape,
      ),
      dividerTheme: DividerThemeData(color: colors.outlineVariant, space: 1),
      tabBarTheme: TabBarThemeData(
        labelColor: colors.primary,
        unselectedLabelColor: colors.onSurfaceVariant,
        indicatorColor: colors.primary,
        dividerColor: colors.outlineVariant,
        labelStyle: actionText,
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        backgroundColor: colors.surface,
        indicatorColor: colors.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              color: states.contains(WidgetState.selected)
                  ? colors.primary
                  : colors.onSurfaceVariant,
            )),
        labelTextStyle: WidgetStatePropertyAll(text.labelSmall?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w700,
        )),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: actionShape,
      ),
    );
  }
}
