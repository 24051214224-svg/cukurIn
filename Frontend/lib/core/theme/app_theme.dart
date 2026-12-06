import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../constants/app_colors.dart';
import 'app_design_tokens.dart';

abstract final class AppTheme {
  static final light = _buildLightTheme();

  static ThemeData _buildLightTheme() {
    const colorScheme = ColorScheme.light(
      primary: AppColors.deepNavy,
      onPrimary: AppColors.cloudWhite,
      primaryContainer: AppColors.softBlueGrey,
      onPrimaryContainer: AppColors.deepNavy,
      secondary: AppColors.textSecondary,
      onSecondary: AppColors.cloudWhite,
      secondaryContainer: AppColors.informationSurface,
      onSecondaryContainer: AppColors.information,
      tertiary: AppColors.dustyBlue,
      onTertiary: AppColors.deepNavy,
      tertiaryContainer: AppColors.informationSurface,
      onTertiaryContainer: AppColors.information,
      error: AppColors.error,
      onError: AppColors.cloudWhite,
      errorContainer: AppColors.errorSurface,
      onErrorContainer: AppColors.error,
      surface: AppColors.cloudWhite,
      onSurface: AppColors.deepNavy,
      surfaceContainerLowest: AppColors.cloudWhite,
      surfaceContainerLow: AppColors.warmIvory,
      surfaceContainerHigh: AppColors.softBlueGrey,
      outline: AppColors.border,
      outlineVariant: AppColors.dustyBlue,
      inverseSurface: AppColors.deepNavy,
      onInverseSurface: AppColors.cloudWhite,
    );
    final baseTextTheme = GoogleFonts.plusJakartaSansTextTheme();
    final textTheme = baseTextTheme
        .copyWith(
          displayLarge: _textStyle(
            baseTextTheme.displayLarge,
            AppTypography.displayLarge,
            FontWeight.w700,
            height: AppTypography.displayLineHeight,
          ),
          headlineLarge: _textStyle(
            baseTextTheme.headlineLarge,
            AppTypography.headlineLarge,
            FontWeight.w700,
          ),
          headlineMedium: _textStyle(
            baseTextTheme.headlineMedium,
            AppTypography.headlineMedium,
            FontWeight.w700,
          ),
          headlineSmall: _textStyle(
            baseTextTheme.headlineSmall,
            AppTypography.headlineSmall,
            FontWeight.w700,
          ),
          titleLarge: _textStyle(
            baseTextTheme.titleLarge,
            AppTypography.titleLarge,
            FontWeight.w700,
          ),
          titleMedium: _textStyle(
            baseTextTheme.titleMedium,
            AppTypography.titleMedium,
            FontWeight.w600,
          ),
          titleSmall: _textStyle(
            baseTextTheme.titleSmall,
            AppTypography.titleSmall,
            FontWeight.w600,
          ),
          bodyLarge: _textStyle(
            baseTextTheme.bodyLarge,
            AppTypography.bodyLarge,
            FontWeight.w400,
            height: AppTypography.bodyLargeLineHeight,
          ),
          bodyMedium: _textStyle(
            baseTextTheme.bodyMedium,
            AppTypography.bodyMedium,
            FontWeight.w400,
            height: AppTypography.bodyMediumLineHeight,
          ),
          bodySmall: _textStyle(
            baseTextTheme.bodySmall,
            AppTypography.bodySmall,
            FontWeight.w400,
            height: AppTypography.bodySmallLineHeight,
          ),
          labelLarge: _textStyle(
            baseTextTheme.labelLarge,
            AppTypography.labelLarge,
            FontWeight.w600,
          ),
          labelMedium: _textStyle(
            baseTextTheme.labelMedium,
            AppTypography.labelMedium,
            FontWeight.w600,
          ),
          labelSmall: _textStyle(
            baseTextTheme.labelSmall,
            AppTypography.labelSmall,
            FontWeight.w600,
          ),
        )
        .apply(
          bodyColor: colorScheme.onSurface,
          displayColor: colorScheme.onSurface,
        );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.button),
    );
    const inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(AppRadii.input)),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.background,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          color: AppColors.textPrimary,
          fontWeight: FontWeight.w700,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.deepNavy,
          foregroundColor: AppColors.cloudWhite,
          disabledBackgroundColor: AppColors.disabledSurface,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: const Size.fromHeight(AppSpacing.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space16),
          shape: buttonShape,
          elevation: AppElevation.card,
          textStyle: textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.deepNavy,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: const Size.fromHeight(AppSpacing.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space16),
          side: const BorderSide(color: AppColors.border),
          shape: buttonShape,
          textStyle: textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.deepNavy,
          foregroundColor: AppColors.cloudWhite,
          disabledBackgroundColor: AppColors.disabledSurface,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: const Size.fromHeight(AppSpacing.controlHeight),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.space16),
          shape: buttonShape,
          elevation: AppElevation.card,
          textStyle: textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.deepNavy,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: const Size(
            AppSpacing.touchTarget,
            AppSpacing.touchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.space12,
            vertical: AppSpacing.space8,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: textTheme.labelLarge,
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          disabledForegroundColor: AppColors.textDisabled,
          minimumSize: const Size(
            AppSpacing.touchTarget,
            AppSpacing.touchTarget,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surface,
        border: inputBorder,
        enabledBorder: inputBorder.copyWith(
          borderSide: const BorderSide(
            color: AppColors.border,
            width: AppBorders.thin,
          ),
        ),
        focusedBorder: inputBorder.copyWith(
          borderSide: const BorderSide(
            color: AppColors.oceanBlue,
            width: AppBorders.focused,
          ),
        ),
        errorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: const BorderSide(
            color: AppColors.error,
            width: AppBorders.focused,
          ),
        ),
        disabledBorder: inputBorder.copyWith(
          borderSide: const BorderSide(color: AppColors.border),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space16,
          vertical: AppSpacing.space16,
        ),
        labelStyle: const TextStyle(color: AppColors.textSecondary),
        floatingLabelStyle: const TextStyle(
          color: AppColors.oceanBlueText,
          fontWeight: FontWeight.w600,
        ),
        hintStyle: const TextStyle(color: AppColors.textSecondary),
        errorStyle: const TextStyle(
          color: AppColors.error,
          fontWeight: FontWeight.w500,
        ),
      ),
      cardTheme: CardThemeData(
        color: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.card,
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.card),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        elevation: AppElevation.dialog,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.dialog),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.deepNavy,
        contentTextStyle: const TextStyle(color: AppColors.cloudWhite),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.button),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.softBlueGrey,
        thickness: AppBorders.thin,
      ),
    );
  }

  static TextStyle? _textStyle(
    TextStyle? base,
    double fontSize,
    FontWeight fontWeight, {
    double height = AppTypography.headingLineHeight,
  }) {
    return base?.copyWith(
      fontSize: fontSize,
      fontWeight: fontWeight,
      height: height,
    );
  }
}
