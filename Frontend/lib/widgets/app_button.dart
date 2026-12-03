import 'package:flutter/material.dart';

enum AppButtonVariant { filled, outlined }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.filled,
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
    final Widget button;
    if (isLoading) {
      final progressColor = variant == AppButtonVariant.filled
          ? Theme.of(context).colorScheme.onPrimary
          : Theme.of(context).colorScheme.primary;
      final child = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: progressColor,
            ),
          ),
          const SizedBox(width: 12),
          Text(label),
        ],
      );
      button = variant == AppButtonVariant.outlined
          ? OutlinedButton(onPressed: null, child: child)
          : ElevatedButton(onPressed: null, child: child);
    } else if (variant == AppButtonVariant.outlined) {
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
      height: 52,
      child: button,
    );
  }
}
