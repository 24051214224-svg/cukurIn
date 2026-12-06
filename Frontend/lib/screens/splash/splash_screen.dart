import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/routing/app_routes.dart';
import '../../widgets/app_button.dart';
import '../../widgets/cukurin_brand_mark.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.coolGrey,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.88, end: 1),
                        duration: const Duration(milliseconds: 560),
                        curve: Curves.easeOutCubic,
                        builder: (context, scale, child) => Opacity(
                          opacity: scale,
                          child: Transform.scale(scale: scale, child: child),
                        ),
                        child: const CukurinBrandMark(size: 112),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        'CukurIn',
                        style: textTheme.headlineMedium?.copyWith(
                          color: AppColors.midnightNavy,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Temukan Gaya, Atur Waktu.',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.royalNavy,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 32),
                      AppButton(
                        label: 'Masuk',
                        onPressed: () {
                          Navigator.of(context).pushNamed(AppRoutes.login);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
