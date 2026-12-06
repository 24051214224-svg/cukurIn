import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../core/theme/app_design_tokens.dart';

enum AppButtonVariant { primary, secondary, filled, outlined }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.fullWidth = true,
    this.isLoading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool fullWidth;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final isPrimary =
        variant == AppButtonVariant.primary ||
        variant == AppButtonVariant.filled;
    final Widget button;
    if (isLoading) {
      final progressColor = isPrimary
          ? Theme.of(context).colorScheme.onPrimary
          : AppColors.textDisabled;
      final child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: AppSpacing.space20,
            height: AppSpacing.space20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: progressColor,
            ),
          ),
          const SizedBox(width: AppSpacing.space12),
          Text(label),
        ],
      );
      button = isPrimary
          ? ElevatedButton(onPressed: null, child: child)
          : OutlinedButton(onPressed: null, child: child);
    } else if (!isPrimary) {
      button = icon == null
          ? OutlinedButton(onPressed: onPressed, child: Text(label))
          : OutlinedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(label),
            );
    } else {
      button = icon == null
          ? ElevatedButton(onPressed: onPressed, child: Text(label))
          : ElevatedButton.icon(
              onPressed: onPressed,
              icon: Icon(icon),
              label: Text(label),
            );
    }

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      height: AppSpacing.controlHeight,
      child: button,
    );
  }
}
