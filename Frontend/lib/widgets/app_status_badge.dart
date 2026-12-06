import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_design_tokens.dart';

enum AppStatusTone { neutral, success, warning, error, information }

class AppStatusBadge extends StatelessWidget {
  const AppStatusBadge({
    super.key,
    required this.label,
    this.tone = AppStatusTone.neutral,
    this.backgroundColor,
    this.foregroundColor,
  });

  factory AppStatusBadge.forStatus({
    Key? key,
    required String status,
    required String label,
    Color? backgroundColor,
    Color? foregroundColor,
  }) {
    return AppStatusBadge(
      key: key,
      label: label,
      tone: _toneForStatus(status),
      backgroundColor: backgroundColor,
      foregroundColor: foregroundColor,
    );
  }

  final String label;
  final AppStatusTone tone;
  final Color? backgroundColor;
  final Color? foregroundColor;

  static AppStatusTone _toneForStatus(String status) {
    return switch (status) {
      'completed' || 'active' || 'available' => AppStatusTone.success,
      'pending' || 'waiting' || 'awaiting_payment' => AppStatusTone.warning,
      'confirmed' ||
      'in_progress' ||
      'called' ||
      'serving' => AppStatusTone.information,
      'cancelled' || 'no_show' => AppStatusTone.error,
      _ => AppStatusTone.neutral,
    };
  }

  @override
  Widget build(BuildContext context) {
    final (defaultBackground, defaultForeground) = switch (tone) {
      AppStatusTone.success => (AppColors.successSurface, AppColors.success),
      AppStatusTone.warning => (AppColors.warningSurface, AppColors.warning),
      AppStatusTone.error => (AppColors.errorSurface, AppColors.error),
      AppStatusTone.information => (
        AppColors.informationSurface,
        AppColors.information,
      ),
      AppStatusTone.neutral => (
        AppColors.softBlueGrey,
        AppColors.textSecondary,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: backgroundColor ?? defaultBackground,
        borderRadius: BorderRadius.circular(AppRadii.badge),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.space12,
          vertical: AppSpacing.space4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: foregroundColor ?? defaultForeground,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
