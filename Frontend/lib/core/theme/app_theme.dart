import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';

abstract final class AppTheme {
  static final light = _buildLightTheme();

  static ThemeData _buildLightTheme() {
    const colorScheme = ColorScheme.light(
      primary: AppColors.midnightNavy,
      onPrimary: AppColors.pureWhite,
      primaryContainer: AppColors.softBlueGrey,
      onPrimaryContainer: AppColors.midnightNavy,
      secondary: AppColors.royalNavy,
      onSecondary: AppColors.pureWhite,
      secondaryContainer: AppColors.softBlueGrey,
      onSecondaryContainer: AppColors.midnightNavy,
      tertiary: AppColors.oceanBlue,
      onTertiary: AppColors.pureWhite,
      tertiaryContainer: AppColors.steelBlue,
      onTertiaryContainer: AppColors.midnightNavy,
      surface: AppColors.pureWhite,
      onSurface: AppColors.midnightNavy,
      surfaceContainerLowest: AppColors.pureWhite,
      surfaceContainerLow: AppColors.coolGrey,
      surfaceContainerHigh: AppColors.softBlueGrey,
      outline: AppColors.steelBlue,
      outlineVariant: AppColors.softBlueGrey,
      inverseSurface: AppColors.midnightNavy,
      onInverseSurface: AppColors.pureWhite,
    );
    final textTheme = GoogleFonts.plusJakartaSansTextTheme().apply(
      bodyColor: colorScheme.onSurface,
      displayColor: colorScheme.onSurface,
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
    );
    const inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(12)),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.coolGrey,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.coolGrey,
        foregroundColor: AppColors.midnightNavy,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppColors.midnightNavy,
          fontWeight: FontWeight.w700,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.midnightNavy,
          foregroundColor: AppColors.pureWhite,
          minimumSize: const Size.fromHeight(52),
          shape: buttonShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.midnightNavy,
          minimumSize: const Size.fromHeight(52),
          side: const BorderSide(color: AppColors.steelBlue),
          shape: buttonShape,
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.pureWhite,
        border: inputBorder,
        enabledBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.softBlueGrey),
        ),
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(
            color: AppColors.oceanBlue,
            width: 1.5,
          ),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: Colors.red),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.pureWhite,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.softBlueGrey,
        thickness: 1,
      ),
    );
  }
}
